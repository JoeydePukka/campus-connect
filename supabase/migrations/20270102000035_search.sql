-- Search: people, public groups, posts, and topics in one's own groups (issue #30).
--
-- Every rule is here, not in the app. Never found: private groups, private
-- messages, students who chose not to be found, students blocked in either
-- direction, suspended accounts, administrators, and who is behind an alias.
-- Anonymous discussions are not searched; aliases are never matched.
--
-- Does not depend on group chat (migration 34). Group posts are the topics.
-- Feeds do not exist yet: the step that adds them adds search_feeds in the same
-- form (p_query, p_limit, p_offset).
--
-- To undo: drop the five functions below and user_settings.findable.

-- The student's own choice. Like the rest of this table, only they can read it.
alter table public.user_settings add column findable boolean not null default true;

-- ---------------------------------------------------------------- comparing words

-- Without capitals and accents, so that "joao" finds "João". Arabic vowel signs
-- count as accents.
create function private.search_text(p text) returns text
language sql immutable set search_path = '' as $$
  select lower(regexp_replace(normalize(coalesce(p, ''), NFKD), U&'[\0300-\036F\064B-\0652]', '', 'g'));
$$;

-- The words to look for, or null if there is too little to go on. One letter is
-- too little, but one Chinese character can be a word.
create function private.search_words(p text) returns text[]
language sql immutable set search_path = '' as $$
  select case when char_length(w.joined) >= 2 or w.joined ~ '[^[:ascii:]]'
              then regexp_split_to_array(w.joined, '\s+') end
    from (select btrim(regexp_replace(private.search_text(left(p, 60)), '(^|\s)@+', '\1', 'g'), E' \t\r\n') as joined) w;
$$;

-- Plain text: nothing typed works as a pattern.
create function private.has_words(p_text text, p_words text[]) returns boolean
language sql immutable set search_path = '' as $$
  select not exists (select 1 from unnest(p_words) w where strpos(private.search_text(p_text), w) = 0);
$$;

-- ---------------------------------------------------------------- searching
-- At most 30 at a time. An empty or too short query finds nothing, so nobody
-- gets a list of everyone. Only public groups, which are listed anyway, can be
-- looked through without one.

create function public.search_people(p_query text, p_limit int default 20, p_offset int default 0)
returns table (id uuid, display_name text, username text, avatar text)
language plpgsql stable security definer set search_path = '' as $$
declare
  me uuid := private.require_active();
  words text[] := private.search_words(p_query);
begin
  if words is null then return; end if;
  return query
  select p.id, p.display_name, p.username::text, p.avatar::text
    from public.profiles p
    left join public.user_settings s on s.user_id = p.id
   where p.campus_id = private.my_campus() and p.id <> me
     and p.username is not null and p.suspended_at is null
     and coalesce(s.findable, true)
     and private.has_words(p.display_name || ' ' || p.username, words)
     and not private.is_hidden(p.id) and not private.is_blocked(p.id)
   order by
     -- The exact username, then friends, then names that begin with it.
     p.username = words[1] and cardinality(words) = 1 desc,
     exists (select 1 from public.friend_requests f where f.status = 'accepted'
              and ((f.requester_id = me and f.recipient_id = p.id)
                or (f.recipient_id = me and f.requester_id = p.id))) desc,
     starts_with(private.search_text(p.display_name), words[1]) or starts_with(p.username, words[1]) desc,
     lower(p.display_name), p.id
   limit least(greatest(coalesce(p_limit, 20), 0), 30) offset greatest(coalesce(p_offset, 0), 0);
end $$;

-- Private groups never appear, not even to their members: they have them in
-- their own list.
create function public.search_groups(p_query text, p_limit int default 20, p_offset int default 0)
returns table (id uuid, name text, description text, restricted boolean, role text, members bigint)
language plpgsql stable security definer set search_path = '' as $$
declare
  me uuid := private.require_active();
  words text[] := private.search_words(p_query);
