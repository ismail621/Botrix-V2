-- تحديث Botrix: المدير والكورسات والخدمات. شغّله بعد setup.sql (وتقدر تعيد تشغيله من غير مشكلة)
begin;
alter table public.admins add column if not exists role text not null default 'admin' check (role in ('admin','manager'));

create table if not exists public.items (
  id bigint generated always as identity primary key,
  type text not null check (type in ('course','service')),
  title text not null check (char_length(title) between 1 and 50),
  details text not null default '' check (char_length(details) <= 500),
  price text not null default '' check (char_length(price) <= 40),
  sort int not null default 0,
  active boolean not null default true
);
create table if not exists public.settings (
  id int primary key default 1 check (id = 1),
  headline text not null default 'From your first LED to your first robot' check (char_length(headline) <= 80),
  intro text not null default 'We teach hands-on engineering to students from age 9, and build engineering projects from idea to model.' check (char_length(intro) <= 300),
  facebook text not null default '' check (facebook = '' or facebook like 'https://%'),
  whatsapp text not null default '' check (whatsapp ~ '^[0-9]{0,15}$')
);
insert into public.settings (id) values (1) on conflict do nothing;

insert into public.items (type, title, details, sort)
select * from (values
  ('course','Electronics','Batteries, resistors, LEDs and sensors, wired up on a breadboard.',1),
  ('course','Arduino','Write code that drives lights and motors and reads sensors.',2),
  ('course','UGV','Build a robot car, control it, and make it drive itself.',3),
  ('service','Engineering projects','Any engineering project, for engineering students and others.',1),
  ('service','3D printing','Send your model file or your idea and we print it.',2),
  ('service','Design','We draw the design to the sizes you need.',3),
  ('service','Wood and acrylic cutting','Cut to your size, for your project or any other job.',4)
) v(type,title,details,sort)
where not exists (select 1 from public.items);

create or replace function public.is_manager() returns boolean
language sql stable security definer set search_path = '' as
$$ select exists (select 1 from public.admins where user_id = auth.uid() and role = 'manager') $$;

create or replace function public.list_admins() returns table (email text, role text)
language plpgsql stable security definer set search_path = '' as $$
begin
  if not public.is_manager() then raise exception 'not allowed'; end if;
  return query select u.email::text, a.role from public.admins a join auth.users u on u.id = a.user_id order by a.role desc, u.email;
end $$;

-- p_role: admin أو manager أو none (للشيل)
create or replace function public.set_admin(p_email text, p_role text) returns void
language plpgsql security definer set search_path = '' as $$
declare uid uuid;
begin
  if not public.is_manager() then raise exception 'not allowed'; end if;
  select id into uid from auth.users where lower(email) = lower(trim(p_email));
  if uid is null then raise exception 'no_user'; end if;
  if uid = auth.uid() then raise exception 'self'; end if;
  if p_role = 'none' then delete from public.admins where user_id = uid;
  else insert into public.admins (user_id, role) values (uid, p_role)
       on conflict (user_id) do update set role = excluded.role;
  end if;
end $$;

revoke execute on function public.is_manager(), public.list_admins(), public.set_admin(text,text) from public, anon;
grant execute on function public.is_manager(), public.list_admins(), public.set_admin(text,text) to authenticated;

alter table public.items enable row level security;
alter table public.settings enable row level security;
grant select on public.items, public.settings to anon, authenticated;
grant insert, update, delete on public.items to authenticated;
grant update on public.settings to authenticated;
grant delete on public.requests to authenticated;

