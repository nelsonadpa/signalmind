-- Worker credential: the worker sends a random token in the x-sm-worker header.
-- The database stores only its SHA-256. No service_role key leaves Supabase.
create or replace function is_worker() returns boolean language sql stable as $$
  select encode(sha256(convert_to(coalesce(current_setting('request.headers', true)::json->>'x-sm-worker', ''), 'utf8')), 'hex')
         = 'a7fef5401feb77477c2911f8b752bb5b83ae7e547f5ef461aed47eaf843a22b7';
$$;
do $$ declare t text; begin
  foreach t in array array['lenses','content_items','indicators','indicator_observations','hypotheses','hypothesis_evidence','ingestion_runs'] loop
    execute format('drop policy if exists worker_all on %I', t);
    execute format('create policy worker_all on %I for all to anon using (is_worker()) with check (is_worker())', t);
    execute format('grant select, insert, update, delete on %I to anon', t);
  end loop;
end $$;
drop policy if exists ask on lenses;
create policy ask on lenses for insert to anon, authenticated
  with check (status = 'queued' and summary is null and plan is null and status_note is null
              and last_run_at is null and open_questions = '[]'::jsonb);
select 'worker auth ok' as result;
