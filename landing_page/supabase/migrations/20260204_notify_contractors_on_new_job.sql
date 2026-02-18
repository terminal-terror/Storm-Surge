create extension if not exists postgis;

create or replace function public.notify_contractors_on_new_job()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_job_geo geography;
  v_default_radius_miles numeric := 25;
begin
  if lower(coalesce(new.status, '')) <> 'open' then
    return new;
  end if;

  if new.latitude is null or new.longitude is null then
    return new;
  end if;

  v_job_geo := ST_SetSRID(ST_MakePoint(new.longitude, new.latitude), 4326)::geography;

  insert into public.notifications (user_id, type, title, body, data)
  select
    cp.contractor_id,
    'job_available',
    'New job near you',
    coalesce(new.title, 'A new job request was posted.'),
    jsonb_build_object('job_id', new.id)
  from public.contractor_profiles cp
  join public.profiles p on p.id = cp.contractor_id
  where lower(p.role) = 'contractor'
    and cp.lat is not null
    and cp.lng is not null
    and ST_DWithin(
      ST_SetSRID(ST_MakePoint(cp.lng, cp.lat), 4326)::geography,
      v_job_geo,
      (coalesce(cp.service_radius_miles, v_default_radius_miles) * 1609.344)
    );

  return new;
end;
$$;

drop trigger if exists trg_notify_contractors_on_new_job on public.repair_requests;
create trigger trg_notify_contractors_on_new_job
after insert on public.repair_requests
for each row execute function public.notify_contractors_on_new_job();
