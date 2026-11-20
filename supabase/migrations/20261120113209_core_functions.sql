-- =============================================================================
-- Lunchly core functions (RPCs)
-- All client-callable functions are SECURITY DEFINER with an explicit
-- membership check and an empty search_path. Errors are raised with a stable
-- snake_case message (e.g. 'poll_closed') that the app maps to TR/EN strings.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- Internal helpers
-- -----------------------------------------------------------------------------

-- Returns the caller's user id, or raises if not an active member.
create function private.require_member()
returns uuid
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
begin
  if v_uid is null or not exists (
    select 1 from public.profiles where id = v_uid and is_active
  ) then
    raise exception 'not_a_member' using errcode = '42501';
  end if;
  return v_uid;
end;
$$;

create function private.require_admin()
returns uuid
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_uid uuid := private.require_member();
begin
  if not exists (select 1 from public.profiles where id = v_uid and role = 'admin') then
    raise exception 'not_an_admin' using errcode = '42501';
  end if;
  return v_uid;
end;
$$;

-- Locks the poll row (serialises all writes to one poll) and checks it is open.
create function private.lock_open_poll(p_poll_id bigint)
returns public.polls
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_poll public.polls;
begin
  select * into v_poll from public.polls where id = p_poll_id for update;
  if not found then
    raise exception 'poll_not_found';
  end if;
  if v_poll.status <> 'open' or now() >= v_poll.closes_at then
    raise exception 'poll_closed';
  end if;
  return v_poll;
end;
$$;

-- Serialises a single user's limit-checked actions (super-like / veto).
create function private.lock_user(p_uid uuid)
returns void
language sql
set search_path = ''
as $$
  select pg_advisory_xact_lock(hashtextextended(p_uid::text, 0));
$$;

