# Lunchly: Multi-Group Plan

_Decided 2026-11-20. This replaces the "single group" decision from the v1 spec._

## 1. Goal
Any signed-in user can **create a group** or **join one with an invite code**. Each group runs its own daily lunch poll, with its own office location, schedule, places, cafeteria menu, and rules. A user can belong to **several groups** and switches between them in the app.

Groups are private. There's no directory or search, and the only way in is an invite code (later also an invite link).

---

## 2. Product decisions (confirmed 2026-11-20)

| # | Topic | Proposal |
|---|---|---|
| D1 | Groups per user | **Many.** A user can be in several groups and picks the active one with a group switcher. The app remembers the last one used. |
| D2 | Who can create a group | **Any signed-in user.** The creator becomes the group's admin. Soft limit: 10 groups per user. |
| D3 | Group size | Soft limit of 50 members, which keeps polls and notifications sane. |
| D4 | Cafeteria menu | **Per group.** Two groups in the same building each publish their own menu. A shared "building" or "cafeteria" entity is deferred until it's actually needed. |
| D5 | Absences ("not joining today") | **Per group.** You mark yourself absent separately in each group. |
| D6 | Profile (name, avatar, language, notification toggles) | **Global per user.** Role and active status are **per group**. |
| D7 | Places | **Per group.** Each group has its own curated list, and the same Google place can be in several groups. |
| D8 | Holidays | Turkish public holidays are imported once into a **shared** table. Each group's admin can add extra skip days or un-skip a holiday as **per-group overrides**. |
| D9 | Super-like and veto limits | Counted **per group**, so being in two groups gives you the allowance in each. |
| D10 | Invite codes | Unique across all groups, **10 characters** from an unambiguous alphabet (no 0/O/1/I), so codes are hard to guess. The admin can regenerate the code. |
| D11 | Leaving | A member can **leave** a group. The **last admin** must promote someone else first. If the last member leaves, the group is **deleted**. |
| D12 | Deleting a group | An admin can delete a group, which removes all of its polls, places, and menus. The app asks for confirmation by having them type the group name. |
| D13 | Timezone | Each group has its own `timezone` (default Europe/Istanbul). The scheduler respects it. |

---

## 3. Data model changes

### New / changed tables
```
groups                      (was app_settings; one row per group)
  id uuid pk, name, invite_code unique, created_by, created_at
  + every existing settings column: office_lat/lng, timezone, workdays, poll/menu/nudge/rating times,
    bad-weather thresholds, walking limits, rotation window, shortlist mix

group_members               (role and active status move here from profiles)
  group_id, user_id, role ('admin'|'member'), joined_at
  pk (group_id, user_id); index (user_id)

profiles                    (global user data only)
  id, display_name, avatar_url, locale, notify_* toggles      (role, is_active removed)

group_holiday_overrides     (per-group skip / un-skip; global `holidays` stays shared)
  group_id, holiday_date, is_skipped, note
```
Removed members are **deleted** from `group_members`, not deactivated. That makes leaving and rejoining with a code simple.

### `group_id` added to
| Table | Change |
|---|---|
| `places` | `group_id` not null. `google_place_id` becomes unique **per group**. |
| `polls` | `group_id` not null. `unique (group_id, poll_date)` replaces `unique (poll_date)`. |
| `menus` | `group_id` not null. `unique (group_id, menu_date)`. |
| `poll_candidates`, `step1_votes`, `approvals`, `lunch_ratings`, `menu_items` | unchanged; they belong to a group through their poll or menu |
| `absences` | `group_id` not null. Primary key `(group_id, user_id, absent_on)` (D5). |
| `device_tokens` | unchanged (per user) |

### Access rules (RLS)
- `private.is_member()` becomes `private.is_group_member(group_id)`, and `private.is_admin()` becomes `private.is_group_admin(group_id)`. Both are backed by an index on `group_members (user_id, group_id)`.
- Group-scoped tables check membership of the row's group. Child tables (votes, candidates, menu items) check it through their parent poll or menu.
- `profiles`: you can read the profiles of people who share at least one group with you, and your own profile.
- `groups`: members read it, and admins update it. The invite code is visible to members only.
- Storage: menu images go under `menu-images/{group_id}/…`, and the policy checks membership of the group in the path.

### Functions
| Function | Change |
|---|---|
| `create_group(name)` | **new.** Creates the group with defaults and makes the caller admin. |
| `join_group(invite_code)` | Finds the group by code. No display name any more; the profile is set up separately. Rejected if the group is full. |
| `leave_group(group_id)` | **new.** Last-admin and last-member rules from D11. |
| `delete_group(group_id)` | **new.** Admin only. |
| `upsert_my_profile(display_name, locale)` | **new.** Run once after the first sign-in. |
| `regenerate_invite_code(group_id)`, `set_member_role(group_id, …)`, `remove_member(group_id, …)` | take a `group_id`; the admin check is per group |
| Voting RPCs | unchanged signatures (they take a `poll_id`); the membership check goes through the poll's group |
| `publish_menu(group_id, date, …)` | takes a `group_id` |
| weekly-limit checks | scoped to polls of the same group (D9) |
| `try_early_close` | counts the group's members only |
| Scheduler (M3) | a single job runs every 5 minutes and opens or closes polls for **each group** according to that group's times, workdays, timezone, and holidays |

### Migration of the existing data
The live database holds only one profile (Boran) and the old settings row. A new migration, `multi_group`, does the following:
1. **drops the old single group** (the `app_settings` row and its invite code). There is no starting group; Boran creates one in the app and becomes its admin.
2. keeps the profile (display name only; the role moves to `group_members`)
3. creates `groups`, `group_members`, and `group_holiday_overrides`
4. adds `group_id` columns, which is trivial because the tables are empty, and rebuilds the functions and access rules

The applied migrations are left untouched, and everything is tested on the local stack first.

---

## 4. App changes

```
Sign in (email code)
  └─ no profile yet ─► "What's your name?"             (once per user)
       └─ no groups ─► Welcome: [Create a group] [Join with a code]
            ├─ Create: group name → office location (map pin) → poll times (defaults) → share invite code
            └─ Join: invite code → group home
  └─ has groups ─► last active group's home
                     AppBar: group name ▾  →  switch group / create / join
                     Group settings (admin): name, location, schedule, rules, members, invite code
                     Group info (member): members, invite code, Leave group
```
- The active group id is stored on the device; if that group is gone, the app falls back to the first group.
- Push notifications carry `group_id` and open that group.

---

## 5. Spec impact (v1-features.md)
| Feature | Change |
|---|---|
| F-02 | Becomes **create or join**. |
| F-04 | Roles are **per group**. |
| F-90–F-94 | Become **group settings**. |
| new | **F-06** leave group, **F-07** group switcher, **F-08** delete group |
| F-93 | Global import plus per-group overrides |

The milestones stay the same. **M1** gains create/join, the switcher, and leave. The DB rework happens **now**, before M2 (places), while the tables are empty.

---

## 6. Order of work
1. ~~Confirm the decisions above.~~ Done.
2. Write the `multi_group` migration and port the voting test script to multi-group, adding cross-group isolation tests (a member of A can't see or vote in B).
3. Run on the local stack, review, then `db push --remote`.
4. App: profile setup, create/join flow, active-group state, switcher, leave.
5. Update `v1-features.md`, `CLAUDE.md`, and memory.
