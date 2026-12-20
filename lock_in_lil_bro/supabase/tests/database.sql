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
set local check_function_bodies = on;
\ir ../migrations/20261219093000_cosmetics_and_disruptions.sql

-- Model hosted grants that the schema snapshot omits.
grant all on table public.profiles, public.credit_transactions, public.tasks,
  public.focus_sessions to anon, authenticated;
grant execute on function public.complete_task_and_award(uuid),
  public.complete_focus_session_and_award(uuid,integer) to anon;
\ir ../migrations/20261219180000_restrict_credit_writes.sql

\ir ../migrations/20261220070300_server_rewards.sql

insert into auth.users values
  ('00000000-0000-4000-8000-000000000001'),
  ('00000000-0000-4000-8000-000000000002');
\ir credit_permissions.sql
\ir legacy_shop.sql
\ir rewards.sql
-- Simulate elapsed server time without sleeping in CI.
insert into focus_sessions (user_id, started_at, created_at)
  select id, now() - interval '30 minutes', now() - interval '30 minutes'
  from profiles where username = 'Student1';
insert into tasks (user_id, name, due_date, estimated_minutes)
  select id, 'Study', now() + interval '14 minutes 59 seconds', 30 from auth.users;

set local role authenticated;
set local request.jwt.claim.sub = '00000000-0000-4000-8000-000000000001';
do $$
declare
  item uuid;
  reward record;
  session_id uuid;
  completed jsonb;
begin
  if (select count(*) from profiles) <> 1 or (select count(*) from tasks) <> 1 then
    raise exception 'Account filtering failed';
  end if;
  select id into strict item from tasks where name = 'Study';
  select * into strict reward from complete_task_and_award(item);
  if reward.credits_awarded is distinct from 1 or reward.total_credits is distinct from 1
     or reward.is_completed is not true then
    raise exception 'Incorrect task payout or completion';
  end if;
  select * into strict reward from complete_task_and_award(item);
  if reward.credits_awarded is distinct from 0 or reward.total_credits is distinct from 1 then
    raise exception 'Repeated task completion changed balance';
  end if;
  insert into tasks (name, due_date, estimated_minutes)
    values ('Overdue', now() - interval '1 second', 15) returning id into item;
  select * into strict reward from complete_task_and_award(item);
  if reward.credits_awarded is distinct from 0 then raise exception 'Late task rewarded'; end if;

  insert into focus_sessions (user_id, started_at, duration_seconds)
    values (auth.uid(), now() - interval '1799 seconds', 0) returning id into session_id;
  select * into strict reward from complete_focus_session_and_award(session_id, 1799);
  if reward.credits_awarded is distinct from 0 then raise exception 'Short focus rewarded'; end if;
  select id into strict session_id from focus_sessions where ended_at is null;
  begin
    perform complete_focus_session_with_disruptions(session_id, 1800, -1);
    raise exception 'Negative disruption count accepted';
  exception when raise_exception then
    if sqlerrm <> 'Invalid disruption count.' then raise; end if;
  end;
  completed := complete_focus_session_with_disruptions(session_id, 1800, 3);
  if not completed @> '{"credits_awarded":30,"disruption_count":3}' or completed->>'ended_at' is null then
    raise exception '30 minute session lost disruptions or reward';
  end if;
  if has_column_privilege('authenticated','focus_sessions','disruption_count','UPDATE') then
    raise exception 'Direct disruption edits allowed';
  end if;
  completed := complete_focus_session_with_disruptions(session_id, 3600, 7);
  if not completed @> '{"credits_awarded":0,"total_credits":31,"disruption_count":3,"duration_seconds":1800}'
     or (select disruption_count from focus_sessions where id = session_id) is distinct from 3
     or (select count(*) from credit_transactions) <> 4 then
    raise exception 'Retry changed the session or reward';
  end if;
  update profiles set email = 'student@example.invalid', username = 'Student1',
    current_device_id = 'another-device' where id = auth.uid();
  if not found or (select credits from profiles) <> 31 then
    raise exception 'Login profile refresh failed or changed the earned balance';
  end if;
  perform set_config('test.other_session', session_id::text, true);
  insert into events (name, event_date, user_id, profile_id)
    values ('Lesson','2026-12-21 01:15', auth.uid(), auth.uid());
end $$;

