-- =============================================================================
-- Daily report: activity and resource usage, emailed every evening
--
-- The `daily-report` Edge Function (pg_cron job "lunchly-daily-report",
-- 18:00 Europe/Istanbul) reads the day's numbers from
-- public.daily_report_metrics, compares them with the 7 days before, asks
-- Gemini for a short summary and emails it through Resend.
--
--   * private.api_usage: one row per paid external API call made by the
--     Edge Functions (Gemini, Google Places / Routes / Geocoding), written
--     through public.log_api_usage. Kept 90 days.
--   * private.daily_reports: one row per report day, so a report is sent
--     once even if the job runs twice. Keeps the numbers for later.
--
-- Everything here is service-role only: no member can read or write it.
-- =============================================================================

create table private.api_usage (
  id             bigint generated always as identity primary key,
  provider       text not null check (provider in ('gemini', 'google_places', 'google_routes', 'google_geocode')),
  operation      text not null check (char_length(operation) between 1 and 40),
  units          int not null default 1 check (units >= 0),   -- billed units, e.g. route matrix elements
  input_tokens   int check (input_tokens >= 0),
  output_tokens  int check (output_tokens >= 0),               -- includes thinking tokens
  ok             boolean not null default true,
  group_id       uuid references public.groups (id) on delete set null,
  created_at     timestamptz not null default now()
);
create index api_usage_created_at_idx on private.api_usage (created_at);
alter table private.api_usage enable row level security;
revoke all on private.api_usage from public, anon, authenticated;

create table private.daily_reports (
  report_date  date primary key,   -- local Europe/Istanbul date
  status       text not null default 'started' check (status in ('started', 'sent', 'failed')),
  metrics      jsonb,
  summary      text,
  error        text,
  started_at   timestamptz not null default now(),
  finished_at  timestamptz
);
alter table private.daily_reports enable row level security;
revoke all on private.daily_reports from public, anon, authenticated;

-- -----------------------------------------------------------------------------
-- Usage logging (called by the menu, places, geo and daily-report functions)
-- -----------------------------------------------------------------------------
create function public.log_api_usage(
  p_provider       text,
  p_operation      text,
  p_units          int default 1,
  p_input_tokens   int default null,
  p_output_tokens  int default null,
  p_ok             boolean default true,
  p_group_id       uuid default null
)
returns void
language sql
security definer
set search_path = ''
as $$
  insert into private.api_usage (provider, operation, units, input_tokens, output_tokens, ok, group_id)
  values (p_provider, p_operation, coalesce(p_units, 1), p_input_tokens, p_output_tokens,
          coalesce(p_ok, true),
          -- A group that is gone (or a bad id) shouldn't lose the usage row.
          (select g.id from public.groups g where g.id = p_group_id));
$$;

-- -----------------------------------------------------------------------------
-- The day's numbers
-- -----------------------------------------------------------------------------
-- p_date is a local Europe/Istanbul date. Point-in-time values (totals,
-- database and storage size) are as of the call, not of p_date.
create function public.daily_report_metrics(p_date date)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_from  timestamptz := p_date::timestamp at time zone 'Europe/Istanbul';
  v_to    timestamptz := (p_date + 1)::timestamp at time zone 'Europe/Istanbul';
  v_polls bigint[];
  v_result jsonb;
