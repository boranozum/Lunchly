-- =============================================================================
-- History (F-80): holiday rows.
--
-- group_history now also returns the group's workdays that had no poll because
-- of a holiday: an imported public holiday the group didn't un-skip
-- (skip_kind 'holiday'), or a day the group marked as closed (skip_kind
-- 'closed', named by the override's note). They're mixed into the same
-- newest-first list and paged with the same p_before / p_limit, so a page can
-- hold both kinds of row. Skip rows have no poll_id.
--
-- Only days from the group's start (its creation or first poll, whichever is
-- earlier) up to today in the group's timezone, on its current workdays, and
-- only when no poll exists for that date.
-- =============================================================================

-- The return type changes, so the function is replaced, not altered.
drop function public.group_history(uuid, date, int);

create function public.group_history(
  p_group_id uuid,
  p_before   date default null,
  p_limit    int default 40
)
returns table (
  poll_id          bigint,
  poll_date        date,
  outcome          text,
  close_reason     text,
  tie_break        text,
  is_bad_weather   boolean,
  weather          jsonb,
  winner_place_id  bigint,
  winner_name      text,
  cafeteria_votes  int,
  outside_votes    int,
  is_fallback      boolean,
  my_super_won     boolean,
  rating_ups       int,
  rating_downs     int,
  skip_kind        text,   -- null for a poll; 'holiday' or 'closed'
  skip_name_tr     text,
  skip_name_en     text
)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_uid      uuid := private.require_group_member(p_group_id);
  v_today    date;
  v_from     date;
  v_workdays smallint[];
begin
  select (now() at time zone g.timezone)::date,
         least(
           (g.created_at at time zone g.timezone)::date,
           (select min(p.poll_date) from public.polls p where p.group_id = g.id)
         ),
         g.workdays
  into v_today, v_from, v_workdays
  from public.groups g
  where g.id = p_group_id;

  return query
  select x.*
  from (
    select
      p.id,
      p.poll_date,
      p.outcome,
      p.close_reason,
      p.tie_break,
      p.is_bad_weather,
      p.weather,
      p.winner_place_id,
      pl.name,
      v.caf,
      v.out,
      -- Outside won Step 1 but nothing was left to pick (F-13).
      p.outcome = 'cafeteria' and (v.out > v.caf or (v.out = v.caf and v.out > 0 and not p.is_bad_weather)),
      exists (
        select 1 from public.approvals a
        where a.poll_id = p.id and a.place_id = p.winner_place_id
          and a.user_id = v_uid and a.is_super
      ),
      r.ups,
      r.downs,
      null::text,
      null::text,
      null::text
    from public.polls p
    left join public.places pl on pl.id = p.winner_place_id
    cross join lateral (
      select
        (count(*) filter (where s.choice = 'cafeteria'))::int as caf,
        (count(*) filter (where s.choice = 'outside'))::int as out
      from public.step1_votes s
      where s.poll_id = p.id
    ) v
    cross join lateral (
      select
        (count(*) filter (where lr.rating = 1))::int as ups,
        (count(*) filter (where lr.rating = -1))::int as downs
      from public.lunch_ratings lr
      where lr.poll_id = p.id
    ) r
    where p.group_id = p_group_id
      and p.status = 'closed'
      and (p_before is null or p.poll_date < p_before)

    union all

    -- Same rule as private.is_skip_day: an override wins, else any imported
    -- holiday skips the day.
    select
      null::bigint,
      d.day,
      null::text,
      null::text,
      null::text,
      false,
      null::jsonb,
      null::bigint,
      null::text,
      0,
      0,
      false,
      false,
      0,
      0,
      case when h.holiday_date is not null then 'holiday' else 'closed' end,
      coalesce(h.name_tr, o.note),
      coalesce(h.name_en, o.note)
    from (
      select hd.holiday_date as day from public.holidays hd
      union
      select od.holiday_date from public.group_holiday_overrides od
      where od.group_id = p_group_id and od.is_skipped
    ) d
    left join public.holidays h on h.holiday_date = d.day
    left join public.group_holiday_overrides o
      on o.group_id = p_group_id and o.holiday_date = d.day
    where d.day between v_from and v_today
      and (p_before is null or d.day < p_before)
      and coalesce(o.is_skipped, true)
      and extract(isodow from d.day)::smallint = any (v_workdays)
      and not exists (
        select 1 from public.polls p2
        where p2.group_id = p_group_id and p2.poll_date = d.day
      )
  ) x
  order by x.poll_date desc
  limit least(greatest(coalesce(p_limit, 40), 1), 100);
end;
$$;

revoke execute on function public.group_history(uuid, date, int) from public, anon;
grant execute on function public.group_history(uuid, date, int) to authenticated;
