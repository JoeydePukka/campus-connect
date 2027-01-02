-- A private page for the people who run Campus Connect: who has registered and
-- when they signed in (issue #74). Nothing about what anyone writes.
--
-- To undo: drop the trigger record_sign_in on auth.sessions and the triggers
-- keep_admins_apart, restore the policy read on profiles from 0001 and
-- private.username_allowed from 0019, then drop the six public functions and the
-- functions and tables made here in "private".

-- ---------------------------------------------------------------- admins
-- No client role can read or write this, and no function adds anyone. The first
-- admin is added by hand: see docs/SECURITY_AND_PRIVACY.md.
create table private.admins (
  user_id uuid primary key references public.profiles (id) on delete cascade,
  added_at timestamptz not null default now()
);
alter table private.admins enable row level security;

create table private.admin_log (
  id bigint generated always as identity primary key,
  admin_id uuid references public.profiles (id) on delete set null,
  looked_at text not null,
  at timestamptz not null default now()
);
alter table private.admin_log enable row level security;

create function private.is_admin() returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from private.admins a join public.profiles p on p.id = a.user_id
                  where a.user_id = auth.uid() and p.suspended_at is null);
$$;

-- Every function below starts with this: refuses others, and keeps a record.
create function private.admin_looks(p_what text) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if not private.is_admin() then raise exception 'not allowed' using errcode = '42501'; end if;
  insert into private.admin_log (admin_id, looked_at) values (auth.uid(), p_what);
end $$;

-- ------------------------------------------------------- unseen by students
-- An admin account is only for the admin page. Nobody else can find it, so it
-- also cannot do what would put it in front of someone: their screens would be
-- missing a name.
create function private.is_hidden(p_user uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from private.admins where user_id = p_user);
$$;

alter policy read on public.profiles
  using (campus_id = (select private.my_campus())
         and (id = (select auth.uid()) or not private.is_hidden(id)));

create function private.keep_admins_apart() returns trigger
language plpgsql security definer set search_path = '' as $$
declare r jsonb := to_jsonb(new);
begin
  if exists (select 1 from private.admins where user_id in (
       (r ->> 'author_id')::uuid, (r ->> 'user_id')::uuid,
       (r ->> 'requester_id')::uuid, (r ->> 'recipient_id')::uuid)) then
    raise exception 'not for admin accounts' using errcode = '42501';
  end if;
  return new;
