create extension if not exists pgcrypto;

create table if not exists public.ai_task_plans (
  id uuid primary key default gen_random_uuid(),

  user_id uuid not null references auth.users(id) on delete cascade,

  big_task_title text not null,
  task_details text,
  user_known_steps text,
  total_estimated_minutes integer not null default 60 check (total_estimated_minutes > 0),

  plan_json jsonb not null,

  created_at timestamptz not null default now()
);

alter table public.ai_task_plans enable row level security;

drop policy if exists "Users can view own AI task plans"
on public.ai_task_plans;

drop policy if exists "Users can insert own AI task plans"
on public.ai_task_plans;

drop policy if exists "Users can delete own AI task plans"
on public.ai_task_plans;

create policy "Users can view own AI task plans"
on public.ai_task_plans
for select
to authenticated
using ((select auth.uid()) = user_id);

create policy "Users can insert own AI task plans"
on public.ai_task_plans
for insert
to authenticated
with check ((select auth.uid()) = user_id);

create policy "Users can delete own AI task plans"
on public.ai_task_plans
for delete
to authenticated
using ((select auth.uid()) = user_id);

grant usage on schema public to authenticated;

grant select, insert, delete
on table public.ai_task_plans
to authenticated;

create index if not exists ai_task_plans_user_id_created_at_idx
on public.ai_task_plans(user_id, created_at desc);
  