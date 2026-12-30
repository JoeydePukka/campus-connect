-- Voice messages in chats, named and alias.
--
-- A recording is a private file that only the two students of the chat can open.
-- It is stored as bare sound: the format (supabase/functions/photos/voice.ts) has
-- no place for a device, date or location. As with photos, no readable row says
-- who sent it or which kind of chat it belongs to.
--
-- Apply before deploying the photos function and publishing the app.
--
-- To undo: delete the messages with a voice, drop the voice columns, tables,
-- bucket, triggers and the functions named here, and restore the body checks,
-- send_message, send_alias_message and alias_chat_messages from 0023,
-- my_chat_summaries from 0022 and private.sweep_photos from 0019.

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('voice', 'voice', false, 1000000, '{application/octet-stream}');

-- Uploaded, whether or not it was sent yet. Private: it names the uploader.
create table private.voice_uploads (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id) on delete cascade,
  seconds int not null check (seconds between 1 and 120),
  created_at timestamptz not null default now(),
  used boolean not null default false
);
create index on private.voice_uploads (user_id, created_at);
alter table private.voice_uploads enable row level security;

create table public.voice_notes (
  id uuid primary key,
  message_id uuid not null unique
);
alter table public.voice_notes enable row level security;
create policy read on public.voice_notes for select to authenticated using (
  exists (select 1 from public.messages m where m.id = message_id)
  or private.sees_alias_message(message_id));

create policy "voice follows its message" on storage.objects for select to authenticated using (
  bucket_id = 'voice' and exists (
    select 1 from public.voice_notes v
     where v.id = case when name ~ '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}[.]bin$'
                       then left(name, 36)::uuid end));

-- A voice message has nothing else in it.
alter table public.messages
  add column voice jsonb,
  drop constraint messages_body_check,
  add constraint messages_body_check check (
    case when voice is not null then body = '' and photos = '[]'
         when body = '' then photos <> '[]'
         else char_length(btrim(body)) between 1 and 2000 end);
alter table private.alias_messages
  add column voice jsonb,
  drop constraint alias_messages_body_check,
  add constraint alias_messages_body_check check (
    case when voice is not null then body = '' and photos = '[]'
         when body = '' then photos <> '[]'
         else char_length(btrim(body)) between 1 and 2000 end);

-- ---------------------------------------------------------------- for the function

create function public.claim_voice_upload(p_user uuid, p_seconds int) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  new_id uuid;
begin
  if not exists (select 1 from public.profiles where id = p_user and suspended_at is null) then
    raise exception 'not allowed' using errcode = '42501';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(p_user::text, 7));
  if (select count(*) from private.voice_uploads
       where user_id = p_user and created_at > now() - interval '1 day') >= 60 then
    raise exception 'rate_limited' using errcode = 'P0429';
  end if;
  -- Shared with every other file: see 0009.
  if (select coalesce(sum((metadata ->> 'size')::bigint), 0) from storage.objects) > 800000000 then
    raise exception 'full' using errcode = 'P0507';
  end if;
  insert into private.voice_uploads (user_id, seconds) values (p_user, p_seconds) returning id into new_id;
  return new_id;
end $$;

create function public.leftover_voice() returns setof text
language sql stable security definer set search_path = '' as $$
  select o.name from storage.objects o
   where o.bucket_id = 'voice' and o.created_at < now() - interval '1 hour'
     and not exists (select 1 from public.voice_notes v where v.id::text || '.bin' = o.name)
   limit 500;
$$;

create or replace function private.sweep_photos() returns void
language plpgsql security definer set search_path = '' as $$
declare
  url text := (select function_url from private.push_config);
begin
  if url is null or not (exists (select 1 from public.leftover_photos())
                         or exists (select 1 from public.leftover_avatars())
                         or exists (select 1 from public.leftover_voice())) then return; end if;
  perform net.http_post(url := regexp_replace(url, '/push$', '/photos?sweep=1'), body := '{}'::jsonb);
end $$;

-- ---------------------------------------------------------------- sending

