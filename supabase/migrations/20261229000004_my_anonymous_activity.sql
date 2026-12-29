-- Private activity list: the anonymous threads and comments of the caller.
--
-- The caller is derived from auth.uid() only. There is no parameter that selects
-- a person, so nobody can ask for someone else's history. private.anonymous_participants
-- stays unreadable for clients; this function is the single, narrow window onto
-- the caller's own rows. It returns no user id, no alias number of another
-- person, and nothing that is not already public text of the caller's own entries.

create function public.my_anonymous_activity()
returns table (
  kind text,            -- 'thread' (started by the caller) or 'comment'
  id uuid,              -- the thread or the comment
  thread_id uuid,       -- where to open it
  body text,
  version int,
  lang text,
  created_at timestamptz,
  thread_body text)     -- context: the discussion the entry belongs to
language plpgsql stable security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
begin
  if me is null then
    raise exception 'not allowed' using errcode = '42501';
  end if;
  return query
  select entries.kind, entries.id, entries.thread_id, entries.body, entries.version,
         entries.lang, entries.created_at, entries.thread_body
  from (
    select 'thread'::text as kind, t.id as id, t.id as thread_id, t.body as body,
           t.version as version, t.lang as lang, t.created_at as created_at,
           t.body as thread_body
    from private.anonymous_participants p
    join public.anonymous_threads t on t.id = p.thread_id
    where p.user_id = me and p.alias_no = 0
    union all
    select 'comment'::text, c.id, c.thread_id, c.body, c.version, c.lang, c.created_at,
           t.body
    from private.anonymous_participants p
    join public.anonymous_comments c
      on c.thread_id = p.thread_id and c.alias_no = p.alias_no
    join public.anonymous_threads t on t.id = c.thread_id
    where p.user_id = me
  ) entries
  order by entries.created_at desc
  limit 100;
end $$;

-- Newer Supabase projects grant new functions to every role by default.
revoke all on function public.my_anonymous_activity() from public, anon, authenticated, service_role;
grant execute on function public.my_anonymous_activity() to authenticated;
