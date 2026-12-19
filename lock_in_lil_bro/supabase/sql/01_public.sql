-- Snapshot from 2026-12-19 for a fresh Supabase database only.
-- The linked project already contains these objects. Do not replay there.
-- Managed supabase_admin defaults and psql-only commands are omitted.
--
-- PostgreSQL database dump
--


-- Dumped from database version 17.6
-- Dumped by pg_dump version 18.4

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET transaction_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Name: public; Type: SCHEMA; Schema: -; Owner: -
--

CREATE SCHEMA IF NOT EXISTS public;


--
-- Name: SCHEMA public; Type: COMMENT; Schema: -; Owner: -
--

COMMENT ON SCHEMA public IS 'standard public schema';


--
-- Name: complete_focus_session_and_award(uuid, integer); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.complete_focus_session_and_award(p_session_id uuid, p_duration_seconds integer) RETURNS TABLE(id uuid, user_id uuid, started_at timestamp with time zone, ended_at timestamp with time zone, duration_seconds integer, created_at timestamp with time zone, bro_coins_awarded integer, credits_awarded integer, total_credits integer)
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public'
    AS $$
declare
  v_session public.focus_sessions%rowtype;
  v_duration integer := 0;
  v_award integer := 0;
  v_total integer := 0;
begin
  if auth.uid() is null then
    raise exception 'Not authenticated';
  end if;

  v_duration := greatest(0, coalesce(p_duration_seconds, 0));

  select *
  into v_session
  from public.focus_sessions
  where focus_sessions.id = p_session_id
    and focus_sessions.user_id = auth.uid()
  for update;

  if not found then
    raise exception 'Focus session not found or not owned by current user';
  end if;

  -- If already ended, do not award again.
  if v_session.ended_at is not null then
    select coalesce(credits, 0)
    into v_total
    from public.profiles
    where profiles.id = auth.uid();

    return query
    select
      v_session.id,
      v_session.user_id,
      v_session.started_at,
      v_session.ended_at,
      v_session.duration_seconds,
      v_session.created_at,
      v_session.bro_coins_awarded,
      0,
      coalesce(v_total, 0);

    return;
  end if;

  -- Successful focus session: 30 minutes or more.
  -- 1 coin per full minute.
  if v_duration >= 1800 then
    v_award := floor(v_duration / 60)::integer;
  else
    v_award := 0;
  end if;

  update public.focus_sessions
  set
    ended_at = now(),
    duration_seconds = v_duration,
    bro_coins_awarded = v_award
  where focus_sessions.id = p_session_id
    and focus_sessions.user_id = auth.uid()
  returning *
  into v_session;

  update public.profiles
  set
    credits = coalesce(credits, 0) + v_award,
    updated_at = now()
  where profiles.id = auth.uid()
  returning credits
  into v_total;

  if v_total is null then
    raise exception 'Profile not found for current user';
  end if;

  insert into public.credit_transactions (
    user_id,
    amount,
    balance_after,
    reason,
    focus_session_id,
    description
  )
  values (
    auth.uid(),
    v_award,
    v_total,
    'focus_session_completed',
    p_session_id,
    'Completed focus session'
  )
  on conflict do nothing;

  return query
  select
    v_session.id,
    v_session.user_id,
    v_session.started_at,
    v_session.ended_at,
    v_session.duration_seconds,
    v_session.created_at,
    v_session.bro_coins_awarded,
    v_award,
    v_total;
end;
$$;


--
-- Name: complete_task_and_award(uuid); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.complete_task_and_award(p_task_id uuid) RETURNS TABLE(id uuid, user_id uuid, name text, due_date timestamp with time zone, importance text, estimated_minutes integer, is_completed boolean, created_at timestamp with time zone, completed_at timestamp with time zone, bro_coins_awarded integer, credits_awarded integer, total_credits integer)
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public'
    AS $$
declare
  v_task public.tasks%rowtype;
  v_award integer := 0;
  v_total integer := 0;
