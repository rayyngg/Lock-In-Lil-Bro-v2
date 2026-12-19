// supabase/functions/generate-big-bro-plan/index.ts

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers':
    'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

type BigBroRequest = {
  title?: string;
  description?: string;
  importance?: string;
  due_date?: string;
  current_date?: string;
  revision_feedback?: string;
  previous_plan?: unknown;
};


const bigBroPlanSchema = {
  type: 'object',
  additionalProperties: false,
  properties: {
    plan_title: {
      type: 'string',
      description: 'A short, motivating title for the plan.',
    },
    summary: {
      type: 'string',
      description:
        'A concise summary of how the user should approach the big task.',
    },
    subtasks: {
      type: 'array',
      minItems: 3,
      maxItems: 10,
      description:
        'Smaller actionable tasks that help the user complete the larger task before the final due date.',
      items: {
        type: 'object',
        additionalProperties: false,
        properties: {
          title: {
            type: 'string',
            description: 'Short task title.',
          },
          description: {
            type: 'string',
            description: 'Helpful explanation of what to do for this subtask.',
          },
          due_date: {
            type: 'string',
            format: 'date',
            description:
              'Due date in YYYY-MM-DD format. Must not be after the final due date.',
          },
          suggested_time: {
            type: 'string',
            description:
              'Suggested time in 24-hour HH:mm format, for example 09:30 or 18:00.',
          },
          importance: {
            type: 'string',
            enum: ['Low', 'Medium', 'High'],
            description: 'Importance level for this subtask.',
          },
          estimated_minutes: {
            type: 'integer',
            minimum: 5,
            maximum: 240,
            description:
              'Estimated time in minutes. Use realistic values like 15, 30, 45, 60, 90, or 120.',
          },
        },
        required: [
          'title',
          'description',
          'due_date',
          'suggested_time',
          'importance',
          'estimated_minutes',
        ],
      },
    },
  },
  required: ['plan_title', 'summary', 'subtasks'],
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

function normalizeImportance(value?: string): string {
  const normalized = String(value ?? '').trim().toLowerCase();

  if (normalized === 'low') return 'Low';
  if (normalized === 'high') return 'High';
  return 'Medium';
}

function buildPrompt({
  title,
  description,
  importance,
  due_date,
  current_date,
  revision_feedback,
  previous_plan,
}: Required<
  Pick<
    BigBroRequest,
    'title' | 'description' | 'importance' | 'due_date' | 'current_date'
  >
> &
  Pick<BigBroRequest, 'revision_feedback' | 'previous_plan'>) {

  const isRevision =
    revision_feedback &&
    revision_feedback.trim().length > 0 &&
    previous_plan != null;

  const previousPlanText = previous_plan
    ? JSON.stringify(previous_plan, null, 2)
    : '';

  return `
You are Big Bro, a playful but practical productivity assistant for a Flutter task-management app called "Lock In Lil Bro".

Your job:
Break a large task into smaller, realistic subtasks.

Tone:
- Encouraging
- Slightly playful
- Direct
- Not cringe
- No profanity
- No bullying

Hard requirements:
- Return ONLY valid JSON matching the provided schema.
- Do not use markdown.
- Do not wrap JSON in code fences.
- Every subtask must have:
  - title
  - description
  - due_date in YYYY-MM-DD format
  - suggested_time in HH:mm 24-hour format
  - importance as Low, Medium, or High
  - estimated_minutes as an integer
- No generated subtask due_date may be after the final due date.
- The final due date is ${due_date}.
- Every subtask due_date must be on or before ${due_date}.
- Never generate a subtask due_date after ${due_date}.
- If unsure, use ${due_date} as the latest possible subtask due_date.
- Today's date is ${current_date}.
- The final due date is ${due_date}.
- Every subtask due_date must be on or after ${current_date}.
- Every subtask due_date must be on or before ${due_date}.
- Never generate a subtask due_date before ${current_date}.
- Never generate a subtask due_date after ${due_date}.
- If there is not much time between ${current_date} and ${due_date}, create fewer subtasks.
- If unsure, use dates between ${current_date} and ${due_date}, inclusive.
- Make the plan practical for one person.
- Spread tasks over the available time.
- If the final due date is very soon, create fewer urgent subtasks.
- If the task is large, create more subtasks, but stay within the schema limit.
- Do not create a parent task. Only create actionable subtasks.

User's big task:
Title: ${title}

Description/goals/milestones:
${description}

Overall importance:
${importance}

Final due date:
${due_date}

${
  isRevision
    ? `
The user wants the plan changed.

Previous plan:
${previousPlanText}

Revision feedback:
${revision_feedback}

Revise the previous plan according to the feedback while still following all hard requirements.
`
    : `
Create a new plan from scratch.
`
}
`.trim();
}

function extractTextFromGeminiInteraction(data: any): string {
  if (typeof data?.output_text === 'string') {
    return data.output_text;
  }

  if (!Array.isArray(data?.steps)) {
    return '';
  }

  const modelOutputSteps = data.steps.filter(
    (step: any) => step?.type === 'model_output',
  );

  const lastStep = modelOutputSteps[modelOutputSteps.length - 1];

  if (!Array.isArray(lastStep?.content)) {
    return '';
  }

  return lastStep.content
    .filter((part: any) => part?.type === 'text' && typeof part?.text === 'string')
    .map((part: any) => part.text)
    .join('\n')
    .trim();
}

function stripJsonCodeFence(text: string): string {
  return text
    .trim()
    .replace(/^```json\s*/i, '')
    .replace(/^```\s*/i, '')
    .replace(/\s*```$/i, '')
    .trim();
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', {
      headers: corsHeaders,
    });
  }

  if (req.method !== 'POST') {
    return jsonResponse(
      {
        error: 'Method not allowed',
      },
      405,
    );
  }

  try {
    const authorization = req.headers.get('Authorization') ?? '';
    if (!/^Bearer \S+$/i.test(authorization)) {
      return jsonResponse({ error: 'Sign in to create a plan.' }, 401);
    }

    const authUrl = Deno.env.get('SUPABASE_URL');
    const apiKey = Deno.env.get('SUPABASE_ANON_KEY') ||
      JSON.parse(Deno.env.get('SUPABASE_PUBLISHABLE_KEYS') || '{}').default;
    if (!authUrl || !apiKey) {
      return jsonResponse({ error: 'Authentication unavailable.' }, 503);
    }
    const verified = await fetch(`${authUrl}/auth/v1/user`, {
      headers: { Authorization: authorization, apikey: apiKey },
      redirect: 'error',
    });
    if (!verified.ok) {
      return jsonResponse({ error: 'Invalid session.' }, 401);
    }
    const user = await verified.json();
    if (!user.id || user.is_anonymous) {
      return jsonResponse({ error: 'Sign in with your account to create a plan.' }, 403);
    }

    const geminiApiKey = Deno.env.get('GEMINI_API_KEY');
    const geminiModel = Deno.env.get('GEMINI_MODEL') ?? 'gemini-3.5-flash';

    if (!geminiApiKey) {
      return jsonResponse(
        {
          error: 'Missing GEMINI_API_KEY Supabase secret.',
        },
        500,
      );
    }

    const body = (await req.json()) as BigBroRequest;

    const title = body.title?.trim();
    const description = body.description?.trim();
    const importance = normalizeImportance(body.importance);
    const dueDate = body.due_date?.trim();
    const currentDate = body.current_date?.trim() ?? new Date().toISOString().slice(0, 10);


    if (!title) {
      return jsonResponse(
        {
          error: 'Missing title.',
        },
        400,
      );
    }

    if (!description) {
      return jsonResponse(
        {
          error: 'Missing description.',
        },
        400,
      );
    }

    if (!dueDate) {
      return jsonResponse(
        {
          error: 'Missing due_date.',
        },
        400,
      );
    }

    const prompt = buildPrompt({
      title,
      description,
      importance,
      due_date: dueDate,
      current_date: currentDate,
      revision_feedback: body.revision_feedback,
      previous_plan: body.previous_plan,
    });


async function sleep(ms: number) {
  return new Promise((resolve) => setTimeout(resolve, ms));
}

async function callGeminiWithRetry({
  geminiApiKey,
  geminiModel,
  prompt,
}: {
  geminiApiKey: string;
  geminiModel: string;
  prompt: string;
}) {
  const maxAttempts = 3;

  for (let attempt = 1; attempt <= maxAttempts; attempt++) {
    const response = await fetch(
      'https://generativelanguage.googleapis.com/v1beta/interactions',
      {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          'x-goog-api-key': geminiApiKey,
        },
        body: JSON.stringify({
          model: geminiModel,
          input: prompt,
          response_format: {
            type: 'text',
            mime_type: 'application/json',
            schema: bigBroPlanSchema,
          },
        }),
      },
    );

    const data = await response.json();

    if (response.ok) {
      return {
        response,
        data,
      };
    }

    const shouldRetry =
      response.status === 429 ||
      response.status === 500 ||
      response.status === 502 ||
      response.status === 503 ||
      response.status === 504;

    if (!shouldRetry || attempt === maxAttempts) {
      return {
        response,
        data,
      };
    }

    await sleep(1000 * attempt);
  }

  throw new Error('Gemini retry loop failed unexpectedly.');
}
    const { response: geminiResponse, data: geminiData } =
  await callGeminiWithRetry({
    geminiApiKey,
    geminiModel,
    prompt,
  });

  if (!geminiResponse.ok) {
    return jsonResponse(
     {
       error: 'Gemini API request failed.',
       details: geminiData,
    },
      geminiResponse.status,
  );
}

    const outputText = extractTextFromGeminiInteraction(geminiData);

    if (!outputText) {
      return jsonResponse(
        {
          error: 'Gemini returned no text output.',
          details: geminiData,
        },
        500,
      );
    }

    const cleanedText = stripJsonCodeFence(outputText);

    let plan: any;

    try {
      plan = JSON.parse(cleanedText);
    } catch (_error) {
      return jsonResponse(
        {
          error: 'Gemini returned invalid JSON.',
          raw: outputText,
        },
        500,
      );
    }

    if (!plan || typeof plan !== 'object') {
      return jsonResponse(
        {
          error: 'Gemini plan was not an object.',
          raw: plan,
        },
        500,
      );
    }

    if (!Array.isArray(plan.subtasks) || plan.subtasks.length === 0) {
      return jsonResponse(
        {
          error: 'No subtasks generated.',
          raw: plan,
        },
        500,
      );
    }

    return jsonResponse(plan);
  } catch (error) {
    return jsonResponse(
      {
        error: 'Unexpected Edge Function error.',
        details: error instanceof Error ? error.message : String(error),
      },
      500,
    );
  }
});
