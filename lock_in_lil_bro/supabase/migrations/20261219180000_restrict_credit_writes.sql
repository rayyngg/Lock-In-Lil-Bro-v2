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
