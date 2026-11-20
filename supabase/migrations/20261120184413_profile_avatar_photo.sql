-- Profile photos (onboarding profile step).
--
-- Files live in the private `avatars` bucket at `<user id>/<name>.<ext>`.
-- `profiles.avatar_url` stores that object path (not a URL); the app downloads
-- it with the user's token, so storage RLS decides who can see it:
-- the owner and anyone who shares a group with them.

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('avatars', 'avatars', false, 2097152, array['image/jpeg', 'image/png', 'image/webp'])
on conflict (id) do update
  set public = excluded.public,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;

-- Upload, replace and delete only inside your own folder.
create policy "avatars: insert own" on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'avatars'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

create policy "avatars: update own" on storage.objects
  for update to authenticated
  using (
    bucket_id = 'avatars'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  )
  with check (
    bucket_id = 'avatars'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

create policy "avatars: delete own" on storage.objects
  for delete to authenticated
  using (
    bucket_id = 'avatars'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

-- Read your own photos and those of your group-mates.
create policy "avatars: read own and group-mates'" on storage.objects
  for select to authenticated
  using (
    bucket_id = 'avatars'
    and (
      (storage.foldername(name))[1] = (select auth.uid())::text
      or (storage.foldername(name))[1] in (
        select m.user_id::text
        from public.group_members m
        where m.group_id in (select private.my_group_ids())
      )
    )
  );

-- Point the profile at an uploaded photo, or pass null to remove it.
create function public.set_my_avatar(p_path text)
returns public.profiles
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid      uuid := private.require_profile();
  v_profile  public.profiles;
begin
  if p_path is not null then
    if p_path !~ ('^' || v_uid::text || '/[A-Za-z0-9_-]{1,64}\.(jpg|jpeg|png|webp)$') then
      raise exception 'invalid_avatar_path' using errcode = '22023';
    end if;
    if not exists (
      select 1 from storage.objects o where o.bucket_id = 'avatars' and o.name = p_path
    ) then
      raise exception 'avatar_not_found' using errcode = 'P0002';
    end if;
  end if;

  update public.profiles set avatar_url = p_path where id = v_uid
  returning * into v_profile;
  return v_profile;
end;
$$;

revoke execute on function public.set_my_avatar(text) from public, anon;
grant execute on function public.set_my_avatar(text) to authenticated;
