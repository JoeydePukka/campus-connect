# Security and privacy

## What "anonymous" means here

Students see only an alias that differs in every discussion. The server can link an alias to an account, so abuse can be dealt with. **Never call the app untraceable.** Anyone with full database access could read the link, so keep that to one or two people.

`suspend_anonymous_participant` lets a moderator stop an abuser by thread and alias without being shown who it is, and logs it. There is no feature for revealing identities, on purpose.

## Who can connect an account with an alias

| Who | Can | Cannot |
|---|---|---|
| Student | See their own aliases, and aliases as such | Read the link for anyone else. Names appear only after both sides of an alias chat ask for it |
| Moderator (today: whoever may run `suspend_anonymous_participant`) | Suspend the account behind an alias of one discussion. The suspension covers the whole app | Learn whose account it was: the function returns nothing, and the server key cannot read who is suspended |
| Admin of the admin page (issue 74) | See accounts and sign-in times to the hour, once released | Read aliases, anonymous activity or chats: an admin is an ordinary student to every other part of the database |
| Holder of the server key (the server functions) | Call the few functions made for it; read cached translations, which include the text of anonymous posts but no author | Read any table that names an account |
| **Owner of the Supabase project or database** | **Read everything, including the link** | Nothing prevents it |

**Where the link exists:** `private.anonymous_participants`, and indirectly `private.alias_chats`, `alias_messages`, `close_friend_asks`, `votes`, `comment_keys`, the upload and sticker tables, and `public.notifications` (whom an anonymous answer was sent to). No role of the app can read the private ones; a student reads only their own notifications.

**Supabase's own logs** also connect the two. For each request they keep the account, network address, time and the name of the function called. Next to the time of an anonymous comment, that can show who wrote it. Only the project owner sees them. They cannot be switched off from here, and Supabase decides how long they are kept. Database backups contain the link as well. They are encrypted and stay on the owner's computer: [`BACKUPS.md`](BACKUPS.md).

**What is recorded:** every suspension by alias, in a log that can only grow. The moderator's name in it is what the caller typed, not proven. **Reading the link directly as the database owner is not recorded**, and the owner could remove the log's protection.

**What can still give someone away:** what they write, their voice or photo, posting under both names at the same moment, or an alias going silent when an account is suspended or deleted. The app cannot prevent these.

If a block stands and both sides of an alias chat ask to be close friends, no names appear. Someone who agrees and sees nothing happen can conclude that a block stands between the two. That is kept on purpose: showing the name of a student to someone they have blocked would be worse, and the other side had asked to be known.

A stricter separation, where no single person could read the link, is described in `docs/IDENTITY_CUSTODY_PROPOSAL.md`. It is not built.

## Alias chats and close friends

A block by name decides once, when a request is sent, whether it arrives. Blocking or unblocking later changes nothing that is already visible from an alias, because a change would tell who the alias is.

Two aliases can chat privately without learning each other's name. Names appear only if both later ask to be close friends, after a warning that this cannot be undone. The server returns no name or account id before that, and refusals and blocks are never revealed. Students can still give themselves away by what they write.

Answers in an anonymous discussion notify its author and the person answered, by alias only. Someone looking at an unlocked phone's notification list can therefore see which discussions its owner takes part in, as in My activity.

Mentions (`@USX2`) work the same way. The server finds them in the text and never tells the writer whether anyone was reached. On a lock screen a mention says only "Someone mentioned you". Mentions exist only in anonymous discussions, so that sentence does tell someone who knows the app that its owner took part in one, though not which.

Each alias has a colour worked out from the discussion's id and the alias number. It carries no information about the account, and changes from one discussion to the next.

Alias messages are private: like other messages, only the two students can read them in the app. Someone with full database access could.

## In place

