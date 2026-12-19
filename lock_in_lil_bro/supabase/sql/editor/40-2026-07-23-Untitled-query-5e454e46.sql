grant usage on schema public to service_role;

grant all on table public.user_activity_state to service_role;
grant all on table public.bro_productivity_insights to service_role;

grant select on table public.tasks to service_role;
grant select on table public.focus_sessions to service_role;
