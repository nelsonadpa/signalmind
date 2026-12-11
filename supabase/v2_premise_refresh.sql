-- v2: premise check, "what you may be missing", speaker of each item, and re-investigate.
alter table lenses add column if not exists premise jsonb, add column if not exists insights jsonb;
alter table content_items add column if not exists speaker text;

-- Anyone can ask to re-investigate a finished lens. The function only flips the status; it cannot edit knowledge.
create or replace function request_refresh(p_lens uuid) returns void
language sql security definer set search_path = public as $$
  update lenses set status = 'queued', status_note = 'Nueva corrida pedida'
  where id = p_lens and status in ('ready','error')
    and (last_run_at is null or last_run_at < now() - interval '2 minutes');
$$;
grant execute on function request_refresh(uuid) to anon, authenticated;

drop policy if exists ask on lenses;
create policy ask on lenses for insert to anon, authenticated
  with check (status = 'queued' and summary is null and plan is null and status_note is null
              and last_run_at is null and open_questions = '[]'::jsonb and premise is null and insights is null);
select 'v2 ok' as result;
