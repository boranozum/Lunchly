-- =============================================================================
-- Lunchly: multiple groups (docs/multi-group-plan.md)
--
-- * app_settings (single group) is dropped; groups holds one row per group.
--   The old single group is intentionally NOT migrated (decision 2026-11-20).
-- * Role / membership move from profiles to group_members. Profiles become
--   global per-user data (name, locale, notification toggles).
-- * places, polls, menus, absences get group_id; RLS is scoped per group.
-- * Holidays: shared imported table + per-group overrides.
-- At the time of writing all scoped tables are empty, so NOT NULL group_id
-- columns can be added directly.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. Tear down old policies and functions that depend on the single-group model
-- -----------------------------------------------------------------------------
do $$
declare
  r record;
begin
  for r in
    select schemaname, tablename, policyname
    from pg_policies
    where schemaname = 'public'
       or (schemaname = 'storage' and policyname in (
             'members can read menu images', 'members can upload menu images'))
  loop
    execute format('drop policy %I on %I.%I', r.policyname, r.schemaname, r.tablename);
  end loop;
end;
$$;

drop function public.join_group(text, text);
drop function public.regenerate_invite_code();
drop function public.set_member_role(uuid, text);
drop function public.remove_member(uuid);
drop function public.publish_menu(date, text, jsonb);
drop function private.try_early_close(bigint);
drop function private.lock_open_poll(bigint);
drop function private.require_admin();
drop function private.require_member();
drop function private.is_admin();
drop function private.is_member();

drop table public.app_settings;

-- -----------------------------------------------------------------------------
-- 2. Groups & membership
-- -----------------------------------------------------------------------------
create table public.groups (
  id                            uuid primary key default gen_random_uuid(),
  name                          text not null check (char_length(name) between 1 and 60),
  invite_code                   text not null unique,
  created_by                    uuid references public.profiles (id) on delete set null,
  office_lat                    double precision check (office_lat between -90 and 90),
  office_lng                    double precision check (office_lng between -180 and 180),
  timezone                      text not null default 'Europe/Istanbul',
  workdays                      smallint[] not null default '{1,2,3,4,5}',  -- ISO day of week, 1 = Monday
  poll_open_time                time not null default '10:30',
  menu_reminder_time            time not null default '10:45',
  poll_close_time               time not null default '11:45',
  vote_nudge_minutes            smallint not null default 10 check (vote_nudge_minutes between 1 and 120),
  rating_prompt_time            time not null default '13:30',
  bad_weather_feels_like_min    numeric(4, 1) not null default 5,
  bad_weather_feels_like_max    numeric(4, 1) not null default 35,
  bad_weather_precip_mm_h       numeric(4, 1) not null default 1,
  max_walk_minutes              smallint not null default 15 check (max_walk_minutes between 1 and 120),
  bad_weather_max_walk_minutes  smallint not null default 5 check (bad_weather_max_walk_minutes between 1 and 120),
  rotation_window_days          smallint not null default 14 check (rotation_window_days between 1 and 365),
  shortlist_favourites          smallint not null default 2 check (shortlist_favourites between 0 and 10),
  shortlist_rotation            smallint not null default 2 check (shortlist_rotation between 0 and 10),
  shortlist_discovery           smallint not null default 1 check (shortlist_discovery between 0 and 10),
  created_at                    timestamptz not null default now(),
  updated_at                    timestamptz not null default now(),
  check (poll_open_time < poll_close_time),
  check (workdays <@ '{1,2,3,4,5,6,7}'::smallint[])
);

create index groups_created_by_idx on public.groups (created_by);

create trigger groups_set_updated_at
  before update on public.groups
  for each row execute function private.set_updated_at();

create table public.group_members (
  group_id   uuid not null references public.groups (id) on delete cascade,
  user_id    uuid not null references public.profiles (id) on delete cascade,
  role       text not null default 'member' check (role in ('admin', 'member')),
  joined_at  timestamptz not null default now(),
  primary key (group_id, user_id)
);

create index group_members_user_id_idx on public.group_members (user_id, group_id);

