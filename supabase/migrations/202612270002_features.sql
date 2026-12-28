alter table public.ridge_companies alter column quality set default false;
create or replace function public.ridge_api(op text,d jsonb default '{}') returns jsonb
language plpgsql security definer set search_path='' as $$
declare
 u uuid:=auth.uid(); mail text; e public.ridge_employees; c public.ridge_companies; l public.ridge_leads;
 cid uuid; boss boolean; scope boolean; rec jsonb; result jsonb:='{}'; lids integer[]; target int; n int;
 actor int; r jsonb; x jsonb; pct numeric; val numeric; identity_id int; fp text;
begin
 select lower(email) into mail from auth.users where id=u and email_confirmed_at is not null;
 if mail is null then raise exception 'Verify your email before setup';end if;
 if op='join' then
  update public.ridge_employees set user_id=u where email=mail and user_id is null and active;
 end if;
 if op='register' then
  insert into public.ridge_companies(name,profile,voice,quality,payments,commission)
  values(d->>'company',d-array['name','password','login','rights','role','commission','quality','payments','voice'],
    coalesce((d->>'voice')::boolean,true),coalesce((d->>'quality')::boolean,false),coalesce((d->>'payments')::boolean,false),nullif(d->>'commission','')::numeric)
  returning id into cid;
  insert into public.ridge_employees(company_id,user_id,email,name,role,department,rights)
  values(cid,u,mail,d->>'name','Super Admin','Management','["view","create","edit","delete","import","export","team","assign","voice","catalogue","finance"]');
  insert into public.ridge_updates(company_id)values(cid);
 end if;
 select * into e from public.ridge_employees where user_id=u and active;
 if e.id is null then raise exception 'No active employee. Register a company or ask your Super Admin.';end if;
 cid:=e.company_id;actor:=e.id;boss:=e.role='Super Admin';scope:=e.rights?'team';
 select * into c from public.ridge_companies where id=cid;
 if op in ('state','join','register','export') then
  if op='export' and not(e.rights?'export') then raise exception 'Export denied';end if;
  select array_agg(id) into lids from public.ridge_leads where company_id=cid and e.rights?'view' and (scope or assigned_to=actor);
  select jsonb_build_object('tasks',coalesce(jsonb_agg(body||jsonb_build_object('_rev',revision,'_owner',assigned_to,
    '_agreed',agreed,'_pct',commission_pct) order by updated_at desc),'[]')) into result from public.ridge_leads where company_id=cid and id=any(lids);
  if op='export' then return result;end if;
  return result||jsonb_build_object('uid',actor,'name',e.name,'email',mail,'department',e.department,'role',e.role,'rights',e.rights,'cid',cid,
   'profile',c.profile||jsonb_build_object('quotations',coalesce((c.profile->>'quotations')::boolean,false),'company',c.name,'voice',c.voice,'payments',c.payments,'quality',c.quality,'commission',c.commission),
   'users',coalesce((select jsonb_agg(jsonb_build_object('id',id,'name',name,'department',department,'role',role,'active',active::int,
    'email',case when boss then email end,'rights',case when boss then rights::text end,'joined',user_id is not null) order by name)
    from public.ridge_employees where company_id=cid and (boss or id=actor or (active and (scope or e.rights?'assign')))),'[]'),
   'products',coalesce((select jsonb_agg(to_jsonb(p) order by name) from public.ridge_products p where company_id=cid and e.rights?'view'),'[]'),
   'payments',coalesce((select jsonb_agg(to_jsonb(p) order by created_at desc) from public.ridge_payments p where company_id=cid and lead_id=any(lids) and c.payments and e.rights?'finance'),'[]'),
   'media',coalesce((select jsonb_agg(to_jsonb(m) order by created_at desc) from public.ridge_site_media m where company_id=cid and lead_id=any(lids)),'[]'));
 elsif op in ('company','invite','permissions') then
  if not boss then raise exception 'Super Admin only';end if;
  if op='company' then
   update public.ridge_companies set name=d->>'company',profile=jsonb_build_object('address',d->>'address','phone',d->>'phone','gst',d->>'gst','email',d->>'email','quotations',coalesce((d->>'quotations')::boolean,(profile->>'quotations')::boolean,false)),
   quality=(d->>'quality')::boolean,payments=(d->>'payments')::boolean,voice=(d->>'voice')::boolean,
   commission=nullif(d->>'commission','')::numeric where id=cid;
  else
   if (d->>'role')='Super Admin' or jsonb_typeof(d->'rights')<>'array' then raise exception 'Invalid permissions';end if;
   if op='invite' then
    insert into public.ridge_employees(company_id,email,name,role,department,rights)
    values(cid,lower(trim(d->>'login')),d->>'name',d->>'role',d->>'department',d->'rights') returning id into n;
   else
    n:=(d->>'id')::int;
    update public.ridge_employees set role=d->>'role',department=d->>'department',rights=d->'rights',active=(d->>'active')::boolean where company_id=cid and id=n and role<>'Super Admin';
    if not found then raise exception 'Employee not found';end if;
   end if;
  end if;
 elsif op='product' then
  if not (boss or (e.role='Manager' and e.rights?'catalogue')) then raise exception 'Catalogue access denied';end if;
  fp:=nullif(d->>'photo','');
  if fp is not null and not starts_with(fp,cid::text||'/catalogue/') then raise exception 'Invalid product path';end if;
  insert into public.ridge_products(company_id,id,name,category,colour,rate,labour,size,coverage,photo)
  values(cid,coalesce((d->>'id')::uuid,gen_random_uuid()),d->>'name',d->>'category',d->>'colour',(d->>'rate')::numeric,
   (d->>'labour')::numeric,(d->>'size')::numeric,(d->>'coverage')::numeric,fp)
  on conflict(id) do update set name=excluded.name,category=excluded.category,colour=excluded.colour,rate=excluded.rate,labour=excluded.labour,
   size=excluded.size,coverage=excluded.coverage,photo=excluded.photo where public.ridge_products.company_id=cid;
 elsif op in ('save','delete','import','assign','payment','media') and e.rights?'view' then
  if op='import' and not(e.rights?'import' and e.rights?'create') then raise exception 'Import denied';end if;
  for rec in select value from jsonb_array_elements(case when op='import' then d->'tasks' else jsonb_build_array(d) end) loop
   n:=(rec->>'id')::int;
   select * into l from public.ridge_leads where company_id=cid and id=n for update;
   if l.id is not null and not(scope or l.assigned_to=actor) then raise exception 'Lead access denied';end if;
   if l.id is null and op not in ('save','import') then raise exception 'Missing lead';end if;
   if op in ('save','import','delete','assign') and (coalesce(l.revision,0)<>coalesce((rec->>'_rev')::int,0) or (op='import' and l.id is not null)) then raise exception 'Refresh records before editing';end if;
   if op='delete' and e.rights?'delete' then
    delete from public.ridge_leads where company_id=cid and id=n;
   elsif op='assign' and e.rights?'assign' then
    target:=(rec->>'employee')::int;
    if not exists(select from public.ridge_employees where company_id=cid and id=target and active and rights?'view') then raise exception 'Unavailable employee';end if;
    update public.ridge_leads set assigned_to=target,revision=revision+1,updated_at=now() where company_id=cid and id=n;
   elsif op='payment' and c.payments and e.rights?'finance' then
    insert into public.ridge_payments(company_id,lead_id,id,amount,created_by)values(cid,n,(d->>'receipt')::uuid,(d->>'amount')::numeric,actor);
   elsif op='media' and e.rights?'edit' then
    fp:=d->>'path';
    if not starts_with(fp,cid::text||'/'||n::text||'/') then raise exception 'Invalid media path';end if;
    insert into public.ridge_site_media(company_id,lead_id,path,stage,created_by)values(cid,n,fp,l.stage,actor);
   elsif op in ('save','import') and ((l.id is null and e.rights?'create') or (l.id is not null and e.rights?'edit')) then
    x:=rec->'extras';val:=nullif(x->>'agreed','')::numeric;
    pct:=case when x->>'source'='Freelancer' then coalesce(l.commission_pct,c.commission) end;
    if not coalesce((c.profile->>'quotations')::boolean,false) and rec->>'stage'='quoted' and l.stage is distinct from 'quoted' then raise exception 'Quotations disabled';end if;
    if not c.quality and rec->>'stage'='quality' and l.stage is distinct from 'quality' then raise exception 'Inspection disabled';end if;
    if not c.quality then rec:=jsonb_set(rec,'{extras}',(coalesce(x,'{}')-array['qc','checks'])||jsonb_build_object('qc',coalesce(l.body#>>'{extras,qc}',''),'checks',coalesce(l.body#>'{extras,checks}','{}')));end if;
    rec:=rec-array['_rev','_owner','_agreed','_pct'];
    if l.id is null then insert into public.ridge_leads(company_id,id,assigned_to,body,agreed,commission_pct)values(cid,n,actor,rec,val,pct);
    else update public.ridge_leads set body=rec,revision=revision+1,updated_at=now(),agreed=val,commission_pct=pct where company_id=cid and id=n;end if;
    result:=jsonb_build_object('rev',coalesce(l.revision,0)+1);
   else raise exception 'Permission denied';end if;
  end loop;
 else raise exception 'Action unavailable';end if;
 insert into public.ridge_events values(cid,actor,op,n,now());
 update public.ridge_updates set tick=tick+1 where company_id=cid;
 return result;
end $$;
