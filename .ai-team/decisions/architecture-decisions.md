# Architecture decisions

**Accepted** means the owner asked for it or approved it. **In use** means it is in the code but was the developer's choice, open to the reviewer's challenge. **Proposed** means nobody may rely on it yet. Never delete an entry; mark it superseded and link the new one.

## Accepted

| ID | Decision | Basis |
|---|---|---|
| AD-01 | Flutter and Dart, one codebase for Android, iOS and web | Master brief |
| AD-02 | Riverpod for state, GoRouter for navigation | Master brief |
| AD-03 | Backend-independent repositories over a PostgreSQL-compatible model | Master brief |
| AD-04 | Supabase evaluated first; China-hosted options reviewed before production | Master brief |
| AD-05 | Aliases per discussion, assigned atomically on the server | Master brief |
| AD-06 | Six interface languages, English as default and fallback | Localization brief |
| AD-07 | Content translation is separate, on demand and cached, and never replaces the original | Localization brief |
| AD-08 | No paid dependency without comparison and approval | Localization brief |
| AD-09 | The product is named Campus Connect | Owner's choice |
| AD-10 | GitHub is the shared workspace. Neither agent merges to `main` or deploys | Workflow brief |
| AD-20 | Claude runs on the owner's subscription. No Anthropic or OpenAI API billing | Automation brief |
| AD-21 | ChatGPT reviews from the owner's existing conversation, not from GitHub Actions. The owner starts each review | Automation brief, review F2 |
| AD-24 | Only the owner merges. An approval by the reviewer is advice, not a merge | Review F4 |
| AD-27 | The inactive automation may be merged before the supervised test. The test must pass before the automation is used for anything else | Owner, 29 December 2026, answering F2 of the review of attempt 3 |
| AD-28 | The automation stays switched on, also between runs. The supervised test still comes before any other task | Owner, 29 December 2026. Replaces "off until the test passes" in AD-27 |

## In use

| ID | Decision | Reason |
|---|---|---|
| AD-11 | Access rules live in the database, not the app | One place to enforce them, whatever client is used |
| AD-12 | The app sends a content reference for translation, not text | Permissions and caching stay on the server |
| AD-13 | External engines refuse private messages by default | Privacy |
| AD-14 | Unconfigured builds show a setup screen, and development data shows a banner | Invented data cannot pass for real |

## Proposed

