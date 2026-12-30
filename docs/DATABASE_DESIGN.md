# Database design

PostgreSQL. The source of truth is the files in `supabase/migrations/` (from `20261229000001_mvp.sql` to `20261229000010_message_replies.sql`); `supabase/tests` runs them on embedded Postgres. The files describe the schema; they do not show what a given server has.

**Live project.** All of them, except `20261230000016_report_lock.sql` and `20261230000017_mentions.sql`, which wait for review, were applied to the free Supabase project in Singapore on 29 December 2026, through Supabase's management tools rather than the command line. Its history therefore records them under other version numbers: `20261229140451` (mvp), `20261229141228` (friend_requests), `20261229142255` (notifications), and later ones for the rest. Before using `supabase db push` on that project, align the history with `supabase migration repair`; otherwise it would try to apply the same files again.

```mermaid
erDiagram
  campuses ||--o{ profiles : has
  campuses ||--o{ posts : has
  campuses ||--o{ anonymous_threads : has
  profiles ||--|| user_settings : has
  profiles ||--o{ posts : writes
  posts ||--o{ post_comments : has
  post_comments |o--o{ post_comments : "replied to by"
  profiles ||--o{ votes : casts
  anonymous_threads ||--o{ anonymous_comments : has
  anonymous_threads ||--o{ anonymous_participants : "private mapping"
  profiles ||--o{ anonymous_participants : "private mapping"
  profiles ||--o{ conversations : "requests or receives"
  conversations ||--o{ messages : has
  profiles ||--o{ friend_requests : "sends or receives"
  profiles ||--o{ blocks : makes
  profiles ||--o{ reports : makes
```

| Table | Who can read | Who can write |
|---|---|---|
| `profiles` | Same campus | Own name and biography |
| `user_settings` | Self | Self |
| `posts`, `post_comments` | Same campus, minus blocked people | Own, unless suspended |
| `anonymous_threads`, `anonymous_comments` | Same campus | Only through functions |
| `private.anonymous_participants` | **No client** | Only through functions |
| `conversations`, `messages` | The two members | Members, after acceptance, unless blocked |
| `friend_requests` | The two students, unless either has blocked the other | Only through functions |
| `blocks` | The blocker | The blocker |
| `reports` | No client | Reporter |
| `content_translations` | **No client** | Server function |
| `private.translation_usage`, `private.moderation_log` | No client | Server |

## Decisions worth knowing

