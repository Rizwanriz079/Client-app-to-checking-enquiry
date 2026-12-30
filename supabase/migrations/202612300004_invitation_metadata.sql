-- Also support Auth writing admin app metadata just after insertion.
create or replace trigger ashcrest_provision_metadata
after update of raw_app_meta_data on auth.users
for each row when (
  new.raw_app_meta_data ? 'ashcrest_invitation'
  and not coalesce(old.raw_app_meta_data ? 'ashcrest_invitation',false)
) execute function ashcrest_private.provision_employee();
notify pgrst, 'reload schema';