set local request.jwt.claim.sub = '00000000-0000-4000-8000-000000000002';
do $$
begin
  begin
    perform complete_focus_session_with_disruptions(current_setting('test.other_session')::uuid, 1800, 9);
    raise exception 'Another account completed a session';
  exception when raise_exception then
    if sqlerrm not like 'Focus session not found%' then raise; end if;
  end;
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
-- Simulate two old purchases with only one color still present on this device.
insert into credit_transactions (user_id, amount, balance_after, reason)
  select id, 1569, 1600, 'task_completed' from profiles where username = 'Student1';
update profiles set credits = 600 where username = 'Student1';

set local role authenticated;
set local request.jwt.claim.sub = '00000000-0000-4000-8000-000000000001';
do $$
declare
  inventory jsonb;
begin
  inventory := calendar_cosmetic_inventory(auth.uid(), 'sync', 'blue', array['bad','blue','blue']);
  if not inventory @> '{"owned_ids":["green","blue"],"equipped_id":"blue","restores_remaining":1,"credits":600}' then
    raise exception 'Legacy ownership failed: %', inventory;
  end if;
  inventory := calendar_cosmetic_inventory(auth.uid(), 'restore', 'yellow');
  if not inventory @> '{"owned_ids":["yellow"],"restores_remaining":0,"credits":600}' then
    raise exception 'Restoration failed';
  end if;
  begin
    perform calendar_cosmetic_inventory(auth.uid(), 'restore', 'red');
    raise exception 'Expired restore charged or granted an item';
  exception when raise_exception then
    if sqlerrm not like 'Check your owned%' then raise; end if;
  end;
  begin
    perform calendar_cosmetic_inventory(auth.uid(), 'purchase', 'invalid');
    raise exception 'Unknown color accepted';
  exception when raise_exception then
    if sqlerrm <> 'Unknown cosmetic.' then raise; end if;
  end;
  perform calendar_cosmetic_inventory(auth.uid(), 'purchase', 'red');
  perform calendar_cosmetic_inventory(auth.uid(), 'purchase', 'red');
  inventory := calendar_cosmetic_inventory(auth.uid(), 'sync', 'green', array['royal-purple']);
  if not inventory @> '{"owned_ids":["blue","red","yellow"],"equipped_id":"red","credits":100}'
    or inventory->'owned_ids' ? 'royal-purple' or jsonb_array_length(inventory->'owned_ids') <> 4 then
    raise exception 'Repeat debit or incorrect cross-device sync: %', inventory;
  end if;
  begin
    perform calendar_cosmetic_inventory(auth.uid(), 'purchase', 'royal-purple');
    raise exception 'Insufficient funds accepted';
  exception when raise_exception then
    if sqlerrm <> 'You need 400 more Bro Coins.' then raise; end if;
  end;
  inventory := calendar_cosmetic_inventory(auth.uid(), 'equip', 'green');
  if inventory->>'equipped_id' <> 'green' or (select credits from profiles) <> 100 then
    raise exception 'Free equip failed or balance changed';
  end if;
  begin
    update calendar_cosmetics set owned_ids = array['green','royal-purple'];
    raise exception 'Direct mutation allowed';
  exception when insufficient_privilege then null;
  end;
end $$;

set local request.jwt.claim.sub = '00000000-0000-4000-8000-000000000002';
do $$
declare
  inventory jsonb;
begin
  if exists (select from calendar_cosmetics) then raise exception 'Inventory leaked'; end if;
  begin
    perform calendar_cosmetic_inventory('00000000-0000-4000-8000-000000000001','sync');
    raise exception 'Wrong account accepted';
  exception when raise_exception then
    if sqlerrm not like 'Account changed%' then raise; end if;
  end;
  inventory := calendar_cosmetic_inventory(auth.uid(), 'sync','red',array['red']);
  if inventory->'owned_ids' <> '["green"]' or inventory->>'equipped_id' <> 'green' then
    raise exception 'Local preferences granted a free color';
  end if;
  begin
    perform calendar_cosmetic_inventory(auth.uid(), 'equip', 'red');
    raise exception 'Unowned color equipped';
  exception when raise_exception then
    if sqlerrm not like 'Check your owned%' then raise; end if;
  end;
  if has_function_privilege('anon','public.calendar_cosmetic_inventory(uuid,text,text,text[])','execute')
     or has_function_privilege('anon','public.complete_focus_session_with_disruptions(uuid,integer,integer)','execute') then
    raise exception 'Unauthenticated RPC access';
  end if;
end $$;
rollback;
