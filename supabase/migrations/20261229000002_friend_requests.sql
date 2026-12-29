-- Friend requests (CC-0003). Adds to the MVP schema; does not change it.
-- Clients can read their own requests. Every change goes through a function.
--
-- Lifecycle: pending -> accepted. Declining or cancelling deletes the row, so
-- either student may ask again later. A friendship is one accepted row.

create table public.friend_requests (
  id uuid primary key default gen_random_uuid(),
  requester_id uuid not null references public.profiles (id) on delete cascade,
  recipient_id uuid not null references public.profiles (id) on delete cascade,
  status text not null default 'pending' check (status in ('pending', 'accepted')),
  created_at timestamptz not null default now(),
  responded_at timestamptz,
  check (requester_id <> recipient_id),
  check ((status = 'accepted') = (responded_at is not null))
);
-- At most one row per pair, whoever asked first. This is what stops duplicates
-- and mutual requests, whatever the functions do.
create unique index one_friendship_per_pair on public.friend_requests
  (least(requester_id, recipient_id), greatest(requester_id, recipient_id));
create index on public.friend_requests (requester_id, status);
create index on public.friend_requests (recipient_id, status);

create trigger limit_writes before insert on public.friend_requests
  for each row execute function private.limit_writes('requester_id', '10');

alter table public.friend_requests enable row level security;

-- Hidden while either student has blocked the other. Unblocking brings it back.
create policy read on public.friend_requests for select to authenticated
  using ((select auth.uid()) in (requester_id, recipient_id)
         and not private.is_blocked(
           case when requester_id = (select auth.uid()) then recipient_id else requester_id end));

-- Sends a request, or returns the existing one. If the other student has already
-- asked, the two requests become one friendship.
create function public.send_friend_request(p_other uuid) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  existing public.friend_requests;
  new_id uuid;
begin
  if me is null or not private.is_active() or p_other is null or p_other = me
     or private.is_blocked(p_other)
     or not exists (select 1 from public.profiles
                    where id = p_other and campus_id = private.my_campus()) then
    raise exception 'not allowed' using errcode = '42501';
  end if;
  -- Two people asking each other at the same moment are handled one after the other.
  perform pg_advisory_xact_lock(
    hashtextextended(least(me, p_other)::text || greatest(me, p_other)::text, 3));

  select * into existing from public.friend_requests
   where least(requester_id, recipient_id) = least(me, p_other)
     and greatest(requester_id, recipient_id) = greatest(me, p_other);
  if found then
    if existing.status = 'pending' and existing.recipient_id = me then
      update public.friend_requests set status = 'accepted', responded_at = now()
       where id = existing.id;
    end if;
    return existing.id;
  end if;

  insert into public.friend_requests (requester_id, recipient_id)
  values (me, p_other) returning id into new_id;
  return new_id;
end $$;

-- Only the student who was asked. Accepting twice is harmless.
create function public.accept_friend_request(p_request uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  r public.friend_requests;
begin
  if me is null or not private.is_active() then
    raise exception 'not allowed' using errcode = '42501';
  end if;
  select * into r from public.friend_requests where id = p_request for update;
  if not found or r.recipient_id <> me or private.is_blocked(r.requester_id) then
    raise exception 'not allowed' using errcode = '42501';
  end if;
  if r.status = 'pending' then
    update public.friend_requests set status = 'accepted', responded_at = now()
     where id = p_request;
  end if;
end $$;

-- Only the student who was asked, and only while pending.
create function public.decline_friend_request(p_request uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null or not private.is_active() then
    raise exception 'not allowed' using errcode = '42501';
  end if;
  delete from public.friend_requests
   where id = p_request and recipient_id = auth.uid() and status = 'pending';
  if not found then raise exception 'not allowed' using errcode = '42501'; end if;
end $$;

-- Only the student who asked, and only while pending.
create function public.cancel_friend_request(p_request uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null or not private.is_active() then
    raise exception 'not allowed' using errcode = '42501';
  end if;
  delete from public.friend_requests
   where id = p_request and requester_id = auth.uid() and status = 'pending';
  if not found then raise exception 'not allowed' using errcode = '42501'; end if;
end $$;

-- Access: read only, plus the four functions. No direct writes.
revoke all on public.friend_requests from public, anon, authenticated;
revoke all on function
  public.send_friend_request(uuid), public.accept_friend_request(uuid),
  public.decline_friend_request(uuid), public.cancel_friend_request(uuid)
  from public, anon, authenticated;

grant select on public.friend_requests to authenticated;
grant execute on function
  public.send_friend_request(uuid), public.accept_friend_request(uuid),
  public.decline_friend_request(uuid), public.cancel_friend_request(uuid)
  to authenticated;

grant all on public.friend_requests to service_role;
grant execute on function
  public.send_friend_request(uuid), public.accept_friend_request(uuid),
  public.decline_friend_request(uuid), public.cancel_friend_request(uuid)
  to service_role;
