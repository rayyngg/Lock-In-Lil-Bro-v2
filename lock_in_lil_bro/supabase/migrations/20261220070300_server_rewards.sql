-- Serialize reward decisions with other completions and shop purchases for
-- the same account. The item, ledger entry and balance commit together.
create or replace function public.complete_task_and_award(p_task_id uuid)
returns table (
  id uuid, user_id uuid, name text, due_date timestamptz, importance text,
  estimated_minutes integer, is_completed boolean, created_at timestamptz,
  completed_at timestamptz, bro_coins_awarded integer, credits_awarded integer,
  total_credits integer
)
language plpgsql security definer set search_path = '' as $$
declare
  account_id constant uuid := auth.uid();
  item public.tasks%rowtype;
  balance integer;
  award integer := 0;
begin
  if account_id is null then raise exception 'Not authenticated'; end if;
  select p.credits into strict balance from public.profiles p
    where p.id = account_id for update;
  select t.* into item from public.tasks t
    where t.id = p_task_id and t.user_id = account_id for update;
  if not found then raise exception 'Task not found or not owned by current user'; end if;

  if not item.is_completed then
    -- Exact deadline qualifies. Spending coins or deleting a task does not
    -- reset the rolling limit. A payment exactly 24 hours old has expired.
    if now() <= item.due_date and (
      select coalesce(sum(c.amount), 0) from public.credit_transactions c
      where c.user_id = account_id and c.reason = 'task_completed'
        and c.created_at > now() - interval '24 hours'
    ) < 10 then
      award := 1;
    end if;

    update public.tasks t set is_completed = true, completed_at = now(),
      bro_coins_awarded = award where t.id = item.id returning t.* into item;
    balance := balance + award;
    if award > 0 then
      update public.profiles p set credits = balance, updated_at = now() where p.id = account_id;
    end if;
    insert into public.credit_transactions(user_id, amount, balance_after, reason, task_id, description)
      values (account_id, award, balance, 'task_completed', item.id, 'Completed task: ' || item.name);
  end if;

  return query select item.id, item.user_id, item.name, item.due_date,
    item.importance, item.estimated_minutes, item.is_completed, item.created_at,
    item.completed_at, item.bro_coins_awarded, award, balance;
end;
$$;

-- One transaction handles both the session and its disruptions. Do not take
-- an activity-trigger lock before the account lock on either focus RPC path.
create or replace function public.complete_focus_session_with_disruptions(
  p_session_id uuid, p_duration_seconds integer, p_disruption_count integer
) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  account_id constant uuid := auth.uid();
  session_row public.focus_sessions%rowtype;
  balance integer;
  duration integer;
  last_payment timestamptz;
  eligible_seconds integer;
  award integer := 0;
begin
  if account_id is null then raise exception 'Not authenticated'; end if;
  if p_disruption_count is null or p_disruption_count < 0 then
    raise exception 'Invalid disruption count.';
  end if;

  select p.credits into strict balance from public.profiles p
    where p.id = account_id for update;
  select s.* into session_row from public.focus_sessions s
    where s.id = p_session_id and s.user_id = account_id for update;
  if not found then raise exception 'Focus session not found or not owned by current user'; end if;

  if session_row.ended_at is null then
    -- created_at is server assigned and protected by the credit grants.
    -- The device may shorten the interval (setup time, delayed save or retry)
    -- but cannot extend it with a changed clock or a backdated started_at.
    duration := greatest(0, least(coalesce(p_duration_seconds, 0),
      floor(extract(epoch from (now() - session_row.created_at)))))::integer;

    -- Overlapping devices share one earning clock. Preserve the actual
    -- session duration in history even when some time was already rewarded.
    select max(c.created_at) into last_payment from public.credit_transactions c
      where c.user_id = account_id and c.reason = 'focus_session_completed' and c.amount > 0;
    eligible_seconds := least(duration, greatest(0,
      floor(extract(epoch from (now() - coalesce(last_payment, session_row.created_at))))))::integer;
    if eligible_seconds >= 1800 then award := eligible_seconds / 60; end if;

    update public.focus_sessions s set ended_at = now(), duration_seconds = duration,
      disruption_count = greatest(s.disruption_count, p_disruption_count), bro_coins_awarded = award
      where s.id = session_row.id returning s.* into session_row;
    balance := balance + award;
    if award > 0 then
      update public.profiles p set credits = balance, updated_at = now() where p.id = account_id;
    end if;
    insert into public.credit_transactions(user_id, amount, balance_after, reason, focus_session_id, description)
      values (account_id, award, balance, 'focus_session_completed', session_row.id, 'Completed focus session');
  end if;

  return to_jsonb(session_row) || jsonb_build_object('credits_awarded', award, 'total_credits', balance);
end;
$$;

-- Preserve the old table-shaped response without keeping a second payout path.
create or replace function public.complete_focus_session_and_award(
  p_session_id uuid, p_duration_seconds integer
) returns table (
  id uuid, user_id uuid, started_at timestamptz, ended_at timestamptz,
  duration_seconds integer, created_at timestamptz, bro_coins_awarded integer,
  credits_awarded integer, total_credits integer
)
language sql security invoker set search_path = '' as $$
  select * from jsonb_to_record(
    public.complete_focus_session_with_disruptions(p_session_id, p_duration_seconds, 0)
  ) as r(id uuid, user_id uuid, started_at timestamptz, ended_at timestamptz,
    duration_seconds integer, created_at timestamptz, bro_coins_awarded integer,
    credits_awarded integer, total_credits integer);
$$;

-- CREATE OR REPLACE retains the RPC grants from the preceding migration.
revoke update (disruption_count) on public.focus_sessions from authenticated;
drop policy "Only active sessions accept disruptions" on public.focus_sessions;
