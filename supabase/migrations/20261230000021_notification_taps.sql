-- A tapped notification opens the exact thing it is about (issue #61).
--
-- The phone receives only the random id of the reader's own notification. The
-- app looks it up after sign-in, where row-level security shows a student no
-- other row, so an id says nothing and opens nothing for anyone else.
--
-- To undo: restore notify_anonymous_comment from 0017 and claim_push_job from
-- 0014, then drop mark_notification_read and the column.

-- The latest answer an anonymous entry stands for, so that it can be shown.
-- Apart from anonymous_comment_id, which makes a mention an entry of its own:
-- deleting an answer must not remove the entry for the discussion.
alter table public.notifications
  add column answer_id uuid references public.anonymous_comments (id) on delete set null,
  add constraint answer_is_anonymous check (
    answer_id is null or kind in ('anonymous_comment', 'anonymous_reply'));
create index on public.notifications (answer_id);

-- As before, and remembers the answer.
create or replace function private.notify_anonymous_comment() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  answered int := (select alias_no from public.anonymous_comments where id = new.parent_id);
begin
  perform private.notify_mentions(new.id, new.thread_id, new.alias_no, new.mentions);
  insert into public.notifications (user_id, kind, thread_id, alias_no, answer_id)
  select p.user_id,
         case when answered is null then 'anonymous_comment' else 'anonymous_reply' end,
         new.thread_id, new.alias_no, new.id
  from private.anonymous_participants p
  where p.thread_id = new.thread_id and p.alias_no = coalesce(answered, 0)
    and p.alias_no <> new.alias_no
    -- One comment, one notification: being mentioned says more.
    and p.alias_no <> all (new.mentions)
  on conflict (thread_id, user_id) where thread_id is not null and anonymous_comment_id is null
    do update set kind = excluded.kind, alias_no = excluded.alias_no,
                  answer_id = excluded.answer_id, created_at = now(), read_at = null;
  return null;
end $$;

-- As before, and names the notification.
create or replace function public.claim_push_job(p_job uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  j private.push_jobs;
begin
  delete from private.push_jobs where id = p_job and created_at > now() - interval '1 hour'
    returning * into j;
  if j.id is null then return null; end if;
  if j.notification_id is null then return jsonb_build_object('setup', true); end if;
  delete from private.push_subscriptions s using public.notifications n
   where n.id = j.notification_id and s.user_id = n.user_id
     and not private.session_lasts(s.session_id, s.user_id);
  return (
    select jsonb_build_object(
      'id', n.id,
      'kind', n.kind,
      'lang', coalesce((select s.preferred_language from public.user_settings s
                        where s.user_id = n.user_id), 'en'),
      'public_key', c.public_key, 'private_key', c.private_key,
      'subscriptions', (
        select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'endpoint', s.endpoint,
                                                     'p256dh', s.p256dh, 'auth', s.auth)), '[]')
        from private.push_subscriptions s where s.user_id = n.user_id))
    from public.notifications n, private.push_config c
    where n.id = j.notification_id and n.read_at is null);
end $$;

-- A tap skips the list, so it must not mark the entries the reader never saw.
create function public.mark_notification_read(p_id uuid) returns void
language sql security definer set search_path = '' as $$
  update public.notifications set read_at = now()
   where id = p_id and user_id = (select auth.uid()) and read_at is null;
$$;
revoke all on function public.mark_notification_read(uuid)
  from public, anon, authenticated, service_role;
grant execute on function public.mark_notification_read(uuid) to authenticated;
