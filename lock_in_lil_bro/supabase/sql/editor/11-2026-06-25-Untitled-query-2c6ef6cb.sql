create extension if not exists pgcrypto;

-- =========================================================
-- 1. Make sure profiles has credits
-- =========================================================

alter table public.profiles
add column if not exists credits integer not null default 0;

alter table public.profiles
add constraint profiles_credits_nonnegative
check (credits >= 0)
not valid;

alter table public.profiles
validate constraint profiles_credits_nonnegative;

-- =========================================================
-- 2. Add reward columns to tasks
-- =========================================================

alter table public.tasks
add column if not exists completed_at timestamptz;

alter table public.tasks
add column if not exists bro_coins_awarded integer not null default 0;

alter table public.tasks
add constraint tasks_bro_coins_awarded_nonnegative
check (bro_coins_awarded >= 0)
not valid;

alter table public.tasks
validate constraint tasks_bro_coins_awarded_nonnegative;

-- IMPORTANT:
-- Your Flutter code uses due date + due time.
-- If your current due_date is only "date", this converts it to timestamptz.
-- Old rows may become midnight deadlines, but new rows will keep time.
alter table public.tasks
alter column due_date type timestamptz
using due_date::timestamptz;

-- =========================================================
-- 3. Add reward columns to focus_sessions
-- =========================================================

alter table public.focus_sessions
add column if not exists bro_coins_awarded integer not null default 0;

alter table public.focus_sessions
add constraint focus_sessions_bro_coins_awarded_nonnegative
check (bro_coins_awarded >= 0)
not valid;

alter table public.focus_sessions
validate constraint focus_sessions_bro_coins_awarded_nonnegative;

-- =========================================================
-- 4. Credit transaction history table
-- =========================================================

create table if not exists public.credit_transactions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,

  amount integer not null check (amount >= 0),
  balance_after integer not null check (balance_after >= 0),

  reason text not null check (
    reason in (
      'task_completed',
      'focus_session_completed'
    )
  ),

  task_id uuid references public.tasks(id) on delete set null,
  focus_session_id uuid references public.focus_sessions(id) on delete set null,

  description text,
  created_at timestamptz not null default now()
);

create index if not exists credit_transactions_user_id_created_at_idx
on public.credit_transactions(user_id, created_at desc);

-- Prevent double reward for the same task.
create unique index if not exists credit_transactions_task_once_idx
on public.credit_transactions(task_id)
where task_id is not null and reason = 'task_completed';

-- Prevent double reward for the same focus session.
create unique index if not exists credit_transactions_focus_session_once_idx
on public.credit_transactions(focus_session_id)
where focus_session_id is not null and reason = 'focus_session_completed';

alter table public.credit_transactions enable row level security;

drop policy if exists "Users can view own credit transactions"
on public.credit_transactions;

create policy "Users can view own credit transactions"
on public.credit_transactions
for select
to authenticated
using ((select auth.uid()) = user_id);

-- Users should only SELECT their credit transaction history.
-- Inserts happen through secure SQL functions below.
grant usage on schema public to authenticated;
grant select on public.credit_transactions to authenticated;

-- =========================================================
-- 5. Lock down profile credit cheating
-- =========================================================
-- This prevents normal client code from directly updating credits.
-- The SQL functions below will still be able to update credits.

revoke update on table public.profiles from authenticated;
grant update (
  email,
  username,
  avatar_url,
  avatar_path,
  current_device_id,
  updated_at
) on table public.profiles to authenticated;

revoke insert on table public.profiles from authenticated;
grant insert (
  id,
  email,
  username,
  avatar_url,
  avatar_path,
  current_device_id
) on table public.profiles to authenticated;

grant select on table public.profiles to authenticated;

-- =========================================================
-- 6. Complete task + award Bro Coins RPC
-- =========================================================

create or replace function public.complete_task_and_award(
  p_task_id uuid
)
returns table (
  id uuid,
  user_id uuid,
  name text,
  due_date timestamptz,
  importance text,
  estimated_minutes integer,
  is_completed boolean,
  created_at timestamptz,
  completed_at timestamptz,
  bro_coins_awarded integer,
  credits_awarded integer,
  total_credits integer
)
language plpgsql
security definer
set search_path = public
as $$
declare
  v_task public.tasks%rowtype;
  v_award integer := 0;
  v_total integer := 0;
