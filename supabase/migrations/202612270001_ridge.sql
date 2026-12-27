-- Ridge 1.4 / fresh Supabase project. Existing objects are never dropped.
create table public.ridge_companies (
 id uuid primary key default gen_random_uuid(), name text not null check(length(trim(name))>0),
 profile jsonb not null, voice boolean not null default true, quality boolean not null default true,
 payments boolean not null default false, commission numeric(5,2) check(commission between 0 and 100),
 created_at timestamptz default now());
create table public.ridge_employees (
 id int generated always as identity primary key,company_id uuid not null references public.ridge_companies,
 user_id uuid unique references auth.users, email text unique not null check(email=lower(trim(email)) and position('@' in email)>1),
 name text not null check(trim(name)<>''),role text not null check(role in ('Super Admin','Admin','Sales','Manager','Employee')),
 department text,rights jsonb not null,active boolean not null default true,unique(company_id,id));
create unique index ridge_one_owner on public.ridge_employees(company_id) where role='Super Admin';
create table public.ridge_products (
 company_id uuid not null references public.ridge_companies,id uuid primary key default gen_random_uuid(),
 name text not null check(trim(name)<>''),category text not null,colour text not null,rate numeric(12,2) not null check(rate>0),
 labour numeric(12,2) not null check(labour>0),size numeric(8,2) not null,coverage numeric(8,2) not null check(coverage>0 and coverage<=size),photo text);
create table public.ridge_leads (
 company_id uuid not null, id integer not null check(id between 1 and 20000000),assigned_to int not null,
 revision int not null default 1,body jsonb not null, customer text generated always as (body->>'name') stored,
 stage text generated always as (body->>'stage') stored,
 agreed numeric(14,2) check(agreed>=0), commission_pct numeric(5,2) check(commission_pct between 0 and 100),
 updated_at timestamptz not null default now(),primary key(company_id,id),
 foreign key(company_id,assigned_to) references public.ridge_employees(company_id,id),
 check(coalesce(trim(body->>'name'),'')<>'' and jsonb_typeof(body->'history')='array'
 and body ?& array['stage','history','site','due','repeat'] and stage in ('enquiry','interested','missed','waiting','visit','quoted','confirmed','roofing','quality','done','closed','rejected')));
create index ridge_assignment on public.ridge_leads(company_id,assigned_to);
create table public.ridge_payments (
 company_id uuid not null,lead_id int not null,id uuid primary key,amount numeric(14,2) not null check(amount>0),
 created_by int not null,created_at timestamptz default now(),foreign key(company_id,lead_id) references public.ridge_leads on delete restrict);
create table public.ridge_site_media (
 company_id uuid not null,lead_id int not null,path text primary key,stage text not null,created_by int not null,
 created_at timestamptz default now(),foreign key(company_id,lead_id) references public.ridge_leads on delete restrict);
create table public.ridge_updates(company_id uuid primary key references public.ridge_companies, tick bigint not null default 1);
create table public.ridge_events(company_id uuid not null,employee_id int not null,action text not null,item int,at timestamptz default now());
do $$
declare t text;
begin
 foreach t in array array['companies','employees','products','leads','payments','site_media','updates','events'] loop
 execute format('alter table public.ridge_%I enable row level security',t);
 execute format('revoke all on public.ridge_%I from anon, authenticated, public',t);
 end loop;
end $$;
create function public.ridge_member(cid uuid) returns boolean language sql stable security definer set search_path='' as $$
 select exists(select from public.ridge_employees where user_id=auth.uid() and active and company_id=cid)
$$;
revoke all on function public.ridge_member(uuid) from public,anon;
grant execute on function public.ridge_member(uuid) to authenticated;
grant select on public.ridge_updates to authenticated;
create policy ridge_notify on public.ridge_updates for select to authenticated using(public.ridge_member(company_id));
do $$ begin
 if exists(select from pg_publication where pubname='supabase_realtime') then
 alter publication supabase_realtime add table public.ridge_updates;
 end if;
end $$;

create function public.ridge_api(op text,d jsonb default '{}') returns jsonb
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
    coalesce((d->>'voice')::boolean,true),coalesce((d->>'quality')::boolean,true),coalesce((d->>'payments')::boolean,false),nullif(d->>'commission','')::numeric)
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
   'profile',c.profile||jsonb_build_object('company',c.name,'voice',c.voice,'payments',c.payments,'quality',c.quality,'commission',c.commission),
   'users',coalesce((select jsonb_agg(jsonb_build_object('id',id,'name',name,'department',department,'role',role,'active',active::int,
    'email',case when boss then email end,'rights',case when boss then rights::text end,'joined',user_id is not null) order by name)
    from public.ridge_employees where company_id=cid and (boss or id=actor or (active and (scope or e.rights?'assign')))),'[]'),
   'products',coalesce((select jsonb_agg(to_jsonb(p) order by name) from public.ridge_products p where company_id=cid and e.rights?'view'),'[]'),
   'payments',coalesce((select jsonb_agg(to_jsonb(p) order by created_at desc) from public.ridge_payments p where company_id=cid and lead_id=any(lids) and c.payments and e.rights?'finance'),'[]'),
   'media',coalesce((select jsonb_agg(to_jsonb(m) order by created_at desc) from public.ridge_site_media m where company_id=cid and lead_id=any(lids)),'[]'));
 elsif op in ('company','invite','permissions') then
  if not boss then raise exception 'Super Admin only';end if;
  if op='company' then
   update public.ridge_companies set name=d->>'company',profile=jsonb_build_object('address',d->>'address','phone',d->>'phone','gst',d->>'gst','email',d->>'email'),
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
revoke all on function public.ridge_api(text,jsonb) from public,anon;
grant execute on function public.ridge_api(text,jsonb) to authenticated;

insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
 values('ridge-private','ridge-private',false,20971520,array['image/jpeg','image/png','image/webp','video/mp4']);
create function public.ridge_file(path text,writing boolean) returns boolean language sql stable security definer set search_path='' as $$
select exists(select from public.ridge_employees e where e.user_id=auth.uid() and e.active and e.rights?'view'
 and split_part(path,'/',1)=e.company_id::text and path ~ '^[a-f0-9-]+/(catalogue|[0-9]+)/[a-f0-9-]+[.](jpg|png|webp|mp4)$'
 and case when split_part(path,'/',2)='catalogue' then not writing or e.role='Super Admin' or (e.role='Manager' and e.rights?'catalogue')
 else (not writing or e.rights?'edit') and exists(select from public.ridge_leads l where l.company_id=e.company_id and l.id::text=split_part(path,'/',2)
 and (l.assigned_to=e.id or e.rights?'team')) end)
$$;
revoke all on function public.ridge_file(text,boolean) from public,anon;
grant execute on function public.ridge_file(text,boolean) to authenticated;
create policy ridge_read on storage.objects for select to authenticated using(bucket_id='ridge-private' and public.ridge_file(name,false));
create policy ridge_upload on storage.objects for insert to authenticated with check(bucket_id='ridge-private' and public.ridge_file(name,true));

-- Optional, server-only Meta endpoint. Deduplicate retries by provider lead ID.
create table public.ridge_meta_receipts(company_id uuid references public.ridge_companies,provider_id text,primary key(company_id,provider_id));
alter table public.ridge_meta_receipts enable row level security;
revoke all on public.ridge_meta_receipts from public,anon,authenticated;
create function public.ridge_meta(cid uuid,external_id text,customer text,mobile text,site text) returns void
 language plpgsql security definer set search_path='' as $$
declare actor int; n int;
begin
 select id into strict actor from public.ridge_employees where company_id=cid and active and role='Super Admin';
 insert into public.ridge_meta_receipts values(cid,external_id) on conflict do nothing;
 if not found then return;end if;
 n:=1+floor(random()*19999998)::int;
 insert into public.ridge_leads(company_id,id,assigned_to,body)
 values(cid,n,actor,jsonb_build_object('id',n,'name',customer,'phone',mobile,'site',site,'stage','enquiry','received',now(),
  'due',floor(extract(epoch from (now()+interval '4 hours'))*1000)::bigint,'repeat',true,'history',jsonb_build_array('Meta Lead Ads'),
  'extras',jsonb_build_object('source','Other','referrer','Meta Lead Ads')));
 insert into public.ridge_events values(cid,actor,'meta',n,now());
 update public.ridge_updates set tick=tick+1 where company_id=cid;
end $$;
revoke all on function public.ridge_meta(uuid,text,text,text,text) from public,anon,authenticated;
grant execute on function public.ridge_meta(uuid,text,text,text,text) to service_role;

-- Pending deliveries are intentionally not sent by this migration.
create table public.ridge_notification_queue(
 id uuid primary key default gen_random_uuid(),company_id uuid not null,lead_id integer not null,
 recipient integer not null, revision integer not null, reason text not null,created_at timestamptz default now(),sent_at timestamptz,
 foreign key(company_id,recipient) references public.ridge_employees(company_id,id),
 foreign key(company_id,lead_id) references public.ridge_leads on delete cascade);
alter table public.ridge_notification_queue enable row level security;
revoke all on public.ridge_notification_queue from public,anon,authenticated;
create function public.ridge_enqueue() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if tg_op='INSERT' or old.assigned_to is distinct from new.assigned_to then
  delete from public.ridge_notification_queue where company_id=new.company_id and lead_id=new.id and sent_at is null;
  insert into public.ridge_notification_queue(company_id,lead_id,recipient,revision,reason)
   values(new.company_id,new.id,new.assigned_to,new.revision,case when tg_op='INSERT' then 'new' else 'assigned' end);
 end if;
 return new;
end $$;
revoke all on function public.ridge_enqueue() from public,anon,authenticated;
create trigger ridge_assignment_notification after insert or update of assigned_to on public.ridge_leads for each row execute function public.ridge_enqueue();
