-- At most sixty vote changes a minute. The limit used to count votes in place, so
-- switching one vote back and forth was never limited, and each return to an
-- upvote notified the author again.
--
-- Says when a student changed a vote, never on what. Kept for about a minute,
-- or until that student votes again.

create table private.vote_actions (
  user_id uuid not null references public.profiles (id) on delete cascade,
  acted_at timestamptz not null default now()
);
create index on private.vote_actions (user_id, acted_at);
alter table private.vote_actions enable row level security;
revoke all on private.vote_actions from public, anon, authenticated;

-- Casting, switching and taking back all count. Repeating a vote changes nothing
-- and is always allowed. The checks on the item are the same as before.
create or replace function public.cast_vote(p_type public.content_type, p_id uuid, p_value int) returns void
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

  -- One vote at a time per student, so simultaneous ones all count below.
  perform pg_advisory_xact_lock(hashtextextended(me::text, 7));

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

  if private.my_vote(p_type, p_id) = p_value then return; end if;
  delete from private.vote_actions
   where user_id = me and acted_at <= now() - interval '1 minute';
  if (select count(*) from private.vote_actions where user_id = me) >= 60 then
    raise exception 'rate_limited' using errcode = 'P0429';
  end if;
  insert into private.vote_actions (user_id) values (me);

  if p_value = 0 then
    delete from private.votes
     where content_type = p_type and content_id = p_id and user_id = me;
  else
    insert into private.votes (content_type, content_id, user_id, value)
    values (p_type, p_id, me, p_value)
    on conflict (content_type, content_id, user_id)
      do update set value = excluded.value, voted_at = now();
  end if;
end $$;
