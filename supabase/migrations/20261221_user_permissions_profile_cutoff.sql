-- Program Manager: user permissions, profile management, avatar storage and 24-hour cutoff.
-- Review and run in Supabase SQL Editor. Take a database backup first.

-- Align the deployed program name and status values with the existing Flutter/Supabase project. Safe if already renamed.
do $$
begin
  if exists (select 1 from information_schema.columns where table_schema='public' and table_name='programs' and column_name='program_name')
     and not exists (select 1 from information_schema.columns where table_schema='public' and table_name='programs' and column_name='name') then
    alter table public.programs rename column program_name to name;
  end if;
end $$;

-- Normalize legacy lowercase statuses to the deployed title-case status values.
alter table public.programs alter column status set default 'Draft';
alter table public.programs drop constraint if exists programs_status_check;
update public.programs set status = case lower(status)
  when 'draft' then 'Draft' when 'published' then 'Published'
  when 'cancelled' then 'Cancelled' when 'completed' then 'Completed'
  else status end;
alter table public.programs add constraint programs_status_check
  check (status in ('Draft','Published','Cancelled','Completed'));

alter table public.profiles
  add column if not exists email text,
  add column if not exists mobile_number text,
  add column if not exists avatar_url text,
  add column if not exists updated_at timestamptz not null default now(),
  add column if not exists can_view_program boolean not null default true,
  add column if not exists can_add_program boolean not null default false,
  add column if not exists can_edit_program boolean not null default false,
  add column if not exists can_delete_program boolean not null default false,
  add column if not exists must_change_password boolean not null default false;

-- Keep profile email synchronized with the Auth account.
update public.profiles p
set email = u.email
from auth.users u
where u.id = p.id and p.email is distinct from u.email;

-- Keep existing administrators fully privileged; existing users retain view access.
update public.profiles
set can_view_program = true,
    can_add_program = (role = 'admin'),
    can_edit_program = (role = 'admin'),
    can_delete_program = (role = 'admin'),
    updated_at = now();

create or replace function public.is_active_admin()
returns boolean
language sql stable security definer set search_path = public
as $$
  select exists (select 1 from public.profiles where id = auth.uid() and role = 'admin' and is_active = true);
$$;

-- Protect role, status and permission fields from being changed by ordinary users.
create or replace function public.protect_profile_fields()
returns trigger language plpgsql security definer set search_path = public
as $$
begin
  new.updated_at := now();
  if old.role = 'admin' then
    new.role := 'admin';
    new.is_active := true;
    new.can_view_program := true;
    new.can_add_program := true;
    new.can_edit_program := true;
    new.can_delete_program := true;
  end if;
  if auth.uid() = old.id and not public.is_active_admin() then
    new.role := old.role;
    new.is_active := old.is_active;
    new.can_view_program := old.can_view_program;
    new.can_add_program := old.can_add_program;
    new.can_edit_program := old.can_edit_program;
    new.can_delete_program := old.can_delete_program;
    new.must_change_password := old.must_change_password;
    if current_setting('app.syncing_auth_email', true) is distinct from 'true' then
      new.email := old.email;
    end if;
  end if;
  -- The primary administrator cannot be demoted or deactivated by an admin UI update.
  if old.role = 'admin' and new.role <> 'admin' then
    raise exception 'Administrator role cannot be removed';
  end if;
  return new;
end;
$$;
drop trigger if exists trg_protect_profile_fields on public.profiles;
create trigger trg_protect_profile_fields before update on public.profiles
for each row execute function public.protect_profile_fields();

-- Sync the profile email after Supabase Auth verifies an email change.
create or replace function public.sync_profile_email()
returns trigger language plpgsql security definer set search_path = public
as $$
begin
  if new.email is distinct from old.email then
    perform set_config('app.syncing_auth_email', 'true', true);
    update public.profiles set email = new.email, updated_at = now() where id = new.id;
  end if;
  return new;
end;
$$;
drop trigger if exists trg_sync_profile_email on auth.users;
create trigger trg_sync_profile_email after update of email on auth.users
for each row execute function public.sync_profile_email();

