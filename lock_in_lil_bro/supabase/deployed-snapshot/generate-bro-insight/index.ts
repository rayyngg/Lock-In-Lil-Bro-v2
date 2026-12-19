import { createClient } from 'npm:@supabase/supabase-js@2';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers':
    'authorization, x-client-info, apikey, content-type',
};

type CompletedTask = {
  id: string;
  name: string | null;
  due_date: string | null;
  importance: string | null;
  estimated_minutes: number | null;
  created_at: string | null;
  is_completed: boolean | null;
  completed_at: string | null;
  bro_coins_awarded: number | null;
};

type FocusSession = {
  id: string;
  started_at: string | null;
  ended_at?: string | null;
  duration_seconds?: number | null;
  duration_minutes?: number | null;
  planned_minutes?: number | null;
  disruption_count?: number | null;
  was_completed?: boolean | null;
  created_at: string | null;
};

function jsonResponse(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      ...corsHeaders,
      'Content-Type': 'application/json',
    },
  });
}

function daysAgo(days: number) {
  const date = new Date();
  date.setDate(date.getDate() - days);
  return date;
}

function minutesBetween(start: Date, end: Date) {
  return Math.round((end.getTime() - start.getTime()) / 60000);
}

function safeNumber(value: unknown, fallback = 0) {
  if (typeof value === 'number' && Number.isFinite(value)) {
    return value;
  }

  if (typeof value === 'string') {
    const parsed = Number(value);

    if (Number.isFinite(parsed)) {
      return parsed;
    }
  }

  return fallback;
}

function computeFocusMinutes(session: FocusSession) {
  const durationMinutes = safeNumber(session.duration_minutes, 0);

  if (durationMinutes > 0) {
    return durationMinutes;
  }

  const durationSeconds = safeNumber(session.duration_seconds, 0);

  if (durationSeconds > 0) {
    return Math.round(durationSeconds / 60);
  }

  if (session.started_at && session.ended_at) {
    const startedAt = new Date(session.started_at);
    const endedAt = new Date(session.ended_at);

    if (!Number.isNaN(startedAt.getTime()) && !Number.isNaN(endedAt.getTime())) {
      return Math.max(0, minutesBetween(startedAt, endedAt));
    }
  }

  return 0;
}

function calculateMetrics({
  completedTasks,
  focusSessions,
  periodStart,
  periodEnd,
}: {
  completedTasks: CompletedTask[];
  focusSessions: FocusSession[];
  periodStart: Date;
  periodEnd: Date;
}) {
  const sessionsThisPeriod = focusSessions.filter((session) => {
    const rawDate = session.started_at ?? session.created_at;

    if (!rawDate) {
      return false;
    }

    const date = new Date(rawDate);

    return date >= periodStart && date <= periodEnd;
  });

  const totalSessions = sessionsThisPeriod.length;

  const totalFocusMinutes = sessionsThisPeriod.reduce(
    (sum, session) => sum + computeFocusMinutes(session),
    0,
  );

  const totalDisruptions = sessionsThisPeriod.reduce(
    (sum, session) => sum + safeNumber(session.disruption_count, 0),
    0,
  );

  const disruptedSessions = sessionsThisPeriod.filter(
    (session) => safeNumber(session.disruption_count, 0) > 0,
  ).length;

  const completedFocusSessions = sessionsThisPeriod.filter(
    (session) => computeFocusMinutes(session) > 0,
  ).length;

  const taskTimingRows = completedTasks
    .filter((task) => task.due_date && task.completed_at)
    .map((task) => {
      const dueDate = new Date(task.due_date!);
      const completedAt = new Date(task.completed_at!);

      const minutesAfterDeadline = minutesBetween(dueDate, completedAt);

      return {
        task_name: task.name ?? 'Untitled task',
        importance: task.importance ?? 'medium',
        estimated_minutes: safeNumber(task.estimated_minutes, 30),
        due_date: task.due_date,
        completed_at: task.completed_at,
        minutes_after_deadline: minutesAfterDeadline,
        completed_early: minutesAfterDeadline < 0,
        completed_late: minutesAfterDeadline > 0,
      };
    });

  const completedTaskCount = taskTimingRows.length;

  const earlyTasks = taskTimingRows.filter((task) => task.completed_early);
  const lateTasks = taskTimingRows.filter((task) => task.completed_late);

  const onTimeTasks = taskTimingRows.filter(
    (task) => task.minutes_after_deadline <= 0,
  );

  const averageMinutesAfterDeadline =
    completedTaskCount === 0
      ? 0
      : Math.round(
          taskTimingRows.reduce(
            (sum, task) => sum + task.minutes_after_deadline,
            0,
          ) / completedTaskCount,
        );

  const averageMinutesEarly =
    earlyTasks.length === 0
      ? 0
      : Math.round(
          earlyTasks.reduce(
            (sum, task) => sum + Math.abs(task.minutes_after_deadline),
            0,
          ) / earlyTasks.length,
        );

  const averageMinutesLate =
    lateTasks.length === 0
      ? 0
      : Math.round(
          lateTasks.reduce(
            (sum, task) => sum + task.minutes_after_deadline,
            0,
          ) / lateTasks.length,
        );

  const tasksCompletedThisPeriod = completedTasks.filter((task) => {
    if (!task.completed_at) {
      return false;
    }

    const completedAt = new Date(task.completed_at);

    return completedAt >= periodStart && completedAt <= periodEnd;
  });

  return {
    period_start: periodStart.toISOString(),
    period_end: periodEnd.toISOString(),
    focus: {
      total_sessions: totalSessions,
      completed_sessions: completedFocusSessions,
      total_focus_minutes: totalFocusMinutes,
      average_session_minutes:
        totalSessions === 0 ? 0 : Math.round(totalFocusMinutes / totalSessions),
      total_disruptions: totalDisruptions,
      average_disruptions_per_session:
        totalSessions === 0
          ? 0
          : Number((totalDisruptions / totalSessions).toFixed(2)),
      disrupted_session_rate:
        totalSessions === 0
          ? 0
          : Number((disruptedSessions / totalSessions).toFixed(2)),
    },
    tasks: {
      completed_task_count: completedTaskCount,
      completed_this_period: tasksCompletedThisPeriod.length,
      early_task_count: earlyTasks.length,
      on_time_or_early_task_count: onTimeTasks.length,
      late_task_count: lateTasks.length,
      average_minutes_after_deadline: averageMinutesAfterDeadline,
      average_minutes_early_when_early: averageMinutesEarly,
      average_minutes_late_when_late: averageMinutesLate,
    },
    task_samples: taskTimingRows.slice(0, 30),
  };
}

