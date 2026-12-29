-- Photos in posts, comments and anonymous discussions.
--
-- The bucket is private and only the server writes to it. A file's name is a
-- random id, and nothing readable says who uploaded it. A photo can be opened by
-- exactly those who can read the item it belongs to.
--
-- Files cannot be deleted from SQL. Deleting an item removes its photo rows, so
-- its files can no longer be opened; the hourly clean-up then deletes them.

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('photos', 'photos', false, 1000000, '{image/jpeg}');

-- Uploaded, whether or not it was used yet. Private: it names the uploader.
create table private.photo_uploads (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id) on delete cascade,
  width int not null check (width between 1 and 4096),
  height int not null check (height between 1 and 4096),
  created_at timestamptz not null default now(),
  used boolean not null default false
);
create index on private.photo_uploads (user_id, created_at);
alter table private.photo_uploads enable row level security;

create table public.photos (
  id uuid primary key,
  content_type public.content_type not null
    check (content_type in ('post', 'comment', 'anonymous_thread', 'anonymous_comment')),
  content_id uuid not null,
  position smallint not null check (position between 1 and 4),
  width int not null,
  height int not null,
  unique (content_type, content_id, position)
);
alter table public.photos enable row level security;
-- Each "exists" is itself filtered by the policy of the table it reads.
create policy read on public.photos for select to authenticated using (
  case content_type
    when 'post' then exists (select 1 from public.posts c where c.id = content_id)
    when 'comment' then exists (select 1 from public.post_comments c where c.id = content_id)
    when 'anonymous_thread' then exists (select 1 from public.anonymous_threads c where c.id = content_id)
    when 'anonymous_comment' then exists (select 1 from public.anonymous_comments c where c.id = content_id)
    else false
  end);

create policy "photos follow their item" on storage.objects for select to authenticated using (
  bucket_id = 'photos' and exists (
    select 1 from public.photos p
     where p.id = case when name ~ '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}[.]jpg$'
                       then left(name, 36)::uuid end));

-- ---------------------------------------------------------------- for the function

create function public.claim_photo_upload(p_user uuid, p_width int, p_height int) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  new_id uuid;
begin
  if not exists (select 1 from public.profiles where id = p_user and suspended_at is null) then
    raise exception 'not allowed' using errcode = '42501';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(p_user::text, 3));
  if (select count(*) from private.photo_uploads
       where user_id = p_user and created_at > now() - interval '1 day') >= 40 then
    raise exception 'rate_limited' using errcode = 'P0429';
  end if;
  -- The free plan holds 1 GB. Stop before Supabase restricts the whole app.
  if (select coalesce(sum((metadata ->> 'size')::bigint), 0) from storage.objects) > 800000000 then
    raise exception 'full' using errcode = 'P0507';
  end if;
  insert into private.photo_uploads (user_id, width, height)
  values (p_user, p_width, p_height) returning id into new_id;
  return new_id;
end $$;

-- Files no item uses. New ones get an hour, so a post being written keeps its
-- photos; attaching stops ten minutes earlier.
create function public.leftover_photos() returns setof text
language sql stable security definer set search_path = '' as $$
  select o.name from storage.objects o
   where o.bucket_id = 'photos' and o.created_at < now() - interval '1 hour'
     and not exists (select 1 from public.photos p where p.id::text || '.jpg' = o.name)
   limit 500;
$$;

-- Asks the photos function to delete them, but only when there are any. Its
-- address is next to that of the push function, which is set per project.
create function private.sweep_photos() returns void
language plpgsql security definer set search_path = '' as $$
declare
  url text := (select function_url from private.push_config);
begin
  if url is null or not exists (select 1 from public.leftover_photos()) then return; end if;
  perform net.http_post(url := regexp_replace(url, '/push$', '/photos?sweep=1'), body := '{}'::jsonb);
end $$;

do $$ begin
  if exists (select 1 from pg_available_extensions where name = 'pg_cron') then
    create extension if not exists pg_cron;
    perform cron.schedule('sweep-photos', '17 * * * *', 'select private.sweep_photos()');
  end if;
end $$;

-- ---------------------------------------------------------------- attaching

-- Internal: the caller must just have created the item.
create function private.attach_photos(p_type public.content_type, p_id uuid, p_photos uuid[])
returns void
language plpgsql security definer set search_path = '' as $$
declare
  wanted int := coalesce(cardinality(p_photos), 0);
  attached int;
begin
  if wanted = 0 then return; end if;
  if wanted > 4 then raise exception 'too many photos' using errcode = '22023'; end if;
  with mine as (
    update private.photo_uploads u set used = true
     where u.id = any (p_photos) and u.user_id = auth.uid() and not u.used
       and u.created_at > now() - interval '50 minutes'
    returning u.id, u.width, u.height)
  insert into public.photos (id, content_type, content_id, position, width, height)
    select id, p_type, p_id, array_position(p_photos, id), width, height from mine;
  get diagnostics attached = row_count;
  -- Someone else's, already used, too old, or listed twice.
  if attached <> wanted then
    raise exception 'photo not available' using errcode = 'P0410';
  end if;
end $$;

create function private.drop_photos() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  delete from public.photos
   where content_type = tg_argv[0]::public.content_type and content_id = old.id;
  return null;
