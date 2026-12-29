-- Upvotes and downvotes on posts, comments and anonymous discussions.
--
-- Who voted is private: no client role can read private.votes, and a voter gets
-- back only their own vote. The net score is kept on the item itself, so a vote
-- reaches open apps as an ordinary live update of a row they may already read.
-- Votes on anonymous content never create a notification.

create table private.votes (
  content_type public.content_type not null
    check (content_type in ('post', 'comment', 'anonymous_thread', 'anonymous_comment')),
  content_id uuid not null,
  user_id uuid not null references public.profiles (id) on delete cascade,
  value smallint not null check (value in (-1, 1)),
  voted_at timestamptz not null default now(),
  primary key (content_type, content_id, user_id)
);
create index on private.votes (user_id, voted_at desc);
alter table private.votes enable row level security;

alter table public.posts add column score int not null default 0;
alter table public.post_comments add column score int not null default 0;
alter table public.anonymous_threads add column score int not null default 0;
alter table public.anonymous_comments add column score int not null default 0;

-- The score moves by the difference, under the item's row lock, so simultaneous
-- votes all count. Runs for deleted accounts too, whose votes disappear.
create function private.vote_changed() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  kind public.content_type := coalesce(new.content_type, old.content_type);
  item uuid := coalesce(new.content_id, old.content_id);
  change int := coalesce(new.value, 0) - coalesce(old.value, 0);
begin
  if change = 0 then return null; end if;
  case kind
    when 'post' then update public.posts set score = score + change where id = item;
    when 'comment' then update public.post_comments set score = score + change where id = item;
    when 'anonymous_thread' then update public.anonymous_threads set score = score + change where id = item;
    when 'anonymous_comment' then update public.anonymous_comments set score = score + change where id = item;
  end case;
  if kind = 'post' then
    if old.value = 1 then
      delete from public.notifications
       where notifications.kind = 'like' and post_id = item and actor_id = old.user_id;
    elsif new.value = 1 then
      perform private.notify((select author_id from public.posts where id = item), 'like', item);
    end if;
  end if;
  return null;
end $$;
create trigger vote_changed after insert or update or delete on private.votes
  for each row execute function private.vote_changed();

-- There is no foreign key to four tables, so deleted items clean up here.
create function private.drop_votes() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  delete from private.votes
   where content_type = tg_argv[0]::public.content_type and content_id = old.id;
  return null;
end $$;
create trigger drop_votes after delete on public.posts
  for each row execute function private.drop_votes('post');
create trigger drop_votes after delete on public.post_comments
  for each row execute function private.drop_votes('comment');
create trigger drop_votes after delete on public.anonymous_threads
  for each row execute function private.drop_votes('anonymous_thread');
create trigger drop_votes after delete on public.anonymous_comments
  for each row execute function private.drop_votes('anonymous_comment');

-- 1, -1, or 0 to take a vote back. Repeating a vote changes nothing. The rules
-- for what may be voted on are the read policies of the four tables.
create function public.cast_vote(p_type public.content_type, p_id uuid, p_value int) returns void
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  campus uuid := private.my_campus();
  allowed boolean;
