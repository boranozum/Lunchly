-- =============================================================================
-- Group settings: holiday exceptions (F-93) and bad-weather thresholds (F-92)
--
-- set_holiday_override: admins open the poll on an imported public holiday
-- (is_skipped = false), add a day the office is closed (is_skipped = true),
-- or take an exception back (p_skipped = null). Only today or later.
--
-- update_weather_settings: the feels-like range outside of which a day is bad
-- weather, the rain that makes it bad, and the walking limit on such days.
-- The weather job reads them on its next run.
--
-- Error codes: not_an_admin, date_in_past, not_a_holiday, invalid_note,
-- invalid_weather_settings.
-- =============================================================================

create function public.set_holiday_override(
  p_group_id uuid,
  p_date     date,
  p_skipped  boolean,
  p_note     text default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_today date;
  v_note  text := nullif(btrim(coalesce(p_note, '')), '');
begin
  perform private.require_group_member(p_group_id, true);

  select (now() at time zone g.timezone)::date into v_today
  from public.groups g where g.id = p_group_id;
  if p_date is null or p_date < v_today then
    raise exception 'date_in_past';
  end if;

  if p_skipped is null then
    delete from public.group_holiday_overrides
    where group_id = p_group_id and holiday_date = p_date;
    return;
  end if;

  if not p_skipped and not exists (
    select 1 from public.holidays h where h.holiday_date = p_date
  ) then
    raise exception 'not_a_holiday';
  end if;
  if char_length(v_note) > 80 then
    raise exception 'invalid_note';
  end if;

  insert into public.group_holiday_overrides (group_id, holiday_date, is_skipped, note)
  values (p_group_id, p_date, p_skipped, case when p_skipped then v_note end)
  on conflict (group_id, holiday_date) do update
    set is_skipped = excluded.is_skipped,
        note = excluded.note;
end;
$$;

create function public.update_weather_settings(
  p_group_id        uuid,
  p_feels_like_min  numeric,
  p_feels_like_max  numeric,
  p_precip_mm_h     numeric,
  p_max_walk_bad    int
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform private.require_group_member(p_group_id, true);

  if p_feels_like_min is null or p_feels_like_max is null
     or p_precip_mm_h is null or p_max_walk_bad is null
     or p_feels_like_min not between -30 and 30
     or p_feels_like_max not between 15 and 50
     or p_feels_like_min >= p_feels_like_max
     or p_precip_mm_h not between 0.1 and 20
     or p_max_walk_bad not between 1 and 120 then
    raise exception 'invalid_weather_settings';
  end if;

  update public.groups
  set bad_weather_feels_like_min   = p_feels_like_min,
      bad_weather_feels_like_max   = p_feels_like_max,
      bad_weather_precip_mm_h      = p_precip_mm_h,
      bad_weather_max_walk_minutes = p_max_walk_bad
  where id = p_group_id;
end;
$$;

revoke execute on function public.set_holiday_override(uuid, date, boolean, text) from public, anon;
grant execute on function public.set_holiday_override(uuid, date, boolean, text) to authenticated;
revoke execute on function public.update_weather_settings(uuid, numeric, numeric, numeric, int) from public, anon;
grant execute on function public.update_weather_settings(uuid, numeric, numeric, numeric, int) to authenticated;
