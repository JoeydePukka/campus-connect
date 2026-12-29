-- A device is notified only while the sign-in that registered it lasts. Signing
-- out anywhere, or a session ending while the app is closed, stops it here,
-- even when the app never gets the chance to say so.
--
-- Devices registered before this have no session. The app registers its device
-- again whenever it opens, which adds one.

alter table private.push_subscriptions add column session_id uuid;

create function private.session_lasts(p_session uuid, p_user uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from auth.sessions
                  where id = p_session and user_id = p_user
                    and (not_after is null or not_after > now()));
$$;
revoke all on function private.session_lasts(uuid, uuid)
  from public, anon, authenticated, service_role;

create or replace function public.save_push_subscription(p_endpoint text, p_p256dh text, p_auth text)
returns void
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.require_active();
  my_session uuid := (auth.jwt() ->> 'session_id')::uuid;
begin
  -- A signed token can outlive its session for up to an hour.
  if not private.session_lasts(my_session, me) then
    raise exception 'not allowed' using errcode = '42501';
  end if;
  insert into private.push_subscriptions (user_id, endpoint, p256dh, auth, session_id)
  values (me, p_endpoint, p_p256dh, p_auth, my_session)
  on conflict (endpoint) do update
    set user_id = me, p256dh = excluded.p256dh, auth = excluded.auth,
        session_id = my_session, created_at = now();
  delete from private.push_subscriptions where id in (
    select id from private.push_subscriptions where user_id = me
    order by created_at desc, id offset 10);
end $$;

create or replace function public.claim_push_job(p_job uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  j private.push_jobs;
begin
  delete from private.push_jobs where id = p_job and created_at > now() - interval '1 hour'
    returning * into j;
  if j.id is null then return null; end if;
  if j.notification_id is null then return jsonb_build_object('setup', true); end if;
  delete from private.push_subscriptions s using public.notifications n
   where n.id = j.notification_id and s.user_id = n.user_id
     and not private.session_lasts(s.session_id, s.user_id);
  return (
    select jsonb_build_object(
      'kind', n.kind,
      'lang', coalesce((select s.preferred_language from public.user_settings s
                        where s.user_id = n.user_id), 'en'),
      'public_key', c.public_key, 'private_key', c.private_key,
      'subscriptions', (
        select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'endpoint', s.endpoint,
                                                     'p256dh', s.p256dh, 'auth', s.auth)), '[]')
        from private.push_subscriptions s where s.user_id = n.user_id))
    from public.notifications n, private.push_config c
    where n.id = j.notification_id and n.read_at is null);
end $$;
