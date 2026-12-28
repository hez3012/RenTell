-- RenTell Phase 6 — read-only security-invoker views and helper RPCs for the Flutter client.

create or replace function public.profile_display_name(p_profile_id uuid)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(
    (select p.display_name from public.profiles p where p.id = p_profile_id),
    'Deleted user'
  );
$$;

create or replace view public.occupancy_group_summaries
with (security_invoker = true) as
select
  g.id,
  g.room_id,
  r.label as room_label,
  r.property_id,
  p.name as property_name,
  g.group_name,
  g.status,
  g.activated_at,
  g.closed_at,
  g.closure_recorded_at,
  g.cancelled_at,
  g.created_at,
  g.updated_at,
  coalesce(ba.monthly_rent_centavos, 0) as monthly_rent_centavos,
  coalesce(ba.due_day, 1) as due_day,
  (r.archived_at is not null) as room_archived
from public.occupancy_groups g
join public.rooms r on r.id = g.room_id
join public.properties p on p.id = r.property_id
left join public.billing_accounts ba on ba.occupancy_group_id = g.id;

create or replace view public.billing_period_details
with (security_invoker = true) as
select
  bps.*,
  g.group_name,
  g.room_label,
  g.property_name
from public.billing_period_summaries bps
join public.occupancy_group_summaries g on g.id = bps.group_id;

create or replace view public.enrollment_request_summaries
with (security_invoker = true) as
select
  er.*,
  public.profile_display_name(er.tenant_profile_id) as tenant_name,
  coalesce((select p.email from public.profiles p where p.id = er.tenant_profile_id), '') as tenant_email
from public.enrollment_requests er;

create or replace view public.incident_report_details
with (security_invoker = true) as
select
  ir.*,
  g.group_name,
  g.room_label,
  g.property_name,
  public.profile_display_name(ir.reported_by) as reported_by_name
from public.incident_reports ir
join public.occupancy_group_summaries g on g.id = ir.occupancy_group_id;

create or replace view public.incident_history_details
with (security_invoker = true) as
select
  h.*,
  public.profile_display_name(h.changed_by) as changed_by_name
from public.incident_status_history h;

create or replace view public.room_condition_record_details
with (security_invoker = true) as
select
  r.*,
  g.group_name,
  g.room_label,
  g.property_name,
  (
    select count(*)::integer
    from public.room_condition_items i
    where i.record_id = r.id
  ) as item_count
from public.room_condition_records r
join public.occupancy_group_summaries g on g.id = r.occupancy_group_id;

create or replace view public.move_out_request_details
with (security_invoker = true) as
select
  m.*,
  g.group_name,
  g.room_label,
  public.profile_display_name(m.tenant_profile_id) as tenant_name,
  (
    select h.note
    from public.move_out_request_history h
    where h.request_id = m.id
      and h.event_type in ('rejected', 'cancelled')
    order by h.created_at desc
    limit 1
  ) as decision_reason
from public.move_out_requests m
join public.occupancy_group_summaries g on g.id = m.occupancy_group_id;

create or replace view public.move_out_history_details
with (security_invoker = true) as
select
  h.*,
  case
    when h.actor_id is null then
      case when h.actor_role = 'system' then 'System' else 'Deleted user' end
    else public.profile_display_name(h.actor_id)
  end as actor_name
from public.move_out_request_history h;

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
  order by er.created_at desc
  limit 1;
$$;

grant select on
  public.occupancy_group_summaries,
  public.billing_period_details,
  public.enrollment_request_summaries,
  public.incident_report_details,
  public.incident_history_details,
  public.room_condition_record_details,
  public.move_out_request_details,
  public.move_out_history_details
to authenticated;

grant select on
  public.occupancy_group_summaries,
  public.billing_period_details,
  public.enrollment_request_summaries,
  public.incident_report_details,
  public.incident_history_details,
  public.room_condition_record_details,
  public.move_out_request_details,
  public.move_out_history_details
to service_role;

revoke execute on function public.profile_display_name(uuid) from public, anon;
grant execute on function public.profile_display_name(uuid) to authenticated, service_role;
revoke execute on function public.get_my_tenant_enrollment() from public, anon;
grant execute on function public.get_my_tenant_enrollment() to authenticated, service_role;
