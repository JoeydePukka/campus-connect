-- Notifications from groups: an invitation, a comment on one's own post and a
-- reply to one's own comment.
--
-- The Official side names who wrote, as in the feed. The Anonymous side stores
-- the alias of the day and no account, and ignores blocks: a missing notification
-- would reveal who an alias is. The row links its owner to what they wrote, in a
-- table that only the owner can read, as for anonymous discussions.
--
-- To undo: drop the triggers and functions made here, delete the rows with a
-- group_id, drop the columns, and restore the two constraints from 0017 and 0012.

alter table public.notifications
  add column group_id uuid references private.groups (id) on delete cascade,
  -- As it was called then. The reader was invited or a member.
  add column group_name text,
  add column group_post_id uuid references private.group_posts (id) on delete cascade,
  -- The latest comment the entry stands for.
  add column group_comment_id uuid references private.group_comments (id) on delete cascade,
  add column group_alias text;

alter table public.notifications drop constraint notifications_kind_check;
alter table public.notifications add constraint notifications_kind_check check (kind in (
  'comment', 'reply', 'like', 'friend_request', 'friend_accepted', 'chat_request',
  'chat_accepted', 'message', 'friend_post',
  'alias_request', 'alias_accepted', 'alias_message', 'alias_close',
  'anonymous_comment', 'anonymous_reply', 'anonymous_mention',
  'group_invite', 'group_comment', 'group_reply',
  'group_anonymous_comment', 'group_anonymous_reply'));

alter table public.notifications drop constraint alias_has_no_actor;
alter table public.notifications add constraint alias_has_no_actor check (
  case when kind like 'alias%' then actor_id is null and alias_no is not null
                                    and alias_chat_id is not null and thread_id is null
       when kind like 'anonymous%' then actor_id is null and alias_no is not null
                                    and thread_id is not null and alias_chat_id is null
       when kind like 'group_anonymous%' then actor_id is null and group_alias is not null
                                    and alias_no is null and alias_chat_id is null and thread_id is null
       else actor_id is not null and alias_no is null and alias_chat_id is null
                                    and thread_id is null and group_alias is null end);
alter table public.notifications add constraint group_entry_is_whole check (
  case when kind = 'group_invite' then num_nonnulls(group_id, group_name) = 2
                                    and num_nonnulls(group_post_id, group_comment_id) = 0
       when kind like 'group%' then num_nonnulls(group_id, group_name, group_post_id, group_comment_id) = 4
       else num_nonnulls(group_id, group_name, group_post_id, group_comment_id, group_alias) = 0 end);

-- A busy post is one entry showing the latest answer, and so interrupts at most
-- once a minute.
create unique index one_notice_per_group_post on public.notifications (group_post_id, user_id)
  where group_post_id is not null;
create unique index one_invite_per_group on public.notifications (group_id, user_id)
  where kind = 'group_invite';
create index on public.notifications (group_id, user_id) where group_id is not null;
create index on public.notifications (group_comment_id) where group_comment_id is not null;

-- ---------------------------------------------------------------- comments

-- Tells the post's author, and whoever was answered. One person, one entry.
create function private.notify_group_comment() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  writer uuid := auth.uid();
begin
  insert into public.notifications
    (user_id, actor_id, kind, group_id, group_name, group_post_id, group_comment_id, group_alias)
  select distinct on (r.user_id) r.user_id, new.author_id,
         case when new.persona_id is null then 'group_' else 'group_anonymous_' end
           || case when r.answered then 'reply' else 'comment' end,
         g.id, g.name, new.post_id, new.id, new.alias
    from (
      select coalesce(c.author_id, p.user_id) as user_id, true as answered
        from private.group_comments c left join private.group_personas p on p.id = c.persona_id
       where c.id = new.parent_id
      union all
      select coalesce(t.author_id, p.user_id), false
        from private.group_posts t left join private.group_personas p on p.id = t.persona_id
       where t.id = new.post_id) r
    -- Nobody who has left or was removed hears from the group again.
    join private.group_members m on m.group_id = new.group_id and m.user_id = r.user_id
    join private.groups g on g.id = new.group_id
   where r.user_id is distinct from writer
     and (new.persona_id is not null or not private.is_blocked(r.user_id))
   order by r.user_id, r.answered desc
  on conflict (group_post_id, user_id) where group_post_id is not null
    do update set actor_id = excluded.actor_id, kind = excluded.kind, group_name = excluded.group_name,
                  group_comment_id = excluded.group_comment_id, group_alias = excluded.group_alias,
                  created_at = now(), read_at = null;
  return null;
