-- Private chats between two aliases of an anonymous discussion, and close
-- friends as a separate, later step.
--
--   1. A student asks an alias to chat. Accepting opens a chat in which both
--      still see only aliases.
--   2. Either may ask to be close friends. Only when both have asked does an
--      ordinary friendship appear, and with it names and profiles.
--
-- The tables are in the private schema, which no client role can read. The
-- functions return aliases, and a name or user id only after step 2.
--
-- Nothing may hint at who is behind an alias. So a request to or from someone
-- blocked by name looks like any unanswered request, a declined request does
-- too, and blocking by name does not touch an open alias chat (its vanishing
-- would tell the blocker who it was). Ending the chat stops it instead.

alter type public.content_type add value 'anonymous_message';

create table private.alias_chats (
  id uuid primary key default gen_random_uuid(),
  thread_id uuid not null references public.anonymous_threads (id) on delete cascade,
  from_user uuid not null references public.profiles (id) on delete cascade,
  to_user uuid not null references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  accepted_at timestamptz,
  declined_at timestamptz,
  cancelled_at timestamptz,
  ended_at timestamptz,
  ended_by uuid references public.profiles (id) on delete set null,
  close_friends_at timestamptz,
  unique (thread_id, from_user, to_user),
  check (from_user <> to_user)
);
create index on private.alias_chats (to_user);
create index on private.alias_chats (from_user, created_at desc);
-- Two students share at most one open chat per discussion.
create unique index one_alias_chat_per_pair on private.alias_chats
  (thread_id, least(from_user, to_user), greatest(from_user, to_user))
  where accepted_at is not null;

create table private.alias_messages (
  id uuid primary key default gen_random_uuid(),
  chat_id uuid not null references private.alias_chats (id) on delete cascade,
  sender_id uuid not null references public.profiles (id) on delete cascade,
  body text not null check (char_length(btrim(body)) between 1 and 2000),
  created_at timestamptz not null default now()
);
create index on private.alias_messages (chat_id, created_at);
create index on private.alias_messages (sender_id, created_at desc);

