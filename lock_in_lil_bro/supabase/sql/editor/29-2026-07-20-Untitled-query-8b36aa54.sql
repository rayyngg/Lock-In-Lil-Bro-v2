alter table public.focus_sessions
add column if not exists disruption_count integer not null default 0;
