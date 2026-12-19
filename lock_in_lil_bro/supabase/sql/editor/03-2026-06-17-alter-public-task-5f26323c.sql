alter table public.tasks
add column if not exists is_completed boolean not null default false;