begin
  if auth.uid() is null then
    raise exception 'Not authenticated';
  end if;

  select *
  into v_task
  from public.tasks
  where tasks.id = p_task_id
    and tasks.user_id = auth.uid()
  for update;

  if not found then
    raise exception 'Task not found or not owned by current user';
  end if;

  -- If already completed, do not award again.
  if v_task.is_completed = true then
    select coalesce(credits, 0)
    into v_total
    from public.profiles
    where profiles.id = auth.uid();

    return query
    select
      v_task.id,
      v_task.user_id,
      v_task.name,
      v_task.due_date,
      v_task.importance,
      v_task.estimated_minutes,
      v_task.is_completed,
      v_task.created_at,
      v_task.completed_at,
      v_task.bro_coins_awarded,
      0,
      coalesce(v_total, 0);

    return;
  end if;

  -- 1 coin per 5 full minutes before deadline.
  -- Overdue tasks earn 0.
  v_award :=
    greatest(
      0,
      floor(extract(epoch from (v_task.due_date - now())) / 300)::integer
    );

  update public.tasks
  set
    is_completed = true,
    completed_at = now(),
    bro_coins_awarded = v_award
  where tasks.id = p_task_id
    and tasks.user_id = auth.uid()
  returning *
  into v_task;

  update public.profiles
  set
    credits = coalesce(credits, 0) + v_award,
    updated_at = now()
  where profiles.id = auth.uid()
  returning credits
  into v_total;

  if v_total is null then
    raise exception 'Profile not found for current user';
  end if;

  insert into public.credit_transactions (
    user_id,
    amount,
    balance_after,
    reason,
    task_id,
    description
  )
  values (
    auth.uid(),
    v_award,
    v_total,
    'task_completed',
    p_task_id,
    'Completed task: ' || v_task.name
  )
  on conflict do nothing;

  return query
  select
    v_task.id,
    v_task.user_id,
    v_task.name,
    v_task.due_date,
    v_task.importance,
    v_task.estimated_minutes,
    v_task.is_completed,
    v_task.created_at,
    v_task.completed_at,
    v_task.bro_coins_awarded,
    v_award,
    v_total;
end;
$$;


