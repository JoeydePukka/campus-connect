-- "Typing..." in chats, named and alias (issue #64, part B).
--
-- One time on the other student's own row (0022): each signal overwrites the
-- last, so there is no history, and nothing about what is written. The app shows
-- it for six seconds. It says nothing about being online elsewhere.
--
-- To undo: drop public.chat_typing and the column.

alter table public.chat_states add column other_typing timestamptz;

-- As with mark_chat_read: nothing after a block in a named chat or the end of an
-- alias chat, and no word about it. A block by name does not touch an alias chat:
-- the silence would tell who the alias is.
create function public.chat_typing(p_chat uuid, p_typing boolean) returns void
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  other uuid;
begin
  if me is null or not private.is_active() then return; end if;
  select case when c.requester_id = me then c.recipient_id else c.requester_id end into other
    from public.conversations c
   where c.id = p_chat and me in (c.requester_id, c.recipient_id) and c.accepted_at is not null;
  if other is not null then
    if private.is_blocked(other) then return; end if;
  else
    select case when c.from_user = me then c.to_user else c.from_user end into other
      from private.alias_chats c
     where c.id = p_chat and me in (c.from_user, c.to_user)
       and c.accepted_at is not null and c.ended_at is null;
    if other is null then return; end if;
  end if;
  update public.chat_states s
     set other_typing = case when p_typing then clock_timestamp() end
   where s.user_id = other and p_chat in (s.conversation_id, s.alias_chat_id)
     -- An app sends one every four seconds. Nothing gains from more.
     and case when p_typing then s.other_typing is null or s.other_typing < clock_timestamp() - interval '2 seconds'
              else s.other_typing is not null end;
end $$;

revoke all on function public.chat_typing(uuid, boolean) from public, anon, authenticated, service_role;
grant execute on function public.chat_typing(uuid, boolean) to authenticated;
