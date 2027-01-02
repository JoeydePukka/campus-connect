-- Stronger separation between accounts and aliases (issue #77).
--
-- 1. A block by name decides once, when something is sent, whether it arrives.
--    It never changes what the other student already sees from an alias.
-- 2. The server key reads only the one table that the functions need.
-- 3. The moderation log can only grow.
--
-- To undo: restore the four functions from 0005 and 0020 and the policy from
-- 0013, then drop the two columns; grant the tables back; drop the trigger.

-- ---------------------------------------------------------------- blocks

-- Set when it is sent, and only changed by the sender asking again.
alter table private.alias_chats add column withheld boolean not null default false;
alter table private.close_friend_asks add column withheld boolean not null default false;

-- What a block hides now stays hidden.
update private.alias_chats c set withheld = true
 where c.accepted_at is null and exists (
   select 1 from public.blocks b
    where (b.blocker_id, b.blocked_id) in ((c.from_user, c.to_user), (c.to_user, c.from_user)));
update private.close_friend_asks a set withheld = true
  from private.alias_chats c
 where c.id = a.chat_id and c.close_friends_at is null and exists (
   select 1 from public.blocks b
    where (b.blocker_id, b.blocked_id) in ((c.from_user, c.to_user), (c.to_user, c.from_user)));

create or replace function public.request_alias_chat(p_thread uuid, p_alias int) returns void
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
   where thread_id = p_thread and from_user = other and to_user = me and cancelled_at is null
     and not withheld;
  if theirs is not null then
    perform private.open_alias_chat(theirs);
    return;
  end if;

  select * into mine from private.alias_chats
   where thread_id = p_thread and from_user = me and to_user = other;
  if mine.id is null then
    insert into private.alias_chats (thread_id, from_user, to_user, withheld)
    values (p_thread, me, other, private.is_blocked(other)) returning * into mine;
  elsif mine.cancelled_at is null then
    return;
  else
    update private.alias_chats set cancelled_at = null, withheld = private.is_blocked(other)
     where id = mine.id returning * into mine;
  end if;
  if mine.declined_at is null and not mine.withheld then
    perform private.notify_alias(other, 'alias_request', mine.id);
  end if;
end $$;

create or replace function public.answer_alias_chat(p_chat uuid, p_accept boolean) returns void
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
     or c.withheld then
    raise exception 'not allowed' using errcode = '42501';
  end if;
  if p_accept then
    perform private.open_alias_chat(c.id);
  else
    update private.alias_chats set declined_at = now() where id = c.id;
    delete from public.notifications where alias_chat_id = c.id;
  end if;
end $$;

-- Agreeing still reveals no names while a block by name stands.
create or replace function public.ask_close_friend(p_chat uuid) returns void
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

  insert into private.close_friend_asks (chat_id, user_id, withheld)
  values (p_chat, me, private.is_blocked(other))
  on conflict (chat_id, user_id) do update set withheld = false
    where close_friend_asks.withheld and not excluded.withheld;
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

create or replace function public.my_alias_chats()
returns table (id uuid, status text, alias_no int, my_alias_no int, thread_id uuid,
               thread_start text, created_at timestamptz, close text,
               friend_id uuid, friend_name text, thread_deleted boolean)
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
                           where a.chat_id = c.id and a.user_id = o.id and a.dismissed_at is null
                             and not a.withheld) then 'asked_by_them'
              else 'none' end,
         case when c.close_friends_at is not null then o.id end,
         case when c.close_friends_at is not null then o.display_name end,
         t.deleted_at is not null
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
         or (c.declined_at is null and not c.withheld))
  order by coalesce((select max(m.created_at) from private.alias_messages m
                     where m.chat_id = c.id), c.accepted_at, c.created_at) desc
  limit 100;
end $$;

-- Something withheld never made a notification, so there is nothing to hide.
alter policy read on public.notifications using (
  user_id = (select auth.uid()) and not private.is_blocked(actor_id));
drop function private.alias_chat_is_blocked(uuid);

-- ---------------------------------------------------------------- server key

-- public.notifications ties accounts to discussions, and profiles says who is
-- suspended. Functions run as their owner and are not affected.
revoke all on all tables in schema public from service_role;
grant select on public.content_translations to service_role;
-- Supabase opens every new table in this schema. From now on a migration has to
-- say who may use it.
alter default privileges in schema public revoke all on tables from anon, authenticated, service_role;

-- ---------------------------------------------------------------- log

-- Against mistakes and other roles. The owner of the database can remove this.
create function private.keep_log() returns trigger
language plpgsql set search_path = '' as $$
begin
  raise exception 'the moderation log can only grow' using errcode = '42501';
end $$;
revoke all on function private.keep_log() from public, anon, authenticated, service_role;
create trigger keep_log before update or delete or truncate on private.moderation_log
  for each statement execute function private.keep_log();
