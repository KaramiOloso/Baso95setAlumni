-- BASO: prevent repayment submissions/verification exceeding disbursed principal.
create or replace function public.validate_baso_loan_repayment()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  disbursed_amount numeric(12,2);
  member_owner uuid;
  already_allocated numeric(12,2);
begin
  select d.amount, d.member_id
    into disbursed_amount, member_owner
    from public.loan_disbursements d
    where d.loan_application_id = new.loan_application_id
    for update;

  if not found then
    raise exception 'This loan has not been disbursed.';
  end if;

  if member_owner <> new.member_id then
    raise exception 'Repayment member does not match the disbursed loan.';
  end if;

  if new.status in ('pending','verified') then
    select coalesce(sum(r.amount), 0)
      into already_allocated
      from public.loan_repayments r
      where r.loan_application_id = new.loan_application_id
        and r.status in ('pending','verified')
        and r.id <> new.id;

    if already_allocated + new.amount > disbursed_amount then
      raise exception 'Repayment exceeds the remaining disbursed principal.';
    end if;
  end if;

  return new;
end;
$$;

drop trigger if exists validate_baso_loan_repayment
  on public.loan_repayments;
create trigger validate_baso_loan_repayment
before insert or update on public.loan_repayments
for each row execute function public.validate_baso_loan_repayment();

revoke all on function public.validate_baso_loan_repayment() from public;
