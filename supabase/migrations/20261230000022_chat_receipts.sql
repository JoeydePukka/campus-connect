-- The list of chats shows the last message and what is unread, and senders see
-- whether a message arrived and was read (issue #64).
--
-- Each student has one row per open chat, which only they can read. It says how
-- far they have read, and how far the other student has received and read. A
-- position is the time of a message, so nobody learns when it was read.
--
-- Alias chats never say "delivered". That is confirmed for all chats at once
-- when an app opens, so two aliases changing in the same second would show that
-- they are the same student.
--
-- To undo: drop the four triggers with their functions, the three public
-- functions, and the table.

create table public.chat_states (
  -- Random: Supabase announces the keys of deleted rows without access rules.
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id) on delete cascade,
  conversation_id uuid references public.conversations (id) on delete cascade,
  alias_chat_id uuid references private.alias_chats (id) on delete cascade,
  read_until timestamptz not null default now(),
  other_delivered_until timestamptz,
  other_read_until timestamptz,
  changed_at timestamptz not null default now(), -- a message came or went
  unique (conversation_id, user_id),
  unique (alias_chat_id, user_id),
  constraint one_chat check (num_nonnulls(conversation_id, alias_chat_id) = 1),
  constraint alias_never_delivered check (alias_chat_id is null or other_delivered_until is null)
);
create index on public.chat_states (user_id);
alter table public.chat_states enable row level security;
create policy read on public.chat_states for select to authenticated
  using (user_id = (select auth.uid()));

-- ---------------------------------------------------------------- rows

create function private.start_chat_state() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if tg_table_name = 'conversations' then
    insert into public.chat_states (user_id, conversation_id)
    values (new.requester_id, new.id), (new.recipient_id, new.id) on conflict do nothing;
  else
    insert into public.chat_states (user_id, alias_chat_id)
    values (new.from_user, new.id), (new.to_user, new.id) on conflict do nothing;
  end if;
  return null;
end $$;
create trigger start_chat_state after insert or update of accepted_at on public.conversations
  for each row when (new.accepted_at is not null) execute function private.start_chat_state();
create trigger start_chat_state after insert or update of accepted_at on private.alias_chats
  for each row when (new.accepted_at is not null) execute function private.start_chat_state();

-- What was sent before today counts as read by oneself, and claims nothing
-- about the other student.
insert into public.chat_states (user_id, conversation_id)
select u, c.id from public.conversations c, unnest(array[c.requester_id, c.recipient_id]) u
 where c.accepted_at is not null;
insert into public.chat_states (user_id, alias_chat_id)
select u, c.id from private.alias_chats c, unnest(array[c.from_user, c.to_user]) u
 where c.accepted_at is not null;

create function private.touch_chat_state() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if tg_table_name = 'messages' then
    update public.chat_states set changed_at = now() where conversation_id = new.conversation_id;
  else
    update public.chat_states set changed_at = now() where alias_chat_id = new.chat_id;
  end if;
  return null;
end $$;
create trigger touch_chat_state after insert on public.messages
  for each row execute function private.touch_chat_state();
create trigger touch_chat_state after insert on private.alias_messages
  for each row execute function private.touch_chat_state();

-- ---------------------------------------------------------------- receipts

-- The app has loaded these messages. Anything but messages to the caller in a
-- named chat is ignored, without saying so.
create function public.confirm_delivery(p_messages uuid[]) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null or not private.is_active() then return; end if;
  update public.chat_states s set other_delivered_until = got.until
    from (select m.conversation_id, m.sender_id, max(m.created_at) as until
            from public.messages m join public.conversations c on c.id = m.conversation_id
           where m.id = any (p_messages[1:100]) and m.sender_id <> auth.uid()
             and auth.uid() in (c.requester_id, c.recipient_id)
             and not private.is_blocked(m.sender_id)
           group by 1, 2) got
   where s.conversation_id = got.conversation_id and s.user_id = got.sender_id
     and (s.other_delivered_until is null or s.other_delivered_until < got.until);
end $$;

-- The chat is open in front of the caller, down to this message of the other
-- student. Ending an alias chat, or a block in a named one, stops telling the
-- other. A block by name does not touch an alias chat: the silence would tell
-- who the alias is.
create function public.mark_chat_read(p_message uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  named uuid;
  hidden uuid;
  sender uuid;
  until timestamptz;
  tell boolean;
begin
  if me is null or not private.is_active() then return; end if;
  select m.conversation_id, m.sender_id, m.created_at, not private.is_blocked(m.sender_id)
    into named, sender, until, tell
    from public.messages m join public.conversations c on c.id = m.conversation_id
   where m.id = p_message and m.sender_id <> me and me in (c.requester_id, c.recipient_id);
  if named is null then
    select m.chat_id, m.sender_id, m.created_at, c.ended_at is null
      into hidden, sender, until, tell
      from private.alias_messages m join private.alias_chats c on c.id = m.chat_id
     where m.id = p_message and m.sender_id <> me and me in (c.from_user, c.to_user)
       and c.ended_by is distinct from me;
    if hidden is null then return; end if;
  end if;
  update public.chat_states set read_until = until
   where user_id = me and (conversation_id = named or alias_chat_id = hidden) and read_until < until;
  if tell then
    update public.chat_states set other_read_until = until
     where user_id = sender and (conversation_id = named or alias_chat_id = hidden)
       and (other_read_until is null or other_read_until < until);
  end if;
end $$;

-- ---------------------------------------------------------------- the list

-- One row per open chat of the caller. incoming_id is the newest message to
-- confirm as delivered, for named chats only.
create function public.my_chat_summaries()
returns table (conversation_id uuid, alias_chat_id uuid, last_body text, last_at timestamptz,
               last_mine boolean, unread int, incoming_id uuid)
language sql stable security definer set search_path = '' as $$
  select s.conversation_id, s.alias_chat_id, last.body, last.created_at, last.mine, new.n, incoming.id
  from public.chat_states s
  left join private.alias_chats a on a.id = s.alias_chat_id
  left join lateral (
    (select left(m.body, 120) as body, m.created_at, m.sender_id = s.user_id as mine, m.id
       from public.messages m where m.conversation_id = s.conversation_id
      order by m.created_at desc, m.id desc limit 1)
    union all
    (select left(m.body, 120), m.created_at, m.sender_id = s.user_id, m.id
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

-- ---------------------------------------------------------------- access

revoke all on public.chat_states from public, anon, authenticated;
grant select on public.chat_states to authenticated;
revoke all on function private.start_chat_state(), private.touch_chat_state(),
  public.confirm_delivery(uuid[]), public.mark_chat_read(uuid), public.my_chat_summaries()
  from public, anon, authenticated, service_role;
grant execute on function public.confirm_delivery(uuid[]), public.mark_chat_read(uuid),
  public.my_chat_summaries() to authenticated;

do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    alter publication supabase_realtime add table public.chat_states;
  end if;
end $$;
