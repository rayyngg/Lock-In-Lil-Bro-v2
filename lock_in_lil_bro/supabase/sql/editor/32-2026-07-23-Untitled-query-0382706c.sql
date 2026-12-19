create or replace function public.touch_user_activity(p_user_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if p_user_id is null then
    return;
  end if;

  insert into public.user_activity_state (
    user_id,
    activity_updated_at,
    created_at
  )
  values (
    p_user_id,
    now(),
    now()
  )
  on conflict (user_id)
  do update set
    activity_updated_at = excluded.activity_updated_at;
end;
$$;
