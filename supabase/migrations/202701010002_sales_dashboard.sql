create function public.ridge_sales_dashboard(personal boolean,date_from date default null,date_to date default null)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare cid uuid; actor int; show_amount boolean;
begin
 select company_id,id,(role='Super Admin' or rights ? 'sales_values') into cid,actor,show_amount from public.ridge_employees
 where user_id=auth.uid() and active and
 personal is not null and ((personal and rights ? 'view') or role='Super Admin' or (role='Admin' and rights ?& array['view','employee_report']));
 if cid is null then raise exception 'Employee report access denied' using errcode='42501'; end if;
 return (
 with leads as (
 select id,assigned_to,agreed,stage,stage in ('confirmed','roofing','quality','done') won,
 regexp_replace(body->>'phone','[^0-9]','','g') phone
 from public.ridge_leads where company_id=cid and body#>>'{extras,removedAt}' is null
 and (date_from is null or left(body->>'received',10)>=to_char(date_from,'YYYY-MM-DD'))
 and (date_to is null or left(body->>'received',10)<=to_char(date_to,'YYYY-MM-DD'))
 ), sales as (
 select assigned_to,count(*) assigned,
 count(*) filter(where not won and stage not in ('closed','rejected')) pending,count(*) filter(where won) wins,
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
 'assigned',coalesce(s.assigned,0),'wins',coalesce(s.wins,0),'pending',coalesce(s.pending,0),
 'quoted',coalesce(s.quoted,0),'lost',coalesce(s.lost,0),
 'entered',coalesce(c.entered,0),'attended',coalesce(c.attended,0))
 || case when show_amount then jsonb_build_object('amount',coalesce(s.amount,0),'missing',coalesce(s.missing,0)) else '{}'::jsonb end
 order by s.wins desc nulls last,e.name,e.id),'[]'::jsonb)
 from public.ridge_employees e left join sales s on s.assigned_to=e.id
 left join contacts c on c.employee_id=e.id where e.company_id=cid and (not personal or e.id=actor)
 );
end $$;

revoke all on function public.ridge_sales_dashboard(boolean,date,date) from public,anon;
grant execute on function public.ridge_sales_dashboard(boolean,date,date) to authenticated;

-- Older clients require amount fields. Refuse their request if locked.
create or replace function public.ridge_employee_report(date_from date default null,date_to date default null)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare result jsonb;
begin
 result:=public.ridge_sales_dashboard(false,date_from,date_to);
 if result->0->'amount' is null then
  raise exception 'Update Ashcrest to view counts only' using errcode='42501';
 end if;
 return result;
end $$;
