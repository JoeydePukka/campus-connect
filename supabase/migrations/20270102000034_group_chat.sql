-- Every group is a chat with two sides, Official and Anonymous (issues #30, #93).
-- One membership, two histories. Neither side can be turned off: there is no
-- setting for it. What was written before in groups stays as it is, as Topics.
--
-- Messages are in "private" and read only through group_messages, which checks
-- membership each time. What a phone is sent live is only its own row in
-- group_chat_states: that something changed, never what, who or when.
--
-- The anonymous side gives out the alias of the day it was written and times to
-- the minute. Nobody gets the account: not members, not those who look after the
-- group. It has no voice messages, no read receipts and no "typing".
--
-- group_chat_states is a table of its own, because the app from before this
-- change cannot read a chat_states row of another kind.
--
-- 0033 is a migration of issue #92 that is not released. This one does not need it.
--
-- To undo: drop the functions, triggers and tables made here, delete the
-- notifications of the two new kinds, and restore the policies from 0023 and 0024,
-- the constraints from 0032, and my_alias, group_has_open_report,
-- remove_group_content and group_reports from 0031.

-- Used only inside functions, because a new value cannot be used before commit.
alter type public.content_type add value if not exists 'group_message';

-- ---------------------------------------------------------------- tables

create table private.group_messages (
  id uuid primary key default gen_random_uuid(),
  group_id uuid not null references private.groups (id) on delete cascade,
  -- Exactly one of the two. An anonymous row does not name an account.
  author_id uuid references public.profiles (id) on delete cascade,
  persona_id uuid,
  alias text,
  body text not null,
  photos jsonb not null default '[]',
  voice jsonb,
  -- On the same side. Kept when that message goes.
  reply_to uuid,
  created_at timestamptz not null,
  -- Hidden but kept while it is reported.
  removed_at timestamptz,
  foreign key (persona_id, group_id) references private.group_personas (id, group_id),
  check (num_nonnulls(author_id, persona_id) = 1),
  check ((persona_id is null) = (alias is null)),
  -- A voice is recognised.
  constraint no_anonymous_voice check (voice is null or persona_id is null),
  constraint group_messages_body_check check (
    case when voice is not null then body = '' and photos = '[]'
         when body = '' then photos <> '[]'
         else char_length(btrim(body)) between 1 and 2000 end)
);
create index on private.group_messages (group_id, (persona_id is not null), created_at desc, id desc);
create index on private.group_messages (author_id, created_at);
create index on private.group_messages (persona_id, created_at);
create index on private.group_messages (group_id, alias) where alias is not null;
alter table private.group_messages enable row level security;
revoke all on private.group_messages from public, anon, authenticated, service_role;

create trigger drop_photos after delete on private.group_messages
  for each row execute function private.drop_photos('message');
create trigger drop_voice after delete on private.group_messages
  for each row when (old.voice is not null) execute function private.drop_voice();

-- How far a member has read is known to nobody else, and not given out: it is the
-- exact time of a message.
alter table private.group_members
  add column muted boolean not null default false,
  add column official_read_until timestamptz not null default now(),
  add column anonymous_read_until timestamptz not null default now();

create table public.group_chat_states (
  -- Random: Supabase announces the keys of deleted rows without access rules.
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null,
  group_id uuid not null,
  anonymous boolean not null,
  -- Counts, not times.
  changes int not null default 0,
  removals int not null default 0,
  unique (group_id, user_id, anonymous),
  -- Leaving or being removed ends it at once.
  foreign key (group_id, user_id) references private.group_members (group_id, user_id) on delete cascade
);
create index on public.group_chat_states (user_id);
alter table public.group_chat_states enable row level security;
create policy read on public.group_chat_states for select to authenticated
  using (user_id = (select auth.uid()));
revoke all on public.group_chat_states from public, anon, authenticated;
grant select on public.group_chat_states to authenticated;

create function private.start_group_chat() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  insert into public.group_chat_states (user_id, group_id, anonymous)
  values (new.user_id, new.group_id, false), (new.user_id, new.group_id, true);
  return null;
end $$;
create trigger start_group_chat after insert on private.group_members
  for each row execute function private.start_group_chat();
insert into public.group_chat_states (user_id, group_id, anonymous)
select m.user_id, m.group_id, s from private.group_members m, unnest(array[false, true]) s;

-- ---------------------------------------------------------------- who sees what

-- Members, from when they joined. On the Official side nothing between two who
-- have blocked each other. On the Anonymous side a block changes nothing, since a
-- missing message would show who wrote it.
create function private.sees_group_message(p_message uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from private.group_messages m
      join private.group_members me on me.group_id = m.group_id and me.user_id = auth.uid()
     where m.id = p_message and m.removed_at is null and m.created_at >= me.joined_at
       and private.group_role(m.group_id) is not null
       and (m.author_id is null or not private.is_blocked(m.author_id)));
$$;

alter policy read on public.photos using (
  case content_type
    when 'post' then exists (select 1 from public.posts c where c.id = content_id)
    when 'comment' then exists (select 1 from public.post_comments c where c.id = content_id)
    when 'anonymous_thread' then exists (select 1 from public.anonymous_threads c where c.id = content_id)
    when 'anonymous_comment' then exists (select 1 from public.anonymous_comments c where c.id = content_id)
    when 'message' then exists (select 1 from public.messages c where c.id = content_id)
                        or private.sees_alias_message(content_id)
                        or private.sees_group_message(content_id)
    else false
  end);
alter policy read on public.voice_notes using (
  exists (select 1 from public.messages m where m.id = message_id)
  or private.sees_alias_message(message_id)
  or private.sees_group_message(message_id));

-- ---------------------------------------------------------------- notifications

-- One entry per group and side, without saying who wrote.
alter table public.notifications drop constraint notifications_kind_check;
alter table public.notifications add constraint notifications_kind_check check (kind in (
  'comment', 'reply', 'like', 'friend_request', 'friend_accepted', 'chat_request',
  'chat_accepted', 'message', 'friend_post',
  'alias_request', 'alias_accepted', 'alias_message', 'alias_close',
  'anonymous_comment', 'anonymous_reply', 'anonymous_mention',
  'group_invite', 'group_comment', 'group_reply',
  'group_anonymous_comment', 'group_anonymous_reply',
  'group_message', 'group_anonymous_message'));

alter table public.notifications drop constraint alias_has_no_actor;
alter table public.notifications add constraint alias_has_no_actor check (
  case when kind in ('group_message', 'group_anonymous_message')
         then num_nonnulls(actor_id, alias_no, alias_chat_id, thread_id, group_alias) = 0
       when kind like 'alias%' then actor_id is null and alias_no is not null
                                    and alias_chat_id is not null and thread_id is null
       when kind like 'anonymous%' then actor_id is null and alias_no is not null
                                    and thread_id is not null and alias_chat_id is null
       when kind like 'group_anonymous%' then actor_id is null and group_alias is not null
                                    and alias_no is null and alias_chat_id is null and thread_id is null
       else actor_id is not null and alias_no is null and alias_chat_id is null
                                    and thread_id is null and group_alias is null end);
alter table public.notifications drop constraint group_entry_is_whole;
alter table public.notifications add constraint group_entry_is_whole check (
  case when kind in ('group_invite', 'group_message', 'group_anonymous_message')
         then num_nonnulls(group_id, group_name) = 2 and num_nonnulls(group_post_id, group_comment_id) = 0
       when kind like 'group%' then num_nonnulls(group_id, group_name, group_post_id, group_comment_id) = 4
       else num_nonnulls(group_id, group_name, group_post_id, group_comment_id, group_alias) = 0 end);
create unique index one_notice_per_group_chat on public.notifications (group_id, user_id, kind)
  where kind in ('group_message', 'group_anonymous_message');

-- Tells every member's phone that something changed, the writer's too: a phone
-- left out would show who wrote.
create function private.touch_group_chat(p_group uuid, p_anonymous boolean, p_removed boolean) returns void
language sql security definer set search_path = '' as $$
  update public.group_chat_states
     set changes = changes + 1, removals = removals + p_removed::int
   where group_id = p_group and anonymous = p_anonymous;
$$;

-- A phone rings for the first message, and then again only when that was read or
-- ten minutes have gone by, so a busy group is not a stream of interruptions. Not
-- at all for someone who was reading the chat a moment ago.
create function private.notify_group_chat(p_group uuid, p_anonymous boolean) returns void
language sql security definer set search_path = '' as $$
  insert into public.notifications as n (user_id, kind, group_id, group_name)
  select m.user_id, case when p_anonymous then 'group_anonymous_message' else 'group_message' end, g.id, g.name
    from private.group_members m join private.groups g on g.id = m.group_id
   where m.group_id = p_group and m.user_id <> auth.uid() and not m.muted
     and (p_anonymous or not private.is_blocked(m.user_id))
  on conflict (group_id, user_id, kind) where kind in ('group_message', 'group_anonymous_message')
    do update set created_at = now(), read_at = null, group_name = excluded.group_name
    where n.read_at < now() - interval '20 seconds'
       or (n.read_at is null and n.created_at < now() - interval '10 minutes');
$$;

-- ---------------------------------------------------------------- writing

-- As in 0031, and never a name that a message in the group shows.
create or replace function private.my_alias(p_group uuid, p_user uuid) returns private.group_aliases
language plpgsql security definer set search_path = '' as $$
declare
  today date := private.campus_today();
  persona uuid;
  found_row private.group_aliases;
begin
  insert into private.group_personas (group_id, user_id) values (p_group, p_user)
  on conflict (group_id, user_id) do nothing;
  select id into persona from private.group_personas where group_id = p_group and user_id = p_user;
  select * into found_row from private.group_aliases
   where group_id = p_group and day = today and persona_id = persona;
  if found then return found_row; end if;

  -- One at a time per group, so two first posts cannot take the same name. The
  -- unique constraint is the second safeguard.
  perform pg_advisory_xact_lock(hashtextextended(p_group::text, 31));
  delete from private.group_aliases where group_id = p_group and day < today - 1;
  for tries in 1..50 loop
    insert into private.group_aliases (group_id, day, persona_id, alias)
    select p_group, today, persona, r.alias from (select private.random_alias() as alias offset 0) r
     where not exists (select 1 from private.group_aliases a where a.group_id = p_group and a.alias = r.alias)
       and not exists (select 1 from private.group_posts p where p.group_id = p_group and p.alias = r.alias)
       and not exists (select 1 from private.group_comments c where c.group_id = p_group and c.alias = r.alias)
       and not exists (select 1 from private.group_messages m where m.group_id = p_group and m.alias = r.alias)
    on conflict do nothing;
    -- Also finds the name that another tab of the same student has just taken.
    select * into found_row from private.group_aliases
     where group_id = p_group and day = today and persona_id = persona;
    if found then return found_row; end if;
  end loop;
  raise exception 'no name left';
end $$;

create function public.send_group_message(
  p_group uuid, p_anonymous boolean, p_body text, p_photos uuid[] default '{}',
  p_reply_to uuid default null, p_voice uuid default null) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  me uuid;
  hidden private.group_aliases;
  made uuid := gen_random_uuid();
  v jsonb;
begin
  if p_anonymous is null then raise exception 'which side' using errcode = '22023'; end if;
  -- First, so that being removed from the group and writing in it take turns.
  perform 1 from private.groups where id = p_group for key share;
  me := private.require_member(p_group);
  if p_anonymous and p_voice is not null then
    raise exception 'not allowed' using errcode = '42501';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(me::text, 32));
  if (select count(*) from private.group_messages
       where author_id = me and created_at > now() - interval '1 minute')
   + (select count(*) from private.group_messages m join private.group_personas p on p.id = m.persona_id
       where p.user_id = me and m.created_at > now() - interval '1 minute') >= 40 then
    raise exception 'rate_limited' using errcode = 'P0429';
  end if;
  -- One at a time per group: times follow the order in which messages appear.
  perform pg_advisory_xact_lock(hashtextextended(p_group::text, 33));
  if p_reply_to is not null and not (private.sees_group_message(p_reply_to) and exists (
       select 1 from private.group_messages where id = p_reply_to and group_id = p_group
          and (persona_id is not null) = p_anonymous)) then
    raise exception 'content is gone' using errcode = '23503';
  end if;
  if p_anonymous then hidden := private.my_alias(p_group, me); end if;
  perform private.attach_photos('message', made, p_photos);
  if p_voice is not null then v := private.attach_voice(made, p_voice); end if;
  insert into private.group_messages
    (id, group_id, author_id, persona_id, alias, body, photos, voice, reply_to, created_at)
  values (made, p_group, case when not p_anonymous then me end, hidden.persona_id, hidden.alias,
          case when p_voice is null then private.caption(p_body, p_photos) else btrim(coalesce(p_body, '')) end,
          coalesce((select jsonb_agg(jsonb_build_object('id', id, 'width', width, 'height', height) order by position)
                      from public.photos where content_type = 'message' and content_id = made), '[]'),
          v, p_reply_to, clock_timestamp());
  perform private.touch_group_chat(p_group, p_anonymous, false);
  perform private.notify_group_chat(p_group, p_anonymous);
  return made;
