-- Program Management App: initial Supabase schema
-- Run this in Supabase SQL Editor using the project owner account.

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text not null,
  email text not null unique,
  role text not null default 'user' check (role in ('admin','user')),
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);

create table if not exists public.programs (
  id uuid primary key default gen_random_uuid(),
  program_name text not null check (length(trim(program_name)) > 0),
  program_date date not null,
  start_time time not null,
  location text not null,
  description text,
  max_participants integer not null check (max_participants > 0),
  status text not null default 'draft' check (status in ('draft','published','cancelled','completed')),
  created_by uuid not null references public.profiles(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.program_participants (
  id uuid primary key default gen_random_uuid(),
  program_id uuid not null references public.programs(id) on delete cascade,
  user_id uuid not null references public.profiles(id),
  accepted_at timestamptz not null default now(),
  unique(program_id, user_id)
);

create index if not exists idx_programs_status_date on public.programs(status, program_date);
create index if not exists idx_participants_program on public.program_participants(program_id);
create index if not exists idx_participants_user on public.program_participants(user_id);

create or replace function public.is_admin()
returns boolean language sql stable security definer set search_path = public
as $$ select exists (select 1 from public.profiles where id = auth.uid() and role = 'admin' and is_active = true); $$;

alter table public.profiles enable row level security;
alter table public.programs enable row level security;
alter table public.program_participants enable row level security;

-- Profiles: users can read their own profile; admins can read all profiles.
drop policy if exists profiles_read_self_or_admin on public.profiles;
create policy profiles_read_self_or_admin on public.profiles for select to authenticated
using (id = auth.uid() or public.is_admin());

-- Profile changes are intentionally restricted. Admin account provisioning is done via Edge Function.
drop policy if exists profiles_admin_update on public.profiles;
create policy profiles_admin_update on public.profiles for update to authenticated
using (public.is_admin()) with check (public.is_admin());

-- Published programs are visible to active users; admins can see all.
drop policy if exists programs_read on public.programs;
create policy programs_read on public.programs for select to authenticated
using (public.is_admin() or (status = 'published' and exists (select 1 from public.profiles p where p.id = auth.uid() and p.is_active)));

drop policy if exists programs_admin_insert on public.programs;
create policy programs_admin_insert on public.programs for insert to authenticated
with check (public.is_admin() and created_by = auth.uid());

drop policy if exists programs_admin_update on public.programs;
create policy programs_admin_update on public.programs for update to authenticated
using (public.is_admin()) with check (public.is_admin());

-- Participants are visible to admins and to the individual participant.
drop policy if exists participants_read on public.program_participants;
create policy participants_read on public.program_participants for select to authenticated
using (public.is_admin() or user_id = auth.uid());

-- No direct client insert/delete policies. Use the RPC functions below.

create or replace function public.get_program_participant_count(p_program_id uuid)
returns integer
language plpgsql
security definer
stable
set search_path = public
as $$
declare
  v_count integer;
begin
  if auth.uid() is null or not exists (
    select 1 from public.profiles where id = auth.uid() and is_active = true
  ) then raise exception 'Active authenticated user required'; end if;
  if not exists (
    select 1 from public.programs
    where id = p_program_id and (status = 'published' or public.is_admin())
  ) then raise exception 'Program not found or not visible'; end if;
  select count(*) into v_count from public.program_participants where program_id = p_program_id;
  return v_count;
end;
$$;

create or replace function public.accept_program(p_program_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_user uuid := auth.uid();
  v_program public.programs%rowtype;
  v_count integer;
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  if not exists (select 1 from public.profiles where id = v_user and is_active = true) then
    raise exception 'Active user account required';
  end if;

  select * into v_program from public.programs where id = p_program_id for update;
  if not found then raise exception 'Program not found'; end if;
  if v_program.status <> 'published' then raise exception 'Program is not open for acceptance'; end if;
  if v_program.program_date < current_date then raise exception 'Program date has passed'; end if;
  if exists (select 1 from public.program_participants where program_id = p_program_id and user_id = v_user) then
    raise exception 'You have already accepted this program';
  end if;
  select count(*) into v_count from public.program_participants where program_id = p_program_id;
  if v_count >= v_program.max_participants then raise exception 'Program is fully booked'; end if;
  insert into public.program_participants(program_id, user_id) values (p_program_id, v_user);
end;
$$;

create or replace function public.withdraw_program(p_program_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_user uuid := auth.uid();
  v_program public.programs%rowtype;
  v_count integer;
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  select * into v_program from public.programs where id = p_program_id for update;
  if not found then raise exception 'Program not found'; end if;
  if v_program.program_date <= current_date then raise exception 'Withdrawal is closed on or after the program date'; end if;
  select count(*) into v_count from public.program_participants where program_id = p_program_id;
  -- Requirement interpretation: participant withdrawal is disabled once capacity is full.
  if v_count >= v_program.max_participants then raise exception 'Withdrawal is disabled because the program is fully booked'; end if;
  delete from public.program_participants where program_id = p_program_id and user_id = v_user;
  if not found then raise exception 'You have not accepted this program'; end if;
end;
$$;

revoke all on function public.get_program_participant_count(uuid) from public;
grant execute on function public.get_program_participant_count(uuid) to authenticated;
revoke all on function public.accept_program(uuid) from public;
revoke all on function public.withdraw_program(uuid) from public;
grant execute on function public.accept_program(uuid) to authenticated;
grant execute on function public.withdraw_program(uuid) to authenticated;

grant select on public.profiles, public.programs, public.program_participants to authenticated;
grant insert, update on public.programs to authenticated;
grant update on public.profiles to authenticated;

-- IMPORTANT: Create the first admin profile manually after creating the Auth user.
-- Do not expose the Supabase service-role key in the Flutter or Angular applications.
