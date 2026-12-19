begin;

create table if not exists public.focus_sessions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  started_at timestamp with time zone not null,
  ended_at timestamp with time zone,
  planned_minutes integer,
  duration_minutes integer,
  disruption_count integer not null default 0,
  was_completed boolean not null default false,
  created_at timestamp with time zone not null default now()
);

create index if not exists focus_sessions_user_id_idx
on public.focus_sessions(user_id);

create index if not exists focus_sessions_started_at_idx
on public.focus_sessions(started_at);

grant usage on schema public to authenticated;
grant select, insert, update, delete on public.focus_sessions to authenticated;

alter table public.focus_sessions enable row level security;

drop policy if exists "Users can view own focus sessions" on public.focus_sessions;
drop policy if exists "Users can insert own focus sessions" on public.focus_sessions;
drop policy if exists "Users can update own focus sessions" on public.focus_sessions;
drop policy if exists "Users can delete own focus sessions" on public.focus_sessions;

create policy "Users can view own focus sessions"
on public.focus_sessions
for select
to authenticated
using ((select auth.uid()) = user_id);

create policy "Users can insert own focus sessions"
on public.focus_sessions
for insert
to authenticated
with check ((select auth.uid()) = user_id);

create policy "Users can update own focus sessions"
on public.focus_sessions
for update
to authenticated
using ((select auth.uid()) = user_id)
with check ((select auth.uid()) = user_id);

create policy "Users can delete own focus sessions"
on public.focus_sessions
for delete
to authenticated
using ((select auth.uid()) = user_id);

commit;
