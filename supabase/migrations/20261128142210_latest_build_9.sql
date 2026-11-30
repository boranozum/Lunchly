-- =============================================================================
-- Latest build 9 on both platforms
--
-- Build 9 (fix for the crash when a tour action ran after a group reload) is
-- live on TestFlight and Play internal testing, so older builds now see the
-- "new version" banner. min_build stays 7: build 9 has no backend change.
-- =============================================================================

update private.app_requirements
set latest_build = 9, updated_at = now()
where platform in ('ios', 'android');
