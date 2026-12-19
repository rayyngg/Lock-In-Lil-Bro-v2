create table if not exists public.user_activity_state (
  user_id uuid primary key,
  activity_updated_at timestamptz not null default now(),
  created_at timestamptz not null default now()
);
