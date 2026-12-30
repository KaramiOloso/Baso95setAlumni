-- BASO 95 Cooperative: interest-free loan disbursement and repayment records
-- Run once in Supabase SQL Editor after the existing loan_applications table and
-- public.is_baso_admin() function are installed.
-- Interest-free means principal only: no interest or fees are calculated here.

create table if not exists public.loan_disbursements (
  id uuid primary key default gen_random_uuid(),
  loan_application_id uuid not null unique
    references public.loan_applications(id) on delete restrict,
  member_id uuid not null references auth.users(id) on delete restrict,
  amount numeric(12,2) not null check (amount > 0),
  disbursed_on date not null default current_date,
  payment_reference text,
  officer_note text,
  recorded_by uuid not null references auth.users(id),
  created_at timestamptz not null default now()
);

create index if not exists loan_disbursements_member_date_idx
  on public.loan_disbursements(member_id, disbursed_on desc);

create table if not exists public.loan_repayments (
  id uuid primary key default gen_random_uuid(),
  loan_application_id uuid not null
    references public.loan_applications(id) on delete restrict,
  member_id uuid not null references auth.users(id) on delete restrict,
  amount numeric(12,2) not null check (amount > 0),
  paid_on date not null default current_date,
  payment_method text not null
    check (payment_method in ('bank_transfer','cash','other')),
  payment_reference text,
  member_note text,
  status text not null default 'pending'
    check (status in ('pending','verified','rejected')),
  officer_note text,
  verified_by uuid references auth.users(id),
  verified_at timestamptz,
  created_at timestamptz not null default now(),
  constraint loan_repayments_verification_consistency
    check (
      (status = 'verified' and verified_by is not null and verified_at is not null)
      or status <> 'verified'
    )
);

create index if not exists loan_repayments_loan_date_idx
  on public.loan_repayments(loan_application_id, paid_on desc);
create index if not exists loan_repayments_member_date_idx
  on public.loan_repayments(member_id, paid_on desc);

create or replace function public.validate_baso_loan_disbursement()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  loan_row record;
begin
  select member_id, status, approved_amount
    into loan_row
    from public.loan_applications
    where id = new.loan_application_id;

  if not found then
    raise exception 'Loan application not found.';
  end if;

  if loan_row.member_id <> new.member_id then
    raise exception 'Disbursement member does not match the loan applicant.';
  end if;

  if loan_row.status <> 'approved' or loan_row.approved_amount is null then
    raise exception 'Only an approved loan with an approved amount can be disbursed.';
  end if;

  if new.amount > loan_row.approved_amount then
    raise exception 'Disbursement cannot exceed the approved loan amount.';
  end if;

  return new;
end;
$$;

drop trigger if exists validate_baso_loan_disbursement
  on public.loan_disbursements;
create trigger validate_baso_loan_disbursement
before insert or update on public.loan_disbursements
for each row execute function public.validate_baso_loan_disbursement();

alter table public.loan_disbursements enable row level security;
alter table public.loan_repayments enable row level security;

drop policy if exists "Members view own loan disbursements" on public.loan_disbursements;
create policy "Members view own loan disbursements"
  on public.loan_disbursements for select to authenticated
  using (auth.uid() = member_id);

drop policy if exists "Admins view all loan disbursements" on public.loan_disbursements;
create policy "Admins view all loan disbursements"
  on public.loan_disbursements for select to authenticated
  using (public.is_baso_admin());

drop policy if exists "Admins record loan disbursements" on public.loan_disbursements;
create policy "Admins record loan disbursements"
  on public.loan_disbursements for insert to authenticated
  with check (public.is_baso_admin() and recorded_by = auth.uid());

drop policy if exists "Members view own loan repayments" on public.loan_repayments;
create policy "Members view own loan repayments"
  on public.loan_repayments for select to authenticated
  using (auth.uid() = member_id);

drop policy if exists "Admins view all loan repayments" on public.loan_repayments;
create policy "Admins view all loan repayments"
  on public.loan_repayments for select to authenticated
  using (public.is_baso_admin());

drop policy if exists "Members submit own loan repayments" on public.loan_repayments;
create policy "Members submit own loan repayments"
  on public.loan_repayments for insert to authenticated
  with check (
    auth.uid() = member_id
    and status = 'pending'
    and verified_by is null
    and verified_at is null
    and exists (
      select 1 from public.loan_disbursements d
      where d.loan_application_id = loan_repayments.loan_application_id
        and d.member_id = auth.uid()
    )
  );

drop policy if exists "Admins review loan repayments" on public.loan_repayments;
create policy "Admins review loan repayments"
  on public.loan_repayments for update to authenticated
  using (public.is_baso_admin())
  with check (public.is_baso_admin());

revoke all on public.loan_disbursements from anon, authenticated;
revoke all on public.loan_repayments from anon, authenticated;
grant select on public.loan_disbursements to authenticated;
grant insert on public.loan_disbursements to authenticated;
grant select, insert, update on public.loan_repayments to authenticated;

revoke all on function public.validate_baso_loan_disbursement() from public;

-- This migration records principal-only disbursements and repayment submissions.
-- It does not create automatic instalment schedules or move money.
