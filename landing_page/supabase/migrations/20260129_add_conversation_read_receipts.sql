-- Adds per-participant read timestamps to conversations so the UI can highlight unread threads.

alter table public.conversations
  add column if not exists client_last_read_at timestamptz,
  add column if not exists contractor_last_read_at timestamptz;

-- Optional: backfill existing conversations as "read at creation" for both participants.
-- (You can comment this out if you prefer everything to show as unread until opened.)
update public.conversations
set
  client_last_read_at = coalesce(client_last_read_at, created_at),
  contractor_last_read_at = coalesce(contractor_last_read_at, created_at);

-- Ensure participants can update their own read timestamp.
do $$
begin
  if not exists (
    select 1
    from pg_policies
    where schemaname = 'public'
      and tablename = 'conversations'
      and policyname = 'conversations_update_read_receipts'
  ) then
    create policy conversations_update_read_receipts
      on public.conversations
      for update
      using (auth.uid() = client_id or auth.uid() = contractor_id)
      with check (auth.uid() = client_id or auth.uid() = contractor_id);
  end if;
end $$;
