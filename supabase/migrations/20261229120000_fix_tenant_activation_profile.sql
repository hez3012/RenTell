-- RenTell hotfix — when a Tenant is accepted into an occupancy group, mark their
-- onboarding complete so session restore routes them to the Tenant dashboard
-- instead of sending them back to the invitation-code step.

create or replace function public.sync_tenant_onboarding_on_membership()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.tenant_profile_id is not null then
    update public.profiles
    set onboarding_step = 'done',
        onboarding_completed_at = coalesce(onboarding_completed_at, now())
    where id = new.tenant_profile_id
      and role = 'tenant'
      and onboarding_completed_at is null;
  end if;
  return new;
end;
$$;

drop trigger if exists occupancy_members_sync_tenant_onboarding on public.occupancy_members;
create trigger occupancy_members_sync_tenant_onboarding
  after insert on public.occupancy_members
  for each row execute function public.sync_tenant_onboarding_on_membership();

revoke all on function public.sync_tenant_onboarding_on_membership() from public, anon, authenticated;
grant execute on function public.sync_tenant_onboarding_on_membership() to service_role;

-- Backfill existing accepted members and active memberships.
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
