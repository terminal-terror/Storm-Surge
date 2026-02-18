-- Re-create notification trigger functions AFTER conversations/messages exist.
-- Safe to run multiple times.

-- 1) new message -> notify other participant
create or replace function public.notify_on_new_message()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_client uuid;
  v_contractor uuid;
  v_recipient uuid;
  v_preview text;
  v_type text;
  v_title text;
begin
  select client_id, contractor_id
    into v_client, v_contractor
  from public.conversations
  where id = new.conversation_id;

  if v_client is null or v_contractor is null then
    return new;
  end if;

  if new.sender_id = v_client then
    v_recipient := v_contractor;
  else
    v_recipient := v_client;
  end if;

  v_type := 'message';
  v_title := 'New message';

  if coalesce(new.message_type, 'text') = 'image' then
    v_preview := '📷 Photo';
  else
    v_preview := coalesce(new.body, '');
    if length(v_preview) > 120 then
      v_preview := substring(v_preview for 120) || '…';
    end if;
  end if;

  insert into public.notifications (user_id, type, title, body, data)
  values (
    v_recipient,
    v_type,
    v_title,
    v_preview,
    jsonb_build_object(
      'conversation_id', new.conversation_id,
      'message_id', new.id,
      'sender_id', new.sender_id
    )
  );

  return new;
exception when others then
  -- Never block the original insert
  return new;
end;
$$;

-- Bind trigger to messages table
drop trigger if exists trg_notify_on_new_message on public.messages;
create trigger trg_notify_on_new_message
after insert on public.messages
for each row execute function public.notify_on_new_message();

-- 2) job accepted / completed -> notify homeowner
create or replace function public.notify_on_job_status_change()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_homeowner uuid;
  v_type text;
  v_title text;
  v_body text;
begin
  if coalesce(old.status, '') = coalesce(new.status, '') then
    return new;
  end if;

  v_homeowner := new.homeowner_id;
  if v_homeowner is null then
    return new;
  end if;

  if lower(coalesce(new.status, '')) in ('accepted','active','in_progress','inprogress') then
    v_type := 'job_accepted';
    v_title := 'Contractor accepted your job';
    v_body := coalesce(new.title, 'Your job request') || ' was accepted.';
  elsif lower(coalesce(new.status, '')) in ('completed') then
    v_type := 'job_completed';
    v_title := 'Job marked complete';
    v_body := coalesce(new.title, 'Your job request') || ' was marked complete.';
  else
    return new;
  end if;

  insert into public.notifications (user_id, type, title, body, data)
  values (
    v_homeowner,
    v_type,
    v_title,
    v_body,
    jsonb_build_object(
      'job_id', new.id,
      'status', new.status,
      'contractor_id', new.contractor_id
    )
  );

  return new;
exception when others then
  return new;
end;
$$;

drop trigger if exists trg_notify_on_job_status_change on public.repair_requests;
create trigger trg_notify_on_job_status_change
after update of status on public.repair_requests
for each row execute function public.notify_on_job_status_change();
