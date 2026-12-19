grant usage on schema public to authenticated;

grant select, insert, update on table public.profiles to authenticated;

grant select, insert, update, delete on table public.tasks to authenticated;