-- Profiles become global per-user data
alter table public.profiles drop column role, drop column is_active;

-- -----------------------------------------------------------------------------
-- 3. Scope existing tables by group
-- -----------------------------------------------------------------------------
-- Places
alter table public.places
  add column group_id uuid not null references public.groups (id) on delete cascade,
  drop constraint places_google_place_id_key,
  add constraint places_group_google_place_id_key unique (group_id, google_place_id);
create index places_group_id_idx on public.places (group_id);

-- Deleting a group cascades to both places and polls. Check the place
-- references at commit, after the cascade has also removed the polls and
-- candidates; otherwise the cascade can trip over them mid-statement.
-- Deleting a single place on its own is still blocked while polls reference it.
alter table public.poll_candidates
  drop constraint poll_candidates_place_id_fkey,
  add constraint poll_candidates_place_id_fkey
    foreign key (place_id) references public.places (id) deferrable initially deferred;
alter table public.polls
  drop constraint polls_winner_place_id_fkey,
  add constraint polls_winner_place_id_fkey
    foreign key (winner_place_id) references public.places (id) deferrable initially deferred;

-- Polls
alter table public.polls
  add column group_id uuid not null references public.groups (id) on delete cascade,
  drop constraint polls_poll_date_key,
  add constraint polls_group_date_key unique (group_id, poll_date);

-- Menus
alter table public.menus
  add column group_id uuid not null references public.groups (id) on delete cascade,
  drop constraint menus_menu_date_key,
  add constraint menus_group_date_key unique (group_id, menu_date);

-- Absences (per group, D5)
alter table public.absences
  add column group_id uuid not null references public.groups (id) on delete cascade,
  drop constraint absences_pkey,
  add primary key (group_id, user_id, absent_on);
drop index public.absences_absent_on_idx;
create index absences_user_id_idx on public.absences (user_id);
create index absences_group_date_idx on public.absences (group_id, absent_on);

-- Holidays: shared import only; per-group overrides in their own table
alter table public.holidays drop column source, drop column is_skipped;

create table public.group_holiday_overrides (
  group_id      uuid not null references public.groups (id) on delete cascade,
  holiday_date  date not null,
  is_skipped    boolean not null,   -- true = extra skip day, false = un-skip an imported holiday
  note          text check (char_length(note) <= 80),
  primary key (group_id, holiday_date)
);

-- -----------------------------------------------------------------------------
-- 4. Membership helpers
-- -----------------------------------------------------------------------------
-- Set-returning so policies evaluate it once: `group_id in (select private.my_group_ids())`
create function private.my_group_ids()
returns setof uuid
language sql
stable
security definer
set search_path = ''
as $$
  select group_id from public.group_members where user_id = (select auth.uid());
$$;

create function private.my_admin_group_ids()
returns setof uuid
language sql
stable
security definer
set search_path = ''
as $$
  select group_id from public.group_members
  where user_id = (select auth.uid()) and role = 'admin';
$$;

-- Returns the caller's id if they are a member (optionally admin) of the group.
create function private.require_group_member(p_group_id uuid, p_admin boolean default false)
returns uuid
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
begin
  if v_uid is null then
    raise exception 'not_authenticated' using errcode = '42501';
  end if;
  if not exists (
    select 1 from public.group_members
    where group_id = p_group_id and user_id = v_uid and (not p_admin or role = 'admin')
  ) then
    raise exception '%', case when p_admin then 'not_an_admin' else 'not_a_member' end
      using errcode = '42501';
  end if;
  return v_uid;
end;
$$;

create function private.require_profile()
returns uuid
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
begin
  if v_uid is null then
    raise exception 'not_authenticated' using errcode = '42501';
  end if;
  if not exists (select 1 from public.profiles where id = v_uid) then
    raise exception 'profile_required';
  end if;
  return v_uid;
end;
$$;

