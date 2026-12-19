alter table public.focus_sessions
alter column id set default gen_random_uuid();

alter table public.focus_sessions
alter column started_at set not null;

alter table public.focus_sessions
alter column duration_seconds set default 0;

update public.focus_sessions
set duration_seconds = 0
where duration_seconds is null;
