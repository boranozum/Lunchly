-- =============================================================================
-- Minimum and latest build 13 on both platforms
--
-- Build 13 (themed lunch days, F-45) is live on TestFlight and Play. Older
-- builds label the themed place "Rotasyon" and have no card explaining it, so
-- builds below 13 are now blocked.
-- =============================================================================

update private.app_requirements
set min_build = 13, latest_build = 13, updated_at = now()
where platform in ('ios', 'android');
