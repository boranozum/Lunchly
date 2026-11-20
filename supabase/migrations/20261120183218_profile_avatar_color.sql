-- Profile avatar color, picked during onboarding (profile step of the design).
-- Stored as a palette key, not a hex value, so the app can tune each color
-- per theme (light/dark) without a data migration.

alter table public.profiles
  add column avatar_color text not null default 'terracotta'
  check (avatar_color in ('terracotta', 'blue', 'green', 'purple', 'pink', 'slate'));

-- Replace upsert_my_profile with a version that also takes the color.
-- Dropped first: adding a defaulted parameter alongside the old signature
-- would make two-argument calls ambiguous.
drop function public.upsert_my_profile(text, text);

create function public.upsert_my_profile(
  p_display_name text,
  p_locale text default null,
  p_avatar_color text default null
)
returns public.profiles
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid      uuid := (select auth.uid());
  v_profile  public.profiles;
begin
  if v_uid is null then
    raise exception 'not_authenticated' using errcode = '42501';
  end if;
  insert into public.profiles (id, display_name, locale, avatar_color)
  values (v_uid, trim(p_display_name), coalesce(p_locale, 'tr'),
          coalesce(p_avatar_color, 'terracotta'))
  on conflict (id) do update
    set display_name = excluded.display_name,
        locale = coalesce(p_locale, public.profiles.locale),
        avatar_color = coalesce(p_avatar_color, public.profiles.avatar_color)
  returning * into v_profile;
  return v_profile;
end;
$$;

revoke execute on function public.upsert_my_profile(text, text, text) from public, anon;
grant execute on function public.upsert_my_profile(text, text, text) to authenticated;
