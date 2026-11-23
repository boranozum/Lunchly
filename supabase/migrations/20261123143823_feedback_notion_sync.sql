-- =============================================================================
-- Copy tester feedback to Notion (the "Geri bildirimler" database)
--
-- The `feedback-notion` Edge Function creates one Notion page per row of
-- private.app_feedback, with the screenshot uploaded to Notion, and moves
-- pages to the Notion trash when their feedback is deleted (the privacy
-- policy promises that deleting the account removes the Notion copies too).
--
--   * New feedback calls the function right away (trigger, through pg_net).
--   * pg_cron calls it every 10 minutes while anything is left to do, so a
--     Notion outage only delays the copy. Five failed tries per row, then it
--     stops; notion_error says why.
--   * Deleting feedback (in practice: the account cascade) puts its Notion
--     page id in private.notion_trash in the same transaction, so a page
--     can't be forgotten even if the function is down.
--
-- The function works only through the service-role RPCs below. Secrets:
-- NOTION_TOKEN, NOTION_FEEDBACK_DB, CRON_SECRET.
-- =============================================================================

alter table private.app_feedback
  add column notion_page_id    text,
  add column notion_claimed_at timestamptz,
  add column notion_attempts   int not null default 0,
  add column notion_error      text;

create index app_feedback_notion_pending_idx on private.app_feedback (id)
  where notion_page_id is null;

create table private.notion_trash (
  page_id    text primary key,
  queued_at  timestamptz not null default now(),
  attempts   int not null default 0,
  last_error text
);
alter table private.notion_trash enable row level security;
revoke all on private.notion_trash from public, anon, authenticated;

-- -----------------------------------------------------------------------------
-- Triggers
-- -----------------------------------------------------------------------------
create function private.feedback_notion_trash()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if old.notion_page_id is not null then
    insert into private.notion_trash (page_id) values (old.notion_page_id)
    on conflict (page_id) do nothing;
  end if;
  return old;
end;
$$;

create trigger app_feedback_notion_trash
  before delete on private.app_feedback
  for each row execute function private.feedback_notion_trash();

-- One call per statement; does nothing without the Vault secrets (locally).
create function private.kick_feedback_notion()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform private.call_edge_function('feedback-notion');
  return null;
end;
$$;

create trigger app_feedback_notion_kick
  after insert on private.app_feedback
  for each statement execute function private.kick_feedback_notion();

create trigger notion_trash_kick
  after insert on private.notion_trash
  for each statement execute function private.kick_feedback_notion();

-- -----------------------------------------------------------------------------
-- Service-role RPCs for the function
-- -----------------------------------------------------------------------------
-- Claims up to p_limit rows to copy (not yet in Notion, under 5 tries, not
-- claimed in the last 5 minutes, so overlapping runs don't make duplicates).
-- [{ id, kind, message, created_at, author, group_name, context,
--    screenshot_path }]
create function public.claim_feedback_for_notion(p_limit int default 10)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_rows jsonb;
begin
  with picked as (
    select f.id
    from private.app_feedback f
    where f.notion_page_id is null
      and f.notion_attempts < 5
      and (f.notion_claimed_at is null or f.notion_claimed_at < now() - interval '5 minutes')
    order by f.id
    limit greatest(p_limit, 1)
    for update skip locked
  ), claimed as (
    update private.app_feedback f
    set notion_claimed_at = now()
    from picked
    where f.id = picked.id
    returning f.*
  )
  select coalesce(jsonb_agg(jsonb_build_object(
           'id', c.id,
           'kind', c.kind,
           'message', c.message,
           'created_at', c.created_at,
           'author', p.display_name,
           'group_name', g.name,
           'context', c.context,
           'screenshot_path', c.screenshot_path
         ) order by c.id), '[]'::jsonb)
  into v_rows
  from claimed c
  join public.profiles p on p.id = c.user_id
  left join public.groups g on g.id = c.group_id;
  return v_rows;
end;
$$;

-- Records the outcome of one copy: the Notion page id, or an error.
create function public.finish_feedback_notion(
  p_id      bigint,
  p_page_id text default null,
  p_error   text default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if p_page_id is not null then
    update private.app_feedback
    set notion_page_id = p_page_id, notion_error = null, notion_claimed_at = null
    where id = p_id;
  else
    update private.app_feedback
    set notion_attempts = notion_attempts + 1,
        notion_error = left(coalesce(p_error, 'unknown'), 500),
        notion_claimed_at = null
    where id = p_id;
  end if;
end;
$$;

-- Notion pages to move to the trash (under 10 tries).
create function public.notion_trash_queue(p_limit int default 20)
returns text[]
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(array_agg(t.page_id order by t.queued_at), '{}')
  from (select page_id, queued_at from private.notion_trash
        where attempts < 10 order by queued_at limit greatest(p_limit, 1)) t;
$$;

-- Done: forget the page. Failed: count the try.
create function public.finish_notion_trash(p_page_id text, p_error text default null)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if p_error is null then
    delete from private.notion_trash where page_id = p_page_id;
  else
    update private.notion_trash
    set attempts = attempts + 1, last_error = left(p_error, 500)
    where page_id = p_page_id;
  end if;
end;
$$;

revoke execute on function private.feedback_notion_trash() from public, anon, authenticated;
revoke execute on function private.kick_feedback_notion() from public, anon, authenticated;
revoke execute on function public.claim_feedback_for_notion(int) from public, anon, authenticated;
revoke execute on function public.finish_feedback_notion(bigint, text, text) from public, anon, authenticated;
revoke execute on function public.notion_trash_queue(int) from public, anon, authenticated;
revoke execute on function public.finish_notion_trash(text, text) from public, anon, authenticated;
grant execute on function public.claim_feedback_for_notion(int) to service_role;
grant execute on function public.finish_feedback_notion(bigint, text, text) to service_role;
grant execute on function public.notion_trash_queue(int) to service_role;
grant execute on function public.finish_notion_trash(text, text) to service_role;

-- -----------------------------------------------------------------------------
-- Retry schedule: every 10 minutes, only when something is waiting.
-- -----------------------------------------------------------------------------
select cron.schedule(
  'lunchly-feedback-notion',
  '*/10 * * * *',
  $$ select private.call_edge_function('feedback-notion')
     where exists (select 1 from private.app_feedback
                   where notion_page_id is null and notion_attempts < 5)
        or exists (select 1 from private.notion_trash where attempts < 10) $$
);
