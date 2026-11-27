-- =============================================================================
-- Post-lunch rating: 1–5 stars instead of 👍/👎 (F-81, tester feedback)
--
-- lunch_ratings.stars (1–5) replaces lunch_ratings.rating. Existing ratings
-- convert 👍 → 5 and 👎 → 1, which is linear, so the tie-break and favourites
-- order are unchanged on the day of the switch.
--
-- Shipped builds (≤ 6) keep working until min_build passes them:
--   - lunch_ratings.rating stays as a generated column (4–5★ → 1, 1–2★ → -1,
--     3★ → 0), because those builds read it for the open-poll tie-break
--     preview and the place stats.
--   - rate_lunch(±1 / 0 / null) still works and stores 5★ / 1★.
--   - lunch_rating_summary and group_history keep ups/downs (4–5★ / 1–2★)
--     and my_rating next to the new star fields.
-- New builds call rate_lunch_stars and read the star fields.
--
-- Reasons and a note now go with 1–3★ (they went with 👎 before).
-- =============================================================================

-- -----------------------------------------------------------------------------
-- Column
-- -----------------------------------------------------------------------------
alter table public.lunch_ratings add column stars smallint;
update public.lunch_ratings set stars = case rating when 1 then 5 else 1 end;
alter table public.lunch_ratings
  alter column stars set not null,
  add constraint lunch_ratings_stars_check check (stars between 1 and 5);

alter table public.lunch_ratings drop column rating;
alter table public.lunch_ratings
  add column rating smallint generated always as (
    case when stars >= 4 then 1 when stars <= 2 then -1 else 0 end
  ) stored;

comment on column public.lunch_ratings.stars is 'Post-lunch rating, 1–5 stars.';
comment on column public.lunch_ratings.rating is
  'Legacy 👍/👎 view of stars for builds ≤ 6 (1 = 4–5★, -1 = 1–2★, 0 = 3★). Drop once min_build > 6.';

