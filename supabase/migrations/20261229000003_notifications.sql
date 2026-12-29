-- In-app notifications. Written only by triggers; readers see only their own.
--
-- Anonymous discussions are left out on purpose. A notification would store
-- which student belongs to which discussion outside the private schema.

create table public.notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id) on delete cascade,
  actor_id uuid not null references public.profiles (id) on delete cascade,
  kind text not null check (kind in ('comment', 'reply', 'like', 'friend_request',
    'friend_accepted', 'chat_request', 'chat_accepted', 'message')),
  -- Deleting or withdrawing the cause removes the notification.
  post_id uuid references public.posts (id) on delete cascade,
  comment_id uuid references public.post_comments (id) on delete cascade,
  friend_request_id uuid references public.friend_requests (id) on delete cascade,
  conversation_id uuid references public.conversations (id) on delete cascade,
  created_at timestamptz not null default now(),
  read_at timestamptz,
  check (user_id <> actor_id)
);
create index on public.notifications (user_id, created_at desc);
create index on public.notifications (actor_id);
create index on public.notifications (post_id);
create index on public.notifications (comment_id);
create index on public.notifications (friend_request_id);
-- A busy chat is one notification, not one per message.
create unique index one_message_notice_per_chat on public.notifications
  (conversation_id, user_id) where kind = 'message';
create index on public.notifications (conversation_id);

alter table public.notifications enable row level security;
create policy read on public.notifications for select to authenticated
  using (user_id = (select auth.uid()) and not private.is_blocked(actor_id));

-- The person acting is always the caller, never a value from the client.
create function private.notify(
  p_user uuid, p_kind text, p_post uuid default null, p_comment uuid default null,
  p_friend_request uuid default null, p_conversation uuid default null) returns void
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
begin
  if me is null or p_user is null or p_user = me or private.is_blocked(p_user) then return; end if;
  insert into public.notifications
    (user_id, actor_id, kind, post_id, comment_id, friend_request_id, conversation_id)
  values (p_user, me, p_kind, p_post, p_comment, p_friend_request, p_conversation)
  on conflict (conversation_id, user_id) where kind = 'message'
    do update set created_at = now(), read_at = null;
end $$;

create function private.notify_comment() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  post_author uuid := (select author_id from public.posts where id = new.post_id);
  parent_author uuid := (select author_id from public.post_comments where id = new.parent_id);
begin
  perform private.notify(parent_author, 'reply', new.post_id, new.id);
  if parent_author is distinct from post_author then
    perform private.notify(post_author, 'comment', new.post_id, new.id);
  end if;
  return null;
end $$;
create trigger notify after insert on public.post_comments
  for each row execute function private.notify_comment();

create function private.notify_like() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'DELETE' then
    delete from public.notifications
     where kind = 'like' and post_id = old.post_id and actor_id = old.user_id;
  else
    perform private.notify((select author_id from public.posts where id = new.post_id), 'like', new.post_id);
  end if;
  return null;
end $$;
create trigger notify after insert or delete on public.post_likes
  for each row execute function private.notify_like();

create function private.notify_friend() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'INSERT' then
    perform private.notify(new.recipient_id, 'friend_request', p_friend_request => new.id);
  elsif old.status = 'pending' and new.status = 'accepted' then
    perform private.notify(new.requester_id, 'friend_accepted', p_friend_request => new.id);
  end if;
  return null;
end $$;
create trigger notify after insert or update on public.friend_requests
  for each row execute function private.notify_friend();

create function private.notify_conversation() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'INSERT' then
    perform private.notify(new.recipient_id, 'chat_request', p_conversation => new.id);
  elsif old.accepted_at is null and new.accepted_at is not null then
    perform private.notify(new.requester_id, 'chat_accepted', p_conversation => new.id);
  end if;
  return null;
end $$;
create trigger notify after insert or update on public.conversations
  for each row execute function private.notify_conversation();

create function private.notify_message() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  perform private.notify(
    (select case when requester_id = new.sender_id then recipient_id else requester_id end
       from public.conversations where id = new.conversation_id),
    'message', p_conversation => new.conversation_id);
  return null;
end $$;
create trigger notify after insert on public.messages
  for each row execute function private.notify_message();

create function public.mark_notifications_read() returns void
language sql security definer set search_path = '' as $$
  update public.notifications set read_at = now()
   where user_id = (select auth.uid()) and read_at is null;
$$;

revoke all on public.notifications from public, anon, authenticated;
revoke all on function private.notify(uuid, text, uuid, uuid, uuid, uuid), private.notify_comment(),
  private.notify_like(), private.notify_friend(), private.notify_conversation(),
  private.notify_message(), public.mark_notifications_read()
  from public, anon, authenticated;
grant select on public.notifications to authenticated;
grant execute on function public.mark_notifications_read() to authenticated, service_role;
grant all on public.notifications to service_role;

-- Lets the app show new notifications at once. Row-level security still applies.
do $$ begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    alter publication supabase_realtime add table public.notifications;
  end if;
end $$;
