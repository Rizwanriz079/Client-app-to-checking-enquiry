-- Single-company Ashcrest deployment. No existing company or user is changed.
begin;
lock table public.ridge_companies in share row exclusive mode;
create schema if not exists ashcrest_private;
revoke all on schema ashcrest_private from public, anon, authenticated;
create table if not exists ashcrest_private.setup_lock (
  claimed boolean primary key check (claimed)
);
revoke all on ashcrest_private.setup_lock from public, anon, authenticated;
insert into ashcrest_private.setup_lock
select true where exists(select 1 from public.ridge_companies)
on conflict do nothing;

create or replace function ashcrest_private.claim_setup()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  -- The unique row serializes concurrent registrations, including older clients.
  insert into ashcrest_private.setup_lock values(true) on conflict do nothing;
  if not found then
    raise exception 'Company already registered. Sign in instead.';
  end if;
  return new;
end $$;
revoke all on function ashcrest_private.claim_setup() from public, anon, authenticated;
drop trigger if exists ashcrest_claim_setup on public.ridge_companies;
create trigger ashcrest_claim_setup before insert on public.ridge_companies
for each row execute function ashcrest_private.claim_setup();

-- An administrative TRUNCATE during a database reset reopens setup.
-- Normal DELETE, reinstall and sign-out never reopen it.
create or replace function ashcrest_private.reset_setup()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  delete from ashcrest_private.setup_lock;
  return null;
end $$;
revoke all on function ashcrest_private.reset_setup() from public, anon, authenticated;
revoke truncate on public.ridge_companies from public, anon, authenticated;
drop trigger if exists ashcrest_reset_setup on public.ridge_companies;
create trigger ashcrest_reset_setup after truncate on public.ridge_companies
for each statement execute function ashcrest_private.reset_setup();

create or replace function public.ashcrest_setup_open()
returns boolean language sql stable security definer set search_path = '' as $$
  select not exists(select 1 from ashcrest_private.setup_lock)
     and not exists(select 1 from public.ridge_companies)
$$;
revoke all on function public.ashcrest_setup_open() from public;
grant execute on function public.ashcrest_setup_open() to anon, authenticated;
notify pgrst, 'reload schema';
commit;
