-- Use the outer transaction's stable now() for exact cutoff tests. Roll
-- these fixtures back so the account and shop tests keep their own balances.
savepoint reward_boundaries;

insert into credit_transactions(user_id, amount, balance_after, reason, created_at)
  select p.id, seed.amount, seed.balance, 'task_completed', now() - seed.age
  from profiles p cross join (values
    (10, 10, interval '24 hours'), (8, 18, interval '23 hours 59 minutes 59 seconds')
  ) seed(amount, balance, age) where p.username = 'Student1';
update profiles set credits = 18 where username = 'Student1';

-- Prepare focus sessions as the test owner. Clients cannot set created_at.
insert into focus_sessions (user_id, started_at, created_at)
  select p.id, now() - age, now() - age from profiles p
  cross join unnest(array[interval '1799.999 seconds', interval '1859.999 seconds',
                          interval '1 hour', interval '2 hours']) as age
  where p.username = 'Student1';

-- The second account has 31 full minutes since its previous reward.
insert into focus_sessions(user_id, started_at, created_at)
  select id, now() - interval '1 hour', now() - interval '1 hour'
    from profiles where username = 'Student2';
insert into credit_transactions(user_id, amount, balance_after, reason, created_at)
  select id, 30, 30, 'focus_session_completed', now() - interval '31 minutes 10 seconds'
    from profiles where username = 'Student2';
update profiles set credits = 30 where username = 'Student2';

set local role authenticated;
set local request.jwt.claim.sub = '00000000-0000-4000-8000-000000000001';
do $$
declare
  item uuid;
  result record;
  session_id uuid;
  payment jsonb;
begin
  -- A claimed duration and a user-provided start cannot create elapsed time.
  insert into focus_sessions(started_at) values (now() - interval '1 year') returning id into session_id;
  select * into strict result from complete_focus_session_and_award(session_id, 86400);
  if result.duration_seconds <> 0 or result.credits_awarded <> 0 then
    raise exception 'Backdated focus earned credit';
  end if;
  select id into strict session_id from focus_sessions where created_at = now() - interval '1799.999 seconds';
  payment := complete_focus_session_with_disruptions(session_id, 1800, 1);
  if not payment @> '{"duration_seconds":1799,"credits_awarded":0}' then
    raise exception 'Fractional elapsed seconds rounded up to the reward threshold';
  end if;

  select id into strict session_id from focus_sessions where created_at = now() - interval '1 hour';
  payment := complete_focus_session_with_disruptions(session_id, 1799, 0);
  if not payment @> '{"duration_seconds":1799,"credits_awarded":0}' then
    raise exception 'Delay saving a short session inflated its duration';
  end if;
  select id into strict session_id from focus_sessions where created_at = now() - interval '1859.999 seconds';
  select * into strict result from complete_focus_session_and_award(session_id, 2147483647);
  if result.duration_seconds <> 1859 or result.credits_awarded <> 30 or result.total_credits <> 48 then
    raise exception 'Focus payout exceeded full minutes since server creation';
  end if;
  select id into strict session_id from focus_sessions where created_at = now() - interval '2 hours';
  payment := complete_focus_session_with_disruptions(session_id, 7200, 0);
  if not payment @> '{"duration_seconds":7200,"credits_awarded":0,"total_credits":48}' then
    raise exception 'Overlapping focus time paid twice';
  end if;

  insert into tasks(name, due_date, estimated_minutes) values ('On time', now(), 5) returning id into item;
  select * into strict result from complete_task_and_award(item);
  if result.credits_awarded <> 1 or result.total_credits <> 49 then
    raise exception 'Exact deadline, expired payments or focus earnings incorrectly affected task cap';
  end if;
  delete from tasks where id = item;
  insert into tasks(name, due_date, estimated_minutes)
    values ('Far future', now() + interval '100 years', 240) returning id into item;
  select * into strict result from complete_task_and_award(item);
  if result.credits_awarded <> 1 or result.total_credits <> 50 then
    raise exception 'A distant deadline changed the fixed tenth coin';
  end if;
  insert into tasks(name, due_date, estimated_minutes)
    values ('Capped', now() + interval '1 hour', 30) returning id into item;
  select * into strict result from complete_task_and_award(item);
  if result.credits_awarded <> 0 or result.bro_coins_awarded <> 0 or result.total_credits <> 50
     or not result.is_completed or (select amount from credit_transactions where task_id = item) is distinct from 0 then
    raise exception 'A deleted task reset the cap or a capped completion was lost';
  end if;
  perform set_config('test.capped_task', item::text, true);
end $$;

set local request.jwt.claim.sub = '00000000-0000-4000-8000-000000000002';
do $$
declare
  item uuid;
  result record;
begin
  begin
    perform complete_task_and_award(current_setting('test.capped_task')::uuid);
    raise exception 'Cross-account completion allowed';
  exception when raise_exception then
    if sqlerrm not like 'Task not found%' then raise; end if;
  end;
  insert into tasks(name, due_date, estimated_minutes)
    values ('Independent cap', now() + interval '1 second', 30) returning id into item;
  select * into strict result from complete_task_and_award(item);
  if result.credits_awarded <> 1 or result.total_credits <> 31 then
    raise exception 'Task cap crossed accounts or excluded near deadlines';
  end if;
  select * into strict result from complete_focus_session_and_award(
    (select id from focus_sessions), 3600);
  if result.duration_seconds <> 3600 or result.credits_awarded <> 31 or result.total_credits <> 62 then
    raise exception 'Partial overlap changed history or paid the wrong number of full minutes';
  end if;
end $$;
rollback to reward_boundaries;
release savepoint reward_boundaries;
