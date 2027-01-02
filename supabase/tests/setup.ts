// What Supabase provides, reduced to what the migrations need, and the
// migrations in order. Shared by the tests on embedded and on full Postgres.
import { readFileSync } from "node:fs";

export const supabase = `
    create role anon; create role authenticated; create role service_role bypassrls;
    create publication supabase_realtime;
    create schema net; -- stands in for pg_net
    create table net.calls (url text, body jsonb);
    create function net.http_post(url text, body jsonb) returns bigint language sql as
      $$ insert into net.calls values (url, body); select 1::bigint $$;
    create schema storage; -- stands in for Supabase Storage
    create table storage.buckets (id text primary key, name text, public boolean, file_size_limit bigint, allowed_mime_types text[]);
    create table storage.objects (bucket_id text, name text, metadata jsonb, created_at timestamptz default now());
    alter table storage.objects enable row level security;
    grant usage on schema storage to authenticated, service_role;
    grant select on storage.objects to authenticated;
    grant all on storage.objects to service_role;
    create schema auth;
    create table auth.users (id uuid primary key, raw_user_meta_data jsonb, email text, created_at timestamptz default now(), last_sign_in_at timestamptz);
    create function auth.uid() returns uuid language sql stable as
      $$ select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid $$;
    -- One session per user, with the user's id, unless a test says otherwise.
    create table auth.sessions (id uuid primary key, user_id uuid, not_after timestamptz, created_at timestamptz default now());
    create function auth.first_session() returns trigger language plpgsql as
      $$ begin insert into auth.sessions values (new.id, new.id); return new; end $$;
    create trigger first_session after insert on auth.users
      for each row execute function auth.first_session();
    create function auth.jwt() returns jsonb language sql stable as
      $$ select jsonb_build_object('session_id', auth.uid()) $$;
    grant usage on schema auth to anon, authenticated, service_role;
    grant usage on schema public to anon, authenticated, service_role;`;

export const migrations = [
  "20261229000001_mvp.sql",
  "20261229000002_friend_requests.sql",
  "20261229000003_notifications.sql",
  "20261229000004_my_anonymous_activity.sql",
  "20261229000005_alias_chats.sql",
  "20261229000006_live_updates.sql",
  "20261229000007_phone_notifications.sql",
  "20261229000008_votes.sql",
  "20261229000009_photos.sql",
  "20261229000010_message_replies.sql",
  "20261229000011_edit_delete.sql",
  "20261229000012_anonymous_notifications.sql",
  "20261229000013_hide_blocked_requests.sql",
  "20261229000014_devices_follow_sessions.sql",
  "20261229000015_vote_limit.sql",
  "20261230000016_report_lock.sql",
  "20261230000017_mentions.sql",
  "20261230000018_stickers.sql",
  "20261230000019_usernames_and_avatars.sql",
  "20261230000020_photo_only.sql",
  "20261230000021_notification_taps.sql",
  "20261230000022_chat_receipts.sql",
  "20261230000023_chat_photos.sql",
  "20261230000024_voice_messages.sql",
  "20261230000025_chat_themes.sql",
  "20261230000026_typing.sql",
  "20261230000027_interests.sql",
  "20261230000029_admin.sql",
  "20261230000030_anonymity.sql",
  "20270102000031_groups.sql",
  "20270102000032_group_notifications.sql",
  "20270102000033_group_codes.sql",
].map((file) => readFileSync(new URL(`../migrations/${file}`, import.meta.url), "utf8"));
