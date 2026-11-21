-- create_group also takes the office location chosen in onboarding (design
-- frame 29, F-90). The app requires it; the RPC keeps it optional so a
-- group can be created without one. Latitude and longitude come together or
-- not at all.

drop function public.create_group(text, smallint[], time, time, time);

create function public.create_group(
  p_name               text,
  p_workdays           smallint[] default '{1,2,3,4,5}',
  p_poll_open_time     time default '10:30',
  p_menu_reminder_time time default '10:45',
  p_poll_close_time    time default '11:45',
  p_office_lat         double precision default null,
  p_office_lng         double precision default null
)
returns public.groups
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid       uuid := private.require_profile();
  v_workdays  smallint[];
  v_group     public.groups;
begin
  -- Sorted, without duplicates; at least one ISO weekday (1 = Monday).
  select coalesce(array_agg(distinct d order by d), '{}')
  into v_workdays
  from unnest(p_workdays) as d;

  if cardinality(v_workdays) = 0
     or not v_workdays <@ '{1,2,3,4,5,6,7}'::smallint[]
     or p_poll_open_time is null
     or p_menu_reminder_time is null
     or p_poll_close_time is null
     or not (p_poll_open_time <= p_menu_reminder_time
             and p_menu_reminder_time < p_poll_close_time) then
    raise exception 'invalid_schedule';
  end if;

  if (p_office_lat is null) <> (p_office_lng is null)
     or p_office_lat not between -90 and 90
     -- NaN sorts above every number in Postgres, so it fails these too.
     or p_office_lng not between -180 and 180 then
    raise exception 'invalid_location';
  end if;

  perform private.lock_user(v_uid);
  if (select count(*) from public.group_members where user_id = v_uid) >= 10 then
    raise exception 'group_limit_reached';
  end if;

  insert into public.groups (
    name, invite_code, created_by,
    workdays, poll_open_time, menu_reminder_time, poll_close_time,
    office_lat, office_lng
  )
  values (
    trim(p_name), private.new_invite_code(), v_uid,
    v_workdays, p_poll_open_time, p_menu_reminder_time, p_poll_close_time,
    p_office_lat, p_office_lng
  )
  returning * into v_group;

  insert into public.group_members (group_id, user_id, role)
  values (v_group.id, v_uid, 'admin');

  return v_group;
end;
$$;

revoke execute on function public.create_group(
  text, smallint[], time, time, time, double precision, double precision
) from public, anon;
grant execute on function public.create_group(
  text, smallint[], time, time, time, double precision, double precision
) to authenticated;
