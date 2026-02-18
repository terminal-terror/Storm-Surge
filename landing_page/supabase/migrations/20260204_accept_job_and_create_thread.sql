create or replace function public.accept_job_and_create_thread(p_job_id uuid)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_me uuid;
  v_client uuid;
  v_convo_id uuid;
begin
  v_me := auth.uid();
  if v_me is null then
    raise exception 'Not authenticated';
  end if;

  update public.repair_requests
  set contractor_id = v_me,
      status = 'in_progress'
  where id = p_job_id
    and contractor_id is null
    and status = 'open'
  returning homeowner_id into v_client;

  if v_client is null then
    raise exception 'Job unavailable';
  end if;

  insert into public.conversations (job_id, client_id, contractor_id)
  values (p_job_id, v_client, v_me)
  returning id into v_convo_id;

  return v_convo_id;
end;
$$;
