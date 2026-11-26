-- =============================================================================
-- App requirements: the minimum supported build and the latest build
--
-- One row per platform. The app reads its row at launch (above sign-in) and
-- when it comes back from the background:
--   * build < min_build    → a full-screen "update required" screen;
--   * build < latest_build → a "new version" banner on Bugün, dismissible
--                            until latest_build goes up again;
--   * the call fails       → the app carries on as normal.
--
-- Raise min_build only after the build it names is live on that platform,
-- and before (or together with) the backend change that breaks older builds.
-- Raise latest_build after each release goes live. Both through migrations.
--
-- public.app_requirements is the one function anon may call: the check runs
-- before sign-in, so that a broken sign-in can be caught too. It returns
-- nothing but these three values.
-- =============================================================================

create table private.app_requirements (
  platform text primary key check (platform in ('ios', 'android')),
  min_build integer not null default 1 check (min_build >= 1),
  latest_build integer not null default 1 check (latest_build >= 1),
  update_url text not null,
  updated_at timestamptz not null default now()
);

alter table private.app_requirements enable row level security;

revoke all on table private.app_requirements from public, anon, authenticated;

insert into private.app_requirements (platform, min_build, latest_build, update_url)
values
  -- Opens the TestFlight app on the phone.
  ('ios', 1, 4, 'itms-beta://'),
  ('android', 1, 4, 'https://play.google.com/store/apps/details?id=com.boranozum.lunchly');

-- -----------------------------------------------------------------------------
-- app_requirements(platform)
-- -----------------------------------------------------------------------------
create function public.app_requirements(p_platform text)
returns table (min_build integer, latest_build integer, update_url text)
language sql
stable
security definer
set search_path = ''
as $$
  select r.min_build, r.latest_build, r.update_url
  from private.app_requirements r
  where r.platform = p_platform;
$$;

revoke execute on function public.app_requirements(text) from public;
grant execute on function public.app_requirements(text) to anon, authenticated;
