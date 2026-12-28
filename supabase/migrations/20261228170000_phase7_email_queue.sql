-- RenTell Phase 7B — queue eligible notification emails for the Edge Function worker.

alter table public.notification_logs
  add column if not exists subject text,
  add column if not exists body text;

create or replace function public.queue_email_for_notification()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_event text;
begin
  if new.recipient_id is null then
    return new;
  end if;
  if new.type = 'payment' and new.title = 'Payment reminder' then
    -- Tenant due-date and daily overdue reminders are delivered by email.
    v_event := 'payment_reminder';
  elsif new.type = 'moveOut' and new.title in (
    'Move-out request approved',
    'Move-out request declined',
    'Move-out schedule cancelled',
    'Move-out schedule updated'
  ) then
    -- Move-out decision notifications are delivered to the requesting Tenant.
    v_event := 'moveout_status';
  else
    return new;
  end if;
  insert into public.notification_logs (
    dedupe_key, channel, event_type, entity_type, entity_id, recipient_id,
    schedule_date, status, subject, body
  ) values (
    'email:' || new.id::text,
    'email',
    v_event,
    new.entity_type,
    new.entity_id,
    new.recipient_id,
    (now() at time zone 'Asia/Manila')::date,
    'pending',
    new.title,
    new.body
  )
  on conflict (dedupe_key) do nothing;
  return new;
end;
$$;

drop trigger if exists notifications_queue_email on public.notifications;
create trigger notifications_queue_email
  after insert on public.notifications
  for each row execute function public.queue_email_for_notification();

revoke all on function public.queue_email_for_notification() from public, anon, authenticated;
grant execute on function public.queue_email_for_notification() to service_role;

notify pgrst, 'reload schema';