-- Locks an open poll the caller can vote in. Non-members get 'poll_not_found'
-- so poll ids of other groups aren't revealed.
create function private.lock_member_open_poll(p_poll_id bigint)
returns public.polls
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_poll public.polls;
begin
  select * into v_poll from public.polls where id = p_poll_id for update;
  if not found or not exists (
    select 1 from public.group_members
    where group_id = v_poll.group_id and user_id = (select auth.uid())
  ) then
    raise exception 'poll_not_found';
  end if;
  if v_poll.status <> 'open' or now() >= v_poll.closes_at then
    raise exception 'poll_closed';
  end if;
  return v_poll;
end;
$$;

-- 10 chars, unambiguous alphabet (no 0/O/1/I/L), cryptographically random.
create function private.new_invite_code()
returns text
language plpgsql
volatile
set search_path = ''
as $$
declare
  v_alphabet constant text := 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
  v_bytes    bytea;
  v_code     text;
begin
  loop
    v_bytes := extensions.gen_random_bytes(10);
    v_code := '';
    for i in 0..9 loop
      v_code := v_code || substr(v_alphabet, (get_byte(v_bytes, i) % length(v_alphabet)) + 1, 1);
    end loop;
    exit when not exists (select 1 from public.groups where invite_code = v_code);
  end loop;
  return v_code;
end;
$$;

-- Early close: every available group member voted in Step 1 and cafeteria has a strict majority.
create function private.try_early_close(p_poll_id bigint)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_poll     public.polls;
  v_missing  int;
  v_caf      int;
  v_out      int;
begin
  select * into v_poll from public.polls where id = p_poll_id;

  select count(*) into v_missing
  from public.group_members m
  where m.group_id = v_poll.group_id
    and not exists (
      select 1 from public.absences a
      where a.group_id = v_poll.group_id and a.user_id = m.user_id and a.absent_on = v_poll.poll_date)
    and not exists (
      select 1 from public.step1_votes v where v.poll_id = p_poll_id and v.user_id = m.user_id);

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

-- -----------------------------------------------------------------------------
-- 5. Profile & group RPCs
-- -----------------------------------------------------------------------------
create function public.upsert_my_profile(p_display_name text, p_locale text default null)
returns public.profiles
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid      uuid := (select auth.uid());
  v_profile  public.profiles;
begin
  if v_uid is null then
    raise exception 'not_authenticated' using errcode = '42501';
  end if;
  insert into public.profiles (id, display_name, locale)
  values (v_uid, trim(p_display_name), coalesce(p_locale, 'tr'))
  on conflict (id) do update
    set display_name = excluded.display_name,
        locale = coalesce(p_locale, public.profiles.locale)
  returning * into v_profile;
  return v_profile;
end;
$$;

create function public.create_group(p_name text)
returns public.groups
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid    uuid := private.require_profile();
  v_group  public.groups;
begin
  perform private.lock_user(v_uid);
  if (select count(*) from public.group_members where user_id = v_uid) >= 10 then
    raise exception 'group_limit_reached';
  end if;

  insert into public.groups (name, invite_code, created_by)
  values (trim(p_name), private.new_invite_code(), v_uid)
  returning * into v_group;

  insert into public.group_members (group_id, user_id, role)
  values (v_group.id, v_uid, 'admin');

  return v_group;
end;
$$;

create function public.join_group(p_invite_code text)
returns public.groups
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid    uuid := private.require_profile();
  v_group  public.groups;
begin
  select * into v_group from public.groups
  where invite_code = upper(regexp_replace(p_invite_code, '[\s-]', '', 'g'))
  for update;   -- serialises joins per group (member limit)
  if not found then
    raise exception 'invalid_invite_code';
  end if;

  if exists (select 1 from public.group_members where group_id = v_group.id and user_id = v_uid) then
    return v_group;   -- already a member: idempotent
  end if;

  perform private.lock_user(v_uid);
  if (select count(*) from public.group_members where user_id = v_uid) >= 10 then
    raise exception 'group_limit_reached';
  end if;
  if (select count(*) from public.group_members where group_id = v_group.id) >= 50 then
    raise exception 'group_full';
  end if;

  insert into public.group_members (group_id, user_id, role)
  values (v_group.id, v_uid, 'member');

  return v_group;
end;
$$;

