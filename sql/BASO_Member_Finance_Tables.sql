-- BASO 95 Cooperative: member contributions and loan applications
-- Run once in Supabase SQL Editor after confirming the member_profiles and
-- public.is_baso_admin() objects are already installed.
-- This creates submission records only; it does not process payments or disburse loans.
-- Only profiles with approval_status='approved' can submit either type of record.

create or replace function public.is_baso_approved_member()
returns boolean
language sql
stable
security definer
set search_path = ''
as $
  select exists (
    select 1
    from public.member_profiles
    where id = (select auth.uid())
      and approval_status = 'approved'
  );
$;

revoke all on function public.is_baso_approved_member() from public;
grant execute on function public.is_baso_approved_member() to authenticated;

grant execute on function public.is_baso_admin() to authenticated;

create table if not exists public.member_contributions (
  id uuid primary key default gen_random_uuid(),
  member_id uuid not null references auth.users(id) on delete cascade,
  contribution_type text not null
    check (contribution_type in ('thrift','share_capital','admin_levy','other')),
  amount numeric(12,2) not null check (amount > 0),
  payment_method text not null
    check (payment_method in ('bank_transfer','cash','other')),
  payment_reference text,
  payment_date date not null default current_date,
  member_note text,
  status text not null default 'pending'
    check (status in ('pending','verified','rejected')),
  officer_note text,
  verified_by uuid references auth.users(id),
  verified_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint member_contributions_verification_consistency
    check (
      (status = 'verified' and verified_by is not null and verified_at is not null)
      or status <> 'verified'
    )
);

create index if not exists member_contributions_member_date_idx
  on public.member_contributions(member_id, payment_date desc);

alter table public.member_contributions enable row level security;

drop policy if exists "Members view own contributions" on public.member_contributions;
create policy "Members view own contributions"
  on public.member_contributions for select to authenticated
  using (auth.uid() = member_id);

drop policy if exists "Admins view all contributions" on public.member_contributions;
create policy "Admins view all contributions"
  on public.member_contributions for select to authenticated
  using (public.is_baso_admin());

drop policy if exists "Members submit own contributions" on public.member_contributions;
create policy "Members submit own contributions"
  on public.member_contributions for insert to authenticated
  with check (
    auth.uid() = member_id
    and public.is_baso_approved_member()
    and status = 'pending'
    and verified_by is null
    and verified_at is null
  );

drop policy if exists "Admins review contributions" on public.member_contributions;
create policy "Admins review contributions"
  on public.member_contributions for update to authenticated
  using (public.is_baso_admin())
  with check (public.is_baso_admin());

revoke all on public.member_contributions from anon;
revoke all on public.member_contributions from authenticated;
grant select, insert, update on public.member_contributions to authenticated;

create table if not exists public.loan_applications (
  id uuid primary key default gen_random_uuid(),
  member_id uuid not null references auth.users(id) on delete cascade,
  requested_amount numeric(12,2) not null check (requested_amount > 0),
  purpose text not null check (char_length(trim(purpose)) between 10 and 2000),
  requested_term_months integer not null
    check (requested_term_months between 1 and 36),
  status text not null default 'pending'
    check (status in ('pending','under_review','recommended','approved','rejected','withdrawn')),
  committee_note text,
  approved_amount numeric(12,2) check (approved_amount is null or approved_amount > 0),
  reviewed_by uuid references auth.users(id),
  reviewed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists loan_applications_member_date_idx
  on public.loan_applications(member_id, created_at desc);

alter table public.loan_applications enable row level security;

drop policy if exists "Members view own loan applications" on public.loan_applications;
create policy "Members view own loan applications"
  on public.loan_applications for select to authenticated
  using (auth.uid() = member_id);

drop policy if exists "Admins view all loan applications" on public.loan_applications;
create policy "Admins view all loan applications"
  on public.loan_applications for select to authenticated
  using (public.is_baso_admin());

drop policy if exists "Members submit own loan applications" on public.loan_applications;
create policy "Members submit own loan applications"
  on public.loan_applications for insert to authenticated
  with check (
    auth.uid() = member_id
    and public.is_baso_approved_member()
    and status = 'pending'
    and reviewed_by is null
    and reviewed_at is null
    and approved_amount is null
  );

drop policy if exists "Admins review loan applications" on public.loan_applications;
create policy "Admins review loan applications"
  on public.loan_applications for update to authenticated
  using (public.is_baso_admin())
  with check (public.is_baso_admin());

revoke all on public.loan_applications from anon;
revoke all on public.loan_applications from authenticated;
grant select, insert, update on public.loan_applications to authenticated;

-- The authenticated member can never delete or directly edit a submission.
-- Admin review is limited by the is_baso_admin() function and RLS policies.