--
-- Name: touch_activity_from_events(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.touch_activity_from_events() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public'
    AS $$
declare
  affected_user_id uuid;
begin
  affected_user_id := coalesce(new.user_id, old.user_id);

  perform public.touch_user_activity(affected_user_id);

  return coalesce(new, old);
end;
$$;


--
-- Name: touch_activity_from_focus_sessions(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.touch_activity_from_focus_sessions() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public'
    AS $$
declare
  affected_user_id uuid;
begin
  affected_user_id := coalesce(new.user_id, old.user_id);

  perform public.touch_user_activity(affected_user_id);

  return coalesce(new, old);
end;
$$;


--
-- Name: touch_activity_from_tasks(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.touch_activity_from_tasks() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public'
    AS $$
declare
  affected_user_id uuid;
begin
  affected_user_id := coalesce(new.user_id, old.user_id);

  perform public.touch_user_activity(affected_user_id);

  return coalesce(new, old);
end;
$$;


--
-- Name: touch_user_activity(uuid); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.touch_user_activity(p_user_id uuid) RETURNS void
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public'
    AS $$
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


SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: ai_task_plans; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.ai_task_plans (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid NOT NULL,
    big_task_title text NOT NULL,
    task_details text,
    user_known_steps text,
    total_estimated_minutes integer DEFAULT 60 NOT NULL,
    plan_json jsonb NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT ai_task_plans_total_estimated_minutes_check CHECK ((total_estimated_minutes > 0))
);


--
-- Name: bro_productivity_insights; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.bro_productivity_insights (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid NOT NULL,
    period_start timestamp with time zone NOT NULL,
    period_end timestamp with time zone NOT NULL,
    generated_at timestamp with time zone DEFAULT now() NOT NULL,
    metrics jsonb DEFAULT '{}'::jsonb NOT NULL,
    insight jsonb DEFAULT '{}'::jsonb NOT NULL,
    activity_updated_at timestamp with time zone
);


--
-- Name: credit_transactions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.credit_transactions (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid NOT NULL,
    amount integer NOT NULL,
    balance_after integer NOT NULL,
    reason text NOT NULL,
    task_id uuid,
    focus_session_id uuid,
    description text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT credit_transactions_amount_check CHECK ((amount >= 0)),
    CONSTRAINT credit_transactions_balance_after_check CHECK ((balance_after >= 0)),
    CONSTRAINT credit_transactions_reason_check CHECK ((reason = ANY (ARRAY['task_completed'::text, 'focus_session_completed'::text])))
);


--
-- Name: events; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.events (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid NOT NULL,
    profile_id uuid NOT NULL,
    name character varying(255) NOT NULL,
    event_date timestamp without time zone NOT NULL,
    created_at timestamp without time zone DEFAULT now(),
    updated_at timestamp without time zone DEFAULT now(),
    importance text DEFAULT 'medium'::text NOT NULL,
    CONSTRAINT events_importance_check CHECK ((importance = ANY (ARRAY['low'::text, 'medium'::text, 'high'::text])))
);


--
-- Name: focus_sessions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.focus_sessions (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid DEFAULT auth.uid() NOT NULL,
    started_at timestamp with time zone NOT NULL,
    ended_at timestamp with time zone,
    duration_seconds integer DEFAULT 0 NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    bro_coins_awarded integer DEFAULT 0 NOT NULL,
    disruption_count integer DEFAULT 0 NOT NULL,
    CONSTRAINT focus_sessions_bro_coins_awarded_nonnegative CHECK ((bro_coins_awarded >= 0))
);


--
-- Name: profiles; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.profiles (
    id uuid NOT NULL,
    display_name text,
    credits integer DEFAULT 0 NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    email text,
    username text,
    avatar_url text,
    avatar_path text,
    current_device_id text,
    CONSTRAINT profiles_credits_nonnegative CHECK ((credits >= 0))
);


--
-- Name: tasks; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.tasks (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid DEFAULT auth.uid() NOT NULL,
    name text NOT NULL,
    due_date timestamp with time zone NOT NULL,
    importance text DEFAULT 'medium'::text NOT NULL,
    estimated_minutes integer NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    is_completed boolean DEFAULT false NOT NULL,
    completed_at timestamp with time zone,
    bro_coins_awarded integer DEFAULT 0 NOT NULL,
    CONSTRAINT tasks_bro_coins_awarded_nonnegative CHECK ((bro_coins_awarded >= 0)),
    CONSTRAINT tasks_estimated_minutes_check CHECK ((estimated_minutes > 0)),
    CONSTRAINT tasks_importance_check CHECK ((importance = ANY (ARRAY['low'::text, 'medium'::text, 'high'::text])))
);


--
-- Name: user_activity_state; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.user_activity_state (
    user_id uuid NOT NULL,
    activity_updated_at timestamp with time zone DEFAULT now() NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: user_devices; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.user_devices (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid NOT NULL,
    device_id text NOT NULL,
    platform text,
    last_login_at timestamp with time zone DEFAULT now() NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: ai_task_plans ai_task_plans_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ai_task_plans
    ADD CONSTRAINT ai_task_plans_pkey PRIMARY KEY (id);


--
-- Name: bro_productivity_insights bro_productivity_insights_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bro_productivity_insights
    ADD CONSTRAINT bro_productivity_insights_pkey PRIMARY KEY (id);


--
-- Name: credit_transactions credit_transactions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.credit_transactions
    ADD CONSTRAINT credit_transactions_pkey PRIMARY KEY (id);


--
-- Name: events events_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.events
    ADD CONSTRAINT events_pkey PRIMARY KEY (id);


--
-- Name: focus_sessions focus_sessions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.focus_sessions
    ADD CONSTRAINT focus_sessions_pkey PRIMARY KEY (id);


--
-- Name: profiles profiles_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.profiles
    ADD CONSTRAINT profiles_pkey PRIMARY KEY (id);


--
-- Name: tasks tasks_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tasks
    ADD CONSTRAINT tasks_pkey PRIMARY KEY (id);


--
-- Name: user_activity_state user_activity_state_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.user_activity_state
    ADD CONSTRAINT user_activity_state_pkey PRIMARY KEY (user_id);


--
-- Name: user_devices user_devices_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.user_devices
    ADD CONSTRAINT user_devices_pkey PRIMARY KEY (id);


--
-- Name: user_devices user_devices_user_id_device_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.user_devices
    ADD CONSTRAINT user_devices_user_id_device_id_key UNIQUE (user_id, device_id);


--
-- Name: ai_task_plans_user_id_created_at_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ai_task_plans_user_id_created_at_idx ON public.ai_task_plans USING btree (user_id, created_at DESC);


--
-- Name: bro_productivity_insights_generated_at_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX bro_productivity_insights_generated_at_idx ON public.bro_productivity_insights USING btree (generated_at DESC);


--
-- Name: bro_productivity_insights_user_generated_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX bro_productivity_insights_user_generated_idx ON public.bro_productivity_insights USING btree (user_id, generated_at DESC);


--
-- Name: bro_productivity_insights_user_id_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX bro_productivity_insights_user_id_idx ON public.bro_productivity_insights USING btree (user_id);


--
-- Name: bro_productivity_insights_user_id_unique; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX bro_productivity_insights_user_id_unique ON public.bro_productivity_insights USING btree (user_id);


--
-- Name: credit_transactions_focus_session_once_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX credit_transactions_focus_session_once_idx ON public.credit_transactions USING btree (focus_session_id) WHERE ((focus_session_id IS NOT NULL) AND (reason = 'focus_session_completed'::text));


--
-- Name: credit_transactions_task_once_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX credit_transactions_task_once_idx ON public.credit_transactions USING btree (task_id) WHERE ((task_id IS NOT NULL) AND (reason = 'task_completed'::text));


--
-- Name: credit_transactions_user_id_created_at_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX credit_transactions_user_id_created_at_idx ON public.credit_transactions USING btree (user_id, created_at DESC);


--
-- Name: focus_sessions_started_at_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX focus_sessions_started_at_idx ON public.focus_sessions USING btree (started_at);


--
-- Name: focus_sessions_user_id_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX focus_sessions_user_id_idx ON public.focus_sessions USING btree (user_id);


--
-- Name: idx_events_event_date; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_events_event_date ON public.events USING btree (event_date);


--
-- Name: idx_events_profile_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_events_profile_id ON public.events USING btree (profile_id);


--
-- Name: idx_events_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_events_user_id ON public.events USING btree (user_id);


--
-- Name: profiles_username_lower_unique; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX profiles_username_lower_unique ON public.profiles USING btree (lower(username));


--
-- Name: events trg_touch_activity_from_events; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_touch_activity_from_events AFTER INSERT OR DELETE OR UPDATE ON public.events FOR EACH ROW EXECUTE FUNCTION public.touch_activity_from_events();


--
-- Name: focus_sessions trg_touch_activity_from_focus_sessions; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_touch_activity_from_focus_sessions AFTER INSERT OR DELETE OR UPDATE ON public.focus_sessions FOR EACH ROW EXECUTE FUNCTION public.touch_activity_from_focus_sessions();


--
-- Name: tasks trg_touch_activity_from_tasks; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_touch_activity_from_tasks AFTER INSERT OR DELETE OR UPDATE ON public.tasks FOR EACH ROW EXECUTE FUNCTION public.touch_activity_from_tasks();


--
-- Name: ai_task_plans ai_task_plans_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ai_task_plans
    ADD CONSTRAINT ai_task_plans_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;


--
-- Name: bro_productivity_insights bro_productivity_insights_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bro_productivity_insights
    ADD CONSTRAINT bro_productivity_insights_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;


--
-- Name: credit_transactions credit_transactions_focus_session_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.credit_transactions
    ADD CONSTRAINT credit_transactions_focus_session_id_fkey FOREIGN KEY (focus_session_id) REFERENCES public.focus_sessions(id) ON DELETE SET NULL;


--
-- Name: credit_transactions credit_transactions_task_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.credit_transactions
    ADD CONSTRAINT credit_transactions_task_id_fkey FOREIGN KEY (task_id) REFERENCES public.tasks(id) ON DELETE SET NULL;


--
-- Name: credit_transactions credit_transactions_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.credit_transactions
    ADD CONSTRAINT credit_transactions_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;


--
-- Name: events events_profile_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.events
    ADD CONSTRAINT events_profile_id_fkey FOREIGN KEY (profile_id) REFERENCES public.profiles(id) ON DELETE CASCADE;


--
-- Name: events events_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.events
    ADD CONSTRAINT events_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;


--
-- Name: focus_sessions focus_sessions_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.focus_sessions
    ADD CONSTRAINT focus_sessions_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;


--
-- Name: profiles profiles_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.profiles
    ADD CONSTRAINT profiles_id_fkey FOREIGN KEY (id) REFERENCES auth.users(id) ON DELETE CASCADE;


--
-- Name: tasks tasks_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tasks
    ADD CONSTRAINT tasks_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;


--
-- Name: user_devices user_devices_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.user_devices
    ADD CONSTRAINT user_devices_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;


--
-- Name: events Allow own event delete; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Allow own event delete" ON public.events FOR DELETE USING ((auth.uid() = user_id));


--
-- Name: events Allow own event insert; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Allow own event insert" ON public.events FOR INSERT WITH CHECK ((auth.uid() = user_id));


--
-- Name: events Allow own event select; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Allow own event select" ON public.events FOR SELECT USING ((auth.uid() = user_id));


--
-- Name: events Allow own event update; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Allow own event update" ON public.events FOR UPDATE USING ((auth.uid() = user_id));


--
-- Name: profiles Allow own profile insert; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Allow own profile insert" ON public.profiles FOR INSERT WITH CHECK ((auth.uid() = id));


--
-- Name: profiles Allow own profile select; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Allow own profile select" ON public.profiles FOR SELECT USING ((auth.uid() = id));


--
-- Name: profiles Allow own profile update; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Allow own profile update" ON public.profiles FOR UPDATE USING ((auth.uid() = id));


--
-- Name: ai_task_plans Users can delete own AI task plans; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can delete own AI task plans" ON public.ai_task_plans FOR DELETE TO authenticated USING ((( SELECT auth.uid() AS uid) = user_id));


--
-- Name: user_devices Users can delete own devices; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can delete own devices" ON public.user_devices FOR DELETE TO authenticated USING ((( SELECT auth.uid() AS uid) = user_id));


--
-- Name: focus_sessions Users can delete own focus sessions; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can delete own focus sessions" ON public.focus_sessions FOR DELETE TO authenticated USING ((( SELECT auth.uid() AS uid) = user_id));


--
-- Name: profiles Users can delete own profile; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can delete own profile" ON public.profiles FOR DELETE TO authenticated USING ((( SELECT auth.uid() AS uid) = id));


--
-- Name: tasks Users can delete own tasks; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can delete own tasks" ON public.tasks FOR DELETE TO authenticated USING ((( SELECT auth.uid() AS uid) = user_id));


--
-- Name: events Users can delete their own events; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can delete their own events" ON public.events FOR DELETE USING ((auth.uid() = user_id));


--
-- Name: ai_task_plans Users can insert own AI task plans; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can insert own AI task plans" ON public.ai_task_plans FOR INSERT TO authenticated WITH CHECK ((( SELECT auth.uid() AS uid) = user_id));


--
-- Name: user_devices Users can insert own devices; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can insert own devices" ON public.user_devices FOR INSERT TO authenticated WITH CHECK ((( SELECT auth.uid() AS uid) = user_id));


--
-- Name: focus_sessions Users can insert own focus sessions; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can insert own focus sessions" ON public.focus_sessions FOR INSERT TO authenticated WITH CHECK ((( SELECT auth.uid() AS uid) = user_id));


--
-- Name: profiles Users can insert own profile; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can insert own profile" ON public.profiles FOR INSERT TO authenticated WITH CHECK ((auth.uid() = id));


--
-- Name: tasks Users can insert own tasks; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can insert own tasks" ON public.tasks FOR INSERT TO authenticated WITH CHECK ((( SELECT auth.uid() AS uid) = user_id));


--
-- Name: events Users can insert their own events; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can insert their own events" ON public.events FOR INSERT WITH CHECK ((auth.uid() = user_id));


--
-- Name: user_devices Users can update own devices; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can update own devices" ON public.user_devices FOR UPDATE TO authenticated USING ((( SELECT auth.uid() AS uid) = user_id)) WITH CHECK ((( SELECT auth.uid() AS uid) = user_id));


--
-- Name: events Users can update own events; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can update own events" ON public.events FOR UPDATE TO authenticated USING ((( SELECT auth.uid() AS uid) = user_id)) WITH CHECK ((( SELECT auth.uid() AS uid) = user_id));


--
-- Name: focus_sessions Users can update own focus sessions; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can update own focus sessions" ON public.focus_sessions FOR UPDATE TO authenticated USING ((( SELECT auth.uid() AS uid) = user_id)) WITH CHECK ((( SELECT auth.uid() AS uid) = user_id));


--
-- Name: profiles Users can update own profile; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can update own profile" ON public.profiles FOR UPDATE TO authenticated USING ((auth.uid() = id)) WITH CHECK ((auth.uid() = id));


--
-- Name: tasks Users can update own tasks; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can update own tasks" ON public.tasks FOR UPDATE TO authenticated USING ((( SELECT auth.uid() AS uid) = user_id)) WITH CHECK ((( SELECT auth.uid() AS uid) = user_id));


--
-- Name: events Users can update their own events; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can update their own events" ON public.events FOR UPDATE USING ((auth.uid() = user_id));


--
-- Name: ai_task_plans Users can view own AI task plans; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can view own AI task plans" ON public.ai_task_plans FOR SELECT TO authenticated USING ((( SELECT auth.uid() AS uid) = user_id));


--
-- Name: bro_productivity_insights Users can view own Bro insights; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can view own Bro insights" ON public.bro_productivity_insights FOR SELECT TO authenticated USING ((( SELECT auth.uid() AS uid) = user_id));


--
-- Name: credit_transactions Users can view own credit transactions; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can view own credit transactions" ON public.credit_transactions FOR SELECT TO authenticated USING ((( SELECT auth.uid() AS uid) = user_id));


--
-- Name: user_devices Users can view own devices; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can view own devices" ON public.user_devices FOR SELECT TO authenticated USING ((( SELECT auth.uid() AS uid) = user_id));


--
-- Name: focus_sessions Users can view own focus sessions; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can view own focus sessions" ON public.focus_sessions FOR SELECT TO authenticated USING ((( SELECT auth.uid() AS uid) = user_id));


--
-- Name: profiles Users can view own profile; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can view own profile" ON public.profiles FOR SELECT TO authenticated USING ((auth.uid() = id));


--
-- Name: tasks Users can view own tasks; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can view own tasks" ON public.tasks FOR SELECT TO authenticated USING ((( SELECT auth.uid() AS uid) = user_id));


--
-- Name: events Users can view their own events; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can view their own events" ON public.events FOR SELECT USING ((auth.uid() = user_id));


--
-- Name: ai_task_plans; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.ai_task_plans ENABLE ROW LEVEL SECURITY;

--
-- Name: bro_productivity_insights; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.bro_productivity_insights ENABLE ROW LEVEL SECURITY;

--
-- Name: credit_transactions; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.credit_transactions ENABLE ROW LEVEL SECURITY;

--
-- Name: events; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.events ENABLE ROW LEVEL SECURITY;

--
-- Name: focus_sessions; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.focus_sessions ENABLE ROW LEVEL SECURITY;

--
-- Name: profiles; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;

--
-- Name: tasks; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.tasks ENABLE ROW LEVEL SECURITY;

--
-- Name: user_activity_state; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.user_activity_state ENABLE ROW LEVEL SECURITY;

--
-- Name: user_devices; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.user_devices ENABLE ROW LEVEL SECURITY;

--
-- Name: SCHEMA public; Type: ACL; Schema: -; Owner: -
--

GRANT USAGE ON SCHEMA public TO postgres;
GRANT USAGE ON SCHEMA public TO anon;
GRANT USAGE ON SCHEMA public TO authenticated;
GRANT USAGE ON SCHEMA public TO service_role;


--
-- Name: FUNCTION complete_focus_session_and_award(p_session_id uuid, p_duration_seconds integer); Type: ACL; Schema: public; Owner: -
--

REVOKE ALL ON FUNCTION public.complete_focus_session_and_award(p_session_id uuid, p_duration_seconds integer) FROM PUBLIC;
GRANT ALL ON FUNCTION public.complete_focus_session_and_award(p_session_id uuid, p_duration_seconds integer) TO authenticated;


--
-- Name: FUNCTION complete_task_and_award(p_task_id uuid); Type: ACL; Schema: public; Owner: -
--

REVOKE ALL ON FUNCTION public.complete_task_and_award(p_task_id uuid) FROM PUBLIC;
GRANT ALL ON FUNCTION public.complete_task_and_award(p_task_id uuid) TO authenticated;


--
-- Name: FUNCTION touch_activity_from_focus_sessions(); Type: ACL; Schema: public; Owner: -
--

GRANT ALL ON FUNCTION public.touch_activity_from_focus_sessions() TO service_role;


--
-- Name: FUNCTION touch_activity_from_tasks(); Type: ACL; Schema: public; Owner: -
--

GRANT ALL ON FUNCTION public.touch_activity_from_tasks() TO service_role;


--
-- Name: FUNCTION touch_user_activity(p_user_id uuid); Type: ACL; Schema: public; Owner: -
--

GRANT ALL ON FUNCTION public.touch_user_activity(p_user_id uuid) TO service_role;


--
-- Name: TABLE ai_task_plans; Type: ACL; Schema: public; Owner: -
--

GRANT REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLE public.ai_task_plans TO anon;
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,MAINTAIN ON TABLE public.ai_task_plans TO authenticated;
GRANT REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLE public.ai_task_plans TO service_role;


--
-- Name: TABLE bro_productivity_insights; Type: ACL; Schema: public; Owner: -
--

GRANT REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLE public.bro_productivity_insights TO anon;
GRANT SELECT,REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLE public.bro_productivity_insights TO authenticated;
GRANT ALL ON TABLE public.bro_productivity_insights TO service_role;


--
-- Name: TABLE credit_transactions; Type: ACL; Schema: public; Owner: -
--

GRANT REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLE public.credit_transactions TO anon;
GRANT SELECT,REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLE public.credit_transactions TO authenticated;
GRANT REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLE public.credit_transactions TO service_role;


--
-- Name: TABLE events; Type: ACL; Schema: public; Owner: -
--

GRANT REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLE public.events TO anon;
GRANT ALL ON TABLE public.events TO authenticated;
GRANT REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLE public.events TO service_role;


--
-- Name: TABLE focus_sessions; Type: ACL; Schema: public; Owner: -
--

GRANT REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLE public.focus_sessions TO anon;
GRANT ALL ON TABLE public.focus_sessions TO authenticated;
GRANT SELECT,REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLE public.focus_sessions TO service_role;


--
-- Name: TABLE profiles; Type: ACL; Schema: public; Owner: -
--

GRANT REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLE public.profiles TO anon;
GRANT ALL ON TABLE public.profiles TO authenticated;
GRANT REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLE public.profiles TO service_role;


--
-- Name: COLUMN profiles.id; Type: ACL; Schema: public; Owner: -
--

GRANT INSERT(id) ON TABLE public.profiles TO authenticated;


--
-- Name: COLUMN profiles.updated_at; Type: ACL; Schema: public; Owner: -
--

GRANT UPDATE(updated_at) ON TABLE public.profiles TO authenticated;


--
-- Name: COLUMN profiles.email; Type: ACL; Schema: public; Owner: -
--

GRANT INSERT(email),UPDATE(email) ON TABLE public.profiles TO authenticated;


--
-- Name: COLUMN profiles.username; Type: ACL; Schema: public; Owner: -
--

GRANT INSERT(username),UPDATE(username) ON TABLE public.profiles TO authenticated;


--
-- Name: COLUMN profiles.avatar_url; Type: ACL; Schema: public; Owner: -
--

GRANT INSERT(avatar_url),UPDATE(avatar_url) ON TABLE public.profiles TO authenticated;


--
-- Name: COLUMN profiles.avatar_path; Type: ACL; Schema: public; Owner: -
--

GRANT INSERT(avatar_path),UPDATE(avatar_path) ON TABLE public.profiles TO authenticated;


--
-- Name: COLUMN profiles.current_device_id; Type: ACL; Schema: public; Owner: -
--

GRANT INSERT(current_device_id),UPDATE(current_device_id) ON TABLE public.profiles TO authenticated;


--
-- Name: TABLE tasks; Type: ACL; Schema: public; Owner: -
--

GRANT REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLE public.tasks TO anon;
GRANT ALL ON TABLE public.tasks TO authenticated;
GRANT SELECT,REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLE public.tasks TO service_role;


--
-- Name: TABLE user_activity_state; Type: ACL; Schema: public; Owner: -
--

GRANT REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLE public.user_activity_state TO anon;
GRANT REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLE public.user_activity_state TO authenticated;
GRANT ALL ON TABLE public.user_activity_state TO service_role;


--
-- Name: TABLE user_devices; Type: ACL; Schema: public; Owner: -
--

GRANT REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLE public.user_devices TO anon;
GRANT ALL ON TABLE public.user_devices TO authenticated;
GRANT REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLE public.user_devices TO service_role;


--
-- Name: DEFAULT PRIVILEGES FOR SEQUENCES; Type: DEFAULT ACL; Schema: public; Owner: -
--

ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public GRANT ALL ON SEQUENCES TO postgres;


--
-- Name: DEFAULT PRIVILEGES FOR SEQUENCES; Type: DEFAULT ACL; Schema: public; Owner: -
--


--
-- Name: DEFAULT PRIVILEGES FOR FUNCTIONS; Type: DEFAULT ACL; Schema: public; Owner: -
--

ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public GRANT ALL ON FUNCTIONS TO postgres;


--
-- Name: DEFAULT PRIVILEGES FOR FUNCTIONS; Type: DEFAULT ACL; Schema: public; Owner: -
--


--
-- Name: DEFAULT PRIVILEGES FOR TABLES; Type: DEFAULT ACL; Schema: public; Owner: -
--

ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public GRANT ALL ON TABLES TO postgres;
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public GRANT REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLES TO anon;
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public GRANT REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLES TO authenticated;
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public GRANT REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLES TO service_role;


--
-- Name: DEFAULT PRIVILEGES FOR TABLES; Type: DEFAULT ACL; Schema: public; Owner: -
--


--
-- PostgreSQL database dump complete
--
