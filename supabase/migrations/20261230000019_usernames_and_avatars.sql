-- Permanent usernames and profile pictures.
--
-- A username is chosen once and never changes hands: nothing can update it, and
-- those of deleted accounts are retired. Neither it nor a picture appears in
-- anything anonymous.
--
-- To undo: restore private.new_user() from 0001, private.sweep_photos() from
-- 0009, post_feed from 0011 and comment_feed from 0018 (views need a drop
-- first), then drop what this file creates. Usernames are lost by that.

-- ---------------------------------------------------------------- usernames

create function private.username_allowed(p text) returns boolean
language sql immutable set search_path = '' as $$
  select p ~ '^[a-z][a-z0-9_]{2,19}$'
     -- Would look like an alias in anonymous discussions.
     and p !~ '^usx_*[0-9]*_*$'
     -- Would look official.
     and p !~ '^(admin|administrator|mod|moderator|support|staff|official|system|help|anonymous|deleted|campus_*connect|shaoxing_*university)[0-9_]*$';
$$;

-- Usernames of deleted accounts, without a link to the person.
create table private.retired_usernames (username text primary key);
alter table private.retired_usernames enable row level security;

-- Null until the student claims one: accounts from before this, and those made
-- by an older copy of the app. The app lets them do nothing else first. No name
-- is made up for them, so none can be mistaken for their choice.
alter table public.profiles
  add column username text unique
    constraint username_format check (username ~ '^[a-z][a-z0-9_]{2,19}$');

-- Column grants already keep students from changing it. This stops everyone.
create function private.keep_username() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if old.username is not null and new.username is distinct from old.username then
    raise exception 'usernames are permanent' using errcode = '42501';
  end if;
  return new;
end $$;
create trigger keep_username before update on public.profiles
  for each row execute function private.keep_username();

create function private.retire_username() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if old.username is not null then
    insert into private.retired_usernames values (old.username) on conflict do nothing;
  end if;
  return null;
end $$;
create trigger retire_username after delete on public.profiles
  for each row execute function private.retire_username();

-- Runs in the transaction that creates the account, so the account and its
-- username exist together or not at all.
create or replace function private.new_user() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  lang text := new.raw_user_meta_data ->> 'preferred_language';
  wanted text := nullif(lower(btrim(new.raw_user_meta_data ->> 'username')), '');
begin
  if wanted is not null then
    if not private.username_allowed(wanted) then
      raise exception 'username not allowed' using errcode = '22023';
    end if;
    if exists (select 1 from private.retired_usernames where username = wanted) then
      raise exception 'username taken' using errcode = '23505';
    end if;
  end if;
  insert into public.profiles (id, campus_id, display_name, username)
  select new.id, c.id,
         left(coalesce(nullif(btrim(new.raw_user_meta_data ->> 'display_name'), ''), 'Student'), 40),
         wanted
  from public.campuses c where c.code = 'USX';
  insert into public.user_settings (user_id, preferred_language)
  values (new.id, case when lang in ('en','fr','ar','zh-Hans','es','pt') then lang end);
  return new;
end $$;

create function public.choose_username(p_username text) returns text
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.require_active();
  wanted text := lower(btrim(p_username));
begin
  if wanted is null or not private.username_allowed(wanted) then
    raise exception 'username not allowed' using errcode = '22023';
  end if;
  if exists (select 1 from private.retired_usernames where username = wanted) then
    raise exception 'username taken' using errcode = '23505';
  end if;
  -- Of two requests at once, the second waits here and then finds nothing.
  update public.profiles set username = wanted where id = me and username is null;
  if not found then raise exception 'already chosen' using errcode = '42501'; end if;
  return wanted;
end $$;

-- How often availability was asked this minute, by a hash that changes every
-- minute. Rows are deleted after ten.
create table private.username_checks (
  minute timestamptz not null,
  source text not null,
  asked int not null default 1,
  primary key (minute, source)
);
alter table private.username_checks enable row level security;

-- 'available', 'taken', 'invalid' or 'busy'. Only advice: the unique constraint
-- decides. Open to visitors, who need it to sign up, so it says nothing else.
create function public.username_status(p_username text) returns text
language plpgsql security definer set search_path = '' as $$
declare
  wanted text := lower(btrim(p_username));
  now_minute timestamptz := date_trunc('minute', now());
  headers json := nullif(current_setting('request.headers', true), '')::json;
  asker text := coalesce(auth.uid()::text, headers ->> 'cf-connecting-ip',
                          split_part(headers ->> 'x-forwarded-for', ',', 1), '');
  mine int;
  everyone int;
begin
  if wanted is null or not private.username_allowed(wanted) then return 'invalid'; end if;
  delete from private.username_checks where minute < now_minute - interval '10 minutes';
  insert into private.username_checks as c (minute, source)
  values (now_minute, encode(sha256(convert_to(now_minute::text || asker, 'UTF8')), 'hex'))
  on conflict (minute, source) do update set asked = c.asked + 1
  returning asked into mine;
  select sum(asked) into everyone from private.username_checks where minute = now_minute;
  -- Generous, because a whole campus can share one address.
  if mine > 120 or everyone > 1200 then return 'busy'; end if;
  if exists (select 1 from public.profiles where username = wanted)
     or exists (select 1 from private.retired_usernames where username = wanted) then
    return 'taken';
  end if;
  return 'available';
