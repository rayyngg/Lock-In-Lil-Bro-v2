// Run from the Flutter directory with node --test supabase/tests/soclaas.test.mjs
import { test, beforeEach } from 'node:test';
import assert from 'node:assert/strict';
import { registerHooks } from 'node:module';
import { generateJson } from '../functions/_shared/soclaas.ts';
import { validPlan, validInsight } from '../functions/_shared/validation.ts';

const settings = new Map();
let handler;
globalThis.Deno = {
  env: { get: name => settings.get(name) },
  serve: fn => { handler = fn; },
};
let requests, answer, db, saved, user;
const gateway = 'https://soclaas-api.comp.nus.edu.sg/v1';
const sample = {
  title: 'Outline', description: 'Outline the project', due_date: '2026-09-02',
  suggested_time: '15:30', importance: 'High', estimated_minutes: 30,
};
const plan = {
  plan_title: 'Project', summary: 'Finish project', subtasks: [sample, sample, sample],
};
const insight = {
  headline: 'Steady progress', summary: 'Keep going', wins: ['On time'],
  improvement_areas: ['Focus'], recommendations: ['Take breaks'],
  focus_session_analysis: 'Short sessions', task_completion_analysis: 'On time',
  next_week_goal: 'Three sessions', big_bro_message: 'Go for it!',
};
const input = {
  title: 'Project', description: 'Build a planner', current_date: '2026-09-01',
  due_date: '2026-09-03', importance: 'High',
};

beforeEach(() => {
  requests = [];
  user = { id: 'user' };
  settings.clear();
  settings.set('SOCLAAS_API_KEY', 'test-only');
  settings.set('SUPABASE_URL', 'https://example.invalid');
  settings.set('SUPABASE_ANON_KEY', 'example');
  settings.set('SUPABASE_SERVICE_ROLE_KEY', 'example');
  db = { tasks: [], focus_sessions: [] };
  saved = undefined;
  answer = JSON.stringify(plan);
  globalThis.fetch = async (url, init) => {
    if (url === 'https://example.invalid/auth/v1/user') return Response.json(user);
    requests.push({ url, init });
    if (url === gateway + '/models') return Response.json({ data: [
      { id: 'embedding', soclaas: { capabilities: ['embeddings'] } },
      { id: 'chat-model', soclaas: { capabilities: ['chat'] } },
    ] });
    return Response.json({ choices: [{ message: { content: answer } }] });
  };
});

function post(data, signedIn = true) {
  return new Request('https://example.invalid/', {
    method: 'POST', body: JSON.stringify(data),
    headers: signedIn ? { authorization: 'Bearer session' } : {},
  });
}

await import('../functions/generate-big-bro-plan/index.ts');
const planner = handler;
// Substitute the Deno npm import with an in-memory Supabase client for Node tests.
const hooks = registerHooks({
  resolve(specifier, context, next) {
    if (specifier === 'npm:@supabase/supabase-js@2') {
      return { shortCircuit: true, url: 'data:text/javascript,export const createClient = () => globalThis.mockDb' };
    }
    return next(specifier, context);
  },
});
globalThis.mockDb = {
  auth: { getUser: async () => ({ data: { user } }) },
  from: table => ({
    select(columns) { this.columns = columns; return this; }, eq() { return this; }, not() { return this; }, order() { return this; },
    async limit() {
      // Model PostgREST projection so an omitted column fails metric tests.
      const keys = this.columns.split(',').map(key => key.trim());
      return { data: db[table].map(row => Object.fromEntries(
        keys.map(key => [key, row[key]]),
      )) };
    },
    maybeSingle: async () => ({ data: db[table] ?? null }),
    upsert(record) { saved = record; return this; },
    single: async () => ({ data: saved }),
  }),
};
await import('../functions/generate-bro-insight/index.ts');
const insights = handler;
hooks.deregister();

test('authenticated planning discovers a chat model and sends only the server key', async () => {
  const response = await planner(post(input));
  assert.equal(response.status, 200);
  assert.deepEqual(await response.json(), plan);
  assert.deepEqual(requests.map(r => r.url), [gateway + '/models', gateway + '/chat/completions']);
  for (const { init } of requests) {
    assert.equal(init.headers.Authorization, 'Bearer test-only');
    assert.equal(init.redirect, 'error');
  }
  const body = JSON.parse(requests[1].init.body);
  assert.equal(body.model, 'chat-model');
  assert.match(body.messages[1].content, /plan_title/);
  assert.doesNotMatch(requests[1].init.body, /Bearer session|test-only/);
});

