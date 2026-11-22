-- =============================================================================
-- In-app account deletion (App Store 5.1.1(v), Google Play)
--
-- The `delete-account` Edge Function calls delete_my_account() with the
-- user's own JWT, then removes the profile photos through the Storage API
-- and the auth user through the Auth admin API. This function does the
-- database part in one transaction, with the same rules as leave_group:
--
--   * The only admin of a group that has other members can't go: raises
--     `last_admin`, with the affected group ids (comma-separated) as DETAIL.
--     Nothing is changed. The app sends them through the leave/heir flow.
--   * Groups where the user is the last member are deleted, as when leaving.
--   * The profile row is deleted. Its foreign keys do the rest:
--       - cascade (personal): group_members, step1_votes, approvals (super-
--         likes included), lunch_ratings, private.lunch_feedback, absences,
--         device_tokens, private.menu_reads. Removing the memberships also
--         fires drop_open_poll_votes, as when leaving.
--       - set null (shared group data, kept anonymous): places.created_by,
--         poll_candidates.proposed_by / vetoed_by (vetoed_at stays, so the
--         veto still counts), menus.published_by, polls.closed_by,
--         groups.created_by.
--
-- Only ever acts on auth.uid(): there is no way to name another user.
-- Calling it twice is harmless (the second call finds nothing to delete).
-- =============================================================================

create function public.delete_my_account()
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid     uuid := (select auth.uid());
  v_blocked text;
begin
  if v_uid is null then
    raise exception 'not_authenticated' using errcode = '42501';
  end if;

  -- Lock the user's groups (like leave_group) so a concurrent role change or
  -- leave can't slip between the check and the delete.
  perform 1 from public.groups g
  where g.id in (select m.group_id from public.group_members m where m.user_id = v_uid)
  order by g.id
  for update;

  select string_agg(m.group_id::text, ',' order by m.joined_at)
  into v_blocked
  from public.group_members m
  where m.user_id = v_uid
    and m.role = 'admin'
    and exists (
      select 1 from public.group_members o
      where o.group_id = m.group_id and o.user_id <> v_uid
    )
    and not exists (
      select 1 from public.group_members o
      where o.group_id = m.group_id and o.user_id <> v_uid and o.role = 'admin'
    );

  if v_blocked is not null then
    raise exception 'last_admin' using detail = v_blocked;
  end if;

  -- Groups nobody else is in go with the account.
  delete from public.groups g
  where g.id in (select m.group_id from public.group_members m where m.user_id = v_uid)
    and not exists (
      select 1 from public.group_members o
      where o.group_id = g.id and o.user_id <> v_uid
    );

  delete from public.profiles where id = v_uid;
end;
$$;

revoke execute on function public.delete_my_account() from public, anon;
grant execute on function public.delete_my_account() to authenticated;
