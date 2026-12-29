-- Unanswered chat and close friend requests disappear from the notifications of
-- two students when either blocks the other, as they do from my_alias_chats().
-- Their rows name no actor, so the check goes through the chat, and nothing
-- about who is in it reaches the reader.
--
-- Open chats and their messages stay: one that vanished after a block by name
-- would reveal whose alias it was.

create function private.alias_chat_is_blocked(p_chat uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  -- One of the two is the caller, and nobody can block themselves.
  select exists (
    select 1 from private.alias_chats c
     where c.id = p_chat and (private.is_blocked(c.from_user) or private.is_blocked(c.to_user)));
$$;
revoke all on function private.alias_chat_is_blocked(uuid) from public, anon, authenticated, service_role;
grant execute on function private.alias_chat_is_blocked(uuid) to authenticated;

alter policy read on public.notifications using (
  user_id = (select auth.uid())
  and not private.is_blocked(actor_id)
  and (kind not in ('alias_request', 'alias_close')
       or not private.alias_chat_is_blocked(alias_chat_id)));
