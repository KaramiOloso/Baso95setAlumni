-- BASO Birthday Photo Enhancement support
-- Run once in Supabase SQL Editor after the existing birthday management migration.
alter table public.baso_birthdays
  add column if not exists original_photo_path text;

comment on column public.baso_birthdays.original_photo_path is
  'Private-to-admin workflow reference to the original uploaded birthday photograph; public display uses photo_path.';