end $$;
do $$ declare t text; begin
  foreach t in array array['posts', 'post_comments', 'post_likes', 'friend_requests', 'conversations'] loop
    execute format('create trigger keep_admins_apart before insert on public.%I
      for each row execute function private.keep_admins_apart()', t);
  end loop;
end $$;

-- So an account that students already know cannot vanish by becoming one.
create function private.only_new_admins() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if exists (select 1 from public.posts where author_id = new.user_id)
     or exists (select 1 from public.post_comments where author_id = new.user_id)
     or exists (select 1 from public.post_likes where user_id = new.user_id)
     or exists (select 1 from public.friend_requests where new.user_id in (requester_id, recipient_id))
     or exists (select 1 from public.conversations where new.user_id in (requester_id, recipient_id)) then
    raise exception 'this account is known to students; use a new one' using errcode = '22023';
  end if;
  return new;
end $$;
create trigger only_new_admins before insert on private.admins
  for each row execute function private.only_new_admins();

-- As before, and now nothing containing "campusconnect" either: @campusconnect
-- is the account that speaks for the app, and was given by hand.
create or replace function private.username_allowed(p text) returns boolean
language sql immutable set search_path = '' as $$
  select p ~ '^[a-z][a-z0-9_]{2,19}$'
     -- Would look like an alias in anonymous discussions.
     and p !~ '^usx_*[0-9]*_*$'
     -- Would look official.
     and p !~ 'campus_*connect'
     and p !~ '^(admin|administrator|mod|moderator|support|staff|official|system|help|anonymous|deleted|shaoxing_*university)[0-9_]*$';
$$;

-- -------------------------------------------------------------- live users
-- Who has the app open, for two numbers on the admin page. A row lasts 15
-- minutes at most in any count, and the next signal from anyone deletes it. No
-- role can read it, admins included.
create table private.presence (
  user_id uuid primary key references public.profiles (id) on delete cascade,
  at timestamptz not null
);
alter table private.presence enable row level security;

create function public.still_here() returns void
language plpgsql security definer set search_path = '' as $$
begin
  if not private.is_active() or private.is_hidden(auth.uid()) then return; end if;
  -- Never waits for someone else's signal.
  delete from private.presence where user_id in (
    select p.user_id from private.presence p
     where p.at < now() - interval '15 minutes' for update skip locked);
  insert into private.presence as p (user_id, at) values (auth.uid(), now())
  on conflict (user_id) do update set at = excluded.at;
end $$;

-- -------------------------------------------------------------- sign-ins
-- Supabase keeps a session only while it lasts, and its own log is empty here.
-- Account and time, nothing else: no address, device or method.
create table private.sign_ins (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  at timestamptz not null default now(),
  -- Copied from sessions that were still open when this was installed. Those
  -- that had ended are missing.
  earlier boolean not null default false
);
create index on private.sign_ins (at desc, id desc);
create index on private.sign_ins (user_id);
alter table private.sign_ins enable row level security;

create table private.sign_ins_since (since timestamptz not null default now());
alter table private.sign_ins_since enable row level security;
insert into private.sign_ins_since default values;

insert into private.sign_ins (user_id, at, earlier)
select s.user_id, s.created_at, true from auth.sessions s join auth.users u on u.id = s.user_id
 where s.created_at > now() - interval '90 days' order by s.created_at;

create function private.record_sign_in() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  insert into private.sign_ins (user_id) values (new.user_id);
  delete from private.sign_ins where at < now() - interval '90 days';
  return new;
exception when others then
  -- A gap in the list is better than a student who cannot sign in.
  raise warning 'sign-in not recorded: %', sqlstate;
  return new;
end $$;
create trigger record_sign_in after insert on auth.sessions
  for each row execute function private.record_sign_in();

-- ------------------------------------------------------------- the pages
-- Times are given to the hour. Exact ones, next to those of anonymous posts,
-- could show who wrote them.

-- Whether to offer the page. Not what protects it.
create function public.am_admin() returns boolean
language sql stable security definer set search_path = '' as $$ select private.is_admin(); $$;

create function public.admin_overview(p_days int default 7) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  start timestamptz := now() - make_interval(days => least(greatest(coalesce(p_days, 7), 1), 90));
begin
  perform private.admin_looks('overview');
  return (select jsonb_build_object(
    'users', count(*),
    'new_users', count(*) filter (where u.created_at > start),
    'signed_in', count(*) filter (where u.last_sign_in_at > start),
    'online', (select count(*) from private.presence where at > now() - interval '2 minutes'),
    'active', (select count(*) from private.presence where at > now() - interval '15 minutes'))
    from auth.users u join public.profiles p on p.id = u.id);
end $$;

create function public.admin_users(p_search text default '', p_sort text default 'created',
  p_descending boolean default true, p_offset int default 0)
returns table (email text, username text, created_at timestamptz, last_sign_in_at timestamptz, total bigint)
language plpgsql security definer set search_path = '' as $$
declare
  -- "@ana" finds the username "ana".
  wanted text := lower(btrim(left(coalesce(p_search, ''), 100)));
begin
  perform private.admin_looks('users');
  if p_sort not in ('created', 'signed_in', 'email', 'username') then
    raise exception 'unknown order' using errcode = '22023';
  end if;
  return query
  select f.email, f.username, date_trunc('hour', f.created), date_trunc('hour', f.signed_in), count(*) over ()
    from (select u.id, u.email::text email, p.username::text username, u.created_at created, u.last_sign_in_at signed_in
            from auth.users u join public.profiles p on p.id = u.id
           where wanted = '' or strpos(lower(u.email), wanted) > 0
              or (ltrim(wanted, '@') <> '' and strpos(p.username, ltrim(wanted, '@')) > 0)) f
   order by
     case when p_descending then case p_sort when 'created' then f.created when 'signed_in' then f.signed_in end end desc nulls last,
     case when not p_descending then case p_sort when 'created' then f.created when 'signed_in' then f.signed_in end end asc nulls last,
     case when p_descending then case p_sort when 'email' then lower(f.email) when 'username' then f.username end end desc nulls last,
     case when not p_descending then case p_sort when 'email' then lower(f.email) when 'username' then f.username end end asc nulls last,
     f.id
   limit 50 offset least(greatest(coalesce(p_offset, 0), 0), 100000);
end $$;

create function public.admin_sign_ins(p_offset int default 0)
returns table (email text, username text, at timestamptz, earlier boolean, total bigint, recorded_since timestamptz)
language plpgsql security definer set search_path = '' as $$
begin
  perform private.admin_looks('sign-ins');
  return query
  select u.email::text, p.username::text, date_trunc('hour', s.at), s.earlier, count(*) over (),
         (select date_trunc('hour', min(i.since)) from private.sign_ins_since i)
    from private.sign_ins s join auth.users u on u.id = s.user_id join public.profiles p on p.id = u.id
   where s.at > now() - interval '90 days'
   order by s.at desc, s.id desc
   limit 50 offset least(greatest(coalesce(p_offset, 0), 0), 100000);
end $$;

revoke all on private.admins, private.admin_log, private.sign_ins, private.sign_ins_since, private.presence
  from public, anon, authenticated, service_role;
revoke all on function private.is_admin(), private.admin_looks(text), private.record_sign_in(),
  private.is_hidden(uuid), private.keep_admins_apart(), private.only_new_admins(),
  public.still_here(), public.am_admin(), public.admin_overview(int), public.admin_users(text, text, boolean, int),
  public.admin_sign_ins(int) from public, anon, authenticated, service_role;
-- Used by the policy on profiles, as the reader. Not reachable from the app.
grant execute on function private.is_hidden(uuid) to authenticated;
grant execute on function public.still_here(), public.am_admin(), public.admin_overview(int),
  public.admin_users(text, text, boolean, int), public.admin_sign_ins(int) to authenticated;
