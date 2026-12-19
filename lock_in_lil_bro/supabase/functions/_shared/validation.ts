import { isObject, type JsonObject } from './soclaas.ts';

function nonempty(value: unknown): value is string {
  return typeof value === 'string' && value.trim().length > 0;
}

export function validPlan(plan: JsonObject, start: string, end: string) {
  const tasks = plan.subtasks;
  return nonempty(plan.plan_title) && nonempty(plan.summary) &&
    Array.isArray(tasks) && tasks.length >= 3 && tasks.length <= 10 &&
    tasks.every((task: unknown) => {
      if (!isObject(task)) return false;
      const { due_date: date, estimated_minutes: minutes } = task;
      return nonempty(task.title) && nonempty(task.description) &&
        nonempty(date) && /^\d{4}-\d{2}-\d{2}$/.test(date) &&
        date >= start && date <= end && Number.isFinite(Date.parse(date)) &&
        new Date(date).toISOString().slice(0, 10) === date &&
        nonempty(task.suggested_time) && /^([01]\d|2[0-3]):[0-5]\d$/.test(task.suggested_time) &&
        nonempty(task.importance) && ['Low', 'Medium', 'High'].includes(task.importance) &&
        typeof minutes === 'number' && Number.isInteger(minutes) && minutes >= 5 && minutes <= 240;
    });
}

export function validInsight(insight: JsonObject) {
  const strings = ['headline', 'summary', 'focus_session_analysis', 'task_completion_analysis',
    'next_week_goal', 'big_bro_message'];
  return strings.every(key => nonempty(insight[key])) &&
    ['wins', 'improvement_areas', 'recommendations'].every(key => {
      const items = insight[key];
      return Array.isArray(items) && items.every(nonempty);
    });
}
