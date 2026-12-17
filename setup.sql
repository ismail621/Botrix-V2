create table public.requests (
  id bigint generated always as identity primary key,
  created_at timestamptz not null default now(),
  name text not null check (char_length(name) <= 80),
  phone text not null check (char_length(phone) <= 20),
  kind text not null check (char_length(kind) <= 60),
  details text check (char_length(details) <= 1000),
  done boolean not null default false
);
create table public.admins (
  user_id uuid primary key references auth.users on delete cascade
);
alter table public.requests enable row level security;
alter table public.admins enable row level security;

grant insert on public.requests to anon, authenticated;
grant select, update on public.requests to authenticated;
grant select on public.admins to authenticated;

create policy "anyone can send" on public.requests for insert to anon, authenticated
  with check (done = false);
create policy "admin sees self" on public.admins for select to authenticated
  using (user_id = auth.uid());
create policy "admins read" on public.requests for select to authenticated
  using (exists (select 1 from public.admins where user_id = auth.uid()));
create policy "admins update" on public.requests for update to authenticated
  using (exists (select 1 from public.admins where user_id = auth.uid()));

-- بعد ما تعمل يوزر للأدمن من Authentication، شغّل السطر ده لوحده بإيميله:
-- insert into public.admins select id from auth.users where email = 'admin@example.com';
