-- @mentions in anonymous discussions (issue #41).
--
-- The server reads the mentions out of the comment itself. No client names a
-- recipient, so none can be forged, and an edit is treated like a new comment.
--
-- Someone can be mentioned if readers can see them in this discussion: USX0, or
-- an alias with a comment that is not deleted. Anything else, and one's own
-- alias, stays ordinary text and notifies nobody. Whether a visible alias still
-- has an account is not revealed: such a mention looks the same.

alter table public.anonymous_comments
  -- Aliases of this discussion only. Never an account.
  add column mentions int[] not null default '{}';

create function private.find_mentions() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  recent int;
begin
  if tg_op = 'UPDATE' then
    if new.body is not distinct from old.body then return new; end if;
  end if;
  -- Keep in step with mentionPattern in anonymous_repository.dart. Only ASCII
  -- letters count as part of a word: Chinese is written without spaces.
  select coalesce(array_agg(distinct m.alias order by m.alias), '{}') into new.mentions
  from (select r[1]::int as alias from regexp_matches(new.body,
          '(?:^|[^A-Za-z0-9_])@USX(0|[1-9][0-9]{0,4})(?![A-Za-z0-9_])', 'gi') r) m
  where m.alias <> new.alias_no
    and (m.alias = 0 or exists (
      select 1 from public.anonymous_comments c
       where c.thread_id = new.thread_id and c.alias_no = m.alias
         and c.deleted_at is null and c.id <> new.id));

  if cardinality(new.mentions) = 0 then return new; end if;
  if cardinality(new.mentions) > 5 then
    raise exception 'too many mentions' using errcode = 'P0413';
  end if;
  -- Every mention can ring a phone, so they are limited across discussions too.
  perform pg_advisory_xact_lock(hashtextextended(me::text, 16));
  select coalesce(sum(cardinality(c.mentions)), 0) into recent
  from private.anonymous_participants p
  join public.anonymous_comments c on c.thread_id = p.thread_id and c.alias_no = p.alias_no
  where p.user_id = me and c.id <> new.id and c.created_at > now() - interval '10 minutes';
  if recent + cardinality(new.mentions) > 20 then
    raise exception 'rate_limited' using errcode = 'P0429';
  end if;
  return new;
end $$;
create trigger find_mentions before insert or update of body on public.anonymous_comments
  for each row execute function private.find_mentions();

-- ---------------------------------------------------------------- notifications

alter table public.notifications
  add column anonymous_comment_id uuid references public.anonymous_comments (id) on delete cascade;

alter table public.notifications drop constraint notifications_kind_check;
alter table public.notifications add constraint notifications_kind_check check (kind in (
  'comment', 'reply', 'like', 'friend_request', 'friend_accepted', 'chat_request',
  'chat_accepted', 'message', 'friend_post',
  'alias_request', 'alias_accepted', 'alias_message', 'alias_close',
  'anonymous_comment', 'anonymous_reply', 'anonymous_mention'));
alter table public.notifications add constraint mention_has_comment check (
  (kind = 'anonymous_mention') = (anonymous_comment_id is not null));

-- A mention is an entry of its own. The next ordinary answer must not replace
-- it, and because it is always a new row, the one-a-minute limit on phone
-- notifications never applies to it.
drop index public.one_notice_per_thread;
create unique index one_notice_per_thread on public.notifications (thread_id, user_id)
  where thread_id is not null and anonymous_comment_id is null;
create unique index one_mention_per_comment on public.notifications (anonymous_comment_id, user_id)
  where anonymous_comment_id is not null;

-- Internal. If discussions can be muted one day, mentions must still arrive:
-- the owner asked for that. Blocks are not checked, as for other anonymous
-- notifications, because a missing one would reveal who an alias is.
create function private.notify_mentions(
  p_comment uuid, p_thread uuid, p_writer int, p_aliases int[]) returns void
language sql security definer set search_path = '' as $$
  insert into public.notifications (user_id, kind, thread_id, alias_no, anonymous_comment_id)
  select p.user_id, 'anonymous_mention', p_thread, p_writer, p_comment
  from private.anonymous_participants p
  where p.thread_id = p_thread and p.alias_no = any (p_aliases) and p.alias_no <> p_writer
  on conflict (anonymous_comment_id, user_id) where anonymous_comment_id is not null do nothing;
$$;

create or replace function private.notify_anonymous_comment() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  answered int := (select alias_no from public.anonymous_comments where id = new.parent_id);
begin
  perform private.notify_mentions(new.id, new.thread_id, new.alias_no, new.mentions);
  insert into public.notifications (user_id, kind, thread_id, alias_no)
  select p.user_id,
         case when answered is null then 'anonymous_comment' else 'anonymous_reply' end,
         new.thread_id, new.alias_no
  from private.anonymous_participants p
  where p.thread_id = new.thread_id and p.alias_no = coalesce(answered, 0)
    and p.alias_no <> new.alias_no
    -- One comment, one notification: being mentioned says more.
    and p.alias_no <> all (new.mentions)
  on conflict (thread_id, user_id) where thread_id is not null and anonymous_comment_id is null
    do update set kind = excluded.kind, alias_no = excluded.alias_no,
                  created_at = now(), read_at = null;
  return null;
end $$;

create function private.comment_mentions_changed() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if new.deleted_at is not null then
    delete from public.notifications where anonymous_comment_id = new.id;
  else
    perform private.notify_mentions(new.id, new.thread_id, new.alias_no, new.mentions);
  end if;
  return null;
end $$;
create trigger mentions_changed after update on public.anonymous_comments
  for each row when (new.mentions is distinct from old.mentions or new.deleted_at is not null)
  execute function private.comment_mentions_changed();

-- ---------------------------------------------------------------- sending twice

-- When the answer to a comment is lost on the way, the app sends it again with
-- the same random key and gets the first comment back.
create table private.comment_keys (
  user_id uuid not null references public.profiles (id) on delete cascade,
  key uuid not null,
  comment_id uuid not null references public.anonymous_comments (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_id, key)
);
create index on private.comment_keys (comment_id);
alter table private.comment_keys enable row level security;
revoke all on private.comment_keys from public, anon, authenticated;

drop function public.add_anonymous_comment(uuid, text, uuid, uuid[]);
create function public.add_anonymous_comment(
  p_thread uuid, p_body text, p_parent uuid default null, p_photos uuid[] default '{}',
  p_key uuid default null) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  my_alias int;
  new_id uuid;
begin
  if me is null or not private.is_active() then
    raise exception 'not allowed' using errcode = '42501';
  end if;
  -- Locking the thread row makes alias numbering atomic: two people joining at
  -- once are given their numbers one after the other.
  perform 1 from public.anonymous_threads
   where id = p_thread and campus_id = private.my_campus() for update;
  if not found then
    raise exception 'not allowed' using errcode = '42501';
  end if;

  select k.comment_id into new_id from private.comment_keys k
    join public.anonymous_comments c on c.id = k.comment_id and c.thread_id = p_thread
   where k.user_id = me and k.key = p_key;
  if found then return new_id; end if;

  select alias_no into my_alias from private.anonymous_participants
   where thread_id = p_thread and user_id = me;
  if my_alias is null then
    select coalesce(max(a), 0) + 1 into my_alias from (
      select alias_no a from private.anonymous_participants where thread_id = p_thread
      union all
      -- Aliases of deleted accounts are never handed to someone else.
      select alias_no from public.anonymous_comments where thread_id = p_thread) used;
    insert into private.anonymous_participants (thread_id, user_id, alias_no)
    values (p_thread, me, my_alias);
  end if;

  if (select count(*) from public.anonymous_comments
      where thread_id = p_thread and alias_no = my_alias
        and created_at > now() - interval '1 minute') >= 10 then
    raise exception 'rate_limited' using errcode = 'P0429';
  end if;

  insert into public.anonymous_comments (thread_id, parent_id, alias_no, body)
  values (p_thread, p_parent, my_alias, p_body) returning id into new_id;
  perform private.attach_photos('anonymous_comment', new_id, p_photos);
  if p_key is not null then
    delete from private.comment_keys where user_id = me and created_at < now() - interval '1 day';
    insert into private.comment_keys (user_id, key, comment_id) values (me, p_key, new_id);
  end if;
  return new_id;
end $$;

create or replace view public.anonymous_comment_feed with (security_invoker = true) as
select c.id, c.thread_id, c.parent_id, c.alias_no, c.body, c.version, c.lang, c.created_at,
       c.score, private.my_vote('anonymous_comment', c.id) as my_vote,
       private.photos_of('anonymous_comment', c.id) as photos,
       c.edited_at is not null as edited, private.edit_seconds(c.created_at) as edit_seconds,
       c.deleted_at is not null as deleted, c.mentions
from public.anonymous_comments c;

revoke all on function private.find_mentions(), private.notify_mentions(uuid, uuid, int, int[]),
  private.comment_mentions_changed(),
  public.add_anonymous_comment(uuid, text, uuid, uuid[], uuid)
  from public, anon, authenticated, service_role;
grant execute on function public.add_anonymous_comment(uuid, text, uuid, uuid[], uuid) to authenticated;
