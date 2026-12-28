-- RenTell hotfix — active tenants must not be pulled back into enrollment flows,
-- and accepted/active tenants need onboarding_completed_at restored if a stale
-- client profile update cleared it.

create or replace function public.get_my_tenant_enrollment()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'property_name', p.name,
    'room_label', r.label,
    'group_name', g.group_name,
    'status', er.status,
    'message', er.message_to_owner,
    'rejection_reason',
      case
        when er.status = 'rejected' then 'The Owner declined this request.'
        else null
      end
  )
  from public.enrollment_requests er
  join public.occupancy_groups g on g.id = er.group_id
  join public.rooms r on r.id = g.room_id
  join public.properties p on p.id = r.property_id
  where er.tenant_profile_id = auth.uid()
    and not exists (
      select 1 from public.occupancy_members m
      where m.tenant_profile_id = auth.uid()
        and m.left_at is null
    )
  order by er.created_at desc
  limit 1;
$$;

revoke all on function public.get_my_tenant_enrollment() from public, anon;
grant execute on function public.get_my_tenant_enrollment() to authenticated, service_role;

update public.profiles p
set onboarding_step = 'done',
    onboarding_completed_at = coalesce(p.onboarding_completed_at, now())
where p.role = 'tenant'
  and p.onboarding_completed_at is null
  and (
    exists (
      select 1 from public.enrollment_requests er
      where er.tenant_profile_id = p.id and er.status = 'accepted'
    )
    or exists (
      select 1 from public.occupancy_members m
      where m.tenant_profile_id = p.id and m.left_at is null
    )
  );

notify pgrst, 'reload schema';
