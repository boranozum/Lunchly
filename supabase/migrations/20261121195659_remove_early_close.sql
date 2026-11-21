-- =============================================================================
-- No early close
-- A poll now closes only at its closing time (the schedule) or when an admin
-- closes it (force_close_poll). Everyone having voted no longer closes it:
-- in a small group that ended the poll after the first vote, and members can
-- change their vote until the deadline.
--
-- close_reason keeps 'all_voted' as an allowed value so polls already closed
-- that way stay valid.
-- =============================================================================

create or replace function public.cast_step1_vote(p_poll_id bigint, p_choice text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_poll  public.polls := private.lock_member_open_poll(p_poll_id);
  v_uid   uuid := (select auth.uid());
begin
  if p_choice not in ('cafeteria', 'outside') then
    raise exception 'invalid_choice';
  end if;

  insert into public.step1_votes (poll_id, user_id, choice)
  values (p_poll_id, v_uid, p_choice)
  on conflict (poll_id, user_id) do update
    set choice = excluded.choice, updated_at = now();

  -- Voting means you're joining today.
  delete from public.absences
  where group_id = v_poll.group_id and user_id = v_uid and absent_on = v_poll.poll_date;
end;
$$;

-- Marking yourself out still withdraws your Step 1 vote; it just no longer
-- checks for an early close.
create or replace function private.absence_withdraws_vote()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  delete from public.step1_votes v
  using public.polls p
  where p.group_id = new.group_id
    and p.poll_date = new.absent_on
    and p.status = 'open'
    and v.poll_id = p.id
    and v.user_id = new.user_id;
  return null;
end;
$$;

drop function private.try_early_close(bigint);
