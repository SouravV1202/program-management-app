-- Poster generation permission and secure accepted-participant retrieval.
-- Apply after 20261221_user_permissions_profile_cutoff.sql.
-- This migration does not expose participant rows through normal table SELECT policies.

alter table public.profiles
  add column if not exists can_generate_poster boolean not null default false;

-- Keep the permission controlled by active administrators.
-- A user updating their own profile cannot grant themselves poster permission.
create or replace function public.protect_poster_permission()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if auth.uid() = old.id and not public.is_active_admin() then
    new.can_generate_poster := old.can_generate_poster;
  end if;
  return new;
end;
$$;

drop trigger if exists trg_protect_poster_permission on public.profiles;
create trigger trg_protect_poster_permission
before update on public.profiles
for each row execute function public.protect_poster_permission();

-- Admins always have poster access. Other users need both program-view
-- permission and the dedicated poster-generation permission.
-- Accepted participants are represented by rows in program_participants.
create or replace function public.get_program_poster_participants(p_program_id uuid)
returns table (
  user_id uuid,
  full_name text,
  avatar_url text,
  accepted_at timestamptz
)
language plpgsql
security definer
stable
set search_path = public
as $$
declare
  v_user_id uuid := auth.uid();
begin
  if v_user_id is null then
    raise exception 'Authentication required';
  end if;

  if not exists (
    select 1
    from public.profiles p
    where p.id = v_user_id
      and p.is_active = true
      and (
        p.role = 'admin'
        or (p.can_view_program = true and p.can_generate_poster = true)
      )
  ) then
    raise exception 'Active user with poster-generation permission required';
  end if;

  if not exists (
    select 1
    from public.programs p
    where p.id = p_program_id
      and (p.status = 'Published' or public.is_active_admin())
  ) then
    raise exception 'Program not found or not visible';
  end if;

  return query
  select
    pp.user_id,
    pr.full_name,
    pr.avatar_url,
    pp.accepted_at
  from public.program_participants pp
  join public.profiles pr on pr.id = pp.user_id
  where pp.program_id = p_program_id
  order by pp.accepted_at asc, pp.user_id asc;
end;
$$;

revoke all on function public.get_program_poster_participants(uuid) from public;
grant execute on function public.get_program_poster_participants(uuid) to authenticated;
