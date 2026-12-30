-- Photos in chats, named and alias.
--
-- They use the storage, cleaning and limits of 0009. The rows in public.photos
-- decide who can open a file: the two students of the chat. Both kinds of chat
-- are recorded as 'message', so a row does not say which kind it belongs to.
--
-- A message also carries its photos itself, because open chats are sent the
-- message's row and nothing else.
--
-- To undo: delete the messages with an empty body, drop the two photos columns,
-- the drop_photos triggers on both tables, send_message and
-- private.sees_alias_message, and restore the body checks from 0001 and 0005,
-- the photos check and policy from 0009 and the two alias functions from 0010.

alter table public.messages
  add column photos jsonb not null default '[]',
  drop constraint messages_body_check,
  add constraint messages_body_check check (
    case when body = '' then photos <> '[]' else char_length(btrim(body)) between 1 and 2000 end);
alter table private.alias_messages
  add column photos jsonb not null default '[]',
  drop constraint alias_messages_body_check,
  add constraint alias_messages_body_check check (
    case when body = '' then photos <> '[]' else char_length(btrim(body)) between 1 and 2000 end);

alter table public.photos
  drop constraint photos_content_type_check,
  add constraint photos_content_type_check check (
    content_type in ('post', 'comment', 'anonymous_thread', 'anonymous_comment', 'message'));

-- The same students as private.my_alias_chat. It answers for the caller only.
create function private.sees_alias_message(p_message uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from private.alias_messages m join private.alias_chats c on c.id = m.chat_id
     where m.id = p_message and auth.uid() in (c.from_user, c.to_user)
       and c.accepted_at is not null and c.ended_by is distinct from auth.uid());
$$;

alter policy read on public.photos using (
  case content_type
    when 'post' then exists (select 1 from public.posts c where c.id = content_id)
    when 'comment' then exists (select 1 from public.post_comments c where c.id = content_id)
    when 'anonymous_thread' then exists (select 1 from public.anonymous_threads c where c.id = content_id)
    when 'anonymous_comment' then exists (select 1 from public.anonymous_comments c where c.id = content_id)
    when 'message' then exists (select 1 from public.messages c where c.id = content_id)
                        or private.sees_alias_message(content_id)
    else false
  end);

create trigger drop_photos after delete on public.messages
  for each row execute function private.drop_photos('message');
create trigger drop_photos after delete on private.alias_messages
  for each row execute function private.drop_photos('message');

-- Messages without photos may still be inserted directly, as the app did before.
-- Same conditions as the write policy of messages.
create function public.send_message(
  p_conversation uuid, p_body text, p_photos uuid[] default '{}', p_reply_to uuid default null)
returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.require_active();
  new_id uuid := gen_random_uuid();
begin
  if not exists (select 1 from public.conversations c
                  where c.id = p_conversation and me in (c.requester_id, c.recipient_id)
                    and c.accepted_at is not null
                    and not private.is_blocked(case when c.requester_id = me
                                               then c.recipient_id else c.requester_id end)) then
    raise exception 'not allowed' using errcode = '42501';
  end if;
  perform private.attach_photos('message', new_id, p_photos);
  insert into public.messages (id, conversation_id, sender_id, body, reply_to, photos)
  values (new_id, p_conversation, me, private.caption(p_body, p_photos), p_reply_to,
          private.photos_of('message', new_id));
  return new_id;
end $$;

-- As before, plus photos.
drop function public.send_alias_message(uuid, text, uuid);
create function public.send_alias_message(
  p_chat uuid, p_body text, p_reply_to uuid default null, p_photos uuid[] default '{}')
returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.require_active();
  c private.alias_chats := private.my_alias_chat(p_chat);
  new_id uuid := gen_random_uuid();
begin
  if c.ended_at is not null then raise exception 'not allowed' using errcode = '42501'; end if;
  perform pg_advisory_xact_lock(hashtextextended(me::text, 6));
  if (select count(*) from private.alias_messages
      where sender_id = me and created_at > now() - interval '1 minute') >= 40 then
    raise exception 'rate_limited' using errcode = 'P0429';
  end if;
  perform private.attach_photos('message', new_id, p_photos);
  insert into private.alias_messages (id, chat_id, sender_id, body, reply_to, photos)
  values (new_id, p_chat, me, private.caption(p_body, p_photos), p_reply_to,
          private.photos_of('message', new_id));
  perform private.notify_alias(
    case when c.from_user = me then c.to_user else c.from_user end, 'alias_message', p_chat);
  return new_id;
end $$;

drop function public.alias_chat_messages(uuid);
create function public.alias_chat_messages(p_chat uuid)
returns table (id uuid, mine boolean, body text, created_at timestamptz, reply_to uuid, photos jsonb)
language plpgsql stable security definer set search_path = '' as $$
begin
  perform private.my_alias_chat(p_chat);
  return query
  select * from (
    select m.id, m.sender_id = auth.uid(), m.body, m.created_at, m.reply_to, m.photos
    from private.alias_messages m where m.chat_id = p_chat
    order by m.created_at desc, m.id desc limit 200) latest
  order by 4, 1;
end $$;

revoke all on function private.sees_alias_message(uuid),
  public.send_message(uuid, text, uuid[], uuid),
  public.send_alias_message(uuid, text, uuid, uuid[]), public.alias_chat_messages(uuid)
  from public, anon, authenticated, service_role;
grant execute on function private.sees_alias_message(uuid),
  public.send_message(uuid, text, uuid[], uuid),
  public.send_alias_message(uuid, text, uuid, uuid[]), public.alias_chat_messages(uuid)
  to authenticated;
