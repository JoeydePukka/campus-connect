-- Authors edit their own posts, comments and anonymous entries for five minutes,
-- and delete them at any time.
--
-- Both go through functions that derive the author from auth.uid(), for anonymous
-- entries through the private alias mapping. No parameter names a person.
--
-- Deleting a post or discussion removes the whole conversation. A comment that
-- has replies becomes an empty placeholder, so the replies keep their place.
--
-- Private chats that grew out of an anonymous discussion belong to two students
-- and survive it. The discussion then stays as an empty row nobody can read.

alter table public.posts add column edited_at timestamptz;

alter table public.post_comments
  add column edited_at timestamptz,
  add column deleted_at timestamptz,
  drop constraint post_comments_body_check,
  add constraint post_comments_body_check check (
    case when deleted_at is null then char_length(btrim(body)) between 1 and 1000 else body = '' end);

alter table public.anonymous_threads
  add column edited_at timestamptz,
  add column deleted_at timestamptz,
  drop constraint anonymous_threads_body_check,
  add constraint anonymous_threads_body_check check (
    case when deleted_at is null then char_length(btrim(body)) between 1 and 2000 else body = '' end);

alter table public.anonymous_comments
  add column edited_at timestamptz,
  add column deleted_at timestamptz,
  drop constraint anonymous_comments_body_check,
  add constraint anonymous_comments_body_check check (
    case when deleted_at is null then char_length(btrim(body)) between 1 and 1000 else body = '' end);

drop policy read on public.anonymous_threads;
create policy read on public.anonymous_threads for select to authenticated
  using (campus_id = (select private.my_campus()) and deleted_at is null);

-- Only the functions below change or delete these rows.
drop policy edit on public.posts;
drop policy remove on public.posts;
drop policy edit on public.post_comments;
drop policy remove on public.post_comments;
revoke update (body), delete on public.posts from authenticated;
revoke update (body), delete on public.post_comments from authenticated;

-- ---------------------------------------------------------------- deleted things stay quiet

-- The functions for commenting, voting and asking to chat read as the owner, so
-- the policy above does not stop them.
create function private.refuse_deleted() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  gone boolean := false;
begin
  if tg_table_name = 'post_comments' then
    gone := exists (select 1 from public.post_comments
                    where id = new.parent_id and deleted_at is not null);
  elsif tg_table_name = 'anonymous_comments' then
    gone := exists (select 1 from public.anonymous_comments
                    where id = new.parent_id and deleted_at is not null)
         or exists (select 1 from public.anonymous_threads
                    where id = new.thread_id and deleted_at is not null);
  elsif tg_table_name = 'alias_chats' then
    gone := exists (select 1 from public.anonymous_threads
                    where id = new.thread_id and deleted_at is not null);
  elsif tg_table_name = 'votes' then
    gone := case new.content_type
      when 'comment' then exists (select 1 from public.post_comments
        where id = new.content_id and deleted_at is not null)
      when 'anonymous_thread' then exists (select 1 from public.anonymous_threads
        where id = new.content_id and deleted_at is not null)
      when 'anonymous_comment' then exists (select 1 from public.anonymous_comments
        where id = new.content_id and deleted_at is not null)
      else false end;
  end if;
  -- The code the app already shows as "no longer available".
  if gone then raise exception 'deleted' using errcode = '23503'; end if;
  return new;
end $$;
create trigger refuse_deleted before insert on public.post_comments
  for each row execute function private.refuse_deleted();
create trigger refuse_deleted before insert on public.anonymous_comments
  for each row execute function private.refuse_deleted();
create trigger refuse_deleted before insert on private.alias_chats
  for each row execute function private.refuse_deleted();
create trigger refuse_deleted before insert on private.votes
  for each row execute function private.refuse_deleted();

-- ---------------------------------------------------------------- whose, and until when

-- Seconds left to edit something created then. The app shows this and the server
-- enforces the same value, so a wrong clock on a phone does not matter.
create function private.edit_seconds(p_created timestamptz) returns int
language sql stable set search_path = '' as $$
  select greatest(0, ceil(extract(epoch from p_created + interval '5 minutes' - now())))::int;
$$;

create function private.content_table(p_type public.content_type) returns text
language sql immutable set search_path = '' as $$
  select case p_type::text
    when 'post' then 'posts' when 'comment' then 'post_comments'
    when 'anonymous_thread' then 'anonymous_threads'
    when 'anonymous_comment' then 'anonymous_comments' end;
$$;