-- Leave a group. The last admin must promote someone first; the last member
-- leaving deletes the group.
create function public.leave_group(p_group_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid  uuid := private.require_group_member(p_group_id);
begin
  perform 1 from public.groups where id = p_group_id for update;

  if not exists (
    select 1 from public.group_members where group_id = p_group_id and user_id <> v_uid
  ) then
    delete from public.groups where id = p_group_id;
    return;
  end if;

  if exists (
    select 1 from public.group_members
    where group_id = p_group_id and user_id = v_uid and role = 'admin'
  ) and not exists (
    select 1 from public.group_members
    where group_id = p_group_id and user_id <> v_uid and role = 'admin'
  ) then
    raise exception 'last_admin';
  end if;

  delete from public.group_members where group_id = p_group_id and user_id = v_uid;
end;
$$;

create function public.delete_group(p_group_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform private.require_group_member(p_group_id, true);
  delete from public.groups where id = p_group_id;
end;
$$;

create function public.regenerate_invite_code(p_group_id uuid)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_code text;
begin
  perform private.require_group_member(p_group_id, true);
  v_code := private.new_invite_code();
  update public.groups set invite_code = v_code where id = p_group_id;
  return v_code;
end;
$$;

create function public.set_member_role(p_group_id uuid, p_user_id uuid, p_role text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform private.require_group_member(p_group_id, true);
  if p_role not in ('admin', 'member') then
    raise exception 'invalid_role';
  end if;
  perform 1 from public.groups where id = p_group_id for update;
  if p_role = 'member' and not exists (
    select 1 from public.group_members
    where group_id = p_group_id and role = 'admin' and user_id <> p_user_id
  ) then
    raise exception 'last_admin';
  end if;
  update public.group_members set role = p_role
  where group_id = p_group_id and user_id = p_user_id;
  if not found then
    raise exception 'member_not_found';
  end if;
end;
$$;

-- Admin removes another member (use leave_group for yourself).
create function public.remove_member(p_group_id uuid, p_user_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := private.require_group_member(p_group_id, true);
begin
  if p_user_id = v_uid then
    raise exception 'use_leave_group';
  end if;
  delete from public.group_members where group_id = p_group_id and user_id = p_user_id;
  if not found then
    raise exception 'member_not_found';
  end if;
end;
$$;

-- -----------------------------------------------------------------------------
-- 6. Voting RPCs (same signatures; now group-aware)
-- -----------------------------------------------------------------------------
create or replace function public.cast_step1_vote(p_poll_id bigint, p_choice text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_poll  public.polls := private.lock_member_open_poll(p_poll_id);
  v_uid   uuid := (select auth.uid());
begin
  if p_choice not in ('cafeteria', 'outside') then
    raise exception 'invalid_choice';
  end if;

  insert into public.step1_votes (poll_id, user_id, choice)
  values (p_poll_id, v_uid, p_choice)
  on conflict (poll_id, user_id) do update
    set choice = excluded.choice, updated_at = now();

  delete from public.absences
  where group_id = v_poll.group_id and user_id = v_uid and absent_on = v_poll.poll_date;

  perform private.try_early_close(p_poll_id);
end;
$$;

create or replace function public.set_approval(p_poll_id bigint, p_place_id bigint, p_approved boolean)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_poll  public.polls := private.lock_member_open_poll(p_poll_id);
  v_uid   uuid := (select auth.uid());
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
      and p.group_id = v_poll.group_id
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

create or replace function public.propose_place(p_poll_id bigint, p_place_id bigint)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_poll  public.polls := private.lock_member_open_poll(p_poll_id);
  v_uid   uuid := (select auth.uid());
begin
  if not exists (
    select 1 from public.places
    where id = p_place_id and group_id = v_poll.group_id and not is_archived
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

create or replace function public.force_close_poll(p_poll_id bigint)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_group_id  uuid;
  v_uid       uuid;
begin
  select group_id into v_group_id from public.polls where id = p_poll_id;
  if v_group_id is null then
    raise exception 'poll_not_found';
  end if;
  v_uid := private.require_group_member(v_group_id, true);
  perform private.close_poll(p_poll_id, 'forced', v_uid);
end;
$$;

-- -----------------------------------------------------------------------------
-- 7. Menu RPC
-- -----------------------------------------------------------------------------
-- p_image_path must live under '<group_id>/' in the menu-images bucket.
create function public.publish_menu(p_group_id uuid, p_menu_date date, p_image_path text, p_items jsonb)
returns bigint
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid      uuid := private.require_group_member(p_group_id);
  v_menu_id  bigint;
begin
  if p_image_path is not null and p_image_path not like p_group_id::text || '/%' then
    raise exception 'invalid_image_path';
  end if;
  if jsonb_typeof(p_items) <> 'array' or jsonb_array_length(p_items) = 0 then
    raise exception 'menu_items_required';
  end if;

  insert into public.menus (group_id, menu_date, image_path, published_by)
  values (p_group_id, p_menu_date, p_image_path, v_uid)
  on conflict (group_id, menu_date) do update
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

-- -----------------------------------------------------------------------------
-- 8. Privileges
-- -----------------------------------------------------------------------------
revoke all on public.groups, public.group_members, public.group_holiday_overrides from anon;

-- groups: admins may edit settings columns only (not id / invite_code / created_by)
revoke insert, update, delete on public.groups from authenticated;
grant update (
  name, office_lat, office_lng, timezone, workdays,
  poll_open_time, menu_reminder_time, poll_close_time, vote_nudge_minutes, rating_prompt_time,
  bad_weather_feels_like_min, bad_weather_feels_like_max, bad_weather_precip_mm_h,
  max_walk_minutes, bad_weather_max_walk_minutes, rotation_window_days,
  shortlist_favourites, shortlist_rotation, shortlist_discovery
) on public.groups to authenticated;

-- membership changes only via RPC
revoke insert, update, delete on public.group_members from authenticated;

-- holidays: written only by the importer (service role)
revoke insert, update, delete on public.holidays from authenticated;

-- places: group_id / created_by fixed after insert
revoke update on public.places from authenticated;
grant update (name, cuisine, walk_minutes, price_level, tags, google_place_id, lat, lng, notes, is_archived)
  on public.places to authenticated;

-- -----------------------------------------------------------------------------
-- 9. Row Level Security
-- -----------------------------------------------------------------------------
alter table public.groups                  enable row level security;
alter table public.group_members           enable row level security;
alter table public.group_holiday_overrides enable row level security;

-- Profiles: yourself + people who share a group with you
create policy "read own and group-mates' profiles" on public.profiles
  for select to authenticated
  using (
    id = (select auth.uid())
    or id in (
      select m.user_id from public.group_members m
      where m.group_id in (select private.my_group_ids())
    )
  );
create policy "update own profile" on public.profiles
  for update to authenticated
  using (id = (select auth.uid()))
  with check (id = (select auth.uid()));

-- Groups & membership
create policy "members read their groups" on public.groups
  for select to authenticated using (id in (select private.my_group_ids()));
create policy "admins update their groups" on public.groups
  for update to authenticated
  using (id in (select private.my_admin_group_ids()))
  with check (id in (select private.my_admin_group_ids()));

create policy "members read group members" on public.group_members
  for select to authenticated using (group_id in (select private.my_group_ids()));

-- Holidays (shared, read-only) + per-group overrides
create policy "signed-in users read holidays" on public.holidays
  for select to authenticated using (true);

create policy "members read holiday overrides" on public.group_holiday_overrides
  for select to authenticated using (group_id in (select private.my_group_ids()));
create policy "admins add holiday overrides" on public.group_holiday_overrides
  for insert to authenticated with check (group_id in (select private.my_admin_group_ids()));
create policy "admins change holiday overrides" on public.group_holiday_overrides
  for update to authenticated
  using (group_id in (select private.my_admin_group_ids()))
  with check (group_id in (select private.my_admin_group_ids()));
create policy "admins remove holiday overrides" on public.group_holiday_overrides
  for delete to authenticated using (group_id in (select private.my_admin_group_ids()));

-- Places
create policy "members read places" on public.places
  for select to authenticated using (group_id in (select private.my_group_ids()));
create policy "members add places" on public.places
  for insert to authenticated
  with check (group_id in (select private.my_group_ids()) and created_by = (select auth.uid()));
create policy "members edit places" on public.places
  for update to authenticated
  using (group_id in (select private.my_group_ids()))
  with check (group_id in (select private.my_group_ids()));

-- Polls and their children (read-only; writes via RPC)
create policy "members read polls" on public.polls
  for select to authenticated using (group_id in (select private.my_group_ids()));
create policy "members read candidates" on public.poll_candidates
  for select to authenticated
  using (poll_id in (select p.id from public.polls p where p.group_id in (select private.my_group_ids())));
create policy "members read step1 votes" on public.step1_votes
  for select to authenticated
  using (poll_id in (select p.id from public.polls p where p.group_id in (select private.my_group_ids())));
create policy "members read approvals" on public.approvals
  for select to authenticated
  using (poll_id in (select p.id from public.polls p where p.group_id in (select private.my_group_ids())));

-- Absences (per group)
create policy "members read absences" on public.absences
  for select to authenticated using (group_id in (select private.my_group_ids()));
create policy "members add own absences" on public.absences
  for insert to authenticated
  with check (user_id = (select auth.uid()) and group_id in (select private.my_group_ids()));
create policy "members remove own absences" on public.absences
  for delete to authenticated using (user_id = (select auth.uid()));

-- Menus
create policy "members read menus" on public.menus
  for select to authenticated using (group_id in (select private.my_group_ids()));
create policy "members read menu items" on public.menu_items
  for select to authenticated
  using (menu_id in (select m.id from public.menus m where m.group_id in (select private.my_group_ids())));

-- Lunch ratings: own rating, only for decided polls of your groups
create policy "members read ratings" on public.lunch_ratings
  for select to authenticated
  using (poll_id in (select p.id from public.polls p where p.group_id in (select private.my_group_ids())));
create policy "members rate decided lunches" on public.lunch_ratings
  for insert to authenticated
  with check (
    user_id = (select auth.uid())
    and exists (
      select 1 from public.polls p
      where p.id = poll_id
        and p.group_id in (select private.my_group_ids())
        and p.status = 'closed' and p.outcome <> 'no_decision'
    )
  );
create policy "members change own rating" on public.lunch_ratings
  for update to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));
create policy "members remove own rating" on public.lunch_ratings
  for delete to authenticated using (user_id = (select auth.uid()));

-- Device tokens: own only (any signed-in user with a profile)
create policy "users manage own device tokens" on public.device_tokens
  for all to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

-- Storage: menu-images/<group_id>/...
create policy "members read their groups' menu images" on storage.objects
  for select to authenticated
  using (
    bucket_id = 'menu-images'
    and (storage.foldername(name))[1] in (select g::text from private.my_group_ids() g)
  );
create policy "members upload their groups' menu images" on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'menu-images'
    and (storage.foldername(name))[1] in (select g::text from private.my_group_ids() g)
  );

-- -----------------------------------------------------------------------------
-- 10. Execute privileges
-- -----------------------------------------------------------------------------
revoke execute on all functions in schema private from public, anon, authenticated;
grant execute on function private.my_group_ids(), private.my_admin_group_ids() to authenticated;

revoke execute on function
  public.upsert_my_profile(text, text),
  public.create_group(text),
  public.join_group(text),
  public.leave_group(uuid),
  public.delete_group(uuid),
  public.regenerate_invite_code(uuid),
  public.set_member_role(uuid, uuid, text),
  public.remove_member(uuid, uuid),
  public.publish_menu(uuid, date, text, jsonb)
from public, anon;

grant execute on function
  public.upsert_my_profile(text, text),
  public.create_group(text),
  public.join_group(text),
  public.leave_group(uuid),
  public.delete_group(uuid),
  public.regenerate_invite_code(uuid),
  public.set_member_role(uuid, uuid, text),
  public.remove_member(uuid, uuid),
  public.publish_menu(uuid, date, text, jsonb)
to authenticated;
