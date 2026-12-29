-- A chat message can answer an earlier one of the same chat. The composite keys
-- make an answer to another chat's message impossible. When the answered
-- message goes, the answer stays without its reference.

alter table public.messages add unique (id, conversation_id);
alter table public.messages add column reply_to uuid;
alter table public.messages add foreign key (reply_to, conversation_id)
  references public.messages (id, conversation_id) on delete set null (reply_to);
create index on public.messages (reply_to) where reply_to is not null;
grant insert (reply_to) on public.messages to authenticated;

alter table private.alias_messages add unique (id, chat_id);
alter table private.alias_messages add column reply_to uuid;
alter table private.alias_messages add foreign key (reply_to, chat_id)
  references private.alias_messages (id, chat_id) on delete set null (reply_to);
create index on private.alias_messages (reply_to) where reply_to is not null;

-- As before, plus reply_to, and a fixed order for equal times.
drop function public.alias_chat_messages(uuid);
create function public.alias_chat_messages(p_chat uuid)
returns table (id uuid, mine boolean, body text, created_at timestamptz, reply_to uuid)
language plpgsql stable security definer set search_path = '' as $$
begin
  perform private.my_alias_chat(p_chat);
  return query
  select * from (
    select m.id, m.sender_id = auth.uid(), m.body, m.created_at, m.reply_to
    from private.alias_messages m where m.chat_id = p_chat
    order by m.created_at desc, m.id desc limit 200) latest
  order by 4, 1;
end $$;

drop function public.send_alias_message(uuid, text);
create function public.send_alias_message(p_chat uuid, p_body text, p_reply_to uuid default null)
returns uuid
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
  insert into private.alias_messages (chat_id, sender_id, body, reply_to)
  values (p_chat, me, p_body, p_reply_to) returning id into new_id;
  perform private.notify_alias(
    case when c.from_user = me then c.to_user else c.from_user end, 'alias_message', p_chat);
  return new_id;
end $$;

revoke all on function public.alias_chat_messages(uuid), public.send_alias_message(uuid, text, uuid)
  from public, anon, authenticated, service_role;
grant execute on function public.alias_chat_messages(uuid), public.send_alias_message(uuid, text, uuid)
  to authenticated;
