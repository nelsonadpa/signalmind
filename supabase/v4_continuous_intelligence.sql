-- v4: continuous intelligence. Versions of conclusions, gap investigations, events, cost limits.
alter table content_items add column if not exists snippet text, add column if not exists gap_id uuid;

create table if not exists lens_versions (
  id uuid primary key default gen_random_uuid(),
  lens_id uuid not null references lenses(id) on delete cascade,
  run_id uuid, created_at timestamptz not null default now(),
  trigger text,                      -- first | refresh | gap | seed
  premise jsonb, summary text, insights jsonb, open_questions jsonb,
  hypotheses jsonb,                  -- [{position, statement, supports, contradicts}]
  indicators jsonb,                  -- [{key, name, last, last_date}]
  items_total int, items_relevant int
);
create index if not exists lens_versions_idx on lens_versions (lens_id, created_at desc);

create table if not exists gap_requests (
  id uuid primary key default gen_random_uuid(),
  lens_id uuid not null references lenses(id) on delete cascade,
  gap text not null, status text not null default 'queued',   -- queued | running | done | error
  created_at timestamptz not null default now(), finished_at timestamptz,
  result jsonb, usage jsonb
);
create index if not exists gap_requests_idx on gap_requests (lens_id, created_at desc);

alter table lens_versions enable row level security;
alter table gap_requests enable row level security;
do $$ declare t text; begin
  foreach t in array array['lens_versions','gap_requests'] loop
    execute format('drop policy if exists read_all on %I', t);
    execute format('create policy read_all on %I for select to anon, authenticated using (true)', t);
    execute format('drop policy if exists worker_all on %I', t);
    execute format('create policy worker_all on %I for all to anon using (is_worker()) with check (is_worker())', t);
    execute format('grant select, insert, update, delete on %I to anon', t);
  end loop;
end $$;

-- The public can ask to investigate ONE gap that the lens itself listed. Limits protect paid APIs.
create or replace function request_gap(p_lens uuid, p_gap text) returns text
language plpgsql security definer set search_path = public as $$
begin
  if not exists (select 1 from lenses where id = p_lens and status in ('ready','error') and open_questions ? p_gap) then return 'invalid'; end if;
  if (select count(*) from gap_requests where lens_id = p_lens and status in ('queued','running')) >= 3 then return 'busy'; end if;
  if (select count(*) from gap_requests where created_at > now() - interval '1 hour') >= 15 then return 'limit'; end if;
  if exists (select 1 from gap_requests where lens_id = p_lens and gap = p_gap and created_at > now() - interval '20 minutes') then return 'recent'; end if;
  insert into gap_requests (lens_id, gap) values (p_lens, p_gap);
  return 'ok';
end $$;
grant execute on function request_gap(uuid, text) to anon, authenticated;

-- Re-investigate now answers whether the request was accepted.
drop function if exists request_refresh(uuid);
create function request_refresh(p_lens uuid) returns boolean
language sql security definer set search_path = public as $$
  with u as (
    update lenses set status = 'queued', status_note = 'Nueva corrida pedida'
    where id = p_lens and status in ('ready','error')
      and (last_run_at is null or last_run_at < now() - interval '2 minutes')
    returning 1)
  select exists (select 1 from u);
$$;
grant execute on function request_refresh(uuid) to anon, authenticated;

-- Hard cap on new public questions per hour (each one spends search and model credits).
create or replace function limit_lens_inserts() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if not is_worker() and (select count(*) from lenses where created_at > now() - interval '1 hour') >= 20 then
    raise exception 'Límite de investigaciones nuevas por hora alcanzado. Probá más tarde.';
  end if;
  return new;
end $$;
drop trigger if exists lens_insert_limit on lenses;
create trigger lens_insert_limit before insert on lenses for each row execute function limit_lens_inserts();

-- Events: headlines that tell the same story are grouped by embedding distance. The earliest one leads.
create or replace function lens_events(p_lens uuid, p_dist float default 0.25)
returns table (id uuid, title text, url text, domain text, published_at timestamptz,
               force text, factor text, evidence_kind text, outlets bigint)
language sql stable as $$
  with e as (
    select c.id, c.title, c.url, c.domain, c.published_at, c.force, c.factor, c.evidence_kind, c.embedding
    from content_items c
    where c.lens_id = p_lens and c.embedding is not null and c.published_at is not null and c.relevance >= 2),
  lead as (
    select a.* from e a
    where not exists (select 1 from e b where (b.published_at, b.id) < (a.published_at, a.id)
                                          and (a.embedding <=> b.embedding) < p_dist))
  select l.id, l.title, l.url, l.domain, l.published_at, l.force, l.factor, l.evidence_kind,
         (select count(distinct f.domain) from e f where (f.embedding <=> l.embedding) < p_dist)
  from lead l order by 9 desc, l.published_at desc limit 40;
$$;

do $$ begin
  begin alter publication supabase_realtime add table gap_requests; exception when others then null; end;
  begin alter publication supabase_realtime add table lens_versions; exception when others then null; end;
end $$;
select 'v4 ok' as result;
