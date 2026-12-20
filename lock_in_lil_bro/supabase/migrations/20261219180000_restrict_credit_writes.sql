-- Replace the default table-wide grants. Narrow column grants alone cannot
-- override table-wide INSERT or UPDATE. Keep existing owner policies in force.
revoke all on table public.profiles, public.credit_transactions,
  public.tasks, public.focus_sessions from public, anon, authenticated;

grant select on table public.profiles, public.credit_transactions,
  public.tasks, public.focus_sessions to authenticated;

-- PostgREST sign-up upserts assign id = excluded.id on conflict. RLS checks
-- that both the existing and resulting profile belong to auth.uid().
grant insert (id, email, username, avatar_url, avatar_path, current_device_id),
      update (id, email, username, avatar_url, avatar_path, current_device_id)
  on public.profiles to authenticated;

-- Older clients send explicit zero values on creation. Accept only defaults,
-- never allow a client to reopen a paid item or edit its payout.
grant insert (user_id, name, due_date, importance, estimated_minutes, is_completed, bro_coins_awarded),
      update (name, due_date, importance, estimated_minutes), delete
  on public.tasks to authenticated;
create policy "Tasks start unpaid" on public.tasks as restrictive
  for insert to authenticated
  with check (not is_completed and bro_coins_awarded = 0);

-- The disruption wrapper runs as the caller and needs this one column before
-- the existing security-definer reward function closes the session.
grant insert (user_id, started_at, duration_seconds), update (disruption_count)
  on public.focus_sessions to authenticated;
create policy "Focus sessions start at zero" on public.focus_sessions as restrictive
  for insert to authenticated with check (duration_seconds = 0);
create policy "Only active sessions accept disruptions" on public.focus_sessions as restrictive
  for update to authenticated using (ended_at is null)
  with check (ended_at is null and disruption_count >= 0);

-- A hosted project may also have explicit anon grants in addition to PUBLIC.
revoke execute on function public.complete_task_and_award(uuid),
  public.complete_focus_session_and_award(uuid,integer),
  public.complete_focus_session_with_disruptions(uuid,integer,integer),
  public.calendar_cosmetic_inventory(uuid,text,text,text[]) from public, anon;

-- Keep the existing RPC signature and grants, but restore a newly imported
-- selection even if the inventory was created by a previous legacy payment.
create or replace function public.calendar_cosmetic_inventory(
  p_account_id uuid, p_action text, p_id text default null,
  p_legacy_ids text[] default '{}'
) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  account_id constant uuid := auth.uid();
  colors constant text[] := array['red','blue','royal-purple','yellow'];
  price constant integer := 500;
  inventory public.calendar_cosmetics%rowtype;
  balance integer;
  spent bigint;
  color text;
begin
  if account_id is null or account_id is distinct from p_account_id then
    raise exception 'Account changed. Reopen the shop.';
  end if;
  -- Serialize purchases with other purchases and with rewards for this account.
  select credits into strict balance from public.profiles where id = account_id for update;
  select * into inventory from public.calendar_cosmetics where user_id = account_id;
  if not found then
    -- Old builds only spent coins on 500-coin colors. Infer the number once,
    -- never the identity of a color, and only for exact, plausible amounts.
    select coalesce(sum(amount), 0) - balance into spent
      from public.credit_transactions where user_id = account_id;
    insert into public.calendar_cosmetics(user_id, restores_remaining)
      values (account_id, case when spent between price and price * cardinality(colors)
        and spent % price = 0 then spent / price else 0 end)
      returning * into inventory;
  end if;

  if p_action = 'sync' then
    -- Preferences identify old colors but cannot increase the allowance.
    foreach color in array colors loop
      if inventory.restores_remaining > 0 and color = any(p_legacy_ids)
          and not color = any(inventory.owned_ids) then
        inventory.owned_ids := array_append(inventory.owned_ids, color);
        inventory.restores_remaining := inventory.restores_remaining - 1;
        -- A legacy debit may have initialized the inventory before upgrade.
        -- Honor the local selection only while importing that color. Already
        -- synced preferences must not overwrite a later device's choice.
        if color = p_id then inventory.equipped_id := color; end if;
      end if;
    end loop;
  elsif p_action in ('purchase', 'equip', 'restore') then
    if p_id is null or (p_id <> 'green' and not p_id = any(colors)) then
      raise exception 'Unknown cosmetic.';
    end if;
    if not p_id = any(inventory.owned_ids) then
      if p_action = 'restore' and inventory.restores_remaining > 0 then
        inventory.restores_remaining := inventory.restores_remaining - 1;
      elsif p_action = 'purchase' and inventory.restores_remaining = 0 then
        if balance < price then
          raise exception 'You need % more Bro Coins.', price - balance;
        end if;
        balance := balance - price;
        update public.profiles set credits = balance, updated_at = now() where id = account_id;
      else
        raise exception 'Check your owned colors and available restores before continuing.';
      end if;
      inventory.owned_ids := array_append(inventory.owned_ids, p_id);
    end if;
    inventory.equipped_id := p_id;
  else
    raise exception 'Unknown cosmetic action.';
  end if;

  update public.calendar_cosmetics
    set owned_ids = inventory.owned_ids, equipped_id = inventory.equipped_id,
        restores_remaining = inventory.restores_remaining
    where user_id = account_id and calendar_cosmetics is distinct from inventory;
  return to_jsonb(inventory) || jsonb_build_object('credits', balance);
end;
$$;

-- The original V2 shop PATCHes just credits, matching both user ID and
-- previous balance. The payload never contains a color. Reserve one paid
-- restore in the same transaction, even for accounts already using the RPC.
create function public.reserve_legacy_cosmetic()
returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if old.id is distinct from auth.uid()
     or old.credits < 500
     or new.credits is distinct from old.credits - 500
     or (to_jsonb(new) - 'credits') is distinct from (to_jsonb(old) - 'credits') then
    raise exception 'Invalid shop payment' using errcode = '42501';
  end if;

  -- BEFORE UPDATE still sees the original balance. This initializes the
  -- inventory once, including purchases predating this compatibility path.
  if not exists (select from public.calendar_cosmetics where user_id = old.id) then
    perform public.calendar_cosmetic_inventory(old.id, 'sync');
  end if;

  -- The free green color is included in owned_ids. Never sell a fifth
  -- paid color, including when some purchases are still awaiting restore.
  update public.calendar_cosmetics
    set restores_remaining = restores_remaining + 1
    where user_id = old.id and cardinality(owned_ids) + restores_remaining < 5;
  if not found then
    -- Every color is already paid for. Return the unchanged balance so an
    -- old device missing preferences can activate the color without a debit.
    return old;
  end if;

  new.updated_at := now();
  return new;
end;
$$;
revoke all on function public.reserve_legacy_cosmetic() from public, anon, authenticated;

-- WHEN is evaluated under the role issuing the UPDATE, before entering
-- the definer trigger. Reward and inventory RPCs update as their owner.
create trigger guard_legacy_shop_payment
  before update of credits on public.profiles
  for each row when (current_user = 'authenticated')
  execute function public.reserve_legacy_cosmetic();

grant update (credits) on public.profiles to authenticated;
