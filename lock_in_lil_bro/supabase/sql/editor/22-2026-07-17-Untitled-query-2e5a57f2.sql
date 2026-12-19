begin;

alter table public.tasks
drop constraint if exists tasks_importance_check;

update public.tasks
set importance =
  case lower(trim(importance))
    when 'low' then 'low'
    when 'medium' then 'medium'
    when 'high' then 'high'
    else 'medium'
  end
where importance is not null;

alter table public.tasks
add constraint tasks_importance_check
check (importance in ('low', 'medium', 'high'));

alter table public.tasks
alter column importance set default 'medium';

commit;