-- User can update only their own editable profile fields; admin can manage all non-primary-admin profiles.
drop policy if exists profiles_read_self_or_admin on public.profiles;
create policy profiles_read_self_or_admin on public.profiles for select to authenticated
using (id = auth.uid() or public.is_active_admin());
drop policy if exists profiles_admin_update on public.profiles;
drop policy if exists profiles_self_update on public.profiles;
create policy profiles_self_update on public.profiles for update to authenticated
using (id = auth.uid() and is_active = true)
with check (id = auth.uid());
create policy profiles_admin_update on public.profiles for update to authenticated
using (public.is_active_admin()) with check (public.is_active_admin());

-- Program permissions are enforced by RLS, not only by hiding buttons in Flutter.
drop policy if exists programs_read on public.programs;
create policy programs_read on public.programs for select to authenticated
using (
  exists (select 1 from public.profiles p where p.id = auth.uid() and p.is_active and (p.role = 'admin' or p.can_view_program))
  and (status = 'Published' or public.is_active_admin())
);
drop policy if exists programs_admin_insert on public.programs;
drop policy if exists programs_admin_update on public.programs;
drop policy if exists programs_admin_delete on public.programs;
drop policy if exists programs_insert_permission on public.programs;
drop policy if exists programs_update_permission on public.programs;
drop policy if exists programs_delete_permission on public.programs;
create policy programs_insert_permission on public.programs for insert to authenticated
with check (created_by = auth.uid() and exists (select 1 from public.profiles p where p.id = auth.uid() and p.is_active and (p.role = 'admin' or p.can_add_program)));
create policy programs_update_permission on public.programs for update to authenticated
using (exists (select 1 from public.profiles p where p.id = auth.uid() and p.is_active and (p.role = 'admin' or p.can_edit_program)))
with check (exists (select 1 from public.profiles p where p.id = auth.uid() and p.is_active and (p.role = 'admin' or p.can_edit_program)));
create policy programs_delete_permission on public.programs for delete to authenticated
using (exists (select 1 from public.profiles p where p.id = auth.uid() and p.is_active and (p.role = 'admin' or p.can_delete_program)));


-- Keep participant rows private to the participant and active administrators.
drop policy if exists participants_read on public.program_participants;
drop policy if exists program_participants_read on public.program_participants;
create policy participants_read on public.program_participants for select to authenticated
using (
  (user_id = auth.uid() and exists (select 1 from public.profiles p where p.id=auth.uid() and p.is_active))
  or public.is_active_admin()
);

-- Re-check permission and visibility before exposing aggregate participant counts.
create or replace function public.get_program_participant_count(p_program_id uuid)
returns integer language plpgsql security definer stable set search_path = public
as $$
declare v_count integer;
begin
  if auth.uid() is null or not exists (select 1 from public.profiles p where p.id=auth.uid() and p.is_active and (p.role='admin' or p.can_view_program)) then
    raise exception 'Active user with program view permission required';
  end if;
  if not exists (select 1 from public.programs p where p.id=p_program_id and (p.status='Published' or public.is_active_admin())) then
    raise exception 'Program not found or not visible';
  end if;
  select count(*) into v_count from public.program_participants where program_id=p_program_id;
  return v_count;
end;
$$;
revoke all on function public.get_program_participant_count(uuid) from public;
grant execute on function public.get_program_participant_count(uuid) to authenticated;

-- Ensure RPCs are executable only by authenticated users and enforce IST start-time cutoff.
create or replace function public.accept_program(p_program_id uuid)
returns void language plpgsql security definer set search_path = public
as $$
declare
  v_user uuid := auth.uid();
  v_program public.programs%rowtype;
  v_count integer;
  v_start_at timestamptz;
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  if not exists (select 1 from public.profiles where id=v_user and is_active=true and (role='admin' or can_view_program=true)) then
    raise exception 'Active account with program view permission required';
  end if;
  select * into v_program from public.programs where id=p_program_id for update;
  if not found then raise exception 'Program not found'; end if;
  if v_program.status <> 'Published' then raise exception 'Program is not open for acceptance'; end if;
  v_start_at := (v_program.program_date + v_program.start_time) at time zone 'Asia/Kolkata';
  if v_start_at <= now() + interval '24 hours' then raise exception 'Acceptance closes 24 hours before the program starts'; end if;
  if exists (select 1 from public.program_participants where program_id=p_program_id and user_id=v_user) then
    raise exception 'You have already accepted this program';
  end if;
  select count(*) into v_count from public.program_participants where program_id=p_program_id;
  if v_count >= v_program.max_participants then raise exception 'Program is fully booked'; end if;
  insert into public.program_participants(program_id,user_id) values (p_program_id,v_user);
