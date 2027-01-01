create table public.ridge_staff_activity(
 company_id uuid not null,lead_id int not null,employee_id int not null,
 kind text not null check(kind in ('entered','attended')),
 recorded_at timestamptz not null default now(),
 primary key(company_id,lead_id,employee_id,kind),
 foreign key(company_id,lead_id) references public.ridge_leads(company_id,id) on delete cascade,
 foreign key(company_id,employee_id) references public.ridge_employees(company_id,id)
);
alter table public.ridge_staff_activity enable row level security;
revoke all on public.ridge_staff_activity from public, anon, authenticated;

create function public.ridge_record_staff_activity() returns trigger
language plpgsql security definer set search_path='' as $$
declare actor int;
begin
 select id into actor from public.ridge_employees
 where company_id=new.company_id and active and user_id=auth.uid();
 if actor is null then return new; end if;
 if tg_op='INSERT' then
  insert into public.ridge_staff_activity(company_id,lead_id,employee_id,kind)
  values(new.company_id,new.id,actor,'entered') on conflict do nothing;
 end if;
 if new.body#>>'{extras,contactMark}' is not null and
    (tg_op='INSERT' or new.body#>>'{extras,contactMark}' is distinct from old.body#>>'{extras,contactMark}') then
  insert into public.ridge_staff_activity(company_id,lead_id,employee_id,kind)
  values(new.company_id,new.id,actor,'attended') on conflict do nothing;
 end if;
 return new;
end $$;
revoke all on function public.ridge_record_staff_activity() from public,anon,authenticated;
create trigger ridge_staff_activity_log after insert or update of body on public.ridge_leads
 for each row execute function public.ridge_record_staff_activity();

create function public.ridge_employee_report(date_from date default null,date_to date default null)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare cid uuid;
begin
 select company_id into cid from public.ridge_employees
 where user_id=auth.uid() and active and
 (role='Super Admin' or (role='Admin' and rights ?& array['view','employee_report']));
 if cid is null then raise exception 'Employee report access denied' using errcode='42501'; end if;
 return (
 with leads as (
 select id,assigned_to,agreed,stage,stage in ('confirmed','roofing','quality','done') won,
 regexp_replace(body->>'phone','[^0-9]','','g') phone
 from public.ridge_leads where company_id=cid and body#>>'{extras,removedAt}' is null
 and (date_from is null or left(body->>'received',10)>=to_char(date_from,'YYYY-MM-DD'))
 and (date_to is null or left(body->>'received',10)<=to_char(date_to,'YYYY-MM-DD'))
 ), sales as (
 select assigned_to,count(*) assigned,count(*) filter(where won) wins,
 count(*) filter(where won and agreed is null) missing,
 sum(agreed) filter(where won) amount,
 count(*) filter(where stage='quoted') quoted,
 count(*) filter(where stage='rejected') lost
 from leads group by assigned_to
 ), contacts as (
 select a.employee_id,count(*) filter(where a.kind='entered') entered,
 count(distinct case when l.phone ~ '^(91)?[0-9]{10}$' then right(l.phone,10) else 'lead-'||l.id end)
 filter(where a.kind='attended') attended
 from public.ridge_staff_activity a join leads l on a.lead_id=l.id
 where a.company_id=cid group by a.employee_id
 )
 select coalesce(jsonb_agg(jsonb_build_object('id',e.id,'name',e.name,'department',e.department,
 'assigned',coalesce(s.assigned,0),'wins',coalesce(s.wins,0),'amount',coalesce(s.amount,0),
 'missing',coalesce(s.missing,0),'quoted',coalesce(s.quoted,0),'lost',coalesce(s.lost,0),
 'entered',coalesce(c.entered,0),'attended',coalesce(c.attended,0))
 order by s.amount desc nulls last,e.name,e.id),'[]'::jsonb)
 from public.ridge_employees e left join sales s on s.assigned_to=e.id
 left join contacts c on c.employee_id=e.id where e.company_id=cid
 );
end $$;
revoke all on function public.ridge_employee_report(date,date) from public,anon;
grant execute on function public.ridge_employee_report(date,date) to authenticated;
