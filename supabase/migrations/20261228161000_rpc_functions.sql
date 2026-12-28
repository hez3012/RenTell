-- RenTell Phase 5 — business RPCs (SECURITY DEFINER, atomic, explicit auth checks).
-- Naming and behavior follow docs/architecture/DATABASE_BLUEPRINT.md and the domain specs.

-- ===========================================================================
-- Internal helpers (not granted to authenticated; service_role may execute all)
-- ===========================================================================
create or replace function public._require_owner()
returns void
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null then
    raise exception 'Authentication required.' using errcode = '42501';
  end if;
  if not exists (
    select 1 from public.profiles p
    where p.id = auth.uid() and p.role = 'owner'
  ) then
    raise exception 'Owner account required.' using errcode = '42501';
  end if;
end;
$$;

create or replace function public._require_profile()
returns void
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null then
    raise exception 'Authentication required.' using errcode = '42501';
  end if;
  if not exists (select 1 from public.profiles p where p.id = auth.uid()) then
    raise exception 'Profile not found.' using errcode = '42501';
  end if;
end;
$$;

create or replace function public._require_property_owner(p_property_id uuid)
returns void
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform public._require_owner();
  if not public.owns_property(p_property_id) then
    raise exception 'You are not authorized to manage this property.' using errcode = '42501';
  end if;
end;
$$;

create or replace function public._require_group_owner(p_group_id uuid)
returns void
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform public._require_owner();
  if not public.owns_group(p_group_id) then
    raise exception 'You are not authorized to manage this occupancy group.' using errcode = '42501';
  end if;
end;
$$;