-- -----------------------------------------------------------------------------
-- Summary of one day's ratings
-- -----------------------------------------------------------------------------
-- { poll_id, rateable, prompt_at, place_id, place_name, going,
--   my_stars (1–5 | 0 = didn't go | null),
--   stars_count, stars_avg, stars_dist [n1★, n2★, n3★, n4★, n5★],
--   place_count, place_avg (every rated visit to the place, this one included),
--   reasons { key: count }, notes [text],
--   legacy for builds ≤ 6: my_rating (1 | -1 | 0 | null), ups, downs,
--   place_ups, place_downs }
create or replace function public.lunch_rating_summary(p_poll_id bigint)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_uid   uuid := (select auth.uid());
  v_poll  record;
  v_mine  int;
  v_day   record;
  v_place record;
begin
  select p.id, p.group_id, p.status, p.outcome, p.winner_place_id, p.poll_date,
         g.timezone, g.rating_prompt_time, pl.name as place_name
  into v_poll
  from public.polls p
  join public.groups g on g.id = p.group_id
  left join public.places pl on pl.id = p.winner_place_id
  where p.id = p_poll_id
    and p.group_id in (select private.my_group_ids());
  if not found then
    raise exception 'poll_not_found';
  end if;

  v_mine := coalesce(
    (select r.stars::int from public.lunch_ratings r
     where r.poll_id = v_poll.id and r.user_id = v_uid),
    (select 0 from private.lunch_feedback f
     where f.poll_id = v_poll.id and f.user_id = v_uid and f.not_went));

  select count(*)::int as n,
         round(avg(r.stars), 2) as avg,
         jsonb_build_array(
           count(*) filter (where r.stars = 1), count(*) filter (where r.stars = 2),
           count(*) filter (where r.stars = 3), count(*) filter (where r.stars = 4),
           count(*) filter (where r.stars = 5)) as dist,
         count(*) filter (where r.stars >= 4) as ups,
         count(*) filter (where r.stars <= 2) as downs
  into v_day
  from public.lunch_ratings r
  where r.poll_id = v_poll.id;

  select count(*)::int as n,
         round(avg(r.stars), 2) as avg,
         count(*) filter (where r.stars >= 4) as ups,
         count(*) filter (where r.stars <= 2) as downs
  into v_place
  from public.lunch_ratings r
  join public.polls v on v.id = r.poll_id
  where v.winner_place_id = v_poll.winner_place_id;

  return jsonb_build_object(
    'poll_id', v_poll.id,
    'rateable', v_poll.status = 'closed' and v_poll.outcome = 'outside'
                and v_poll.winner_place_id is not null,
    'prompt_at', (v_poll.poll_date + v_poll.rating_prompt_time) at time zone v_poll.timezone,
    'place_id', v_poll.winner_place_id,
    'place_name', v_poll.place_name,
    'going', (select count(*) from public.step1_votes s
              where s.poll_id = v_poll.id and s.choice = 'outside'),
    'my_stars', v_mine,
    'stars_count', v_day.n,
    'stars_avg', v_day.avg,
    'stars_dist', v_day.dist,
    'place_count', v_place.n,
    'place_avg', v_place.avg,
    'reasons', coalesce((
      select jsonb_object_agg(x.reason, x.n)
      from (select u.reason, count(*) as n
            from private.lunch_feedback f
            cross join lateral unnest(f.reasons) as u(reason)
            where f.poll_id = v_poll.id
            group by u.reason) x), '{}'::jsonb),
    'notes', coalesce((
      select jsonb_agg(f.note order by f.updated_at)
      from private.lunch_feedback f
      where f.poll_id = v_poll.id and f.note is not null), '[]'::jsonb),
    -- Legacy (builds ≤ 6)
    'my_rating', case when v_mine = 0 then 0
                      when v_mine >= 3 then 1
                      when v_mine >= 1 then -1 end,
    'ups', v_day.ups,
    'downs', v_day.downs,
    'place_ups', v_place.ups,
    'place_downs', v_place.downs
  );
end;
$$;

-- -----------------------------------------------------------------------------
-- Rate
-- -----------------------------------------------------------------------------
-- p_stars: 1–5, 0 didn't go, null takes the answer back.
-- Reasons and note are kept only with 1–3★. Returns lunch_rating_summary.
create function public.rate_lunch_stars(
  p_poll_id bigint,
  p_stars   int,
  p_reasons text[] default '{}',
  p_note    text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid  uuid := (select auth.uid());
  v_poll record;
  v_note text := nullif(btrim(coalesce(p_note, '')), '');
begin
  select p.id, p.status, p.outcome, p.winner_place_id
  into v_poll
  from public.polls p
  where p.id = p_poll_id
    and p.group_id in (select private.my_group_ids());
  if not found then
    raise exception 'poll_not_found';
  end if;
  if v_poll.status <> 'closed' or v_poll.outcome <> 'outside' or v_poll.winner_place_id is null then
    raise exception 'poll_not_rateable';
  end if;
  if p_stars is not null and p_stars not between 0 and 5 then
    raise exception 'invalid_rating';
  end if;
  if not coalesce(p_reasons, '{}') <@ array['slow', 'taste', 'portion', 'price', 'crowded', 'clean'] then
    raise exception 'invalid_reason';
  end if;
  if length(v_note) > 280 then
    raise exception 'note_too_long';
  end if;

  if p_stars between 1 and 5 then
    insert into public.lunch_ratings (poll_id, user_id, stars)
    values (p_poll_id, v_uid, p_stars)
    on conflict (poll_id, user_id) do update
      set stars = excluded.stars, created_at = now();
  else
    delete from public.lunch_ratings where poll_id = p_poll_id and user_id = v_uid;
  end if;

  if p_stars between 0 and 3 then
    insert into private.lunch_feedback (poll_id, user_id, not_went, reasons, note)
    values (
      p_poll_id, v_uid, p_stars = 0,
      case when p_stars > 0 then (select coalesce(array_agg(distinct r), '{}')
                                  from unnest(coalesce(p_reasons, '{}')) r)
           else '{}' end,
      case when p_stars > 0 then v_note end)
    on conflict (poll_id, user_id) do update
      set not_went = excluded.not_went,
          reasons = excluded.reasons,
          note = excluded.note,
          updated_at = now();
  else
    delete from private.lunch_feedback where poll_id = p_poll_id and user_id = v_uid;
  end if;

  return public.lunch_rating_summary(p_poll_id);
end;
$$;

revoke execute on function public.rate_lunch_stars(bigint, int, text[], text) from public, anon;
grant execute on function public.rate_lunch_stars(bigint, int, text[], text) to authenticated;

-- Legacy (builds ≤ 6): 1 👍 → 5★, -1 👎 → 1★, 0 didn't go, null takes back.
create or replace function public.rate_lunch(
  p_poll_id bigint,
  p_rating  int,
  p_reasons text[] default '{}',
  p_note    text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
begin
  if p_rating is not null and p_rating not in (-1, 0, 1) then
    raise exception 'invalid_rating';
  end if;
  return public.rate_lunch_stars(
    p_poll_id,
    case p_rating when 1 then 5 when -1 then 1 else p_rating end,
    case when p_rating = -1 then p_reasons else '{}' end,
    case when p_rating = -1 then p_note end);
end;
$$;

-- -----------------------------------------------------------------------------
-- Step 2 close: the rating tie-break uses the average stars
-- -----------------------------------------------------------------------------
create or replace function private.close_poll(p_poll_id bigint, p_reason text, p_closed_by uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_poll       public.polls;
  v_caf        int;
  v_out        int;
  v_outcome    text;
  v_winner     bigint;
  v_tie_break  text;
  v_row        record;
  v_first      record;
begin
  select * into v_poll from public.polls where id = p_poll_id for update;
  if not found or v_poll.status <> 'open' then
    return;
  end if;

  -- Step 1: majority; tie -> bad weather ? cafeteria : outside
  select
    count(*) filter (where choice = 'cafeteria'),
    count(*) filter (where choice = 'outside')
  into v_caf, v_out
  from public.step1_votes
  where poll_id = p_poll_id;

  if v_caf + v_out = 0 then
    v_outcome := 'no_decision';
  elsif v_caf > v_out then
    v_outcome := 'cafeteria';
  elsif v_out > v_caf then
    v_outcome := 'outside';
  elsif v_poll.is_bad_weather then
    v_outcome := 'cafeteria';
  else
    v_outcome := 'outside';
  end if;

  -- Step 2: approval score (super-like = 2). The top two rows tell whether a
  -- tie-break decided, and which one.
  if v_outcome = 'outside' then
    for v_row in
      select c.place_id, s.score, s.has_super, lv.last_visit, rt.avg_rating
      from public.poll_candidates c
      cross join lateral (
        select coalesce(sum(case when a.is_super then 2 else 1 end), 0) as score,
               coalesce(bool_or(a.is_super), false) as has_super
        from public.approvals a
        where a.poll_id = c.poll_id and a.place_id = c.place_id
      ) s
      cross join lateral (
        select max(p.poll_date) as last_visit
        from public.polls p
        where p.winner_place_id = c.place_id and p.status = 'closed'
      ) lv
      cross join lateral (
        select avg(r.stars) as avg_rating
        from public.lunch_ratings r
        join public.polls p on p.id = r.poll_id
        where p.winner_place_id = c.place_id
      ) rt
      where c.poll_id = p_poll_id and c.vetoed_at is null
      order by s.score desc,
               lv.last_visit asc nulls first,
               rt.avg_rating desc nulls last,
               s.has_super desc,
               random()
      limit 2
    loop
      if v_winner is null then
        v_winner := v_row.place_id;
        v_first := v_row;
      elsif v_row.score = v_first.score then
        v_tie_break := case
          when v_row.last_visit is distinct from v_first.last_visit then 'last_visit'
          when v_row.avg_rating is distinct from v_first.avg_rating then 'rating'
          when v_row.has_super <> v_first.has_super then 'super_like'
          else 'random'
        end;
      end if;
    end loop;

    -- Outside won but nothing left to pick -> fall back to cafeteria
    if v_winner is null then
      v_outcome := 'cafeteria';
    end if;
  end if;

  update public.polls
  set status          = 'closed',
      outcome         = v_outcome,
      winner_place_id = v_winner,
      tie_break       = v_tie_break,
      closed_at       = now(),
      closed_by       = p_closed_by,
      close_reason    = p_reason
  where id = p_poll_id;
end;
$$;

-- -----------------------------------------------------------------------------
-- Shortlist pool: favourites score from the average stars (0–1)
-- -----------------------------------------------------------------------------
create or replace function private.shortlist_pool(p_poll_id bigint)
returns table (place_id bigint, last_visit date, fav_score numeric)
language sql
stable
security definer
set search_path = ''
as $$
  with poll as (
    select p.id, p.group_id, p.poll_date, p.is_bad_weather,
           g.bad_weather_max_walk_minutes as max_walk_bad,
           g.max_drive_minutes as max_drive
    from public.polls p
    join public.groups g on g.id = p.group_id
    where p.id = p_poll_id
  )
  select pl.id,
         (select max(v.poll_date) from public.polls v
          where v.winner_place_id = pl.id and v.status = 'closed' and v.id <> poll.id),
         coalesce(
           -- average post-lunch stars after visits here, 1★ = 0 … 5★ = 1
           (select avg((r.stars - 1) / 4.0)
            from public.lunch_ratings r
            join public.polls v on v.id = r.poll_id
            where v.winner_place_id = pl.id),
           -- share of Step 2 voters who approved it when it was on the list
           (select sum(x.approved)::numeric / nullif(sum(x.voters), 0)
            from (
              select (select count(*) from public.approvals a
                      where a.poll_id = c.poll_id and a.place_id = c.place_id) as approved,
                     (select count(distinct a.user_id) from public.approvals a
                      where a.poll_id = c.poll_id) as voters
              from public.poll_candidates c
              join public.polls v on v.id = c.poll_id
              where c.place_id = pl.id
                and c.vetoed_at is null
                and v.status = 'closed'
                and v.outcome <> 'no_decision'
            ) x)
         )
  from poll
  join public.places pl on pl.group_id = poll.group_id
  where not pl.is_archived
    and case pl.travel_mode
          when 'walk' then
            not poll.is_bad_weather
            or pl.walk_minutes is null
            or pl.walk_minutes <= poll.max_walk_bad
          when 'drive' then
            pl.drive_minutes is null or pl.drive_minutes <= poll.max_drive
          else true
        end
    and not exists (
      select 1 from public.polls y
      where y.group_id = poll.group_id
        and y.poll_date = poll.poll_date - 1
        and y.winner_place_id = pl.id
    );
$$;

revoke execute on function private.shortlist_pool(bigint) from public, anon, authenticated;

-- -----------------------------------------------------------------------------
-- History: average stars per day (ups/downs kept for builds ≤ 6)
-- -----------------------------------------------------------------------------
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
  rating_ups       int,    -- legacy: 4–5★
  rating_downs     int,    -- legacy: 1–2★
  skip_kind        text,   -- null for a poll; 'holiday' or 'closed'
  skip_name_tr     text,
  skip_name_en     text,
  rating_count     int,
  rating_avg       numeric -- null when nobody rated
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
      null::text,
      r.n,
      r.avg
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
        (count(*) filter (where lr.stars >= 4))::int as ups,
        (count(*) filter (where lr.stars <= 2))::int as downs,
        count(*)::int as n,
        round(avg(lr.stars), 2) as avg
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
      coalesce(h.name_en, o.note),
      0,
      null::numeric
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
