-- Veto becomes a -2 score penalty instead of removing the place (F-24,
-- changed 2026-11-27 after TestFlight feedback #17/#18).
--
-- * Vetoes move to their own table, so several members can veto the same place
--   (-2 each). A vetoed place stays on the shortlist and keeps its approvals;
--   it can still be approved and super-liked, and it can win.
-- * Any place can be vetoed, including the only one: cannot_veto_last_place is
--   no longer raised.
-- * Score = approvals + 1 per super-like - 2 per veto. It can go below zero;
--   the highest score still wins.
-- * poll_candidates.vetoed_by / vetoed_at stay because builds <= 6 select them,
--   but nothing writes them any more. Past vetoes are copied into vetoes and
--   keep their columns (old builds' history stays as it was); on polls still
--   open the columns are cleared so the place comes back with its penalty.
--   Builds <= 6 don't see new vetoes; min_build goes up once the build that
--   shows them is live (docs/v1-features.md, F-24).

-- -----------------------------------------------------------------------------
-- 1. Table
-- -----------------------------------------------------------------------------
create table public.vetoes (
  id          bigint generated always as identity primary key,
  poll_id     bigint not null,
  place_id    bigint not null,
  -- null after account deletion: the penalty keeps counting, as the old
  -- vetoed_at did (see account_deletion.sql).
  user_id     uuid references public.profiles (id) on delete set null,
  created_at  timestamptz not null default now(),
  foreign key (poll_id, place_id)
    references public.poll_candidates (poll_id, place_id) on delete cascade,
  -- one veto per member per day (the weekly limit is checked in veto_place)
  unique (poll_id, user_id)
);

comment on table public.vetoes is
  'Step 2 vetoes: each row is -2 on the place''s score (F-24). Written only by veto_place.';

create index vetoes_poll_place_idx on public.vetoes (poll_id, place_id);
create index vetoes_user_id_idx on public.vetoes (user_id);

alter table public.vetoes enable row level security;
revoke all on public.vetoes from anon;
revoke insert, update, delete on public.vetoes from authenticated;

create policy "members read vetoes" on public.vetoes
  for select to authenticated
  using (poll_id in (select p.id from public.polls p where p.group_id in (select private.my_group_ids())));

alter publication supabase_realtime add table public.vetoes;

comment on column public.poll_candidates.vetoed_by is
  'Deprecated (builds <= 6): vetoes are in public.vetoes since 2026-11-27.';
comment on column public.poll_candidates.vetoed_at is
  'Deprecated (builds <= 6): vetoes are in public.vetoes since 2026-11-27.';

-- -----------------------------------------------------------------------------
-- 2. Existing vetoes
-- -----------------------------------------------------------------------------
insert into public.vetoes (poll_id, place_id, user_id, created_at)
select c.poll_id, c.place_id, c.vetoed_by, c.vetoed_at
from public.poll_candidates c
where c.vetoed_at is not null;

update public.poll_candidates c
set vetoed_by = null, vetoed_at = null
from public.polls p
where p.id = c.poll_id and p.status = 'open' and c.vetoed_at is not null;

-- -----------------------------------------------------------------------------
-- 3. veto_place: -2, stacks, any place
-- -----------------------------------------------------------------------------
create or replace function public.veto_place(p_poll_id bigint, p_place_id bigint)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_poll  public.polls := private.lock_member_open_poll(p_poll_id);
  v_uid   uuid := (select auth.uid());
begin
  perform private.lock_user(v_uid);

  if not exists (
    select 1 from public.poll_candidates
    where poll_id = p_poll_id and place_id = p_place_id
  ) then
    raise exception 'candidate_not_available';
  end if;

  if exists (
    select 1 from public.approvals
    where poll_id = p_poll_id and user_id = v_uid and is_super
  ) then
    raise exception 'super_like_used_today';
  end if;

  -- Today's veto counts too (one per day; the unique key backs this up).
  if exists (
    select 1
    from public.vetoes v
    join public.polls p on p.id = v.poll_id
    where v.user_id = v_uid
      and p.group_id = v_poll.group_id
      and date_trunc('week', p.poll_date) = date_trunc('week', v_poll.poll_date)
      and p.outcome is distinct from 'no_decision'
  ) then
    raise exception 'veto_used_this_week';
  end if;

  insert into public.vetoes (poll_id, place_id, user_id)
  values (p_poll_id, p_place_id, v_uid);
end;
$$;

-- -----------------------------------------------------------------------------
-- 4. set_super_like: "vetoed today" now reads vetoes; a vetoed place can be
--    super-liked
-- -----------------------------------------------------------------------------
create or replace function public.set_super_like(p_poll_id bigint, p_place_id bigint)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_poll  public.polls := private.lock_member_open_poll(p_poll_id);
  v_uid   uuid := (select auth.uid());
begin
  perform private.lock_user(v_uid);

  if p_place_id is null then
    update public.approvals set is_super = false
    where poll_id = p_poll_id and user_id = v_uid and is_super;
    return;
  end if;

  if not exists (
    select 1 from public.poll_candidates
    where poll_id = p_poll_id and place_id = p_place_id
  ) then
    raise exception 'candidate_not_available';
  end if;

  if exists (
    select 1 from public.vetoes
    where poll_id = p_poll_id and user_id = v_uid
  ) then
    raise exception 'veto_used_today';
  end if;

  if exists (
    select 1
    from public.approvals a
    join public.polls p on p.id = a.poll_id
    where a.user_id = v_uid
      and a.is_super
      and p.group_id = v_poll.group_id
      and p.id <> p_poll_id
      and date_trunc('week', p.poll_date) = date_trunc('week', v_poll.poll_date)
      and p.outcome is distinct from 'no_decision'
  ) then
    raise exception 'super_like_used_this_week';
  end if;

  update public.approvals set is_super = false
  where poll_id = p_poll_id and user_id = v_uid and is_super and place_id <> p_place_id;

  insert into public.approvals (poll_id, place_id, user_id, is_super)
  values (p_poll_id, p_place_id, v_uid, true)
  on conflict (poll_id, place_id, user_id) do update set is_super = true;
end;
$$;

-- -----------------------------------------------------------------------------
-- 5. close_poll: vetoes subtract 2 instead of removing the place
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

  -- Step 2: approval score (super-like = 2, each veto -2; can go below 0). The top two rows tell whether a
  -- tie-break decided, and which one.
  if v_outcome = 'outside' then
    for v_row in
      select c.place_id, s.score, s.has_super, lv.last_visit, rt.avg_rating
      from public.poll_candidates c
      cross join lateral (
        select coalesce(sum(case when a.is_super then 2 else 1 end), 0)
                 - 2 * (select count(*) from public.vetoes v
                        where v.poll_id = c.poll_id and v.place_id = c.place_id) as score,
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
      where c.poll_id = p_poll_id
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

    -- Outside won but the shortlist is empty -> fall back to cafeteria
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
-- 6. apply_weather: keep vetoed places (their veto would be lost otherwise)
-- -----------------------------------------------------------------------------
create or replace function public.apply_weather(p_poll_id bigint, p_weather jsonb, p_bad boolean)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_poll   public.polls;
  v_limit  smallint;
begin
  select * into v_poll from public.polls where id = p_poll_id for update;
  if not found or v_poll.status <> 'open' then
    return;
  end if;

  update public.polls
  set weather = p_weather, is_bad_weather = p_bad
  where id = p_poll_id;

  if p_bad and not v_poll.is_bad_weather then
    select bad_weather_max_walk_minutes into v_limit
    from public.groups where id = v_poll.group_id;

    delete from public.poll_candidates c
    using public.places pl
    where c.poll_id = p_poll_id
      and pl.id = c.place_id
      and c.source not in ('proposal', 'manual')
      and not exists (
        select 1 from public.vetoes v
        where v.poll_id = c.poll_id and v.place_id = c.place_id
      )
      and pl.travel_mode = 'walk'
      and pl.walk_minutes > v_limit
      and not exists (
        select 1 from public.approvals a
        where a.poll_id = c.poll_id and a.place_id = c.place_id
      );
    perform private.generate_shortlist(p_poll_id);
  end if;
end;
$$;
