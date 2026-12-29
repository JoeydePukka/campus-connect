-- Anonymous discussions notify too (issue #33): the discussion's author about a
-- comment, and only the person answered about a reply. They were left out before, and
-- students who mostly write there never heard about answers.
--
-- The row shows the alias that wrote, never a person. It does link its owner to
-- the discussion, in a table only the owner can read, as alias chats already do.
--
-- Number 11 is edit and delete. Neither needs the other.

alter table public.notifications
  add column thread_id uuid references public.anonymous_threads (id) on delete cascade,
  -- When this row last caused a phone notification.
  add column pushed_at timestamptz;

alter table public.notifications drop constraint notifications_kind_check;
alter table public.notifications add constraint notifications_kind_check check (kind in (
  'comment', 'reply', 'like', 'friend_request', 'friend_accepted', 'chat_request',
  'chat_accepted', 'message', 'friend_post',
  'alias_request', 'alias_accepted', 'alias_message', 'alias_close',
  'anonymous_comment', 'anonymous_reply'));
alter table public.notifications drop constraint alias_has_no_actor;
alter table public.notifications add constraint alias_has_no_actor check (
  case when kind like 'alias%' then actor_id is null and alias_no is not null
                                    and alias_chat_id is not null and thread_id is null
       when kind like 'anonymous%' then actor_id is null and alias_no is not null
                                    and thread_id is not null and alias_chat_id is null
       else actor_id is not null and alias_no is null and alias_chat_id is null
                                    and thread_id is null end);

-- A busy discussion is one entry showing the latest answer.
create unique index one_notice_per_thread on public.notifications (thread_id, user_id)
  where thread_id is not null;

-- Blocks are deliberately not checked. Someone who blocked a student by name
-- could otherwise recognise their alias by the notification that never came.
create function private.notify_anonymous_comment() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  answered int := (select alias_no from public.anonymous_comments where id = new.parent_id);
begin
  insert into public.notifications (user_id, kind, thread_id, alias_no)
  select p.user_id,
         case when answered is null then 'anonymous_comment' else 'anonymous_reply' end,
         new.thread_id, new.alias_no
  from private.anonymous_participants p
  where p.thread_id = new.thread_id and p.alias_no = coalesce(answered, 0)
    and p.alias_no <> new.alias_no
  on conflict (thread_id, user_id) where thread_id is not null
    do update set kind = excluded.kind, alias_no = excluded.alias_no,
                  created_at = now(), read_at = null;
  return null;
end $$;
create trigger notify after insert on public.anonymous_comments
  for each row execute function private.notify_anonymous_comment();

-- A deleted discussion with private chats stays as an empty row (number 11), so
-- the cascade does not reach its notifications. Only deleted ones may be empty.
create function private.forget_deleted_thread() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  delete from public.notifications where thread_id = new.id;
  return null;
end $$;
create trigger forget after update on public.anonymous_threads
  for each row when (new.body = '') execute function private.forget_deleted_thread();

-- ---------------------------------------------------------------- at most one a minute

-- The limit used to count from the previous message, so in a steady chat no
-- further phone notification was sent. It now counts from the last one sent.
create function private.push_due() returns trigger
language plpgsql set search_path = '' as $$
begin
  if new.kind = 'like' or new.read_at is not null then return new; end if;
  if tg_op = 'UPDATE' then
    if new.created_at = old.created_at
       or (old.read_at is null and old.pushed_at > now() - interval '1 minute') then
      return new;
    end if;
  end if;
  new.pushed_at := clock_timestamp();
  return new;
end $$;
create trigger push_due before insert or update on public.notifications
  for each row execute function private.push_due();

create or replace function private.push_notification() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if new.pushed_at is null then return null; end if;
  if tg_op = 'UPDATE' then
    if new.pushed_at is not distinct from old.pushed_at then return null; end if;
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

revoke all on function private.notify_anonymous_comment(), private.push_due(),
  private.forget_deleted_thread()
  from public, anon, authenticated, service_role;
