-- Campus Connect MVP schema. See docs/DATABASE_DESIGN.md.
-- Rule of thumb: clients get nothing unless it is granted at the bottom.

create schema if not exists private;

create type public.content_type as enum
  ('post', 'comment', 'anonymous_thread', 'anonymous_comment', 'message', 'biography');

-- ---------------------------------------------------------------- people

create table public.campuses (
  id uuid primary key default gen_random_uuid(),
  code text not null unique,
  name text not null
);
insert into public.campuses (code, name) values ('USX', 'Shaoxing University');

create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  campus_id uuid not null references public.campuses (id),
  display_name text not null check (char_length(btrim(display_name)) between 1 and 40),
  body text not null default '' check (char_length(body) <= 500), -- biography
  version int not null default 1,
  lang text,
  suspended_at timestamptz,
  created_at timestamptz not null default now()
);

-- Separate from profiles so other students cannot read it.
create table public.user_settings (
  user_id uuid primary key references public.profiles (id) on delete cascade,
  preferred_language text check (preferred_language in ('en','fr','ar','zh-Hans','es','pt'))
);

create table public.blocks (
  blocker_id uuid not null references public.profiles (id) on delete cascade,
  blocked_id uuid not null references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (blocker_id, blocked_id),
  check (blocker_id <> blocked_id)
);
create index on public.blocks (blocked_id);

create function private.new_user() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  lang text := new.raw_user_meta_data ->> 'preferred_language';
begin
  insert into public.profiles (id, campus_id, display_name)
  select new.id, c.id,
         left(coalesce(nullif(btrim(new.raw_user_meta_data ->> 'display_name'), ''), 'Student'), 40)
  from public.campuses c where c.code = 'USX';
  insert into public.user_settings (user_id, preferred_language)
  values (new.id, case when lang in ('en','fr','ar','zh-Hans','es','pt') then lang end);
  return new;
end $$;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function private.new_user();

-- Helpers used by policies. In a private schema, so they are not API endpoints.
create function private.my_campus() returns uuid
language sql stable security definer set search_path = '' as $$
  select campus_id from public.profiles where id = (select auth.uid());
$$;

create function private.is_active() returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.profiles
                 where id = (select auth.uid()) and suspended_at is null);
$$;

create function private.is_blocked(other uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.blocks
    where (blocker_id = (select auth.uid()) and blocked_id = other)
       or (blocker_id = other and blocked_id = (select auth.uid())));
$$;

-- ---------------------------------------------------------------- feed

create table public.posts (
  id uuid primary key default gen_random_uuid(),
  campus_id uuid not null default private.my_campus() references public.campuses (id),
  author_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  body text not null check (char_length(btrim(body)) between 1 and 2000),
  version int not null default 1,
  lang text,
  created_at timestamptz not null default now()
);
create index on public.posts (campus_id, created_at desc);
create index on public.posts (author_id, created_at desc);

create table public.post_comments (
  id uuid primary key default gen_random_uuid(),
  post_id uuid not null references public.posts (id) on delete cascade,
  parent_id uuid,
  author_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  body text not null check (char_length(btrim(body)) between 1 and 1000),
  version int not null default 1,
  lang text,
  created_at timestamptz not null default now(),
  unique (id, post_id),
  -- A reply must belong to the same post as the comment it answers.
  foreign key (parent_id, post_id) references public.post_comments (id, post_id) on delete cascade
);
create index on public.post_comments (post_id, created_at);
create index on public.post_comments (author_id, created_at desc);

create table public.post_likes (
  post_id uuid not null references public.posts (id) on delete cascade,
  user_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  primary key (post_id, user_id)
);

-- ---------------------------------------------------------------- anonymous

-- Neither public table holds a user id. The link lives only in
-- private.anonymous_participants, which no client role can read.
create table public.anonymous_threads (
  id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campuses (id),
  body text not null check (char_length(btrim(body)) between 1 and 2000),
  version int not null default 1,
  lang text,
  created_at timestamptz not null default now()
);
create index on public.anonymous_threads (campus_id, created_at desc);