| ID | Proposal | Needs |
|---|---|---|
| AD-15 | Self-hosted LibreTranslate as the first engine | Superseded on the web by AD-29. Mobile: quality test, server cost approval |
| AD-29 | Translate on the reader's device on the web, with Mozilla's Bergamot engine and hash-pinned language files | Technical review, scoring by native speakers |
| AD-30 | Emailed links use the implicit flow, so they work in another browser or on another device | Technical review |
| AD-31 | Alias chats: aliases until both ask to be close friends. The owner chose the two steps on 29 December 2026 | Technical review of the privacy rules |
| AD-32 | Closed-app notifications with standard Web Push from our own function, no Firebase or other account. The function runs without JWT checking because a single-use random job id is the only input with any effect | Technical review of the function and its keys |
| AD-33 | Votes replace likes. Voters stay private; existing likes became upvotes | Technical review of the vote rules |
| AD-34 | Photos sit in a private bucket only the server writes to; metadata is removed on the device and again on the server. Text stays required | Technical review of storage and anonymity |
| AD-35 | Students edit and delete only through two functions, not by writing to tables. Accepted alias chats survive the deletion of their discussion | Technical review; whether reports should keep a copy of the reported text |
| AD-36 | Anonymous discussions create notifications, by alias only and regardless of blocks. This reverses the earlier choice to leave them out | Privacy review (issue #33) |
| AD-37 | Mentions in anonymous discussions are read out of the text by the server; the app never names a recipient. They have their own notification, which ignores blocks and must ignore any future mute, because its absence would reveal who an alias is. Mentioning the alias of a deleted account looks like any other mention | Issue #41 |
| AD-38 | An author cannot delete a reported item, or a post or discussion with a reported answer, until the report is resolved. No copies are kept; moderation tools come later | Owner, 30 December 2026 (issue #28) |
| AD-40 | Post colours come from the post's id alone. The flag on a post opens Report directly, so Message, Add friend and Block for its author sit behind the name | Owner and reviewer approved the design on 30 December 2026 (issue #30); this build awaits review |
| AD-41 | Each section has one colour, defined in the theme and used by its header and tab. Phone pages scroll under a floating tab bar and leave room for it | Direction approved by owner and reviewer (issue #30); this build awaits review |
| AD-42 | Own stickers are opened by comment, never by file, so a picture used under a name and under an alias cannot be matched by its id. Stickers belong to comments only; emoji stay on the keyboard | Technical review (issue #52) |
| AD-43 | On iPhones and iPads a small script (`web/keyboard/keyboard.js`) undoes the browser's own push of the page when the keyboard opens, because the app already makes room for it. It acts only while a text field is in use. Every page is tested on 13 screen sizes with the keyboard open | Technical review; a check on a real iPhone |
| AD-44 | Usernames are null until claimed, instead of a placeholder, so no made-up name can be shown. The app is locked until the claim is confirmed. Usernames of deleted accounts are never given out again. Profile pictures have their own bucket and upload log, apart from photos | Owner's rules of 30 December 2026 (issue #49); technical review |
| AD-45 | A phone notification carries only its own random id. The app resolves it after sign-in, under row-level security, and one function decides where each kind leads, for the phone and the list alike | Technical review (issue #61) |
| AD-46 | Receipts are positions in a table only their owner can read, sent over the existing live updates. Alias chats show sent and read, never delivered, because delivery is confirmed for all chats at once. No presence and no times | Rules agreed with the reviewer (issue #64); this build awaits review |
| AD-47 | Chat photos reuse the private photo storage. Both kinds of chat are recorded alike, and an alias chat warns that a photo can show who someone is. Photos download only when the reader scrolls near them | Asked for by the owner (30 December 2026); awaits review |
| AD-48 | Voice messages are converted on the device to one simple format of our own (IMA ADPCM), because browsers record in different formats and older iPhones cannot play some of them. It needs no server conversion, no library and no paid service, and carries no details about the device | Asked for by the owner (30 December 2026); awaits review |
| AD-49 | A chat theme is personal: only the student who chose it sees it, so it needs no agreement and tells the other side nothing. Drawn by the app from names, without pictures to download | Asked for by the owner (30 December 2026); awaits review |
| AD-50 | "Typing" is one time on the other student's own chat row, so the access rules that already protect that row protect it too. No separate live channel to secure | Plan approved in issue 64; the code awaits review |
| AD-52 | The admin page is part of the app; the database decides who gets its data, from a table that no client can write. Sign-in times are given to the hour, because exact ones could show who wrote an anonymous post | Issue 74; the code awaits review |
| AD-51 | Interests are keys from a fixed list in a column of `profiles` that no client can select. A function gives them to the owner and accepted close friends only. No free text, no guessing, never in anonymous content | Changed after the review of pull request 76; awaits another review |
| AD-53 | A block by name decides once, when an alias sends something, whether it arrives; it never changes what is already visible. The server key can read translations only | Issue 77; the code awaits review |
| AD-54 | Groups: all tables closed, access through functions only. Anonymous entries name a persona (one account in one group), never an account; the alias belongs to a persona and a day in China, and an entry keeps the alias of its day, so that old entries do not connect the names of different days | Issue 88, changed on this point by the owner on 2 January 2027; the code awaits review |
| AD-55 | Group notifications: one entry per post and reader, holding the alias of the day on the anonymous side and ignoring blocks there. The group's name is copied into the entry, because the groups table is closed to clients. Invitation notifications are limited per pair of people, counted apart from the invitations, so that withdrawing one cannot reset the limit | Asked for by the owner on 2 January 2027; the code awaits review |
| AD-57 | Search is four database functions that decide themselves what the caller may find; the app filters nothing. Private groups, private messages, campus-wide anonymous discussions and accounts behind aliases are never results. Being found by name is the student's own choice (`user_settings.findable`), on by default. AD-56 is group QR codes (#92) | Asked for in issue #30 on 2 January 2027; the code awaits review |
| AD-16 | Task state travels on the task branch, one task at a time | Infrastructure review |
| AD-17 | Claude gets read-only access; a job without AI publishes its output | Infrastructure review |
| AD-18 | ~~A dedicated GitHub App for publishing~~ | Superseded by AD-22 |
| AD-19 | At most three attempts, then escalate | Infrastructure review |
| AD-22 | Publish with the workflow's own short-lived token. No GitHub App, including Claude's, whose permissions cannot be reduced | Infrastructure review: this differs from the brief, which asked for the App |
| AD-25 | The job with Claude's token runs no project code. Claude gets no shell; a separate job runs the checks | Second review: answers F1 |
| AD-26 | No required GitHub approval while there is one owner, because authors cannot approve their own pull requests | Second review: answers F4 |
| AD-23 | Merging a task pull request is the go-ahead, because `main` only accepts pull requests | Infrastructure review |

## Open

Student verification, final production backend, hosting inside China, data retention periods. See [project context](../PROJECT_CONTEXT.md).
