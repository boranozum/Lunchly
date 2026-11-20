-- =============================================================================
-- Lunchly core schema
-- Single group (no multi-tenancy). Membership = an active row in public.profiles.
-- Reads are open to members via RLS; vote/poll/menu writes go through
-- security-definer RPCs (see core_functions migration) so business rules
-- (poll open, weekly super-like / veto limits, etc.) are enforced server-side.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- Private schema (not exposed through the Data API)
-- -----------------------------------------------------------------------------
create schema if not exists private;
revoke all on schema private from public, anon;
grant usage on schema private to authenticated;

create function private.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

-- -----------------------------------------------------------------------------
-- Profiles (group members)
-- -----------------------------------------------------------------------------
create table public.profiles (
  id                    uuid primary key references auth.users (id) on delete cascade,
  display_name          text not null check (char_length(display_name) between 1 and 40),
  avatar_url            text,
  locale                text not null default 'tr' check (locale in ('tr', 'en')),
  role                  text not null default 'member' check (role in ('admin', 'member')),
  is_active             boolean not null default true,
  notify_poll_open      boolean not null default true,
  notify_menu_reminder  boolean not null default true,
  notify_vote_nudge     boolean not null default true,
  notify_result         boolean not null default true,
  notify_rating         boolean not null default true,
  created_at            timestamptz not null default now(),
  updated_at            timestamptz not null default now()
);

create trigger profiles_set_updated_at
  before update on public.profiles
  for each row execute function private.set_updated_at();

-- -----------------------------------------------------------------------------
-- App settings (singleton row)
-- -----------------------------------------------------------------------------
create table public.app_settings (
  id                            boolean primary key default true check (id),
  invite_code                   text not null,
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
  updated_at                    timestamptz not null default now(),
  check (poll_open_time < poll_close_time),
  check (workdays <@ '{1,2,3,4,5,6,7}'::smallint[])
);

create trigger app_settings_set_updated_at
  before update on public.app_settings
  for each row execute function private.set_updated_at();

insert into public.app_settings (invite_code)
values (upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 8)));

-- -----------------------------------------------------------------------------
-- Places (curated list; Google Places imports land here too)
-- -----------------------------------------------------------------------------
create table public.places (
  id               bigint generated always as identity primary key,
  name             text not null check (char_length(name) between 1 and 80),
  cuisine          text,
  walk_minutes     smallint check (walk_minutes between 0 and 120),
  price_level      smallint check (price_level between 1 and 4),
  tags             text[] not null default '{}',
  google_place_id  text unique,
  lat              double precision check (lat between -90 and 90),
  lng              double precision check (lng between -180 and 180),
  notes            text,
  is_archived      boolean not null default false,
  created_by       uuid references public.profiles (id) on delete set null,
  created_at       timestamptz not null default now(),
  updated_at       timestamptz not null default now()
);

create index places_created_by_idx on public.places (created_by);

create trigger places_set_updated_at
  before update on public.places
  for each row execute function private.set_updated_at();

-- -----------------------------------------------------------------------------
-- Daily polls
-- -----------------------------------------------------------------------------
create table public.polls (
  id               bigint generated always as identity primary key,
  poll_date        date not null unique,   -- local (Europe/Istanbul) date
  status           text not null default 'open' check (status in ('open', 'closed')),
  opens_at         timestamptz not null default now(),
  closes_at        timestamptz not null,
  outcome          text check (outcome in ('cafeteria', 'outside', 'no_decision')),
  winner_place_id  bigint references public.places (id),
  closed_at        timestamptz,
  closed_by        uuid references public.profiles (id) on delete set null,
  close_reason     text check (close_reason in ('deadline', 'all_voted', 'forced')),
  is_bad_weather   boolean not null default false,
  weather          jsonb,
  created_at       timestamptz not null default now(),
  check ((status = 'open') = (outcome is null)),
  check ((winner_place_id is not null) = coalesce(outcome = 'outside', false)),
  check (opens_at < closes_at)
);

create index polls_winner_place_id_idx on public.polls (winner_place_id);
create index polls_closed_by_idx on public.polls (closed_by);
create index polls_open_closes_at_idx on public.polls (closes_at) where status = 'open';

-- Shortlist entries for a poll (Step 2 candidates)
create table public.poll_candidates (
  poll_id      bigint not null references public.polls (id) on delete cascade,
  place_id     bigint not null references public.places (id),
  source       text not null check (source in ('favourite', 'rotation', 'discovery', 'proposal')),
  proposed_by  uuid references public.profiles (id) on delete set null,
  vetoed_by    uuid references public.profiles (id) on delete set null,
  vetoed_at    timestamptz,
  created_at   timestamptz not null default now(),
  primary key (poll_id, place_id)
);

create index poll_candidates_place_id_idx on public.poll_candidates (place_id);
create unique index poll_candidates_one_proposal_per_member
  on public.poll_candidates (poll_id, proposed_by) where proposed_by is not null;
