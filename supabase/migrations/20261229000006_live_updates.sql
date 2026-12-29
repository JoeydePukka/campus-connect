-- Lets open apps hear about new posts, comments and anonymous discussions.
-- Row-level security decides who receives what, as for reading.
--
-- post_likes is left out on purpose: deletions are announced without checking
-- access rules, and its key says who liked what.

do $$
declare
  t text;
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    foreach t in array array['posts', 'post_comments', 'anonymous_threads', 'anonymous_comments'] loop
      execute format('alter publication supabase_realtime add table public.%I', t);
    end loop;
  end if;
end $$;
