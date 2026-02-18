-- Creates conversations + messages tables used by the Flutter Messages UI.
-- This migration is safe to run multiple times.

-- Supabase usually has pgcrypto enabled; keep it here for local/dev.
create extension if not exists pgcrypto;

-- =====================
-- Conversations (threads)
-- =====================
create table if not exists public.conversations (
  id uuid primary key default gen_random_uuid(),

  -- job this conversation is about
  job_id uuid not null references public.repair_requests (id) on delete cascade,

  -- participants
  client_id uuid not null references public.profiles (id) on delete cascade,
  contractor_id uuid not null references public.profiles (id) on delete cascade,

  created_at timestamptz not null default now(),

  -- per-participant read receipts (used by the inbox UI)
  client_last_read_at timestamptz null,
  contractor_last_read_at timestamptz null
);

create index if not exists conversations_job_id_idx
  on public.conversations (job_id);

create index if not exists conversations_client_id_idx
  on public.conversations (client_id);

create index if not exists conversations_contractor_id_idx
  on public.conversations (contractor_id);

-- Prevent duplicate threads for the same job + pair (optional but helpful)
do $$
begin
  if not exists (
    select 1
    from pg_indexes
    where schemaname = 'public'
      and indexname = 'conversations_unique_job_pair_idx'
  ) then
    create unique index conversations_unique_job_pair_idx
      on public.conversations (job_id, client_id, contractor_id);
  end if;
end $$;

-- =================
-- Messages (events)
-- =================
create table if not exists public.messages (
  id uuid primary key default gen_random_uuid(),
  conversation_id uuid not null references public.conversations (id) on delete cascade,

  -- sender_id is joined in Flutter via:
  -- profiles!messages_sender_profile_fkey(...)
  sender_id uuid not null,

  message_type text not null default 'text', -- 'text' | 'image'
  body text not null default '',
  image_url text null,

  created_at timestamptz not null default now(),

  constraint messages_sender_profile_fkey
    foreign key (sender_id)
    references public.profiles (id)
    on delete cascade
);

create index if not exists messages_conversation_created_at_idx
  on public.messages (conversation_id, created_at);

create index if not exists messages_sender_id_idx
  on public.messages (sender_id);

-- =========================
-- Row Level Security (RLS)
-- =========================
alter table public.conversations enable row level security;
alter table public.messages enable row level security;

-- Conversations: participants can read
do $$
begin
  if not exists (
    select 1 from pg_policies
    where schemaname = 'public'
      and tablename = 'conversations'
      and policyname = 'conversations_select_participants'
  ) then
    create policy conversations_select_participants
      on public.conversations
      for select
      to authenticated
      using (auth.uid() = client_id or auth.uid() = contractor_id);
  end if;
end $$;

-- Conversations: participants can insert (thread creation)
do $$
begin
  if not exists (
    select 1 from pg_policies
    where schemaname = 'public'
      and tablename = 'conversations'
      and policyname = 'conversations_insert_participants'
  ) then
    create policy conversations_insert_participants
      on public.conversations
      for insert
      to authenticated
      with check (auth.uid() = client_id or auth.uid() = contractor_id);
  end if;
end $$;

-- Conversations: participants can update (used for read receipts)
do $$
begin
  if not exists (
    select 1 from pg_policies
    where schemaname = 'public'
      and tablename = 'conversations'
      and policyname = 'conversations_update_participants'
  ) then
    create policy conversations_update_participants
      on public.conversations
      for update
      to authenticated
      using (auth.uid() = client_id or auth.uid() = contractor_id)
      with check (auth.uid() = client_id or auth.uid() = contractor_id);
  end if;
end $$;

-- Messages: participants can read messages in their conversations
do $$
begin
  if not exists (
    select 1 from pg_policies
    where schemaname = 'public'
      and tablename = 'messages'
      and policyname = 'messages_select_participants'
  ) then
    create policy messages_select_participants
      on public.messages
      for select
      to authenticated
      using (
        exists (
          select 1
          from public.conversations c
          where c.id = messages.conversation_id
            and (auth.uid() = c.client_id or auth.uid() = c.contractor_id)
        )
      );
  end if;
end $$;

-- Messages: participants can send messages (sender must be current user)
do $$
begin
  if not exists (
    select 1 from pg_policies
    where schemaname = 'public'
      and tablename = 'messages'
      and policyname = 'messages_insert_participants'
  ) then
    create policy messages_insert_participants
      on public.messages
      for insert
      to authenticated
      with check (
        sender_id = auth.uid()
        and exists (
          select 1
          from public.conversations c
          where c.id = messages.conversation_id
            and (auth.uid() = c.client_id or auth.uid() = c.contractor_id)
        )
      );
  end if;
end $$;

-- Optional: lock down updates/deletes for messages (not needed by app).
-- If you want edits, add explicit policies.
