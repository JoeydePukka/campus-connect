-- Joining a group by QR code, as in WeChat: the code works for seven days.
--
-- A code is a random key to one group. Whoever has it can see the group's name
-- and join, so for an invitation-only group only its owner and admins can make
-- one, and it stops working when the person who made it no longer could.
--
-- To undo: drop the four public functions made here, then private.code_group,
-- private.may_share_group and private.group_codes.

create table private.group_codes (
  -- 122 random bits: cannot be guessed.
  code text primary key default replace(gen_random_uuid()::text, '-', ''),
  group_id uuid not null references private.groups (id) on delete cascade,
  created_by uuid not null references public.profiles (id) on delete cascade,
  expires_at timestamptz not null default now() + interval '7 days'
);
create index on private.group_codes (group_id, created_by);
create index on private.group_codes (created_by);

alter table private.group_codes enable row level security;
revoke all on private.group_codes from public, anon, authenticated, service_role;

-- Any member of a public group, and those who invite to an invitation-only one.
create function private.may_share_group(p_group uuid, p_user uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from private.group_members m join private.groups g on g.id = m.group_id
                  where m.group_id = p_group and m.user_id = p_user
                    and (not g.restricted or m.role in ('owner', 'admin')));
$$;

-- The group a code opens for the caller, or null. One answer for a code that is
-- wrong, old or reset, and for someone who was removed from the group.
create function private.code_group(p_code text) returns uuid
language sql stable security definer set search_path = '' as $$
  select g.id from private.group_codes c
    join private.groups g on g.id = c.group_id
    join public.profiles maker on maker.id = c.created_by
   where c.code = p_code and c.expires_at > now() and g.deleted_at is null
     and maker.suspended_at is null and private.may_share_group(g.id, c.created_by)
     and g.campus_id = private.my_campus() and private.is_active()
     and not exists (select 1 from private.group_removed r where r.group_id = g.id and r.user_id = auth.uid());
$$;

-- The caller's code for a group. The same one for a day, then a new one, so that
-- what is shown always works for at least six more days.
create function public.group_code(p_group uuid) returns table (code text, expires_at timestamptz)
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.require_member(p_group);
begin
  if not private.may_share_group(p_group, me) then
    raise exception 'not allowed' using errcode = '42501';
  end if;
  perform 1 from private.groups where id = p_group for update;
  delete from private.group_codes c where c.group_id = p_group and c.expires_at <= now();
  if not exists (select 1 from private.group_codes c where c.group_id = p_group and c.created_by = me
                    and c.expires_at > now() + interval '6 days') then
    insert into private.group_codes (group_id, created_by) values (p_group, me);
  end if;
  return query select c.code, c.expires_at from private.group_codes c
    where c.group_id = p_group and c.created_by = me order by c.expires_at desc limit 1;
end $$;

-- Every code of the group stops working, whoever made it.
create function public.reset_group_codes(p_group uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.require_member(p_group, array['owner', 'admin']);
begin
  perform 1 from private.groups where id = p_group for update;
  delete from private.group_codes where group_id = p_group;
  insert into private.group_log (group_id, actor_id, action) values (p_group, me, 'reset_codes');
end $$;

-- What someone sees before joining. No row for a code that does not work.
create function public.group_by_code(p_code text)
returns table (id uuid, name text, description text, restricted boolean, role text, members bigint)
language sql stable security definer set search_path = '' as $$
  select g.id, g.name, g.description, g.restricted, private.group_role(g.id),
         (select count(*) from private.group_members c where c.group_id = g.id)
    from private.groups g where g.id = private.code_group(p_code);
$$;

create function public.join_group_by_code(p_code text) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.require_active();
  grp uuid := private.code_group(p_code);
begin
  perform 1 from private.groups where id = grp for update;
  -- Asked again with the group locked: it may have been reset while waiting.
  grp := private.code_group(p_code);
  if grp is null or private.is_hidden(me) then
    raise exception 'not allowed' using errcode = '42501';
  end if;
  insert into private.group_members (group_id, user_id) values (grp, me) on conflict do nothing;
  delete from private.group_invitations where group_id = grp and user_id = me;
  return grp;
end $$;

do $$ declare f record; begin
  for f in select p.oid::regprocedure as sig, n.nspname = 'public' as open
    from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where (n.nspname = 'private' and p.proname in ('may_share_group', 'code_group'))
      or (n.nspname = 'public' and p.proname in ('group_code', 'reset_group_codes', 'group_by_code', 'join_group_by_code'))
  loop
    execute format('revoke all on function %s from public, anon, authenticated, service_role', f.sig);
    if f.open then execute format('grant execute on function %s to authenticated', f.sig); end if;
  end loop;
end $$;
