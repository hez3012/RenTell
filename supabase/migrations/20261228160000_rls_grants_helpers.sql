-- RenTell Phase 5 — RLS helper functions, row-level security policies, grants,
-- and the read-only billing period summary view (D-122).

-- ---------------------------------------------------------------------------
-- Security-definer RLS helpers
-- ---------------------------------------------------------------------------
create or replace function public.owns_property(p_property_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.properties p
    where p.id = p_property_id
      and p.owner_id = auth.uid()
  );
$$;

create or replace function public.owns_group(p_group_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.occupancy_groups g
    join public.rooms r on r.id = g.room_id
    join public.properties p on p.id = r.property_id
    where g.id = p_group_id
      and p.owner_id = auth.uid()
  );
$$;

create or replace function public.active_member_of(p_group_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.occupancy_members m
    where m.occupancy_group_id = p_group_id
      and m.tenant_profile_id = auth.uid()
      and m.left_at is null
  );
$$;

create or replace function public.has_group_membership(p_group_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.occupancy_members m
    where m.occupancy_group_id = p_group_id
      and m.tenant_profile_id = auth.uid()
  );
$$;

create or replace function public.has_room_membership(p_room_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.occupancy_members m
    join public.occupancy_groups g on g.id = m.occupancy_group_id
    where g.room_id = p_room_id
      and m.tenant_profile_id = auth.uid()
  );
$$;

create or replace function public.has_property_membership(p_property_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.occupancy_members m
    join public.occupancy_groups g on g.id = m.occupancy_group_id
    join public.rooms r on r.id = g.room_id
    where r.property_id = p_property_id
      and m.tenant_profile_id = auth.uid()
  );
$$;

create or replace function public.member_due_cutoff(p_group_id uuid)
returns timestamptz
language sql
stable
security definer
set search_path = ''
as $$
  select max(m.left_at)
  from public.occupancy_members m
  where m.occupancy_group_id = p_group_id
    and m.tenant_profile_id = auth.uid()
    and m.left_at is not null;
$$;

