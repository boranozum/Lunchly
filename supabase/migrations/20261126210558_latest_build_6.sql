-- =============================================================================
-- Latest build 6 on both platforms
--
-- Build 6 (members hint for admins only, sheets close by backdrop tap and
-- handle drag) is out on TestFlight and Play internal testing. Builds below 6
-- now show the "new version" banner on Bugün. min_build stays 5: build 6
-- needs no backend change.
-- =============================================================================

update private.app_requirements
set latest_build = 6, updated_at = now()
where platform in ('ios', 'android');