end $$;
create trigger drop_photos after delete on public.posts
  for each row execute function private.drop_photos('post');
create trigger drop_photos after delete on public.post_comments
  for each row execute function private.drop_photos('comment');
create trigger drop_photos after delete on public.anonymous_threads
  for each row execute function private.drop_photos('anonymous_thread');
create trigger drop_photos after delete on public.anonymous_comments
  for each row execute function private.drop_photos('anonymous_comment');

-- ---------------------------------------------------------------- for the app

create function public.create_post(p_body text, p_photos uuid[] default '{}') returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.require_active();
  new_id uuid;
begin
  insert into public.posts (author_id, campus_id, body)
  values (me, private.my_campus(), p_body) returning id into new_id;
  perform private.attach_photos('post', new_id, p_photos);
  return new_id;
end $$;

-- Same conditions as the read policy of posts.
create function public.add_comment(
  p_post uuid, p_body text, p_parent uuid default null, p_photos uuid[] default '{}') returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.require_active();
  new_id uuid;
begin
  if not exists (select 1 from public.posts where id = p_post
                 and campus_id = private.my_campus() and not private.is_blocked(author_id)) then
    raise exception 'not allowed' using errcode = '42501';
  end if;
  insert into public.post_comments (post_id, parent_id, author_id, body)
  values (p_post, p_parent, me, p_body) returning id into new_id;
  perform private.attach_photos('comment', new_id, p_photos);
  return new_id;
end $$;

-- The two anonymous functions are unchanged except for p_photos.
drop function public.create_anonymous_thread(text);
drop function public.add_anonymous_comment(uuid, text, uuid);

create function public.create_anonymous_thread(p_body text, p_photos uuid[] default '{}') returns uuid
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
  values (private.my_campus(), p_body) returning id into new_id;
  insert into private.anonymous_participants (thread_id, user_id, alias_no)
  values (new_id, me, 0);
  perform private.attach_photos('anonymous_thread', new_id, p_photos);
  return new_id;
end $$;

create function public.add_anonymous_comment(
  p_thread uuid, p_body text, p_parent uuid default null, p_photos uuid[] default '{}') returns uuid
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
  return new_id;
end $$;

-- Runs with the reader's own permissions.
create function private.photos_of(p_type public.content_type, p_id uuid) returns jsonb
language sql stable security invoker set search_path = '' as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', id, 'width', width, 'height', height)
                            order by position), '[]')
    from public.photos where content_type = p_type and content_id = p_id;
$$;

create or replace view public.post_feed with (security_invoker = true) as
select p.id, p.body, p.version, p.lang, p.created_at,
       p.author_id, a.display_name as author_name,
       greatest(p.score, 0)::bigint as like_count,
       (select count(*) from public.post_comments c where c.post_id = p.id) as comment_count,
       private.my_vote('post', p.id) = 1 as liked_by_me,
       p.score, private.my_vote('post', p.id) as my_vote,
       private.photos_of('post', p.id) as photos
from public.posts p join public.profiles a on a.id = p.author_id;

create or replace view public.anonymous_feed with (security_invoker = true) as
select t.id, t.body, t.version, t.lang, t.created_at,
       (select count(*) from public.anonymous_comments c where c.thread_id = t.id) as comment_count,
       t.score, private.my_vote('anonymous_thread', t.id) as my_vote,
       private.photos_of('anonymous_thread', t.id) as photos
from public.anonymous_threads t;

create or replace view public.comment_feed with (security_invoker = true) as
select c.id, c.post_id, c.parent_id, c.body, c.version, c.lang, c.created_at,
       c.author_id, a.display_name as author_name,
       c.score, private.my_vote('comment', c.id) as my_vote,
       private.photos_of('comment', c.id) as photos
from public.post_comments c join public.profiles a on a.id = c.author_id;

create or replace view public.anonymous_comment_feed with (security_invoker = true) as
select c.id, c.thread_id, c.parent_id, c.alias_no, c.body, c.version, c.lang, c.created_at,
       c.score, private.my_vote('anonymous_comment', c.id) as my_vote,
       private.photos_of('anonymous_comment', c.id) as photos
from public.anonymous_comments c;

revoke all on private.photo_uploads, public.photos from public, anon, authenticated;
revoke all on function public.claim_photo_upload(uuid, int, int), public.leftover_photos(),
  private.sweep_photos(), private.attach_photos(public.content_type, uuid, uuid[]), private.drop_photos(),
  private.photos_of(public.content_type, uuid),
  public.create_post(text, uuid[]), public.add_comment(uuid, text, uuid, uuid[]),
  public.create_anonymous_thread(text, uuid[]), public.add_anonymous_comment(uuid, text, uuid, uuid[])
  from public, anon, authenticated, service_role;
grant select on public.photos to authenticated;
grant execute on function private.photos_of(public.content_type, uuid),
  public.create_post(text, uuid[]), public.add_comment(uuid, text, uuid, uuid[]),
  public.create_anonymous_thread(text, uuid[]), public.add_anonymous_comment(uuid, text, uuid, uuid[])
  to authenticated;
grant execute on function public.claim_photo_upload(uuid, int, int), public.leftover_photos() to service_role;
