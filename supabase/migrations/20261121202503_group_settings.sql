-- =============================================================================
-- Group settings (design board 68/71): admins edit the group's name, office
-- location and poll schedule in one call, validated like create_group.
--
-- Polls store their own opens_at / closes_at, so a poll that has already
-- opened today keeps its times; the new schedule applies from the next poll
-- the schedule job opens.
--
-- Error codes: not_an_admin (from require_group_member, also for non-members),
-- invalid_group_name, invalid_schedule, invalid_location.
-- =============================================================================

create function public.update_group_settings(
  p_group_id           uuid,
  p_name               text,
  p_workdays           smallint[],
  p_poll_open_time     time,
  p_menu_reminder_time time,
  p_poll_close_time    time,
  p_office_lat         double precision default null,
  p_office_lng         double precision default null
)
returns public.groups
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_name      text := trim(p_name);
  v_workdays  smallint[];
  v_group     public.groups;
begin
  perform private.require_group_member(p_group_id, true);

  if v_name is null or char_length(v_name) not between 1 and 60 then
    raise exception 'invalid_group_name';
  end if;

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

  update public.groups
  set name               = v_name,
      workdays           = v_workdays,
      poll_open_time     = p_poll_open_time,
      menu_reminder_time = p_menu_reminder_time,
      poll_close_time    = p_poll_close_time,
      office_lat         = p_office_lat,
      office_lng         = p_office_lng
  where id = p_group_id
  returning * into v_group;

  return v_group;
end;
$$;

revoke execute on function public.update_group_settings(
  uuid, text, smallint[], time, time, time, double precision, double precision
) from public, anon;
grant execute on function public.update_group_settings(
  uuid, text, smallint[], time, time, time, double precision, double precision
) to authenticated;