end $$;

-- As in 0031, and for messages. Only one the caller can see.
create or replace function public.remove_group_content(p_type text, p_id uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  grp uuid;
  who uuid;
  hidden boolean;
  is_post boolean := p_type = 'group_post';
  reported boolean;
begin
  if is_post then
    select p.group_id, coalesce(p.author_id, r.user_id) into grp, who
      from private.group_posts p left join private.group_personas r on r.id = p.persona_id
     where p.id = p_id and p.removed_at is null for update of p;
  elsif p_type = 'group_comment' then
    select c.group_id, coalesce(c.author_id, r.user_id) into grp, who
      from private.group_comments c left join private.group_personas r on r.id = c.persona_id
     where c.id = p_id and c.removed_at is null for update of c;
  elsif p_type = 'group_message' then
    select m.group_id, coalesce(m.author_id, r.user_id), m.persona_id is not null into grp, who, hidden
      from private.group_messages m left join private.group_personas r on r.id = m.persona_id
     where m.id = p_id and m.removed_at is null and private.sees_group_message(m.id) for update of m;
  end if;
  perform private.require_member(grp);
  if who is distinct from me and private.group_role(grp) = 'member' then
    raise exception 'not allowed' using errcode = '42501';
  end if;
  reported := exists (select 1 from public.reports r
                       where r.resolved_at is null and r.content_type::text = p_type and r.content_id = p_id)
    or (is_post and exists (select 1 from public.reports r join private.group_comments c on c.id = r.content_id
          where r.resolved_at is null and r.content_type::text = 'group_comment' and c.post_id = p_id));

  -- As elsewhere in the app, an author cannot make reported words disappear.
  if who = me and reported and private.group_role(grp) = 'member' then
    raise exception 'under review' using errcode = 'P0423';
  end if;
  if p_type = 'group_message' then
    -- The same turn as sending, so phones hear of both in order.
    perform pg_advisory_xact_lock(hashtextextended(grp::text, 33));
    if reported then
      update private.group_messages set removed_at = now() where id = p_id;
    else
      delete from private.group_messages where id = p_id;
    end if;
    perform private.touch_group_chat(grp, hidden, true);
  elsif is_post and not reported then
    delete from private.group_posts where id = p_id;
  elsif is_post then
    update private.group_posts set removed_at = now() where id = p_id;
  else
    -- Stays as an empty place, so that answers to it keep their meaning.
    update private.group_comments set removed_at = now(), body = case when reported then body else '' end
     where id = p_id;
  end if;
  if who is distinct from me then
    insert into private.group_log (group_id, actor_id, action, target) values (grp, me, 'remove_' || p_type, p_id);
  end if;
end $$;

-- ---------------------------------------------------------------- reading

-- Oldest first: the latest 50, the 50 before a message, or up to 200 after one.
-- The order is the server's, because anonymous times are only to the minute.
create function public.group_messages(
  p_group uuid, p_anonymous boolean, p_before uuid default null, p_after uuid default null)
returns table (id uuid, body text, created_at timestamptz, author_id uuid, author_name text,
               author_username text, author_avatar text, alias text, mine boolean,
               reply_to uuid, photos jsonb, voice jsonb)
language plpgsql stable security definer set search_path = '' as $$
declare
  me uuid := private.require_member(p_group);
  since timestamptz;
  cursor_at timestamptz;
  picked uuid[];
begin
  if p_anonymous is null or (p_before is not null and p_after is not null) then
    raise exception 'which messages' using errcode = '22023';
  end if;
  select joined_at into since from private.group_members where group_id = p_group and user_id = me;
  if coalesce(p_before, p_after) is not null then
    select m.created_at into cursor_at from private.group_messages m
     where m.id = coalesce(p_before, p_after) and m.group_id = p_group
       and (m.persona_id is not null) = p_anonymous and m.created_at >= since;
    -- Removed meanwhile: the app starts again from the latest.
    if cursor_at is null then raise exception 'content is gone' using errcode = '23503'; end if;
  end if;
  select array_agg(x.id) into picked from (
    select m.id from private.group_messages m
     where m.group_id = p_group and (m.persona_id is not null) = p_anonymous
       and m.removed_at is null and m.created_at >= since
       and (m.author_id is null or not private.is_blocked(m.author_id))
       and (p_before is null or (m.created_at, m.id) < (cursor_at, p_before))
       and (p_after is null or (m.created_at, m.id) > (cursor_at, p_after))
     order by case when p_after is not null then m.created_at end,
              case when p_after is not null then m.id end,
              m.created_at desc, m.id desc
     limit case when p_after is null then 50 else 200 end) x;
  return query
  select m.id, m.body,
         case when m.persona_id is null then m.created_at else date_trunc('minute', m.created_at) end,
         m.author_id, a.display_name, a.username::text, a.avatar::text, m.alias,
         coalesce(m.author_id, r.user_id) is not distinct from me, m.reply_to, m.photos, m.voice
    from private.group_messages m
    left join public.profiles a on a.id = m.author_id
    left join private.group_personas r on r.id = m.persona_id
   where m.id = any (picked) order by m.created_at, m.id;
end $$;

-- The caller's groups for the list of chats, two rows each.
create function public.my_group_chats()
returns table (group_id uuid, name text, restricted boolean, members bigint, muted boolean, anonymous boolean,
               last_body text, last_at timestamptz, last_name text, last_mine boolean, last_voice boolean, unread int)
language sql stable security definer set search_path = '' as $$
  select g.id, g.name, g.restricted, (select count(*) from private.group_members c where c.group_id = g.id),
         me.muted, side.hidden, last.body, last.at, last.name, last.mine, last.voice, new.n
    from private.group_members me join private.groups g on g.id = me.group_id
    cross join (values (false), (true)) side (hidden)
    left join lateral (
      select left(m.body, 120) as body,
             case when side.hidden then date_trunc('minute', m.created_at) else m.created_at end as at,
             coalesce(m.alias, a.display_name) as name,
             coalesce(m.author_id, r.user_id) is not distinct from me.user_id as mine,
             m.voice is not null as voice
        from private.group_messages m
        left join public.profiles a on a.id = m.author_id
        left join private.group_personas r on r.id = m.persona_id
       where m.group_id = g.id and (m.persona_id is not null) = side.hidden
         and m.removed_at is null and m.created_at >= me.joined_at
         and (m.author_id is null or not private.is_blocked(m.author_id))
       order by m.created_at desc, m.id desc limit 1) last on true
    cross join lateral (
      select count(*)::int as n from (
        select 1 from private.group_messages m
          left join private.group_personas r on r.id = m.persona_id
         where m.group_id = g.id and (m.persona_id is not null) = side.hidden
           and m.removed_at is null and m.created_at >= me.joined_at
           and m.created_at > case when side.hidden then me.anonymous_read_until else me.official_read_until end
           and coalesce(m.author_id, r.user_id) is distinct from me.user_id
           and (m.author_id is null or not private.is_blocked(m.author_id))
         limit 100) x) new
   where me.user_id = (select auth.uid()) and private.group_role(g.id) is not null;
$$;

-- The chat is open in front of the caller, down to this message. Told to nobody.
create function public.mark_group_read(p_message uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  grp uuid;
  hidden boolean;
  until timestamptz;
begin
  if me is null or not private.sees_group_message(p_message) then return; end if;
  select m.group_id, m.persona_id is not null, m.created_at into grp, hidden, until
    from private.group_messages m where m.id = p_message;
  update public.notifications set read_at = now()
   where user_id = me and group_id = grp
     and kind = case when hidden then 'group_anonymous_message' else 'group_message' end;
  update private.group_members
     set official_read_until = case when hidden then official_read_until else until end,
         anonymous_read_until = case when hidden then until else anonymous_read_until end
   where group_id = grp and user_id = me
     and case when hidden then anonymous_read_until else official_read_until end < until;
  -- The caller's other devices take the number away too.
  if found then
    update public.group_chat_states set changes = changes + 1
     where group_id = grp and user_id = me and anonymous = hidden;
  end if;
end $$;

-- No notifications from the chat. Invitations and answers to one's own topics
-- still come. Told to nobody.
create function public.mute_group(p_group uuid, p_muted boolean) returns void
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.require_member(p_group);
begin
  update private.group_members set muted = p_muted where group_id = p_group and user_id = me;
  update public.group_chat_states set changes = changes + 1 where group_id = p_group and user_id = me;
end $$;

-- Whether to explain, before the first message, what being anonymous does not hide.
create function public.new_to_anonymous_chat() returns boolean
language sql stable security definer set search_path = '' as $$
  select not exists (select 1 from private.group_messages m join private.group_personas p on p.id = m.persona_id
                      where p.user_id = auth.uid());
$$;

-- ---------------------------------------------------------------- reports

create or replace function private.group_has_open_report(p_group uuid) returns boolean
language plpgsql stable security definer set search_path = '' as $$
begin
  return exists (select 1 from public.reports r join private.group_posts p on p.id = r.content_id
                  where r.resolved_at is null and r.content_type::text = 'group_post' and p.group_id = p_group)
      or exists (select 1 from public.reports r join private.group_comments c on c.id = r.content_id
                  where r.resolved_at is null and r.content_type::text = 'group_comment' and c.group_id = p_group)
      or exists (select 1 from public.reports r join private.group_messages m on m.id = r.content_id
                  where r.resolved_at is null and r.content_type::text = 'group_message' and m.group_id = p_group);
end $$;

create or replace function private.group_reports() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  grp uuid;
begin
  if new.content_type::text = 'group_post' then
    select group_id into grp from private.group_posts
     where id = new.content_id and removed_at is null for key share;
  elsif new.content_type::text = 'group_comment' then
    select group_id into grp from private.group_comments
     where id = new.content_id and removed_at is null for key share;
  elsif new.content_type::text = 'group_message' then
    select group_id into grp from private.group_messages
     where id = new.content_id and removed_at is null for key share;
    if not private.sees_group_message(new.content_id) then grp := null; end if;
  else
    return new;
  end if;
  if grp is null or private.group_role(grp) is null then
    raise exception 'content is gone' using errcode = '23503';
  end if;
  return new;
end $$;

-- ---------------------------------------------------------------- access

do $$ declare f record; begin
  for f in select p.oid::regprocedure as sig, p.proname as name, n.nspname = 'public' as open
    from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where (n.nspname = 'private' and p.proname in ('start_group_chat', 'sees_group_message', 'touch_group_chat',
            'notify_group_chat', 'my_alias', 'group_has_open_report', 'group_reports'))
      or (n.nspname = 'public' and p.proname in ('send_group_message', 'remove_group_content', 'group_messages',
            'my_group_chats', 'mark_group_read', 'mute_group', 'new_to_anonymous_chat'))
  loop
    execute format('revoke all on function %s from public, anon, authenticated, service_role', f.sig);
    -- The second is used by the policies on photos and voice_notes.
    if f.open or f.name = 'sees_group_message' then
      execute format('grant execute on function %s to authenticated', f.sig);
    end if;
  end loop;
end $$;

do $$ begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    alter publication supabase_realtime add table public.group_chat_states;
  end if;
end $$;
