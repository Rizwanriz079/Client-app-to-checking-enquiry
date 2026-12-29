begin;
create schema if not exists ashcrest_private;
revoke all on schema ashcrest_private from public, anon, authenticated;

-- A new Auth identity is deliberately NOT a CRM member until activation.
create table if not exists ashcrest_private.activations (
  employee_id int primary key references public.ridge_employees on delete cascade,
  account uuid unique not null references auth.users on delete restrict,
  pending boolean not null default true
);
revoke all on ashcrest_private.activations from public, anon, authenticated;

create or replace function ashcrest_private.provision_employee()
returns trigger language plpgsql security definer set search_path='' as $$
declare
  invitation jsonb := new.raw_app_meta_data->'ashcrest_invitation';
  company uuid;
  staff_id int;
  actor int;
begin
  if invitation is null then return new; end if;
  select company_id,id into strict company,actor from public.ridge_employees
    where user_id=(invitation->>'issuer')::uuid and active and role='Super Admin'
    for share;
  if invitation->>'role' not in ('Manager','Sales','Employee','Admin')
     or jsonb_typeof(invitation->'rights') is distinct from 'array'
     or nullif(new.encrypted_password,'') is null then
    raise exception 'Invalid employee invitation';
  end if;
  insert into public.ridge_employees(company_id,email,name,role,department,rights)
    values(company,lower(trim(new.email)),invitation->>'name',invitation->>'role',
      invitation->>'department',invitation->'rights')
    on conflict(email) do update set email=excluded.email
      where ridge_employees.company_id=excluded.company_id
        and ridge_employees.active and ridge_employees.user_id is null
        and ridge_employees.role<>'Super Admin'
    returning id into strict staff_id;
  insert into public.ridge_events values(company,actor,'invite',staff_id,now());
  update public.ridge_updates set tick=tick+1 where company_id=company;
  insert into ashcrest_private.activations(employee_id,account) values(staff_id,new.id);
  return new;
end $$;
drop trigger if exists ashcrest_provision on auth.users;
create trigger ashcrest_provision after insert on auth.users
  for each row when (new.raw_app_meta_data ? 'ashcrest_invitation')
  execute function ashcrest_private.provision_employee();

create or replace function ashcrest_private.password_changed()
returns trigger language plpgsql security definer set search_path='' as $$
begin
  update ashcrest_private.activations set pending=false where account=new.id and pending;
  return new;
end $$;
drop trigger if exists ashcrest_password_changed on auth.users;
create trigger ashcrest_password_changed after update of encrypted_password on auth.users
  for each row when (old.encrypted_password is distinct from new.encrypted_password
    and new.encrypted_password <> '' and new.email_confirmed_at is not null)
  execute function ashcrest_private.password_changed();

create or replace function ashcrest_private.check_activation()
returns trigger language plpgsql security definer set search_path='' as $$
begin
  if exists(select from ashcrest_private.activations where employee_id=new.id
            and (pending or account<>new.user_id)) then
    raise exception 'Change your temporary password before joining.';
  end if;
  return new;
end $$;
drop trigger if exists ashcrest_check_activation on public.ridge_employees;
create trigger ashcrest_check_activation before update of user_id on public.ridge_employees
  for each row when (new.user_id is not null)
  execute function ashcrest_private.check_activation();

create or replace function public.ashcrest_password_pending()
returns boolean language sql stable security definer set search_path='' as $$
  select exists(select from ashcrest_private.activations where account=auth.uid() and pending)
$$;
create or replace function public.ashcrest_can_provision()
returns boolean language sql stable security definer set search_path='' as $$
  select exists(select from public.ridge_employees where user_id=auth.uid() and active and role='Super Admin')
$$;
revoke all on function public.ashcrest_password_pending(), public.ashcrest_can_provision() from public,anon;
grant execute on function public.ashcrest_password_pending(), public.ashcrest_can_provision() to authenticated;
commit;
