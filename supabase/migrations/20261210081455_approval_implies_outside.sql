-- Approving or super-liking a place without a Step 1 vote counts as voting
-- Outside (tester feedback #22). The vote is a real step1_votes row, so the
-- Outside button lights up and the member can still switch to Cafeteria.
-- An existing Step 1 vote is never changed, vetoes add no vote, and taking an
-- approval back leaves the vote. Like cast_step1_vote, the vote means you're
-- joining today, so it clears an absence for the day.

create function private.imply_outside_vote(p_poll public.polls, p_uid uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.step1_votes (poll_id, user_id, choice)
  values (p_poll.id, p_uid, 'outside')
  on conflict (poll_id, user_id) do nothing;

  if found then
    delete from public.absences
    where group_id = p_poll.group_id and user_id = p_uid and absent_on = p_poll.poll_date;
  end if;
end;
$$;
revoke execute on function private.imply_outside_vote(public.polls, uuid) from public, anon, authenticated;

create or replace function public.set_approval(p_poll_id bigint, p_place_id bigint, p_approved boolean)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_poll  public.polls := private.lock_member_open_poll(p_poll_id);
  v_uid   uuid := (select auth.uid());
begin
  if p_approved then
    if not exists (
      select 1 from public.poll_candidates
      where poll_id = p_poll_id and place_id = p_place_id and vetoed_at is null
    ) then
      raise exception 'candidate_not_available';
    end if;
    insert into public.approvals (poll_id, place_id, user_id)
    values (p_poll_id, p_place_id, v_uid)
    on conflict do nothing;
    perform private.imply_outside_vote(v_poll, v_uid);
  else
    delete from public.approvals
    where poll_id = p_poll_id and place_id = p_place_id and user_id = v_uid;
  end if;
end;
$$;

create or replace function public.set_super_like(p_poll_id bigint, p_place_id bigint)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_poll  public.polls := private.lock_member_open_poll(p_poll_id);
  v_uid   uuid := (select auth.uid());
begin
  perform private.lock_user(v_uid);

  if p_place_id is null then
    update public.approvals set is_super = false
    where poll_id = p_poll_id and user_id = v_uid and is_super;
    return;
  end if;

  if not exists (
    select 1 from public.poll_candidates
    where poll_id = p_poll_id and place_id = p_place_id
  ) then
    raise exception 'candidate_not_available';
  end if;

  if exists (
    select 1 from public.vetoes
    where poll_id = p_poll_id and user_id = v_uid
  ) then
    raise exception 'veto_used_today';
  end if;

  if exists (
    select 1
    from public.approvals a
    join public.polls p on p.id = a.poll_id
    where a.user_id = v_uid
      and a.is_super
      and p.group_id = v_poll.group_id
      and p.id <> p_poll_id
      and date_trunc('week', p.poll_date) = date_trunc('week', v_poll.poll_date)
      and p.outcome is distinct from 'no_decision'
  ) then
    raise exception 'super_like_used_this_week';
  end if;

  update public.approvals set is_super = false
  where poll_id = p_poll_id and user_id = v_uid and is_super and place_id <> p_place_id;

  insert into public.approvals (poll_id, place_id, user_id, is_super)
  values (p_poll_id, p_place_id, v_uid, true)
  on conflict (poll_id, place_id, user_id) do update set is_super = true;

  perform private.imply_outside_vote(v_poll, v_uid);
end;
$$;