-- Internal: the caller must be about to create the message.
create function private.attach_voice(p_message uuid, p_voice uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  length int;
begin
  update private.voice_uploads u set used = true
   where u.id = p_voice and u.user_id = auth.uid() and not u.used
     and u.created_at > now() - interval '50 minutes'
  returning u.seconds into length;
  -- Someone else's, already used or too old.
  if length is null then raise exception 'voice not available' using errcode = 'P0412'; end if;
  insert into public.voice_notes (id, message_id) values (p_voice, p_message);
  return jsonb_build_object('id', p_voice, 'seconds', length);
end $$;

create function private.drop_voice() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  delete from public.voice_notes where message_id = old.id;
  return null;
end $$;
create trigger drop_voice after delete on public.messages
  for each row when (old.voice is not null) execute function private.drop_voice();
create trigger drop_voice after delete on private.alias_messages
  for each row when (old.voice is not null) execute function private.drop_voice();

-- The rest is as before, plus voice.
drop function public.send_message(uuid, text, uuid[], uuid);
create function public.send_message(
  p_conversation uuid, p_body text, p_photos uuid[] default '{}', p_reply_to uuid default null,
  p_voice uuid default null)
returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.require_active();
  new_id uuid := gen_random_uuid();
  v jsonb;
begin
  if not exists (select 1 from public.conversations c
                  where c.id = p_conversation and me in (c.requester_id, c.recipient_id)
                    and c.accepted_at is not null
                    and not private.is_blocked(case when c.requester_id = me
                                               then c.recipient_id else c.requester_id end)) then
    raise exception 'not allowed' using errcode = '42501';
  end if;
  perform private.attach_photos('message', new_id, p_photos);
  if p_voice is not null then v := private.attach_voice(new_id, p_voice); end if;
  insert into public.messages (id, conversation_id, sender_id, body, reply_to, photos, voice)
  values (new_id, p_conversation, me, case when p_voice is null then private.caption(p_body, p_photos) else btrim(coalesce(p_body, '')) end, p_reply_to,
          private.photos_of('message', new_id), v);
  return new_id;
end $$;

drop function public.send_alias_message(uuid, text, uuid, uuid[]);
create function public.send_alias_message(
  p_chat uuid, p_body text, p_reply_to uuid default null, p_photos uuid[] default '{}',
  p_voice uuid default null)
returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.require_active();
  c private.alias_chats := private.my_alias_chat(p_chat);
  new_id uuid := gen_random_uuid();
  v jsonb;
begin
  if c.ended_at is not null then raise exception 'not allowed' using errcode = '42501'; end if;
  perform pg_advisory_xact_lock(hashtextextended(me::text, 6));
  if (select count(*) from private.alias_messages
      where sender_id = me and created_at > now() - interval '1 minute') >= 40 then
    raise exception 'rate_limited' using errcode = 'P0429';
  end if;
  perform private.attach_photos('message', new_id, p_photos);
  if p_voice is not null then v := private.attach_voice(new_id, p_voice); end if;
  insert into private.alias_messages (id, chat_id, sender_id, body, reply_to, photos, voice)
  values (new_id, p_chat, me, case when p_voice is null then private.caption(p_body, p_photos) else btrim(coalesce(p_body, '')) end, p_reply_to,
          private.photos_of('message', new_id), v);
  perform private.notify_alias(
    case when c.from_user = me then c.to_user else c.from_user end, 'alias_message', p_chat);
  return new_id;
end $$;

drop function public.alias_chat_messages(uuid);
create function public.alias_chat_messages(p_chat uuid)
returns table (id uuid, mine boolean, body text, created_at timestamptz, reply_to uuid, photos jsonb,
               voice jsonb)
language plpgsql stable security definer set search_path = '' as $$
begin
  perform private.my_alias_chat(p_chat);
  return query
  select * from (
    select m.id, m.sender_id = auth.uid(), m.body, m.created_at, m.reply_to, m.photos, m.voice
    from private.alias_messages m where m.chat_id = p_chat
    order by m.created_at desc, m.id desc limit 200) latest
  order by 4, 1;
end $$;

drop function public.my_chat_summaries();
create function public.my_chat_summaries()
returns table (conversation_id uuid, alias_chat_id uuid, last_body text, last_at timestamptz,
               last_mine boolean, unread int, incoming_id uuid, last_voice boolean)
language sql stable security definer set search_path = '' as $$
  select s.conversation_id, s.alias_chat_id, last.body, last.created_at, last.mine, new.n, incoming.id,
         coalesce(last.voice, false)
  from public.chat_states s
  left join private.alias_chats a on a.id = s.alias_chat_id
  left join lateral (
    (select left(m.body, 120) as body, m.created_at, m.sender_id = s.user_id as mine, m.id,
            m.voice is not null as voice
       from public.messages m where m.conversation_id = s.conversation_id
      order by m.created_at desc, m.id desc limit 1)
    union all
    (select left(m.body, 120), m.created_at, m.sender_id = s.user_id, m.id, m.voice is not null
       from private.alias_messages m where m.chat_id = s.alias_chat_id
      order by m.created_at desc, m.id desc limit 1)) last on true
  cross join lateral (
    select count(*)::int as n from (
      (select 1 from public.messages m
        where m.conversation_id = s.conversation_id and m.sender_id <> s.user_id
          and m.created_at > s.read_until limit 100)
      union all
      (select 1 from private.alias_messages m
        where m.chat_id = s.alias_chat_id and m.sender_id <> s.user_id
          and m.created_at > s.read_until limit 100)) x) new
  left join lateral (
    select m.id from public.messages m
     where m.conversation_id = s.conversation_id and m.sender_id <> s.user_id
     order by m.created_at desc, m.id desc limit 1) incoming on true
  where s.user_id = (select auth.uid()) and a.ended_by is distinct from s.user_id;
$$;

revoke all on private.voice_uploads, public.voice_notes from public, anon, authenticated;
revoke all on function public.claim_voice_upload(uuid, int), public.leftover_voice(),
  private.attach_voice(uuid, uuid), private.drop_voice(),
  public.send_message(uuid, text, uuid[], uuid, uuid),
  public.send_alias_message(uuid, text, uuid, uuid[], uuid),
  public.alias_chat_messages(uuid), public.my_chat_summaries()
  from public, anon, authenticated, service_role;
grant select on public.voice_notes to authenticated;
grant execute on function public.claim_voice_upload(uuid, int), public.leftover_voice() to service_role;
grant execute on function public.send_message(uuid, text, uuid[], uuid, uuid),
  public.send_alias_message(uuid, text, uuid, uuid[], uuid),
  public.alias_chat_messages(uuid), public.my_chat_summaries() to authenticated;
