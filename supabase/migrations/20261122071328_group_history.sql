-- =============================================================================
-- History (F-80): a group's past days, newest first, one row per closed poll.
--
-- The app pages with p_before (exclusive): pass the oldest poll_date it has.
-- Details of one day (shortlist, scores, menu) are read directly; members can
-- read those tables.
-- =============================================================================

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
  rating_downs     int
)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_uid uuid := private.require_group_member(p_group_id);
begin
  return query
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
    r.downs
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
  order by p.poll_date desc
  limit least(greatest(coalesce(p_limit, 40), 1), 100);
end;
$$;

revoke execute on function public.group_history(uuid, date, int) from public, anon;
grant execute on function public.group_history(uuid, date, int) to authenticated;
