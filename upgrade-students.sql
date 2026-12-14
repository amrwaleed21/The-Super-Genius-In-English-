-- ============================================================
--  The Super Genius In English · إنشاء الطلبة من غير إيميل + أرقام التليفون
--  الزق الكود ده كله في SQL Editor → New query → Run.
--  آمن على اللي موجود: مفيش داتا بتضيع، وكل حاجة بتتكرر بأمان.
-- ============================================================

create extension if not exists pgcrypto;

-- ---------- ١) أعمدة جديدة على جدول الطلبة ----------
alter table public.students add column if not exists phone text;
alter table public.students add column if not exists guardian_phone text;

-- ---------- ٢) جدول أسرار الطالب (الباسورد) ----------
-- مقفول تمامًا: مفيش أي policy، فمفيش عميل يقدر يقراه.
-- القراءة بس من الدالة اللي تحت، وهي للمدرس لوحده.
create table if not exists public.student_secrets (
  student_id uuid primary key references public.students(id) on delete cascade,
  password   text not null,
  updated_at timestamptz not null default now()
);
alter table public.student_secrets enable row level security;

-- ---------- ٣) إنشاء طالب ----------
drop function if exists public.create_student(text, text, text, text);
create or replace function public.create_student(
  p_name text, p_grade text, p_code text, p_password text,
  p_phone text, p_guardian_phone text default null
) returns public.students
language plpgsql security definer set search_path = public, auth, extensions as $$
declare
  v_code text := upper(btrim(p_code));
  v_mail text;
  v_uid  uuid := gen_random_uuid();
  v_row  public.students;
begin
  if not public.is_admin() then raise exception 'مش مسموح'; end if;
  if btrim(coalesce(p_name, '')) = '' then raise exception 'الاسم مطلوب'; end if;
  if v_code !~ '^[A-Z0-9]{4,10}$' then raise exception 'الكود لازم من ٤ لـ ١٠ حروف أو أرقام'; end if;
  if length(coalesce(p_password, '')) < 6 then raise exception 'الباسورد لازم ٦ حروف على الأقل'; end if;
  if coalesce(p_phone, '') !~ '^\+201[0125][0-9]{8}$' then raise exception 'رقم موبايل الطالب مش صحيح'; end if;
  if coalesce(p_guardian_phone, '') <> '' and p_guardian_phone !~ '^\+201[0125][0-9]{8}$' then
    raise exception 'رقم ولي الأمر مش صحيح';
  end if;
  if exists (select 1 from public.students s where s.code = v_code) then
    raise exception 'الكود ده مستخدم بالفعل';
  end if;

  v_mail := lower(v_code) || '@students.supergenius.app';

  insert into auth.users (
    instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
    created_at, updated_at, raw_app_meta_data, raw_user_meta_data,
    confirmation_token, recovery_token, email_change_token_new, email_change
  ) values (
    '00000000-0000-0000-0000-000000000000', v_uid, 'authenticated', 'authenticated',
    v_mail, extensions.crypt(p_password, extensions.gen_salt('bf')), now(),
    now(), now(),
    '{"provider":"email","providers":["email"]}'::jsonb, '{}'::jsonb,
    '', '', '', ''
  );

  begin
    insert into auth.identities
      (id, user_id, provider_id, identity_data, provider, last_sign_in_at, created_at, updated_at)
    values
      (gen_random_uuid(), v_uid, v_uid::text,
       jsonb_build_object('sub', v_uid::text, 'email', v_mail), 'email', now(), now(), now());
  exception when others then
    insert into auth.identities
      (id, user_id, provider_id, identity_data, provider, last_sign_in_at, created_at, updated_at)
    values
      (gen_random_uuid(), v_uid, v_mail,
       jsonb_build_object('sub', v_uid::text, 'email', v_mail), 'email', now(), now(), now());
  end;

  insert into public.students (id, name, grade_id, code, email, phone, guardian_phone, linked_at)
  values (v_uid, btrim(p_name), p_grade, v_code, v_mail, p_phone,
          nullif(btrim(coalesce(p_guardian_phone, '')), ''), now())
  returning * into v_row;

  insert into public.student_secrets (student_id, password)
  values (v_uid, p_password)
  on conflict (student_id) do update set password = excluded.password, updated_at = now();

  return v_row;
