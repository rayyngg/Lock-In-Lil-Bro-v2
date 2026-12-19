begin;

create table if not exists public.bro_productivity_insights (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  period_start timestamp with time zone not null,
  period_end timestamp with time zone not null,
  generated_at timestamp with time zone not null default now(),
  metrics jsonb not null default '{}'::jsonb,
  insight jsonb not null default '{}'::jsonb
);

create index if not exists bro_productivity_insights_user_id_idx
on public.bro_productivity_insights(user_id);

create index if not exists bro_productivity_insights_generated_at_idx
on public.bro_productivity_insights(generated_at desc);

create index if not exists bro_productivity_insights_user_generated_idx
on public.bro_productivity_insights(user_id, generated_at desc);

grant usage on schema public to authenticated;
grant select on public.bro_productivity_insights to authenticated;

alter table public.bro_productivity_insights enable row level security;

drop policy if exists "Users can view own Bro insights" on public.bro_productivity_insights;

create policy "Users can view own Bro insights"
on public.bro_productivity_insights
for select
to authenticated
using ((select auth.uid()) = user_id);

commit;
