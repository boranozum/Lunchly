-- =============================================================================
-- Minimum build 5 on both platforms
--
-- manual_polls stores hand-picked places with source 'manual', which builds
-- 3 and 4 can't read (Today fails to load). Those builds have no update check,
-- so this raise only takes effect for later builds; testers on 3–4 are told
-- to update by hand. latest_build moves to 5 with it.
-- =============================================================================

update private.app_requirements
set min_build = 5, latest_build = 5, updated_at = now()
where platform in ('ios', 'android');
