-- Stickers in comments and replies (issue #52), never in posts, discussions or
-- messages.
--
-- A comment carries its sticker itself, so it is read, blocked, reported and
-- deleted with it. It says which picture of the app's own pack it is, or only
-- that it is the writer's own picture and how large.
--
-- Nothing readable names the picture of someone's own sticker. The same id under
-- a named comment and an anonymous one would tell who the alias is. Files are
-- therefore opened by comment, through the stickers function, and storage has no
-- policy at all.

alter table public.post_comments
  add column sticker jsonb,
  drop constraint post_comments_body_check,
  add constraint post_comments_body_check check (
    case when deleted_at is not null then body = '' and sticker is null
         when sticker is not null and body = '' then true
         else char_length(btrim(body)) between 1 and 1000 end);

alter table public.anonymous_comments
  add column sticker jsonb,
  drop constraint anonymous_comments_body_check,
  add constraint anonymous_comments_body_check check (
    case when deleted_at is not null then body = '' and sticker is null
         when sticker is not null and body = '' then true
         else char_length(btrim(body)) between 1 and 1000 end);

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('stickers', 'stickers', false, 450000, '{image/jpeg,image/png}');

-- The app's own pack. The pictures are part of the app. Keep in step with
-- packStickers in stickers.dart.
create table private.pack_stickers (key text primary key check (key ~ '^[a-z]+$'));
insert into private.pack_stickers values
  ('hello'), ('thanks'), ('haha'), ('love'), ('cry'), ('wow'),
  ('cheer'), ('shy'), ('sleepy'), ('study'), ('noodles'), ('tea');

-- A picture says nothing about who added it. It stays while a collection or a
-- comment uses it.
create table private.sticker_files (
  id uuid primary key default gen_random_uuid(),
  width int not null check (width between 1 and 512),
  height int not null check (height between 1 and 512),
  created_at timestamptz not null default now()
);

create table private.sticker_collection (
  user_id uuid not null references public.profiles (id) on delete cascade,
  file_id uuid not null references private.sticker_files (id),
  used_at timestamptz not null default now(),
  primary key (user_id, file_id)
);
create index on private.sticker_collection (file_id);

create table private.sent_stickers (
  content_type public.content_type not null check (content_type in ('comment', 'anonymous_comment')),
  content_id uuid not null,
  file_id uuid not null references private.sticker_files (id),
  primary key (content_type, content_id)
);
create index on private.sent_stickers (file_id);

-- Only counts, so removing a sticker does not make room for another upload.
create table private.sticker_uploads (
  user_id uuid not null references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now()
);
create index on private.sticker_uploads (user_id, created_at);

alter table private.pack_stickers enable row level security;
alter table private.sticker_files enable row level security;
alter table private.sticker_collection enable row level security;
alter table private.sent_stickers enable row level security;
alter table private.sticker_uploads enable row level security;

-- ---------------------------------------------------------------- for the function

create function public.claim_sticker_upload(p_user uuid, p_width int, p_height int) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  new_id uuid;
begin
  if not exists (select 1 from public.profiles where id = p_user and suspended_at is null) then
    raise exception 'not allowed' using errcode = '42501';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(p_user::text, 18));
  delete from private.sticker_uploads where user_id = p_user and created_at < now() - interval '1 day';
  if (select count(*) from private.sticker_uploads where user_id = p_user) >= 30 then
    raise exception 'rate_limited' using errcode = 'P0429';
  end if;
  if (select count(*) from private.sticker_collection where user_id = p_user) >= 60 then
    raise exception 'collection full' using errcode = 'P0414';
  end if;
  -- Shared with photos: see claim_photo_upload.
  if (select coalesce(sum((metadata ->> 'size')::bigint), 0) from storage.objects) > 800000000 then
    raise exception 'full' using errcode = 'P0507';
  end if;
  insert into private.sticker_uploads (user_id) values (p_user);
  insert into private.sticker_files (width, height) values (p_width, p_height) returning id into new_id;
  return new_id;
end $$;

-- Once the file is stored.
create function public.keep_sticker(p_user uuid, p_file uuid) returns void
language sql security definer set search_path = '' as $$
  insert into private.sticker_collection (user_id, file_id) values (p_user, p_file);