begin
  select coalesce(array_agg(p.id), '{}') into v_polls
  from public.polls p where p.poll_date = p_date;

  select jsonb_build_object(
    'date', p_date,

    'users', jsonb_build_object(
      'total',        (select count(*) from public.profiles),
      'new',          (select count(*) from public.profiles where created_at >= v_from and created_at < v_to),
      'devices_ios',     (select count(*) from public.device_tokens where platform = 'ios'),
      'devices_android', (select count(*) from public.device_tokens where platform = 'android')
    ),

    'groups', jsonb_build_object(
      'total',  (select count(*) from public.groups),
      'new',    (select count(*) from public.groups where created_at >= v_from and created_at < v_to),
      'joins',  (select count(*) from public.group_members where joined_at >= v_from and joined_at < v_to)
    ),

    'polls', (
      select jsonb_build_object(
        'total',        count(*),
        'open',         count(*) filter (where p.status = 'open'),
        'cafeteria',    count(*) filter (where p.outcome = 'cafeteria'),
        'outside',      count(*) filter (where p.outcome = 'outside'),
        'no_decision',  count(*) filter (where p.outcome = 'no_decision'),
        'manual',       count(*) filter (where p.is_manual),
        'forced_close', count(*) filter (where p.close_reason = 'forced'),
        'bad_weather',  count(*) filter (where p.is_bad_weather)
      )
      from public.polls p where p.id = any (v_polls)
    ),

    'votes', jsonb_build_object(
      -- Members of the groups that had a poll: who could have voted.
      'eligible',    (select count(*) from public.group_members m
                      where m.group_id in (select p.group_id from public.polls p where p.id = any (v_polls))),
      'voters',      (select count(distinct u) from (
                        select user_id u from public.step1_votes where poll_id = any (v_polls)
                        union all select user_id from public.approvals where poll_id = any (v_polls)
                        union all select user_id from public.vetoes where poll_id = any (v_polls)) x),
      'step1',       (select count(*) from public.step1_votes where poll_id = any (v_polls)),
      'approvals',   (select count(*) from public.approvals where poll_id = any (v_polls)),
      'super_likes', (select count(*) from public.approvals where poll_id = any (v_polls) and is_super),
      'vetoes',      (select count(*) from public.vetoes where poll_id = any (v_polls))
    ),

    'ratings', (
      select jsonb_build_object('count', count(*), 'avg_stars', round(avg(r.stars), 2))
      from public.lunch_ratings r where r.created_at >= v_from and r.created_at < v_to
    ),

    'menus', jsonb_build_object(
      'published', (select count(*) from public.menus where menu_date = p_date),
      'reads',     (select count(*) from private.menu_reads where created_at >= v_from and created_at < v_to)
    ),

    'push', (
      select jsonb_build_object(
        'jobs',    count(*),
        'sent',    count(*) filter (where j.sent_at is not null),
        'pending', count(*) filter (where j.sent_at is null)
      )
      from private.push_jobs j where j.created_at >= v_from and j.created_at < v_to
    ),

    'feedback', jsonb_build_object(
      'new',          (select count(*) from private.app_feedback where created_at >= v_from and created_at < v_to),
      'bugs',         (select count(*) from private.app_feedback where created_at >= v_from and created_at < v_to and kind = 'bug'),
      'notion_stuck', (select count(*) from private.app_feedback where notion_page_id is null and notion_attempts >= 5)
    ),

    'api', coalesce((
      select jsonb_agg(jsonb_build_object(
               'provider', a.provider, 'operation', a.operation,
               'calls', a.calls, 'failed', a.failed, 'units', a.units,
               'input_tokens', a.input_tokens, 'output_tokens', a.output_tokens)
             order by a.provider, a.operation)
      from (
        select u.provider, u.operation,
               count(*) calls,
               count(*) filter (where not u.ok) failed,
               sum(u.units) units,
               sum(u.input_tokens) input_tokens,
               sum(u.output_tokens) output_tokens
        from private.api_usage u
        where u.created_at >= v_from and u.created_at < v_to
        group by u.provider, u.operation
      ) a
    ), '[]'::jsonb),

    'storage', jsonb_build_object(
      'db_bytes', pg_catalog.pg_database_size(pg_catalog.current_database()),
      'buckets',  coalesce((
        select jsonb_object_agg(b.bucket_id, jsonb_build_object('objects', b.objects, 'bytes', b.bytes))
        from (
          select o.bucket_id, count(*) objects,
                 coalesce(sum((o.metadata->>'size')::bigint), 0) bytes
          from storage.objects o group by o.bucket_id
        ) b
      ), '{}'::jsonb)
    )
  ) into v_result;

  return v_result;
end;
$$;

-- -----------------------------------------------------------------------------
-- Send once per day
-- -----------------------------------------------------------------------------
-- True when the caller should build and send the report for p_date: not sent
-- yet and not being built by another run (started in the last 10 minutes).
-- p_force sends it again anyway.
create function public.start_daily_report(p_date date, p_force boolean default false)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_row private.daily_reports;
begin
  select * into v_row from private.daily_reports where report_date = p_date for update;
  if found and not p_force and (
       v_row.status = 'sent' or
       (v_row.status = 'started' and v_row.started_at > now() - interval '10 minutes')) then
    return false;
  end if;

  insert into private.daily_reports (report_date) values (p_date)
  on conflict (report_date) do update
    set status = 'started', started_at = now(), finished_at = null, error = null;
  return true;
end;
$$;

-- Records the outcome (p_error null = sent) and drops usage rows older than
-- 90 days.
create function public.finish_daily_report(
  p_date     date,
  p_metrics  jsonb,
  p_summary  text default null,
  p_error    text default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  update private.daily_reports
  set status = case when p_error is null then 'sent' else 'failed' end,
      metrics = p_metrics,
      summary = p_summary,
      error = left(p_error, 500),
      finished_at = now()
  where report_date = p_date;

  delete from private.api_usage where created_at < now() - interval '90 days';
end;
$$;

revoke execute on function public.log_api_usage(text, text, int, int, int, boolean, uuid) from public, anon, authenticated;
revoke execute on function public.daily_report_metrics(date) from public, anon, authenticated;
revoke execute on function public.start_daily_report(date, boolean) from public, anon, authenticated;
revoke execute on function public.finish_daily_report(date, jsonb, text, text) from public, anon, authenticated;
grant execute on function public.log_api_usage(text, text, int, int, int, boolean, uuid) to service_role;
grant execute on function public.daily_report_metrics(date) to service_role;
grant execute on function public.start_daily_report(date, boolean) to service_role;
grant execute on function public.finish_daily_report(date, jsonb, text, text) to service_role;

-- -----------------------------------------------------------------------------
-- Schedule: 15:00 UTC = 18:00 in Turkey (no daylight saving), every day.
-- -----------------------------------------------------------------------------
select cron.schedule(
  'lunchly-daily-report',
  '0 15 * * *',
  $$ select private.call_edge_function('daily-report') $$
);