- **Aliases.** `(thread_id, user_id)` and `(thread_id, alias_no)` are both unique. The function locks the thread row, so simultaneous joins get different numbers. The author is always 0. Numbers of deleted accounts are not reused.
- **Public anonymous tables contain no user id at all**, so no query mistake can expose one.
- **Blocks do not hide anonymous comments.** If an alias vanished after you blocked someone, you would know who it was.
- **Versions.** Changing `body` raises `version`, clears `lang` and drops cached translations, by trigger.
- **Conversations** are one-to-one, with one row per pair. Group chat would need a members table.
- **Friend requests** are one row per pair (a unique index on the ordered pair), `pending` or `accepted`. Four functions change them: `send_friend_request`, `accept_friend_request`, `decline_friend_request`, `cancel_friend_request`. Clients have no write grant on the table. Sending is refused for yourself, another campus, a suspended account or a blocked student in either direction. Repeating a send returns the existing request; if the other student already asked, the request is accepted instead. Accepting twice is harmless. Declining and cancelling delete the row (pending only), so the pair can ask again; repeating one is refused as "not allowed". Accepting is refused while blocked. Blocks hide the row from both students but do not delete it. Sending is rate limited to 10 per minute. Unfriending is not supported yet.
- **Notifications** are written only by triggers, with the caller as the actor, and read only by their owner. Withdrawing the cause (an upvote, comment, request) removes the notification, a block hides it, and one chat has at most one message notification. Close friends also get one for each other's new named posts. Alias chats create one with no actor: only the alias number and the chat's own id.
- **Notifications from anonymous discussions** (`20261229000012_anonymous_notifications.sql`). A comment notifies the discussion's author; a reply notifies only whoever was answered. Each student has at most one entry per discussion, with the latest alias and no actor. It links its owner to the discussion, in a table only the owner can read. Blocks by name do not stop it, because a missing notification would reveal who an alias is.
- **Mentions** (`20261230000017_mentions.sql`). A trigger finds `@USX2` in an anonymous comment and stores the alias numbers in `anonymous_comments.mentions`, never an account. Valid are USX0 and aliases with a visible comment in the same discussion; one's own is ignored. At most five per comment and 20 per student in ten minutes. Each mention is a notification of its own (`anonymous_comment_id`), so ordinary answers do not replace it and the one-a-minute limit does not delay it. An edit notifies only newly mentioned students; deleting the comment removes its entries.
- **Sending an anonymous comment again** after a lost answer returns the first one: the app sends a random key, kept for a day in `private.comment_keys`.
- **Live updates** (`20261229000006_live_updates.sql`). New posts, comments and anonymous discussions are announced through Supabase Realtime, under the same row-level security as reading. **Deletions are the exception:** Supabase announces them without access checks, to any signed-in client that asks. They carry only the random id of the deleted row, no text, author or campus. The app does not ask for them, so a deleted item goes away at the next refresh. The app uses an announcement only as a signal to read again, and also reads again after a lost connection and on returning to the app. `post_likes` is not announced: deletions are sent without access checks, and its key says who liked what.
- **Notifications while the app is closed** (`20261229000007_phone_notifications.sql`, `supabase/functions/push`). A notification creates a row in `private.push_jobs`; `pg_net` sends only its random id to the `push` function, which claims it once. Upvotes are left out, and an unread chat or discussion interrupts at most once a minute, counted from the last phone notification (`notifications.pushed_at`). `private.push_config.function_url` is set per project by hand; then `select private.start_push_job(null)` makes the function create its own keys. Never replace those keys: every device would have to turn notifications on again. The message to the device holds the kind of event and the notification's own random id (`20261230000021_notification_taps.sql`); the app looks the rest up as its owner. `answer_id` is the latest answer an anonymous entry stands for, and `mark_notification_read` marks only the entry that was tapped.
- **Votes** (`20261229000008_votes.sql`). One row per student and item in `private.votes`, which no client role can read; `cast_vote` is the only way in and `my_vote` returns only the caller's own. A trigger keeps the net `score` on the item, so a vote is announced like any other change to it. Someone upvoting a post notifies its author by name; downvotes, comment votes and votes on anonymous content notify nobody. Scores never hide or reorder anything. `post_likes` was copied over and is unused; a later migration can drop it.
- **Photos** (`20261229000009_photos.sql`, `supabase/functions/photos`). The bucket is private and has no write policy: only the function writes, under a random id. `private.photo_uploads` holds the uploader, for limits and attaching; `public.photos` links a photo to its item without naming anyone. A photo and its file are readable exactly when the item is. `create_post`, `add_comment` and the two anonymous functions attach the caller's own unused uploads in the same transaction. Deleting an item removes the photo rows at once. SQL cannot delete files, so `pg_cron` calls `private.sweep_photos` hourly and the function deletes files no item uses. Limits: 1 MB and 4096 px per photo, 4 per item, 40 uploads a day per student, and no uploads above 800 MB in total (the free plan holds 1 GB). A post, discussion or comment may be photos alone (`20261230000020_photo_only.sql`): its `body` is then empty. The constraint trigger `says_something` refuses an item with neither words, photos nor a sticker, once everything is attached. `my_anonymous_activity` and `my_alias_chats` say whether an entry without words has a sticker or belongs to a deleted discussion.
- **Stickers** (`20261230000018_stickers.sql`, `supabase/functions/stickers`). A comment's `sticker` says either which one of our pack it shows or only the size of a student's own picture, never which picture: the same id under a name and under an alias would link the two. Who sent which file is in `private.sent_stickers`. The function opens a picture by its comment, with the reader's own rights. A collection (`private.sticker_collection`) holds 60, with 30 uploads a day, and shares the 800 MB limit with photos. A file goes once no collection and no comment uses it.
- **Usernames and profile pictures** (`20261230000019_usernames_and_avatars.sql`, `supabase/functions/photos`). `profiles.username` is unique, lowercase and null until claimed, either with the account (`private.new_user()`, same transaction) or once through `choose_username`. A trigger refuses any later change. `username_status` is only advice. `profiles.avatar` names a file in the private `avatars` bucket; only the server sets it. Named feeds gained `author_username` and `author_avatar`; anonymous ones did not change. Apply the migration and deploy the function before publishing the app. To undo, see the top of the file.
- **Receipts and unread counts** (`20261230000022_chat_receipts.sql`). `chat_states` has one row per student and open chat, readable only by that student and written only by the server: how far they have read, and how far the other student has received (named chats only) and read. Positions are message times, so nobody learns when something was read. `confirm_delivery` and `mark_chat_read` check membership, suspension, blocks (named chats) and ending (alias chats) on every call, and ignore what is not allowed without saying so. `my_chat_summaries` gives the list its last message and unread count. Messages from before the change claim nothing.
- **Replies in chats** (`20261229000010_message_replies.sql`). `reply_to` on both message tables, with a composite foreign key, so a message can only answer one of its own chat. Deleting the answered message clears the reference. Order is `created_at`, then `id`.
- **Editing and deleting** (`20261229000011_edit_delete.sql`). `edit_content` and `delete_content` replace direct writes, which clients can no longer do. They derive the author from `auth.uid()`, for anonymous entries through `private.anonymous_participants`. An edit names the version it started from, so it cannot overwrite a newer one. The five minutes are counted from `created_at` on the server; the views return the seconds left. Deleting a post or discussion deletes its comments. A comment with replies becomes an empty placeholder (`deleted_at`), removed with its last reply. A discussion that led to an accepted alias chat stays as an empty row that no client can read, because the chat belongs to its two students. The conversation row is locked first, so a deletion and a new reply take turns.
- **Alias chats** (`private.alias_chats`, `private.alias_messages`, `private.close_friend_asks`). A student asks an alias of a discussion to chat; if accepted, both chat while seeing only aliases and the start of the discussion. Either may then ask to be close friends. Only when both have asked is a `friend_requests` row created and a name returned. No client role can read these tables; nine functions derive the caller from `auth.uid()`. Requests are limited to 20 a day and messages to 40 a minute.
  - A declined request, and one to or from someone blocked by name, look like an unanswered request.
  - A block, in either direction, hides chat and close friend requests that were already waiting, from the chat list and from notifications (`20261229000013_hide_blocked_requests.sql`). Unblocking shows them again. The rule looks the students up on the server and tells the reader nothing about them.
  - Blocking by name does not affect an open alias chat, because its vanishing would reveal who it was. `end_alias_chat` stops it, for good in that discussion.
- **Private anonymous activity.** `public.my_anonymous_activity()` (migration `20261229000004`) returns the caller's own anonymous threads (alias 0) and comments, newest first, at most 100, with the public text of the discussion they belong to. It takes **no arguments**: the caller is `auth.uid()` and nothing else, so there is no way to ask about another student. It is `security definer` with `search_path = ''`, raises "not allowed" without a signed-in caller, has execute revoked from `public` and `anon` and granted only to `authenticated`, and has no helper function a client can run. It returns no account id, alias number or email. `private.anonymous_participants` still has no client grant and no view over it. Own posts and comments need no new function: they use the existing tables and their access rules, filtered to the caller.
- **Column permissions** stop clients from setting authors, versions, dates or languages.

## Later

Unfriending, announcements, events, media, marketplace, orders, moderator roles. Each new kind of text needs a value in `content_type`, the version trigger, and a line in `translation_source` and `store_translation`.
