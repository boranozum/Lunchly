-- =============================================================================
-- Leaving or being removed from a group (F-94)
--
-- Someone who is no longer in the group shouldn't decide today's lunch: their
-- Step 1 vote and Step 2 approvals (super-like included) in the group's open
-- poll are removed. Closed polls keep their history. Vetoes and proposals
-- stay: they already changed the shortlist that others voted on.
-- =============================================================================

create function private.drop_open_poll_votes()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  delete from public.step1_votes v
  using public.polls p
  where v.poll_id = p.id
    and p.group_id = old.group_id
    and p.status = 'open'
    and v.user_id = old.user_id;

  delete from public.approvals a
  using public.polls p
  where a.poll_id = p.id
    and p.group_id = old.group_id
    and p.status = 'open'
    and a.user_id = old.user_id;

  return old;
end;
$$;

revoke execute on function private.drop_open_poll_votes() from public, anon, authenticated;

create trigger group_members_drop_open_poll_votes
  after delete on public.group_members
  for each row execute function private.drop_open_poll_votes();