function buildPrompt(metrics: Record<string, unknown>) {
  return `
You are Big Bro, a playful but helpful productivity coach for a Flutter app called Lock In Lil Bro.

Analyze the user's productivity based only on the metrics below.

Metrics:
${JSON.stringify(metrics, null, 2)}

Write a supportive but honest productivity insight.

Rules:
- Do not shame the user.
- Mention focus session behavior.
- Mention task completion timing compared with deadlines.
- Point out what the user did well.
- Point out what the user can improve.
- Give specific next-week actions.
- If there is not enough data, say that clearly and encourage the user to complete more tasks or focus sessions.
- Return valid JSON only.
- Do not wrap the JSON in markdown.
- Do not include comments.

Return exactly this JSON shape:
{
  "headline": "string",
  "summary": "string",
  "wins": ["string", "string", "string"],
  "improvement_areas": ["string", "string", "string"],
  "focus_session_analysis": "string",
  "task_completion_analysis": "string",
  "recommendations": ["string", "string", "string"],
  "next_week_goal": "string",
  "big_bro_message": "string"
}
`;
}

function parseGeminiJson(text: string) {
  const cleaned = text
    .trim()
    .replace(/^```json\s*/i, '')
    .replace(/^```\s*/i, '')
    .replace(/```$/i, '')
    .trim();

  return JSON.parse(cleaned);
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', {
      headers: corsHeaders,
    });
  }

  try {
    const supabaseUrl = Deno.env.get('SUPABASE_URL');
    const supabaseSecretKeysRaw = Deno.env.get('SUPABASE_SECRET_KEYS');
    const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
    const geminiApiKey = Deno.env.get('GEMINI_API_KEY');
    const geminiModel = Deno.env.get('GEMINI_MODEL') ?? 'gemini-3.1-flash-lite';


    if (!serviceRoleKey && supabaseSecretKeysRaw) {
      try {
        const secretKeys = JSON.parse(supabaseSecretKeysRaw);
        serviceRoleKey = secretKeys['default'];
      } catch (_error) {
        return jsonResponse(
          { error: 'Failed to parse SUPABASE_SECRET_KEYS.' },
          500,
        );
      }
    }

    if (!supabaseUrl || !serviceRoleKey) {
      return jsonResponse(
        {
          error:
            'Missing Supabase admin credentials. Expected SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY or SUPABASE_SECRET_KEYS["default"].',
        },
        500,
      );
    }

    if (!geminiApiKey) {
      return jsonResponse({ error: 'Missing GEMINI_API_KEY secret.' }, 500);
    }

    let requestBody: Record<string, unknown> = {};

    try {
      requestBody = await req.json();
    } catch (_error) {
      requestBody = {};
    }

    const forceRefresh = requestBody['force_refresh'] === true;

    const authHeader = req.headers.get('Authorization') ?? '';
    const token = authHeader.replace('Bearer ', '').trim();

    if (!token) {
      return jsonResponse({ error: 'Missing auth token.' }, 401);
    }

    const supabaseAdmin = createClient(supabaseUrl, serviceRoleKey);

    const {
      data: { user },
      error: userError,
    } = await supabaseAdmin.auth.getUser(token);

    if (userError || !user) {
      return jsonResponse({ error: 'Invalid auth token.' }, 401);
    }

    const now = new Date();
    const sevenDaysAgo = daysAgo(7);

    const { data: activityState, error: activityError } = await supabaseAdmin
      .from('user_activity_state')
      .select('activity_updated_at')
      .eq('user_id', user.id)
      .maybeSingle();

    if (activityError) {
      return jsonResponse(
        {
          error: `Failed to read activity state: ${activityError.message}`,
        },
        500,
      );
    }

    const activityUpdatedAt =
      activityState?.activity_updated_at ?? new Date(0).toISOString();

    const { data: existingInsight, error: existingInsightError } =
      await supabaseAdmin
        .from('bro_productivity_insights')
        .select('*')
        .eq('user_id', user.id)
        .maybeSingle();

    if (existingInsightError) {
      return jsonResponse(
        {
          error: `Failed to read existing insight: ${existingInsightError.message}`,
        },
        500,
      );
    }

    const existingInsightActivityTime = existingInsight?.activity_updated_at
      ? new Date(existingInsight.activity_updated_at).getTime()
      : 0;

    const latestActivityTime = new Date(activityUpdatedAt).getTime();

    const canUseCachedInsight =
      existingInsight !== null &&
      existingInsight !== undefined &&
      !forceRefresh &&
      existingInsightActivityTime >= latestActivityTime;

    if (canUseCachedInsight) {
      return jsonResponse({
        cached: true,
        generated_at: existingInsight.generated_at,
        period_start: existingInsight.period_start,
        period_end: existingInsight.period_end,
        activity_updated_at: existingInsight.activity_updated_at,
        metrics: existingInsight.metrics,
        insight: existingInsight.insight,
      });
    }

    const { data: completedTasks, error: tasksError } = await supabaseAdmin
      .from('tasks')
      .select(
        'id, name, due_date, importance, estimated_minutes, created_at, is_completed, completed_at, bro_coins_awarded',
      )
      .eq('user_id', user.id)
      .eq('is_completed', true)
      .not('completed_at', 'is', null)
      .order('completed_at', { ascending: false })
      .limit(300);

    if (tasksError) {
      return jsonResponse(
        { error: `Failed to read tasks: ${tasksError.message}` },
        500,
      );
    }

    const { data: focusSessions, error: focusError } = await supabaseAdmin
      .from('focus_sessions')
      .select('id, started_at, duration_seconds, created_at')
      .eq('user_id', user.id)
      .order('started_at', { ascending: false })
      .limit(300);

    if (focusError) {
      return jsonResponse(
        { error: `Failed to read focus sessions: ${focusError.message}` },
        500,
      );
    }

    const metrics = calculateMetrics({
      completedTasks: (completedTasks ?? []) as CompletedTask[],
      focusSessions: (focusSessions ?? []) as FocusSession[],
      periodStart: sevenDaysAgo,
      periodEnd: now,
    });

    const prompt = buildPrompt(metrics);

    const geminiResponse = await fetch(
      `https://generativelanguage.googleapis.com/v1beta/models/${geminiModel}:generateContent?key=${geminiApiKey}`,
      {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({
          contents: [
            {
              role: 'user',
              parts: [
                {
                  text: prompt,
                },
              ],
            },
          ],
          generationConfig: {
            responseMimeType: 'application/json',
            temperature: 0.4,
          },
        }),
      },
    );

    if (!geminiResponse.ok) {
      const errorText = await geminiResponse.text();

      return jsonResponse(
        {
          error: 'Gemini request failed.',
          details: errorText,
        },
        502,
      );
    }

    const geminiData = await geminiResponse.json();
    const text =
      geminiData?.candidates?.[0]?.content?.parts?.[0]?.text ?? '';

    if (!text) {
      return jsonResponse(
        {
          error: 'Gemini returned an empty insight.',
          raw: geminiData,
        },
        502,
      );
    }

    let insight;

    try {
      insight = parseGeminiJson(text);
    } catch (_error) {
      return jsonResponse(
        {
          error: 'Gemini returned invalid JSON.',
          raw_text: text,
        },
        502,
      );
    }

    const { data: savedInsight, error: saveError } = await supabaseAdmin
      .from('bro_productivity_insights')
      .upsert(
        {
          user_id: user.id,
          generated_at: new Date().toISOString(),
          period_start: sevenDaysAgo.toISOString(),
          period_end: now.toISOString(),
          activity_updated_at: activityUpdatedAt,
          metrics: metrics,
          insight: insight,
        },
        {
          onConflict: 'user_id',
        },
      )
      .select('*')
      .single();

    if (saveError) {
      return jsonResponse(
        {
          error: `Failed to save insight: ${saveError.message}`,
        },
        500,
      );
    }

    return jsonResponse({
      cached: false,
      generated_at: savedInsight.generated_at,
      period_start: savedInsight.period_start,
      period_end: savedInsight.period_end,
      activity_updated_at: savedInsight.activity_updated_at,
      metrics: savedInsight.metrics,
      insight: savedInsight.insight,
    });
  } catch (error) {
    return jsonResponse(
      {
        error: error instanceof Error ? error.message : String(error),
      },
      500,
    );
  }
});