test('model override skips discovery and supports fenced JSON and plan revisions', async () => {
  settings.set('SOCLAAS_MODEL', 'custom-chat');
  answer = '<think>hidden</think>\n```json\n' + answer + '\n```';
  const result = await planner(post({ ...input, previous_plan: plan, revision_feedback: 'Use mornings' }));
  assert.equal(result.status, 200);
  assert.equal(requests.length, 1);
  assert.equal(JSON.parse(requests[0].init.body).model, 'custom-chat');
  assert.match(requests[0].init.body, /Use mornings/);
});

test('fresh insights use aggregates and save the validated response', async () => {
  answer = JSON.stringify(insight);
  db.tasks = [{ name: 'private title', due_date: '2026-09-02', completed_at: '2026-09-01' }];
  const response = await insights(post({ force_refresh: true }));
  assert.equal(response.status, 200);
  assert.deepEqual((await response.json()).insight, insight);
  assert.deepEqual(saved.insight, insight);
  assert.equal(saved.metrics.focus.average_session_minutes, 0);
  assert.equal(saved.user_id, 'user');
  assert.match(requests[1].init.body, /completed_task_count/);
  assert.doesNotMatch(requests[1].init.body, /private title|task_samples|2026-09/);
});

test('cached insights do not consume a provider call', async () => {
  db.bro_productivity_insights = { activity_updated_at: '2026-09-01', insight };
  assert.equal((await (await insights(post({}))).json()).cached, true);
  assert.equal(requests.length, 0);
});

test('missing key and missing login never contact the gateway', async () => {
  settings.delete('SOCLAAS_API_KEY');
  for (const fn of [planner, insights]) {
    assert.equal((await fn(post(input, false))).status, 401);
    assert.equal((await fn(post(input))).status, 503);
  }
  assert.equal(requests.length, 0);
});

test('rejects malformed and out-of-range results before returning or saving', async () => {
  answer = '{"secret":"no"}';
  assert.equal((await insights(post({}))).status, 502);
  assert.equal(saved, undefined);
  assert.equal(validInsight({ ...insight, wins: 'wrong' }), false);
  for (const values of [{ due_date: '2026-09-04' }, { suggested_time: '24:00' }, { estimated_minutes: 0 }]) {
    const invalid = { ...plan, subtasks: [sample, sample, { ...sample, ...values }] };
    assert.equal(validPlan(invalid, input.current_date, input.due_date), false);
  }
  answer = 'not JSON';
  assert.equal((await planner(post(input))).status, 502);
});

test('provider errors stay private, and retry recovers from a transient failure', async () => {
  settings.set('SOCLAAS_MODEL', 'custom-chat');
  const mock = globalThis.fetch;
  globalThis.fetch = async (url, init) => url.startsWith(gateway)
    ? new Response('private upstream error', { status: 401 }) : mock(url, init);
  const response = await planner(post(input));
  assert.equal(response.status, 503);
  assert.doesNotMatch(await response.text(), /private upstream error|test-only/);
  let attempts = 0;
  globalThis.fetch = async (...args) => ++attempts === 1
    ? new Response(null, { status: 429, headers: { 'retry-after': '0.01' } })
    : mock(...args);
  assert.deepEqual(await generateJson('test', () => true), plan);
  assert.equal(attempts, 2);
});

test('each endpoint keeps its own preflight headers and authentication errors', async () => {
  for (const [fn, methods, error] of [
    [planner, 'POST, OPTIONS', 'Sign in to create a plan.'],
    [insights, null, 'Missing auth token.'],
  ]) {
    const preflight = await fn(new Request('https://example.invalid/', { method: 'OPTIONS' }));
    assert.equal(await preflight.text(), 'ok');
    const denied = await fn(post({}, false));
    assert.equal(denied.status, 401);
    assert.deepEqual(await denied.json(), { error });
    assert.equal(denied.headers.get('content-type'), 'application/json');
    for (const response of [preflight, denied]) {
      assert.equal(response.headers.get('access-control-allow-origin'), '*');
      assert.equal(response.headers.get('access-control-allow-methods'), methods);
      assert.equal(response.headers.get('access-control-allow-headers'),
        'authorization, x-client-info, apikey, content-type');
    }
  }
  assert.equal(requests.length, 0);
});

