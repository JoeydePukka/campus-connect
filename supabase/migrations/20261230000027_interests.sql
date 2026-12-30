-- Up to six interests on a profile, chosen by the student (issue #49, part C).
--
-- Keys from a fixed list; the app has the words. No free text, so there is
-- nothing to moderate or translate. Changed only by the owner, under the policy
-- that profiles already have (0001).
--
-- Read by the owner and accepted close friends, and only through
-- profile_interests. The rest of a profile can be read by the whole campus, so
-- the column itself is granted to nobody: a rare mix could help to guess who is
-- behind an alias. Nothing for anonymous content or alias chats returns it.
--
-- To undo: drop profile_interests, the column, then valid_interests.

-- To add a choice: replace this function with a longer list, then release the
-- app. Removing one needs the stored profiles changed first.
create function private.valid_interests(p text[]) returns boolean
language sql immutable set search_path = '' as $$
  select cardinality(p) <= 6
     and coalesce(array_ndims(p), 1) = 1
     and p <@ array['football', 'basketball', 'badminton', 'running', 'fitness', 'swimming',
                    'hiking', 'travel', 'music', 'singing', 'dancing', 'movies',
                    'anime', 'gaming', 'board_games', 'reading', 'writing', 'photography',
                    'art', 'cooking', 'coffee', 'languages', 'technology', 'volunteering']
     and cardinality(p) = (select count(distinct i) from unnest(p) i);
$$;
revoke all on function private.valid_interests(text[]) from public;
-- The check runs as whoever changes the row.
grant execute on function private.valid_interests(text[]) to authenticated, service_role;

alter table public.profiles add column interests text[] not null default '{}'
  constraint valid_interests check (private.valid_interests(interests));

-- To write, not to read.
grant update (interests) on public.profiles to authenticated;

-- Empty for everyone else, which is also what a friend without any sees, so the
-- answer does not tell whether someone has chosen some.
create function public.profile_interests(p_user uuid) returns text[]
language sql stable security definer set search_path = '' as $$
  select coalesce((
    select p.interests from public.profiles p
     where p.id = p_user
       and (p.id = auth.uid()
            or (private.is_active()
                and p.campus_id = private.my_campus()
                and not private.is_blocked(p.id)
                and exists (select 1 from public.friend_requests f
                             where f.status = 'accepted'
                               and ((f.requester_id = auth.uid() and f.recipient_id = p.id)
                                 or (f.recipient_id = auth.uid() and f.requester_id = p.id)))))
  ), '{}');
$$;
revoke all on function public.profile_interests(uuid) from public, anon, authenticated, service_role;
grant execute on function public.profile_interests(uuid) to authenticated;
