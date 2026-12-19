begin;

alter table public.events
add column if not exists importance text not null default 'medium';

alter table public.events
drop constraint if exists events_importance_check;

update public.events
set importance =
  case lower(trim(importance))
    when 'low' then 'low'
    when 'medium' then 'medium'
    when 'high' then 'high'
    else 'medium'
  end;

alter table public.events
add constraint events_importance_check
check (importance in ('low', 'medium', 'high'));

commit;
