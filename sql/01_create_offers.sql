-- JobScope IA : table des offres (Supabase + pgvector)
create extension if not exists vector with schema extensions;

create table offers (
  id bigint generated always as identity primary key,
  adzuna_id text unique not null,
  title text not null,
  company text,
  location text,
  url text,
  description text,
  salary_min numeric,
  salary_max numeric,
  created timestamptz,
  embedding_text text,
  embedding extensions.vector(1536),
  inserted_at timestamptz default now()
);

-- Depuis mai 2026, les nouvelles tables ne sont plus exposées à l'API sans GRANT
grant select, insert, update, delete on table public.offers to service_role;
grant usage, select on all sequences in schema public to service_role;
