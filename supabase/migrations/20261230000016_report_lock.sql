-- Reported content cannot be deleted by its author until the report is resolved
-- (owner's decision, issue #28). Otherwise a moderator would have nothing left
-- to look at. resolved_at is set on the server; students cannot read reports.

create index reports_open on public.reports (content_type, content_id) where resolved_at is null;

-- The item itself, and for a post or discussion everything deleted along with it.
create function private.has_open_report(p_type public.content_type, p_id uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.reports r
                  where r.resolved_at is null and r.content_type = p_type and r.content_id = p_id)
      or (p_type::text = 'post' and exists (
           select 1 from public.reports r join public.post_comments c on c.id = r.content_id
            where r.resolved_at is null and r.content_type::text = 'comment' and c.post_id = p_id))
      or (p_type::text = 'anonymous_thread' and exists (
           select 1 from public.reports r join public.anonymous_comments c on c.id = r.content_id
            where r.resolved_at is null and r.content_type::text = 'anonymous_comment' and c.thread_id = p_id));
$$;

-- Reporting takes turns with deleting: delete_content locks the conversation. A
-- report that comes first is seen by the deletion. One that comes second finds
-- nothing left to report and is refused, also for a deleted comment's placeholder.
create function private.report_before_delete() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  present boolean;
begin
  perform 1 from public.posts
    where id = case new.content_type::text
      when 'post' then new.content_id
      when 'comment' then (select post_id from public.post_comments where id = new.content_id) end
    for key share;
  perform 1 from public.anonymous_threads
    where id = case new.content_type::text
      when 'anonymous_thread' then new.content_id
      when 'anonymous_comment' then (select thread_id from public.anonymous_comments where id = new.content_id) end
    for key share;
  -- A statement of its own, so it sees what happened while waiting.
  select case new.content_type::text
    when 'post' then exists (select 1 from public.posts where id = new.content_id)
    when 'comment' then exists (select 1 from public.post_comments
      where id = new.content_id and deleted_at is null)
    when 'anonymous_thread' then exists (select 1 from public.anonymous_threads
      where id = new.content_id and deleted_at is null)
    when 'anonymous_comment' then exists (select 1 from public.anonymous_comments
      where id = new.content_id and deleted_at is null)
    -- Other kinds, such as messages, are not deleted through delete_content.
    else true end into present;
  if not present then
    raise exception 'content is gone' using errcode = '23503';
  end if;
  return new;
end $$;
create trigger report_before_delete before insert on public.reports
  for each row execute function private.report_before_delete();

-- As in 20261229000011_edit_delete.sql, plus the check for reports.
create or replace function public.delete_content(p_type public.content_type, p_id uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  container uuid;
begin
  -- The conversation is locked first, so deleting and answering take turns.
  if p_type = 'post' then
    perform 1 from public.posts where id = p_id for update;
  elsif p_type = 'comment' then
    select post_id into container from public.post_comments where id = p_id;
    perform 1 from public.posts where id = container for update;
  elsif p_type = 'anonymous_thread' then
    perform 1 from public.anonymous_threads where id = p_id for update;
  elsif p_type = 'anonymous_comment' then
    select thread_id into container from public.anonymous_comments where id = p_id;
    perform 1 from public.anonymous_threads where id = container for update;
  end if;
  if not private.is_my_content(p_type, p_id) then
    raise exception 'not allowed' using errcode = '42501';
  end if;
  -- After the author check, so nobody else can find out what has been reported.
  if private.has_open_report(p_type, p_id) then
    raise exception 'under review' using errcode = 'P0423';
  end if;

  if p_type = 'post' then
    delete from public.posts where id = p_id;
  elsif p_type <> 'anonymous_thread' then
    perform private.remove_comment(p_type, p_id);
  elsif not exists (select 1 from private.alias_chats
                    where thread_id = p_id and accepted_at is not null) then
    delete from public.anonymous_threads where id = p_id;
  else
    delete from private.alias_chats where thread_id = p_id and accepted_at is null;
    delete from public.anonymous_comments where thread_id = p_id;
    delete from private.votes where content_type = p_type and content_id = p_id;
    delete from public.photos where content_type = p_type and content_id = p_id;
    update public.anonymous_threads set body = '', edited_at = null, deleted_at = now()
     where id = p_id;
  end if;
end $$;

revoke all on function private.has_open_report(public.content_type, uuid), private.report_before_delete()
  from public, anon, authenticated, service_role;
