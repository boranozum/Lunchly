-- =============================================================================
-- Import places from another group (F-44)
--
-- A member copies places from other groups they belong to into one of their
-- groups (TestFlight feedback: "import from group" when creating a group or
-- adding places).
--
-- What is copied: name, cuisine, price level, tags, Google place id and
-- coordinates. Never notes, ratings, visits or the archived flag; created_by
-- becomes the caller.
--
-- Travel times depend on the office: when the two groups' offices are less
-- than 300 m apart, walking and driving times and the pinned mode are copied;
-- otherwise they are left empty and the app asks the `places` function for
-- routed times. travel_mode is worked out by the places_set_travel_mode
-- trigger with the target group's walking limit.
--
-- Duplicates: a source place matches a target place with the same Google
-- place id, or (when either has no Google id) the same name, ignoring case
-- and surrounding spaces. A match that is active is skipped; an archived one
-- is restored. Places selected twice (e.g. the same restaurant from two
-- groups) are imported once.
--
-- Error codes: not_a_member, invalid_import (no ids or more than 100),
-- place_not_found (a place that is archived, in the target group itself, or
-- in a group the caller isn't in, without telling which).
-- =============================================================================

-- -----------------------------------------------------------------------------
-- Great-circle distance in metres (haversine)
-- -----------------------------------------------------------------------------
create function private.distance_m(
  p_lat1 double precision,
  p_lng1 double precision,
  p_lat2 double precision,
  p_lng2 double precision
)
returns double precision
language sql
immutable
set search_path = ''
as $$
  select 2 * 6371000 * asin(sqrt(
    power(sin(radians(p_lat2 - p_lat1) / 2), 2)
    + cos(radians(p_lat1)) * cos(radians(p_lat2))
      * power(sin(radians(p_lng2 - p_lng1) / 2), 2)
  ));
$$;

revoke execute on function private.distance_m(double precision, double precision, double precision, double precision)
  from public, anon, authenticated;

-- -----------------------------------------------------------------------------
-- import_places
-- -----------------------------------------------------------------------------
create function public.import_places(p_group_id uuid, p_place_ids bigint[])
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid       uuid;
  v_ids       bigint[];
  v_target    public.groups;
  v_src       record;
  v_match     public.places;
  v_new_id    bigint;
  v_same      boolean;
  v_imported  bigint[] := '{}';
  v_restored  bigint[] := '{}';
  v_skipped   int := 0;
begin
  v_uid := private.require_group_member(p_group_id);

  select coalesce(array_agg(distinct x), '{}') into v_ids
  from unnest(p_place_ids) as x
  where x is not null;

  if cardinality(v_ids) = 0 or cardinality(v_ids) > 100 then
    raise exception 'invalid_import';
  end if;

  -- One import at a time per group, so two people can't add the same name twice.
  select * into v_target from public.groups where id = p_group_id for update;

  if (
    select count(*)
    from public.places pl
    where pl.id = any (v_ids)
      and not pl.is_archived
      and pl.group_id <> p_group_id
      and exists (
        select 1 from public.group_members gm
        where gm.group_id = pl.group_id and gm.user_id = v_uid
      )
  ) <> cardinality(v_ids) then
    raise exception 'place_not_found';
  end if;

  for v_src in
    select pl.*, g.office_lat as src_office_lat, g.office_lng as src_office_lng
    from public.places pl
    join public.groups g on g.id = pl.group_id
    where pl.id = any (v_ids)
    order by pl.id
  loop
    select * into v_match
    from public.places t
    where t.group_id = p_group_id
      and (
        (v_src.google_place_id is not null and t.google_place_id = v_src.google_place_id)
        or (
          (v_src.google_place_id is null or t.google_place_id is null)
          and lower(btrim(t.name)) = lower(btrim(v_src.name))
        )
      )
    order by t.is_archived, t.id
    limit 1;

    if found then
      if v_match.is_archived then
        update public.places set is_archived = false where id = v_match.id;
        v_restored := v_restored || v_match.id;
      else
        v_skipped := v_skipped + 1;
      end if;
      continue;
    end if;

    v_same := v_target.office_lat is not null
      and v_src.src_office_lat is not null
      and private.distance_m(v_target.office_lat, v_target.office_lng,
                             v_src.src_office_lat, v_src.src_office_lng) < 300;

    insert into public.places (
      group_id, name, cuisine, price_level, tags, google_place_id, lat, lng,
      walk_minutes, drive_minutes, fixed_travel_mode, created_by
    )
    values (
      p_group_id, v_src.name, v_src.cuisine, v_src.price_level, v_src.tags,
      v_src.google_place_id, v_src.lat, v_src.lng,
      case when v_same then v_src.walk_minutes end,
      case when v_same then v_src.drive_minutes end,
      case when v_same then v_src.fixed_travel_mode end,
      v_uid
    )
    returning id into v_new_id;

    v_imported := v_imported || v_new_id;
  end loop;

  return jsonb_build_object(
    'imported', to_jsonb(v_imported),
    'restored', to_jsonb(v_restored),
    'skipped', v_skipped
  );
end;
$$;

comment on function public.import_places(uuid, bigint[]) is
  'Copies places from the caller''s other groups into p_group_id (F-44). Returns {imported, restored, skipped}.';

revoke execute on function public.import_places(uuid, bigint[]) from public, anon;
grant execute on function public.import_places(uuid, bigint[]) to authenticated;