$$;

-- The file behind a comment's sticker. The function first asks, as the reader,
-- whether that comment can be read.
create function public.sent_sticker_file(p_type public.content_type, p_id uuid) returns uuid
language sql stable security definer set search_path = '' as $$
  select file_id from private.sent_stickers where content_type = p_type and content_id = p_id;
$$;

create function public.own_sticker_file(p_user uuid, p_id uuid) returns uuid
language sql stable security definer set search_path = '' as $$
  select file_id from private.sticker_collection where user_id = p_user and file_id = p_id;
$$;

-- As for photos: files nothing refers to, after an hour's grace for uploads.
create function public.leftover_stickers() returns setof text
language sql stable security definer set search_path = '' as $$
  select o.name from storage.objects o
   where o.bucket_id = 'stickers' and o.created_at < now() - interval '1 hour'
     and not exists (select 1 from private.sticker_files f where f.id::text = o.name)
   limit 500;
$$;

-- A picture out of every collection cannot come back into one, or into a
-- comment, so forgetting it here is final.
create function private.sweep_stickers() returns void
language plpgsql security definer set search_path = '' as $$
declare
  url text := (select function_url from private.push_config);
begin
  delete from private.sticker_files f
   where f.created_at < now() - interval '1 hour'
     and not exists (select 1 from private.sticker_collection c where c.file_id = f.id)
     and not exists (select 1 from private.sent_stickers s where s.file_id = f.id);
  if url is null or not exists (select 1 from public.leftover_stickers()) then return; end if;
  perform net.http_post(url := regexp_replace(url, '/push$', '/stickers?sweep=1'), body := '{}'::jsonb);
end $$;

do $$ begin
  if exists (select 1 from pg_extension where extname = 'pg_cron') then
    perform cron.schedule('sweep-stickers', '37 * * * *', 'select private.sweep_stickers()');
  end if;
end $$;

-- ---------------------------------------------------------------- the student's own

-- The one used last comes first.
create function public.my_stickers() returns table (id uuid, width int, height int)
language sql stable security definer set search_path = '' as $$
  select f.id, f.width, f.height
    from private.sticker_collection c join private.sticker_files f on f.id = c.file_id
   where c.user_id = auth.uid()
   order by c.used_at desc, f.id;
$$;

-- Comments that already show it keep it.
create function public.remove_sticker(p_id uuid) returns void
language sql security definer set search_path = '' as $$
  delete from private.sticker_collection where user_id = auth.uid() and file_id = p_id;
$$;

-- ---------------------------------------------------------------- sending

