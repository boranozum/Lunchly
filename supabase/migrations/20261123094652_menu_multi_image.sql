-- =============================================================================
-- Menus from several screenshots (F-50 – F-52)
--
-- The cafeteria posts the menu as more than one Instagram story (main course;
-- sides and desserts). A menu now keeps up to 4 screenshot paths, and
-- publish_menu can add dishes to today's menu instead of replacing it.
-- =============================================================================

alter table public.menus add column image_paths text[] not null default '{}'
  constraint menus_image_paths_max check (cardinality(image_paths) <= 4);

update public.menus set image_paths = array[image_path] where image_path is not null;

alter table public.menus drop column image_path;

-- How two dish names are compared when adding to a menu: case (Turkish
-- rules: İ/i and I/ı), surrounding and repeated spaces don't matter.
-- The app's dishKey() in menu_repository.dart must match.
create function private.dish_key(p_name text)
returns text
language sql
immutable
set search_path = ''
as $$
  select regexp_replace(lower(translate(btrim(p_name), 'İI', 'iı')), '\s+', ' ', 'g');
$$;

drop function public.publish_menu(uuid, date, text, jsonb);

-- Publishes the group's menu for a day.
--   p_mode 'replace': the given dishes and screenshots become the menu.
--   p_mode 'add':     dishes not on the menu yet are added (by name, see
--                     private.dish_key), screenshots are appended (the newest
--                     4 are kept). With no menu yet it is the same as replace.
-- Every path in p_image_paths must live under '<group_id>/' in menu-images.
create function public.publish_menu(
  p_group_id     uuid,
  p_menu_date    date,
  p_image_paths  text[],
  p_items        jsonb,
  p_mode         text default 'replace'
)
returns bigint
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid      uuid := private.require_group_member(p_group_id);
  v_paths    text[] := coalesce(p_image_paths, '{}');
  v_menu_id  bigint;
  v_old      text[];
begin
  if p_mode is null or p_mode not in ('replace', 'add') then
    raise exception 'invalid_menu_mode';
  end if;
  if cardinality(v_paths) > 4 then
    raise exception 'too_many_images';
  end if;
  if exists (select 1 from unnest(v_paths) p
             where p is null or p not like p_group_id::text || '/%' or p like '%..%') then
    raise exception 'invalid_image_path';
  end if;
  if jsonb_typeof(p_items) is distinct from 'array' or jsonb_array_length(p_items) = 0 then
    raise exception 'menu_items_required';
  end if;

  -- Serialize publishes of the same menu, so two people adding at once both land.
  perform pg_advisory_xact_lock(hashtext('menu:' || p_group_id::text || ':' || p_menu_date::text));

  select id, image_paths into v_menu_id, v_old
  from public.menus
  where group_id = p_group_id and menu_date = p_menu_date;

  if v_menu_id is null or p_mode = 'replace' then
    insert into public.menus (group_id, menu_date, image_paths, published_by)
    values (p_group_id, p_menu_date, v_paths, v_uid)
    on conflict (group_id, menu_date) do update
      set image_paths  = excluded.image_paths,
          published_by = excluded.published_by,
          published_at = now()
    returning id into v_menu_id;

    delete from public.menu_items where menu_id = v_menu_id;

    insert into public.menu_items (menu_id, category, name_tr, name_en, position)
    select
      v_menu_id,
      e.item ->> 'category',
      trim(e.item ->> 'name_tr'),
      nullif(trim(e.item ->> 'name_en'), ''),
      (e.ord - 1)::smallint
    from jsonb_array_elements(p_items) with ordinality as e(item, ord);

    return v_menu_id;
  end if;

  -- Add: keep the newest 4 screenshots.
  v_paths := v_old || v_paths;
  if cardinality(v_paths) > 4 then
    v_paths := v_paths[cardinality(v_paths) - 3 :];
  end if;
  update public.menus
  set image_paths = v_paths, published_by = v_uid, published_at = now()
  where id = v_menu_id;

  -- New dishes go after the existing ones (each name once, first one wins)...
  insert into public.menu_items (menu_id, category, name_tr, name_en, position)
  select v_menu_id, n.category, n.name_tr, n.name_en, (1000 + n.ord)::smallint
  from (
    select distinct on (private.dish_key(e.item ->> 'name_tr'))
      e.item ->> 'category' as category,
      trim(e.item ->> 'name_tr') as name_tr,
      nullif(trim(e.item ->> 'name_en'), '') as name_en,
      e.ord
    from jsonb_array_elements(p_items) with ordinality as e(item, ord)
    order by private.dish_key(e.item ->> 'name_tr'), e.ord
  ) n
  where not exists (
    select 1 from public.menu_items i
    where i.menu_id = v_menu_id and private.dish_key(i.name_tr) = private.dish_key(n.name_tr)
  );

  -- ...then the whole menu is ordered by category again.
  update public.menu_items i
  set position = r.pos
  from (
    select id, (row_number() over (
             order by array_position(array['soup', 'main', 'side', 'dessert', 'other'], category), position, id
           ) - 1)::smallint as pos
    from public.menu_items
    where menu_id = v_menu_id
  ) r
  where i.id = r.id;

  return v_menu_id;
end;
$$;

revoke execute on function public.publish_menu(uuid, date, text[], jsonb, text) from public, anon;
grant execute on function public.publish_menu(uuid, date, text[], jsonb, text) to authenticated;