test('fresh and cached insights expose the same fields and timing metrics', async () => {
  answer = JSON.stringify(insight);
  const due_date = '2025-01-01T12:00:00Z';
  db.tasks = ['11:50', '12:00', '12:05'].map(time => ({
    due_date, completed_at: '2025-01-01T' + time + ':00Z',
  }));
  const started_at = new Date(Date.now() - 3600000).toISOString();
  db.focus_sessions = [
    { started_at, duration_seconds: 90, disruption_count: 3 },
    { started_at, duration_seconds: 0, disruption_count: 0 },
    { started_at: '2001-01-01T00:00:00Z', duration_seconds: 1800, disruption_count: 50 },
  ];
  const fresh = await (await insights(post({}))).json();
  assert.deepEqual(fresh.metrics.tasks, {
    completed_task_count: 3, completed_this_period: 0,
    early_task_count: 1, on_time_or_early_task_count: 2, late_task_count: 1,
    average_minutes_after_deadline: -2,
    average_minutes_early_when_early: 10, average_minutes_late_when_late: 5,
  });
  assert.equal(fresh.metrics.focus.total_disruptions, 3);
  assert.equal(fresh.metrics.focus.average_disruptions_per_session, 1.5);
  assert.equal(fresh.metrics.focus.disrupted_session_rate, 0.5);
  assert.equal(fresh.metrics.focus.total_sessions, 2);
  assert.equal(fresh.metrics.focus.completed_sessions, 1);
  assert.equal(fresh.metrics.focus.total_focus_minutes, 2);
  assert.equal(fresh.cached, false);
  assert.equal('user_id' in fresh, false);
  db.bro_productivity_insights = saved;
  const cached = await (await insights(post({}))).json();
  assert.deepEqual(cached, { ...fresh, cached: true });
});

test('focus averages and early and late minutes come from the saved metrics', async () => {
  answer = JSON.stringify(insight);
  const started_at = new Date(Date.now() - 3600000).toISOString();
  db.focus_sessions = [1800, 3600, 900].map(duration_seconds => ({ started_at, duration_seconds }));
  const due_date = '2026-07-27T12:00:00Z';
  db.tasks = [
    { due_date, completed_at: '2026-07-27T10:00:00Z' },
    { due_date, completed_at: '2026-07-27T13:30:00Z' },
  ];
  assert.equal((await insights(post({}))).status, 200);
  assert.equal(saved.metrics.focus.average_session_minutes, 35);
  assert.deepEqual(saved.metrics.task_samples.map(task => task.minutes_after_deadline), [-120, 90]);
  assert.equal(saved.metrics.tasks.on_time_or_early_task_count, 1);
  assert.equal(saved.metrics.tasks.late_task_count, 1);
});

test('anonymous sessions cannot generate plans or access cached insights', async () => {
  user.is_anonymous = true;
  db.bro_productivity_insights = { activity_updated_at: '2026-09-01', insight };
  for (const fn of [planner, insights]) {
    assert.equal((await fn(post(input))).status, 403);
  }
  assert.equal(requests.length, 0);
  assert.equal(saved, undefined);
});

test('new activity invalidates the cache and force refresh skips a valid cache', async () => {
  answer = JSON.stringify(insight);
  db.bro_productivity_insights = { activity_updated_at: '2026-09-01', insight };
  db.user_activity_state = { activity_updated_at: '2026-09-02' };
  const stale = await (await insights(post({}))).json();
  assert.equal(stale.cached, false);
  assert.equal(saved.activity_updated_at, db.user_activity_state.activity_updated_at);
  db.bro_productivity_insights = saved;
  const fresh = await (await insights(post({ force_refresh: true }))).json();
  assert.equal(fresh.cached, false);
  assert.equal(requests.filter(r => r.url.endsWith('/chat/completions')).length, 2);
});

test('missing required inputs and unsupported methods stop before planning', async () => {
  for (const field of ['title', 'description', 'due_date']) {
    const failure = await planner(post({ ...input, [field]: ' ' }));
    assert.equal(failure.status, 400);
    assert.deepEqual(await failure.json(), { error: 'Missing ' + field + '.' });
  }
  assert.equal((await planner(new Request('https://example.invalid/'))).status, 405);
  assert.equal(requests.length, 0);
});
