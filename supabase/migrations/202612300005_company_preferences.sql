-- Preserve profile extensions, including on saves from older clients.
do $migration$
declare
  src text := pg_get_functiondef('public.ridge_api(text,jsonb)'::regprocedure);
  old_code text := $old$profile=jsonb_build_object('address',d->>'address','phone',d->>'phone','gst',d->>'gst','email',d->>'email')$old$;
  new_code text := $new$profile=coalesce(ridge_companies.profile,'{}'::jsonb)
    || jsonb_build_object('address',d->>'address','phone',d->>'phone','gst',d->>'gst','email',d->>'email')
    || case when jsonb_typeof(d->'crm')='object' then jsonb_build_object('crm',d->'crm') else '{}'::jsonb end
    || case when jsonb_typeof(d->'quotations')='boolean' then jsonb_build_object('quotations',d->'quotations') else '{}'::jsonb end$new$;
begin
  if strpos(src,new_code)>0 then return; end if;
  if strpos(src,old_code)=0 or strpos(src,'if not boss then')=0 then raise exception 'Review company API before upgrading'; end if;
  execute replace(src,old_code,new_code);
end $migration$;