create index poll_candidates_vetoed_by_idx
  on public.poll_candidates (vetoed_by) where vetoed_by is not null;

-- Step 1: cafeteria vs outside
create table public.step1_votes (
  poll_id     bigint not null references public.polls (id) on delete cascade,
  user_id     uuid not null references public.profiles (id) on delete cascade,
  choice      text not null check (choice in ('cafeteria', 'outside')),
  updated_at  timestamptz not null default now(),
  primary key (poll_id, user_id)
);

create index step1_votes_user_id_idx on public.step1_votes (user_id);

-- Step 2: approval votes (+ super-like flag)
create table public.approvals (
  poll_id     bigint not null,
  place_id    bigint not null,
  user_id     uuid not null references public.profiles (id) on delete cascade,
  is_super    boolean not null default false,
  created_at  timestamptz not null default now(),
  primary key (poll_id, place_id, user_id),
  foreign key (poll_id, place_id)
    references public.poll_candidates (poll_id, place_id) on delete cascade
);

create index approvals_user_id_idx on public.approvals (user_id);
create unique index approvals_one_super_per_poll
  on public.approvals (poll_id, user_id) where is_super;

-- -----------------------------------------------------------------------------
-- Absences ("I'm not joining today")
-- -----------------------------------------------------------------------------
create table public.absences (
  user_id    uuid not null references public.profiles (id) on delete cascade,
  absent_on  date not null,
  primary key (user_id, absent_on)
);

create index absences_absent_on_idx on public.absences (absent_on);

-- -----------------------------------------------------------------------------
-- Cafeteria menus
-- -----------------------------------------------------------------------------
create table public.menus (
  id            bigint generated always as identity primary key,
  menu_date     date not null unique,
  image_path    text,   -- object path in the 'menu-images' storage bucket
  published_by  uuid references public.profiles (id) on delete set null,
  published_at  timestamptz not null default now()
);

create index menus_published_by_idx on public.menus (published_by);

create table public.menu_items (
  id        bigint generated always as identity primary key,
  menu_id   bigint not null references public.menus (id) on delete cascade,
  category  text not null check (category in ('soup', 'main', 'side', 'dessert', 'other')),
  name_tr   text not null check (char_length(name_tr) between 1 and 120),
  name_en   text check (char_length(name_en) between 1 and 120),
  position  smallint not null default 0
);

create index menu_items_menu_id_idx on public.menu_items (menu_id);

-- -----------------------------------------------------------------------------
-- Holidays (imported Turkish public holidays + admin overrides)
-- -----------------------------------------------------------------------------
create table public.holidays (
  holiday_date  date primary key,
  name_tr       text,
  name_en       text,
  source        text not null check (source in ('import', 'manual')),
  is_skipped    boolean not null default true,  -- false = admin un-skipped an imported day
  updated_at    timestamptz not null default now()
);

create trigger holidays_set_updated_at
  before update on public.holidays
  for each row execute function private.set_updated_at();

-- -----------------------------------------------------------------------------
-- Post-lunch ratings
-- -----------------------------------------------------------------------------
create table public.lunch_ratings (
  poll_id     bigint not null references public.polls (id) on delete cascade,
  user_id     uuid not null references public.profiles (id) on delete cascade,
  rating      smallint not null check (rating in (-1, 1)),
  created_at  timestamptz not null default now(),
  primary key (poll_id, user_id)
);

create index lunch_ratings_user_id_idx on public.lunch_ratings (user_id);

-- -----------------------------------------------------------------------------
-- Push notification device tokens (FCM)
-- -----------------------------------------------------------------------------
create table public.device_tokens (
  token       text primary key,
  user_id     uuid not null references public.profiles (id) on delete cascade,
  platform    text not null check (platform in ('ios', 'android')),
  updated_at  timestamptz not null default now()
);

create index device_tokens_user_id_idx on public.device_tokens (user_id);

-- =============================================================================
-- Membership helpers (security definer to avoid RLS recursion on profiles)
-- =============================================================================
create function private.is_member()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.profiles
    where id = (select auth.uid()) and is_active
  );
$$;

create function private.is_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.profiles
    where id = (select auth.uid()) and is_active and role = 'admin'
  );
$$;

revoke execute on function private.is_member(), private.is_admin() from public, anon;
grant execute on function private.is_member(), private.is_admin() to authenticated;

-- =============================================================================
-- Privileges: nothing for anon; authenticated is narrowed further by RLS.
-- =============================================================================
revoke all on all tables in schema public from anon;

-- Tables written only through RPCs: no direct writes from clients.
revoke insert, update, delete on
  public.polls, public.poll_candidates, public.step1_votes, public.approvals,
  public.menus, public.menu_items
from authenticated;