drop policy if exists "read active items" on public.items;
create policy "read active items" on public.items for select to anon, authenticated using (active);
drop policy if exists "manager items" on public.items;
create policy "manager items" on public.items for all to authenticated using (public.is_manager()) with check (public.is_manager());
drop policy if exists "read settings" on public.settings;
create policy "read settings" on public.settings for select to anon, authenticated using (true);
drop policy if exists "manager settings" on public.settings;
create policy "manager settings" on public.settings for update to authenticated using (public.is_manager()) with check (public.is_manager());
drop policy if exists "manager deletes" on public.requests;
create policy "manager deletes" on public.requests for delete to authenticated using (public.is_manager());
-- translate rows that still hold the old Arabic defaults
update public.items set title = 'From your first LED to your first robot' where title = 'من أول لمبة لحد أول روبوت';
update public.items set details = 'From your first LED to your first robot' where details = 'من أول لمبة لحد أول روبوت';
update public.items set title = 'We teach hands-on engineering to students from age 9, and build engineering projects from idea to model.' where title = 'بنعلّم الطلاب الهندسة بإيديهم من سن 9 سنين، وبننفذ المشاريع الهندسية من الفكرة لحد المجسم.';
update public.items set details = 'We teach hands-on engineering to students from age 9, and build engineering projects from idea to model.' where details = 'بنعلّم الطلاب الهندسة بإيديهم من سن 9 سنين، وبننفذ المشاريع الهندسية من الفكرة لحد المجسم.';
update public.items set title = 'Batteries, resistors, LEDs and sensors, wired up on a breadboard.' where title = 'البطارية والمقاومة والـ LED والحساسات، وتوصيل دواير على الـ breadboard.';
update public.items set details = 'Batteries, resistors, LEDs and sensors, wired up on a breadboard.' where details = 'البطارية والمقاومة والـ LED والحساسات، وتوصيل دواير على الـ breadboard.';
update public.items set title = 'Write code that drives lights and motors and reads sensors.' where title = 'تكتب كود يشغّل اللمبات والمواتير ويقرا الحساسات.';
update public.items set details = 'Write code that drives lights and motors and reads sensors.' where details = 'تكتب كود يشغّل اللمبات والمواتير ويقرا الحساسات.';
update public.items set title = 'Build a robot car, control it, and make it drive itself.' where title = 'تبني عربية روبوت، تتحكم فيها، وتخليها تمشي لوحدها.';
update public.items set details = 'Build a robot car, control it, and make it drive itself.' where details = 'تبني عربية روبوت، تتحكم فيها، وتخليها تمشي لوحدها.';
update public.items set title = 'Electronics basics and circuits on a breadboard.' where title = 'أساسيات الإلكترونيات ودواير على الـ breadboard.';
update public.items set details = 'Electronics basics and circuits on a breadboard.' where details = 'أساسيات الإلكترونيات ودواير على الـ breadboard.';
update public.items set title = 'Build a robot car and control it.' where title = 'تبني عربية روبوت وتتحكم فيها.';
update public.items set details = 'Build a robot car and control it.' where details = 'تبني عربية روبوت وتتحكم فيها.';
update public.items set title = 'Any engineering project, for engineering students and others.' where title = 'لطلاب هندسة وغيرهم، أي مشروع هندسي.';
update public.items set details = 'Any engineering project, for engineering students and others.' where details = 'لطلاب هندسة وغيرهم، أي مشروع هندسي.';
update public.items set title = 'Send your model file or your idea and we print it.' where title = 'ابعت ملف المجسم أو الفكرة واحنا نطبعها.';
update public.items set details = 'Send your model file or your idea and we print it.' where details = 'ابعت ملف المجسم أو الفكرة واحنا نطبعها.';
update public.items set title = 'We draw the design to the sizes you need.' where title = 'بنرسم التصميم على حسب المقاسات اللي محتاجها.';
update public.items set details = 'We draw the design to the sizes you need.' where details = 'بنرسم التصميم على حسب المقاسات اللي محتاجها.';
update public.items set title = 'Cut to your size, for your project or any other job.' where title = 'قطع على مقاسك لمشروعك أو لأي شغل تاني.';
update public.items set details = 'Cut to your size, for your project or any other job.' where details = 'قطع على مقاسك لمشروعك أو لأي شغل تاني.';
update public.items set title = 'Any engineering project.' where title = 'أي مشروع هندسي.';
update public.items set details = 'Any engineering project.' where details = 'أي مشروع هندسي.';
update public.items set title = 'From your file or your idea.' where title = 'من ملفك أو فكرتك.';
update public.items set details = 'From your file or your idea.' where details = 'من ملفك أو فكرتك.';
update public.items set title = 'To your sizes.' where title = 'على حسب مقاساتك.';
update public.items set details = 'To your sizes.' where details = 'على حسب مقاساتك.';
update public.items set title = 'Cut to your size.' where title = 'على مقاسك.';
update public.items set details = 'Cut to your size.' where details = 'على مقاسك.';
update public.items set title = 'Engineering projects' where title = 'مشاريع هندسية';
update public.items set details = 'Engineering projects' where details = 'مشاريع هندسية';
update public.items set title = '3D printing' where title = 'طباعة 3D';
update public.items set details = '3D printing' where details = 'طباعة 3D';
update public.items set title = 'Wood and acrylic cutting' where title = 'قص خشب وأكريليك';
update public.items set details = 'Wood and acrylic cutting' where details = 'قص خشب وأكريليك';
update public.items set title = 'Design' where title = 'تصميم';
update public.items set details = 'Design' where details = 'تصميم';
update public.settings set headline = 'From your first LED to your first robot' where headline = 'من أول لمبة لحد أول روبوت';
alter table public.settings alter column headline set default 'From your first LED to your first robot';
update public.settings set intro = 'We teach hands-on engineering to students from age 9, and build engineering projects from idea to model.' where intro = 'بنعلّم الطلاب الهندسة بإيديهم من سن 9 سنين، وبننفذ المشاريع الهندسية من الفكرة لحد المجسم.';
alter table public.settings alter column intro set default 'We teach hands-on engineering to students from age 9, and build engineering projects from idea to model.';
commit;
