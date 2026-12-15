-- =============================================================================
-- Latest build 11 on both platforms
--
-- Build 11 fixes a crash: the feature tour's group button closed the app when
-- the home screen behind the tour had been replaced. Older builds now see the
-- "new version" banner. min_build stays 7: no backend change in this build.
-- =============================================================================

update private.app_requirements
set latest_build = 11, updated_at = now()
where platform in ('ios', 'android');
