-- Step 2 tie-break: a super-like now breaks a tie before the random draw, and
-- the closed poll records which rule decided it so the result screen can say.
--
-- Order: score -> least recently visited -> higher average rating ->
-- has a super-like -> random.

alter table public.polls
  add column tie_break text
    check (tie_break in ('last_visit', 'rating', 'super_like', 'random')),
  add constraint polls_tie_break_needs_winner
    check (tie_break is null or winner_place_id is not null);

comment on column public.polls.tie_break is
  'Which rule picked the Step 2 winner over a place with the same score; null when no tie.';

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
        select avg(r.rating) as avg_rating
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
