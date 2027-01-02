-- Groups: one membership, two places to write, Official and Anonymous (issue #88).
--
-- All tables are in "private". The app reads and writes only through the
-- functions at the end, which decide who may do what. What they return for the
-- anonymous side is the alias of the day it was written and nothing that points
-- to an account.
--
-- To undo: drop the trigger group_reports on public.reports, the public
-- functions made here, and the tables and functions made here in "private".

-- Used only inside functions, because a new value cannot be used before commit.
alter type public.content_type add value if not exists 'group_post';
alter type public.content_type add value if not exists 'group_comment';

-- ---------------------------------------------------------------- tables

create table private.groups (
  id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campuses (id),
  name text not null check (char_length(btrim(name)) between 3 and 60 and name !~ '[[:cntrl:]]'),
  description text not null default '' check (char_length(description) <= 500),
  -- Only members and invited students can find out that a restricted group exists.
  restricted boolean not null,
  created_by uuid references public.profiles (id) on delete set null,
  created_at timestamptz not null default now(),
  -- Set instead of deleting while something in it is reported.
  deleted_at timestamptz
);
create index on private.groups (campus_id, created_at desc);
create index on private.groups (created_by);

-- Who may create invitation-only groups, because such a group can pass for a real
-- class. Given by hand by whoever runs the platform (docs/SECURITY_AND_PRIVACY.md):
-- no function adds anyone, and no role in a group counts here.
create table private.restricted_group_creators (
  user_id uuid primary key references public.profiles (id) on delete cascade,
  granted_at timestamptz not null default now()
);

create table private.group_members (
  group_id uuid not null references private.groups (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  role text not null default 'member' check (role in ('owner', 'admin', 'moderator', 'member')),
  joined_at timestamptz not null default now(),
  primary key (group_id, user_id)
);
create index on private.group_members (user_id);
create unique index one_owner on private.group_members (group_id) where role = 'owner';

create table private.group_invitations (
  group_id uuid not null references private.groups (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  invited_by uuid references public.profiles (id) on delete set null,
  created_at timestamptz not null default now(),
  declined_at timestamptz,
  -- The two have blocked each other. Nobody is told.
  withheld boolean not null default false,
  primary key (group_id, user_id)
);
create index on private.group_invitations (user_id);
create index on private.group_invitations (invited_by, created_at);

-- Removed by an administrator: cannot walk back into an open group.
create table private.group_removed (
  group_id uuid not null references private.groups (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  primary key (group_id, user_id)
);
create index on private.group_removed (user_id);

-- The one link between an account and what it wrote anonymously in a group. Never
-- leaves the database. When the account is deleted the link goes and the writing
-- stays, so that nobody can match the two by what disappears together.
create table private.group_personas (
  id uuid primary key default gen_random_uuid(),
  group_id uuid not null references private.groups (id) on delete cascade,
  user_id uuid references public.profiles (id) on delete set null,
  unique (group_id, user_id),
  unique (id, group_id)
);
create index on private.group_personas (user_id);

-- Aliases of today and yesterday. Yesterday's are kept only so that nobody gets
-- one that someone had the day before, even if nothing written under it is left.
create table private.group_aliases (
  group_id uuid not null,
  day date not null,
  persona_id uuid not null,
  alias text not null,
  primary key (group_id, day, persona_id),
  unique (group_id, day, alias),
  foreign key (persona_id, group_id) references private.group_personas (id, group_id) on delete cascade
);
create index on private.group_aliases (persona_id, group_id);

create table private.group_posts (
  id uuid primary key default gen_random_uuid(),
  group_id uuid not null references private.groups (id) on delete cascade,
  -- Exactly one of the two. An anonymous row does not name an account.
  author_id uuid references public.profiles (id) on delete cascade,
  persona_id uuid,
  -- The author's name on the day of writing. It stays, so that an old entry does
  -- not show which name belongs to the same person today.
  alias text,
  body text not null check (char_length(body) <= 2000),
  created_at timestamptz not null default now(),
  -- Hidden by someone who looks after the group, kept while it is reported.
  removed_at timestamptz,
  unique (id, group_id),
  foreign key (persona_id, group_id) references private.group_personas (id, group_id),
  check (num_nonnulls(author_id, persona_id) = 1),
  check ((persona_id is null) = (alias is null))
);
create index on private.group_posts (group_id, (persona_id is not null), created_at desc, id desc);
create index on private.group_posts (author_id, created_at);
create index on private.group_posts (persona_id, created_at);
create index on private.group_posts (group_id, alias) where alias is not null;

create table private.group_comments (
  id uuid primary key default gen_random_uuid(),
  post_id uuid not null,
  group_id uuid not null,
  parent_id uuid,
  author_id uuid references public.profiles (id) on delete cascade,
  persona_id uuid,
  alias text,
  body text not null check (char_length(body) <= 2000),
  created_at timestamptz not null default now(),
  removed_at timestamptz,
  unique (id, post_id),
  foreign key (post_id, group_id) references private.group_posts (id, group_id) on delete cascade,
  foreign key (parent_id, post_id) references private.group_comments (id, post_id) on delete cascade,
  foreign key (persona_id, group_id) references private.group_personas (id, group_id),
  check (num_nonnulls(author_id, persona_id) = 1),
  check ((persona_id is null) = (alias is null))
);
create index on private.group_comments (post_id, created_at, id);
create index on private.group_comments (parent_id, post_id);
create index on private.group_comments (author_id, created_at);
create index on private.group_comments (persona_id, created_at);
create index on private.group_comments (group_id, alias) where alias is not null;

-- What people who look after a group did. Names the account that acted, and for
-- something anonymous only the item.
create table private.group_log (
  id bigint generated always as identity primary key,
  group_id uuid not null,
  actor_id uuid references public.profiles (id) on delete set null,
  action text not null,
  target uuid,
  at timestamptz not null default now()
);

do $$ declare t text; begin
  foreach t in array array['groups', 'restricted_group_creators', 'group_members', 'group_invitations', 'group_removed',
    'group_personas', 'group_aliases', 'group_posts', 'group_comments', 'group_log'] loop
    execute format('alter table private.%I enable row level security', t);
    execute format('revoke all on private.%I from public, anon, authenticated, service_role', t);
  end loop;
end $$;

-- ---------------------------------------------------------------- days and aliases

-- The day changes at midnight in China, wherever the student or the server is.
create function private.campus_day(p_at timestamptz) returns date
language sql immutable set search_path = '' as $$
  select (p_at at time zone 'Asia/Shanghai')::date;
$$;
create function private.campus_today() returns date
language sql stable set search_path = '' as $$ select private.campus_day(now()); $$;

-- A bird or animal and four digits: 480,000 names, drawn by chance. Nothing goes
-- into it, so nothing can be worked out from it.
create function private.random_alias() returns text
language plpgsql volatile set search_path = '' as $$
declare
  words constant text[] := array['Falcon','Otter','Panda','Heron','Lynx','Koala','Robin','Tiger',
    'Gecko','Crane','Bison','Raven','Dolphin','Finch','Jaguar','Badger','Swan','Wolf','Turtle','Kiwi',
    'Puffin','Camel','Owl','Zebra','Magpie','Seal','Fox','Parrot','Moose','Gazelle','Beaver','Eagle',
    'Lemur','Orca','Hare','Toucan','Llama','Sparrow','Leopard','Hedgehog','Pelican','Ibex','Marten',
    'Swift','Walrus','Tapir','Stork','Cheetah','Osprey','Giraffe','Mole','Penguin','Ferret','Gull'];
  -- The first 60 bits of a random uuid except its fixed version digit.
  hex text := replace(gen_random_uuid()::text, '-', '');
begin
  return words[1 + (('x' || substr(hex, 1, 8))::bit(32)::bigint % cardinality(words))]
    || ' ' || (1000 + ('x' || substr(hex, 17 + 4, 8))::bit(32)::bigint % 9000);
end $$;

-- ---------------------------------------------------------------- who may do what

-- The caller's role, or null. Everything below goes through this.
create function private.group_role(p_group uuid) returns text
language sql stable security definer set search_path = '' as $$
  select m.role from private.group_members m join private.groups g on g.id = m.group_id
   where m.group_id = p_group and m.user_id = auth.uid() and g.deleted_at is null
     and g.campus_id = private.my_campus() and private.is_active();
$$;

-- The same refusal for a group that does not exist and one that is not for you.
create function private.require_member(p_group uuid, p_roles text[] default null) returns uuid
language plpgsql stable security definer set search_path = '' as $$
declare
  mine text := private.group_role(p_group);
begin
  if mine is null or (p_roles is not null and mine <> all (p_roles)) then
    raise exception 'not allowed' using errcode = '42501';
  end if;
  return auth.uid();
end $$;

-- A group is never without an owner: the next in rank follows, then the longest
-- member. Also when the owner's account is deleted.
create function private.keep_group_owned() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  perform 1 from private.groups where id = old.group_id for update;
  if not found then return null; end if;
  if not exists (select 1 from private.group_members where group_id = old.group_id) then
    perform private.close_group(old.group_id);
  elsif not exists (select 1 from private.group_members where group_id = old.group_id and role = 'owner') then
    update private.group_members set role = 'owner'
     where group_id = old.group_id and user_id = (
       select user_id from private.group_members where group_id = old.group_id
        order by array_position(array['admin', 'moderator', 'member'], role), joined_at, user_id limit 1);
  end if;
  return null;
end $$;

create function private.group_has_open_report(p_group uuid) returns boolean
language plpgsql stable security definer set search_path = '' as $$
begin
  return exists (select 1 from public.reports r join private.group_posts p on p.id = r.content_id
                  where r.resolved_at is null and r.content_type::text = 'group_post' and p.group_id = p_group)
      or exists (select 1 from public.reports r join private.group_comments c on c.id = r.content_id
                  where r.resolved_at is null and r.content_type::text = 'group_comment' and c.group_id = p_group);
end $$;

-- For good, unless something in it is still being looked at.
create function private.close_group(p_group uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if private.group_has_open_report(p_group) then
    update private.groups set deleted_at = now() where id = p_group and deleted_at is null;
  else
    delete from private.groups where id = p_group;
  end if;
end $$;

create trigger keep_group_owned after delete on private.group_members
  for each row execute function private.keep_group_owned();

-- At most so many a minute, over all groups and both sides together.
create function private.limit_group_writes(p_user uuid, p_comments boolean) returns void
language plpgsql security definer set search_path = '' as $$
declare
  recent int;
  since timestamptz := now() - interval '1 minute';
begin
  perform pg_advisory_xact_lock(hashtextextended(p_user::text, 32));
  if p_comments then
    select (select count(*) from private.group_comments where author_id = p_user and created_at > since)
         + (select count(*) from private.group_comments c join private.group_personas p on p.id = c.persona_id
             where p.user_id = p_user and c.created_at > since) into recent;
  else
    select (select count(*) from private.group_posts where author_id = p_user and created_at > since)
         + (select count(*) from private.group_posts c join private.group_personas p on p.id = c.persona_id
             where p.user_id = p_user and c.created_at > since) into recent;
  end if;
  if recent >= (case when p_comments then 15 else 5 end) then
    raise exception 'rate_limited' using errcode = 'P0429';
  end if;
end $$;

-- The caller's name in a group today, drawn at the first anonymous words of the
-- day. Never one that somebody had yesterday or that an entry in the group shows.
create function private.my_alias(p_group uuid, p_user uuid) returns private.group_aliases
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
    on conflict do nothing;
    -- Also finds the name that another tab of the same student has just taken.
    select * into found_row from private.group_aliases
     where group_id = p_group and day = today and persona_id = persona;
    if found then return found_row; end if;
  end loop;
  raise exception 'no name left';
end $$;

-- ---------------------------------------------------------------- groups

create function public.my_groups()
returns table (id uuid, name text, description text, restricted boolean, role text, members bigint)
language sql stable security definer set search_path = '' as $$
  select g.id, g.name, g.description, g.restricted, m.role,
         (select count(*) from private.group_members c where c.group_id = g.id)
    from private.group_members m join private.groups g on g.id = m.group_id
   where m.user_id = auth.uid() and g.deleted_at is null and private.is_active()
   order by lower(g.name), g.id;
$$;

-- Open groups only. Restricted ones are never mentioned here.
create function public.discover_groups(p_search text default '')
returns table (id uuid, name text, description text, members bigint)
language sql stable security definer set search_path = '' as $$
  select g.id, g.name, g.description, (select count(*) from private.group_members c where c.group_id = g.id) as members
    from private.groups g
   where not g.restricted and g.deleted_at is null and g.campus_id = private.my_campus() and private.is_active()
     and strpos(lower(g.name || ' ' || g.description), lower(btrim(left(coalesce(p_search, ''), 60)))) > 0
     and not exists (select 1 from private.group_members m where m.group_id = g.id and m.user_id = auth.uid())
     and not exists (select 1 from private.group_removed r where r.group_id = g.id and r.user_id = auth.uid())
   order by members desc, lower(g.name), g.id limit 50;
$$;

create function public.my_group_invitations()
returns table (id uuid, name text, description text, restricted boolean, members bigint, invited_by text)
language sql stable security definer set search_path = '' as $$
  select g.id, g.name, g.description, g.restricted,
         (select count(*) from private.group_members c where c.group_id = g.id), p.username::text
    from private.group_invitations i join private.groups g on g.id = i.group_id
    left join public.profiles p on p.id = i.invited_by
   where i.user_id = auth.uid() and i.declined_at is null and not i.withheld
     and g.deleted_at is null and private.is_active()
   order by i.created_at desc;
$$;

-- No row for anyone who may not know that the group exists.
create function public.group_details(p_group uuid)
returns table (id uuid, name text, description text, restricted boolean, role text, members bigint, invited boolean)
language sql stable security definer set search_path = '' as $$
  select g.id, g.name, g.description, g.restricted, private.group_role(g.id),
         (select count(*) from private.group_members c where c.group_id = g.id), v.invited
    from private.groups g
    cross join lateral (select exists (select 1 from private.group_invitations i
      where i.group_id = g.id and i.user_id = auth.uid() and i.declined_at is null and not i.withheld) as invited) v
   where g.id = p_group and g.deleted_at is null and g.campus_id = private.my_campus() and private.is_active()
     and (not g.restricted or v.invited or private.group_role(g.id) is not null);
$$;

create function private.may_create_restricted(p_user uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from private.restricted_group_creators where user_id = p_user);
$$;
-- Whether to offer it. What protects it is in create_group.
create function public.may_create_restricted_group() returns boolean
language sql stable security definer set search_path = '' as $$
  select private.may_create_restricted(auth.uid());
$$;

create function public.create_group(p_name text, p_description text, p_restricted boolean) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.require_active();
  made uuid;
begin
  if private.is_hidden(me) or p_restricted is null
     or (p_restricted and not private.may_create_restricted(me)) then
    raise exception 'not allowed' using errcode = '42501';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(me::text, 32));
  if (select count(*) from private.groups where created_by = me and created_at > now() - interval '1 day') >= 5 then
    raise exception 'rate_limited' using errcode = 'P0429';
  end if;
  insert into private.groups (campus_id, name, description, restricted, created_by)
  values (private.my_campus(), btrim(p_name), btrim(coalesce(p_description, '')), p_restricted, me)
  returning id into made;
  insert into private.group_members (group_id, user_id, role) values (made, me, 'owner');
  return made;
end $$;

create function public.edit_group(p_group uuid, p_name text, p_description text) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform private.require_member(p_group, array['owner', 'admin']);
  update private.groups set name = btrim(p_name), description = btrim(coalesce(p_description, '')) where id = p_group;
end $$;

create function public.delete_group(p_group uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform private.require_member(p_group, array['owner']);
  perform 1 from private.groups where id = p_group for update;
  perform private.close_group(p_group);
end $$;

-- Opening the address of a restricted group is not enough: the invitation has to
-- be in the name of the account that asks.
create function public.join_group(p_group uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.require_active();
  g private.groups;
  asked boolean;
begin
  select * into g from private.groups
   where id = p_group and deleted_at is null and campus_id = private.my_campus() for update;
  select exists (select 1 from private.group_invitations
    where group_id = p_group and user_id = me and declined_at is null and not withheld) into asked;
  if g.id is null or private.is_hidden(me) or (not asked and (g.restricted
     or exists (select 1 from private.group_removed where group_id = p_group and user_id = me))) then
    raise exception 'not allowed' using errcode = '42501';
  end if;
  insert into private.group_members (group_id, user_id) values (p_group, me) on conflict do nothing;
  delete from private.group_invitations where group_id = p_group and user_id = me;
  delete from private.group_removed where group_id = p_group and user_id = me;
end $$;

create function public.decline_group_invitation(p_group uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  update private.group_invitations set declined_at = now()
   where group_id = p_group and user_id = private.require_active() and declined_at is null;
end $$;

create function public.leave_group(p_group uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.require_member(p_group);
begin
  delete from private.group_members where group_id = p_group and user_id = me;
end $$;

-- ---------------------------------------------------------------- members

create function public.group_members(p_group uuid)
returns table (user_id uuid, name text, username text, avatar text, role text)
language plpgsql stable security definer set search_path = '' as $$
begin
  perform private.require_member(p_group);
  return query
  select p.id, p.display_name, p.username::text, p.avatar::text, m.role
    from private.group_members m join public.profiles p on p.id = m.user_id
   where m.group_id = p_group
   order by array_position(array['owner', 'admin', 'moderator', 'member'], m.role), lower(p.display_name), p.id;
end $$;

-- For those who invite. A declined invitation looks the same as a waiting one.
create function public.group_invited(p_group uuid) returns table (name text, username text)
language plpgsql stable security definer set search_path = '' as $$
begin
  perform private.require_member(p_group, array['owner', 'admin']);
  return query
  select p.display_name, p.username::text from private.group_invitations i
    join public.profiles p on p.id = i.user_id
   where i.group_id = p_group order by lower(p.display_name), p.id;
end $$;

-- By username, many at once. Says for each: invited, member or unknown.
create function public.invite_to_group(p_group uuid, p_usernames text[])
returns table (username text, result text)
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.require_member(p_group, array['owner', 'admin']);
  wanted text;
  them uuid;
begin
  if cardinality(p_usernames) > 100 then raise exception 'too many' using errcode = '22023'; end if;
  perform 1 from private.groups where id = p_group for update;
  perform pg_advisory_xact_lock(hashtextextended(me::text, 32));
  if (select count(*) from private.group_invitations
       where invited_by = me and created_at > now() - interval '1 day') + cardinality(p_usernames) > 300 then
    raise exception 'rate_limited' using errcode = 'P0429';
  end if;
  for wanted in select distinct lower(ltrim(btrim(u), '@')) from unnest(p_usernames) u where btrim(u) <> '' loop
    username := left(wanted, 40);
    select p.id into them from public.profiles p
     where p.username = wanted and p.campus_id = private.my_campus()
       and p.suspended_at is null and not private.is_hidden(p.id);
    if them is null then
      result := 'unknown';
    elsif exists (select 1 from private.group_members m where m.group_id = p_group and m.user_id = them) then
      result := 'member';
    else
      -- Someone who said no is left alone for a week, without the group knowing.
      insert into private.group_invitations as i (group_id, user_id, invited_by, withheld)
      values (p_group, them, me, private.is_blocked(them))
      on conflict (group_id, user_id) do update
        set invited_by = me, created_at = now(), declined_at = null, withheld = excluded.withheld
        where i.withheld or i.declined_at < now() - interval '7 days';
      result := 'invited';
    end if;
    return next;
  end loop;
end $$;

create function public.withdraw_group_invitation(p_group uuid, p_username text) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform private.require_member(p_group, array['owner', 'admin']);
  delete from private.group_invitations i using public.profiles p
   where i.group_id = p_group and p.id = i.user_id and p.username = p_username;
end $$;

-- An owner can remove anyone else, an admin only moderators and members. What the
-- person wrote anonymously stays, so that its disappearance tells nothing.
create function public.remove_group_member(p_group uuid, p_user uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.require_member(p_group, array['owner', 'admin']);
  theirs text;
begin
  perform 1 from private.groups where id = p_group for update;
  select role into theirs from private.group_members where group_id = p_group and user_id = p_user;
  if theirs is null or p_user = me or theirs = 'owner'
     or (theirs = 'admin' and private.group_role(p_group) is distinct from 'owner') then
    raise exception 'not allowed' using errcode = '42501';
  end if;
  insert into private.group_removed (group_id, user_id) values (p_group, p_user) on conflict do nothing;
  delete from private.group_members where group_id = p_group and user_id = p_user;
  insert into private.group_log (group_id, actor_id, action, target) values (p_group, me, 'remove_member', p_user);
end $$;

-- Only the owner. Making someone else the owner makes the caller an admin.
create function public.set_group_role(p_group uuid, p_user uuid, p_role text) returns void
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.require_member(p_group, array['owner']);
begin
  perform 1 from private.groups where id = p_group for update;
  if p_user = me or p_role is null or p_role not in ('owner', 'admin', 'moderator', 'member')
     or private.group_role(p_group) is distinct from 'owner'
     or not exists (select 1 from private.group_members where group_id = p_group and user_id = p_user) then
    raise exception 'not allowed' using errcode = '42501';
  end if;
  if p_role = 'owner' then
    update private.group_members set role = 'admin' where group_id = p_group and user_id = me;
  end if;
  update private.group_members set role = p_role where group_id = p_group and user_id = p_user;
  insert into private.group_log (group_id, actor_id, action, target) values (p_group, me, 'role_' || p_role, p_user);
end $$;

-- ---------------------------------------------------------------- writing

create function public.add_group_post(p_group uuid, p_anonymous boolean, p_body text) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.require_member(p_group);
  hidden private.group_aliases;
  made uuid;
begin
  if btrim(coalesce(p_body, '')) = '' or p_anonymous is null then
    raise exception 'empty' using errcode = '22023';
  end if;
  perform private.limit_group_writes(me, false);
  if p_anonymous then hidden := private.my_alias(p_group, me); end if;
  insert into private.group_posts (group_id, author_id, persona_id, alias, body)
  values (p_group, case when not p_anonymous then me end, hidden.persona_id, hidden.alias, p_body)
  returning id into made;
  return made;
end $$;

-- On the side the post is on. There is no way to answer on the other one.
create function public.add_group_comment(p_post uuid, p_body text, p_parent uuid default null) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  me uuid;
  p private.group_posts;
  hidden private.group_aliases;
  made uuid;
begin
  select * into p from private.group_posts where id = p_post and removed_at is null for key share;
  me := private.require_member(p.group_id);
  if btrim(coalesce(p_body, '')) = '' then raise exception 'empty' using errcode = '22023'; end if;
  -- As in the feed: no answering someone you have blocked, or who blocked you.
  if p.author_id is not null and private.is_blocked(p.author_id) then
    raise exception 'not allowed' using errcode = '42501';
  end if;
  if p_parent is not null and not exists (select 1 from private.group_comments
       where id = p_parent and post_id = p_post and removed_at is null) then
    raise exception 'content is gone' using errcode = '23503';
  end if;
  perform private.limit_group_writes(me, true);
  if p.persona_id is not null then hidden := private.my_alias(p.group_id, me); end if;
  insert into private.group_comments (post_id, group_id, parent_id, author_id, persona_id, alias, body)
  values (p_post, p.group_id, p_parent, case when p.persona_id is null then me end,
          hidden.persona_id, hidden.alias, p_body)
  returning id into made;
  return made;
end $$;

-- By its author, or by someone who looks after the group. They see what it says
-- and never who wrote it.
create function public.remove_group_content(p_type text, p_id uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  grp uuid;
  who uuid;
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
  if is_post and not reported then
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
-- "alias" is the author's name on the day of writing. Times of anonymous words are
-- given to the minute.

create function private.visible_group_posts(p_group uuid, p_anonymous boolean, p_post uuid, p_before uuid)
returns table (id uuid, group_id uuid, anonymous boolean, body text, created_at timestamptz, author_id uuid,
               author_name text, author_username text, author_avatar text, alias text, mine boolean, comments bigint)
language plpgsql security definer set search_path = '' as $$
declare
  picked uuid[];
  cursor_at timestamptz;
begin
  select p.created_at into cursor_at from private.group_posts p where p.id = p_before and p.group_id = p_group;
  select array_agg(x.id) into picked from (
    select p.id from private.group_posts p
     where p.group_id = p_group and p.removed_at is null
       and (p_post is null or p.id = p_post)
       and (p_anonymous is null or (p.persona_id is not null) = p_anonymous)
       and (p.author_id is null or not private.is_blocked(p.author_id))
       and (cursor_at is null or (p.created_at, p.id) < (cursor_at, p_before))
     order by p.created_at desc, p.id desc limit 30) x;
  return query
  select p.id, p.group_id, p.persona_id is not null, p.body,
         case when p.persona_id is null then p.created_at else date_trunc('minute', p.created_at) end,
         p.author_id, a.display_name, a.username::text, a.avatar::text, p.alias,
         coalesce(p.author_id, r.user_id) is not distinct from auth.uid(),
         (select count(*) from private.group_comments c where c.post_id = p.id and c.removed_at is null)
    from private.group_posts p
    left join public.profiles a on a.id = p.author_id
    left join private.group_personas r on r.id = p.persona_id
   where p.id = any (picked) order by p.created_at desc, p.id desc;
end $$;

create function public.group_posts(p_group uuid, p_anonymous boolean, p_before uuid default null)
returns table (id uuid, group_id uuid, anonymous boolean, body text, created_at timestamptz, author_id uuid,
               author_name text, author_username text, author_avatar text, alias text, mine boolean, comments bigint)
language plpgsql security definer set search_path = '' as $$
begin
  perform private.require_member(p_group);
  if p_anonymous is null then raise exception 'which side' using errcode = '22023'; end if;
  return query select * from private.visible_group_posts(p_group, p_anonymous, null, p_before);
end $$;

create function public.group_post(p_post uuid)
returns table (id uuid, group_id uuid, anonymous boolean, body text, created_at timestamptz, author_id uuid,
               author_name text, author_username text, author_avatar text, alias text, mine boolean, comments bigint)
language plpgsql security definer set search_path = '' as $$
declare
  grp uuid := (select p.group_id from private.group_posts p where p.id = p_post);
begin
  perform private.require_member(grp);
  return query select * from private.visible_group_posts(grp, null, p_post, null);
end $$;

create function public.group_comments(p_post uuid)
returns table (id uuid, parent_id uuid, body text, created_at timestamptz, removed boolean, author_id uuid,
               author_name text, author_username text, author_avatar text, alias text, mine boolean)
language plpgsql security definer set search_path = '' as $$
declare
  post private.group_posts;
begin
  select * into post from private.group_posts p where p.id = p_post and p.removed_at is null;
  perform private.require_member(post.group_id);
  if post.author_id is not null and private.is_blocked(post.author_id) then return; end if;
  return query
  select c.id, c.parent_id, case when v.gone then '' else c.body end,
         case when c.persona_id is null then c.created_at else date_trunc('minute', c.created_at) end, v.gone,
         case when not v.gone then c.author_id end, case when not v.gone then a.display_name end,
         case when not v.gone then a.username::text end, case when not v.gone then a.avatar::text end,
         case when not v.gone then c.alias end,
         not v.gone and coalesce(c.author_id, r.user_id) is not distinct from auth.uid()
    from private.group_comments c
    cross join lateral (select c.removed_at is not null
      or (c.author_id is not null and private.is_blocked(c.author_id)) as gone) v
    left join public.profiles a on a.id = c.author_id
    left join private.group_personas r on r.id = c.persona_id
   where c.post_id = p_post order by c.created_at, c.id limit 500;
end $$;

-- The caller's own name today. Null until they write something anonymous today.
create function public.my_group_alias(p_group uuid) returns text
language plpgsql stable security definer set search_path = '' as $$
declare
  me uuid := private.require_member(p_group);
begin
  return (select a.alias from private.group_aliases a join private.group_personas p on p.id = a.persona_id
           where a.group_id = p_group and p.user_id = me and a.day = private.campus_today());
end $$;

-- ---------------------------------------------------------------- reports

-- Only what the reporter can see. Others get the same answer as for something
-- that does not exist.
create function private.group_reports() returns trigger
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
  else
    return new;
  end if;
  if grp is null or private.group_role(grp) is null then
    raise exception 'content is gone' using errcode = '23503';
  end if;
  return new;
end $$;
create trigger group_reports before insert on public.reports
  for each row execute function private.group_reports();

-- ---------------------------------------------------------------- access

do $$ declare f record; begin
  for f in select p.oid::regprocedure as sig, n.nspname = 'public' as open
    from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where (n.nspname = 'private' and p.proname in ('campus_day', 'campus_today', 'random_alias',
            'group_role', 'require_member', 'keep_group_owned', 'group_has_open_report', 'close_group',
            'limit_group_writes', 'my_alias', 'may_create_restricted', 'visible_group_posts', 'group_reports'))
      or (n.nspname = 'public' and p.proname in ('my_groups', 'discover_groups', 'my_group_invitations',
            'group_details', 'may_create_restricted_group', 'create_group', 'edit_group', 'delete_group', 'join_group', 'decline_group_invitation',
            'leave_group', 'group_members', 'group_invited', 'invite_to_group', 'withdraw_group_invitation',
            'remove_group_member', 'set_group_role', 'add_group_post', 'add_group_comment', 'remove_group_content',
            'group_posts', 'group_post', 'group_comments', 'my_group_alias'))
  loop
    execute format('revoke all on function %s from public, anon, authenticated, service_role', f.sig);
    if f.open then execute format('grant execute on function %s to authenticated', f.sig); end if;
  end loop;
end $$;