create table private.close_friend_asks (
  chat_id uuid not null references private.alias_chats (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  asked_at timestamptz not null default now(),
  dismissed_at timestamptz, -- by the other student; never shown to the asker
  primary key (chat_id, user_id)
);

alter table private.alias_chats enable row level security;
alter table private.alias_messages enable row level security;
alter table private.close_friend_asks enable row level security;

-- ---------------------------------------------------------------- notifications

-- For alias chats the notification has no actor, only the alias number.
alter table public.notifications alter column actor_id drop not null;
alter table public.notifications
  add column alias_no int,
  add column alias_chat_id uuid references private.alias_chats (id) on delete cascade;
alter table public.notifications drop constraint notifications_kind_check;
alter table public.notifications add constraint notifications_kind_check check (kind in (
  'comment', 'reply', 'like', 'friend_request', 'friend_accepted', 'chat_request',
  'chat_accepted', 'message', 'friend_post',
  'alias_request', 'alias_accepted', 'alias_message', 'alias_close'));
alter table public.notifications add constraint alias_has_no_actor check (
  case when kind like 'alias%' then actor_id is null and alias_no is not null
                                    and alias_chat_id is not null
       else actor_id is not null and alias_no is null and alias_chat_id is null end);
create unique index one_alias_notice_per_kind on public.notifications
  (alias_chat_id, user_id, kind) where alias_chat_id is not null;

create function private.notify_alias(p_user uuid, p_kind text, p_chat uuid) returns void
language sql security definer set search_path = '' as $$
  insert into public.notifications (user_id, kind, alias_chat_id, alias_no)
  select p_user, p_kind, c.id, p.alias_no
  from private.alias_chats c
  join private.anonymous_participants p on p.thread_id = c.thread_id
   and p.user_id = case when c.from_user = p_user then c.to_user else c.from_user end
  where c.id = p_chat
  on conflict (alias_chat_id, user_id, kind) where alias_chat_id is not null
    do update set created_at = now(), read_at = null;
$$;

-- Close friends hear about each other's named posts. Never anonymous ones.
create function private.notify_post() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  perform private.notify(
    case when requester_id = new.author_id then recipient_id else requester_id end,
    'friend_post', new.id)
  from public.friend_requests
  where status = 'accepted' and new.author_id in (requester_id, recipient_id);
  return null;
end $$;
create trigger notify after insert on public.posts
  for each row execute function private.notify_post();

-- ---------------------------------------------------------------- asking

create function private.require_active() returns uuid
language plpgsql stable security definer set search_path = '' as $$
begin
  if auth.uid() is null or not private.is_active() then
    raise exception 'not allowed' using errcode = '42501';
  end if;
  return auth.uid();
end $$;

create function private.open_alias_chat(p_chat uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  c private.alias_chats;
begin
  update private.alias_chats set accepted_at = now() where id = p_chat returning * into c;
  -- A request in the other direction is answered too.
  update private.alias_chats set cancelled_at = now()
   where thread_id = c.thread_id and from_user = c.to_user and to_user = c.from_user
     and cancelled_at is null;
  delete from public.notifications where alias_chat_id in (
    select id from private.alias_chats where thread_id = c.thread_id
       and least(from_user, to_user) = least(c.from_user, c.to_user)
       and greatest(from_user, to_user) = greatest(c.from_user, c.to_user));
  perform private.notify_alias(c.from_user, 'alias_accepted', c.id);
end $$;

create function public.request_alias_chat(p_thread uuid, p_alias int) returns void
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.require_active();
  other uuid;
  theirs uuid;
  mine private.alias_chats;
begin
  -- The same lock as commenting. It keeps alias numbers unique and handles two
  -- students asking each other one after the other.
  perform 1 from public.anonymous_threads
   where id = p_thread and campus_id = private.my_campus() for update;
  if not found then raise exception 'not allowed' using errcode = '42501'; end if;

  select user_id into other from private.anonymous_participants
   where thread_id = p_thread and alias_no = p_alias;
  if other is null or other = me then
    raise exception 'not allowed' using errcode = '42501';
  end if;

  if exists (select 1 from private.alias_chats
             where thread_id = p_thread and accepted_at is not null
               and least(from_user, to_user) = least(me, other)
               and greatest(from_user, to_user) = greatest(me, other)) then
    return;
  end if;

  perform pg_advisory_xact_lock(hashtextextended(me::text, 5));
  if (select count(*) from private.alias_chats
      where from_user = me and created_at > now() - interval '1 day') >= 20 then
    raise exception 'rate_limited' using errcode = 'P0429';
  end if;

  -- The other student needs an alias to see, even if the sender never commented.
  insert into private.anonymous_participants (thread_id, user_id, alias_no)
  select p_thread, me, coalesce(max(a), 0) + 1 from (
    select alias_no a from private.anonymous_participants where thread_id = p_thread
    union all
    select alias_no from public.anonymous_comments where thread_id = p_thread) used
  on conflict (thread_id, user_id) do nothing;

  -- They asked first, so both agree, even if this student said no before.
  select id into theirs from private.alias_chats
   where thread_id = p_thread and from_user = other and to_user = me and cancelled_at is null;
  if theirs is not null and not private.is_blocked(other) then
    perform private.open_alias_chat(theirs);
    return;
  end if;

  select * into mine from private.alias_chats
   where thread_id = p_thread and from_user = me and to_user = other;
  if mine.id is null then
    insert into private.alias_chats (thread_id, from_user, to_user)
    values (p_thread, me, other) returning * into mine;
  elsif mine.cancelled_at is null then
    return;
  else
    update private.alias_chats set cancelled_at = null where id = mine.id;
  end if;
  if mine.declined_at is null and not private.is_blocked(other) then
    perform private.notify_alias(other, 'alias_request', mine.id);
  end if;
end $$;

create function public.answer_alias_chat(p_chat uuid, p_accept boolean) returns void
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.require_active();
  c private.alias_chats;
begin
  select * into c from private.alias_chats where id = p_chat;
  -- Take the discussion's lock first, in the same order as asking.
  perform 1 from public.anonymous_threads where id = c.thread_id for update;
  select * into c from private.alias_chats where id = p_chat for update;
  if c.id is null or p_accept is null or c.to_user <> me or c.accepted_at is not null
     or c.declined_at is not null or c.cancelled_at is not null
     or private.is_blocked(c.from_user) then
    raise exception 'not allowed' using errcode = '42501';
  end if;
  if p_accept then
    perform private.open_alias_chat(c.id);
  else
    update private.alias_chats set declined_at = now() where id = c.id;
    delete from public.notifications where alias_chat_id = c.id;
  end if;
end $$;

-- Works the same whether or not the other student has declined.
create function public.cancel_alias_chat(p_chat uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.require_active();
begin
  update private.alias_chats set cancelled_at = now()
   where id = p_chat and from_user = me and accepted_at is null and cancelled_at is null;
  if not found then raise exception 'not allowed' using errcode = '42501'; end if;
  delete from public.notifications where alias_chat_id = p_chat;
end $$;

-- ---------------------------------------------------------------- chatting

-- The chat, if the caller is in it and it was accepted.
create function private.my_alias_chat(p_chat uuid) returns private.alias_chats
language plpgsql stable security definer set search_path = '' as $$
declare
  c private.alias_chats;
begin
  select * into c from private.alias_chats
   where id = p_chat and auth.uid() in (from_user, to_user) and accepted_at is not null
     and ended_by is distinct from auth.uid();
  if c.id is null then raise exception 'not allowed' using errcode = '42501'; end if;
  return c;
end $$;

-- status: incoming, outgoing, open or ended.
-- close: none, asked_by_me, asked_by_them or friends. Names only with friends.
create function public.my_alias_chats()
returns table (id uuid, status text, alias_no int, my_alias_no int, thread_id uuid,
               thread_start text, created_at timestamptz, close text,
               friend_id uuid, friend_name text)
language plpgsql stable security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
begin
  if me is null then raise exception 'not allowed' using errcode = '42501'; end if;
  return query
  select c.id,
         case when c.ended_at is not null then 'ended'
              when c.accepted_at is not null then 'open'
              when c.to_user = me then 'incoming' else 'outgoing' end,
         theirs.alias_no, mine.alias_no, c.thread_id, left(t.body, 120), c.created_at,
         case when c.close_friends_at is not null then 'friends'
              when c.accepted_at is null then 'none'
              when exists (select 1 from private.close_friend_asks a
                           where a.chat_id = c.id and a.user_id = me) then 'asked_by_me'
              when exists (select 1 from private.close_friend_asks a
                           where a.chat_id = c.id and a.user_id = o.id and a.dismissed_at is null)
                   and not private.is_blocked(o.id) then 'asked_by_them'
              else 'none' end,
         case when c.close_friends_at is not null then o.id end,
         case when c.close_friends_at is not null then o.display_name end
  from private.alias_chats c
  join public.profiles o on o.id = case when c.from_user = me then c.to_user else c.from_user end
  join public.anonymous_threads t on t.id = c.thread_id
  join private.anonymous_participants theirs
    on theirs.thread_id = c.thread_id and theirs.user_id = o.id
  join private.anonymous_participants mine
    on mine.thread_id = c.thread_id and mine.user_id = me
  where me in (c.from_user, c.to_user) and c.cancelled_at is null
    and c.ended_by is distinct from me
    and (c.accepted_at is not null or c.from_user = me
         or (c.declined_at is null and not private.is_blocked(c.from_user)))
  order by coalesce((select max(m.created_at) from private.alias_messages m
                     where m.chat_id = c.id), c.accepted_at, c.created_at) desc
  limit 100;
end $$;

create function public.alias_chat_messages(p_chat uuid)
returns table (id uuid, mine boolean, body text, created_at timestamptz)
language plpgsql stable security definer set search_path = '' as $$
begin
  perform private.my_alias_chat(p_chat);
  return query
  select * from (
    select m.id, m.sender_id = auth.uid(), m.body, m.created_at
    from private.alias_messages m where m.chat_id = p_chat
    order by m.created_at desc limit 200) latest
  order by 4;
end $$;

create function public.send_alias_message(p_chat uuid, p_body text) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.require_active();
  c private.alias_chats := private.my_alias_chat(p_chat);
  new_id uuid;
begin
  if c.ended_at is not null then raise exception 'not allowed' using errcode = '42501'; end if;
  perform pg_advisory_xact_lock(hashtextextended(me::text, 6));
  if (select count(*) from private.alias_messages
      where sender_id = me and created_at > now() - interval '1 minute') >= 40 then
    raise exception 'rate_limited' using errcode = 'P0429';
  end if;
  insert into private.alias_messages (chat_id, sender_id, body)
  values (p_chat, me, p_body) returning id into new_id;
  perform private.notify_alias(
    case when c.from_user = me then c.to_user else c.from_user end, 'alias_message', p_chat);
  return new_id;
end $$;

-- For good: the other student cannot ask again in the same discussion.
create function public.end_alias_chat(p_chat uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform private.my_alias_chat(p_chat);
  update private.alias_chats
     set ended_at = coalesce(ended_at, now()), ended_by = coalesce(ended_by, auth.uid())
   where id = p_chat;
  delete from public.notifications where alias_chat_id = p_chat and user_id = auth.uid();
end $$;

-- ---------------------------------------------------------------- close friends

-- Asking, or agreeing when the other has asked. Names appear once both have.
create function public.ask_close_friend(p_chat uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.require_active();
  c private.alias_chats := private.my_alias_chat(p_chat);
  other uuid := case when c.from_user = me then c.to_user else c.from_user end;
  is_new boolean;
begin
  -- Reads the row again under a lock, so two students asking at once both count.
  select * into c from private.alias_chats where id = p_chat for update;
  if c.ended_at is not null then raise exception 'not allowed' using errcode = '42501'; end if;
  if c.close_friends_at is not null then return; end if;

  insert into private.close_friend_asks (chat_id, user_id) values (p_chat, me)
  on conflict do nothing;
  is_new := found;
  if private.is_blocked(other) then return; end if;

  if exists (select 1 from private.close_friend_asks where chat_id = p_chat and user_id = other) then
    perform pg_advisory_xact_lock(
      hashtextextended(least(me, other)::text || greatest(me, other)::text, 3));
    update private.alias_chats set close_friends_at = now() where id = p_chat;
    delete from public.notifications where alias_chat_id = p_chat and kind = 'alias_close';
    -- Through "pending", so the student who asked first gets the usual notification.
    insert into public.friend_requests (requester_id, recipient_id)
    values (other, me) on conflict do nothing;
    delete from public.notifications n using public.friend_requests f
     where n.friend_request_id = f.id and n.kind = 'friend_request'
       and least(f.requester_id, f.recipient_id) = least(me, other)
       and greatest(f.requester_id, f.recipient_id) = greatest(me, other);
    update public.friend_requests set status = 'accepted', responded_at = now()
     where least(requester_id, recipient_id) = least(me, other)
       and greatest(requester_id, recipient_id) = greatest(me, other) and status = 'pending';
  elsif is_new then
    perform private.notify_alias(other, 'alias_close', p_chat);
  end if;
end $$;

-- "Not now". The student who asked is not told.
create function public.dismiss_close_friend(p_chat uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform private.my_alias_chat(p_chat);
  update private.close_friend_asks set dismissed_at = now()
   where chat_id = p_chat and user_id <> auth.uid();
  delete from public.notifications
   where alias_chat_id = p_chat and user_id = auth.uid() and kind = 'alias_close';
end $$;

-- ---------------------------------------------------------------- access

revoke all on private.alias_chats, private.alias_messages, private.close_friend_asks
  from public, anon, authenticated;
revoke all on function
  private.notify_alias(uuid, text, uuid), private.notify_post(), private.require_active(),
  private.open_alias_chat(uuid), private.my_alias_chat(uuid),
  public.request_alias_chat(uuid, int), public.answer_alias_chat(uuid, boolean),
  public.cancel_alias_chat(uuid), public.my_alias_chats(), public.alias_chat_messages(uuid),
  public.send_alias_message(uuid, text), public.end_alias_chat(uuid),
  public.ask_close_friend(uuid), public.dismiss_close_friend(uuid)
  from public, anon, authenticated, service_role;
grant execute on function
  public.request_alias_chat(uuid, int), public.answer_alias_chat(uuid, boolean),
  public.cancel_alias_chat(uuid), public.my_alias_chats(), public.alias_chat_messages(uuid),
  public.send_alias_message(uuid, text), public.end_alias_chat(uuid),
  public.ask_close_friend(uuid), public.dismiss_close_friend(uuid)
  to authenticated;
