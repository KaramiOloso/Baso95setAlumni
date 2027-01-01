-- BASO Cooperative: applicant bank account and member disbursement confirmation
-- Run once in Supabase SQL Editor.
-- Existing loan records remain valid; new applications collect the account number
-- through the portal form. RLS on loan_applications already restricts rows to
-- the applicant and approved administrators.

alter table public.loan_applications
  add column if not exists bank_account_number text;

alter table public.loan_applications
  add constraint loan_applications_bank_account_number_format
  check (
    bank_account_number is null
    or (
      char_length(trim(bank_account_number)) between 6 and 34
      and bank_account_number ~ '^[A-Za-z0-9 -]+$'
    )
  );

alter table public.loan_disbursements
  add column if not exists member_message text;

comment on column public.loan_applications.bank_account_number is
  'Applicant-provided destination account number; accessible only through existing member/admin RLS.';
comment on column public.loan_disbursements.member_message is
  'Confirmation message displayed to the applicant after an administrator records the actual transfer.';
