-- =============================================================================
-- In-app feedback from testers (design boards 91–98)
--
-- "Geri bildirim gönder" in the profile sheet sends a bug report, an idea or
-- anything else, with an optional (annotated) screenshot. Feedback goes to the
-- developer only: the table lives in `private`, so no client can read it, not
-- even its author. Read it in the dashboard's Table Editor (schema `private`).
--
-- The app sends its version, platform, OS and device model as `context`, and
-- the group that was open. The author's name is not copied: user_id points at
-- the profile, and the feedback goes with the account (cascade) when it is
-- deleted. The delete-account Edge Function removes the screenshots too.
--
-- Screenshots live in the private `feedback` bucket at `<user id>/<name>.png`
-- (or .jpg). Users can upload into their own folder and delete from it, but
-- not read back: only the service role (dashboard, Edge Functions) can.
-- =============================================================================

create table private.app_feedback (
  id               bigint generated always as identity primary key,
  user_id          uuid not null references public.profiles (id) on delete cascade,
  group_id         uuid references public.groups (id) on delete set null,
  kind             text not null check (kind in ('bug', 'idea', 'other')),
  message          text not null check (length(message) between 1 and 2000),
  screenshot_path  text,
  context          jsonb not null default '{}'::jsonb
                   check (jsonb_typeof(context) = 'object' and pg_column_size(context) <= 2048),
  status           text not null default 'new' check (status in ('new', 'seen', 'done')),
  created_at       timestamptz not null default now()
);

create index app_feedback_user_created_idx on private.app_feedback (user_id, created_at);
create index app_feedback_group_id_idx on private.app_feedback (group_id);
alter table private.app_feedback enable row level security;
revoke all on private.app_feedback from public, anon, authenticated;

-- -----------------------------------------------------------------------------
-- Storage: screenshots, write-only for their owner
-- -----------------------------------------------------------------------------
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('feedback', 'feedback', false, 5242880, array['image/png', 'image/jpeg'])
on conflict (id) do update
  set public = excluded.public,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;

create policy "feedback: insert own" on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'feedback'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

create policy "feedback: delete own" on storage.objects
  for delete to authenticated
  using (
    bucket_id = 'feedback'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

-- -----------------------------------------------------------------------------
-- Send
-- -----------------------------------------------------------------------------
-- p_kind: bug | idea | other. p_message is trimmed, 1–2000 characters.
-- p_group_id: the group that was open, or null; must be one of the user's.
-- p_screenshot_path: an object the user uploaded to the `feedback` bucket.
-- p_context: { app_version, build, platform, os_version, device, locale }
-- (other keys are dropped). At most 20 a day per user.
-- Returns the new feedback id.
create function public.submit_feedback(
  p_kind            text,
  p_message         text,
  p_group_id        uuid default null,
  p_screenshot_path text default null,
  p_context         jsonb default '{}'::jsonb
)
returns bigint
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid     uuid := private.require_profile();
  v_message text := btrim(coalesce(p_message, ''));
  v_context jsonb;
  v_id      bigint;
begin
  if p_kind is null or p_kind not in ('bug', 'idea', 'other') then
    raise exception 'invalid_feedback_kind';
  end if;
  if v_message = '' then
    raise exception 'feedback_empty';
  end if;
  if length(v_message) > 2000 then
    raise exception 'feedback_too_long';
  end if;
  if p_group_id is not null
     and p_group_id not in (select private.my_group_ids()) then
    raise exception 'group_not_found';
  end if;
  if p_screenshot_path is not null then
    if p_screenshot_path !~ ('^' || v_uid::text || '/[A-Za-z0-9_-]{1,64}\.(png|jpg)$') then
      raise exception 'invalid_screenshot_path' using errcode = '22023';
    end if;
    if not exists (
      select 1 from storage.objects o
      where o.bucket_id = 'feedback' and o.name = p_screenshot_path
    ) then
      raise exception 'screenshot_not_found' using errcode = 'P0002';
    end if;
  end if;
  if (select count(*) from private.app_feedback f
      where f.user_id = v_uid and f.created_at > now() - interval '1 day') >= 20 then
    raise exception 'feedback_rate_limited';
  end if;

  -- Known keys only, as short strings.
  select coalesce(jsonb_object_agg(e.key, left(e.value, 100)), '{}'::jsonb)
  into v_context
  from jsonb_each_text(case when jsonb_typeof(p_context) = 'object' then p_context else '{}'::jsonb end) e
  where e.key in ('app_version', 'build', 'platform', 'os_version', 'device', 'locale');

  insert into private.app_feedback (user_id, group_id, kind, message, screenshot_path, context)
  values (v_uid, p_group_id, p_kind, v_message, p_screenshot_path, v_context)
  returning id into v_id;
  return v_id;
end;
$$;

revoke execute on function public.submit_feedback(text, text, uuid, text, jsonb) from public, anon;
grant execute on function public.submit_feedback(text, text, uuid, text, jsonb) to authenticated;

-- -----------------------------------------------------------------------------
-- Reading in the dashboard: one row per feedback with the author and group
-- names. Owned by postgres in `private`, so only the dashboard/service role.
-- -----------------------------------------------------------------------------
create view private.app_feedback_inbox
with (security_invoker = true) as
select f.id, f.created_at, f.status, f.kind, f.message,
       p.display_name as author, g.name as group_name,
       f.context->>'app_version' || ' (' || coalesce(f.context->>'build', '?') || ')' as version,
       f.context->>'platform' as platform, f.context->>'os_version' as os_version,
       f.context->>'device' as device, f.screenshot_path
from private.app_feedback f
join public.profiles p on p.id = f.user_id
left join public.groups g on g.id = f.group_id
order by f.created_at desc;

revoke all on private.app_feedback_inbox from public, anon, authenticated;
