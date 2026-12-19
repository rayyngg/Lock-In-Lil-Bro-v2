-- Run only in a disposable PostgreSQL 17 database. No Supabase credentials.
\set ON_ERROR_STOP on
begin;
do $$
begin
  if current_database() <> 'lil_bro_test' or to_regnamespace('auth') is not null then
    raise exception 'Expected an empty lil_bro_test database';
  end if;
end $$;

create role anon;
create role authenticated;
create role service_role;
create schema auth;
create table auth.users (id uuid primary key);
create function auth.uid() returns uuid language sql stable as $$
  select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid
$$;
grant usage on schema auth to authenticated;

\ir ../sql/01_public.sql
set local search_path = public;
set local row_security = on;

insert into auth.users values
  ('00000000-0000-4000-8000-000000000001'),
  ('00000000-0000-4000-8000-000000000002');
insert into profiles (id, username) select id, 'Student' || right(id::text, 1) from auth.users;
insert into tasks (user_id, name, due_date, estimated_minutes)
  select id, 'Study', now() + interval '14 minutes 59 seconds', 30 from auth.users;

set local role authenticated;
set local request.jwt.claim.sub = '00000000-0000-4000-8000-000000000001';
do $$
declare
  item uuid;
  reward record;
  session_id uuid;
begin
  if (select count(*) from profiles) <> 1 or (select count(*) from tasks) <> 1 then
    raise exception 'Account filtering failed';
  end if;
  select id into strict item from tasks where name = 'Study';
  select * into strict reward from complete_task_and_award(item);
  if reward.credits_awarded is distinct from 2 or reward.total_credits is distinct from 2
     or reward.is_completed is not true then
    raise exception 'Incorrect task payout or completion';
  end if;
  select * into strict reward from complete_task_and_award(item);
  if reward.credits_awarded is distinct from 0 or reward.total_credits is distinct from 2 then
    raise exception 'Repeated task completion changed balance';
  end if;
  insert into tasks (name, due_date, estimated_minutes)
    values ('Overdue', now() - interval '1 second', 15) returning id into item;
  select * into strict reward from complete_task_and_award(item);
  if reward.credits_awarded is distinct from 0 then raise exception 'Late task rewarded'; end if;

  insert into focus_sessions (started_at) values (now() - interval '1799 seconds') returning id into session_id;
  select * into strict reward from complete_focus_session_and_award(session_id, 1799);
  if reward.credits_awarded is distinct from 0 then raise exception 'Short focus rewarded'; end if;
  insert into focus_sessions (started_at) values (now() - interval '30 minutes') returning id into session_id;
  select * into strict reward from complete_focus_session_and_award(session_id, 1800);
  if reward.credits_awarded is distinct from 30 or reward.ended_at is null then
    raise exception '30 minute session not rewarded';
  end if;
  select * into strict reward from complete_focus_session_and_award(session_id, 1800);
  if reward.credits_awarded is distinct from 0 or reward.total_credits is distinct from 32
     or (select count(*) from credit_transactions) <> 4 then
    raise exception 'Incorrect ledger or repeated focus payout';
  end if;
  insert into events (name, event_date, user_id, profile_id)
    values ('Lesson','2026-12-21 01:15', auth.uid(), auth.uid());
end $$;

set local request.jwt.claim.sub = '00000000-0000-4000-8000-000000000002';
do $$
begin
  if exists (select from events) or exists (select from focus_sessions)
     or exists (select from credit_transactions)
     or (select credits from profiles where id = auth.uid()) is distinct from 0 then
    raise exception 'Second user saw activity or balance from first account';
  end if;
end $$;
reset role;
do $$
begin
  if (select count(*) from user_activity_state) <> 2 then
    raise exception 'Activity triggers did not run for both users';
  end if;
end $$;
rollback;