begin
  if auth.uid() is null then
    raise exception 'Not authenticated';
  end if;

  select *
  into v_task
  from public.tasks
  where tasks.id = p_task_id
    and tasks.user_id = auth.uid()
  for update;

  if not found then
    raise exception 'Task not found or not owned by current user';
  end if;

  -- If already completed, do not award again.
  if v_task.is_completed = true then
    select coalesce(credits, 0)
    into v_total
    from public.profiles
    where profiles.id = auth.uid();

    return query
    select
      v_task.id,
      v_task.user_id,
      v_task.name,
      v_task.due_date,
      v_task.importance,
      v_task.estimated_minutes,
      v_task.is_completed,
      v_task.created_at,
      v_task.completed_at,
      v_task.bro_coins_awarded,
      0,
      coalesce(v_total, 0);

    return;
  end if;

  -- 1 coin per 5 full minutes before deadline.
  -- Overdue tasks earn 0.
  v_award :=
    greatest(
      0,
      floor(extract(epoch from (v_task.due_date - now())) / 300)::integer
    );

  update public.tasks
  set
    is_completed = true,
    completed_at = now(),
    bro_coins_awarded = v_award
  where tasks.id = p_task_id
    and tasks.user_id = auth.uid()
  returning *
  into v_task;

  update public.profiles
  set
    credits = coalesce(credits, 0) + v_award,
    updated_at = now()
  where profiles.id = auth.uid()
  returning credits
  into v_total;

  if v_total is null then
    raise exception 'Profile not found for current user';
  end if;

  insert into public.credit_transactions (
    user_id,
    amount,
    balance_after,
    reason,
    task_id,
    description
  )
  values (
    auth.uid(),
    v_award,
    v_total,
    'task_completed',
    p_task_id,
    'Completed task: ' || v_task.name
  )
  on conflict do nothing;

  return query
  select
    v_task.id,
    v_task.user_id,
    v_task.name,
    v_task.due_date,
    v_task.importance,
    v_task.estimated_minutes,
    v_task.is_completed,
    v_task.created_at,
    v_task.completed_at,
    v_task.bro_coins_awarded,
    v_award,
    v_total;
end;
$$;

revoke all on function public.complete_task_and_award(uuid) from public;
grant execute on function public.complete_task_and_award(uuid) to authenticated;

-- =========================================================
-- 7. Complete focus session + award Bro Coins RPC
-- =========================================================

create or replace function public.complete_focus_session_and_award(
  p_session_id uuid,
  p_duration_seconds integer
)
returns table (
  id uuid,
  user_id uuid,
  started_at timestamptz,
  ended_at timestamptz,
  duration_seconds integer,
  created_at timestamptz,
  bro_coins_awarded integer,
  credits_awarded integer,
  total_credits integer
)
language plpgsql
security definer
set search_path = public
as $$
declare
  v_session public.focus_sessions%rowtype;
  v_duration integer := 0;
  v_award integer := 0;
  v_total integer := 0;
begin
  if auth.uid() is null then
    raise exception 'Not authenticated';
  end if;

  v_duration := greatest(0, coalesce(p_duration_seconds, 0));

  select *
  into v_session
  from public.focus_sessions
  where focus_sessions.id = p_session_id
    and focus_sessions.user_id = auth.uid()
  for update;

  if not found then
    raise exception 'Focus session not found or not owned by current user';
  end if;

  -- If already ended, do not award again.
  if v_session.ended_at is not null then
    select coalesce(credits, 0)
    into v_total
    from public.profiles
    where profiles.id = auth.uid();

    return query
    select
      v_session.id,
      v_session.user_id,
      v_session.started_at,
      v_session.ended_at,
      v_session.duration_seconds,
      v_session.created_at,
      v_session.bro_coins_awarded,
      0,
      coalesce(v_total, 0);

    return;
  end if;

  -- Successful focus session: 30 minutes or more.
  -- 1 coin per full minute.
  if v_duration >= 1800 then
    v_award := floor(v_duration / 60)::integer;
  else
    v_award := 0;
  end if;

  update public.focus_sessions
  set
    ended_at = now(),
    duration_seconds = v_duration,
    bro_coins_awarded = v_award
  where focus_sessions.id = p_session_id
    and focus_sessions.user_id = auth.uid()
  returning *
  into v_session;

  update public.profiles
  set
    credits = coalesce(credits, 0) + v_award,
    updated_at = now()
  where profiles.id = auth.uid()
  returning credits
  into v_total;

  if v_total is null then
    raise exception 'Profile not found for current user';
  end if;

  insert into public.credit_transactions (
    user_id,
    amount,
    balance_after,
    reason,
    focus_session_id,
    description
  )
  values (
    auth.uid(),
    v_award,
    v_total,
    'focus_session_completed',
    p_session_id,
    'Completed focus session'
  )
  on conflict do nothing;

  return query
  select
    v_session.id,
    v_session.user_id,
    v_session.started_at,
    v_session.ended_at,
    v_session.duration_seconds,
    v_session.created_at,
    v_session.bro_coins_awarded,
    v_award,
    v_total;
end;
$$;

revoke all on function public.complete_focus_session_and_award(uuid, integer) from public;
grant execute on function public.complete_focus_session_and_award(uuid, integer) to authenticated;
