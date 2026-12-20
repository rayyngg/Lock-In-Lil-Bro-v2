-- Emulate the compare-and-set used by V2 before calendar_cosmetic_inventory.
savepoint legacy_shop;
update profiles set credits = 2500;
insert into credit_transactions(user_id, amount, balance_after, reason)
  select id, 3000, 3000, 'task_completed' from profiles where username = 'Student1';

set local role authenticated;
set local request.jwt.claim.sub = '00000000-0000-4000-8000-000000000001';
do $$
declare
  balance integer;
  inventory jsonb;
begin
  update profiles set credits = 2000 where id = auth.uid() and credits = 2500
    returning credits into strict balance;
  if balance <> 2000 then raise exception 'Legacy shop returned wrong balance'; end if;
  update profiles set credits = 2000 where id = auth.uid() and credits = 2500;
  if found then raise exception 'A stale compare-and-set matched'; end if;
  if (select restores_remaining from calendar_cosmetics) is distinct from 2 then
    raise exception 'Old and new purchases were not recorded exactly once';
  end if;
  inventory := calendar_cosmetic_inventory(auth.uid(), 'sync', 'red', array['green','blue','red']);
  if not inventory @> '{"owned_ids":["red","blue"],"equipped_id":"red","credits":2000,"restores_remaining":0}' then
    raise exception 'Upgrade lost previous colors or equipped choice: %', inventory;
  end if;

  -- A current RPC purchase must not also mint a pending restore.
  inventory := calendar_cosmetic_inventory(auth.uid(), 'purchase', 'yellow');
  if not inventory @> '{"credits":1500,"restores_remaining":0,"equipped_id":"yellow"}' then
    raise exception 'Current shop purchase was intercepted';
  end if;
  inventory := calendar_cosmetic_inventory(auth.uid(), 'sync', 'red', array['red','blue']);
  if inventory->>'equipped_id' <> 'yellow' then raise exception 'Stale device changed theme'; end if;

  -- A legacy device buys after the account has synced. The color ID is lost
  -- if that device never upgrades, but the purchase remains redeemable.
  update profiles set credits = 1000 where id = auth.uid() and credits = 1500
    returning credits into strict balance;
  inventory := calendar_cosmetic_inventory(auth.uid(), 'sync');
  if not inventory @> '{"credits":1000,"restores_remaining":1}' then
    raise exception 'Payment after sync lost its restore';
  end if;
  update profiles set credits = 500 where id = auth.uid() and credits = 1000
    returning credits into strict balance;
  if balance <> 1000 then raise exception 'Fifth color charged'; end if;
  inventory := calendar_cosmetic_inventory(auth.uid(), 'restore', 'royal-purple');
  if not inventory @> '{"credits":1000,"restores_remaining":0,"equipped_id":"royal-purple"}'
     or jsonb_array_length(inventory->'owned_ids') <> 5 then
    raise exception 'Lost-device recovery changed the balance or inventory';
  end if;
end $$;

set local request.jwt.claim.sub = '00000000-0000-4000-8000-000000000002';
do $$
declare
  proposed integer;
  inventory jsonb;
begin
  -- Only the exact price can be deducted, with no other changes.
  foreach proposed in array array[3000, 2500, 2499, 2001, 1999, 1500, 0, -1, null] loop
    begin
      update profiles set credits = proposed where id = auth.uid();
      raise exception 'Invalid balance accepted: %', proposed;
    exception when insufficient_privilege then null;
    end;
  end loop;
  begin
    update profiles set credits = 2000, username = 'Mixed' where id = auth.uid();
    raise exception 'Combined profile and balance edit accepted';
  exception when insufficient_privilege then null;
  end;
  update profiles set credits = 500 where id = '00000000-0000-4000-8000-000000000001';
  if found then raise exception 'Another account was charged'; end if;
  if exists(select from calendar_cosmetics) or (select credits from profiles) <> 2500 then
    raise exception 'Rejected update had side effects';
  end if;

  -- An account can start with a balance that has no historical ledger.
  -- The new payment must still buy exactly one color.
  update profiles set credits = 2000 where id = auth.uid() and credits = 2500;
  inventory := calendar_cosmetic_inventory(auth.uid(), 'sync', 'blue', array['blue']);
  if not inventory @> '{"credits":2000,"owned_ids":["blue"],"equipped_id":"blue","restores_remaining":0}' then
    raise exception 'Legacy purchase without historical earnings failed';
  end if;
end $$;
reset role;
update profiles set credits = 500 where username = 'Student2';
set local role authenticated;
do $$
declare
  balance integer;
begin
  update profiles set credits = 0 where id = auth.uid() and credits = 500
    returning credits into strict balance;
  if balance <> 0 or (select restores_remaining from calendar_cosmetics) <> 1 then
    raise exception 'Exact-price purchase failed';
  end if;
  begin
    update profiles set credits = -500 where id = auth.uid();
    raise exception 'Insufficient funds accepted';
  exception when insufficient_privilege then null;
  end;
end $$;
rollback to legacy_shop;
release savepoint legacy_shop;
