-- create_group takes the poll schedule chosen in onboarding (design frame 30),
-- so the group is created with it in one call. All schedule arguments are
-- optional and default to the table defaults.

drop function public.create_group(text);

create function public.create_group(
  p_name               text,
  p_workdays           smallint[] default '{1,2,3,4,5}',
  p_poll_open_time     time default '10:30',
  p_menu_reminder_time time default '10:45',
  p_poll_close_time    time default '11:45'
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

  perform private.lock_user(v_uid);
  if (select count(*) from public.group_members where user_id = v_uid) >= 10 then
    raise exception 'group_limit_reached';
  end if;

  insert into public.groups (
    name, invite_code, created_by,
    workdays, poll_open_time, menu_reminder_time, poll_close_time
  )
  values (
    trim(p_name), private.new_invite_code(), v_uid,
    v_workdays, p_poll_open_time, p_menu_reminder_time, p_poll_close_time
  )
  returning * into v_group;

  insert into public.group_members (group_id, user_id, role)
  values (v_group.id, v_uid, 'admin');

  return v_group;
end;
$$;

revoke execute on function public.create_group(text, smallint[], time, time, time)
  from public, anon;
grant execute on function public.create_group(text, smallint[], time, time, time)
  to authenticated;
