-- Up to six interests on a profile, chosen by the student (issue #49, part C).
--
-- Keys from a fixed list; the app has the words. No free text, so there is
-- nothing to moderate or translate. Read and changed under the policies that
-- profiles already have (0001), which this file does not touch: readable where
-- the biography is, changed only by the owner. No view or function for
-- anonymous content or alias chats returns them.
--
-- To undo: drop the column, then the function.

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

grant select (interests), update (interests) on public.profiles to authenticated;