create table private.anonymous_participants (
  thread_id uuid not null references public.anonymous_threads (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  alias_no int not null check (alias_no >= 0),
  assigned_at timestamptz not null default now(),
  primary key (thread_id, user_id),
  unique (thread_id, alias_no)
);
create index on private.anonymous_participants (user_id);

create table public.anonymous_comments (
  id uuid primary key default gen_random_uuid(),
  thread_id uuid not null references public.anonymous_threads (id) on delete cascade,
  parent_id uuid,
  alias_no int not null,
  body text not null check (char_length(btrim(body)) between 1 and 1000),
  version int not null default 1,
  lang text,
  created_at timestamptz not null default now(),
  unique (id, thread_id),
  foreign key (parent_id, thread_id) references public.anonymous_comments (id, thread_id) on delete cascade
);
create index on public.anonymous_comments (thread_id, created_at);

create function public.create_anonymous_thread(p_body text) returns uuid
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
  return new_id;
end $$;

create function public.add_anonymous_comment(
  p_thread uuid, p_body text, p_parent uuid default null) returns uuid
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
  return new_id;
end $$;

-- Tells callers their own alias only.
create function public.my_anonymous_alias(p_thread uuid) returns int
language sql stable security definer set search_path = '' as $$
  select alias_no from private.anonymous_participants
  where thread_id = p_thread and user_id = auth.uid();
$$;

-- ---------------------------------------------------------------- messaging

create table public.conversations (
  id uuid primary key default gen_random_uuid(),
  requester_id uuid not null references public.profiles (id) on delete cascade,
  recipient_id uuid not null references public.profiles (id) on delete cascade,
  accepted_at timestamptz,
  created_at timestamptz not null default now(),
  check (requester_id <> recipient_id)
);
create unique index one_conversation_per_pair on public.conversations
  (least(requester_id, recipient_id), greatest(requester_id, recipient_id));
create index on public.conversations (recipient_id);

create table public.messages (
  id uuid primary key default gen_random_uuid(),
  conversation_id uuid not null references public.conversations (id) on delete cascade,
  sender_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  body text not null check (char_length(btrim(body)) between 1 and 2000),
  version int not null default 1,
  lang text,
  created_at timestamptz not null default now()
);
create index on public.messages (conversation_id, created_at);
create index on public.messages (sender_id, created_at desc);

create function public.request_conversation(p_other uuid) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  found_id uuid;
begin
  if me is null or not private.is_active() or private.is_blocked(p_other)
     or not exists (select 1 from public.profiles
                    where id = p_other and campus_id = private.my_campus()) then
    raise exception 'not allowed' using errcode = '42501';
  end if;
  insert into public.conversations (requester_id, recipient_id)
  values (me, p_other) on conflict do nothing;
  select id into found_id from public.conversations
   where least(requester_id, recipient_id) = least(me, p_other)
     and greatest(requester_id, recipient_id) = greatest(me, p_other);
  return found_id;
end $$;

create function public.accept_conversation(p_conversation uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  update public.conversations set accepted_at = coalesce(accepted_at, now())
   where id = p_conversation and recipient_id = auth.uid()
     and not private.is_blocked(requester_id);
  if not found then raise exception 'not allowed' using errcode = '42501'; end if;
end $$;

-- ---------------------------------------------------------------- safety

create table public.reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  content_type public.content_type not null,
  content_id uuid not null,
  reason text not null check (reason in ('harassment','privacy','sexual','spam','other')),
  created_at timestamptz not null default now(),
  resolved_at timestamptz,
  unique (reporter_id, content_type, content_id)
);

create table private.moderation_log (
  id bigint generated always as identity primary key,
  moderator text not null,
  action text not null,
  target text not null,
  reason text not null,
  created_at timestamptz not null default now()
);

-- Lets a moderator stop an abusive anonymous participant without being shown
-- who it is. Server role only, and always logged.
create function public.suspend_anonymous_participant(
  p_thread uuid, p_alias int, p_moderator text, p_reason text) returns void
language plpgsql security definer set search_path = '' as $$
begin
  update public.profiles set suspended_at = now()
   where id = (select user_id from private.anonymous_participants
               where thread_id = p_thread and alias_no = p_alias);
  if not found then raise exception 'participant not found'; end if;
  insert into private.moderation_log (moderator, action, target, reason)
  values (p_moderator, 'suspend_anonymous', p_thread || '#' || p_alias, p_reason);
end $$;

-- ---------------------------------------------------------------- translation

-- Reusable cache. No client role can read it: results are returned only by the
-- translate function, after it has read the original as the requesting user.
create table public.content_translations (
  content_type public.content_type not null,
  content_id uuid not null,
  content_version int not null,
  target_lang text not null,
  engine text not null,
  source_lang text not null,
  body text not null,
  created_at timestamptz not null default now(),
  primary key (content_type, content_id, content_version, target_lang, engine)
);

create table private.translation_usage (
  user_id uuid not null references public.profiles (id) on delete cascade,
  day date not null default current_date,
  requests int not null default 0,
  characters int not null default 0,
  primary key (user_id, day)
);
create index on private.translation_usage (day);

-- Runs with the caller's own permissions, so row-level security decides whether
-- there is anything to translate.
create function public.translation_source(p_type public.content_type, p_id uuid)
returns table (body text, version int, lang text)
language sql stable security invoker set search_path = '' as $$
  select body, version, lang from public.posts where p_type = 'post' and id = p_id
  union all
  select body, version, lang from public.post_comments where p_type = 'comment' and id = p_id
  union all
  select body, version, lang from public.anonymous_threads where p_type = 'anonymous_thread' and id = p_id
  union all
  select body, version, lang from public.anonymous_comments where p_type = 'anonymous_comment' and id = p_id
  union all
  select body, version, lang from public.messages where p_type = 'message' and id = p_id
  union all
  select body, version, lang from public.profiles where p_type = 'biography' and id = p_id;
$$;

-- Atomically reserves quota before an engine call. Cache hits do not use any.
create function public.claim_translation_quota(
  p_user uuid, p_characters int, p_daily_requests int, p_monthly_characters bigint)
returns boolean
language plpgsql security definer set search_path = '' as $$
declare
  used int;
begin
  perform pg_advisory_xact_lock(7201);
  if (select coalesce(sum(characters), 0) from private.translation_usage
      where day >= date_trunc('month', current_date)) + p_characters > p_monthly_characters then
    return false;
  end if;
  select requests into used from private.translation_usage
   where user_id = p_user and day = current_date;
  if coalesce(used, 0) >= p_daily_requests then return false; end if;
  insert into private.translation_usage (user_id, requests, characters)
  values (p_user, 1, p_characters)
  on conflict (user_id, day) do update
    set requests = private.translation_usage.requests + 1,
        characters = private.translation_usage.characters + excluded.characters;
  return true;
end $$;

-- Stores a result unless the original was edited or deleted meanwhile.
create function public.store_translation(
  p_type public.content_type, p_id uuid, p_version int, p_target text,
  p_engine text, p_source text, p_body text) returns boolean
language plpgsql security definer set search_path = '' as $$
declare
  tbl text := case p_type
    when 'post' then 'posts' when 'comment' then 'post_comments'
    when 'anonymous_thread' then 'anonymous_threads'
    when 'anonymous_comment' then 'anonymous_comments'
    when 'message' then 'messages' when 'biography' then 'profiles' end;
  still_there int;
begin
  -- The row lock makes a simultaneous delete wait, then clean this row up.
  execute format('update public.%I set lang = $1 where id = $2 and version = $3', tbl)
    using p_source, p_id, p_version;
  get diagnostics still_there = row_count;
  if still_there = 0 then return false; end if;
  insert into public.content_translations
    (content_type, content_id, content_version, target_lang, engine, source_lang, body)
  values (p_type, p_id, p_version, p_target, p_engine, p_source, p_body)
  on conflict do nothing;
  return true;
end $$;

-- Editing bumps the version; editing or deleting drops cached translations.
create function private.content_changed() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'UPDATE' then
    if new.body is not distinct from old.body then return new; end if;
    new.version := old.version + 1;
    new.lang := null;
  end if;
  delete from public.content_translations
   where content_type = tg_argv[0]::public.content_type and content_id = old.id;
  return case when tg_op = 'UPDATE' then new else old end;
end $$;

-- Slows down spam. Arguments: author column, maximum rows per minute.
create function private.limit_writes() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  recent int;
begin
  perform pg_advisory_xact_lock(hashtextextended(auth.uid()::text, 2));
  execute format('select count(*) from %I.%I where %I = $1 and created_at > now() - interval ''1 minute''',
                 tg_table_schema, tg_table_name, tg_argv[0])
    into recent using auth.uid();
  if recent >= tg_argv[1]::int then
    raise exception 'rate_limited' using errcode = 'P0429';
  end if;
  return new;
end $$;

do $$
declare
  t record;
begin
  for t in select * from (values
    ('posts', 'post'), ('post_comments', 'comment'),
    ('anonymous_threads', 'anonymous_thread'), ('anonymous_comments', 'anonymous_comment'),
    ('messages', 'message'), ('profiles', 'biography')) v(tbl, kind)
  loop
    execute format('create trigger content_changed before update or delete on public.%I
      for each row execute function private.content_changed(%L)', t.tbl, t.kind);
  end loop;
end $$;
create trigger limit_writes before insert on public.posts
  for each row execute function private.limit_writes('author_id', '5');
create trigger limit_writes before insert on public.post_comments
  for each row execute function private.limit_writes('author_id', '15');
create trigger limit_writes before insert on public.messages
  for each row execute function private.limit_writes('sender_id', '40');
create trigger limit_writes before insert on public.reports
  for each row execute function private.limit_writes('reporter_id', '10');

-- ---------------------------------------------------------------- views

create view public.post_feed with (security_invoker = true) as
select p.id, p.body, p.version, p.lang, p.created_at,
       p.author_id, a.display_name as author_name,
       (select count(*) from public.post_likes l where l.post_id = p.id) as like_count,
       (select count(*) from public.post_comments c where c.post_id = p.id) as comment_count,
       exists (select 1 from public.post_likes l
               where l.post_id = p.id and l.user_id = (select auth.uid())) as liked_by_me
from public.posts p join public.profiles a on a.id = p.author_id;

create view public.anonymous_feed with (security_invoker = true) as
select t.id, t.body, t.version, t.lang, t.created_at,
       (select count(*) from public.anonymous_comments c where c.thread_id = t.id) as comment_count
from public.anonymous_threads t;

-- ---------------------------------------------------------------- access rules

alter table public.campuses enable row level security;
alter table public.profiles enable row level security;
alter table public.user_settings enable row level security;
alter table public.blocks enable row level security;
alter table public.posts enable row level security;
alter table public.post_comments enable row level security;
alter table public.post_likes enable row level security;
alter table public.anonymous_threads enable row level security;
alter table public.anonymous_comments enable row level security;
alter table public.conversations enable row level security;
alter table public.messages enable row level security;
alter table public.reports enable row level security;
alter table public.content_translations enable row level security;
alter table private.anonymous_participants enable row level security;
alter table private.moderation_log enable row level security;
alter table private.translation_usage enable row level security;

create policy read on public.campuses for select to authenticated using (true);
create policy read on public.profiles for select to authenticated
  using (campus_id = (select private.my_campus()));
create policy edit_own on public.profiles for update to authenticated
  using (id = (select auth.uid()) and (select private.is_active()))
  with check (id = (select auth.uid()));
create policy own on public.user_settings for all to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy own on public.blocks for all to authenticated
  using (blocker_id = (select auth.uid())) with check (blocker_id = (select auth.uid()));

create policy read on public.posts for select to authenticated
  using (campus_id = (select private.my_campus()) and not private.is_blocked(author_id));
create policy write on public.posts for insert to authenticated
  with check (author_id = (select auth.uid()) and campus_id = (select private.my_campus())
              and (select private.is_active()));
create policy edit on public.posts for update to authenticated
  using (author_id = (select auth.uid()) and (select private.is_active()));
create policy remove on public.posts for delete to authenticated
  using (author_id = (select auth.uid()));

-- "exists (select ... from posts)" is itself filtered by the posts policy.
create policy read on public.post_comments for select to authenticated
  using (exists (select 1 from public.posts p where p.id = post_id)
         and not private.is_blocked(author_id));
create policy write on public.post_comments for insert to authenticated
  with check (author_id = (select auth.uid()) and (select private.is_active())
              and exists (select 1 from public.posts p where p.id = post_id));
create policy edit on public.post_comments for update to authenticated
  using (author_id = (select auth.uid()) and (select private.is_active()));
create policy remove on public.post_comments for delete to authenticated
  using (author_id = (select auth.uid()));

create policy read on public.post_likes for select to authenticated
  using (exists (select 1 from public.posts p where p.id = post_id));
create policy write on public.post_likes for insert to authenticated
  with check (user_id = (select auth.uid()) and (select private.is_active())
              and exists (select 1 from public.posts p where p.id = post_id));
create policy remove on public.post_likes for delete to authenticated
  using (user_id = (select auth.uid()));

-- Blocks are not applied here on purpose: an alias that vanished after blocking
-- someone would reveal who was behind it.
create policy read on public.anonymous_threads for select to authenticated
  using (campus_id = (select private.my_campus()));
create policy read on public.anonymous_comments for select to authenticated
  using (exists (select 1 from public.anonymous_threads t where t.id = thread_id));

create policy read on public.conversations for select to authenticated
  using ((select auth.uid()) in (requester_id, recipient_id));
create policy read on public.messages for select to authenticated
  using (exists (select 1 from public.conversations c where c.id = conversation_id));
create policy write on public.messages for insert to authenticated
  with check (sender_id = (select auth.uid()) and (select private.is_active())
    and exists (select 1 from public.conversations c
                where c.id = conversation_id and c.accepted_at is not null
                  and not private.is_blocked(case when c.requester_id = (select auth.uid())
                                             then c.recipient_id else c.requester_id end)));
create policy remove on public.messages for delete to authenticated
  using (sender_id = (select auth.uid()));

create policy write on public.reports for insert to authenticated
  with check (reporter_id = (select auth.uid()));

-- ---------------------------------------------------------------- grants

revoke all on all tables in schema public from anon, authenticated;
revoke all on all functions in schema public from public, anon, authenticated;
revoke all on all functions in schema private from public;
revoke all on schema private from public;

grant usage on schema private to authenticated;
grant execute on function private.my_campus(), private.is_active(), private.is_blocked(uuid)
  to authenticated;

grant select on public.campuses, public.post_feed, public.anonymous_feed,
  public.posts, public.post_comments, public.post_likes, public.anonymous_threads,
  public.anonymous_comments, public.conversations, public.messages to authenticated;
grant select (id, campus_id, display_name, body, version, lang, created_at)
  on public.profiles to authenticated;
grant update (display_name, body) on public.profiles to authenticated;
grant select, insert, update on public.user_settings to authenticated;
grant select, insert, delete on public.blocks to authenticated;
-- Column grants stop clients from setting authors, versions, languages or dates.
grant insert (body), update (body), delete on public.posts to authenticated;
grant insert (post_id, parent_id, body), update (body), delete on public.post_comments to authenticated;
grant insert (post_id), delete on public.post_likes to authenticated;
grant insert (conversation_id, body), delete on public.messages to authenticated;
grant insert (content_type, content_id, reason) on public.reports to authenticated;

grant execute on function
  public.create_anonymous_thread(text), public.add_anonymous_comment(uuid, text, uuid),
  public.my_anonymous_alias(uuid), public.request_conversation(uuid),
  public.accept_conversation(uuid), public.translation_source(public.content_type, uuid)
  to authenticated;

grant all on all tables in schema public to service_role;
grant execute on all functions in schema public to service_role;

do $$ begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    alter publication supabase_realtime add table public.messages;
  end if;
end $$;
