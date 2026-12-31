-- BASO 95 Set Birthday Management
-- Run once in Supabase SQL Editor.
create table if not exists public.baso_birthdays (
  id uuid primary key default gen_random_uuid(),
  full_name text not null,
  birth_month smallint,
  birth_day smallint,
  photo_path text,
  active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint baso_birthdays_month_valid check (birth_month is null or birth_month between 1 and 12),
  constraint baso_birthdays_day_valid check (birth_day is null or birth_day between 1 and 31),
  constraint baso_birthdays_date_pair check ((birth_month is null) = (birth_day is null))
);
create index if not exists baso_birthdays_date_idx on public.baso_birthdays (birth_month, birth_day) where active = true;
create unique index if not exists baso_birthdays_name_date_unique
  on public.baso_birthdays (lower(trim(full_name)), birth_month, birth_day);

alter table public.baso_birthdays enable row level security;

drop policy if exists "Public can read active BASO birthdays" on public.baso_birthdays;
create policy "Public can read active BASO birthdays"
on public.baso_birthdays for select to anon, authenticated
using (active = true);

drop policy if exists "BASO admins can manage birthdays" on public.baso_birthdays;
create policy "BASO admins can manage birthdays"
on public.baso_birthdays for all to authenticated
using (public.is_baso_admin())
with check (public.is_baso_admin());

grant select on public.baso_birthdays to anon, authenticated;
grant insert, update, delete on public.baso_birthdays to authenticated;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('baso-birthday-photos', 'baso-birthday-photos', true, 5242880,
        array['image/jpeg','image/png','image/webp'])
on conflict (id) do update set public = true, file_size_limit = 5242880,
  allowed_mime_types = array['image/jpeg','image/png','image/webp'];

drop policy if exists "Public can view BASO birthday photos" on storage.objects;
create policy "Public can view BASO birthday photos"
on storage.objects for select to anon, authenticated
using (bucket_id = 'baso-birthday-photos');

drop policy if exists "BASO admins can upload birthday photos" on storage.objects;
create policy "BASO admins can upload birthday photos"
on storage.objects for insert to authenticated
with check (bucket_id = 'baso-birthday-photos' and public.is_baso_admin());

drop policy if exists "BASO admins can update birthday photos" on storage.objects;
create policy "BASO admins can update birthday photos"
on storage.objects for update to authenticated
using (bucket_id = 'baso-birthday-photos' and public.is_baso_admin())
with check (bucket_id = 'baso-birthday-photos' and public.is_baso_admin());

drop policy if exists "BASO admins can delete birthday photos" on storage.objects;
create policy "BASO admins can delete birthday photos"
on storage.objects for delete to authenticated
using (bucket_id = 'baso-birthday-photos' and public.is_baso_admin());
