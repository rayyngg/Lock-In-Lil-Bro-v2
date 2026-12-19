create or replace function public.touch_activity_from_events()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  affected_user_id uuid;
begin
  affected_user_id := coalesce(new.user_id, old.user_id);

  perform public.touch_user_activity(affected_user_id);

  return coalesce(new, old);
end;
$$;

drop trigger if exists trg_touch_activity_from_events on public.events;

create trigger trg_touch_activity_from_events
after insert or update or delete on public.events
for each row
execute function public.touch_activity_from_events();
