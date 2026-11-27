-- =============================================================================
-- Post-lunch rating: a new reason, "not enough parking" (tester feedback)
--
-- Builds ≤ 6 don't know the key; they skip it when they read the summary.
-- =============================================================================

alter table private.lunch_feedback drop constraint lunch_feedback_reasons_check;
alter table private.lunch_feedback add constraint lunch_feedback_reasons_check
  check (reasons <@ array['slow', 'taste', 'portion', 'price', 'crowded', 'clean', 'parking']);

create or replace function public.rate_lunch_stars(
  p_poll_id bigint,
  p_stars   int,
  p_reasons text[] default '{}',
  p_note    text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid  uuid := (select auth.uid());
  v_poll record;
  v_note text := nullif(btrim(coalesce(p_note, '')), '');
begin
  select p.id, p.status, p.outcome, p.winner_place_id
  into v_poll
  from public.polls p
  where p.id = p_poll_id
    and p.group_id in (select private.my_group_ids());
  if not found then
    raise exception 'poll_not_found';
  end if;
  if v_poll.status <> 'closed' or v_poll.outcome <> 'outside' or v_poll.winner_place_id is null then
    raise exception 'poll_not_rateable';
  end if;
  if p_stars is not null and p_stars not between 0 and 5 then
    raise exception 'invalid_rating';
  end if;
  if not coalesce(p_reasons, '{}') <@ array['slow', 'taste', 'portion', 'price', 'crowded', 'clean', 'parking'] then
    raise exception 'invalid_reason';
  end if;
  if length(v_note) > 280 then
    raise exception 'note_too_long';
  end if;

  if p_stars between 1 and 5 then
    insert into public.lunch_ratings (poll_id, user_id, stars)
    values (p_poll_id, v_uid, p_stars)
    on conflict (poll_id, user_id) do update
      set stars = excluded.stars, created_at = now();
  else
    delete from public.lunch_ratings where poll_id = p_poll_id and user_id = v_uid;
  end if;

  if p_stars between 0 and 3 then
    insert into private.lunch_feedback (poll_id, user_id, not_went, reasons, note)
    values (
      p_poll_id, v_uid, p_stars = 0,
      case when p_stars > 0 then (select coalesce(array_agg(distinct r), '{}')
                                  from unnest(coalesce(p_reasons, '{}')) r)
           else '{}' end,
      case when p_stars > 0 then v_note end)
    on conflict (poll_id, user_id) do update
      set not_went = excluded.not_went,
          reasons = excluded.reasons,
          note = excluded.note,
          updated_at = now();
  else
    delete from private.lunch_feedback where poll_id = p_poll_id and user_id = v_uid;
  end if;

  return public.lunch_rating_summary(p_poll_id);
end;
$$;
