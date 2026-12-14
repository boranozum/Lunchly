-- =============================================================================
-- Latest build 10 on both platforms
--
-- Build 10 (watcher mode, "Genelde katılmıyorum") is live on TestFlight and
-- Play, so older builds now see the "new version" banner. min_build stays 7:
-- the watcher-mode backend change works with builds 7–9 too.
-- =============================================================================

update private.app_requirements
set latest_build = 10, updated_at = now()
where platform in ('ios', 'android');
