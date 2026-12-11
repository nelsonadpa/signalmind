-- v3: pgvector in use. An item is "independent" when no earlier item of the lens is closer than p_dist (cosine).
create or replace function lens_independence(p_lens uuid, p_dist float default 0.25)
returns table (embedded bigint, independent bigint) language sql stable as $$
  with e as (
    select id, embedding, coalesce(published_at, acquired_at) as t
    from content_items
    where lens_id = p_lens and embedding is not null and coalesce(relevance, 1) >= 1)
  select count(*),
         count(*) filter (where not exists (
           select 1 from e b where (b.t, b.id) < (a.t, a.id) and (a.embedding <=> b.embedding) < p_dist))
  from e a;
$$;
-- Semantic neighbours of one item (same event told by other outlets).
create or replace function similar_items(p_item uuid, p_limit int default 8)
returns table (id uuid, title text, domain text, url text, distance float) language sql stable as $$
  select c.id, c.title, c.domain, c.url, (c.embedding <=> s.embedding)::float
  from content_items s join content_items c on c.lens_id = s.lens_id and c.id <> s.id and c.embedding is not null
  where s.id = p_item and s.embedding is not null
  order by c.embedding <=> s.embedding limit p_limit;
$$;
select 'v3 ok' as result;
