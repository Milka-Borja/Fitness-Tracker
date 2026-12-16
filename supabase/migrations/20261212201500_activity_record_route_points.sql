alter table public.activity_records
  add column if not exists route_points jsonb not null default '[]'::jsonb
  check (jsonb_typeof(route_points) = 'array');
