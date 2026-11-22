-- =============================================================================
-- Post-lunch rating (F-81)
--
-- After an outside day each member can rate the place 👍 or 👎, or say they
-- didn't go. A 👎 can carry reasons and a short note; those are shown to the
-- group only as an anonymous summary, so they live in a private table.
-- Ratings feed the tie-break and the favourites (avg of lunch_ratings), which
-- is why "didn't go" is not a rating row.
--
-- A push at the group's rating_prompt_time (13:30 by default) asks members
-- who haven't answered yet (profiles.notify_rating).
-- =============================================================================

-- -----------------------------------------------------------------------------
-- Ratings are written only through rate_lunch
-- -----------------------------------------------------------------------------
drop policy if exists "members rate decided lunches" on public.lunch_ratings;
drop policy if exists "members change own rating" on public.lunch_ratings;
drop policy if exists "members remove own rating" on public.lunch_ratings;
drop policy if exists "members can rate decided lunches" on public.lunch_ratings;
drop policy if exists "members can change own rating" on public.lunch_ratings;
drop policy if exists "members can remove own rating" on public.lunch_ratings;
revoke insert, update, delete on public.lunch_ratings from public, anon, authenticated;

-- "Didn't go", and the reasons/note of a 👎. Read only through
-- lunch_rating_summary, which never says who wrote what.
create table private.lunch_feedback (
  poll_id     bigint not null references public.polls (id) on delete cascade,
  user_id     uuid not null references public.profiles (id) on delete cascade,
  not_went    boolean not null default false,
  reasons     text[] not null default '{}'
              check (reasons <@ array['slow', 'taste', 'portion', 'price', 'crowded', 'clean']),
  note        text check (length(note) between 1 and 280),
  updated_at  timestamptz not null default now(),
  primary key (poll_id, user_id),
  check (not (not_went and (cardinality(reasons) > 0 or note is not null)))
);

create index lunch_feedback_user_id_idx on private.lunch_feedback (user_id);
alter table private.lunch_feedback enable row level security;
revoke all on private.lunch_feedback from public, anon, authenticated;

-- -----------------------------------------------------------------------------
-- Summary of one day's ratings
-- -----------------------------------------------------------------------------
-- { poll_id, rateable, prompt_at, place_id, place_name,
--   my_rating (1 | -1 | 0 = didn't go | null), ups, downs, going,
--   place_ups, place_downs (every rated visit to the place, this one included),
--   reasons { key: count }, notes [text] }
create function public.lunch_rating_summary(p_poll_id bigint)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_uid  uuid := (select auth.uid());
  v_poll record;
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

  return jsonb_build_object(
    'poll_id', v_poll.id,
    'rateable', v_poll.status = 'closed' and v_poll.outcome = 'outside'
                and v_poll.winner_place_id is not null,
    'prompt_at', (v_poll.poll_date + v_poll.rating_prompt_time) at time zone v_poll.timezone,
    'place_id', v_poll.winner_place_id,
    'place_name', v_poll.place_name,
    'my_rating', coalesce(
      (select r.rating::int from public.lunch_ratings r
       where r.poll_id = v_poll.id and r.user_id = v_uid),
      (select 0 from private.lunch_feedback f
       where f.poll_id = v_poll.id and f.user_id = v_uid and f.not_went)),
    'ups', (select count(*) from public.lunch_ratings r
            where r.poll_id = v_poll.id and r.rating = 1),
    'downs', (select count(*) from public.lunch_ratings r
              where r.poll_id = v_poll.id and r.rating = -1),
    'going', (select count(*) from public.step1_votes s
              where s.poll_id = v_poll.id and s.choice = 'outside'),
    'place_ups', (select count(*) from public.lunch_ratings r
                  join public.polls v on v.id = r.poll_id
                  where v.winner_place_id = v_poll.winner_place_id and r.rating = 1),
    'place_downs', (select count(*) from public.lunch_ratings r
                    join public.polls v on v.id = r.poll_id
                    where v.winner_place_id = v_poll.winner_place_id and r.rating = -1),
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
      where f.poll_id = v_poll.id and f.note is not null), '[]'::jsonb)
  );
end;
$$;

