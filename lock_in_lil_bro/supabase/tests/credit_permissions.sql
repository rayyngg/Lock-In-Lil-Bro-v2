-- Included by database.sql inside its disposable transaction.
do $$
declare
  relation regclass;
begin
  foreach relation in array array['public.profiles'::regclass, 'public.credit_transactions'::regclass,
                                  'public.tasks'::regclass, 'public.focus_sessions'::regclass] loop
    if has_any_column_privilege('anon', relation, 'SELECT,INSERT,UPDATE,REFERENCES')
       or has_table_privilege('anon', relation, 'DELETE,TRUNCATE,TRIGGER')
       or has_table_privilege('authenticated', relation, 'TRUNCATE,TRIGGER')
       or not has_table_privilege('authenticated', relation, 'SELECT') then
      raise exception 'Incorrect grants for %', relation;
    end if;
  end loop;
  if has_column_privilege('authenticated','profiles','credits','INSERT')
     or has_table_privilege('authenticated','profiles','UPDATE,DELETE')
     or has_function_privilege('authenticated','reserve_legacy_cosmetic()','EXECUTE')
     or has_any_column_privilege('authenticated','credit_transactions','INSERT,UPDATE')
     or has_table_privilege('authenticated','credit_transactions','DELETE')
     or has_function_privilege('anon','complete_task_and_award(uuid)','EXECUTE')
     or has_function_privilege('anon','complete_focus_session_and_award(uuid,integer)','EXECUTE') then
    raise exception 'Balances and rewards must be server controlled';
  end if;
end $$;

set local role authenticated;
set local request.jwt.claim.sub = '00000000-0000-4000-8000-000000000001';
do $$
declare
  account public.profiles%rowtype;
  item uuid;
begin
  begin
    insert into profiles (id, credits) values (auth.uid(), 500);
    raise exception 'User supplied a starting balance';
  exception when insufficient_privilege then null;
  end;

  -- Exercise both automatic profile creation and the sign-up upsert shape.
  insert into profiles (id, email, username, current_device_id)
    values (auth.uid(), 'a@example.invalid', 'First', 'old');
  insert into profiles (id, email, username, avatar_url, avatar_path, current_device_id)
    values (auth.uid(), 'a@example.invalid', 'New', 'url', 'path', 'new')
    on conflict (id) do update set id = excluded.id, email = excluded.email,
      username = excluded.username, avatar_url = excluded.avatar_url,
      avatar_path = excluded.avatar_path, current_device_id = excluded.current_device_id
    returning * into strict account;
  if account.credits <> 0 or account.username <> 'New' or account.current_device_id <> 'new' then
    raise exception 'Profile creation or upsert failed';
  end if;
  update profiles set username = 'Student1', avatar_url = null, avatar_path = null
    where id = auth.uid() returning * into strict account;
  begin
    update profiles set credits = 500 where id = auth.uid();
    raise exception 'User changed their balance';
  exception when insufficient_privilege then null;
  end;
  begin
    insert into credit_transactions (user_id, amount, balance_after, reason)
      values (auth.uid(), 500, 500, 'task_completed');
    raise exception 'User created a reward record';
  exception when insufficient_privilege then null;
  end;

  begin
    update profiles set id = '00000000-0000-4000-8000-000000000002' where id = auth.uid();
    raise exception 'Upsert privileges let a user transfer a profile';
  exception when insufficient_privilege then null;
  end;

  -- New and old clients can create unpaid tasks. Only task details can change.
  insert into tasks (user_id, name, due_date, importance, estimated_minutes, is_completed, bro_coins_awarded)
    values (auth.uid(), 'Test', now(), 'medium', 15, false, 0) returning id into item;
  update tasks set name = 'Edited', due_date = now(), importance = 'high', estimated_minutes = 20
    where id = item;
  delete from tasks where id = item and name = 'Edited';
  if not found then raise exception 'Normal task edits or deletion failed'; end if;
  begin
    insert into tasks (name, due_date, estimated_minutes, bro_coins_awarded)
      values ('Test', now(), 15, 20);
    raise exception 'Prepaid task accepted';
  exception when insufficient_privilege then null;
  end;

  begin
    insert into focus_sessions(started_at, duration_seconds) values (now(), 1800);
    raise exception 'A session started with elapsed time';
  exception when insufficient_privilege then null;
  end;
  if has_column_privilege('authenticated','tasks','is_completed','UPDATE')
     or has_column_privilege('authenticated','tasks','bro_coins_awarded','UPDATE')
     or has_column_privilege('authenticated','focus_sessions','ended_at','INSERT,UPDATE')
     or has_column_privilege('authenticated','focus_sessions','bro_coins_awarded','INSERT,UPDATE')
     or has_column_privilege('authenticated','focus_sessions','created_at','INSERT,UPDATE') then
    raise exception 'Reward fields are writable';
  end if;
end $$;

set local request.jwt.claim.sub = '00000000-0000-4000-8000-000000000002';
insert into profiles (id, username) values (auth.uid(), 'Student2');
reset role;