-- Internal. True only for the caller's own, not yet deleted item.
create function private.is_my_content(p_type public.content_type, p_id uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select coalesce(case p_type::text
    when 'post' then exists (select 1 from public.posts
      where id = p_id and author_id = auth.uid())
    when 'comment' then exists (select 1 from public.post_comments
      where id = p_id and author_id = auth.uid() and deleted_at is null)
    when 'anonymous_thread' then exists (select 1 from public.anonymous_threads t
      join private.anonymous_participants p on p.thread_id = t.id and p.alias_no = 0
      where t.id = p_id and p.user_id = auth.uid() and t.deleted_at is null)
    when 'anonymous_comment' then exists (select 1 from public.anonymous_comments c
      join private.anonymous_participants p on p.thread_id = c.thread_id and p.alias_no = c.alias_no
      where c.id = p_id and p.user_id = auth.uid() and c.deleted_at is null)
  end, false);
$$;

-- ---------------------------------------------------------------- editing

-- p_version is the version the author was looking at, so an edit made on another
-- device meanwhile is not overwritten.
create function public.edit_content(
  p_type public.content_type, p_id uuid, p_version int, p_body text) returns void
language plpgsql security definer set search_path = '' as $$
declare
  tbl text := private.content_table(p_type);
  item record;
begin
  perform private.require_active();
  if tbl is null then raise exception 'not allowed' using errcode = '42501'; end if;
  execute format('select version, body, created_at from public.%I where id = $1 for update', tbl)
    into item using p_id;
  if not private.is_my_content(p_type, p_id)
     -- As for commenting: not under the post of someone who blocked them.
     or (p_type = 'comment' and exists (
       select 1 from public.post_comments c join public.posts p on p.id = c.post_id
        where c.id = p_id and private.is_blocked(p.author_id))) then
    raise exception 'not allowed' using errcode = '42501';
  end if;
  if private.edit_seconds(item.created_at) = 0 then
    raise exception 'too late to edit' using errcode = 'P0408';
  end if;
  if item.version is distinct from p_version then
    raise exception 'changed meanwhile' using errcode = 'P0409';
  end if;
  -- The table's own check lets line breaks through.
  if p_body is null or p_body !~ '\S' then
    raise exception 'empty' using errcode = '23514';
  end if;
  if p_body is not distinct from item.body then return; end if;
  -- The content_changed trigger raises the version and drops translations.
  execute format('update public.%I set body = $1, edited_at = now() where id = $2', tbl)
    using p_body, p_id;
end $$;

-- ---------------------------------------------------------------- deleting

-- Internal: the caller has checked the author and locked the conversation, which
-- makes new comments wait.
create function private.remove_comment(p_type public.content_type, p_id uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  tbl text := private.content_table(p_type);
  item uuid := p_id;
  answered boolean;
begin
  loop
    execute format('select exists (select 1 from public.%I where parent_id = $1)', tbl)
      into answered using item;
    exit when answered;
    execute format('delete from public.%I where id = $1 returning parent_id', tbl)
      into item using item;
    -- A placeholder whose last reply is gone has no purpose left.
    execute format('select id from public.%I where id = $1 and deleted_at is not null', tbl)
      into item using item;
    exit when item is null;
  end loop;

  if item = p_id then
    delete from private.votes where content_type = p_type and content_id = p_id;
    delete from public.photos where content_type = p_type and content_id = p_id;
    if p_type = 'comment' then
      delete from public.notifications where comment_id = p_id;
    end if;
    execute format('update public.%I set body = '''', edited_at = null, deleted_at = now()
                     where id = $1', tbl) using p_id;
  end if;
end $$;

-- Suspended students may still delete what they wrote.
create function public.delete_content(p_type public.content_type, p_id uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  container uuid;
begin
  -- The conversation is locked first, so deleting and answering take turns.
  if p_type = 'post' then
    perform 1 from public.posts where id = p_id for update;
  elsif p_type = 'comment' then
    select post_id into container from public.post_comments where id = p_id;
    perform 1 from public.posts where id = container for update;
  elsif p_type = 'anonymous_thread' then
    perform 1 from public.anonymous_threads where id = p_id for update;
  elsif p_type = 'anonymous_comment' then
    select thread_id into container from public.anonymous_comments where id = p_id;
    perform 1 from public.anonymous_threads where id = container for update;
  end if;
  if not private.is_my_content(p_type, p_id) then
    raise exception 'not allowed' using errcode = '42501';
  end if;

  if p_type = 'post' then
    delete from public.posts where id = p_id;
  elsif p_type <> 'anonymous_thread' then
    perform private.remove_comment(p_type, p_id);
  elsif not exists (select 1 from private.alias_chats
                    where thread_id = p_id and accepted_at is not null) then
    delete from public.anonymous_threads where id = p_id;
  else
    delete from private.alias_chats where thread_id = p_id and accepted_at is null;
    delete from public.anonymous_comments where thread_id = p_id;
    delete from private.votes where content_type = p_type and content_id = p_id;
    delete from public.photos where content_type = p_type and content_id = p_id;
    update public.anonymous_threads set body = '', edited_at = null, deleted_at = now()
     where id = p_id;
  end if;
end $$;

-- ---------------------------------------------------------------- reading

create or replace view public.post_feed with (security_invoker = true) as
select p.id, p.body, p.version, p.lang, p.created_at,
       p.author_id, a.display_name as author_name,
       greatest(p.score, 0)::bigint as like_count,
       (select count(*) from public.post_comments c
         where c.post_id = p.id and c.deleted_at is null) as comment_count,
       private.my_vote('post', p.id) = 1 as liked_by_me,
       p.score, private.my_vote('post', p.id) as my_vote,
       private.photos_of('post', p.id) as photos,
       p.edited_at is not null as edited, private.edit_seconds(p.created_at) as edit_seconds
from public.posts p join public.profiles a on a.id = p.author_id;

-- mine: whether the reader started it. Never whether anyone else did.
create or replace view public.anonymous_feed with (security_invoker = true) as
select t.id, t.body, t.version, t.lang, t.created_at,
       (select count(*) from public.anonymous_comments c
         where c.thread_id = t.id and c.deleted_at is null) as comment_count,
       t.score, private.my_vote('anonymous_thread', t.id) as my_vote,
       private.photos_of('anonymous_thread', t.id) as photos,
       t.edited_at is not null as edited, private.edit_seconds(t.created_at) as edit_seconds,
       coalesce(public.my_anonymous_alias(t.id) = 0, false) as mine
from public.anonymous_threads t;

create or replace view public.comment_feed with (security_invoker = true) as
select c.id, c.post_id, c.parent_id, c.body, c.version, c.lang, c.created_at,
       c.author_id, case when c.deleted_at is null then a.display_name else '' end as author_name,
       c.score, private.my_vote('comment', c.id) as my_vote,
       private.photos_of('comment', c.id) as photos,
       c.edited_at is not null as edited, private.edit_seconds(c.created_at) as edit_seconds,
       c.deleted_at is not null as deleted
from public.post_comments c join public.profiles a on a.id = c.author_id;

create or replace view public.anonymous_comment_feed with (security_invoker = true) as
select c.id, c.thread_id, c.parent_id, c.alias_no, c.body, c.version, c.lang, c.created_at,
       c.score, private.my_vote('anonymous_comment', c.id) as my_vote,
       private.photos_of('anonymous_comment', c.id) as photos,
       c.edited_at is not null as edited, private.edit_seconds(c.created_at) as edit_seconds,
       c.deleted_at is not null as deleted
from public.anonymous_comments c;

-- Unchanged except that deleted entries are left out.
create or replace function public.my_anonymous_activity()
returns table (kind text, id uuid, thread_id uuid, body text, version int, lang text,
               created_at timestamptz, thread_body text)
language plpgsql stable security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
begin
  if me is null then
    raise exception 'not allowed' using errcode = '42501';
  end if;
  return query
  select entries.kind, entries.id, entries.thread_id, entries.body, entries.version,
         entries.lang, entries.created_at, entries.thread_body
  from (
    select 'thread'::text as kind, t.id as id, t.id as thread_id, t.body as body,
           t.version as version, t.lang as lang, t.created_at as created_at,
           t.body as thread_body
    from private.anonymous_participants p
    join public.anonymous_threads t on t.id = p.thread_id
    where p.user_id = me and p.alias_no = 0 and t.deleted_at is null
    union all
    select 'comment'::text, c.id, c.thread_id, c.body, c.version, c.lang, c.created_at,
           t.body
    from private.anonymous_participants p
    join public.anonymous_comments c
      on c.thread_id = p.thread_id and c.alias_no = p.alias_no
    join public.anonymous_threads t on t.id = c.thread_id
    where p.user_id = me and c.deleted_at is null
  ) entries
  order by entries.created_at desc
  limit 100;
end $$;

revoke all on function private.refuse_deleted(), private.edit_seconds(timestamptz),
  private.content_table(public.content_type), private.is_my_content(public.content_type, uuid),
  private.remove_comment(public.content_type, uuid),
  public.edit_content(public.content_type, uuid, int, text),
  public.delete_content(public.content_type, uuid)
  from public, anon, authenticated, service_role;
grant execute on function private.edit_seconds(timestamptz),
  public.edit_content(public.content_type, uuid, int, text),
  public.delete_content(public.content_type, uuid) to authenticated;