-- -----------------------------------------------------------------------------
-- Rate
-- -----------------------------------------------------------------------------
-- p_rating: 1 👍, -1 👎, 0 didn't go, null takes the answer back.
-- Reasons and note are kept only with a 👎. Returns lunch_rating_summary.
create function public.rate_lunch(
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
  if p_rating is not null and p_rating not in (-1, 0, 1) then
    raise exception 'invalid_rating';
  end if;
  if not coalesce(p_reasons, '{}') <@ array['slow', 'taste', 'portion', 'price', 'crowded', 'clean'] then
    raise exception 'invalid_reason';
  end if;
  if length(v_note) > 280 then
    raise exception 'note_too_long';
  end if;

  if p_rating in (1, -1) then
    insert into public.lunch_ratings (poll_id, user_id, rating)
    values (p_poll_id, v_uid, p_rating)
    on conflict (poll_id, user_id) do update
      set rating = excluded.rating, created_at = now();
  else
    delete from public.lunch_ratings where poll_id = p_poll_id and user_id = v_uid;
  end if;

  if p_rating = 0 or p_rating = -1 then
    insert into private.lunch_feedback (poll_id, user_id, not_went, reasons, note)
    values (
      p_poll_id, v_uid, p_rating = 0,
      case when p_rating = -1 then (select coalesce(array_agg(distinct r), '{}')
                                    from unnest(coalesce(p_reasons, '{}')) r)
           else '{}' end,
      case when p_rating = -1 then v_note end)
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

revoke execute on function public.lunch_rating_summary(bigint) from public, anon;
grant execute on function public.lunch_rating_summary(bigint) to authenticated;
revoke execute on function public.rate_lunch(bigint, int, text[], text) from public, anon;
grant execute on function public.rate_lunch(bigint, int, text[], text) to authenticated;

-- -----------------------------------------------------------------------------
-- Push: "How was <place>?" at the group's rating time
-- -----------------------------------------------------------------------------
alter table private.push_jobs drop constraint push_jobs_kind_check;
alter table private.push_jobs add constraint push_jobs_kind_check
  check (kind in ('poll_open', 'menu_reminder', 'vote_nudge', 'result', 'rating'));

create or replace function private.queue_push_jobs()
returns int
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_count int;
begin
  insert into private.push_jobs (poll_id, kind)
  select p.id, k.kind
  from public.polls p
  join public.groups g on g.id = p.group_id
  cross join lateral (
    select 'poll_open'::text as kind, p.opens_at as due_at, p.status = 'open' as ok
    union all
    select 'menu_reminder',
           (p.poll_date + g.menu_reminder_time) at time zone g.timezone,
           p.status = 'open'
             and not exists (select 1 from public.menus m
                             where m.group_id = p.group_id and m.menu_date = p.poll_date)
    union all
    select 'vote_nudge',
           p.closes_at - make_interval(mins => g.vote_nudge_minutes),
           p.status = 'open'
    union all
    select 'result', p.closed_at, p.status = 'closed'
    union all
    select 'rating',
           (p.poll_date + g.rating_prompt_time) at time zone g.timezone,
           p.status = 'closed' and p.outcome = 'outside' and p.winner_place_id is not null
  ) k
  where k.ok
    and k.due_at <= now()
    and k.due_at > now() - interval '15 minutes'
  on conflict (poll_id, kind) do nothing;

  get diagnostics v_count = row_count;
  return v_count;
end;
$$;

create or replace function public.claim_push_jobs()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_ids     bigint[];
  v_result  jsonb;
begin
  update private.push_jobs
  set sent_at = now()
  where sent_at is null and created_at < now() - interval '30 minutes';

  with claimed as (
    update private.push_jobs j
    set claimed_at = now()
    where j.id in (
      select id from private.push_jobs
      where sent_at is null
        and (claimed_at is null or claimed_at < now() - interval '5 minutes')
      order by id
      for update skip locked
    )
    returning j.id
  )
  select array_agg(id) into v_ids from claimed;

  select coalesce(jsonb_agg(jsonb_build_object(
    'id', j.id,
    'kind', j.kind,
    'poll_id', p.id,
    'group_id', g.id,
    'group_name', g.name,
    'outcome', p.outcome,
    'place_name', pl.name,
    'walk_minutes', pl.walk_minutes,
    'going', (select count(*) from public.step1_votes v
              where v.poll_id = p.id and v.choice = p.outcome),
    'closes_local', to_char(p.closes_at at time zone g.timezone, 'HH24:MI'),
    'nudge_minutes', g.vote_nudge_minutes,
    'recipients', coalesce((
      select jsonb_agg(jsonb_build_object(
        'token', t.token, 'platform', t.platform, 'locale', pr.locale))
      from public.group_members gm
      join public.profiles pr on pr.id = gm.user_id
      join public.device_tokens t on t.user_id = gm.user_id
      where gm.group_id = g.id
        and case j.kind
              when 'poll_open'     then pr.notify_poll_open
              when 'menu_reminder' then pr.notify_menu_reminder
              when 'vote_nudge'    then pr.notify_vote_nudge
              when 'result'        then pr.notify_result
              when 'rating'        then pr.notify_rating
            end
        and not exists (select 1 from public.absences a
                        where a.group_id = g.id and a.user_id = gm.user_id
                          and a.absent_on = p.poll_date)
        and (j.kind <> 'vote_nudge' or not exists (
              select 1 from public.step1_votes v
              where v.poll_id = p.id and v.user_id = gm.user_id))
        and (j.kind <> 'rating' or not (
              exists (select 1 from public.lunch_ratings r
                      where r.poll_id = p.id and r.user_id = gm.user_id)
              or exists (select 1 from private.lunch_feedback f
                         where f.poll_id = p.id and f.user_id = gm.user_id)))
    ), '[]'::jsonb)
  ) order by j.id), '[]'::jsonb)
  into v_result
  from private.push_jobs j
  join public.polls p on p.id = j.poll_id
  join public.groups g on g.id = p.group_id
  left join public.places pl on pl.id = p.winner_place_id
  where j.id = any (coalesce(v_ids, '{}'));

  return v_result;
end;
$$;

revoke execute on function private.queue_push_jobs() from public, anon, authenticated;
revoke execute on function public.claim_push_jobs() from public, anon, authenticated;
grant execute on function public.claim_push_jobs() to service_role;
