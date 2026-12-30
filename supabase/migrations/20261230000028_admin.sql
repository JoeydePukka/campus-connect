-- A private page for the people who run Campus Connect: who has registered and
-- when they signed in (issue #74). Nothing about what anyone writes.
--
-- To undo: drop the trigger record_sign_in on auth.sessions, the five public
-- functions, then the functions and tables made here in "private".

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
    'signed_in', count(*) filter (where u.last_sign_in_at > start))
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

revoke all on private.admins, private.admin_log, private.sign_ins, private.sign_ins_since
  from public, anon, authenticated, service_role;
revoke all on function private.is_admin(), private.admin_looks(text), private.record_sign_in(),
  public.am_admin(), public.admin_overview(int), public.admin_users(text, text, boolean, int),
  public.admin_sign_ins(int) from public, anon, authenticated, service_role;
grant execute on function public.am_admin(), public.admin_overview(int),
  public.admin_users(text, text, boolean, int), public.admin_sign_ins(int) to authenticated;