begin
  if words is null and btrim(coalesce(p_query, '')) <> '' then return; end if;
  return query
  select g.id, g.name, g.description, g.restricted, private.group_role(g.id), c.members
    from private.groups g
    cross join lateral (select count(*) as members from private.group_members m where m.group_id = g.id) c
   where not g.restricted and g.deleted_at is null and g.campus_id = private.my_campus()
     and not exists (select 1 from private.group_removed r where r.group_id = g.id and r.user_id = me)
     and (words is null or private.has_words(g.name || ' ' || g.description, words))
   order by words is not null and private.has_words(g.name, words) desc, c.members desc, lower(g.name), g.id
   limit least(greatest(coalesce(p_limit, 20), 0), 30) offset greatest(coalesce(p_offset, 0), 0);
end $$;

-- Runs with the caller's own rights: the policies of posts and profiles decide.
create function public.search_posts(p_query text, p_limit int default 20, p_offset int default 0)
returns table (id uuid, body text, created_at timestamptz, author_id uuid,
               author_name text, author_username text, author_avatar text)
language plpgsql stable security invoker set search_path = '' as $$
declare
  words text[] := private.search_words(p_query);
begin
  if not private.is_active() then raise exception 'not allowed' using errcode = '42501'; end if;
  if words is null then return; end if;
  return query
  select p.id, p.body, p.created_at, p.author_id, a.display_name, a.username::text, a.avatar::text
    from public.posts p join public.profiles a on a.id = p.author_id
   where private.has_words(p.body, words)
   order by p.created_at desc, p.id desc
   limit least(greatest(coalesce(p_limit, 20), 0), 30) offset greatest(coalesce(p_offset, 0), 0);
end $$;

-- Topics in groups the caller is in now, private ones too. As in the group itself:
-- an anonymous one comes with the alias it was written under, the time to the
-- minute and no account, and a block does not hide it, because its absence would
-- tell who wrote it.
create function public.search_topics(p_query text, p_limit int default 20, p_offset int default 0)
returns table (id uuid, group_id uuid, group_name text, anonymous boolean, body text, created_at timestamptz,
               author_id uuid, author_name text, author_username text, author_avatar text, alias text)
language plpgsql stable security definer set search_path = '' as $$
declare
  me uuid := private.require_active();
  words text[] := private.search_words(p_query);
begin
  if words is null then return; end if;
  return query
  select p.id, g.id, g.name, p.persona_id is not null, p.body, t.shown,
         p.author_id, a.display_name, a.username::text, a.avatar::text, p.alias
    from private.group_members m
    join private.groups g on g.id = m.group_id
    join private.group_posts p on p.group_id = g.id
    left join public.profiles a on a.id = p.author_id
    cross join lateral (select case when p.persona_id is null then p.created_at
                                    else date_trunc('minute', p.created_at) end as shown) t
   where m.user_id = me and private.group_role(g.id) is not null and p.removed_at is null
     and (p.author_id is null or not private.is_blocked(p.author_id))
     and private.has_words(p.body, words)
   order by t.shown desc, p.id desc
   limit least(greatest(coalesce(p_limit, 20), 0), 30) offset greatest(coalesce(p_offset, 0), 0);
end $$;

-- ---------------------------------------------------------------- access

revoke all on function private.search_text(text), private.search_words(text), private.has_words(text, text[]),
  public.search_people(text, int, int), public.search_groups(text, int, int),
  public.search_posts(text, int, int), public.search_topics(text, int, int)
  from public, anon, authenticated, service_role;
-- The three helpers only compare words; search_posts needs them as the caller.
grant execute on function private.search_text(text), private.search_words(text), private.has_words(text, text[]),
  public.search_people(text, int, int), public.search_groups(text, int, int),
  public.search_posts(text, int, int), public.search_topics(text, int, int)
  to authenticated;