- Row-level access rules on every table, tested, including attempts to read across campuses, forge authors and read other people's messages.
- Senders see whether a message was delivered and read, but no times, no "online" and no "last seen". Alias chats never show "delivered": an app confirms all chats at once, so two aliases changing together would reveal one student. Opening a chat still tells its sender that it was read; there is no switch to turn that off.
- Messages only after the other person accepts; blocking stops messages and hides posts in both directions.
- Reports, write limits against spam, suspension.
- No keys in the app beyond Supabase's publishable one. Translation keys stay on the server.
- On the web, translation happens on the reader's device and the text is not sent anywhere. Through the server, it follows the original's permissions and private messages stay on our own engine.
- Deleting an account in the database removes its posts, comments, messages and alias links. **Anonymous threads and comments stay**, no longer linked to anyone: say this in the privacy notice, or change it.
- Students delete their own posts, comments and anonymous entries at any time. The text, votes, photos and notifications go at once; photo files within about two hours. **While a report is open, its author cannot delete the item**, nor the post or discussion it belongs to (`20261230000016_report_lock.sql`, owner's decision). The refusal tells the author that something there was reported, never by whom. Everyone else gets the same answer as for any item that is not theirs. Otherwise the text of a deleted item is not kept. Still open: an edit within the first five minutes replaces reported text, deleting the whole account removes it, a report disappears with the account of whoever made it, and reports are resolved by hand on the server until there is a moderation screen.
- Only an email, display name and username are collected. No student ID documents.

## Emailed links

Sign-up and password links use Supabase's **implicit** flow for the whole app, not PKCE.

- **Why:** students often ask on one device and open the email on another, or in the mail app's own browser. PKCE keeps a secret in the browser that asked, so such a link would fail. The client library has one flow setting, and with PKCE it refuses the other kind of link, so this cannot be limited to password links.
- **The cost:** opening the link is enough to sign in, whoever opens it. With PKCE it would also take the browser that asked. A link works once and expires, and the session arrives after the `#` in the address, which browsers do not send to the web host. The app then removes it from the address.
- **Unchanged:** signing in with a password, and keeping a session between visits.

## Before real users

- [ ] Email verification on, and decide how to confirm someone is a USX student. **Anyone who signs up currently joins USX.**
- [x] Password reset: the page never says whether an address has an account
- [ ] In-app account deletion
- [ ] A privacy notice and community rules in six languages, naming where data is stored
- [ ] Someone responsible for reading reports, and a simple tool for it
- [ ] Retention periods for reports and logs
- [ ] A tested backup and restore

## Legal review needed

This is a list of questions for a qualified adviser, not legal advice. A public social platform for people in mainland China raises:

- **Personal information law (PIPL):** consent, and storing data outside China.
- **ICP filing**, and possibly licensing, for hosting or app distribution in China.
- **Real-name registration and content moderation duties** for services where users post, which also bear on anonymous discussions.
- **University approval** to recruit students or use its name.

Settle these before a public launch, and get the university's view before the beta. Hosting overseas does not automatically avoid them.

## Notifications while the app is closed

- **On the lock screen:** only the kind of event, such as "New message". Never a name, any content, or that a chat or comment came from an anonymous discussion. The device also receives the notification's own random id, which is not shown. It opens nothing without its owner's sign-in: the server finds no such entry for anyone else, and the app then opens the ordinary list.
- **Who carries them:** the browser maker's service (Google, Apple, Mozilla or Microsoft). The text is encrypted for the device, so the service sees only that something was sent to it, and when.
- **Stored:** each device's address and encryption keys, in the private schema, at most ten per student. Removed when the student turns notifications off, signs out, deletes the account, or the browser reports the address gone.
- **Signing out:** a device belongs to the sign-in that registered it (`20261229000014_devices_follow_sessions.sql`). The server checks that this session still exists before every send, and removes the device if not. So signing out anywhere, or a session ending while the app is closed, stops notifications even if the app never says so. The app also switches the browser off whenever it finds itself signed out.
- **Signing in again:** the browser remembers which student turned notifications on (`push_wanted_by`, an account id kept only on that device). The same student gets them back after signing in, if the browser still allows it. Another student does not, nor someone who turned them off.
- **The sender's private key** was created by the function and is stored unencrypted in `private.push_config`, readable only by the database owner and, through a claimed job, the function.

## Usernames and profile pictures

- A username is claimed once and is permanent; the database refuses every later change. Those of deleted accounts are kept, without a link to the person, so that nobody can take over someone's name.
- The app never makes a username up. For a student who has not claimed one, others see only the display name. The app lets them do nothing until the server confirms their claim.
- Accounts whose email was never confirmed keep their username. There is no automatic release; a wrongly held one needs a person to look at it.
- Anyone can ask whether a username is free, because sign-up needs it. The answer is only available, taken, not allowed or busy. Requests are counted per minute by a hash of the network address that changes every minute, and deleted after ten minutes.
- Profile pictures are in their own private bucket. A file opens only for students who can read that profile. It has a random name, new with every picture, and nothing readable says who uploaded a file. A replaced or removed picture closes at once and is deleted within about two hours.
- Metadata is removed on the device and again on the server.
- Anonymous views, functions and notifications have no username or picture, and a test compares their exact columns.
- Profile pictures are not scanned for harmful content, and there is no way to report one on its own yet.

## Stickers

- A student's collection is private: nobody else can list, open or send from it. Others see one picture at a time, in a comment they may read.
- Pictures are redrawn on the device (at most 320 pixels, one frame) and rebuilt on the server, as photos are. The bucket is private and only the function writes to it.
- A comment with an own sticker does not say which picture or whose it is, for named comments too. Someone who recognises the picture can still guess, so the app warns before it is sent anonymously.
- A sticker follows its comment: the same readers, blocks, reports, and rules for deletion. Removing one from the collection does not change comments already sent. An unused file goes within about two hours.
- Stickers are not scanned for harmful content. Reporting works on the comment.

## Photos

- The browser redraws a photo smaller before sending it, which drops location and camera data. The server does not rely on that: it rebuilds the file from only the parts needed to draw the picture, and refuses anything that is not a whole JPEG.
- File names are random, and neither the file nor its record says who uploaded it. As with aliases, an internal table does, for limits and moderation. Deleting an account removes that link; its anonymous photos stay with the discussion.
- An upload is counted while it arrives and cut off at 1 MB, whatever size it claims to be.
- Nothing is public. Each download is checked against the student's right to read the post, so campus and blocking rules apply. A copy may stay in the browser cache of someone who already saw it.
- What a picture shows can still identify someone. The app says so before an anonymous photo is published.
- Photos are not scanned for harmful content. Reporting works on the post or comment they belong to.
- Photos in a chat can be opened only by its two students. Whoever ends an alias chat can no longer open its photos; the other student still can, as with its messages. A chat photo cannot be reported by itself, only the student or alias who sent it. Chat photos count towards the same daily limit and storage as other photos.

## Voice messages

- Nothing is uploaded until the student has recorded, could listen, and sends. The microphone is off again as soon as recording stops, and recording stops when the chat or the app goes out of sight.
- The browser turns every recording into bare sound (16 kHz, one voice). The format has no place for a device, date or location, and the server refuses anything else.
- Only the two students of a chat can open its recordings, under the same rules as chat photos. File names are random, and no readable row says who recorded one.
- **A voice can identify someone.** An alias chat says so while recording and before sending. The voice is not changed.
- Recordings are not listened to, transcribed, translated or scanned. Reporting works on the student or alias who sent them.

## Typing

- Only the other student of that one chat sees it. It carries no text, keeps no history and does not say whether someone is online.
- After a block in a named chat, or the end of an alias chat, it stops without a word. A block by name changes nothing in an alias chat, because the silence would tell who the alias is.

## Groups

**Who sees what.** Members see who else is in the group. On the Official side they see who wrote something. On the Anonymous side nobody in the group does, including its owner, admins and moderators: they can remove an entry, and the answer holds the alias of the day of writing and no account or lasting identifier. Roles in a group give no rights anywhere else. Whoever can read the database itself can still connect an account with its entries, as with anonymous discussions; only the link per group is stored.

**Invitation-only groups** give the same answer as groups that do not exist: in search, by address, through every function and when reporting. An invitation is for one account, so a forwarded address is of no use. Group admins see usernames, never email addresses. They are not told that an invitation was declined, or that a block holds it back.

**Who may create them.** An invitation-only group can pass for a real class, so only accounts in `private.restricted_group_creators` can create one; the database refuses everyone else. Owning a group, a role in one, or being an admin of the admin page does not give this right, and the right gives nothing else. Any student can create public groups, five a day. Given and taken by hand in the SQL editor:

```sql
insert into private.restricted_group_creators (user_id)
select id from public.profiles where username = 'the_username' returning user_id;
```

To take it away: `delete from private.restricted_group_creators where user_id = (select id from public.profiles where username = 'the_username');`. Groups made before stay. An owner can pass a group on to a member without this right, who can then manage that group but create no other.

Still possible: a public group with the name of a class. Names are not checked; students can report posts, but not yet a group itself.

**What the daily alias does not protect.** It is no promise of anonymity.
- Entries keep the name of the day they were written (owner's decision, 2 January 2027; issue 88 first asked for the current one). With the current one, an old entry would have shown which name of yesterday and which of today are one person. Names that entries in the group still show are not given out again.
- Within one day all anonymous entries of one person in a group carry the same name, so others can see that one person wrote them, then and later.
- In a small group, writing style, details, screenshots and the time of an entry can give someone away. Times are shown to the minute.
- A group with two members has no anonymity. The app says that small groups can give you away; it does not enforce a minimum.
- An answer on the Anonymous side notifies by alias only, on the lock screen without saying that it is anonymous or from a group. It arrives at once, so its receiver learns the time more exactly than the minute that the group shows. A block does not stop it, because a missing notification would reveal who an alias is. The entry links its owner to their own anonymous post, in a table that only they can read, as for anonymous discussions.

**Blocks** hide named entries only. If they hid anonymous ones, blocking people one by one would show who is who.

**Reports** go to the same place as all others. Reported entries stay stored when a moderator removes them or the group is deleted. **Follow-up requirement: there is no screen for platform moderators yet**, so reports from groups have to be read on the server. That screen must show the reported entry and the reason, be open only to platform moderators, record each look, and not name the author of an anonymous entry. Group admins must not get the author as a way around it.

## Admin page

**What an admin sees:** email, username, when the account was made, the latest sign-in, and a list of sign-ins. No account ids, messages, posts, addresses or devices, and nothing that links an account to an alias. Times are rounded down to the hour in the database: exact ones, next to the times of anonymous posts, could show who wrote them.

**Telling students:** Settings no longer explains this page; the owner had the text removed on 2 January 2027. Until a privacy policy exists, the app does not say who can see an account's email and sign-in times. Open requirement before a wider launch.

**Which sign-ins:** every new session from the moment migration 29 runs, for 90 days. Before that there is no history: only the sessions that were still open could be copied, and the page marks them as incomplete. Opening the app while still signed in is not a sign-in. Failed attempts are not available.

**Live users:** two numbers, online now (last two minutes) and active in the last 15 minutes. The app of every signed-in student says once a minute that it is open, while it is in sight. `private.presence` holds one time per account; no role can read it, admins included, and a row older than 15 minutes counts nowhere and is deleted by the next signal. Students see nothing of it.

**The admin account is separate and unseen.** Students cannot find its profile, and it cannot post by name, like, message or add friends. An account that has done any of these is refused as admin. Posts for everyone come from `@campusconnect`, an ordinary account without special rights. New usernames containing "campusconnect" are refused.

**Adding an admin.** Make a new account with its own email, used for nothing else. Then, once, in the SQL editor of the Supabase project, with its username in small letters and without the @:

```sql
insert into private.admins (user_id)
select id from public.profiles where username = 'the_username' returning user_id;
```

One row must come back. Then open Settings in the app again. To take the right away: `delete from private.admins where user_id = (select id from public.profiles where username = 'the_username');`. It works at once. Nothing in the app can do either.

**Protection:** an admin's password now also opens this list, so it should be long and used nowhere else. Each look is recorded in `private.admin_log`, without the search words.

## Interests

- Empty until the student chooses. Nothing is guessed from what someone writes.
- Only the student and their accepted close friends can read them. The database enforces it: the column is granted to nobody, and `profile_interests` checks the friendship, blocks, the campus and suspension. Everyone else gets the same empty answer as for someone who has chosen none.
- The biography is wider: the app shows it to close friends, but any signed-in student of the same campus can read it through the database, also after a block. That is the policy from the first migration, unchanged.
- No view or function for anonymous discussions or alias chats returns them: a rare mix could show who someone is.

## Search

The server decides what can be found (`20270102000035_search.sql`); the app filters nothing. `supabase/tests/search.test.ts` checks each line here.

- **People** of the same campus by name or username. Not found: students who switched off "Show me in search" in Settings, anyone who blocked or was blocked by the reader, suspended accounts, accounts without a username, and administrators.
- **Groups**: public ones only. Invitation-only groups never appear, not even to their members, nor does a group that removed the reader.
- **Posts** run with the reader's own rights, so the rules of the feed apply.
- **Topics** only in groups the reader is in at that moment. An anonymous topic comes with the alias it was written under, its time to the minute and no account, also for the group's owner. As in the group, a block does not hide it, because its absence would tell who wrote it. Neither an alias nor its author's name finds it.
- **Never searched:** private messages, and the campus-wide anonymous discussions.
- Less than two letters finds nothing, so an empty search does not list everybody. One Chinese character is enough.
- Recent searches stay on the device, tied to the account; they are not sent or stored anywhere else.

Limits to know about:
- "Show me in search" is about search. A hidden student's posts are still found by their words, a friend still sees them when choosing people for a group, and someone who knows the exact username can still invite them to one.
- As before this change, a signed-in student with technical skill can read the public part of profiles on their campus directly from the database, without search. The switch does not change that.
