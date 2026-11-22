-- FCM moves from registration tokens to Firebase Installation IDs (FIDs):
-- the app now registers with firebase_messaging's register()/onRegistered.
-- device_tokens.token holds either kind; the push function tells them apart
-- (an FCM token is "<FID>:<rest>", an FID has no colon).
--
-- When a device first registers its FID, the registration token it used
-- before is still stored and would deliver every push twice. That token starts
-- with the same FID, so registering the FID removes it, whoever it belonged to.

create or replace function public.register_device_token(p_token text, p_platform text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
begin
  if v_uid is null or not exists (select 1 from public.profiles where id = v_uid) then
    raise exception 'profile_required';
  end if;
  if p_platform not in ('android', 'ios') or coalesce(length(p_token), 0) not between 1 and 4096 then
    raise exception 'invalid_device_token';
  end if;

  -- An FID replaces this device's old registration token. (Prefix compare
  -- rather than LIKE: FIDs can contain "_".)
  if strpos(p_token, ':') = 0 then
    delete from public.device_tokens
    where left(token, length(p_token) + 1) = p_token || ':';
  end if;

  insert into public.device_tokens (token, user_id, platform)
  values (p_token, v_uid, p_platform)
  on conflict (token) do update
    set user_id = excluded.user_id,
        platform = excluded.platform,
        updated_at = now();
end;
$$;

revoke execute on function public.register_device_token(text, text) from public, anon;
grant execute on function public.register_device_token(text, text) to authenticated;
