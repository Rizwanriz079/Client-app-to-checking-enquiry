-- Keep the old cover column readable by existing installations.
alter table public.ridge_products add column if not exists photos jsonb not null default '[]'::jsonb;
do $migration$
declare
  src text := pg_get_functiondef('public.ridge_api(text,jsonb)'::regprocedure);
  marker text := 'insert into public.ridge_products(company_id,id,name,category,colour,rate,labour,size,coverage,photo)';
begin
  if position(marker in src)=0 or position('coverage'')::numeric,fp)' in src)=0 or position('photo=excluded.photo where' in src)=0 then
    raise exception 'Unexpected product procedure version';
  end if;
  src := replace(src,marker,$gallery$
  if d ? 'photos' then
    if jsonb_typeof(d->'photos') <> 'array' or jsonb_array_length(d->'photos') > 10
      or (d->'photos'->>0) is distinct from fp
      or exists(select 1 from jsonb_array_elements_text(d->'photos') as paths(path)
        where path is null or not starts_with(path,cid::text||'/catalogue/')
        or split_part(path,'/',3) !~ '^[a-zA-Z0-9_-]+[.](jpg|jpeg|webp|png)$'
        or array_length(string_to_array(path,'/'),1)<>3)
    then raise exception 'Invalid catalogue photos'; end if;
  end if;
  insert into public.ridge_products(company_id,id,name,category,colour,rate,labour,size,coverage,photo,photos)$gallery$);
  src := replace(src,'coverage'')::numeric,fp)','coverage'')::numeric,fp,coalesce(d->''photos'',''[]''::jsonb))');
  src := replace(src,'photo=excluded.photo where','photo=excluded.photo,photos=case when d ? ''photos'' then excluded.photos else ridge_products.photos end where');
  execute src;
end $migration$;
