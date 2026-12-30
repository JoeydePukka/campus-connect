-- Posts, discussions and comments may be photos alone, without words (issue #53).
--
-- The text of such an item is empty. Whether an empty text is allowed depends on
-- what is attached, which a check on one table cannot see, so a trigger looks
-- once the item is complete: at the end of the request, or as soon as one of the
-- functions below has attached everything. It also refuses a text of only line
-- breaks, which the checks let through.
--
-- To undo: once no item has an empty text, restore the four checks from 0001,
-- 0011 and 0018, the four functions from 0009 and 0018, my_anonymous_activity
-- from 0011 and my_alias_chats from 0005, then drop the trigger and its function.

alter table public.posts
  drop constraint posts_body_check,
  add constraint posts_body_check check (body = '' or char_length(btrim(body)) between 1 and 2000);

alter table public.anonymous_threads
  drop constraint anonymous_threads_body_check,
  add constraint anonymous_threads_body_check check (
    body = '' or deleted_at is null and char_length(btrim(body)) between 1 and 2000);

alter table public.post_comments
  drop constraint post_comments_body_check,
  add constraint post_comments_body_check check (
    case when deleted_at is not null then body = '' and sticker is null
         else body = '' or char_length(btrim(body)) between 1 and 1000 end);

alter table public.anonymous_comments
  drop constraint anonymous_comments_body_check,
  add constraint anonymous_comments_body_check check (
    case when deleted_at is not null then body = '' and sticker is null
         else body = '' or char_length(btrim(body)) between 1 and 1000 end);

create function private.refuse_nothing() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  -- As it is now: the item may have changed since the trigger was queued.
  item jsonb;
begin
  execute format('select to_jsonb(i) from %I.%I i where id = $1', tg_table_schema, tg_table_name)
    into item using new.id;
  if item is not null and item ->> 'body' !~ '\S'
     and item ->> 'deleted_at' is null and item ->> 'sticker' is null
     and not exists (select 1 from public.photos
                      where content_type = tg_argv[0]::public.content_type and content_id = new.id) then
    raise exception 'empty' using errcode = '23514';
  end if;
  return null;
end $$;

create constraint trigger says_something after insert or update of body on public.posts
  deferrable initially deferred for each row when (new.body !~ '\S')
  execute function private.refuse_nothing('post');
create constraint trigger says_something after insert or update of body on public.post_comments
  deferrable initially deferred for each row when (new.body !~ '\S')
  execute function private.refuse_nothing('comment');
create constraint trigger says_something after insert or update of body on public.anonymous_threads
  deferrable initially deferred for each row when (new.body !~ '\S')
  execute function private.refuse_nothing('anonymous_thread');
create constraint trigger says_something after insert or update of body on public.anonymous_comments
  deferrable initially deferred for each row when (new.body !~ '\S')
  execute function private.refuse_nothing('anonymous_comment');

-- Internal. Runs the trigger now, so the refusal comes from the function itself.
create function private.check_complete() returns void
language plpgsql set search_path = '' as $$
begin
  set constraints public.says_something immediate;
  set constraints public.says_something deferred;
end $$;

-- Internal. With photos, a caption of only spaces is no caption.
create function private.caption(p_body text, p_photos uuid[]) returns text
language sql immutable set search_path = '' as $$
  select case when p_body !~ '\S' and cardinality(p_photos) > 0 then '' else p_body end;
$$;

-- The four ways to write, as before except for the caption and the last check.

create or replace function public.create_post(p_body text, p_photos uuid[] default '{}') returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.require_active();
  new_id uuid;
begin
  insert into public.posts (author_id, campus_id, body)
  values (me, private.my_campus(), private.caption(p_body, p_photos)) returning id into new_id;
  perform private.attach_photos('post', new_id, p_photos);
  perform private.check_complete();
  return new_id;
end $$;

create or replace function public.create_anonymous_thread(p_body text, p_photos uuid[] default '{}') returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  new_id uuid;
begin
  if me is null or not private.is_active() then
    raise exception 'not allowed' using errcode = '42501';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(me::text, 1));
  if (select count(*) from private.anonymous_participants
      where user_id = me and alias_no = 0 and assigned_at > now() - interval '1 hour') >= 5 then
    raise exception 'rate_limited' using errcode = 'P0429';
  end if;
  insert into public.anonymous_threads (campus_id, body)
  values (private.my_campus(), private.caption(p_body, p_photos)) returning id into new_id;
  insert into private.anonymous_participants (thread_id, user_id, alias_no)
  values (new_id, me, 0);
  perform private.attach_photos('anonymous_thread', new_id, p_photos);
  perform private.check_complete();
  return new_id;
end $$;

create or replace function public.add_comment(
  p_post uuid, p_body text, p_parent uuid default null, p_photos uuid[] default '{}',
  p_sticker text default null) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.require_active();
  shown jsonb;
  new_id uuid;