create or replace function public._notify(
  p_recipient_id uuid,
  p_type text,
  p_title text,
  p_body text,
  p_entity_type text default null,
  p_entity_id uuid default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if p_recipient_id is null then
    return;
  end if;
  insert into public.notifications (recipient_id, type, title, body, entity_type, entity_id)
  values (p_recipient_id, p_type, p_title, p_body, p_entity_type, p_entity_id);
end;
$$;

create or replace function public._notify_group_tenants(
  p_group_id uuid,
  p_exclude_profile_id uuid,
  p_type text,
  p_title text,
  p_body text,
  p_entity_type text default null,
  p_entity_id uuid default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.notifications (recipient_id, type, title, body, entity_type, entity_id)
  select
    m.tenant_profile_id,
    p_type,
    p_title,
    p_body,
    p_entity_type,
    p_entity_id
  from public.occupancy_members m
  where m.occupancy_group_id = p_group_id
    and m.left_at is null
    and m.tenant_profile_id is not null
    and (p_exclude_profile_id is null or m.tenant_profile_id <> p_exclude_profile_id);
end;
$$;

create or replace function public._log_move_out_history(
  p_request_id uuid,
  p_event_type text,
  p_from_status text,
  p_to_status text,
  p_note text,
  p_actor_id uuid,
  p_actor_role text
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.move_out_request_history (
    request_id, event_type, from_status, to_status, note, actor_id, actor_role
  ) values (
    p_request_id, p_event_type, p_from_status, p_to_status, p_note, p_actor_id, p_actor_role
  );
end;
$$;

create or replace function public._billing_due_date(
  p_year integer,
  p_month integer,
  p_due_day integer
)
returns date
language sql
immutable
set search_path = ''
as $$
  select make_date(p_year, p_month, 1)
    + (
      least(
        p_due_day,
        extract(
          day from (
            date_trunc('month', make_date(p_year, p_month, 1)) + interval '1 month - 1 day'
          )
        )::integer
      ) - 1
    );
$$;

create or replace function public._insert_billing_period(
  p_account_id uuid,
  p_period_month date
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_account public.billing_accounts%rowtype;
  v_start date;
  v_end date;
  v_key text;
  v_due date;
  v_id uuid;
begin
  select * into v_account
  from public.billing_accounts
  where id = p_account_id;
  if not found then
    raise exception 'Billing account not found.';
  end if;
  v_start := date_trunc('month', p_period_month)::date;
  v_end := (v_start + interval '1 month - 1 day')::date;
  v_key := to_char(v_start, 'YYYY-MM');
  v_due := public._billing_due_date(
    extract(year from v_start)::integer,
    extract(month from v_start)::integer,
    v_account.due_day
  );
  insert into public.billing_periods (
    billing_account_id, period_key, period_start, period_end, amount_due_centavos, due_date
  ) values (
    p_account_id, v_key, v_start, v_end, v_account.monthly_rent_centavos, v_due
  )
  on conflict (billing_account_id, period_key) do nothing
  returning id into v_id;
  if v_id is null then
    select bp.id into v_id
    from public.billing_periods bp
    where bp.billing_account_id = p_account_id
      and bp.period_key = v_key;
  end if;
  return v_id;
end;
$$;

create or replace function public._ensure_initial_billing_period(p_group_id uuid)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_account_id uuid;
  v_pht_date date;
  v_due date;
  v_month date;
begin
  select ba.id into v_account_id
  from public.billing_accounts ba
  where ba.occupancy_group_id = p_group_id;
  if v_account_id is null then
    return null;
  end if;
  v_pht_date := (now() at time zone 'Asia/Manila')::date;
  v_due := public._billing_due_date(
    extract(year from v_pht_date)::integer,
    extract(month from v_pht_date)::integer,
    (select ba.due_day from public.billing_accounts ba where ba.id = v_account_id)
  );
  if v_pht_date <= v_due then
    v_month := date_trunc('month', v_pht_date)::date;
  else
    v_month := (date_trunc('month', v_pht_date) + interval '1 month')::date;
  end if;
  return public._insert_billing_period(v_account_id, v_month);
end;
$$;

create or replace function public._generate_invitation_code()
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_alphabet constant text := 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
  v_bytes bytea;
  v_code text;
  v_attempt integer;
  v_i integer;
begin
  for v_attempt in 1..25 loop
    v_code := '';
    v_bytes := uuid_send(gen_random_uuid());
    for v_i in 1..8 loop
      v_code := v_code || substr(
        v_alphabet,
        (get_byte(v_bytes, v_i - 1) % length(v_alphabet)) + 1,
        1
      );
    end loop;
    if not exists (select 1 from public.invitations i where i.code = v_code) then
      return v_code;
    end if;
  end loop;
  raise exception 'Could not generate a unique invitation code. Please try again.';
end;
$$;

-- ===========================================================================
-- Registration / profile
-- ===========================================================================
create or replace function public.complete_registration(
  p_role text,
  p_display_name text,
  p_contact_number text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_email text;
  v_existing public.profiles%rowtype;
  v_row public.profiles%rowtype;
begin
  if v_uid is null then
    raise exception 'Authentication required.' using errcode = '42501';
  end if;
  if p_role is null or p_role not in ('owner', 'tenant') then
    raise exception 'Role must be owner or tenant.';
  end if;
  select * into v_existing from public.profiles where id = v_uid;
  if found then
    if v_existing.role <> p_role then
      raise exception 'This account is already registered with a different role.';
    end if;
    return to_jsonb(v_existing);
  end if;
  if p_display_name is null or char_length(btrim(p_display_name)) not between 1 and 100 then
    raise exception 'Display name is required and must be 100 characters or fewer.';
  end if;
  if p_contact_number is null or char_length(btrim(p_contact_number)) not between 7 and 20 then
    raise exception 'Contact number is required.';
  end if;
  select u.email into v_email from auth.users u where u.id = v_uid;
  if v_email is null or char_length(btrim(v_email)) <= 3 then
    raise exception 'Authenticated email is missing.';
  end if;
  insert into public.profiles (
    id, role, display_name, email, contact_number, onboarding_step
  ) values (
    v_uid,
    p_role,
    btrim(p_display_name),
    lower(btrim(v_email)),
    btrim(p_contact_number),
    case when p_role = 'owner' then 'welcome' else 'invitation' end
  )
  returning * into v_row;
  return to_jsonb(v_row);
end;
$$;

-- ===========================================================================
-- Properties and rooms
-- ===========================================================================
create or replace function public.create_property(
  p_name text,
  p_address text,
  p_description text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_row public.properties%rowtype;
  v_description text := nullif(btrim(coalesce(p_description, '')), '');
begin
  perform public._require_owner();
  if p_name is null or char_length(btrim(p_name)) not between 1 and 120 then
    raise exception 'Property name is required and must be 120 characters or fewer.';
  end if;
  if p_address is null or char_length(btrim(p_address)) not between 1 and 300 then
    raise exception 'Property address is required and must be 300 characters or fewer.';
  end if;
  if v_description is not null and char_length(v_description) > 1000 then
    raise exception 'Description must be 1000 characters or fewer.';
  end if;
  insert into public.properties (owner_id, name, address, description)
  values (auth.uid(), btrim(p_name), btrim(p_address), v_description)
  returning * into v_row;
  return to_jsonb(v_row);
end;
$$;

create or replace function public.update_property(
  p_property_id uuid,
  p_name text,
  p_address text,
  p_description text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_row public.properties%rowtype;
  v_description text := nullif(btrim(coalesce(p_description, '')), '');
begin
  perform public._require_property_owner(p_property_id);
  select * into v_row from public.properties where id = p_property_id for update;
  if not found then
    raise exception 'Property no longer exists.';
  end if;
  if v_row.status = 'archived' then
    raise exception 'Restore the property before editing it.';
  end if;
  if p_name is null or char_length(btrim(p_name)) not between 1 and 120 then
    raise exception 'Property name is required and must be 120 characters or fewer.';
  end if;
  if p_address is null or char_length(btrim(p_address)) not between 1 and 300 then
    raise exception 'Property address is required and must be 300 characters or fewer.';
  end if;
  if v_description is not null and char_length(v_description) > 1000 then
    raise exception 'Description must be 1000 characters or fewer.';
  end if;
  update public.properties
  set name = btrim(p_name), address = btrim(p_address), description = v_description
  where id = p_property_id
  returning * into v_row;
  return to_jsonb(v_row);
end;
$$;

create or replace function public.archive_property(p_property_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_row public.properties%rowtype;
begin
  perform public._require_property_owner(p_property_id);
  select * into v_row from public.properties where id = p_property_id for update;
  if not found then
    raise exception 'Property no longer exists.';
  end if;
  if v_row.status = 'archived' then
    raise exception 'Property is already archived.';
  end if;
  if exists (
    select 1
    from public.occupancy_groups g
    join public.rooms r on r.id = g.room_id
    where r.property_id = p_property_id
      and g.status in ('setup', 'active')
  ) then
    raise exception 'Archive is only allowed when all rooms have zero active or setup occupancy groups.';
  end if;
  update public.properties
  set status = 'archived', archived_at = now()
  where id = p_property_id
  returning * into v_row;
  return to_jsonb(v_row);
end;
$$;

create or replace function public.restore_property(p_property_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_row public.properties%rowtype;
begin
  perform public._require_property_owner(p_property_id);
  select * into v_row from public.properties where id = p_property_id for update;
  if not found then
    raise exception 'Property no longer exists.';
  end if;
  if v_row.status <> 'archived' then
    raise exception 'Only archived properties can be restored.';
  end if;
  update public.properties
  set status = 'active', archived_at = null
  where id = p_property_id
  returning * into v_row;
  return to_jsonb(v_row);
end;
$$;

create or replace function public.delete_empty_property(p_property_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform public._require_property_owner(p_property_id);
  perform 1 from public.properties where id = p_property_id for update;
  if not found then
    raise exception 'Property no longer exists.';
  end if;
  if exists (select 1 from public.rooms r where r.property_id = p_property_id) then
    raise exception 'Only a property with zero rooms can be deleted.';
  end if;
  delete from public.properties where id = p_property_id;
end;
$$;

create or replace function public.create_room(
  p_property_id uuid,
  p_label text,
  p_description text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_property public.properties%rowtype;
  v_row public.rooms%rowtype;
  v_description text := nullif(btrim(coalesce(p_description, '')), '');
begin
  perform public._require_property_owner(p_property_id);
  select * into v_property from public.properties where id = p_property_id for update;
  if not found then
    raise exception 'Property no longer exists.';
  end if;
  if v_property.status = 'archived' then
    raise exception 'Rooms cannot be added to an archived property.';
  end if;
  if p_label is null or char_length(btrim(p_label)) not between 1 and 80 then
    raise exception 'Room label is required and must be 80 characters or fewer.';
  end if;
  if v_description is not null and char_length(v_description) > 1000 then
    raise exception 'Description must be 1000 characters or fewer.';
  end if;
  begin
    insert into public.rooms (property_id, label, description)
    values (p_property_id, btrim(p_label), v_description)
    returning * into v_row;
  exception when unique_violation then
    raise exception 'A room with this label already exists in this property.' using errcode = '23505';
  end;
  return to_jsonb(v_row);
end;
$$;

create or replace function public.update_room(
  p_room_id uuid,
  p_label text,
  p_description text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_row public.rooms%rowtype;
  v_description text := nullif(btrim(coalesce(p_description, '')), '');
begin
  select * into v_row from public.rooms where id = p_room_id for update;
  if not found then
    raise exception 'Room no longer exists.';
  end if;
  perform public._require_property_owner(v_row.property_id);
  if v_row.archived_at is not null then
    raise exception 'Restore the room before editing it.';
  end if;
  if p_label is null or char_length(btrim(p_label)) not between 1 and 80 then
    raise exception 'Room label is required and must be 80 characters or fewer.';
  end if;
  if v_description is not null and char_length(v_description) > 1000 then
    raise exception 'Description must be 1000 characters or fewer.';
  end if;
  begin
    update public.rooms
    set label = btrim(p_label), description = v_description
    where id = p_room_id
    returning * into v_row;
  exception when unique_violation then
    raise exception 'A room with this label already exists in this property.' using errcode = '23505';
  end;
  return to_jsonb(v_row);
end;
$$;

create or replace function public.archive_room(p_room_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_row public.rooms%rowtype;
begin
  select * into v_row from public.rooms where id = p_room_id for update;
  if not found then
    raise exception 'Room no longer exists.';
  end if;
  perform public._require_property_owner(v_row.property_id);
  if v_row.archived_at is not null then
    raise exception 'Room is already archived.';
  end if;
  if exists (
    select 1 from public.occupancy_groups g
    where g.room_id = p_room_id and g.status in ('setup', 'active')
  ) then
    raise exception 'Rooms with an active or setup occupancy group cannot be archived.';
  end if;
  update public.rooms
  set archived_at = now()
  where id = p_room_id
  returning * into v_row;
  return to_jsonb(v_row);
end;
$$;

create or replace function public.restore_room(p_room_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_row public.rooms%rowtype;
  v_property public.properties%rowtype;
begin
  select * into v_row from public.rooms where id = p_room_id for update;
  if not found then
    raise exception 'Room no longer exists.';
  end if;
  perform public._require_property_owner(v_row.property_id);
  select * into v_property from public.properties where id = v_row.property_id;
  if v_property.status = 'archived' then
    raise exception 'Restore the property before restoring its rooms.';
  end if;
  if v_row.archived_at is null then
    raise exception 'Only archived rooms can be restored.';
  end if;
  update public.rooms
  set archived_at = null
  where id = p_room_id
  returning * into v_row;
  return to_jsonb(v_row);
end;
$$;

create or replace function public.delete_empty_room(p_room_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_row public.rooms%rowtype;
begin
  select * into v_row from public.rooms where id = p_room_id for update;
  if not found then
    raise exception 'Room no longer exists.';
  end if;
  perform public._require_property_owner(v_row.property_id);
  if exists (select 1 from public.occupancy_groups g where g.room_id = p_room_id) then
    raise exception 'Rooms with occupancy history cannot be deleted.';
  end if;
  delete from public.rooms where id = p_room_id;
end;
$$;

-- ===========================================================================
-- Occupancy, invitations, enrollment
-- ===========================================================================
create or replace function public.create_occupancy_group(
  p_room_id uuid,
  p_group_name text,
  p_monthly_rent_centavos bigint,
  p_due_day integer
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_room public.rooms%rowtype;
  v_property public.properties%rowtype;
  v_group public.occupancy_groups%rowtype;
begin
  select * into v_room from public.rooms where id = p_room_id for update;
  if not found then
    raise exception 'Room no longer exists.';
  end if;
  perform public._require_property_owner(v_room.property_id);
  select * into v_property from public.properties where id = v_room.property_id;
  if v_property.status = 'archived' then
    raise exception 'Rooms of archived properties cannot receive a new occupancy group.';
  end if;
  if v_room.archived_at is not null then
    raise exception 'Archived rooms cannot receive a new occupancy group.';
  end if;
  if p_group_name is null or char_length(btrim(p_group_name)) not between 1 and 100 then
    raise exception 'Group alias is required and must be 100 characters or fewer.';
  end if;
  if p_monthly_rent_centavos is null or p_monthly_rent_centavos <= 0 then
    raise exception 'Monthly rent must be greater than zero.';
  end if;
  if p_due_day is null or p_due_day not between 1 and 31 then
    raise exception 'Due day must be between 1 and 31.';
  end if;
  if exists (
    select 1 from public.occupancy_groups g
    where g.room_id = p_room_id and g.status in ('setup', 'active')
  ) then
    raise exception 'This room already has an active or setup occupancy group.';
  end if;
  begin
    insert into public.occupancy_groups (room_id, group_name, status)
    values (p_room_id, btrim(p_group_name), 'setup')
    returning * into v_group;
  exception when unique_violation then
    raise exception 'This room already has an active or setup occupancy group.' using errcode = '23505';
  end;
  insert into public.billing_accounts (occupancy_group_id, monthly_rent_centavos, due_day)
  values (v_group.id, p_monthly_rent_centavos, p_due_day);
  return to_jsonb(v_group);
end;
$$;

create or replace function public.cancel_group_setup(p_group_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_group public.occupancy_groups%rowtype;
begin
  perform public._require_group_owner(p_group_id);
  select * into v_group from public.occupancy_groups where id = p_group_id for update;
  if not found then
    raise exception 'Occupancy group no longer exists.';
  end if;
  if v_group.status <> 'setup' then
    raise exception 'Only a setup group can be cancelled.';
  end if;
  update public.occupancy_groups
  set status = 'cancelled', cancelled_at = now()
  where id = p_group_id
  returning * into v_group;
  update public.invitations
  set status = 'revoked', revoked_at = now(), revoked_by = auth.uid()
  where group_id = p_group_id and status = 'active';
  return to_jsonb(v_group);
end;
$$;

create or replace function public.close_occupancy_group(p_group_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_group public.occupancy_groups%rowtype;
  v_now timestamptz := now();
  v_move public.move_out_requests%rowtype;
begin
  perform public._require_group_owner(p_group_id);
  select * into v_group from public.occupancy_groups where id = p_group_id for update;
  if not found then
    raise exception 'Occupancy group no longer exists.';
  end if;
  if v_group.status <> 'active' then
    raise exception 'Only an active occupancy group can be closed.';
  end if;
  update public.occupancy_groups
  set status = 'closed', closed_at = v_now, closure_recorded_at = v_now
  where id = p_group_id
  returning * into v_group;
  update public.occupancy_members
  set left_at = v_now, left_reason = 'group_closed'
  where occupancy_group_id = p_group_id and left_at is null;
  update public.invitations
  set status = 'revoked', revoked_at = v_now, revoked_by = auth.uid()
  where group_id = p_group_id and status = 'active';
  update public.enrollment_requests
  set status = 'rejected', reviewed_by = auth.uid(), reviewed_at = v_now
  where group_id = p_group_id and status = 'pending';
  update public.room_condition_records
  set status = 'unacknowledged_closed'
  where occupancy_group_id = p_group_id and status = 'awaiting_acknowledgment';
  for v_move in
    select * from public.move_out_requests
    where occupancy_group_id = p_group_id
      and status in ('pending_review', 'approved_scheduled')
    for update
  loop
    update public.move_out_requests
    set status = 'cancelled'
    where id = v_move.id;
    perform public._log_move_out_history(
      v_move.id, 'cancelled', v_move.status, 'cancelled',
      'Occupancy group closed.', auth.uid(), 'owner'
    );
  end loop;
  return to_jsonb(v_group);
end;
$$;

create or replace function public.generate_invitation(p_group_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_group public.occupancy_groups%rowtype;
  v_room public.rooms%rowtype;
  v_property public.properties%rowtype;
  v_row public.invitations%rowtype;
begin
  perform public._require_group_owner(p_group_id);
  select * into v_group from public.occupancy_groups where id = p_group_id for update;
  if not found then
    raise exception 'Occupancy group no longer exists.';
  end if;
  if v_group.status not in ('setup', 'active') then
    raise exception 'Invitations can only be generated for setup or active occupancy groups.';
  end if;
  select * into v_room from public.rooms where id = v_group.room_id;
  select * into v_property from public.properties where id = v_room.property_id;
  if v_property.status <> 'active' or v_room.archived_at is not null then
    raise exception 'Invitations cannot be generated for archived properties or rooms.';
  end if;
  if v_group.status = 'setup' then
    update public.invitations
    set status = 'revoked', revoked_at = now(), revoked_by = auth.uid()
    where group_id = p_group_id and status = 'active';
  end if;
  insert into public.invitations (
    group_id, code, status, created_by, expires_at
  ) values (
    p_group_id, public._generate_invitation_code(), 'active', auth.uid(), now() + interval '7 days'
  )
  returning * into v_row;
  return to_jsonb(v_row);
end;
$$;

create or replace function public.revoke_invitation(p_invitation_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_row public.invitations%rowtype;
begin
  select * into v_row from public.invitations where id = p_invitation_id for update;
  if not found then
    raise exception 'Invitation no longer exists.';
  end if;
  perform public._require_group_owner(v_row.group_id);
  if v_row.status <> 'active' then
    raise exception 'Only active invitations can be revoked.';
  end if;
  update public.invitations
  set status = 'revoked', revoked_at = now(), revoked_by = auth.uid()
  where id = p_invitation_id
  returning * into v_row;
  return to_jsonb(v_row);
end;
$$;

create or replace function public.validate_invitation_code(p_code text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_code text := upper(regexp_replace(coalesce(p_code, ''), '[^A-Za-z0-9]', '', 'g'));
  v_result jsonb;
begin
  if auth.uid() is null then
    raise exception 'Authentication required.' using errcode = '42501';
  end if;
  if char_length(v_code) <> 8 then
    return null;
  end if;
  select jsonb_build_object(
    'invitation_id', i.id,
    'property_name', p.name,
    'room_label', r.label,
    'group_name', g.group_name
  )
  into v_result
  from public.invitations i
  join public.occupancy_groups g on g.id = i.group_id
  join public.rooms r on r.id = g.room_id
  join public.properties p on p.id = r.property_id
  where i.code = v_code
    and i.status = 'active'
    and i.expires_at > now()
    and g.status in ('setup', 'active')
    and p.status = 'active'
    and r.archived_at is null;
  return v_result;
end;
$$;

create or replace function public.redeem_invitation(
  p_code text,
  p_message text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_code text := upper(regexp_replace(coalesce(p_code, ''), '[^A-Za-z0-9]', '', 'g'));
  v_inv public.invitations%rowtype;
  v_group public.occupancy_groups%rowtype;
  v_room public.rooms%rowtype;
  v_property public.properties%rowtype;
  v_message text := nullif(btrim(coalesce(p_message, '')), '');
  v_request public.enrollment_requests%rowtype;
begin
  if v_uid is null then
    raise exception 'Authentication required.' using errcode = '42501';
  end if;
  if not exists (
    select 1 from public.profiles p where p.id = v_uid and p.role = 'tenant'
  ) then
    raise exception 'Only Tenant accounts can redeem an invitation code.' using errcode = '42501';
  end if;
  if char_length(v_code) <> 8 then
    raise exception 'Invalid or expired invitation code.';
  end if;
  if v_message is not null and char_length(v_message) > 500 then
    raise exception 'Message to Owner must be 500 characters or fewer.';
  end if;
  select * into v_inv from public.invitations where code = v_code for update;
  if not found or v_inv.status <> 'active' or v_inv.expires_at <= now() then
    raise exception 'Invalid or expired invitation code.';
  end if;
  select * into v_group from public.occupancy_groups where id = v_inv.group_id;
  if not found or v_group.status not in ('setup', 'active') then
    raise exception 'Invalid or expired invitation code.';
  end if;
  select * into v_room from public.rooms where id = v_group.room_id;
  select * into v_property from public.properties where id = v_room.property_id;
  if v_room.archived_at is not null or v_property.status <> 'active' then
    raise exception 'Invalid or expired invitation code.';
  end if;
  insert into public.enrollment_requests (
    invitation_id, group_id, tenant_profile_id, status, message_to_owner
  ) values (
    v_inv.id, v_group.id, v_uid, 'pending', v_message
  )
  returning * into v_request;
  update public.invitations
  set status = 'used', used_at = now(), used_by_profile_id = v_uid
  where id = v_inv.id;
  perform public._notify(
    v_property.owner_id, 'enrollment', 'New enrollment request',
    'A Tenant requested to join ' || v_group.group_name || ' (' || v_room.label || ').',
    'enrollment_request', v_request.id
  );
  return to_jsonb(v_request);
end;
$$;

create or replace function public.review_enrollment_request(
  p_request_id uuid,
  p_accept boolean
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_request public.enrollment_requests%rowtype;
  v_group public.occupancy_groups%rowtype;
  v_type text;
begin
  select * into v_request from public.enrollment_requests where id = p_request_id for update;
  if not found then
    raise exception 'Enrollment request no longer exists.';
  end if;
  perform public._require_group_owner(v_request.group_id);
  if v_request.status <> 'pending' then
    raise exception 'This enrollment request has already been reviewed.';
  end if;
  select * into v_group from public.occupancy_groups where id = v_request.group_id for update;
  if v_group.status not in ('setup', 'active') then
    raise exception 'This occupancy group is no longer accepting members.';
  end if;
  if not p_accept then
    update public.enrollment_requests
    set status = 'rejected', reviewed_by = auth.uid(), reviewed_at = now()
    where id = p_request_id
    returning * into v_request;
    perform public._notify(
      v_request.tenant_profile_id, 'enrollment', 'Enrollment request declined',
      'Your request to join ' || v_group.group_name || ' was declined by the Owner.',
      'enrollment_request', v_request.id
    );
    return to_jsonb(v_request);
  end if;
  if exists (
    select 1 from public.occupancy_members m
    where m.occupancy_group_id = v_group.id
      and m.tenant_profile_id = v_request.tenant_profile_id
      and m.left_at is null
  ) then
    raise exception 'This Tenant is already an active member of the group.';
  end if;
  if v_group.status = 'setup' then
    v_type := 'designated';
    update public.occupancy_groups
    set status = 'active', activated_at = now()
    where id = v_group.id;
  else
    v_type := 'additional';
  end if;
  begin
    insert into public.occupancy_members (
      occupancy_group_id, tenant_profile_id, membership_type
    ) values (
      v_group.id, v_request.tenant_profile_id, v_type
    );
  exception when unique_violation then
    raise exception 'This Tenant cannot be added to the group because of an existing active membership.' using errcode = '23505';
  end;
  update public.enrollment_requests
  set status = 'accepted', reviewed_by = auth.uid(), reviewed_at = now()
  where id = p_request_id
  returning * into v_request;
  if v_type = 'designated' then
    perform public._ensure_initial_billing_period(v_group.id);
  end if;
  perform public._notify(
    v_request.tenant_profile_id, 'enrollment', 'Enrollment request accepted',
    'You are now an active member of ' || v_group.group_name || '.',
    'enrollment_request', v_request.id
  );
  return to_jsonb(v_request);
end;
$$;

create or replace function public.replace_designated_tenant(
  p_group_id uuid,
  p_leaving_member_id uuid,
  p_new_designated_member_id uuid
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_group public.occupancy_groups%rowtype;
  v_leaving public.occupancy_members%rowtype;
  v_new public.occupancy_members%rowtype;
begin
  perform public._require_group_owner(p_group_id);
  select * into v_group from public.occupancy_groups where id = p_group_id for update;
  if not found or v_group.status <> 'active' then
    raise exception 'Designated Tenant replacement is only available for active occupancy groups.';
  end if;
  select * into v_leaving
  from public.occupancy_members
  where id = p_leaving_member_id
    and occupancy_group_id = p_group_id
    and left_at is null
    and membership_type = 'designated'
  for update;
  if not found then
    raise exception 'The current Designated Tenant could not be found.';
  end if;
  select * into v_new
  from public.occupancy_members
  where id = p_new_designated_member_id
    and occupancy_group_id = p_group_id
    and left_at is null
    and membership_type = 'additional'
  for update;
  if not found then
    raise exception 'Choose an active Additional Tenant of this group as the replacement.';
  end if;
  update public.occupancy_members
  set left_at = now(), left_reason = 'replaced_designated'
  where id = v_leaving.id;
  update public.occupancy_members
  set membership_type = 'designated'
  where id = v_new.id;
end;
$$;

create or replace function public.remove_member(p_member_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_member public.occupancy_members%rowtype;
  v_move public.move_out_requests%rowtype;
begin
  select * into v_member from public.occupancy_members where id = p_member_id for update;
  if not found then
    raise exception 'Member no longer exists.';
  end if;
  perform public._require_group_owner(v_member.occupancy_group_id);
  if v_member.left_at is not null then
    raise exception 'This member has already left.';
  end if;
  if v_member.membership_type = 'designated' then
    raise exception 'Replace the Designated Tenant first, or close the occupancy group.';
  end if;
  update public.occupancy_members
  set left_at = now(), left_reason = 'removed_by_owner'
  where id = p_member_id;
  for v_move in
    select * from public.move_out_requests
    where occupancy_group_id = v_member.occupancy_group_id
      and tenant_profile_id = v_member.tenant_profile_id
      and status in ('pending_review', 'approved_scheduled')
    for update
  loop
    update public.move_out_requests set status = 'cancelled' where id = v_move.id;
    perform public._log_move_out_history(
      v_move.id, 'cancelled', v_move.status, 'cancelled',
      'Member removed by Owner.', auth.uid(), 'owner'
    );
  end loop;
end;
$$;

-- ===========================================================================
-- Billing
-- ===========================================================================
create or replace function public.ensure_billing_periods(p_group_id uuid default null)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_month date := date_trunc('month', (now() at time zone 'Asia/Manila')::date)::date;
  v_group public.occupancy_groups%rowtype;
  v_account_id uuid;
  v_count integer := 0;
begin
  if coalesce(auth.role(), '') <> 'service_role' then
    raise exception 'ensure_billing_periods is restricted to backend service calls.' using errcode = '42501';
  end if;
  if p_group_id is not null then
    select * into v_group from public.occupancy_groups where id = p_group_id;
    if not found then
      raise exception 'Occupancy group no longer exists.';
    end if;
    if v_group.status <> 'active' then
      return 0;
    end if;
    select ba.id into v_account_id from public.billing_accounts ba where ba.occupancy_group_id = v_group.id;
    if v_account_id is not null then
      perform public._insert_billing_period(v_account_id, v_month);
      v_count := 1;
    end if;
    return v_count;
  end if;
  for v_group in
    select * from public.occupancy_groups where status = 'active'
  loop
    select ba.id into v_account_id from public.billing_accounts ba where ba.occupancy_group_id = v_group.id;
    if v_account_id is not null then
      perform public._insert_billing_period(v_account_id, v_month);
      v_count := v_count + 1;
    end if;
  end loop;
  return v_count;
end;
$$;

create or replace function public.record_payment(
  p_period_id uuid,
  p_amount_centavos bigint,
  p_payment_received_at timestamptz,
  p_idempotency_key text,
  p_corrects_transaction_id uuid default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_period public.billing_periods%rowtype;
  v_account public.billing_accounts%rowtype;
  v_group public.occupancy_groups%rowtype;
  v_paid bigint;
  v_remaining bigint;
  v_key text := btrim(coalesce(p_idempotency_key, ''));
  v_row public.payment_transactions%rowtype;
begin
  select * into v_period from public.billing_periods where id = p_period_id for update;
  if not found then
    raise exception 'Billing period no longer exists.';
  end if;
  select * into v_account from public.billing_accounts where id = v_period.billing_account_id;
  select * into v_group from public.occupancy_groups where id = v_account.occupancy_group_id;
  perform public._require_group_owner(v_group.id);
  if v_group.status in ('setup', 'cancelled') then
    raise exception 'Payments cannot be recorded for this occupancy group.';
  end if;
  if p_amount_centavos is null or p_amount_centavos <= 0 then
    raise exception 'Payment amount must be greater than zero.';
  end if;
  if p_payment_received_at is null then
    raise exception 'Payment received date and time is required.';
  end if;
  if char_length(v_key) not between 1 and 200 then
    raise exception 'A valid idempotency key is required.';
  end if;
  if exists (select 1 from public.payment_transactions t where t.idempotency_key = v_key) then
    raise exception 'Duplicate payment submission detected. Nothing was recorded twice.' using errcode = '23505';
  end if;
  select coalesce(sum(t.amount_centavos), 0) into v_paid
  from public.payment_transactions t
  where t.billing_period_id = v_period.id and t.status = 'recorded';
  v_remaining := v_period.amount_due_centavos - v_paid;
  if v_remaining <= 0 then
    raise exception 'This billing period is already fully paid.';
  end if;
  if p_amount_centavos > v_remaining then
    raise exception 'Payment cannot exceed the remaining balance for this period.';
  end if;
  if p_corrects_transaction_id is not null then
    if not exists (
      select 1 from public.payment_transactions t
      where t.id = p_corrects_transaction_id
        and t.billing_period_id = p_period_id
        and t.status = 'voided'
    ) then
      raise exception 'The voided transaction for this replacement was not found.';
    end if;
    if exists (
      select 1 from public.payment_transactions t
      where t.status = 'recorded' and t.corrects_transaction_id = p_corrects_transaction_id
    ) then
      raise exception 'This voided payment already has a recorded replacement.';
    end if;
  end if;
  insert into public.payment_transactions (
    billing_period_id, amount_centavos, payment_received_at, recorded_by,
    idempotency_key, corrects_transaction_id
  ) values (
    p_period_id, p_amount_centavos, p_payment_received_at, auth.uid(),
    v_key, p_corrects_transaction_id
  )
  returning * into v_row;
  perform public._notify_group_tenants(
    v_group.id, auth.uid(), 'payment', 'Payment recorded',
    'A payment was recorded for ' || v_group.group_name || ' (' || v_period.period_key || ').',
    'billing_period', v_period.id
  );
  return to_jsonb(v_row);
end;
$$;

create or replace function public.void_payment(
  p_transaction_id uuid,
  p_reason text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_tx public.payment_transactions%rowtype;
  v_period public.billing_periods%rowtype;
  v_account public.billing_accounts%rowtype;
  v_group public.occupancy_groups%rowtype;
  v_reason text := btrim(coalesce(p_reason, ''));
begin
  select * into v_tx from public.payment_transactions where id = p_transaction_id for update;
  if not found then
    raise exception 'Payment transaction not found.';
  end if;
  select * into v_period from public.billing_periods where id = v_tx.billing_period_id;
  select * into v_account from public.billing_accounts where id = v_period.billing_account_id;
  select * into v_group from public.occupancy_groups where id = v_account.occupancy_group_id;
  perform public._require_group_owner(v_group.id);
  if v_tx.status <> 'recorded' then
    raise exception 'Only recorded payments can be voided.';
  end if;
  if char_length(v_reason) not between 1 and 500 then
    raise exception 'A written reason is required to void a payment.';
  end if;
  update public.payment_transactions
  set status = 'voided', voided_at = now(), voided_by = auth.uid(), void_reason = v_reason
  where id = p_transaction_id
  returning * into v_tx;
  perform public._notify_group_tenants(
    v_group.id, auth.uid(), 'payment', 'Payment voided',
    'A recorded payment for ' || v_group.group_name || ' (' || v_period.period_key || ') was voided.',
    'billing_period', v_period.id
  );
  return to_jsonb(v_tx);
end;
$$;

-- ===========================================================================
-- Move-out requests
-- ===========================================================================
create or replace function public.submit_move_out_request(
  p_group_id uuid,
  p_requested_departure_at timestamptz,
  p_reason_option text default null,
  p_other_reason text default null,
  p_message_to_owner text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_group public.occupancy_groups%rowtype;
  v_room public.rooms%rowtype;
  v_property public.properties%rowtype;
  v_member public.occupancy_members%rowtype;
  v_reason text := nullif(btrim(coalesce(p_reason_option, '')), '');
  v_other text := nullif(btrim(coalesce(p_other_reason, '')), '');
  v_message text := nullif(btrim(coalesce(p_message_to_owner, '')), '');
  v_row public.move_out_requests%rowtype;
begin
  perform public._require_profile();
  if p_requested_departure_at is null or p_requested_departure_at <= now() then
    raise exception 'The requested departure date and time must be in the future.';
  end if;
  select * into v_group from public.occupancy_groups where id = p_group_id;
  if not found or v_group.status <> 'active' then
    raise exception 'Move-out requests are only available for an active occupancy group.';
  end if;
  select * into v_member
  from public.occupancy_members m
  where m.occupancy_group_id = p_group_id
    and m.tenant_profile_id = v_uid
    and m.left_at is null;
  if not found then
    raise exception 'You are not an active member of this occupancy group.' using errcode = '42501';
  end if;
  if v_member.membership_type <> 'additional' then
    raise exception 'Only an Additional Tenant can submit a move-out request. The Designated Tenant should coordinate with the Owner.';
  end if;
  if v_reason is not null and v_reason not in (
    'moving_to_another_residence', 'work_or_school_relocation', 'financial_considerations',
    'family_or_personal_circumstances', 'change_in_living_arrangements',
    'room_or_property_concerns', 'safety_or_security_concerns',
    'no_longer_needs_accommodation', 'other'
  ) then
    raise exception 'Select a valid reason for moving out.';
  end if;
  if v_reason = 'other' then
    if v_other is null then
      raise exception 'Please specify the other reason for moving out.';
    end if;
    if char_length(v_other) > 200 then
      raise exception 'The other reason must be 200 characters or fewer.';
    end if;
  else
    v_other := null;
  end if;
  if v_message is not null and char_length(v_message) > 500 then
    raise exception 'The message to the Owner must be 500 characters or fewer.';
  end if;
  if exists (
    select 1 from public.move_out_requests r
    where r.occupancy_group_id = p_group_id
      and r.tenant_profile_id = v_uid
      and r.status in ('pending_review', 'approved_scheduled')
  ) then
    raise exception 'You already have an outstanding move-out request for this group.';
  end if;
  begin
    insert into public.move_out_requests (
      occupancy_group_id, tenant_profile_id, requested_departure_at,
      reason_option, other_reason, message_to_owner
    ) values (
      p_group_id, v_uid, p_requested_departure_at, v_reason, v_other, v_message
    )
    returning * into v_row;
  exception when unique_violation then
    raise exception 'You already have an outstanding move-out request for this group.' using errcode = '23505';
  end;
  perform public._log_move_out_history(
    v_row.id, 'submitted', null, 'pending_review', 'Request submitted.', v_uid, 'tenant'
  );
  select * into v_room from public.rooms where id = v_group.room_id;
  select * into v_property from public.properties where id = v_room.property_id;
  perform public._notify(
    v_property.owner_id, 'moveOut', 'New move-out request',
    v_member.membership_type || ' Tenant requested to move out of ' || v_group.group_name || '.',
    'move_out_request', v_row.id
  );
  return to_jsonb(v_row);
end;
$$;

create or replace function public.review_move_out_request(
  p_request_id uuid,
  p_approve boolean,
  p_approved_departure_at timestamptz default null,
  p_rejection_reason text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_request public.move_out_requests%rowtype;
  v_departure timestamptz;
  v_reason text := btrim(coalesce(p_rejection_reason, ''));
  v_group public.occupancy_groups%rowtype;
begin
  select * into v_request from public.move_out_requests where id = p_request_id for update;
  if not found then
    raise exception 'Move-out request no longer exists.';
  end if;
  perform public._require_group_owner(v_request.occupancy_group_id);
  select * into v_group from public.occupancy_groups where id = v_request.occupancy_group_id;
  if v_request.status <> 'pending_review' then
    raise exception 'Only a Pending Review request can be approved or rejected.';
  end if;
  if v_request.requested_departure_at <= now() then
    raise exception 'The requested departure time has passed; this request has expired.';
  end if;
  if p_approve then
    v_departure := coalesce(p_approved_departure_at, v_request.requested_departure_at);
    if v_departure <= now() then
      raise exception 'The approved departure date and time must be in the future.';
    end if;
    update public.move_out_requests
    set status = 'approved_scheduled',
        current_approved_departure_at = v_departure,
        acknowledged_at = null
    where id = p_request_id
    returning * into v_request;
    perform public._log_move_out_history(
      p_request_id, 'approved', 'pending_review', 'approved_scheduled',
      case when v_departure = v_request.requested_departure_at
        then 'Approved the requested departure schedule.'
        else 'Approved an adjusted departure schedule.'
      end,
      auth.uid(), 'owner'
    );
    perform public._notify(
      v_request.tenant_profile_id, 'moveOut', 'Move-out request approved',
      'Your move-out request for ' || v_group.group_name || ' was approved.',
      'move_out_request', p_request_id
    );
  else
    if char_length(v_reason) not between 1 and 500 then
      raise exception 'A written reason is required to reject a move-out request.';
    end if;
    update public.move_out_requests
    set status = 'rejected'
    where id = p_request_id
    returning * into v_request;
    perform public._log_move_out_history(
      p_request_id, 'rejected', 'pending_review', 'rejected', v_reason, auth.uid(), 'owner'
    );
    perform public._notify(
      v_request.tenant_profile_id, 'moveOut', 'Move-out request declined',
      'Your move-out request for ' || v_group.group_name || ' was declined by the Owner.',
      'move_out_request', p_request_id
    );
  end if;
  return to_jsonb(v_request);
end;
$$;

create or replace function public.withdraw_move_out_request(p_request_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_request public.move_out_requests%rowtype;
  v_group public.occupancy_groups%rowtype;
  v_owner_id uuid;
begin
  select * into v_request from public.move_out_requests where id = p_request_id for update;
  if not found then
    raise exception 'Move-out request no longer exists.';
  end if;
  if v_request.tenant_profile_id is distinct from auth.uid() then
    raise exception 'You can only withdraw your own move-out request.' using errcode = '42501';
  end if;
  if v_request.status <> 'pending_review' then
    raise exception 'Only a Pending Review request can be withdrawn.';
  end if;
  if v_request.requested_departure_at <= now() then
    raise exception 'The requested departure time has passed; this request can no longer be withdrawn.';
  end if;
  update public.move_out_requests set status = 'withdrawn' where id = p_request_id returning * into v_request;
  perform public._log_move_out_history(
    p_request_id, 'withdrawn', 'pending_review', 'withdrawn',
    'Request withdrawn by Tenant.', auth.uid(), 'tenant'
  );
  select p.owner_id into v_owner_id
  from public.occupancy_groups g
  join public.rooms r on r.id = g.room_id
  join public.properties p on p.id = r.property_id
  where g.id = v_request.occupancy_group_id;
  select * into v_group from public.occupancy_groups where id = v_request.occupancy_group_id;
  perform public._notify(
    v_owner_id, 'moveOut', 'Move-out request withdrawn',
    'A Tenant withdrew a move-out request for ' || v_group.group_name || '.',
    'move_out_request', p_request_id
  );
  return to_jsonb(v_request);
end;
$$;

create or replace function public.cancel_approved_move_out(
  p_request_id uuid,
  p_reason text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_request public.move_out_requests%rowtype;
  v_reason text := btrim(coalesce(p_reason, ''));
  v_effective timestamptz;
  v_group public.occupancy_groups%rowtype;
begin
  select * into v_request from public.move_out_requests where id = p_request_id for update;
  if not found then
    raise exception 'Move-out request no longer exists.';
  end if;
  perform public._require_group_owner(v_request.occupancy_group_id);
  select * into v_group from public.occupancy_groups where id = v_request.occupancy_group_id;
  if v_request.status <> 'approved_scheduled' then
    raise exception 'Only an Approved – Scheduled request can be cancelled.';
  end if;
  v_effective := coalesce(v_request.current_approved_departure_at, v_request.requested_departure_at);
  if now() >= v_effective then
    raise exception 'The approved departure time has been reached; the request can no longer be cancelled.';
  end if;
  if char_length(v_reason) not between 1 and 500 then
    raise exception 'A written reason is required to cancel an approved request.';
  end if;
  update public.move_out_requests set status = 'cancelled' where id = p_request_id returning * into v_request;
  perform public._log_move_out_history(
    p_request_id, 'cancelled', 'approved_scheduled', 'cancelled', v_reason, auth.uid(), 'owner'
  );
  perform public._notify(
    v_request.tenant_profile_id, 'moveOut', 'Move-out schedule cancelled',
    'The Owner cancelled the approved move-out schedule for ' || v_group.group_name || '.',
    'move_out_request', p_request_id
  );
  return to_jsonb(v_request);
end;
$$;

create or replace function public.reschedule_approved_move_out(
  p_request_id uuid,
  p_new_departure_at timestamptz,
  p_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_request public.move_out_requests%rowtype;
  v_note text := nullif(btrim(coalesce(p_note, '')), '');
  v_group public.occupancy_groups%rowtype;
begin
  select * into v_request from public.move_out_requests where id = p_request_id for update;
  if not found then
    raise exception 'Move-out request no longer exists.';
  end if;
  perform public._require_group_owner(v_request.occupancy_group_id);
  select * into v_group from public.occupancy_groups where id = v_request.occupancy_group_id;
  if v_request.status <> 'approved_scheduled' then
    raise exception 'Only an Approved – Scheduled request can be rescheduled.';
  end if;
  if p_new_departure_at is null or p_new_departure_at <= now() then
    raise exception 'The new approved departure date and time must be in the future.';
  end if;
  if v_note is not null and char_length(v_note) > 500 then
    raise exception 'Note must be 500 characters or fewer.';
  end if;
  update public.move_out_requests
  set current_approved_departure_at = p_new_departure_at, acknowledged_at = null
  where id = p_request_id
  returning * into v_request;
  perform public._log_move_out_history(
    p_request_id, 'rescheduled', 'approved_scheduled', 'approved_scheduled',
    coalesce(v_note, 'Departure schedule updated.'), auth.uid(), 'owner'
  );
  perform public._notify(
    v_request.tenant_profile_id, 'moveOut', 'Move-out schedule updated',
    'The Owner updated the approved departure schedule for ' || v_group.group_name || '. Please review and acknowledge it.',
    'move_out_request', p_request_id
  );
  return to_jsonb(v_request);
end;
$$;

create or replace function public.acknowledge_move_out_schedule(p_request_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_request public.move_out_requests%rowtype;
  v_effective timestamptz;
begin
  select * into v_request from public.move_out_requests where id = p_request_id for update;
  if not found then
    raise exception 'Move-out request no longer exists.';
  end if;
  if v_request.tenant_profile_id is distinct from auth.uid() then
    raise exception 'You can only acknowledge your own departure schedule.' using errcode = '42501';
  end if;
  if v_request.status <> 'approved_scheduled' then
    raise exception 'Only an Approved – Scheduled request can be acknowledged.';
  end if;
  v_effective := coalesce(v_request.current_approved_departure_at, v_request.requested_departure_at);
  if now() >= v_effective then
    raise exception 'The approved departure time has been reached; the schedule can no longer be acknowledged.';
  end if;
  if v_request.acknowledged_at is not null then
    raise exception 'This departure schedule has already been acknowledged.';
  end if;
  update public.move_out_requests set acknowledged_at = now() where id = p_request_id returning * into v_request;
  perform public._log_move_out_history(
    p_request_id, 'acknowledged', 'approved_scheduled', 'approved_scheduled',
    case when coalesce(v_request.current_approved_departure_at, v_request.requested_departure_at) <> v_request.requested_departure_at
      then 'Adjusted departure schedule acknowledged.'
      else 'Departure schedule acknowledged.'
    end,
    auth.uid(), 'tenant'
  );
  return to_jsonb(v_request);
end;
$$;

create or replace function public.expire_pending_move_out_requests()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_request public.move_out_requests%rowtype;
  v_count integer := 0;
begin
  for v_request in
    select * from public.move_out_requests
    where status = 'pending_review' and requested_departure_at <= now()
    for update
  loop
    update public.move_out_requests set status = 'expired' where id = v_request.id;
    perform public._log_move_out_history(
      v_request.id, 'expired', 'pending_review', 'expired',
      'Requested departure time passed without an Owner decision.', null, 'system'
    );
    v_count := v_count + 1;
  end loop;
  return v_count;
end;
$$;

create or replace function public.complete_scheduled_move_outs()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_request public.move_out_requests%rowtype;
  v_effective timestamptz;
  v_count integer := 0;
begin
  for v_request in
    select * from public.move_out_requests
    where status = 'approved_scheduled'
      and coalesce(current_approved_departure_at, requested_departure_at) <= now()
    for update
  loop
    v_effective := coalesce(v_request.current_approved_departure_at, v_request.requested_departure_at);
    update public.move_out_requests set status = 'completed' where id = v_request.id;
    update public.occupancy_members
    set left_at = v_effective, left_reason = 'move_out_completed'
    where occupancy_group_id = v_request.occupancy_group_id
      and tenant_profile_id = v_request.tenant_profile_id
      and left_at is null;
    perform public._log_move_out_history(
      v_request.id, 'completed', 'approved_scheduled', 'completed',
      'Effective departure time reached.', null, 'system'
    );
    v_count := v_count + 1;
  end loop;
  return v_count;
end;
$$;

-- ===========================================================================
-- Incidents
-- ===========================================================================
create or replace function public.create_incident(
  p_group_id uuid,
  p_category text,
  p_description text,
  p_other_category_details text default null,
  p_location_area text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_role text;
  v_group public.occupancy_groups%rowtype;
  v_room public.rooms%rowtype;
  v_property public.properties%rowtype;
  v_other text := nullif(btrim(coalesce(p_other_category_details, '')), '');
  v_location text := nullif(btrim(coalesce(p_location_area, '')), '');
  v_description text := btrim(coalesce(p_description, ''));
  v_row public.incident_reports%rowtype;
begin
  perform public._require_profile();
  select p.role into v_role from public.profiles p where p.id = v_uid;
  select * into v_group from public.occupancy_groups where id = p_group_id;
  if not found then
    raise exception 'Occupancy group not found.';
  end if;
  select * into v_room from public.rooms where id = v_group.room_id;
  select * into v_property from public.properties where id = v_room.property_id;
  if v_role = 'owner' then
    if v_property.owner_id is distinct from v_uid then
      raise exception 'You are not authorized to manage this property.' using errcode = '42501';
    end if;
  else
    if not public.active_member_of(p_group_id) then
      raise exception 'You are not an active member of this occupancy group.' using errcode = '42501';
    end if;
  end if;
  if v_group.status <> 'active' then
    raise exception 'Incident reports can only be created for active occupancy groups.';
  end if;
  if p_category is null or p_category not in (
    'damage', 'missing_item', 'maintenance', 'safety_security', 'cleanliness', 'other'
  ) then
    raise exception 'Select a valid incident category.';
  end if;
  if p_category = 'other' then
    if v_other is null then
      raise exception 'Please specify the other concern.';
    end if;
    if char_length(v_other) > 200 then
      raise exception 'Other concern details must be 200 characters or fewer.';
    end if;
  else
    v_other := null;
  end if;
  if char_length(v_description) not between 1 and 1000 then
    raise exception 'Description is required and must be 1–1000 characters.';
  end if;
  if v_location is not null and char_length(v_location) > 200 then
    raise exception 'Location must be 200 characters or fewer.';
  end if;
  insert into public.incident_reports (
    occupancy_group_id, reported_by, reported_by_role, category,
    other_category_details, location_area, description
  ) values (
    p_group_id, v_uid, v_role, p_category, v_other, v_location, v_description
  )
  returning * into v_row;
  insert into public.incident_status_history (
    incident_id, from_status, to_status, changed_by, changed_by_role, note
  ) values (
    v_row.id, null, 'submitted', v_uid, v_role, 'Report submitted.'
  );
  if v_role = 'tenant' then
    perform public._notify(
      v_property.owner_id, 'incident', 'Incident reported',
      'A new concern report was submitted for ' || v_group.group_name || ' (' || v_room.label || ').',
      'incident_report', v_row.id
    );
  else
    perform public._notify_group_tenants(
      p_group_id, null, 'incident', 'Incident reported',
      'The Owner submitted a concern report for ' || v_group.group_name || '.',
      'incident_report', v_row.id
    );
  end if;
  return to_jsonb(v_row);
end;
$$;

create or replace function public.update_incident_status(
  p_incident_id uuid,
  p_new_status text,
  p_note text default null,
  p_resolution_details text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_row public.incident_reports%rowtype;
  v_group public.occupancy_groups%rowtype;
  v_old_order integer;
  v_new_order integer;
  v_note text := nullif(btrim(coalesce(p_note, '')), '');
  v_resolution text := nullif(btrim(coalesce(p_resolution_details, '')), '');
  v_label text;
begin
  select * into v_row from public.incident_reports where id = p_incident_id for update;
  if not found then
    raise exception 'Incident report no longer exists.';
  end if;
  perform public._require_group_owner(v_row.occupancy_group_id);
  select * into v_group from public.occupancy_groups where id = v_row.occupancy_group_id;
  if v_row.status = 'resolved' then
    raise exception 'Resolved reports are final. Submit a new report if the issue recurs.';
  end if;
  v_old_order := case v_row.status
    when 'submitted' then 0 when 'under_review' then 1 when 'in_progress' then 2 else 3
  end;
  v_new_order := case p_new_status
    when 'submitted' then 0 when 'under_review' then 1 when 'in_progress' then 2 when 'resolved' then 3
    else -1
  end;
  if v_new_order < 0 then
    raise exception 'Select a valid incident status.';
  end if;
  if v_new_order <= v_old_order then
    raise exception 'Status can only move forward through the lifecycle.';
  end if;
  if p_new_status = 'resolved' then
    if v_resolution is null then
      raise exception 'Resolution details are required when marking a report Resolved.';
    end if;
    if char_length(v_resolution) > 1000 then
      raise exception 'Resolution details must be 1000 characters or fewer.';
    end if;
    update public.incident_reports
    set status = p_new_status, resolution_details = v_resolution, resolved_at = now()
    where id = p_incident_id
    returning * into v_row;
    v_note := v_resolution;
  else
    update public.incident_reports
    set status = p_new_status
    where id = p_incident_id
    returning * into v_row;
  end if;
  insert into public.incident_status_history (
    incident_id, from_status, to_status, changed_by, changed_by_role, note
  ) values (
    v_row.id, (case v_old_order when 0 then 'submitted' when 1 then 'under_review' when 2 then 'in_progress' else 'resolved' end),
    p_new_status, auth.uid(), 'owner', v_note
  );
  v_label := case p_new_status
    when 'under_review' then 'Under Review'
    when 'in_progress' then 'In Progress'
    when 'resolved' then 'Resolved'
    else 'Submitted'
  end;
  perform public._notify_group_tenants(
    v_row.occupancy_group_id, auth.uid(), 'incident', 'Incident status updated',
    'A concern report for ' || v_group.group_name || ' is now ' || v_label || '.',
    'incident_report', v_row.id
  );
  return to_jsonb(v_row);
end;
$$;

-- ===========================================================================
-- Room conditions
-- ===========================================================================
create or replace function public.save_room_condition_draft(
  p_record_id uuid,
  p_group_id uuid,
  p_general_notes text default null,
  p_items jsonb default '[]'::jsonb
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_record public.room_condition_records%rowtype;
  v_item jsonb;
  v_name text;
  v_condition text;
  v_notes text;
  v_notes_clean text := nullif(btrim(coalesce(p_general_notes, '')), '');
  v_items jsonb := coalesce(p_items, '[]'::jsonb);
  v_count integer;
  v_idx integer := 0;
begin
  perform public._require_group_owner(p_group_id);
  if jsonb_typeof(v_items) is distinct from 'array' then
    raise exception 'Items must be a list.';
  end if;
  v_count := jsonb_array_length(v_items);
  if v_count > 50 then
    raise exception 'A room condition record can contain at most 50 items.';
  end if;
  if v_notes_clean is not null and char_length(v_notes_clean) > 1000 then
    raise exception 'General notes must be 1000 characters or fewer.';
  end if;
  if p_record_id is null then
    if not exists (
      select 1 from public.occupancy_groups g
      where g.id = p_group_id and g.status in ('setup', 'active')
    ) then
      raise exception 'Room condition records can only be created for setup or active groups.';
    end if;
    if exists (
      select 1 from public.room_condition_records r
      where r.occupancy_group_id = p_group_id and r.record_type = 'initial'
    ) then
      raise exception 'This occupancy group already has an initial room condition record.';
    end if;
    insert into public.room_condition_records (
      occupancy_group_id, general_notes, created_by
    ) values (
      p_group_id, v_notes_clean, auth.uid()
    ) returning * into v_record;
  else
    select * into v_record from public.room_condition_records where id = p_record_id for update;
    if not found then
      raise exception 'Room condition record no longer exists.';
    end if;
    if v_record.occupancy_group_id <> p_group_id then
      raise exception 'The room condition record does not belong to this occupancy group.';
    end if;
    if v_record.status not in ('draft', 'awaiting_acknowledgment') then
      raise exception 'Acknowledged or closed room condition records are locked.';
    end if;
    if v_record.status = 'awaiting_acknowledgment' and v_count = 0 then
      raise exception 'A published room condition record needs at least one item.';
    end if;
    update public.room_condition_records
    set general_notes = v_notes_clean
    where id = p_record_id
    returning * into v_record;
    delete from public.room_condition_items where record_id = p_record_id;
  end if;
  for v_item in select value from jsonb_array_elements(v_items) loop
    v_name := btrim(coalesce(v_item->>'item_name', ''));
    v_condition := v_item->>'condition';
    v_notes := nullif(btrim(coalesce(v_item->>'notes', '')), '');
    if char_length(v_name) not between 1 and 100 then
      raise exception 'Every item needs a name (100 characters or fewer).';
    end if;
    if v_condition is null or v_condition not in ('good', 'fair', 'damaged', 'missing') then
      raise exception 'Every item needs a valid condition.';
    end if;
    if v_notes is not null and char_length(v_notes) > 500 then
      raise exception 'Item notes must be 500 characters or fewer.';
    end if;
    insert into public.room_condition_items (
      record_id, item_name, condition, notes, sort_order
    ) values (
      v_record.id, v_name, v_condition, v_notes, v_idx
    );
    v_idx := v_idx + 1;
  end loop;
  return to_jsonb(v_record);
end;
$$;

create or replace function public.publish_room_condition(p_record_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_record public.room_condition_records%rowtype;
  v_group public.occupancy_groups%rowtype;
  v_room public.rooms%rowtype;
  v_count integer;
begin
  select * into v_record from public.room_condition_records where id = p_record_id for update;
  if not found then
    raise exception 'Room condition record no longer exists.';
  end if;
  perform public._require_group_owner(v_record.occupancy_group_id);
  if v_record.status <> 'draft' then
    raise exception 'Only a draft room condition record can be published.';
  end if;
  select count(*) into v_count
  from public.room_condition_items i where i.record_id = p_record_id;
  if v_count < 1 then
    raise exception 'Add at least one item before publishing the room condition record.';
  end if;
  update public.room_condition_records
  set status = 'awaiting_acknowledgment', published_at = now()
  where id = p_record_id
  returning * into v_record;
  select * into v_group from public.occupancy_groups where id = v_record.occupancy_group_id;
  select * into v_room from public.rooms where id = v_group.room_id;
  perform public._notify_group_tenants(
    v_group.id, null, 'roomCondition', 'Room condition ready for review',
    'Review the initial room condition for ' || v_group.group_name || ' (' || v_room.label || ').',
    'room_condition_record', p_record_id
  );
  return to_jsonb(v_record);
end;
$$;

create or replace function public.acknowledge_room_condition(
  p_record_id uuid,
  p_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_record public.room_condition_records%rowtype;
  v_note text := nullif(btrim(coalesce(p_note, '')), '');
  v_group public.occupancy_groups%rowtype;
  v_room public.rooms%rowtype;
  v_owner_id uuid;
begin
  perform public._require_profile();
  select * into v_record from public.room_condition_records where id = p_record_id for update;
  if not found then
    raise exception 'Room condition record no longer exists.';
  end if;
  if not exists (
    select 1 from public.occupancy_members m
    where m.occupancy_group_id = v_record.occupancy_group_id
      and m.tenant_profile_id = auth.uid()
      and m.left_at is null
      and m.membership_type = 'designated'
  ) then
    raise exception 'Only the active Designated Tenant can acknowledge this room condition record.' using errcode = '42501';
  end if;
  if v_record.status = 'draft' then
    raise exception 'This room condition record has not been published yet.';
  end if;
  if v_record.status = 'acknowledged' then
    raise exception 'This room condition record has already been acknowledged.';
  end if;
  if v_record.status <> 'awaiting_acknowledgment' then
    raise exception 'The occupancy group is closed; this record can no longer be acknowledged.';
  end if;
  if v_note is not null and char_length(v_note) > 300 then
    raise exception 'The acknowledgment note must be 300 characters or fewer.';
  end if;
  update public.room_condition_records
  set status = 'acknowledged', acknowledged_by = auth.uid(), acknowledged_at = now(), tenant_note = v_note
  where id = p_record_id
  returning * into v_record;
  select * into v_group from public.occupancy_groups where id = v_record.occupancy_group_id;
  select * into v_room from public.rooms where id = v_group.room_id;
  select p.owner_id into v_owner_id
  from public.rooms r join public.properties p on p.id = r.property_id
  where r.id = v_group.room_id;
  perform public._notify(
    v_owner_id, 'roomCondition', 'Room condition acknowledged',
    'The Designated Tenant acknowledged the initial room condition for ' || v_group.group_name || ' (' || v_room.label || ').',
    'room_condition_record', p_record_id
  );
  return to_jsonb(v_record);
end;
$$;

-- ===========================================================================
-- Notifications & device tokens
-- ===========================================================================
create or replace function public.mark_notification_read(p_notification_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_row public.notifications%rowtype;
begin
  update public.notifications
  set read_at = coalesce(read_at, now())
  where id = p_notification_id and recipient_id = auth.uid()
  returning * into v_row;
  if not found then
    raise exception 'Notification not found.' using errcode = '42501';
  end if;
  return to_jsonb(v_row);
end;
$$;

create or replace function public.mark_all_notifications_read()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_count integer;
begin
  update public.notifications
  set read_at = now()
  where recipient_id = auth.uid() and read_at is null;
  get diagnostics v_count = row_count;
  return v_count;
end;
$$;

create or replace function public.register_device_token(
  p_token text,
  p_platform text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_token text := btrim(coalesce(p_token, ''));
  v_row public.device_tokens%rowtype;
begin
  perform public._require_profile();
  if char_length(v_token) not between 1 and 500 then
    raise exception 'A valid device token is required.';
  end if;
  if p_platform is null or p_platform not in ('android', 'ios') then
    raise exception 'Platform must be android or ios.';
  end if;
  insert into public.device_tokens (user_id, token, platform)
  values (auth.uid(), v_token, p_platform)
  on conflict (token) do update
    set user_id = excluded.user_id,
        platform = excluded.platform,
        last_seen_at = now()
  returning * into v_row;
  return to_jsonb(v_row);
end;
$$;

create or replace function public.unregister_device_token(p_token text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  delete from public.device_tokens
  where token = btrim(coalesce(p_token, '')) and user_id = auth.uid();
end;
$$;

-- ===========================================================================
-- Execute grants: only intended authenticated RPCs; internals stay private
-- ===========================================================================
revoke execute on all functions in schema public from public, anon;
grant execute on all functions in schema public to service_role;

grant execute on function public.complete_registration(text, text, text) to authenticated;
grant execute on function public.create_property(text, text, text) to authenticated;
grant execute on function public.update_property(uuid, text, text, text) to authenticated;
grant execute on function public.archive_property(uuid) to authenticated;
grant execute on function public.restore_property(uuid) to authenticated;
grant execute on function public.delete_empty_property(uuid) to authenticated;
grant execute on function public.create_room(uuid, text, text) to authenticated;
grant execute on function public.update_room(uuid, text, text) to authenticated;
grant execute on function public.archive_room(uuid) to authenticated;
grant execute on function public.restore_room(uuid) to authenticated;
grant execute on function public.delete_empty_room(uuid) to authenticated;
grant execute on function public.create_occupancy_group(uuid, text, bigint, integer) to authenticated;
grant execute on function public.cancel_group_setup(uuid) to authenticated;
grant execute on function public.close_occupancy_group(uuid) to authenticated;
grant execute on function public.generate_invitation(uuid) to authenticated;
grant execute on function public.revoke_invitation(uuid) to authenticated;
grant execute on function public.validate_invitation_code(text) to authenticated;
grant execute on function public.redeem_invitation(text, text) to authenticated;
grant execute on function public.review_enrollment_request(uuid, boolean) to authenticated;
grant execute on function public.replace_designated_tenant(uuid, uuid, uuid) to authenticated;
grant execute on function public.remove_member(uuid) to authenticated;
grant execute on function public.record_payment(uuid, bigint, timestamptz, text, uuid) to authenticated;
grant execute on function public.void_payment(uuid, text) to authenticated;
grant execute on function public.submit_move_out_request(uuid, timestamptz, text, text, text) to authenticated;
grant execute on function public.review_move_out_request(uuid, boolean, timestamptz, text) to authenticated;
grant execute on function public.withdraw_move_out_request(uuid) to authenticated;
grant execute on function public.cancel_approved_move_out(uuid, text) to authenticated;
grant execute on function public.reschedule_approved_move_out(uuid, timestamptz, text) to authenticated;
grant execute on function public.acknowledge_move_out_schedule(uuid) to authenticated;
grant execute on function public.expire_pending_move_out_requests() to authenticated;
grant execute on function public.complete_scheduled_move_outs() to authenticated;
grant execute on function public.create_incident(uuid, text, text, text, text) to authenticated;
grant execute on function public.update_incident_status(uuid, text, text, text) to authenticated;
grant execute on function public.save_room_condition_draft(uuid, uuid, text, jsonb) to authenticated;
grant execute on function public.publish_room_condition(uuid) to authenticated;
grant execute on function public.acknowledge_room_condition(uuid, text) to authenticated;
grant execute on function public.mark_notification_read(uuid) to authenticated;
grant execute on function public.mark_all_notifications_read() to authenticated;
grant execute on function public.register_device_token(text, text) to authenticated;
grant execute on function public.unregister_device_token(text) to authenticated;
-- ensure_billing_periods is intentionally service_role-only (scheduled worker).
