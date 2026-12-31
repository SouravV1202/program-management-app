-- Temple master and Gemini-generated poster backgrounds.
-- Review and apply this migration in Supabase SQL Editor.

create table if not exists public.temples (
  id uuid primary key default gen_random_uuid(),
  temple_name text not null,
  lord_name text not null,
  location text,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  created_by uuid references auth.users(id)
);

create unique index if not exists ux_temples_name_lord
  on public.temples (lower(temple_name), lower(lord_name));

alter table public.programs
  add column if not exists temple_id uuid references public.temples(id) on delete set null;

alter table public.temples enable row level security;

drop policy if exists "Active users can view active temples" on public.temples;
create policy "Active users can view active temples"
on public.temples for select to authenticated
using (
  is_active = true
  and exists (
    select 1 from public.profiles p
    where p.id = auth.uid() and p.is_active = true
  )
);

drop policy if exists "Admins manage temples" on public.temples;
create policy "Admins manage temples"
on public.temples for all to authenticated
using (public.is_active_admin())
with check (public.is_active_admin());

-- Public read is required for the generated decorative background to display
-- in the poster preview. Only the Edge Function (service role) writes objects.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('poster-backgrounds', 'poster-backgrounds', true, 12582912, array['image/png','image/jpeg','image/webp'])
on conflict (id) do update set
  public = excluded.public,
  file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;
