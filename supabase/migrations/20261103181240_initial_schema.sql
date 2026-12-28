-- RenTell Phase 5 — core schema (D-121 database blueprint).
-- Conventions: uuid PKs, timestamptz UTC, bigint centavos, text + CHECK statuses.
-- All tables have RLS enabled; access policies/grants live in the next migration.

-- ---------------------------------------------------------------------------
-- Helpers: updated_at trigger + immutability guards
-- ---------------------------------------------------------------------------
create or replace function public.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

create or replace function public.guard_profile_immutable_fields()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.id is distinct from old.id
     or new.role is distinct from old.role
     or new.email is distinct from old.email
     or new.created_at is distinct from old.created_at then
    raise exception 'Profile role, email, id, and created_at are immutable.';
  end if;
  return new;
end;
$$;

-- ---------------------------------------------------------------------------
-- Identity
-- ---------------------------------------------------------------------------
create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  role text not null check (role in ('owner', 'tenant')),
  display_name text not null check (char_length(btrim(display_name)) between 1 and 100),
  email text not null check (char_length(btrim(email)) > 3),
  contact_number text not null check (char_length(btrim(contact_number)) between 7 and 20),
  photo_path text,
  onboarding_step text,
  onboarding_completed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create unique index profiles_email_lower_key on public.profiles (lower(email));

create trigger profiles_set_updated_at
  before update on public.profiles
  for each row execute function public.set_updated_at();

create trigger profiles_guard_immutable_fields
  before update on public.profiles
  for each row execute function public.guard_profile_immutable_fields();

create table public.account_deletion_audit (
  id uuid primary key default gen_random_uuid(),
  role text check (role in ('owner', 'tenant')),
  deleted_at timestamptz not null default now()
);

