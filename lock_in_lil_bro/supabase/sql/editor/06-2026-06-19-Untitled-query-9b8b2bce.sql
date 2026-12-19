delete from public.focus_sessions
where id is null
   or started_at is null;
