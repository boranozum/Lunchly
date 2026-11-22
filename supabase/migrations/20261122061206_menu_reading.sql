-- =============================================================================
-- Reading the cafeteria menu from a screenshot (F-50 – F-53)
--
-- The app uploads the Instagram story screenshot to menu-images/<group_id>/,
-- then asks the `menu` Edge Function to read it with Gemini. Each read (or
-- translation) is a paid API call, so the function first records it here:
-- members only, and at most 20 per person per day.
-- =============================================================================

create table private.menu_reads (
  id          bigint generated always as identity primary key,
  user_id     uuid not null references public.profiles (id) on delete cascade,
  group_id    uuid not null references public.groups (id) on delete cascade,
  created_at  timestamptz not null default now()
);

create index menu_reads_user_created_idx on private.menu_reads (user_id, created_at);

revoke all on private.menu_reads from public, anon, authenticated;

-- Called by the `menu` function with the user's token before calling Gemini.
create function public.start_menu_read(p_group_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := private.require_group_member(p_group_id);
begin
  -- One at a time per user, so parallel requests can't slip past the limit.
  perform pg_advisory_xact_lock(hashtext('menu_read:' || v_uid::text));
  if (select count(*) from private.menu_reads
      where user_id = v_uid and created_at > now() - interval '1 day') >= 20 then
    raise exception 'menu_read_limit';
  end if;

  insert into private.menu_reads (user_id, group_id) values (v_uid, p_group_id);
  delete from private.menu_reads where created_at < now() - interval '30 days';
end;
$$;

revoke execute on function public.start_menu_read(uuid) from public, anon;
grant execute on function public.start_menu_read(uuid) to authenticated;

-- The Today screen shows the menu the moment someone publishes it.
alter publication supabase_realtime add table public.menus;
