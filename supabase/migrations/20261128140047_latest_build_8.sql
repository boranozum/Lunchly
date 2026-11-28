-- =============================================================================
-- Latest build 8 on both platforms
--
-- Build 8 (cars and seats tour, nudge) is live on TestFlight and Play internal
-- testing, so older builds now see the "new version" banner. min_build stays
-- 7: cars are off by default, and build 7 still gets nudge pushes.
-- =============================================================================

update private.app_requirements
set latest_build = 8, updated_at = now()
where platform in ('ios', 'android');