-- ---------------------------------------------------------------------------
-- Property / room / occupancy
-- ---------------------------------------------------------------------------
create table public.properties (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid references public.profiles (id) on delete set null,
  name text not null check (char_length(btrim(name)) between 1 and 120),
  address text not null check (char_length(btrim(address)) between 1 and 300),
  description text,
  status text not null default 'active' check (status in ('active', 'archived')),
  archived_at timestamptz,
  detached_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index properties_owner_idx on public.properties (owner_id);
create index properties_owner_status_idx on public.properties (owner_id, status);

create trigger properties_set_updated_at
  before update on public.properties
  for each row execute function public.set_updated_at();

create table public.rooms (
  id uuid primary key default gen_random_uuid(),
  property_id uuid not null references public.properties (id) on delete cascade,
  label text not null check (char_length(btrim(label)) between 1 and 80),
  description text,
  archived_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create unique index rooms_property_label_lower_key
  on public.rooms (property_id, lower(btrim(label)));
create index rooms_property_idx on public.rooms (property_id);

create trigger rooms_set_updated_at
  before update on public.rooms
  for each row execute function public.set_updated_at();

create table public.occupancy_groups (
  id uuid primary key default gen_random_uuid(),
  room_id uuid not null references public.rooms (id) on delete cascade,
  group_name text not null check (char_length(btrim(group_name)) between 1 and 100),
  status text not null default 'setup'
    check (status in ('setup', 'active', 'closed', 'cancelled')),
  activated_at timestamptz,
  closed_at timestamptz,
  closure_recorded_at timestamptz,
  cancelled_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create unique index occupancy_groups_one_live_per_room
  on public.occupancy_groups (room_id)
  where status in ('setup', 'active');
create index occupancy_groups_room_idx on public.occupancy_groups (room_id);
create index occupancy_groups_status_idx on public.occupancy_groups (status);

create trigger occupancy_groups_set_updated_at
  before update on public.occupancy_groups
  for each row execute function public.set_updated_at();

create table public.occupancy_members (
  id uuid primary key default gen_random_uuid(),
  occupancy_group_id uuid not null references public.occupancy_groups (id) on delete cascade,
  tenant_profile_id uuid references public.profiles (id) on delete set null,
  membership_type text not null check (membership_type in ('designated', 'additional')),
  joined_at timestamptz not null default now(),
  left_at timestamptz,
  left_reason text
);

create unique index occupancy_members_one_active_designated
  on public.occupancy_members (occupancy_group_id)
  where left_at is null and membership_type = 'designated';
create unique index occupancy_members_one_active_tenant
  on public.occupancy_members (occupancy_group_id, tenant_profile_id)
  where left_at is null and tenant_profile_id is not null;
create index occupancy_members_group_idx on public.occupancy_members (occupancy_group_id);
create index occupancy_members_tenant_idx on public.occupancy_members (tenant_profile_id);

create table public.invitations (
  id uuid primary key default gen_random_uuid(),
  group_id uuid not null references public.occupancy_groups (id) on delete cascade,
  code text not null unique check (code ~ '^[A-Z0-9]{8}$'),
  status text not null default 'active'
    check (status in ('active', 'used', 'revoked', 'expired')),
  created_by uuid references public.profiles (id) on delete set null,
  expires_at timestamptz not null,
  used_at timestamptz,
  used_by_profile_id uuid references public.profiles (id) on delete set null,
  revoked_at timestamptz,
  revoked_by uuid references public.profiles (id) on delete set null,
  created_at timestamptz not null default now()
);

create index invitations_group_status_idx on public.invitations (group_id, status);
create index invitations_expires_idx on public.invitations (expires_at);

create table public.enrollment_requests (
  id uuid primary key default gen_random_uuid(),
  invitation_id uuid not null unique references public.invitations (id) on delete cascade,
  group_id uuid not null references public.occupancy_groups (id) on delete cascade,
  tenant_profile_id uuid not null references public.profiles (id) on delete cascade,
  status text not null default 'pending'
    check (status in ('pending', 'accepted', 'rejected')),
  message_to_owner text check (message_to_owner is null or char_length(message_to_owner) <= 500),
  reviewed_by uuid references public.profiles (id) on delete set null,
  reviewed_at timestamptz,
  created_at timestamptz not null default now()
);

create index enrollment_requests_group_status_idx
  on public.enrollment_requests (group_id, status);
create index enrollment_requests_tenant_idx
  on public.enrollment_requests (tenant_profile_id);

-- ---------------------------------------------------------------------------
-- Billing
-- ---------------------------------------------------------------------------
create table public.billing_accounts (
  id uuid primary key default gen_random_uuid(),
  occupancy_group_id uuid not null unique references public.occupancy_groups (id) on delete cascade,
  monthly_rent_centavos bigint not null check (monthly_rent_centavos > 0),
  due_day smallint not null check (due_day between 1 and 31),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create trigger billing_accounts_set_updated_at
  before update on public.billing_accounts
  for each row execute function public.set_updated_at();

create table public.billing_periods (
  id uuid primary key default gen_random_uuid(),
  billing_account_id uuid not null references public.billing_accounts (id) on delete cascade,
  period_key text not null check (period_key ~ '^[0-9]{4}-(0[1-9]|1[0-2])$'),
  period_start date not null,
  period_end date not null,
  amount_due_centavos bigint not null check (amount_due_centavos > 0),
  due_date date not null,
  created_at timestamptz not null default now(),
  unique (billing_account_id, period_key),
  check (period_end >= period_start)
);

create index billing_periods_due_date_idx on public.billing_periods (due_date);

create table public.payment_transactions (
  id uuid primary key default gen_random_uuid(),
  billing_period_id uuid not null references public.billing_periods (id) on delete cascade,
  amount_centavos bigint not null check (amount_centavos > 0),
  payment_received_at timestamptz not null,
  recorded_at timestamptz not null default now(),
  recorded_by uuid references public.profiles (id) on delete set null,
  status text not null default 'recorded' check (status in ('recorded', 'voided')),
  voided_at timestamptz,
  voided_by uuid references public.profiles (id) on delete set null,
  void_reason text,
  corrects_transaction_id uuid references public.payment_transactions (id) on delete set null,
  idempotency_key text not null unique check (char_length(btrim(idempotency_key)) between 1 and 200),
  constraint payment_transactions_void_state_check check (
    (
      status = 'recorded'
      and voided_at is null
      and voided_by is null
      and void_reason is null
    )
    or (
      status = 'voided'
      and voided_at is not null
      and voided_by is not null
      and void_reason is not null
      and char_length(btrim(void_reason)) between 1 and 500
    )
  )
);

create index payment_transactions_period_idx
  on public.payment_transactions (billing_period_id);
create index payment_transactions_status_idx
  on public.payment_transactions (status);
create index payment_transactions_received_idx
  on public.payment_transactions (payment_received_at);

-- ---------------------------------------------------------------------------
-- Move-out requests
-- ---------------------------------------------------------------------------
create table public.move_out_requests (
  id uuid primary key default gen_random_uuid(),
  occupancy_group_id uuid not null references public.occupancy_groups (id) on delete cascade,
  tenant_profile_id uuid references public.profiles (id) on delete set null,
  status text not null default 'pending_review'
    check (status in (
      'pending_review', 'approved_scheduled', 'completed', 'rejected',
      'withdrawn', 'cancelled', 'expired'
    )),
  requested_departure_at timestamptz not null,
  reason_option text check (
    reason_option is null or reason_option in (
      'moving_to_another_residence',
      'work_or_school_relocation',
      'financial_considerations',
      'family_or_personal_circumstances',
      'change_in_living_arrangements',
      'room_or_property_concerns',
      'safety_or_security_concerns',
      'no_longer_needs_accommodation',
      'other'
    )
  ),
  other_reason text,
  message_to_owner text check (message_to_owner is null or char_length(message_to_owner) <= 500),
  current_approved_departure_at timestamptz,
  acknowledged_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint move_out_requests_other_reason_check check (
    (reason_option = 'other' and other_reason is not null
      and char_length(btrim(other_reason)) between 1 and 200)
    or (reason_option is distinct from 'other' and other_reason is null)
  )
);

create unique index move_out_requests_one_outstanding_per_tenant
  on public.move_out_requests (occupancy_group_id, tenant_profile_id)
  where status in ('pending_review', 'approved_scheduled')
    and tenant_profile_id is not null;
create index move_out_requests_group_idx
  on public.move_out_requests (occupancy_group_id, status);
create index move_out_requests_tenant_idx
  on public.move_out_requests (tenant_profile_id);

create trigger move_out_requests_set_updated_at
  before update on public.move_out_requests
  for each row execute function public.set_updated_at();

create table public.move_out_request_history (
  id uuid primary key default gen_random_uuid(),
  request_id uuid not null references public.move_out_requests (id) on delete cascade,
  event_type text not null check (event_type in (
    'submitted', 'approved', 'rejected', 'withdrawn', 'cancelled',
    'rescheduled', 'expired', 'completed', 'acknowledged'
  )),
  from_status text,
  to_status text,
  note text,
  actor_id uuid references public.profiles (id) on delete set null,
  actor_role text check (actor_role is null or actor_role in ('owner', 'tenant', 'system')),
  metadata jsonb,
  created_at timestamptz not null default now()
);

create index move_out_request_history_request_idx
  on public.move_out_request_history (request_id, created_at);

-- ---------------------------------------------------------------------------
-- Incidents
-- ---------------------------------------------------------------------------
create table public.incident_reports (
  id uuid primary key default gen_random_uuid(),
  occupancy_group_id uuid not null references public.occupancy_groups (id) on delete cascade,
  reported_by uuid references public.profiles (id) on delete set null,
  reported_by_role text not null check (reported_by_role in ('owner', 'tenant')),
  category text not null check (category in (
    'damage', 'missing_item', 'maintenance', 'safety_security',
    'cleanliness', 'other'
  )),
  other_category_details text,
  location_area text check (location_area is null or char_length(btrim(location_area)) <= 200),
  description text not null check (char_length(btrim(description)) between 1 and 1000),
  status text not null default 'submitted'
    check (status in ('submitted', 'under_review', 'in_progress', 'resolved')),
  resolution_details text,
  resolved_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint incident_reports_other_check check (
    (category = 'other' and other_category_details is not null
      and char_length(btrim(other_category_details)) between 1 and 200)
    or (category <> 'other' and other_category_details is null)
  ),
  constraint incident_reports_resolution_check check (
    (
      status = 'resolved'
      and resolution_details is not null
      and char_length(btrim(resolution_details)) between 1 and 1000
      and resolved_at is not null
    )
    or (
      status <> 'resolved'
      and resolution_details is null
      and resolved_at is null
    )
  )
);

create index incident_reports_group_status_idx
  on public.incident_reports (occupancy_group_id, status, created_at);

create trigger incident_reports_set_updated_at
  before update on public.incident_reports
  for each row execute function public.set_updated_at();

create table public.incident_status_history (
  id uuid primary key default gen_random_uuid(),
  incident_id uuid not null references public.incident_reports (id) on delete cascade,
  from_status text check (from_status is null or from_status in (
    'submitted', 'under_review', 'in_progress', 'resolved'
  )),
  to_status text not null check (to_status in (
    'submitted', 'under_review', 'in_progress', 'resolved'
  )),
  changed_by uuid references public.profiles (id) on delete set null,
  changed_by_role text check (changed_by_role is null or changed_by_role in ('owner', 'tenant', 'system')),
  note text check (note is null or char_length(note) <= 1000),
  created_at timestamptz not null default now()
);

create index incident_status_history_incident_idx
  on public.incident_status_history (incident_id, created_at);

create table public.incident_photos (
  id uuid primary key default gen_random_uuid(),
  incident_id uuid not null references public.incident_reports (id) on delete cascade,
  storage_path text not null unique,
  sort_order smallint not null default 0 check (sort_order between 0 and 2),
  created_at timestamptz not null default now()
);

create index incident_photos_incident_idx on public.incident_photos (incident_id);

create or replace function public.enforce_incident_photo_limit()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if (select count(*) from public.incident_photos p where p.incident_id = new.incident_id) >= 3 then
    raise exception 'An incident report can have at most 3 photos.';
  end if;
  return new;
end;
$$;

create trigger incident_photos_limit
  before insert on public.incident_photos
  for each row execute function public.enforce_incident_photo_limit();

-- ---------------------------------------------------------------------------
-- Room conditions
-- ---------------------------------------------------------------------------
create table public.room_condition_records (
  id uuid primary key default gen_random_uuid(),
  occupancy_group_id uuid not null references public.occupancy_groups (id) on delete cascade,
  record_type text not null default 'initial' check (record_type = 'initial'),
  status text not null default 'draft'
    check (status in ('draft', 'awaiting_acknowledgment', 'acknowledged', 'unacknowledged_closed')),
  general_notes text check (general_notes is null or char_length(general_notes) <= 1000),
  created_by uuid references public.profiles (id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  published_at timestamptz,
  acknowledged_by uuid references public.profiles (id) on delete set null,
  acknowledged_at timestamptz,
  tenant_note text check (tenant_note is null or char_length(tenant_note) <= 300),
  constraint room_condition_records_state_check check (
    (status = 'draft' and published_at is null and acknowledged_at is null and acknowledged_by is null)
    or (
      status in ('awaiting_acknowledgment', 'unacknowledged_closed')
      and published_at is not null
      and acknowledged_at is null
      and acknowledged_by is null
    )
    or (
      status = 'acknowledged'
      and published_at is not null
      and acknowledged_at is not null
    )
  )
);

create unique index room_condition_records_one_initial_per_group
  on public.room_condition_records (occupancy_group_id)
  where record_type = 'initial';

create trigger room_condition_records_set_updated_at
  before update on public.room_condition_records
  for each row execute function public.set_updated_at();

create table public.room_condition_items (
  id uuid primary key default gen_random_uuid(),
  record_id uuid not null references public.room_condition_records (id) on delete cascade,
  item_name text not null check (char_length(btrim(item_name)) between 1 and 100),
  condition text not null check (condition in ('good', 'fair', 'damaged', 'missing')),
  notes text check (notes is null or char_length(notes) <= 500),
  photo_path text,
  sort_order integer not null default 0 check (sort_order >= 0),
  created_at timestamptz not null default now()
);

create index room_condition_items_record_idx
  on public.room_condition_items (record_id, sort_order);

create or replace function public.enforce_room_condition_item_limit()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if (select count(*) from public.room_condition_items i where i.record_id = new.record_id) >= 50 then
    raise exception 'A room condition record can contain at most 50 items.';
  end if;
  return new;
end;
$$;

create trigger room_condition_items_limit
  before insert on public.room_condition_items
  for each row execute function public.enforce_room_condition_item_limit();

-- ---------------------------------------------------------------------------
-- Notifications & devices
-- ---------------------------------------------------------------------------
create table public.notifications (
  id uuid primary key default gen_random_uuid(),
  recipient_id uuid not null references public.profiles (id) on delete cascade,
  type text not null check (char_length(btrim(type)) > 0),
  title text not null check (char_length(btrim(title)) > 0),
  body text not null check (char_length(btrim(body)) > 0),
  entity_type text,
  entity_id uuid,
  created_at timestamptz not null default now(),
  read_at timestamptz
);

create index notifications_recipient_unread_idx
  on public.notifications (recipient_id, read_at);
create index notifications_recipient_created_idx
  on public.notifications (recipient_id, created_at desc);

create table public.notification_logs (
  id uuid primary key default gen_random_uuid(),
  dedupe_key text not null unique,
  channel text not null check (channel in ('in_app', 'email', 'push_fcm', 'push_local')),
  event_type text not null,
  entity_type text,
  entity_id uuid,
  recipient_id uuid,
  schedule_date date,
  status text not null default 'pending'
    check (status in ('pending', 'sent', 'failed', 'skipped')),
  attempts integer not null default 0 check (attempts >= 0),
  last_error text,
  sent_at timestamptz,
  created_at timestamptz not null default now()
);

create index notification_logs_entity_idx
  on public.notification_logs (event_type, entity_type, entity_id);

create table public.device_tokens (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id) on delete cascade,
  token text not null unique check (char_length(btrim(token)) > 0),
  platform text not null check (platform in ('android', 'ios')),
  created_at timestamptz not null default now(),
  last_seen_at timestamptz not null default now()
);

create index device_tokens_user_idx on public.device_tokens (user_id);
