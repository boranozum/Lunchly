---
name: delete-test-accounts
description: Delete Lunchly user accounts by email (usually the developer's own test accounts) so sign-up and onboarding can be tested again from scratch. Removes the auth user, profile, memberships, votes, profile photos, and any group left with no members. Use when the user asks to delete, remove, reset, or wipe their (test) accounts or users.
argument-hint: "[email ...] [--local | --remote | --both]"
---

# Delete test accounts

Deletes Lunchly accounts by email on the hosted project (default) or the local stack.

Deleting a row in `auth.users` cascades to `profiles`, `group_members`, votes,
absences, ratings, and device tokens. Two things do **not** go with it, so this
skill handles them:

- **Groups left with no members.** The app deletes a group when its last member
  leaves (`leave_group`), so a group whose only members are being deleted is
  deleted too.
- **Profile photos** in the `avatars` bucket (`avatars/<user id>/…`). Storage
  objects must be removed through the Storage API, not SQL.

## Inputs

- **Emails:** from the arguments. If none are given and the user said "my
  accounts", use their test accounts from memory (`test-accounts`). If there
  are still none, ask which emails to delete.
- **Target:** `--remote` (hosted project, the default), `--local`, or `--both`.
  The query commands below take `--remote` for the hosted project and no flag
  for the local stack.

## Steps

### 1. Look up (read-only)

Run for each target, with the emails as a SQL list:

```sh
supabase db query [--remote] --read-only "
select u.id, u.email, p.display_name,
  (select count(*) from storage.objects o
    where o.bucket_id = 'avatars' and (storage.foldername(o.name))[1] = u.id::text) as photos,
  (select string_agg(g.name || ' [' || gm.role || ', members=' ||
     (select count(*) from public.group_members x where x.group_id = g.id) || ']', '; ')
   from public.group_members gm join public.groups g on g.id = gm.group_id
   where gm.user_id = u.id) as groups
from auth.users u left join public.profiles p on p.id = u.id
where u.email in (<emails>)" < /dev/null
```

Then check for groups that would be left **without an admin** (a deleted user
is the last admin and other people remain):

```sh
supabase db query [--remote] --read-only "
with doomed as (select id from auth.users where email in (<emails>))
select g.name,
  (select count(*) from public.group_members m
    where m.group_id = g.id and m.user_id not in (select id from doomed)) as others_left
from public.groups g
where exists (select 1 from public.group_members m
               where m.group_id = g.id and m.role = 'admin' and m.user_id in (select id from doomed))
  and not exists (select 1 from public.group_members m
               where m.group_id = g.id and m.role = 'admin' and m.user_id not in (select id from doomed))
  and exists (select 1 from public.group_members m
               where m.group_id = g.id and m.user_id not in (select id from doomed))" < /dev/null
```

- No accounts found: say so for that target and stop there.
- Any rows from the second query: **stop and ask** the user what to do (for
  example, promote another member first). Deleting would leave real people in a
  group nobody can manage.

### 2. Tell the user what will be deleted

List per target: each account, the groups that will be deleted along with it
(only those whose remaining members are all being deleted), and the photo
count. The user asking to delete these accounts is the confirmation for the
accounts, their own data, and those member-less groups. Ask first before
deleting anything else.

### 3. Delete photos

For each user with photos (before deleting the user, while the id is known):

```sh
supabase storage rm --experimental [--remote] --yes -r ss:///avatars/<user id>/ < /dev/null
```

### 4. Delete groups and users in one transaction

The hosted project refuses changes without `--yes`. The user's request is the
consent, so pass it.

```sh
supabase db query [--remote] --yes "
begin;
with doomed as (select id from auth.users where email in (<emails>))
delete from public.groups g
where exists (select 1 from public.group_members m
               where m.group_id = g.id and m.user_id in (select id from doomed))
  and not exists (select 1 from public.group_members m
               where m.group_id = g.id and m.user_id not in (select id from doomed));
delete from auth.users where email in (<emails>);
commit;" < /dev/null
```

### 5. Verify

Re-run the first lookup query; it must return no rows. Check that the deleted
group names are gone and that `supabase storage ls --experimental [--remote]
ss:///avatars/<user id>/` lists nothing. Report what was deleted per target, and
any failures, plainly.

## Rules

- Always pass `< /dev/null` so the CLI never waits on a prompt.
- Never print or fetch secret or service-role keys; the CLI authenticates on its
  own.
- Only delete accounts the user named (or their memorized test accounts). Never
  widen the email match (no `like` patterns).
- This deletes data, not schema; no migration is involved.