begin
  if me is null or not private.is_active() then
    raise exception 'not allowed' using errcode = '42501';
  end if;
  if p_value is null or p_value not in (-1, 0, 1) then
    raise exception 'invalid vote' using errcode = '22023';
  end if;

  -- Locks the item, so it cannot be deleted between this check and the vote.
  case p_type
    when 'post' then
      perform 1 from public.posts p
       where p.id = p_id and p.campus_id = campus and not private.is_blocked(p.author_id)
         for no key update;
    when 'comment' then
      perform 1 from public.post_comments c join public.posts p on p.id = c.post_id
       where c.id = p_id and p.campus_id = campus and not private.is_blocked(p.author_id)
         and not private.is_blocked(c.author_id)
         for no key update of c;
    when 'anonymous_thread' then
      perform 1 from public.anonymous_threads t
       where t.id = p_id and t.campus_id = campus for no key update;
    when 'anonymous_comment' then
      perform 1 from public.anonymous_comments c join public.anonymous_threads t on t.id = c.thread_id
       where c.id = p_id and t.campus_id = campus for no key update of c;
    else
      raise exception 'not allowed' using errcode = '42501';
  end case;
  allowed := found;
  if not allowed then
    raise exception 'not allowed' using errcode = '42501';
  end if;

  if p_value = 0 then
    delete from private.votes
     where content_type = p_type and content_id = p_id and user_id = me;
    return;
  end if;
  if (select count(*) from private.votes
       where user_id = me and voted_at > now() - interval '1 minute') >= 60 then
    raise exception 'rate_limited' using errcode = 'P0429';
  end if;
  insert into private.votes (content_type, content_id, user_id, value)
  values (p_type, p_id, me, p_value)
  on conflict (content_type, content_id, user_id)
    do update set value = excluded.value, voted_at = now()
    where private.votes.value <> excluded.value;
end $$;

-- The caller's own vote, or 0. There is no parameter that selects a person.
create function private.my_vote(p_type public.content_type, p_id uuid) returns int
language sql stable security definer set search_path = '' as $$
  select coalesce((select value from private.votes
    where content_type = p_type and content_id = p_id and user_id = auth.uid()), 0);
$$;

-- Likes become upvotes. The old table stays, unused and read-only, until a later
-- migration removes it.
insert into private.votes (content_type, content_id, user_id, value)
  select 'post', post_id, user_id, 1 from public.post_likes;
drop trigger notify on public.post_likes;
drop function private.notify_like();
drop policy write on public.post_likes;
drop policy remove on public.post_likes;
drop policy read on public.post_likes;
revoke all on public.post_likes from authenticated;

-- like_count and liked_by_me stay for apps opened before this change.
create or replace view public.post_feed with (security_invoker = true) as
select p.id, p.body, p.version, p.lang, p.created_at,
       p.author_id, a.display_name as author_name,
       greatest(p.score, 0)::bigint as like_count,
       (select count(*) from public.post_comments c where c.post_id = p.id) as comment_count,
       private.my_vote('post', p.id) = 1 as liked_by_me,
       p.score, private.my_vote('post', p.id) as my_vote
from public.posts p join public.profiles a on a.id = p.author_id;

create or replace view public.anonymous_feed with (security_invoker = true) as
select t.id, t.body, t.version, t.lang, t.created_at,
       (select count(*) from public.anonymous_comments c where c.thread_id = t.id) as comment_count,
       t.score, private.my_vote('anonymous_thread', t.id) as my_vote
from public.anonymous_threads t;

create view public.comment_feed with (security_invoker = true) as
select c.id, c.post_id, c.parent_id, c.body, c.version, c.lang, c.created_at,
       c.author_id, a.display_name as author_name,
       c.score, private.my_vote('comment', c.id) as my_vote
from public.post_comments c join public.profiles a on a.id = c.author_id;

create view public.anonymous_comment_feed with (security_invoker = true) as
select c.id, c.thread_id, c.parent_id, c.alias_no, c.body, c.version, c.lang, c.created_at,
       c.score, private.my_vote('anonymous_comment', c.id) as my_vote
from public.anonymous_comments c;

revoke all on private.votes from public, anon, authenticated;
revoke all on public.comment_feed, public.anonymous_comment_feed from public, anon, authenticated;
revoke all on function private.vote_changed(), private.drop_votes(),
  private.my_vote(public.content_type, uuid), public.cast_vote(public.content_type, uuid, int)
  from public, anon, authenticated, service_role;
grant select on public.comment_feed, public.anonymous_comment_feed to authenticated;
grant execute on function private.my_vote(public.content_type, uuid),
  public.cast_vote(public.content_type, uuid, int) to authenticated;
