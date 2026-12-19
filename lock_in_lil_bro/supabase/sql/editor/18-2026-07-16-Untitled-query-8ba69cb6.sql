begin;

alter table public.tasks
drop constraint if exists tasks_importance_check;

update public.tasks
set importance =
  case lower(trim(importance))
    when 'low' then 'Low'
    when 'medium' then 'Medium'
    when 'high' then 'High'
    else 'Medium'
  end
where importance is not null;

alter table public.tasks
add constraint tasks_importance_check
check (importance in ('Low', 'Medium', 'High'));

alter table public.tasks
alter column importance set default 'Medium';

commit;
