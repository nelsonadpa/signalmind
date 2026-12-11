-- v5 · Seguidores públicos por pregunta (anónimos, uno por navegador)
create table if not exists lens_follows (
  lens_id uuid not null references lenses(id) on delete cascade,
  client_id uuid not null,
  created_at timestamptz not null default now(),
  primary key (lens_id, client_id)
);
alter table lens_follows enable row level security;
-- Sin políticas: nadie lee ni escribe la tabla directo. Todo pasa por las dos funciones.
revoke all on lens_follows from anon, authenticated;

create or replace function set_follow(p_lens uuid, p_client uuid, p_on boolean) returns int
language plpgsql security definer set search_path = public as $$
begin
  if p_on then
    if (select count(*) from lens_follows where created_at > now() - interval '1 hour') >= 300 then
      raise exception 'limit';
    end if;
    if (select count(*) from lens_follows where client_id = p_client) >= 50 then
      raise exception 'limit';
    end if;
    insert into lens_follows(lens_id, client_id) values (p_lens, p_client) on conflict do nothing;
  else
    delete from lens_follows where lens_id = p_lens and client_id = p_client;
  end if;
  return (select count(*) from lens_follows where lens_id = p_lens);
end $$;

create or replace function follow_counts() returns table(lens_id uuid, followers int)
language sql stable security definer set search_path = public as $$
  select lens_id, count(*)::int from lens_follows group by lens_id
$$;

grant execute on function set_follow(uuid, uuid, boolean) to anon, authenticated;
grant execute on function follow_counts() to anon, authenticated;

-- Fuentes propuestas por el público para una pregunta existente
create table if not exists source_suggestions (
  id uuid primary key default gen_random_uuid(),
  lens_id uuid not null references lenses(id) on delete cascade,
  url text not null,
  status text not null default 'queued',   -- queued | running | done | error
  note text,
  created_at timestamptz not null default now(),
  unique (lens_id, url)
);
alter table source_suggestions enable row level security;
drop policy if exists read_all on source_suggestions;
drop policy if exists worker_all on source_suggestions;
create policy read_all on source_suggestions for select to anon, authenticated using (true);
create policy worker_all on source_suggestions for all to anon using (is_worker()) with check (is_worker());
grant select on source_suggestions to anon, authenticated;
grant insert, update, delete on source_suggestions to anon;

create or replace function suggest_source(p_lens uuid, p_url text) returns text
language plpgsql security definer set search_path = public as $$
declare u text := btrim(p_url); h text;
begin
  if u is null or length(u) > 500 or u !~* '^https?://[a-z0-9.-]+\.[a-z]{2,}(/[^[:space:]]*)?$' then return 'invalid'; end if;
  h := lower(substring(u from '^https?://([^/:?#]+)'));
  if h ~ '^[0-9.]+$' or h ~ '(^|\.)(localhost|local|internal|lan|home|corp)$' then return 'invalid'; end if;
  if not exists (select 1 from lenses where id = p_lens) then return 'invalid'; end if;
  if exists (select 1 from source_suggestions where lens_id = p_lens and url = u) then return 'dup'; end if;
  if (select count(*) from source_suggestions where lens_id = p_lens and created_at > now() - interval '1 hour') >= 5 then return 'limit'; end if;
  if (select count(*) from source_suggestions where created_at > now() - interval '1 hour') >= 30 then return 'limit'; end if;
  insert into source_suggestions(lens_id, url) values (p_lens, u);
  return 'ok';
end $$;
grant execute on function suggest_source(uuid, text) to anon, authenticated;
do $$ begin alter publication supabase_realtime add table source_suggestions; exception when others then null; end $$;

-- Voto del público (referencia; no cambia la respuesta basada en fuentes). Uno por navegador y pregunta.
create table if not exists lens_votes (
  lens_id uuid not null references lenses(id) on delete cascade,
  client_id uuid not null,
  vote boolean not null,
  created_at timestamptz not null default now(),
  primary key (lens_id, client_id)
);
alter table lens_votes enable row level security;
revoke all on lens_votes from anon, authenticated;

create or replace function set_vote(p_lens uuid, p_client uuid, p_vote boolean) returns json
language plpgsql security definer set search_path = public as $$
begin
  if not exists (select 1 from lenses where id = p_lens) then raise exception 'invalid'; end if;
  if not exists (select 1 from lens_votes where lens_id = p_lens and client_id = p_client)
     and (select count(*) from lens_votes where created_at > now() - interval '1 hour') >= 300 then raise exception 'limit'; end if;
  insert into lens_votes(lens_id, client_id, vote) values (p_lens, p_client, p_vote)
    on conflict (lens_id, client_id) do update set vote = excluded.vote, created_at = now();
  return (select json_build_object('yes', count(*) filter (where vote), 'no', count(*) filter (where not vote)) from lens_votes where lens_id = p_lens);
end $$;

create or replace function vote_counts() returns table(lens_id uuid, yes int, no int)
language sql stable security definer set search_path = public as $$
  select lens_id, (count(*) filter (where vote))::int, (count(*) filter (where not vote))::int from lens_votes group by lens_id
$$;
grant execute on function set_vote(uuid, uuid, boolean) to anon, authenticated;
grant execute on function vote_counts() to anon, authenticated;
select 'v5 ok' as result;
