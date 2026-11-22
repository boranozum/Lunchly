-- =============================================================================
-- Scheduled imports: Turkish public holidays (F-93) and weather (F-60, F-61)
--
-- pg_cron calls two Edge Functions through pg_net:
--   holidays  monthly; imports this year's and next year's holidays from
--             Nager.Date into public.holidays
--   weather   every 5 minutes; for open polls, fetches Open-Meteo for the
--             office, stores it on the poll and sets is_bad_weather
--
-- The functions write only through the two service-role RPCs below.
--
-- Each project needs two Vault secrets, set outside migrations:
--   project_url  e.g. https://<ref>.supabase.co
--   cron_secret  shared with the functions' CRON_SECRET, so only the
--                scheduler can trigger them
-- Without them (e.g. on the local stack) the jobs do nothing.
-- =============================================================================

create extension if not exists pg_net with schema extensions;

-- Calls an Edge Function in the background. Returns the pg_net request id,
-- or null when the project isn't set up for it.
create function private.call_edge_function(p_name text, p_body jsonb default '{}')
returns bigint
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_url     text;
  v_secret  text;
begin
  select decrypted_secret into v_url from vault.decrypted_secrets where name = 'project_url';
  select decrypted_secret into v_secret from vault.decrypted_secrets where name = 'cron_secret';
  if v_url is null or v_secret is null then
    return null;
  end if;
  return net.http_post(
    url := rtrim(v_url, '/') || '/functions/v1/' || p_name,
    body := p_body,
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'x-cron-secret', v_secret
    ),
    timeout_milliseconds := 30000
  );
end;
$$;

-- -----------------------------------------------------------------------------
-- Holidays
-- -----------------------------------------------------------------------------
-- p_rows: [{ "date": "2026-05-27", "name_tr": "...", "name_en": "..." }, ...]
create function public.import_holidays(p_rows jsonb)
returns int
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_count int;
begin
  insert into public.holidays (holiday_date, name_tr, name_en)
  select (r ->> 'date')::date, r ->> 'name_tr', r ->> 'name_en'
  from jsonb_array_elements(p_rows) r
  on conflict (holiday_date) do update
    set name_tr = excluded.name_tr,
        name_en = excluded.name_en
    where (public.holidays.name_tr, public.holidays.name_en)
          is distinct from (excluded.name_tr, excluded.name_en);
  get diagnostics v_count = row_count;
  return v_count;
end;
$$;

-- -----------------------------------------------------------------------------
-- Weather
-- -----------------------------------------------------------------------------
-- Stores the weather on an open poll. When the day turns bad, places beyond
-- the bad-weather walking limit leave the generated shortlist (unless someone
-- already approved them, or a member proposed them) and the free slots are
-- refilled from places close enough (F-40, F-61).
create function public.apply_weather(p_poll_id bigint, p_weather jsonb, p_bad boolean)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_poll   public.polls;
  v_limit  smallint;
begin
  select * into v_poll from public.polls where id = p_poll_id for update;
  if not found or v_poll.status <> 'open' then
    return;
  end if;

  update public.polls
  set weather = p_weather, is_bad_weather = p_bad
  where id = p_poll_id;

  if p_bad and not v_poll.is_bad_weather then
    select bad_weather_max_walk_minutes into v_limit
    from public.groups where id = v_poll.group_id;

    delete from public.poll_candidates c
    using public.places pl
    where c.poll_id = p_poll_id
      and pl.id = c.place_id
      and c.source <> 'proposal'
      and c.vetoed_at is null
      and pl.walk_minutes > v_limit
      and not exists (
        select 1 from public.approvals a
        where a.poll_id = c.poll_id and a.place_id = c.place_id
      );
    perform private.generate_shortlist(p_poll_id);
  end if;
end;
$$;

-- Server-side only: the Edge Functions call these with the service role.
revoke execute on function private.call_edge_function(text, jsonb) from public, anon, authenticated;
revoke execute on function public.import_holidays(jsonb) from public, anon, authenticated;
revoke execute on function public.apply_weather(bigint, jsonb, boolean) from public, anon, authenticated;
grant execute on function public.import_holidays(jsonb) to service_role;
grant execute on function public.apply_weather(bigint, jsonb, boolean) to service_role;

-- -----------------------------------------------------------------------------
-- Schedules
-- -----------------------------------------------------------------------------
select cron.schedule(
  'lunchly-holidays',
  '0 3 1 * *',
  $$ select private.call_edge_function('holidays') $$
);

select cron.schedule(
  'lunchly-weather',
  '*/5 * * * *',
  $$ select private.call_edge_function('weather') $$
);