-- Internal. What a comment shows for the key of a pack sticker or the id of one
-- of the caller's own.
create function private.sticker_for(p_sticker text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  shown jsonb;
begin
  if p_sticker is null then return null; end if;
  if exists (select 1 from private.pack_stickers where key = p_sticker) then
    return jsonb_build_object('pack', p_sticker);
  end if;
  -- Locks the row, so removing it at the same moment waits.
  update private.sticker_collection c set used_at = clock_timestamp()
    from private.sticker_files f
   where c.user_id = auth.uid() and c.file_id::text = p_sticker and f.id = c.file_id
  returning jsonb_build_object('width', f.width, 'height', f.height) into shown;
  if shown is null then
    raise exception 'sticker not available' using errcode = 'P0411';
  end if;
  return shown;
end $$;

-- Internal: right after the comment was written.
create function private.attach_sticker(p_type public.content_type, p_id uuid, p_sticker text, p_shown jsonb)
returns void
language sql security definer set search_path = '' as $$
  insert into private.sent_stickers (content_type, content_id, file_id)
  select p_type, p_id, file_id from private.sticker_collection
   where p_shown ? 'width' and user_id = auth.uid() and file_id::text = p_sticker;
$$;

create function private.drop_sticker() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'DELETE' then
    delete from private.sent_stickers
     where content_type = tg_argv[0]::public.content_type and content_id = old.id;
    return old;
  end if;
  -- Deleted, but kept as an empty place for its replies.
  delete from private.sent_stickers
   where content_type = tg_argv[0]::public.content_type and content_id = new.id;
  new.sticker := null;
  return new;
end $$;
create trigger drop_sticker before delete on public.post_comments
  for each row when (old.sticker is not null) execute function private.drop_sticker('comment');
create trigger drop_sticker before delete on public.anonymous_comments
  for each row when (old.sticker is not null) execute function private.drop_sticker('anonymous_comment');
create trigger drop_sticker_too before update on public.post_comments
  for each row when (new.deleted_at is not null and new.sticker is not null)
  execute function private.drop_sticker('comment');
create trigger drop_sticker_too before update on public.anonymous_comments
  for each row when (new.deleted_at is not null and new.sticker is not null)
  execute function private.drop_sticker('anonymous_comment');

-- As in 20261229000009_photos.sql, plus p_sticker.
drop function public.add_comment(uuid, text, uuid, uuid[]);
create function public.add_comment(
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
  values (p_post, p_parent, me, p_body, shown) returning id into new_id;
  perform private.attach_photos('comment', new_id, p_photos);
  perform private.attach_sticker('comment', new_id, p_sticker, shown);
  return new_id;
end $$;

-- As in 20261230000017_mentions.sql, plus p_sticker.
drop function public.add_anonymous_comment(uuid, text, uuid, uuid[], uuid);
create function public.add_anonymous_comment(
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
  values (p_thread, p_parent, my_alias, p_body, shown) returning id into new_id;
  perform private.attach_photos('anonymous_comment', new_id, p_photos);
  perform private.attach_sticker('anonymous_comment', new_id, p_sticker, shown);
  if p_key is not null then
    delete from private.comment_keys where user_id = me and created_at < now() - interval '1 day';
    insert into private.comment_keys (user_id, key, comment_id) values (me, p_key, new_id);
  end if;
  return new_id;
end $$;

create or replace view public.comment_feed with (security_invoker = true) as
select c.id, c.post_id, c.parent_id, c.body, c.version, c.lang, c.created_at,
       c.author_id, case when c.deleted_at is null then a.display_name else '' end as author_name,
       c.score, private.my_vote('comment', c.id) as my_vote,
       private.photos_of('comment', c.id) as photos,
       c.edited_at is not null as edited, private.edit_seconds(c.created_at) as edit_seconds,
       c.deleted_at is not null as deleted, c.sticker
from public.post_comments c join public.profiles a on a.id = c.author_id;

create or replace view public.anonymous_comment_feed with (security_invoker = true) as
select c.id, c.thread_id, c.parent_id, c.alias_no, c.body, c.version, c.lang, c.created_at,
       c.score, private.my_vote('anonymous_comment', c.id) as my_vote,
       private.photos_of('anonymous_comment', c.id) as photos,
       c.edited_at is not null as edited, private.edit_seconds(c.created_at) as edit_seconds,
       c.deleted_at is not null as deleted, c.mentions, c.sticker
from public.anonymous_comments c;

revoke all on private.pack_stickers, private.sticker_files, private.sticker_collection,
  private.sent_stickers, private.sticker_uploads from public, anon, authenticated;
revoke all on function public.claim_sticker_upload(uuid, int, int), public.keep_sticker(uuid, uuid),
  public.sent_sticker_file(public.content_type, uuid), public.own_sticker_file(uuid, uuid),
  public.leftover_stickers(), private.sweep_stickers(), public.my_stickers(), public.remove_sticker(uuid),
  private.sticker_for(text), private.attach_sticker(public.content_type, uuid, text, jsonb),
  private.drop_sticker(), public.add_comment(uuid, text, uuid, uuid[], text),
  public.add_anonymous_comment(uuid, text, uuid, uuid[], uuid, text)
  from public, anon, authenticated, service_role;
grant execute on function public.my_stickers(), public.remove_sticker(uuid),
  public.add_comment(uuid, text, uuid, uuid[], text),
  public.add_anonymous_comment(uuid, text, uuid, uuid[], uuid, text) to authenticated;
grant execute on function public.claim_sticker_upload(uuid, int, int), public.keep_sticker(uuid, uuid),
  public.sent_sticker_file(public.content_type, uuid), public.own_sticker_file(uuid, uuid),
  public.leftover_stickers() to service_role;
