begin;

grant usage on schema public to authenticated;
grant select, insert, update, delete on public.events to authenticated;

alter table public.events enable row level security;

drop policy if exists "Users can update own events" on public.events;

create policy "Users can update own events"
on public.events
for update
to authenticated
using ((select auth.uid()) = user_id)
with check ((select auth.uid()) = user_id);

commit;