end $$;
create trigger notify after insert on private.group_comments
  for each row execute function private.notify_group_comment();

-- ---------------------------------------------------------------- invitations

-- When someone was last told about an invitation. Outlives the group and the
-- invitation, so that making and withdrawing them cannot be used to make a
-- phone ring all day. The invitation itself is always in the Groups tab.
create table private.group_invite_notices (
  user_id uuid not null references public.profiles (id) on delete cascade,
  inviter_id uuid not null references public.profiles (id) on delete cascade,
  group_id uuid not null,
  at timestamptz not null default now()
);
create index on private.group_invite_notices (user_id, inviter_id, at);
create index on private.group_invite_notices (inviter_id);
alter table private.group_invite_notices enable row level security;
revoke all on private.group_invite_notices from public, anon, authenticated, service_role;

create function private.notify_group_invitation() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  -- Accepted, declined, withdrawn or held back by a block.
  if tg_op = 'DELETE' then
    delete from public.notifications
     where group_id = old.group_id and user_id = old.user_id and kind = 'group_invite';
    return null;
  elsif new.declined_at is not null or new.withheld then
    delete from public.notifications
     where group_id = new.group_id and user_id = new.user_id and kind = 'group_invite';
    return null;
  end if;
  -- Otherwise only what is new: a first invitation, or one made again.
  if tg_op = 'UPDATE' then
    if old.declined_at is null and not old.withheld then return null; end if;
  end if;
  if new.invited_by is null then return null; end if;

  delete from private.group_invite_notices
   where user_id = new.user_id and inviter_id = new.invited_by and at < now() - interval '1 day';
  if exists (select 1 from private.group_invite_notices where user_id = new.user_id
              and inviter_id = new.invited_by and group_id = new.group_id)
     or (select count(*) from private.group_invite_notices where user_id = new.user_id
          and inviter_id = new.invited_by) >= 5 then
    return null;
  end if;
  insert into private.group_invite_notices (user_id, inviter_id, group_id)
  values (new.user_id, new.invited_by, new.group_id);
  insert into public.notifications (user_id, actor_id, kind, group_id, group_name)
  select new.user_id, new.invited_by, 'group_invite', g.id, g.name
    from private.groups g where g.id = new.group_id
  on conflict (group_id, user_id) where kind = 'group_invite'
    do update set actor_id = excluded.actor_id, group_name = excluded.group_name,
                  created_at = now(), read_at = null;
  return null;
end $$;
create trigger notify after insert or update or delete on private.group_invitations
  for each row execute function private.notify_group_invitation();

-- ---------------------------------------------------------------- taking back

-- What was removed, or can no longer be opened, leaves the list too. Rows that
-- are really deleted take their notifications along by themselves.
create function private.forget_group_notices() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if tg_table_name = 'group_members' then
    delete from public.notifications where group_id = old.group_id and user_id = old.user_id;
  elsif tg_table_name = 'groups' then
    delete from public.notifications where group_id = new.id;
  elsif tg_table_name = 'group_posts' then
    delete from public.notifications where group_post_id = new.id;
  else
    delete from public.notifications where group_comment_id = new.id;
  end if;
  return null;
end $$;
create trigger forget after delete on private.group_members
  for each row execute function private.forget_group_notices();
create trigger forget after update on private.groups
  for each row when (new.deleted_at is not null and old.deleted_at is null)
  execute function private.forget_group_notices();
create trigger forget after update on private.group_posts
  for each row when (new.removed_at is not null and old.removed_at is null)
  execute function private.forget_group_notices();
create trigger forget after update on private.group_comments
  for each row when (new.removed_at is not null and old.removed_at is null)
  execute function private.forget_group_notices();

revoke all on function private.notify_group_comment(), private.notify_group_invitation(),
  private.forget_group_notices()
  from public, anon, authenticated, service_role;
