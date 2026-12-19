-- One inventory per account. Only the RPC can spend coins or grant colors.
create table public.calendar_cosmetics (
  user_id uuid primary key references auth.users(id) on delete cascade,
  owned_ids text[] not null default '{green}'
    check (owned_ids <@ array['green','red','blue','royal-purple','yellow']
           and 'green' = any(owned_ids)),
  equipped_id text not null default 'green' check (equipped_id = any(owned_ids)),
  restores_remaining integer not null default 0 check (restores_remaining between 0 and 4)
);
alter table public.calendar_cosmetics enable row level security;
revoke all on public.calendar_cosmetics from public, anon, authenticated;
grant select on public.calendar_cosmetics to authenticated;
create policy "Read own calendar cosmetics" on public.calendar_cosmetics
  for select to authenticated using (user_id = (select auth.uid()));

create function public.calendar_cosmetic_inventory(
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
  first_sync boolean;
begin
  if account_id is null or account_id is distinct from p_account_id then
    raise exception 'Account changed. Reopen the shop.';
  end if;
  -- Serialize purchases with other purchases and with rewards for this account.
  select credits into strict balance from public.profiles where id = account_id for update;
  select * into inventory from public.calendar_cosmetics where user_id = account_id;
  first_sync := not found;
  if first_sync then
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
      end if;
    end loop;
    if first_sync and p_id = any(inventory.owned_ids) then
      inventory.equipped_id := p_id;
    end if;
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
revoke all on function public.calendar_cosmetic_inventory(uuid,text,text,text[]) from public, anon;
grant execute on function public.calendar_cosmetic_inventory(uuid,text,text,text[]) to authenticated;

-- Keep the existing reward RPC available for old builds. The count and award
-- commit together, and a retry after a lost response cannot rewrite history.
create function public.complete_focus_session_with_disruptions(
  p_session_id uuid, p_duration_seconds integer, p_disruption_count integer
) returns jsonb
language plpgsql security invoker set search_path = '' as $$
declare
  result jsonb;
  disruptions integer;
begin
  if p_disruption_count is null or p_disruption_count < 0 then
    raise exception 'Invalid disruption count.';
  end if;
  update public.focus_sessions set disruption_count = p_disruption_count
    where id = p_session_id and user_id = auth.uid() and ended_at is null
      and disruption_count < p_disruption_count;
  select to_jsonb(reward) into strict result
    from public.complete_focus_session_and_award(p_session_id, p_duration_seconds) reward;
  select disruption_count into strict disruptions from public.focus_sessions
    where id = p_session_id and user_id = auth.uid();
  return result || jsonb_build_object('disruption_count', disruptions);
end;
$$;
revoke all on function public.complete_focus_session_with_disruptions(uuid,integer,integer) from public, anon;
grant execute on function public.complete_focus_session_with_disruptions(uuid,integer,integer) to authenticated;