-- Profiles: members may edit only their own non-privileged columns.
revoke insert, update, delete on public.profiles from authenticated;
grant update (
  display_name, avatar_url, locale,
  notify_poll_open, notify_menu_reminder, notify_vote_nudge, notify_result, notify_rating
) on public.profiles to authenticated;

-- App settings: no insert/delete of the singleton.
revoke insert, delete on public.app_settings from authenticated;

-- =============================================================================
-- Row Level Security
-- =============================================================================
alter table public.profiles        enable row level security;
alter table public.app_settings    enable row level security;
alter table public.places          enable row level security;
alter table public.polls           enable row level security;
alter table public.poll_candidates enable row level security;
alter table public.step1_votes     enable row level security;
alter table public.approvals       enable row level security;
alter table public.absences        enable row level security;
alter table public.menus           enable row level security;
alter table public.menu_items      enable row level security;
alter table public.holidays        enable row level security;
alter table public.lunch_ratings   enable row level security;
alter table public.device_tokens   enable row level security;

-- Profiles
create policy "members can read profiles" on public.profiles
  for select to authenticated using ((select private.is_member()));
create policy "members can update own profile" on public.profiles
  for update to authenticated
  using (id = (select auth.uid()))
  with check (id = (select auth.uid()));

-- App settings
create policy "members can read settings" on public.app_settings
  for select to authenticated using ((select private.is_member()));
create policy "admins can update settings" on public.app_settings
  for update to authenticated
  using ((select private.is_admin()))
  with check ((select private.is_admin()));

-- Places (any member can add / edit; archive instead of delete)
create policy "members can read places" on public.places
  for select to authenticated using ((select private.is_member()));
create policy "members can add places" on public.places
  for insert to authenticated
  with check ((select private.is_member()) and created_by = (select auth.uid()));
create policy "members can edit places" on public.places
  for update to authenticated
  using ((select private.is_member()))
  with check ((select private.is_member()));
revoke delete on public.places from authenticated;

-- Polls & votes: read-only for members (writes via RPC)
create policy "members can read polls" on public.polls
  for select to authenticated using ((select private.is_member()));
create policy "members can read candidates" on public.poll_candidates
  for select to authenticated using ((select private.is_member()));
create policy "members can read step1 votes" on public.step1_votes
  for select to authenticated using ((select private.is_member()));
create policy "members can read approvals" on public.approvals
  for select to authenticated using ((select private.is_member()));

-- Absences
create policy "members can read absences" on public.absences
  for select to authenticated using ((select private.is_member()));
create policy "members can add own absences" on public.absences
  for insert to authenticated
  with check ((select private.is_member()) and user_id = (select auth.uid()));
create policy "members can remove own absences" on public.absences
  for delete to authenticated
  using (user_id = (select auth.uid()));
revoke update on public.absences from authenticated;

-- Menus (writes via publish_menu RPC)
create policy "members can read menus" on public.menus
  for select to authenticated using ((select private.is_member()));
create policy "members can read menu items" on public.menu_items
  for select to authenticated using ((select private.is_member()));

-- Holidays
create policy "members can read holidays" on public.holidays
  for select to authenticated using ((select private.is_member()));
create policy "admins can add holidays" on public.holidays
  for insert to authenticated with check ((select private.is_admin()));
create policy "admins can update holidays" on public.holidays
  for update to authenticated
  using ((select private.is_admin()))
  with check ((select private.is_admin()));
create policy "admins can delete holidays" on public.holidays
  for delete to authenticated using ((select private.is_admin()));

-- Lunch ratings: own rating, only for decided polls
create policy "members can read ratings" on public.lunch_ratings
  for select to authenticated using ((select private.is_member()));
create policy "members can rate decided lunches" on public.lunch_ratings
  for insert to authenticated
  with check (
    (select private.is_member())
    and user_id = (select auth.uid())
    and exists (
      select 1 from public.polls p
      where p.id = poll_id and p.status = 'closed' and p.outcome <> 'no_decision'
    )
  );
create policy "members can change own rating" on public.lunch_ratings
  for update to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));
create policy "members can remove own rating" on public.lunch_ratings
  for delete to authenticated
  using (user_id = (select auth.uid()));

-- Device tokens: own only
create policy "users manage own device tokens" on public.device_tokens
  for all to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()) and (select private.is_member()));

-- =============================================================================
-- Storage: private bucket for cafeteria menu screenshots
-- =============================================================================
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'menu-images', 'menu-images', false, 10485760,
  array['image/jpeg', 'image/png', 'image/heic', 'image/webp']
)
on conflict (id) do nothing;

create policy "members can read menu images" on storage.objects
  for select to authenticated
  using (bucket_id = 'menu-images' and (select private.is_member()));
create policy "members can upload menu images" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'menu-images' and (select private.is_member()));

-- =============================================================================
-- Realtime: live vote counts on the poll screen
-- =============================================================================
alter publication supabase_realtime
  add table public.polls, public.poll_candidates, public.step1_votes, public.approvals;
