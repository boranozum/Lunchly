-- =============================================================================
-- Latest build 12 on both platforms
--
-- Build 12 fixes voting at large text sizes, cut-off place names and errors
-- that weren't shown. Older builds now see the "new version" banner.
-- min_build stays 7: no backend change in this build.
-- =============================================================================

update private.app_requirements
set latest_build = 12, updated_at = now()
where platform in ('ios', 'android');
