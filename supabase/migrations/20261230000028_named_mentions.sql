-- @mentions in comments on posts, by username.
--
-- As in anonymous discussions (0017), the server reads them out of the comment
-- itself, so no client names a recipient.
--
-- Someone can be mentioned if the writer can see them under this post: its
-- author, or a student with a comment that is not deleted. Anything else, one's
-- own name, and anyone blocked in either direction stay ordinary text.
--
-- To undo: restore notify_comment from 0003 and comment_feed from 0019 (the view
-- needs a drop first), delete the notifications of kind 'mention', restore
-- notifications_kind_check from 0017, then drop what this file creates.

alter table public.post_comments
  -- Usernames, which never change hands.
  add column mentions text[] not null default '{}';

create function private.find_named_mentions() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  recent int;
begin
  if tg_op = 'UPDATE' then
    if new.body is not distinct from old.body then return new; end if;
  end if;
  -- Keep in step with usernameMention in feed_repository.dart. Only ASCII
  -- letters count as part of a word: Chinese is written without spaces.
  select coalesce(array_agg(distinct u.username order by u.username), '{}') into new.mentions
  from regexp_matches(new.body,
         '(?:^|[^A-Za-z0-9_])@([a-z][a-z0-9_]{2,19})(?![A-Za-z0-9_])', 'gi') r
  join public.profiles u on u.username = lower(r[1])
  where u.id <> new.author_id
    and not private.is_blocked(u.id)
    and (exists (select 1 from public.posts p where p.id = new.post_id and p.author_id = u.id)
      or exists (select 1 from public.post_comments c
                  where c.post_id = new.post_id and c.author_id = u.id
                    and c.deleted_at is null and c.id <> new.id));
  if cardinality(new.mentions) = 0 then return new; end if;
  if cardinality(new.mentions) > 5 then
    raise exception 'too many mentions' using errcode = 'P0413';
  end if;
  -- Every mention can ring a phone, so they are limited across posts too.
  perform pg_advisory_xact_lock(hashtextextended(new.author_id::text, 28));
  select coalesce(sum(cardinality(c.mentions)), 0) into recent
  from public.post_comments c
  where c.author_id = new.author_id and c.id <> new.id
    and c.created_at > now() - interval '10 minutes';
  if recent + cardinality(new.mentions) > 20 then
    raise exception 'rate_limited' using errcode = 'P0429';
  end if;
  return new;
end $$;
create trigger find_mentions before insert or update of body on public.post_comments
  for each row execute function private.find_named_mentions();

-- ---------------------------------------------------------------- notifications

alter table public.notifications drop constraint notifications_kind_check;
alter table public.notifications add constraint notifications_kind_check check (kind in (
  'comment', 'reply', 'like', 'friend_request', 'friend_accepted', 'chat_request',
  'chat_accepted', 'message', 'friend_post',
  'alias_request', 'alias_accepted', 'alias_message', 'alias_close',
  'anonymous_comment', 'anonymous_reply', 'anonymous_mention', 'mention'));
create unique index one_named_mention_per_comment on public.notifications (comment_id, user_id)
  where kind = 'mention';

-- Internal. The person acting is the caller, as in private.notify. Someone who
-- can no longer open the post, because of a block, is not called to it.
create function private.notify_named_mentions(p_comment uuid, p_post uuid, p_names text[]) returns void
language sql security definer set search_path = '' as $$
  insert into public.notifications (user_id, actor_id, kind, post_id, comment_id)
  select u.id, auth.uid(), 'mention', p.id, p_comment
  from public.profiles u join public.posts p on p.id = p_post
  where u.username = any (p_names) and u.id <> auth.uid() and not private.is_blocked(u.id)
    and not exists (select 1 from public.blocks b
                     where (b.blocker_id = u.id and b.blocked_id = p.author_id)
                        or (b.blocker_id = p.author_id and b.blocked_id = u.id))
  on conflict (comment_id, user_id) where kind = 'mention' do nothing;
$$;

-- As before, except that one comment is one notification: being mentioned says more.
create or replace function private.notify_comment() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  post_author uuid := (select author_id from public.posts where id = new.post_id);
  parent_author uuid := (select author_id from public.post_comments where id = new.parent_id);
  mentioned uuid[] := array(select id from public.profiles where username = any (new.mentions));
begin
  perform private.notify_named_mentions(new.id, new.post_id, new.mentions);
  if parent_author <> all (mentioned) then
    perform private.notify(parent_author, 'reply', new.post_id, new.id);
  end if;
  if parent_author is distinct from post_author and post_author <> all (mentioned) then
    perform private.notify(post_author, 'comment', new.post_id, new.id);
  end if;
  return null;
end $$;

-- An edit tells only those it adds. Deleting is covered: remove_comment and the
-- foreign key take every notification about the comment along.
create function private.named_mentions_changed() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  perform private.notify_named_mentions(new.id, new.post_id, new.mentions);
  return null;
end $$;
create trigger mentions_changed after update on public.post_comments
  for each row when (new.mentions is distinct from old.mentions and new.deleted_at is null)
  execute function private.named_mentions_changed();

-- ---------------------------------------------------------------- reading

create or replace view public.comment_feed with (security_invoker = true) as
select c.id, c.post_id, c.parent_id, c.body, c.version, c.lang, c.created_at,
       c.author_id, case when c.deleted_at is null then a.display_name else '' end as author_name,
       c.score, private.my_vote('comment', c.id) as my_vote,
       private.photos_of('comment', c.id) as photos,
       c.edited_at is not null as edited, private.edit_seconds(c.created_at) as edit_seconds,
       c.deleted_at is not null as deleted, c.sticker,
       case when c.deleted_at is null then a.username end as author_username,
       case when c.deleted_at is null then a.avatar end as author_avatar,
       c.mentions
from public.post_comments c join public.profiles a on a.id = c.author_id;

revoke all on function private.find_named_mentions(), private.named_mentions_changed(),
  private.notify_named_mentions(uuid, uuid, text[])
  from public, anon, authenticated, service_role;
