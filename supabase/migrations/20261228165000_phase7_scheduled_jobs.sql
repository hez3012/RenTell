-- RenTell Phase 7 — scheduled database jobs (billing periods, move-out lifecycle,
-- payment reminders, room-condition reminders) + in-app notifications.
-- Email/push delivery workers are layered on top later using notification_logs.

create extension if not exists pg_cron with schema pg_catalog;
grant usage on schema cron to postgres;
grant all privileges on all tables in schema cron to postgres;

-- ---------------------------------------------------------------------------
-- Internal reminder helper: deduped per (event, entity, recipient, date)
-- ---------------------------------------------------------------------------
create or replace function public._queue_in_app_notification(
  p_recipient_id uuid,
  p_event_type text,
  p_notification_type text,
  p_title text,
  p_body text,
  p_entity_type text,
  p_entity_id uuid,
  p_schedule_date date
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_dedupe text;
  v_log_id uuid;
begin
  if p_recipient_id is null then
    return;
  end if;
  v_dedupe := 'in_app:' || p_event_type || ':' || coalesce(p_entity_id::text, '') || ':' ||
              p_recipient_id::text || ':' || p_schedule_date::text;
  insert into public.notification_logs (
    dedupe_key, channel, event_type, entity_type, entity_id, recipient_id,
    schedule_date, status, attempts, sent_at
  ) values (
    v_dedupe, 'in_app', p_event_type, p_entity_type, p_entity_id, p_recipient_id,
    p_schedule_date, 'sent', 1, now()
  )
  on conflict (dedupe_key) do nothing
  returning id into v_log_id;
  if v_log_id is null then
    return;
  end if;
  perform public._notify(
    p_recipient_id, p_notification_type, p_title, p_body, p_entity_type, p_entity_id
  );
end;
$$;

-- ---------------------------------------------------------------------------
-- Billing period generation job (idempotent; safe to run daily at 00:05 PHT)
-- ---------------------------------------------------------------------------
create or replace function public.run_billing_period_job()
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
  for v_group in
    select * from public.occupancy_groups where status = 'active'
  loop
    select ba.id into v_account_id
    from public.billing_accounts ba
    where ba.occupancy_group_id = v_group.id;
    if v_account_id is not null then
      perform public._insert_billing_period(v_account_id, v_month);
      v_count := v_count + 1;
    end if;
  end loop;
  return v_count;
end;
$$;

-- ---------------------------------------------------------------------------
-- Payment reminders (09:00 Asia/Manila = 01:00 UTC)
-- D-3: tenants + Owner in-app; due date/overdue: tenants daily in-app; Owner due-date only.
-- ---------------------------------------------------------------------------
create or replace function public.run_payment_reminder_job()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_today date := (now() at time zone 'Asia/Manila')::date;
  v_group record;
  v_recipient uuid;
  v_count integer := 0;
  v_d3_count integer;
  v_d3_total bigint;
  v_due_count integer;
  v_due_total bigint;
  v_due_today boolean;
  v_body text;
begin
  for v_group in
    select g.id, g.group_name, p.owner_id
    from public.occupancy_groups g
    join public.rooms r on r.id = g.room_id
    join public.properties p on p.id = r.property_id
    where g.status = 'active'
  loop
    -- Upcoming due in 3 days.
    select count(*), coalesce(sum(balance_centavos), 0)
      into v_d3_count, v_d3_total
    from public.billing_period_summaries bps
    where bps.group_id = v_group.id
      and bps.balance_centavos > 0
      and bps.due_date = v_today + 3;

    if v_d3_count > 0 then
      v_body := 'Upcoming payment for ' || v_group.group_name || ': '
        || '₱' || to_char(v_d3_total / 100.0, 'FM999999990.00')
        || ' across ' || v_d3_count || ' period' || case when v_d3_count = 1 then '' else 's' end
        || ' due on ' || to_char(v_today + 3, 'Mon FMDD, YYYY') || '.';
      for v_recipient in
        select m.tenant_profile_id
        from public.occupancy_members m
        where m.occupancy_group_id = v_group.id
          and m.left_at is null
          and m.tenant_profile_id is not null
      loop
        perform public._queue_in_app_notification(
          v_recipient, 'payment_d3_tenant', 'payment', 'Payment due soon', v_body,
          'occupancy_group', v_group.id, v_today
        );
        v_count := v_count + 1;
      end loop;
      perform public._queue_in_app_notification(
        v_group.owner_id, 'payment_d3_owner', 'payment', 'Payment due soon', v_body,
        'occupancy_group', v_group.id, v_today
      );
      v_count := v_count + 1;
    end if;

    -- Due date and daily overdue reminders for tenants.
    select count(*), coalesce(sum(balance_centavos), 0),
           coalesce(bool_or(due_date = v_today), false)
      into v_due_count, v_due_total, v_due_today
    from public.billing_period_summaries bps
    where bps.group_id = v_group.id
      and bps.balance_centavos > 0
      and bps.due_date <= v_today;

    if v_due_count > 0 then
      v_body := 'Payment reminder for ' || v_group.group_name || ': '
        || '₱' || to_char(v_due_total / 100.0, 'FM999999990.00')
        || ' remains outstanding across ' || v_due_count || ' period'
        || case when v_due_count = 1 then '' else 's' end
        || case when v_due_today then ' and is due today.' else ' and is past due.' end;
      for v_recipient in
        select m.tenant_profile_id
        from public.occupancy_members m
        where m.occupancy_group_id = v_group.id
          and m.left_at is null
          and m.tenant_profile_id is not null
      loop
        perform public._queue_in_app_notification(
          v_recipient, 'payment_due_tenant', 'payment', 'Payment reminder', v_body,
          'occupancy_group', v_group.id, v_today
        );
        v_count := v_count + 1;
      end loop;
      if v_due_today then
        perform public._queue_in_app_notification(
          v_group.owner_id, 'payment_due_owner', 'payment', 'Payment due today', v_body,
          'occupancy_group', v_group.id, v_today
        );
        v_count := v_count + 1;
      end if;
    end if;
  end loop;
  return v_count;
end;
$$;

-- ---------------------------------------------------------------------------
-- Room-condition reminders: D+3 and D+7 after publish (max 2), DT only.
-- ---------------------------------------------------------------------------
create or replace function public.run_room_condition_reminder_job()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_today date := (now() at time zone 'Asia/Manila')::date;
  v_record record;
  v_days integer;
  v_tenant uuid;
  v_count integer := 0;
begin
  for v_record in
    select r.id, r.occupancy_group_id, r.published_at, g.group_name, rlm.label as room_label
    from public.room_condition_records r
    join public.occupancy_groups g on g.id = r.occupancy_group_id
    join public.rooms rlm on rlm.id = g.room_id
    where r.status = 'awaiting_acknowledgment'
      and r.published_at is not null
  loop
    v_days := v_today - (v_record.published_at at time zone 'Asia/Manila')::date;
    if v_days not in (3, 7) then
      continue;
    end if;
    select m.tenant_profile_id into v_tenant
    from public.occupancy_members m
    where m.occupancy_group_id = v_record.occupancy_group_id
      and m.left_at is null
      and m.membership_type = 'designated'
      and m.tenant_profile_id is not null
    limit 1;
    if v_tenant is null then
      continue;
    end if;
    perform public._queue_in_app_notification(
      v_tenant,
      'room_condition_reminder_' || v_days || 'd',
      'roomCondition',
      'Room condition awaiting acknowledgment',
      'Please review and acknowledge the initial room condition for '
        || v_record.group_name || ' (' || v_record.room_label || ').',
      'room_condition_record',
      v_record.id,
      v_today
    );
    v_count := v_count + 1;
  end loop;
  return v_count;
end;
$$;

-- ---------------------------------------------------------------------------
-- Cron schedules (UTC; business reminders run at 01:00 UTC = 09:00 PHT)
-- ---------------------------------------------------------------------------
select cron.schedule(
  'rentell-billing-periods',
  '5 16 * * *',
  $$select public.run_billing_period_job();$$
);

select cron.schedule(
  'rentell-moveout-expire',
  '*/5 * * * *',
  $$select public.expire_pending_move_out_requests();$$
);

select cron.schedule(
  'rentell-moveout-complete',
  '*/5 * * * *',
  $$select public.complete_scheduled_move_outs();$$
);

select cron.schedule(
  'rentell-payment-reminders',
  '0 1 * * *',
  $$select public.run_payment_reminder_job();$$
);

select cron.schedule(
  'rentell-room-condition-reminders',
  '0 1 * * *',
  $$select public.run_room_condition_reminder_job();$$
);

-- Internal jobs: only service_role / database owner (cron) may execute.
revoke all on function public._queue_in_app_notification(uuid, text, text, text, text, text, uuid, date) from public, anon, authenticated;
revoke all on function public.run_billing_period_job() from public, anon, authenticated;
revoke all on function public.run_payment_reminder_job() from public, anon, authenticated;
revoke all on function public.run_room_condition_reminder_job() from public, anon, authenticated;
grant execute on function public._queue_in_app_notification(uuid, text, text, text, text, text, uuid, date) to service_role;
grant execute on function public.run_billing_period_job() to service_role;
grant execute on function public.run_payment_reminder_job() to service_role;
grant execute on function public.run_room_condition_reminder_job() to service_role;

notify pgrst, 'reload schema';