-- Resolves and closes a poll. Idempotent: does nothing if already closed.
create function private.close_poll(p_poll_id bigint, p_reason text, p_closed_by uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_poll     public.polls;
  v_caf      int;
  v_out      int;
  v_outcome  text;
  v_winner   bigint;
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

  -- Step 2: approval score (super-like = 2); tie-breaks:
  -- least recently visited -> higher average rating -> random
  if v_outcome = 'outside' then
    select c.place_id into v_winner
    from public.poll_candidates c
    cross join lateral (
      select coalesce(sum(case when a.is_super then 2 else 1 end), 0) as score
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
    order by s.score desc, lv.last_visit asc nulls first, rt.avg_rating desc nulls last, random()
    limit 1;

    -- Outside won but nothing left to pick -> fall back to cafeteria
    if v_winner is null then
      v_outcome := 'cafeteria';
    end if;
  end if;

  update public.polls
  set status          = 'closed',
      outcome         = v_outcome,
      winner_place_id = v_winner,
      closed_at       = now(),
      closed_by       = p_closed_by,
      close_reason    = p_reason
  where id = p_poll_id;
end;
$$;

-- Early close: everyone available has voted in Step 1 and the cafeteria has a
-- strict majority. (If "outside" leads we wait for the deadline, because
-- approving zero places is a valid Step 2 answer and can't be detected as "done".)
create function private.try_early_close(p_poll_id bigint)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_poll_date  date;
  v_missing    int;
  v_caf        int;
  v_out        int;
begin
  select poll_date into v_poll_date from public.polls where id = p_poll_id;

  select count(*) into v_missing
  from public.profiles pr
  where pr.is_active
    and not exists (select 1 from public.absences a where a.user_id = pr.id and a.absent_on = v_poll_date)
    and not exists (select 1 from public.step1_votes v where v.poll_id = p_poll_id and v.user_id = pr.id);

  if v_missing > 0 then
    return;
  end if;

  select
    count(*) filter (where choice = 'cafeteria'),
    count(*) filter (where choice = 'outside')
  into v_caf, v_out
  from public.step1_votes
  where poll_id = p_poll_id;

  if v_caf > v_out then
    perform private.close_poll(p_poll_id, 'all_voted', null);
  end if;
end;
$$;

-- Closes every open poll past its deadline. Scheduled with pg_cron in a later migration.
create function private.close_due_polls()
returns int
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_id     bigint;
  v_count  int := 0;
begin
  for v_id in
    select id from public.polls where status = 'open' and closes_at <= now()
  loop
    perform private.close_poll(v_id, 'deadline', null);
    v_count := v_count + 1;
  end loop;
  return v_count;
end;
$$;

-- =============================================================================
-- Membership RPCs
-- =============================================================================

-- Join the group with the invite code. The first member becomes admin.
create function public.join_group(p_invite_code text, p_display_name text)
returns public.profiles
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid        uuid := (select auth.uid());
  v_has_admin  boolean;
  v_profile    public.profiles;
begin
  if v_uid is null then
    raise exception 'not_authenticated' using errcode = '42501';
  end if;

  -- Lock the settings row to serialise joins (first-admin race).
  perform 1 from public.app_settings
  where upper(invite_code) = upper(trim(p_invite_code))
  for update;
  if not found then
    raise exception 'invalid_invite_code';
  end if;

  select exists (
    select 1 from public.profiles where role = 'admin' and is_active
  ) into v_has_admin;

  insert into public.profiles (id, display_name, role)
  values (v_uid, trim(p_display_name), case when v_has_admin then 'member' else 'admin' end)
  on conflict (id) do update
    set is_active = true,
        display_name = excluded.display_name
  returning * into v_profile;

  return v_profile;
end;
$$;

create function public.regenerate_invite_code()
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_code text := upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 8));
begin
  perform private.require_admin();
  update public.app_settings set invite_code = v_code;
  return v_code;
end;
$$;

create function public.set_member_role(p_user_id uuid, p_role text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform private.require_admin();
  if p_role not in ('admin', 'member') then
    raise exception 'invalid_role';
  end if;
  if p_role = 'member' and not exists (
    select 1 from public.profiles
    where role = 'admin' and is_active and id <> p_user_id
  ) then
    raise exception 'last_admin';
  end if;
  update public.profiles set role = p_role where id = p_user_id;
end;
$$;

create function public.remove_member(p_user_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform private.require_admin();
  if not exists (
    select 1 from public.profiles
    where role = 'admin' and is_active and id <> p_user_id
  ) then
    raise exception 'last_admin';
  end if;
  update public.profiles set is_active = false where id = p_user_id;
  delete from public.device_tokens where user_id = p_user_id;
end;
$$;

-- =============================================================================
-- Voting RPCs
-- =============================================================================

-- Step 1: cafeteria / outside. Voting also clears an absence for that day.
create function public.cast_step1_vote(p_poll_id bigint, p_choice text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid   uuid := private.require_member();
  v_poll  public.polls := private.lock_open_poll(p_poll_id);
begin
  if p_choice not in ('cafeteria', 'outside') then
    raise exception 'invalid_choice';
  end if;

  insert into public.step1_votes (poll_id, user_id, choice)
  values (p_poll_id, v_uid, p_choice)
  on conflict (poll_id, user_id) do update
    set choice = excluded.choice, updated_at = now();

  delete from public.absences where user_id = v_uid and absent_on = v_poll.poll_date;

  perform private.try_early_close(p_poll_id);
end;
$$;

-- Step 2: approve / un-approve a candidate. Un-approving also drops a super-like on it.
create function public.set_approval(p_poll_id bigint, p_place_id bigint, p_approved boolean)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid   uuid := private.require_member();
  v_poll  public.polls := private.lock_open_poll(p_poll_id);
begin
  if p_approved then
    if not exists (
      select 1 from public.poll_candidates
      where poll_id = p_poll_id and place_id = p_place_id and vetoed_at is null
    ) then
      raise exception 'candidate_not_available';
    end if;
    insert into public.approvals (poll_id, place_id, user_id)
    values (p_poll_id, p_place_id, v_uid)
    on conflict do nothing;
  else
    delete from public.approvals
    where poll_id = p_poll_id and place_id = p_place_id and user_id = v_uid;
  end if;
end;
$$;

-- Super-like (counts 2). One per member per ISO week, not on a day you vetoed.
-- Moving it between places within the same poll is free. Pass NULL to clear.
-- Super-likes on polls that ended in 'no_decision' are not counted (refunded).
create function public.set_super_like(p_poll_id bigint, p_place_id bigint)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid   uuid := private.require_member();
  v_poll  public.polls := private.lock_open_poll(p_poll_id);
begin
  perform private.lock_user(v_uid);

  if p_place_id is null then
    update public.approvals set is_super = false
    where poll_id = p_poll_id and user_id = v_uid and is_super;
    return;
  end if;

  if not exists (
    select 1 from public.poll_candidates
    where poll_id = p_poll_id and place_id = p_place_id and vetoed_at is null
  ) then
    raise exception 'candidate_not_available';
  end if;

  if exists (
    select 1 from public.poll_candidates
    where poll_id = p_poll_id and vetoed_by = v_uid
  ) then
    raise exception 'veto_used_today';
  end if;

  if exists (
    select 1
    from public.approvals a
    join public.polls p on p.id = a.poll_id
    where a.user_id = v_uid
      and a.is_super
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

-- Veto: removes a candidate for today and discards its votes (super-likes on it
-- are thereby refunded). One per member per ISO week, not on a day you
-- super-liked, never the last remaining candidate. Vetoes are final.
create function public.veto_place(p_poll_id bigint, p_place_id bigint)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid   uuid := private.require_member();
  v_poll  public.polls := private.lock_open_poll(p_poll_id);
begin
  perform private.lock_user(v_uid);

  if not exists (
    select 1 from public.poll_candidates
    where poll_id = p_poll_id and place_id = p_place_id and vetoed_at is null
  ) then
    raise exception 'candidate_not_available';
  end if;

  if exists (
    select 1 from public.approvals
    where poll_id = p_poll_id and user_id = v_uid and is_super
  ) then
    raise exception 'super_like_used_today';
  end if;

  if exists (
    select 1
    from public.poll_candidates c
    join public.polls p on p.id = c.poll_id
    where c.vetoed_by = v_uid
      and date_trunc('week', p.poll_date) = date_trunc('week', v_poll.poll_date)
      and p.outcome is distinct from 'no_decision'
  ) then
    raise exception 'veto_used_this_week';
  end if;

  if (
    select count(*) from public.poll_candidates
    where poll_id = p_poll_id and vetoed_at is null
  ) <= 1 then
    raise exception 'cannot_veto_last_place';
  end if;

  update public.poll_candidates
  set vetoed_by = v_uid, vetoed_at = now()
  where poll_id = p_poll_id and place_id = p_place_id;

  delete from public.approvals
  where poll_id = p_poll_id and place_id = p_place_id;
end;
$$;

-- Propose a place for today's shortlist (one per member per poll).
create function public.propose_place(p_poll_id bigint, p_place_id bigint)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid   uuid := private.require_member();
  v_poll  public.polls := private.lock_open_poll(p_poll_id);
begin
  if not exists (
    select 1 from public.places where id = p_place_id and not is_archived
  ) then
    raise exception 'place_not_found';
  end if;

  if exists (
    select 1 from public.poll_candidates
    where poll_id = p_poll_id and place_id = p_place_id
  ) then
    raise exception 'already_on_shortlist';
  end if;

  if exists (
    select 1 from public.poll_candidates
    where poll_id = p_poll_id and proposed_by = v_uid
  ) then
    raise exception 'proposal_used_today';
  end if;

  insert into public.poll_candidates (poll_id, place_id, source, proposed_by)
  values (p_poll_id, p_place_id, 'proposal', v_uid);
end;
$$;

-- Admin: close the poll now ("we're leaving").
create function public.force_close_poll(p_poll_id bigint)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := private.require_admin();
begin
  perform private.close_poll(p_poll_id, 'forced', v_uid);
end;
$$;

-- =============================================================================
-- Menu RPC
-- =============================================================================

-- Publish (or replace) the cafeteria menu for a date.
-- p_items: [{"category":"soup","name_tr":"Mercimek","name_en":"Lentil soup"}, ...]
create function public.publish_menu(p_menu_date date, p_image_path text, p_items jsonb)
returns bigint
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid      uuid := private.require_member();
  v_menu_id  bigint;
begin
  if jsonb_typeof(p_items) <> 'array' or jsonb_array_length(p_items) = 0 then
    raise exception 'menu_items_required';
  end if;

  insert into public.menus (menu_date, image_path, published_by)
  values (p_menu_date, p_image_path, v_uid)
  on conflict (menu_date) do update
    set image_path   = excluded.image_path,
        published_by = excluded.published_by,
        published_at = now()
  returning id into v_menu_id;

  delete from public.menu_items where menu_id = v_menu_id;

  insert into public.menu_items (menu_id, category, name_tr, name_en, position)
  select
    v_menu_id,
    e.item ->> 'category',
    trim(e.item ->> 'name_tr'),
    nullif(trim(e.item ->> 'name_en'), ''),
    (e.ord - 1)::smallint
  from jsonb_array_elements(p_items) with ordinality as e(item, ord);

  return v_menu_id;
end;
$$;

-- =============================================================================
-- Execute privileges
-- =============================================================================
revoke execute on all functions in schema private from public, anon, authenticated;
grant execute on function private.is_member(), private.is_admin() to authenticated;

revoke execute on function
  public.join_group(text, text),
  public.regenerate_invite_code(),
  public.set_member_role(uuid, text),
  public.remove_member(uuid),
  public.cast_step1_vote(bigint, text),
  public.set_approval(bigint, bigint, boolean),
  public.set_super_like(bigint, bigint),
  public.veto_place(bigint, bigint),
  public.propose_place(bigint, bigint),
  public.force_close_poll(bigint),
  public.publish_menu(date, text, jsonb)
from public, anon;

grant execute on function
  public.join_group(text, text),
  public.regenerate_invite_code(),
  public.set_member_role(uuid, text),
  public.remove_member(uuid),
  public.cast_step1_vote(bigint, text),
  public.set_approval(bigint, bigint, boolean),
  public.set_super_like(bigint, bigint),
  public.veto_place(bigint, bigint),
  public.propose_place(bigint, bigint),
  public.force_close_poll(bigint),
  public.publish_menu(date, text, jsonb)
to authenticated;
