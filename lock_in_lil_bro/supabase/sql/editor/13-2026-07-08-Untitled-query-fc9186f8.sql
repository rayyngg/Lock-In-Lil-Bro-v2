
grant usage on schema public to authenticated;


grant select, insert, update on public.profiles to authenticated;


alter table public.profiles enable row level security;


drop policy if exists "Users can view own profile" on public.profiles;
drop policy if exists "Users can insert own profile" on public.profiles;
drop policy if exists "Users can update own profile" on public.profiles;


create policy "Users can view own profile"
on public.profiles
for select
to authenticated
using (
  auth.uid() = id
);


create policy "Users can insert own profile"
on public.profiles
for insert
to authenticated
with check (
  auth.uid() = id
);

create policy "Users can update own profile"
on public.profiles
for update
to authenticated
using (
  auth.uid() = id
)
with check (
  auth.uid() = id
);
