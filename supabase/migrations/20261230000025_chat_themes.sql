-- How each student wants a chat to look. The row is theirs alone (0022), so the
-- other student is not told.
--
-- Null, and any name an app does not know, is the usual look. New looks therefore
-- need no migration.
--
-- To undo: drop public.set_chat_theme and the column.

alter table public.chat_states
  add column theme text constraint theme_name check (theme ~ '^[a-z]{1,20}$');

create function public.set_chat_theme(p_chat uuid, p_theme text) returns void
language plpgsql security definer set search_path = '' as $$
begin
  update public.chat_states s set theme = p_theme
   where s.user_id = auth.uid() and p_chat in (s.conversation_id, s.alias_chat_id);
  if not found then raise exception 'not allowed' using errcode = '42501'; end if;
end $$;

revoke all on function public.set_chat_theme(uuid, text) from public, anon, authenticated, service_role;
grant execute on function public.set_chat_theme(uuid, text) to authenticated;
