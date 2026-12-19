alter table public.bro_productivity_insights
add column if not exists activity_updated_at timestamptz;
