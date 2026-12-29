-- Phone and desktop notifications while the app is closed, with standard Web
-- Push. See docs/SECURITY_AND_PRIVACY.md.
--
-- A new notification creates a job. The database sends only the job's random id
-- to the "push" function, which claims the job once and learns what to send. So
-- no shared secret exists, and calling the function without a job does nothing.

do $$ begin
  if exists (select 1 from pg_available_extensions where name = 'pg_net') then
    create extension if not exists pg_net;
  end if;
end $$;

-- One row. The function creates the key pair itself; no person handles it.
-- function_url is set per project, outside migrations. Without it nothing is sent.
create table private.push_config (
  only_row boolean primary key default true check (only_row),
  function_url text check (function_url like 'https://%'),
  public_key text,
  private_key text
);
insert into private.push_config default values;

create table private.push_subscriptions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id) on delete cascade,
  endpoint text not null unique,
  p256dh text not null check (p256dh ~ '^[A-Za-z0-9_-]{87}$'),
  auth text not null check (auth ~ '^[A-Za-z0-9_-]{22}$'),
  created_at timestamptz not null default now(),
  -- Only the browsers' own services, or the server could be aimed anywhere.
  check (char_length(endpoint) <= 1000 and endpoint ~
    '^https://(fcm\.googleapis\.com|([a-z0-9-]+\.)+push\.apple\.com|([a-z0-9-]+\.)*push\.services\.mozilla\.com|([a-z0-9-]+\.)+notify\.windows\.com)/')
);
create index on private.push_subscriptions (user_id, created_at);

create table private.push_jobs (
  id uuid primary key default gen_random_uuid(),
  notification_id uuid references public.notifications (id) on delete cascade, -- null: create keys
  created_at timestamptz not null default now()
);
create index on private.push_jobs (notification_id);

alter table private.push_config enable row level security;
alter table private.push_subscriptions enable row level security;
alter table private.push_jobs enable row level security;

create function private.start_push_job(p_notification uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  url text := (select function_url from private.push_config);
  job uuid;
begin
  if url is null then return; end if;
  delete from private.push_jobs where created_at < now() - interval '1 hour';
  insert into private.push_jobs (notification_id) values (p_notification) returning id into job;
  perform net.http_post(url := url, body := jsonb_build_object('job', job));
end $$;

create function private.push_notification() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  -- Likes stay in the app. A busy chat interrupts at most once a minute.
  if new.kind = 'like' or new.read_at is not null then return null; end if;
  if tg_op = 'UPDATE' then
    if new.created_at = old.created_at
       or (old.read_at is null and old.created_at > now() - interval '1 minute') then
      return null;
    end if;
  end if;
  if exists (select 1 from private.push_subscriptions where user_id = new.user_id) then
    perform private.start_push_job(new.id);
  end if;
  return null;
exception when others then
  -- A push that cannot be sent must never undo the message itself.
  raise warning 'push not queued: %', sqlstate;
  return null;
end $$;
create trigger push after insert or update on public.notifications
  for each row execute function private.push_notification();

-- ---------------------------------------------------------------- for the app

create function public.push_public_key() returns text
language sql stable security definer set search_path = '' as $$
  select public_key from private.push_config;
$$;

-- The same browser used by another student moves to that student.
create function public.save_push_subscription(p_endpoint text, p_p256dh text, p_auth text)
returns void
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.require_active();
begin
  insert into private.push_subscriptions (user_id, endpoint, p256dh, auth)
  values (me, p_endpoint, p_p256dh, p_auth)
  on conflict (endpoint) do update
    set user_id = me, p256dh = excluded.p256dh, auth = excluded.auth, created_at = now();
  delete from private.push_subscriptions where id in (
    select id from private.push_subscriptions where user_id = me
    order by created_at desc, id offset 10);
end $$;

create function public.remove_push_subscription(p_endpoint text) returns void
language sql security definer set search_path = '' as $$
  delete from private.push_subscriptions
   where endpoint = p_endpoint and user_id = (select auth.uid());
$$;

-- ---------------------------------------------------------------- for the function

-- Works once per job. Says what kind of thing happened, never who or what.
create function public.claim_push_job(p_job uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  j private.push_jobs;
begin
  delete from private.push_jobs where id = p_job and created_at > now() - interval '1 hour'
    returning * into j;
  if j.id is null then return null; end if;
  if j.notification_id is null then return jsonb_build_object('setup', true); end if;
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

-- Never replaces keys: existing subscriptions would stop working.
create function public.store_push_keys(p_public text, p_private text) returns void
language sql security definer set search_path = '' as $$
  update private.push_config set public_key = p_public, private_key = p_private
   where public_key is null;
$$;

create function public.drop_push_subscription(p_id uuid) returns void
language sql security definer set search_path = '' as $$
  delete from private.push_subscriptions where id = p_id;
$$;

revoke all on private.push_config, private.push_subscriptions, private.push_jobs
  from public, anon, authenticated;
revoke all on function
  private.start_push_job(uuid), private.push_notification(), public.push_public_key(),
  public.save_push_subscription(text, text, text), public.remove_push_subscription(text),
  public.claim_push_job(uuid), public.store_push_keys(text, text),
  public.drop_push_subscription(uuid)
  from public, anon, authenticated, service_role;
grant execute on function public.push_public_key(),
  public.save_push_subscription(text, text, text), public.remove_push_subscription(text)
  to authenticated;
grant execute on function public.claim_push_job(uuid), public.store_push_keys(text, text),
  public.drop_push_subscription(uuid) to service_role;
