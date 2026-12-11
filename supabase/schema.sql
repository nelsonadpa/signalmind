-- SignalMind · schema v0.1 (Builder Day San Salvador, 10-dic-2026)
-- Rule: every number comes from a source. The LLM labels text; Postgres computes metrics.

create extension if not exists pgcrypto;
create extension if not exists vector;

create table if not exists lenses (
  id uuid primary key default gen_random_uuid(),
  question text not null check (char_length(question) between 8 and 300),
  status text not null default 'queued',          -- queued | planning | acquiring | classifying | ready | error
  status_note text,
  summary text,
  plan jsonb,                                      -- research strategy made from the question
  open_questions jsonb default '[]'::jsonb,        -- data we do NOT have yet
  created_at timestamptz not null default now(),
  last_run_at timestamptz
);

create table if not exists content_items (
  id uuid primary key default gen_random_uuid(),
  lens_id uuid not null references lenses(id) on delete cascade,
  connector text not null,                         -- gdelt | hackernews | googlenews | firecrawl
  measure text not null,                           -- media_coverage | digital_conversation
  url text not null,
  url_hash text generated always as (md5(lower(url))) stored,
  title text not null,
  title_key text generated always as (md5(lower(regexp_replace(title, '[^[:alnum:]]', '', 'g')))) stored,
  domain text,
  language text,
  country text,
  published_at timestamptz,                        -- when the source published it
  acquired_at timestamptz not null default now(),  -- when we collected it
  -- classification (labels only, never numbers)
  relevance smallint,                              -- 0-3
  evidence_kind text,                              -- fact | claim | inference | rumor | prediction | unclear
  force text,                                      -- supply | demand | external | none
  factor text,                                     -- short factor label
  sentiment text,                                  -- positive | negative | neutral | mixed | undetermined
  aspect text,                                     -- what the sentiment is about
  entities text[] default '{}',
  embedding vector(384),                           -- reserved: gte-small (next step)
  fts tsvector generated always as (to_tsvector('simple', coalesce(title,''))) stored,
  unique (lens_id, url_hash)
);
create index if not exists content_items_lens_idx on content_items (lens_id, published_at desc);
create index if not exists content_items_fts_idx on content_items using gin (fts);

create table if not exists indicators (
  id uuid primary key default gen_random_uuid(),
  lens_id uuid not null references lenses(id) on delete cascade,
  key text not null,
  name text not null,
  measure text not null,     -- price | search_interest_proxy | media_coverage | economic | digital_conversation
  source text not null,
  source_url text,
  unit text not null,
  frequency text not null,
  coverage text,
  methodology text,
  limitations text,
  unique (lens_id, key)
);

create table if not exists indicator_observations (
  indicator_id uuid not null references indicators(id) on delete cascade,
  observed_at date not null,
  value numeric not null,
  primary key (indicator_id, observed_at)
);

create table if not exists hypotheses (
  id uuid primary key default gen_random_uuid(),
  lens_id uuid not null references lenses(id) on delete cascade,
  statement text not null,
  would_confirm text,        -- what future observation would separate this hypothesis from the others
  position smallint default 0
);

create table if not exists hypothesis_evidence (
  hypothesis_id uuid not null references hypotheses(id) on delete cascade,
  content_item_id uuid not null references content_items(id) on delete cascade,
  stance text not null check (stance in ('supports','contradicts')),
  primary key (hypothesis_id, content_item_id)
);

create table if not exists ingestion_runs (
  id uuid primary key default gen_random_uuid(),
  lens_id uuid not null references lenses(id) on delete cascade,
  started_at timestamptz not null default now(),
  finished_at timestamptz,
  status text not null default 'running',
  stats jsonb default '{}'::jsonb,
  errors jsonb default '[]'::jsonb
);

-- ---------- Metrics computed by Postgres (reproducible, no LLM) ----------

