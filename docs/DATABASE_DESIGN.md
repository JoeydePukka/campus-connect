# Database design

PostgreSQL. The source of truth is `supabase/migrations/20261229000001_mvp.sql`; `supabase/tests` runs it on real Postgres.

```mermaid
erDiagram
  campuses ||--o{ profiles : has
  campuses ||--o{ posts : has
  campuses ||--o{ anonymous_threads : has
  profiles ||--|| user_settings : has
  profiles ||--o{ posts : writes
  posts ||--o{ post_comments : has
  post_comments |o--o{ post_comments : "replied to by"
  posts ||--o{ post_likes : has
  anonymous_threads ||--o{ anonymous_comments : has
  anonymous_threads ||--o{ anonymous_participants : "private mapping"
  profiles ||--o{ anonymous_participants : "private mapping"
  profiles ||--o{ conversations : "requests or receives"
  conversations ||--o{ messages : has
  profiles ||--o{ blocks : makes
  profiles ||--o{ reports : makes
```

| Table | Who can read | Who can write |
|---|---|---|
| `profiles` | Same campus | Own name and biography |
| `user_settings` | Self | Self |
| `posts`, `post_comments`, `post_likes` | Same campus, minus blocked people | Own, unless suspended |
| `anonymous_threads`, `anonymous_comments` | Same campus | Only through functions |
| `private.anonymous_participants` | **No client** | Only through functions |
| `conversations`, `messages` | The two members | Members, after acceptance, unless blocked |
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
- **Column permissions** stop clients from setting authors, versions, dates or languages.

## Later

Friend requests and friendships, notifications, announcements, events, media, marketplace, orders, moderator roles. Each new kind of text needs a value in `content_type`, the version trigger, and a line in `translation_source` and `store_translation`.
