-- JobScope IA : recherche sémantique (top K des offres les plus proches d'un vecteur)
create or replace function match_offers(
  query_embedding extensions.vector(1536),
  match_count int default 5
)
returns table (
  id bigint, title text, company text, location text, url text,
  description text, salary_min numeric, salary_max numeric, similarity float
)
language sql stable
set search_path = public, extensions
as $$
  select id, title, company, location, url, description, salary_min, salary_max,
         1 - (embedding <=> query_embedding) as similarity
  from offers
  order by embedding <=> query_embedding
  limit match_count;
$$;

grant execute on function match_offers(extensions.vector, int) to service_role;
