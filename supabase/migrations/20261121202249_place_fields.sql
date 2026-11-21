-- =============================================================================
-- Place fields (F-41)
-- Members add and edit places directly (RLS + column grants from the
-- multi_group migration); these checks keep what they write within the spec:
-- the four known tags, and sane lengths for the free-text fields.
-- =============================================================================

alter table public.places
  add constraint places_tags_known
    check (tags <@ array['fast', 'vegetarian-friendly', 'takeaway', 'cozy']::text[]),
  add constraint places_cuisine_length
    check (cuisine is null or char_length(cuisine) between 1 and 60),
  add constraint places_notes_length
    check (notes is null or char_length(notes) <= 300);
