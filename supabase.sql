-- ============================================================
--  The Super Genius In English · Mr. Hatim Abdelaziz
--  Paste this whole file into Supabase -> SQL Editor -> New query -> Run.
--
--  ORDER: first create the teacher's user in
--  Authentication -> Users -> Add user, THEN run this file.
--  The first user in the project becomes the owner.
-- ============================================================

create extension if not exists pgcrypto;

-- ---------- tables ----------
create table if not exists public.owners (
  email text primary key
);

create table if not exists public.admins (
  user_id    uuid primary key,
  email      text,
  created_at timestamptz not null default now()
);

create table if not exists public.app_config (
  id            int primary key default 1 check (id = 1),
  platform_name text not null default 'The Super Genius In English',
  tagline       text default '',
  playlist_url  text default '',
  playlist_id   text default '',
  updated_at    timestamptz not null default now()
);

create table if not exists public.grades (
  id       text primary key,
  title    text not null,
  subtitle text default '',
  accent   text not null default 'g1',
  position int  not null default 0
);

create table if not exists public.lessons (
  id         uuid primary key default gen_random_uuid(),
  grade_id   text not null references public.grades(id) on delete cascade,
  title      text not null,
  note       text default '',
  position   int  not null default 0,
  created_at timestamptz not null default now()
);

create table if not exists public.videos (
  id         uuid primary key default gen_random_uuid(),
  youtube_id text not null,
  title      text not null,
  grade_ids  text[] not null default '{}',
  lesson_id  uuid references public.lessons(id) on delete set null,
  position   int not null default 0,
  created_at timestamptz not null default now()
);

create table if not exists public.students (
  id         uuid primary key default gen_random_uuid(),
  name       text not null,
  grade_id   text not null references public.grades(id),
  code       text not null unique,
  email      text unique,
  active     boolean not null default true,
  linked_at  timestamptz,
  created_at timestamptz not null default now()
);

create index if not exists videos_grade_ids_idx on public.videos using gin (grade_ids);
create index if not exists lessons_grade_idx     on public.lessons (grade_id, position);
create index if not exists students_grade_idx    on public.students (grade_id);

-- ---------- who is the owner ----------
create or replace function public.is_admin() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.admins a where a.user_id = auth.uid());
$$;

-- the teacher can reset a student's login: the old auth user is removed and the
-- student row is detached, so the app can create a fresh login with the same code
create or replace function public.reset_student_login(sid uuid) returns text
language plpgsql security definer set search_path = public as $$
declare c text;
begin
  if not public.is_admin() then raise exception 'Not allowed'; end if;
  select code into c from public.students where id = sid;
  if c is null then raise exception 'No such student'; end if;
  delete from auth.users where id = sid;
  update public.students set id = gen_random_uuid(), email = null, linked_at = null where code = c;
  return c;
end $$;

-- the grade of the signed-in student, or null
create or replace function public.my_grade() returns text
language sql stable security definer set search_path = public as $$
  select s.grade_id from public.students s where s.id = auth.uid() and s.active limit 1;
$$;

-- ---------- account creation gate ----------
-- Only two kinds of account can ever exist:
--   * an email listed in public.owners  -> becomes an admin
--   * a code the teacher already created in public.students -> becomes that student
-- Everything else is refused, so sign-up is closed to the public.
create or replace function public.on_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
declare c text;
begin
  if exists (select 1 from public.owners o where lower(o.email) = lower(new.email)) then
    insert into public.admins (user_id, email) values (new.id, new.email)
    on conflict (user_id) do nothing;
    return new;
  end if;

  if lower(new.email) like '%@students.supergenius.app' then
    c := upper(split_part(new.email, '@', 1));
    if exists (select 1 from public.students s where s.code = c and s.linked_at is null) then
      update public.students
         set id = new.id, email = new.email, linked_at = now()
       where code = c;
      return new;
    end if;
  end if;

  raise exception 'Account creation is closed';
end $$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
for each row execute function public.on_new_user();

-- ---------- row level security ----------
alter table public.owners     enable row level security;
alter table public.admins     enable row level security;
alter table public.app_config enable row level security;
alter table public.grades     enable row level security;
alter table public.lessons    enable row level security;
alter table public.videos     enable row level security;
alter table public.students   enable row level security;

-- owners: no policy at all -> no client can read or write it. Only SQL can.
drop policy if exists owners_none on public.owners;

drop policy if exists admins_read    on public.admins;
drop policy if exists cfg_read       on public.app_config;
drop policy if exists cfg_write      on public.app_config;
drop policy if exists grades_read    on public.grades;
drop policy if exists grades_write   on public.grades;
drop policy if exists lessons_read   on public.lessons;
drop policy if exists lessons_write  on public.lessons;
drop policy if exists videos_read    on public.videos;
drop policy if exists videos_write   on public.videos;
drop policy if exists students_read  on public.students;
drop policy if exists students_write on public.students;

-- an admin can see only their own admin row
create policy admins_read on public.admins for select using (user_id = auth.uid());

create policy cfg_read    on public.app_config for select using (auth.uid() is not null);
create policy cfg_write   on public.app_config for all    using (public.is_admin()) with check (public.is_admin());

create policy grades_read on public.grades for select using (auth.uid() is not null);
create policy grades_write on public.grades for all using (public.is_admin()) with check (public.is_admin());

-- a student can only read the lessons and videos of their own grade
create policy lessons_read  on public.lessons for select using (public.is_admin() or grade_id = public.my_grade());
create policy lessons_write on public.lessons for all    using (public.is_admin()) with check (public.is_admin());

create policy videos_read  on public.videos for select using (public.is_admin() or public.my_grade() = any (grade_ids));
create policy videos_write on public.videos for all    using (public.is_admin()) with check (public.is_admin());

-- a student can read only their own student row, and can never write it
create policy students_read  on public.students for select using (public.is_admin() or id = auth.uid());
create policy students_write on public.students for all    using (public.is_admin()) with check (public.is_admin());

-- ---------- grants ----------
grant execute on function public.is_admin() to authenticated;
grant execute on function public.my_grade() to authenticated;
grant execute on function public.reset_student_login(uuid) to authenticated;

-- ============================================================
--  OWNERS · the first user in Authentication -> Users is the owner.
-- ============================================================
insert into public.owners (email)
select lower(u.email) from auth.users u
 where u.email is not null
 order by u.created_at asc
 limit 1
on conflict (email) do nothing;

insert into public.admins (user_id, email)
select u.id, u.email
  from auth.users u
  join public.owners o on lower(o.email) = lower(u.email)
on conflict (user_id) do nothing;

-- ---------- seed ----------
insert into public.app_config (id, platform_name, tagline)
values (1, 'The Super Genius In English', '')
on conflict (id) do nothing;

insert into public.grades (id, title, subtitle, accent, position) values
  ('g1', 'سنة أولى بكالوريا', 'First Year · Baccalaureate', 'g1', 1),
  ('g2', 'ثانية بكالوريا',    'Second Year · Baccalaureate', 'g2', 2),
  ('g3', 'ثالثة ثانوي',       'Third Year · Secondary', 'g3', 3)
on conflict (id) do nothing;

-- done
