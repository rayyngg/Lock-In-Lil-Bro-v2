create table if not exists public.focus_sessions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade default auth.uid(),
  started_at timestamptz not null,
  ended_at timestamptz,
  duration_seconds integer not null default 0,
  created_at timestamptz not null default now()
);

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

grant usage on schema public to authenticated;

grant select, insert, update, delete
on table public.focus_sessions
to authenticated;
