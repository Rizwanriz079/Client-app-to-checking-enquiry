begin;
create or replace function ashcrest_private.may_add_staff(e public.ridge_employees)
returns boolean language sql immutable set search_path='' as $$
  select coalesce(e.active and (e.role='Super Admin' or (
    e.rights ?& array['view','add_staff'] and trim(e.department)<>''
    and (e.role='Manager' or (e.role='Employee' and exists(
      select from jsonb_array_elements_text(e.rights) as items(right_name)
      where lower(right_name)='title:sales manager'
    )))
  )),false)
$$;
create or replace function public.ashcrest_can_provision()
returns boolean language sql stable security definer set search_path='' as $$
  select exists(select from public.ridge_employees e
    where user_id=auth.uid() and ashcrest_private.may_add_staff(e))
$$;
create or replace function ashcrest_private.provision_employee()
returns trigger language plpgsql security definer set search_path='' as $$
declare
  invitation jsonb := new.raw_app_meta_data->'ashcrest_invitation';
  company uuid;
  staff_id int;
  actor int;
  issuer public.ridge_employees;
begin
  if invitation is null then return new; end if;
  select * into strict issuer from public.ridge_employees
    where user_id=(invitation->>'issuer')::uuid and active for share;
  if not ashcrest_private.may_add_staff(issuer) then
    raise exception 'Employee creation not authorized';
  end if;
  company := issuer.company_id;
  actor := issuer.id;
  if issuer.role <> 'Super Admin' then
    if invitation->>'role' is distinct from 'Employee'
        or invitation->>'department' is distinct from issuer.department
        or not coalesce(invitation->'rights' ? 'view', false)
        or not (invitation->'rights' <@ '["view","edit"]'::jsonb)
        or not (invitation->'rights' <@ issuer.rights) then
      raise exception 'Invalid delegated role or permissions';
    end if;
  end if;
  if invitation->>'role' not in ('Manager','Sales','Employee','Admin')
     or jsonb_typeof(invitation->'rights') is distinct from 'array'
     or nullif(new.encrypted_password,'') is null then
    raise exception 'Invalid employee invitation';
  end if;
  insert into public.ridge_employees(company_id,email,name,role,department,rights)
    values(company,lower(trim(new.email)),invitation->>'name',invitation->>'role',
      invitation->>'department',invitation->'rights')
    on conflict(email) do update set email=excluded.email
      where issuer.role='Super Admin' and ridge_employees.company_id=excluded.company_id
        and ridge_employees.active and ridge_employees.user_id is null
        and ridge_employees.role<>'Super Admin'
    returning id into strict staff_id;
  insert into public.ridge_events values(company,actor,'invite',staff_id,now());
  update public.ridge_updates set tick=tick+1 where company_id=company;
  insert into ashcrest_private.activations(employee_id,account) values(staff_id,new.id);
  return new;
end $$;
commit;