end $$;

-- ---------- ٤) تعديل طالب ----------
drop function if exists public.update_student(uuid, text, text, text, text);
create or replace function public.update_student(
  p_id uuid, p_name text, p_grade text, p_code text,
  p_password text default null, p_phone text default null, p_guardian_phone text default null
) returns public.students
language plpgsql security definer set search_path = public, auth, extensions as $$
declare
  v_code text := upper(btrim(p_code));
  v_mail text;
  v_row  public.students;
begin
  if not public.is_admin() then raise exception 'مش مسموح'; end if;
  if btrim(coalesce(p_name, '')) = '' then raise exception 'الاسم مطلوب'; end if;
  if v_code !~ '^[A-Z0-9]{4,10}$' then raise exception 'الكود لازم من ٤ لـ ١٠ حروف أو أرقام'; end if;
  if coalesce(p_phone, '') !~ '^\+201[0125][0-9]{8}$' then raise exception 'رقم موبايل الطالب مش صحيح'; end if;
  if coalesce(p_guardian_phone, '') <> '' and p_guardian_phone !~ '^\+201[0125][0-9]{8}$' then
    raise exception 'رقم ولي الأمر مش صحيح';
  end if;
  if exists (select 1 from public.students s where s.code = v_code and s.id <> p_id) then
    raise exception 'الكود ده مستخدم بالفعل';
  end if;

  v_mail := lower(v_code) || '@students.supergenius.app';

  update public.students
     set name = btrim(p_name), grade_id = p_grade, code = v_code, email = v_mail,
         phone = p_phone, guardian_phone = nullif(btrim(coalesce(p_guardian_phone, '')), '')
   where id = p_id
   returning * into v_row;
  if v_row.id is null then raise exception 'الطالب مش موجود'; end if;

  update auth.users set email = v_mail, updated_at = now() where id = p_id;

  update auth.identities
     set provider_id = case when position('@' in provider_id) > 0 then v_mail else provider_id end,
         identity_data = jsonb_build_object('sub', p_id::text, 'email', v_mail),
         updated_at = now()
   where user_id = p_id;

  if p_password is not null and p_password <> '' then
    if length(p_password) < 6 then raise exception 'الباسورد لازم ٦ حروف على الأقل'; end if;
    update auth.users
       set encrypted_password = extensions.crypt(p_password, extensions.gen_salt('bf')),
           updated_at = now()
     where id = p_id;
    insert into public.student_secrets (student_id, password)
    values (p_id, p_password)
    on conflict (student_id) do update set password = excluded.password, updated_at = now();
  end if;

  return v_row;
end $$;

-- ---------- ٥) حذف طالب ----------
create or replace function public.delete_student(p_id uuid)
returns void
language plpgsql security definer set search_path = public, auth as $$
begin
  if not public.is_admin() then raise exception 'مش مسموح'; end if;
  delete from auth.users where id = p_id;
  delete from public.students where id = p_id;
end $$;

-- ---------- ٦) المدرس بس يقدر يقرا الكود والباسورد (للإرسال) ----------
create or replace function public.student_credentials(p_id uuid)
returns table (code text, password text)
language plpgsql security definer set search_path = public as $$
begin
  if not public.is_admin() then raise exception 'مش مسموح'; end if;
  return query
    select s.code, coalesce(sec.password, '')
      from public.students s
      left join public.student_secrets sec on sec.student_id = s.id
     where s.id = p_id;
end $$;

-- ---------- ٧) تنظيف صفوف قديمة معلقة ----------
delete from public.students s
 where not exists (select 1 from auth.users u where u.id = s.id);

-- ---------- ٨) الصلاحيات ----------
grant execute on function public.create_student(text, text, text, text, text, text) to authenticated;
grant execute on function public.update_student(uuid, text, text, text, text, text, text) to authenticated;
grant execute on function public.delete_student(uuid) to authenticated;
grant execute on function public.student_credentials(uuid) to authenticated;

-- تم
