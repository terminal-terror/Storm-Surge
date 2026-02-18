-- Notifications system for Storm Surge
-- Creates a notifications table + triggers for messages and job status updates.

-- Enable pgcrypto for gen_random_uuid() (Supabase usually enables this, but safe)
create extension if not exists pgcrypto;

-- 1) Table
create table if not exists public.notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  type text not null default 'generic',
  title text not null default '',
  body text not null default '',
  data jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  read_at timestamptz null
);

create index if not exists notifications_user_created_at_idx
  on public.notifications (user_id, created_at desc);

create index if not exists notifications_user_read_at_idx
  on public.notifications (user_id, read_at);

-- 2) RLS
alter table public.notifications enable row level security;

-- Users can read their own notifications
do $$
begin
  if not exists (
    select 1 from pg_policies
    where schemaname = 'public'
      and tablename = 'notifications'
      and policyname = 'notifications_select_own'
  ) then
    create policy notifications_select_own
      on public.notifications
      for select
      to authenticated
      using (user_id = auth.uid());
  end if;
end $$;

-- Users can update their own notifications (for marking read)
-- (We only allow updating read_at; the app should not edit other fields.)
-- Supabase policies can't easily restrict columns, so we rely on app discipline.
-- If you want stricter enforcement, use a SECURITY DEFINER function.

do $$
begin
  if not exists (
    select 1 from pg_policies
    where schemaname = 'public'
      and tablename = 'notifications'
      and policyname = 'notifications_update_own'
  ) then
    create policy notifications_update_own
      on public.notifications
      for update
      to authenticated
      using (user_id = auth.uid())
      with check (user_id = auth.uid());
  end if;
end $$;

-- 3) Trigger: new message -> notify other participant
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

drop trigger if exists trg_notify_on_new_message on public.messages;
create trigger trg_notify_on_new_message
after insert on public.messages
for each row execute function public.notify_on_new_message();

-- 4) Trigger: job accepted / completed -> notify homeowner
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
  -- only on actual status changes
  if coalesce(old.status, '') = coalesce(new.status, '') then
    return new;
  end if;

  v_homeowner := new.homeowner_id;

  if v_homeowner is null then
    return new;
  end if;

  -- Your Flutter UI currently sets status to 'in_progress' when a contractor accepts.
  -- Treat accepted/active/in_progress as an "accepted" event for notifications.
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