-- Daily mentions per measure. Syndicated duplicates (same normalized title) count once.
create or replace view v_mentions_daily with (security_invoker = on) as
select lens_id, measure, (published_at at time zone 'UTC')::date as day,
       count(distinct title_key) as mentions,
       count(distinct domain) as distinct_sources
from content_items
where published_at is not null and coalesce(relevance, 1) >= 1
group by 1, 2, 3;

-- Trend metrics: volume, growth (last 7 days vs previous 7), source diversity, novelty.
create or replace function lens_trend(p_lens uuid)
returns table (measure text, total bigint, last_7d bigint, prev_7d bigint,
               growth_pct numeric, distinct_sources bigint, newest timestamptz)
language sql stable security invoker as $$
  select c.measure,
         count(distinct c.title_key),
         count(distinct c.title_key) filter (where c.published_at >= now() - interval '7 days'),
         count(distinct c.title_key) filter (where c.published_at <  now() - interval '7 days'
                                              and c.published_at >= now() - interval '14 days'),
         case when count(distinct c.title_key) filter (where c.published_at <  now() - interval '7 days'
                                              and c.published_at >= now() - interval '14 days') = 0 then null
              else round(100.0 * (
                count(distinct c.title_key) filter (where c.published_at >= now() - interval '7 days')
                - count(distinct c.title_key) filter (where c.published_at <  now() - interval '7 days'
                                              and c.published_at >= now() - interval '14 days'))
                / count(distinct c.title_key) filter (where c.published_at <  now() - interval '7 days'
                                              and c.published_at >= now() - interval '14 days'), 1) end,
         count(distinct c.domain),
         max(c.published_at)
  from content_items c
  where c.lens_id = p_lens and coalesce(c.relevance, 1) >= 1
  group by c.measure;
$$;

-- Force board: how many independent items point at each factor, by force and stance of sentiment.
create or replace view v_forces with (security_invoker = on) as
select lens_id, force, factor,
       count(distinct title_key) as items,
       count(distinct domain) as distinct_sources,
       count(*) filter (where sentiment = 'positive') as positive,
       count(*) filter (where sentiment = 'negative') as negative,
       count(*) filter (where evidence_kind = 'fact') as facts,
       count(*) filter (where evidence_kind in ('rumor','prediction','inference')) as soft
from content_items
where force in ('supply','demand','external') and factor is not null and relevance >= 1
group by 1, 2, 3;

-- Full-text search over the knowledge base of one lens.
create or replace function search_lens(p_lens uuid, q text)
returns setof content_items language sql stable security invoker as $$
  select * from content_items
  where lens_id = p_lens and fts @@ websearch_to_tsquery('simple', q)
  order by ts_rank(fts, websearch_to_tsquery('simple', q)) desc, published_at desc nulls last
  limit 50;
$$;

-- ---------- Security: public can read and can ask a question. Only the worker writes knowledge. ----------
alter table lenses enable row level security;
alter table content_items enable row level security;
alter table indicators enable row level security;
alter table indicator_observations enable row level security;
alter table hypotheses enable row level security;
alter table hypothesis_evidence enable row level security;
alter table ingestion_runs enable row level security;

do $$ declare t text; begin
  foreach t in array array['lenses','content_items','indicators','indicator_observations','hypotheses','hypothesis_evidence','ingestion_runs'] loop
    execute format('drop policy if exists read_all on %I', t);
    execute format('create policy read_all on %I for select to anon, authenticated using (true)', t);
  end loop;
end $$;

drop policy if exists ask on lenses;
create policy ask on lenses for insert to anon, authenticated
  with check (status = 'queued' and summary is null and plan is null);

revoke all on lenses from anon;
grant select on lenses to anon;
grant insert (question) on lenses to anon;

-- ---------- Realtime ----------
do $$ begin
  begin alter publication supabase_realtime add table lenses; exception when others then null; end;
  begin alter publication supabase_realtime add table content_items; exception when others then null; end;
  begin alter publication supabase_realtime add table indicators; exception when others then null; end;
  begin alter publication supabase_realtime add table hypotheses; exception when others then null; end;
end $$;