begin
  if not exists (select 1 from public.posts where id = p_post
                 and campus_id = private.my_campus() and not private.is_blocked(author_id)) then
    raise exception 'not allowed' using errcode = '42501';
  end if;
  shown := private.sticker_for(p_sticker);
  insert into public.post_comments (post_id, parent_id, author_id, body, sticker)
  values (p_post, p_parent, me, private.caption(p_body, p_photos), shown) returning id into new_id;
  perform private.attach_photos('comment', new_id, p_photos);
  perform private.attach_sticker('comment', new_id, p_sticker, shown);
  perform private.check_complete();
  return new_id;
end $$;

create or replace function public.add_anonymous_comment(
  p_thread uuid, p_body text, p_parent uuid default null, p_photos uuid[] default '{}',
  p_key uuid default null, p_sticker text default null) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  my_alias int;
  shown jsonb;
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

  shown := private.sticker_for(p_sticker);
  insert into public.anonymous_comments (thread_id, parent_id, alias_no, body, sticker)
  values (p_thread, p_parent, my_alias, private.caption(p_body, p_photos), shown) returning id into new_id;
  perform private.attach_photos('anonymous_comment', new_id, p_photos);
  perform private.attach_sticker('anonymous_comment', new_id, p_sticker, shown);
  perform private.check_complete();
  if p_key is not null then
    delete from private.comment_keys where user_id = me and created_at < now() - interval '1 day';
    insert into private.comment_keys (user_id, key, comment_id) values (me, p_key, new_id);
  end if;
  return new_id;
end $$;

-- Lists that show only words must say what an entry without any is: a photo, a
-- sticker or a deleted discussion.
drop function public.my_anonymous_activity();
create function public.my_anonymous_activity()
returns table (kind text, id uuid, thread_id uuid, body text, version int, lang text,
               created_at timestamptz, thread_body text, sticker boolean)
language plpgsql stable security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
begin
  if me is null then
    raise exception 'not allowed' using errcode = '42501';
  end if;
  return query
  select entries.kind, entries.id, entries.thread_id, entries.body, entries.version,
         entries.lang, entries.created_at, entries.thread_body, entries.sticker
  from (
    select 'thread'::text as kind, t.id as id, t.id as thread_id, t.body as body,
           t.version as version, t.lang as lang, t.created_at as created_at,
           t.body as thread_body, false as sticker
    from private.anonymous_participants p
    join public.anonymous_threads t on t.id = p.thread_id
    where p.user_id = me and p.alias_no = 0 and t.deleted_at is null
    union all
    select 'comment'::text, c.id, c.thread_id, c.body, c.version, c.lang, c.created_at,
           t.body, c.sticker is not null
    from private.anonymous_participants p
    join public.anonymous_comments c
      on c.thread_id = p.thread_id and c.alias_no = p.alias_no
    join public.anonymous_threads t on t.id = c.thread_id
    where p.user_id = me and c.deleted_at is null
  ) entries
  order by entries.created_at desc
  limit 100;
end $$;

drop function public.my_alias_chats();
create function public.my_alias_chats()
returns table (id uuid, status text, alias_no int, my_alias_no int, thread_id uuid,
               thread_start text, created_at timestamptz, close text,
               friend_id uuid, friend_name text, thread_deleted boolean)
language plpgsql stable security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
begin
  if me is null then raise exception 'not allowed' using errcode = '42501'; end if;
  return query
  select c.id,
         case when c.ended_at is not null then 'ended'
              when c.accepted_at is not null then 'open'
              when c.to_user = me then 'incoming' else 'outgoing' end,
         theirs.alias_no, mine.alias_no, c.thread_id, left(t.body, 120), c.created_at,
         case when c.close_friends_at is not null then 'friends'
              when c.accepted_at is null then 'none'
              when exists (select 1 from private.close_friend_asks a
                           where a.chat_id = c.id and a.user_id = me) then 'asked_by_me'
              when exists (select 1 from private.close_friend_asks a
                           where a.chat_id = c.id and a.user_id = o.id and a.dismissed_at is null)
                   and not private.is_blocked(o.id) then 'asked_by_them'
              else 'none' end,
         case when c.close_friends_at is not null then o.id end,
         case when c.close_friends_at is not null then o.display_name end,
         t.deleted_at is not null
  from private.alias_chats c
  join public.profiles o on o.id = case when c.from_user = me then c.to_user else c.from_user end
  join public.anonymous_threads t on t.id = c.thread_id
  join private.anonymous_participants theirs
    on theirs.thread_id = c.thread_id and theirs.user_id = o.id
  join private.anonymous_participants mine
    on mine.thread_id = c.thread_id and mine.user_id = me
  where me in (c.from_user, c.to_user) and c.cancelled_at is null
    and c.ended_by is distinct from me
    and (c.accepted_at is not null or c.from_user = me
         or (c.declined_at is null and not private.is_blocked(c.from_user)))
  order by coalesce((select max(m.created_at) from private.alias_messages m
                     where m.chat_id = c.id), c.accepted_at, c.created_at) desc
  limit 100;
end $$;

revoke all on function private.refuse_nothing(), private.check_complete(),
  private.caption(text, uuid[]), public.my_anonymous_activity(), public.my_alias_chats()
  from public, anon, authenticated, service_role;
grant execute on function public.my_anonymous_activity(), public.my_alias_chats() to authenticated;
