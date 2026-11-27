-- =============================================================================
-- Minimum and latest build 7 on both platforms
--
-- veto_penalty moved vetoes to public.vetoes and made a veto -2 instead of
-- removing the place. Builds up to 6 still read poll_candidates.vetoed_by,
-- which is no longer written, so they don't see new vetoes and show scores
-- without the penalty. Build 7 (veto -2, 1–5 star ratings) is out on
-- TestFlight and Play internal testing, so builds below 7 are now blocked.
-- =============================================================================

update private.app_requirements
set min_build = 7, latest_build = 7, updated_at = now()
where platform in ('ios', 'android');