end $$;

-- ---------------------------------------------------------------- pictures

-- Its own bucket and log, so a photo of a post can never become a profile
-- picture, nor the other way round.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('avatars', 'avatars', false, 300000, '{image/jpeg}');

-- A random id, new with every picture. The file is named after it.
alter table public.profiles add column avatar uuid unique;

create table private.avatar_uploads (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now()
);
create index on private.avatar_uploads (user_id, created_at);
alter table private.avatar_uploads enable row level security;

-- Whoever can read the profile. "exists" is filtered by the policy of profiles.
create policy "avatars follow their profile" on storage.objects for select to authenticated using (
  bucket_id = 'avatars' and exists (
    select 1 from public.profiles p
     where p.avatar = case when name ~ '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}[.]jpg$'
                           then left(name, 36)::uuid end));

create function public.claim_avatar_upload(p_user uuid, p_width int, p_height int) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  new_id uuid;
begin
  if not exists (select 1 from public.profiles where id = p_user and suspended_at is null) then
    raise exception 'not allowed' using errcode = '42501';
  end if;
  if p_width <> p_height or p_width not between 16 and 512 then
    raise exception 'not a small square' using errcode = '22023';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(p_user::text, 5));
  delete from private.avatar_uploads where user_id = p_user and created_at < now() - interval '1 day';
  if (select count(*) from private.avatar_uploads where user_id = p_user) >= 10 then
    raise exception 'rate_limited' using errcode = 'P0429';
  end if;
  if (select coalesce(sum((metadata ->> 'size')::bigint), 0) from storage.objects) > 800000000 then
    raise exception 'full' using errcode = 'P0507';
  end if;
  insert into private.avatar_uploads (user_id) values (p_user) returning id into new_id;
  return new_id;
end $$;

-- Once the file is stored. Replaces the picture; the clean-up deletes the old one.
create function public.keep_avatar(p_user uuid, p_file uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if not exists (select 1 from private.avatar_uploads where id = p_file and user_id = p_user) then
    raise exception 'not allowed' using errcode = '42501';
  end if;
  update public.profiles set avatar = p_file where id = p_user and suspended_at is null;
  if not found then raise exception 'not allowed' using errcode = '42501'; end if;
end $$;

create function public.remove_avatar() returns void
language sql security definer set search_path = '' as $$
  update public.profiles set avatar = null where id = private.require_active();
$$;

create function public.leftover_avatars() returns setof text
language sql stable security definer set search_path = '' as $$
  select o.name from storage.objects o
   where o.bucket_id = 'avatars' and o.created_at < now() - interval '1 hour'
     and not exists (select 1 from public.profiles p where p.avatar::text || '.jpg' = o.name)
   limit 500;
$$;

-- As before, and now also for profile pictures. The function clears both.
create or replace function private.sweep_photos() returns void
language plpgsql security definer set search_path = '' as $$
declare
  url text := (select function_url from private.push_config);
begin
  if url is null or not (exists (select 1 from public.leftover_photos())
                         or exists (select 1 from public.leftover_avatars())) then return; end if;
  perform net.http_post(url := regexp_replace(url, '/push$', '/photos?sweep=1'), body := '{}'::jsonb);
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
       p.edited_at is not null as edited, private.edit_seconds(p.created_at) as edit_seconds,
       a.username as author_username, a.avatar as author_avatar
from public.posts p join public.profiles a on a.id = p.author_id;

create or replace view public.comment_feed with (security_invoker = true) as
select c.id, c.post_id, c.parent_id, c.body, c.version, c.lang, c.created_at,
       c.author_id, case when c.deleted_at is null then a.display_name else '' end as author_name,
       c.score, private.my_vote('comment', c.id) as my_vote,
       private.photos_of('comment', c.id) as photos,
       c.edited_at is not null as edited, private.edit_seconds(c.created_at) as edit_seconds,
       c.deleted_at is not null as deleted, c.sticker,
       case when c.deleted_at is null then a.username end as author_username,
       case when c.deleted_at is null then a.avatar end as author_avatar
from public.post_comments c join public.profiles a on a.id = c.author_id;

-- ---------------------------------------------------------------- access

revoke all on private.retired_usernames, private.username_checks,
  private.avatar_uploads from public, anon, authenticated;
revoke all on function private.username_allowed(text),
  private.keep_username(), private.retire_username(),
  public.choose_username(text), public.username_status(text),
  public.claim_avatar_upload(uuid, int, int), public.keep_avatar(uuid, uuid), public.remove_avatar(),
  public.leftover_avatars()
  from public, anon, authenticated, service_role;
grant select (username, avatar) on public.profiles to authenticated;
grant execute on function public.username_status(text) to anon, authenticated;
grant execute on function public.choose_username(text),
  public.remove_avatar() to authenticated;
grant execute on function public.claim_avatar_upload(uuid, int, int), public.keep_avatar(uuid, uuid),
  public.leftover_avatars() to service_role;