end;
$$;

create or replace function public.withdraw_program(p_program_id uuid)
returns void language plpgsql security definer set search_path = public
as $$
declare
  v_user uuid := auth.uid();
  v_program public.programs%rowtype;
  v_count integer;
  v_start_at timestamptz;
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  if not exists (select 1 from public.profiles where id=v_user and is_active=true and (role='admin' or can_view_program=true)) then
    raise exception 'Active account with program view permission required';
  end if;
  select * into v_program from public.programs where id=p_program_id for update;
  if not found then raise exception 'Program not found'; end if;
  if v_program.status <> 'Published' then raise exception 'Program is not open for withdrawal'; end if;
  v_start_at := (v_program.program_date + v_program.start_time) at time zone 'Asia/Kolkata';
  if v_start_at <= now() + interval '24 hours' then raise exception 'Withdrawal closes 24 hours before the program starts'; end if;
  select count(*) into v_count from public.program_participants where program_id=p_program_id;
  if v_count >= v_program.max_participants then raise exception 'Withdrawal is disabled because the program is fully booked'; end if;
  delete from public.program_participants where program_id=p_program_id and user_id=v_user;
  if not found then raise exception 'You have not accepted this program'; end if;
end;
$$;

create or replace function public.complete_initial_password_change()
returns void language plpgsql security definer set search_path = public
as $$
begin
  if auth.uid() is null then raise exception 'Authentication required'; end if;
  update public.profiles set must_change_password=false, updated_at=now() where id=auth.uid();
end;
$$;

revoke all on function public.accept_program(uuid) from public;
revoke all on function public.withdraw_program(uuid) from public;
revoke all on function public.complete_initial_password_change() from public;
grant execute on function public.accept_program(uuid) to authenticated;
grant execute on function public.withdraw_program(uuid) to authenticated;
grant execute on function public.complete_initial_password_change() to authenticated;

-- Avatar bucket. Files are stored under <auth.uid()>/<filename>.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('avatars','avatars',true,5242880,array['image/jpeg','image/png','image/webp'])
on conflict (id) do update set public=true, file_size_limit=5242880, allowed_mime_types=array['image/jpeg','image/png','image/webp'];
drop policy if exists avatar_public_read on storage.objects;
drop policy if exists avatar_owner_insert on storage.objects;
drop policy if exists avatar_owner_update on storage.objects;
drop policy if exists avatar_owner_delete on storage.objects;
create policy avatar_public_read on storage.objects for select using (bucket_id='avatars');
create policy avatar_owner_insert on storage.objects for insert to authenticated
with check (bucket_id='avatars' and (storage.foldername(name))[1]=auth.uid()::text);
create policy avatar_owner_update on storage.objects for update to authenticated
using (bucket_id='avatars' and (storage.foldername(name))[1]=auth.uid()::text)
with check (bucket_id='avatars' and (storage.foldername(name))[1]=auth.uid()::text);
create policy avatar_owner_delete on storage.objects for delete to authenticated
using (bucket_id='avatars' and (storage.foldername(name))[1]=auth.uid()::text);

-- Restrict direct profile inserts/deletes; account provisioning uses the Edge Function.
revoke insert, delete on public.profiles from authenticated;
grant select, update on public.profiles to authenticated;


-- Public read-only release bucket. Upload APKs and latest.json using the Supabase
-- Dashboard or a trusted release pipeline; never allow client-side uploads.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('app-releases','app-releases',true,104857600,array['application/json','application/vnd.android.package-archive'])
on conflict (id) do update set public=true, file_size_limit=104857600,
  allowed_mime_types=array['application/json','application/vnd.android.package-archive'];
drop policy if exists app_releases_public_read on storage.objects;
create policy app_releases_public_read on storage.objects
for select using (bucket_id='app-releases');