create or replace function public.can_view_profile(p_profile_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select p_profile_id = auth.uid()
    or exists (
      select 1
      from public.enrollment_requests er
      where er.tenant_profile_id = p_profile_id
        and public.owns_group(er.group_id)
    )
    or exists (
      select 1
      from public.occupancy_members m
      where m.tenant_profile_id = p_profile_id
        and public.owns_group(m.occupancy_group_id)
    );
$$;

create or replace function public.can_view_billing_account(p_billing_account_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.billing_accounts ba
    where ba.id = p_billing_account_id
      and (public.owns_group(ba.occupancy_group_id)
           or public.has_group_membership(ba.occupancy_group_id))
  );
$$;

create or replace function public.can_view_billing_period(p_billing_period_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.billing_periods bp
    join public.billing_accounts ba on ba.id = bp.billing_account_id
    where bp.id = p_billing_period_id
      and (public.owns_group(ba.occupancy_group_id)
           or public.has_group_membership(ba.occupancy_group_id))
  );
$$;

create or replace function public.can_view_payment_for_period(
  p_billing_period_id uuid,
  p_payment_received_at timestamptz
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.billing_periods bp
    join public.billing_accounts ba on ba.id = bp.billing_account_id
    where bp.id = p_billing_period_id
      and (
        public.owns_group(ba.occupancy_group_id)
        or public.active_member_of(ba.occupancy_group_id)
        or exists (
          select 1
          from public.occupancy_members m
          where m.occupancy_group_id = ba.occupancy_group_id
            and m.tenant_profile_id = auth.uid()
            and m.left_at is not null
            and p_payment_received_at <= m.left_at
        )
      )
  );
$$;

create or replace function public.can_view_group_record(
  p_group_id uuid,
  p_created_at timestamptz
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select public.owns_group(p_group_id)
    or public.active_member_of(p_group_id)
    or exists (
      select 1
      from public.occupancy_members m
      where m.occupancy_group_id = p_group_id
        and m.tenant_profile_id = auth.uid()
        and m.left_at is not null
        and p_created_at <= m.left_at
    );
$$;

create or replace function public.can_view_room_condition(
  p_group_id uuid,
  p_published_at timestamptz
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select public.owns_group(p_group_id)
    or (
      p_published_at is not null
      and (
        public.active_member_of(p_group_id)
        or exists (
          select 1
          from public.occupancy_members m
          where m.occupancy_group_id = p_group_id
            and m.tenant_profile_id = auth.uid()
            and m.left_at is not null
            and p_published_at <= m.left_at
        )
      )
    );
$$;

create or replace function public.can_view_move_out_request(p_request_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.move_out_requests r
    where r.id = p_request_id
      and (public.owns_group(r.occupancy_group_id)
           or r.tenant_profile_id = auth.uid())
  );
$$;

create or replace function public.can_view_incident(p_incident_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.incident_reports ir
    where ir.id = p_incident_id
      and public.can_view_group_record(ir.occupancy_group_id, ir.created_at)
  );
$$;

create or replace function public.can_view_room_condition_record(p_record_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.room_condition_records r
    where r.id = p_record_id
      and public.can_view_room_condition(r.occupancy_group_id, r.published_at)
  );
$$;

create or replace function public.can_upload_group_photo(p_group_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select public.owns_group(p_group_id) or public.active_member_of(p_group_id);
$$;

-- ---------------------------------------------------------------------------
-- Row-level security
-- ---------------------------------------------------------------------------
alter table public.profiles enable row level security;
alter table public.account_deletion_audit enable row level security;
alter table public.properties enable row level security;
alter table public.rooms enable row level security;
alter table public.occupancy_groups enable row level security;
alter table public.occupancy_members enable row level security;
alter table public.invitations enable row level security;
alter table public.enrollment_requests enable row level security;
alter table public.billing_accounts enable row level security;
alter table public.billing_periods enable row level security;
alter table public.payment_transactions enable row level security;
alter table public.move_out_requests enable row level security;
alter table public.move_out_request_history enable row level security;
alter table public.incident_reports enable row level security;
alter table public.incident_status_history enable row level security;
alter table public.incident_photos enable row level security;
alter table public.room_condition_records enable row level security;
alter table public.room_condition_items enable row level security;
alter table public.notifications enable row level security;
alter table public.notification_logs enable row level security;
alter table public.device_tokens enable row level security;

-- Profiles: own row, update limited to self (column grants enforce fields).
create policy profiles_select_related on public.profiles
  for select to authenticated
  using (public.can_view_profile(id));

create policy profiles_update_own on public.profiles
  for update to authenticated
  using (id = auth.uid())
  with check (id = auth.uid());

-- Properties / rooms / occupancy groups / members.
create policy properties_select_accessible on public.properties
  for select to authenticated
  using (owner_id = auth.uid() or public.has_property_membership(id));

create policy rooms_select_accessible on public.rooms
  for select to authenticated
  using (public.owns_property(property_id) or public.has_room_membership(id));

create policy occupancy_groups_select_accessible on public.occupancy_groups
  for select to authenticated
  using (public.owns_group(id) or public.has_group_membership(id));

create policy occupancy_members_select_owned_or_own on public.occupancy_members
  for select to authenticated
  using (public.owns_group(occupancy_group_id) or tenant_profile_id = auth.uid());

create policy invitations_select_owner on public.invitations
  for select to authenticated
  using (public.owns_group(group_id));

create policy enrollment_requests_select_related on public.enrollment_requests
  for select to authenticated
  using (public.owns_group(group_id) or tenant_profile_id = auth.uid());

-- Billing.
create policy billing_accounts_select_related on public.billing_accounts
  for select to authenticated
  using (public.can_view_billing_account(id));

create policy billing_periods_select_related on public.billing_periods
  for select to authenticated
  using (public.can_view_billing_period(id));

create policy payment_transactions_select_related on public.payment_transactions
  for select to authenticated
  using (public.can_view_payment_for_period(billing_period_id, payment_received_at));

-- Move-out requests: private to requester and Owner only.
create policy move_out_requests_select_private on public.move_out_requests
  for select to authenticated
  using (public.owns_group(occupancy_group_id) or tenant_profile_id = auth.uid());

create policy move_out_request_history_select_private on public.move_out_request_history
  for select to authenticated
  using (public.can_view_move_out_request(request_id));

-- Incidents: group-level visibility with former-member cutoff.
create policy incident_reports_select_visible on public.incident_reports
  for select to authenticated
  using (public.can_view_group_record(occupancy_group_id, created_at));

create policy incident_status_history_select_visible on public.incident_status_history
  for select to authenticated
  using (public.can_view_incident(incident_id));

create policy incident_photos_select_visible on public.incident_photos
  for select to authenticated
  using (public.can_view_incident(incident_id));

-- Room conditions: Owner full; members see only published rows (cutoff for former).
create policy room_condition_records_select_visible on public.room_condition_records
  for select to authenticated
  using (public.can_view_room_condition(occupancy_group_id, published_at));

create policy room_condition_items_select_visible on public.room_condition_items
  for select to authenticated
  using (public.can_view_room_condition_record(record_id));

-- Notifications: recipient only; read_at update only for own rows.
create policy notifications_select_own on public.notifications
  for select to authenticated
  using (recipient_id = auth.uid());

create policy notifications_update_own_read_state on public.notifications
  for update to authenticated
  using (recipient_id = auth.uid())
  with check (recipient_id = auth.uid());

-- Device tokens: read own rows; writes via RPC.
create policy device_tokens_select_own on public.device_tokens
  for select to authenticated
  using (user_id = auth.uid());

-- account_deletion_audit and notification_logs intentionally have no grants or policies.

-- ---------------------------------------------------------------------------
-- Read-only summary view for billing periods (RLS applies through invoker)
-- ---------------------------------------------------------------------------
create or replace view public.billing_period_summaries
with (security_invoker = true) as
select
  bp.id,
  ba.occupancy_group_id as group_id,
  bp.billing_account_id,
  bp.period_key,
  bp.period_start,
  bp.period_end,
  bp.amount_due_centavos,
  bp.due_date,
  coalesce(
    sum(pt.amount_centavos) filter (where pt.status = 'recorded'),
    0
  )::bigint as paid_centavos,
  (
    bp.amount_due_centavos
    - coalesce(sum(pt.amount_centavos) filter (where pt.status = 'recorded'), 0)
  )::bigint as balance_centavos,
  case
    when coalesce(sum(pt.amount_centavos) filter (where pt.status = 'recorded'), 0)
         >= bp.amount_due_centavos then 'fully_paid'
    when (now() at time zone 'Asia/Manila')::date > bp.due_date
         and coalesce(sum(pt.amount_centavos) filter (where pt.status = 'recorded'), 0)
             < bp.amount_due_centavos then 'overdue'
    when coalesce(sum(pt.amount_centavos) filter (where pt.status = 'recorded'), 0) > 0
      then 'partially_paid'
    else 'unpaid'
  end as status
from public.billing_periods bp
join public.billing_accounts ba on ba.id = bp.billing_account_id
left join public.payment_transactions pt on pt.billing_period_id = bp.id
group by
  bp.id,
  bp.billing_account_id,
  bp.period_key,
  bp.period_start,
  bp.period_end,
  bp.amount_due_centavos,
  bp.due_date,
  ba.occupancy_group_id;

-- ---------------------------------------------------------------------------
-- Grants (auto-expose new tables is OFF; explicit grants are mandatory)
-- ---------------------------------------------------------------------------
revoke all on all tables in schema public from anon, authenticated;
revoke all on all sequences in schema public from anon, authenticated;
grant usage on schema public to authenticated, service_role;

grant select on table
  public.profiles,
  public.properties,
  public.rooms,
  public.occupancy_groups,
  public.occupancy_members,
  public.invitations,
  public.enrollment_requests,
  public.billing_accounts,
  public.billing_periods,
  public.payment_transactions,
  public.move_out_requests,
  public.move_out_request_history,
  public.incident_reports,
  public.incident_status_history,
  public.incident_photos,
  public.room_condition_records,
  public.room_condition_items,
  public.notifications,
  public.device_tokens,
  public.billing_period_summaries
to authenticated;

-- Column-limited profile updates (never role/email/id/created_at).
grant update (display_name, contact_number, photo_path, onboarding_step, onboarding_completed_at)
  on public.profiles to authenticated;

-- Direct read-state update is allowed only for the recipient; RPCs are provided too.
grant update (read_at) on public.notifications to authenticated;

grant all on all tables in schema public to service_role;
grant all on all sequences in schema public to service_role;

-- Function execute privileges: helpers used by RLS policies are executable by
-- authenticated; trigger functions and internal helpers stay private.
revoke execute on all functions in schema public from public, anon;
grant execute on all functions in schema public to service_role;

grant execute on function public.owns_property(uuid) to authenticated;
grant execute on function public.owns_group(uuid) to authenticated;
grant execute on function public.active_member_of(uuid) to authenticated;
grant execute on function public.has_group_membership(uuid) to authenticated;
grant execute on function public.has_room_membership(uuid) to authenticated;
grant execute on function public.has_property_membership(uuid) to authenticated;
grant execute on function public.member_due_cutoff(uuid) to authenticated;
grant execute on function public.can_view_profile(uuid) to authenticated;
grant execute on function public.can_view_billing_account(uuid) to authenticated;
grant execute on function public.can_view_billing_period(uuid) to authenticated;
grant execute on function public.can_view_payment_for_period(uuid, timestamptz) to authenticated;
grant execute on function public.can_view_group_record(uuid, timestamptz) to authenticated;
grant execute on function public.can_view_room_condition(uuid, timestamptz) to authenticated;
grant execute on function public.can_view_move_out_request(uuid) to authenticated;
grant execute on function public.can_view_incident(uuid) to authenticated;
grant execute on function public.can_view_room_condition_record(uuid) to authenticated;
grant execute on function public.can_upload_group_photo(uuid) to authenticated;
