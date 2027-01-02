# Campus Connect · USX

*One platform. Every campus.* A multilingual student community app for Android, iOS and the web, starting with students at Shaoxing University. It is a student project and not an official university service.

**Status: foundation, not ready for real users.** No server has been created yet. See [what works](#what-works-today).

## Technology

| Part | Choice |
|---|---|
| App | Flutter 3.50, Dart 3.14, Material 3, one codebase for Android, iOS and web |
| State and navigation | Riverpod, GoRouter |
| Backend (first choice, replaceable) | Supabase: PostgreSQL with row-level security, accounts, live messages, server functions |
| Content translation | On the web, Mozilla's Bergamot engine in the reader's browser. For mobile, a server function for LibreTranslate or Azure (not deployed) |
| Languages | English, French, Arabic, Simplified Chinese, Spanish, Portuguese |

Screens depend on interfaces, never on Supabase directly, so the backend can move to a China-hosted one. The database, not the app, enforces who can read what. More in [Architecture](docs/ARCHITECTURE.md).

## Run it with development data

You need Flutter 3.50.4 or later.

```
flutter pub get
flutter run -d chrome --dart-define-from-file=config/fixtures.json
```

Any email and an 8-character password will sign you in. A green banner marks the data as invented; nothing is saved. Without a configuration file the app shows a "not configured" screen.

## Connect a real backend

1. Create a Supabase project (free tier) and install the Supabase CLI.
2. `supabase link`, then `supabase db push` to apply `supabase/migrations`.
3. For translation in the mobile apps only: start LibreTranslate with `deploy/libretranslate/docker-compose.yml` on a server the function can reach over HTTPS.
4. Copy `supabase/functions/.env.example`, fill it in, load it with `supabase secrets set --env-file`, then `supabase functions deploy translate`.
5. Copy `config/supabase.example.json` to `config/supabase.local.json`, add the project URL and *publishable* key, and pass that file to `--dart-define-from-file`.

Never put the service-role key or a translation key in `config/`: everything there ships inside the app.

## Check your changes

```
flutter analyze
flutter test
cd supabase/tests && npm install && npm test
```

The backend tests need Node 24 or later. They run the real migration on an embedded PostgreSQL, so no server is needed.

| Check | Last result (29 December 2026) |
|---|---|
| Flutter analyzer | No issues |
| App tests | 35 passed |
| Database access rules | 11 passed |
| Translation server logic | 9 passed |
| Web release build | Built and tried in a browser |
| Android release build | **Not yet completed** |
| iOS build | Not attempted; needs a Mac |

## Build

```
flutter build web --release --no-web-resources-cdn --dart-define-from-file=config/supabase.local.json
flutter build apk --release --dart-define-from-file=config/supabase.local.json
```

`--no-web-resources-cdn` matters: without it the page loads its engine from Google servers, which are unreliable in mainland China.

If the Android build stops with "did not install NDK", install it once from Android Studio (SDK Manager → SDK Tools → NDK 28.2.13676358). The APK is signed with Flutter's debug key until you set up your own. iOS needs a Mac with Xcode and has not been built.

## The public web app

<https://mycampusconnect.app/>, served by GitHub Pages from the `gh-pages` branch, which holds only build output. Always publish with this command, never by copying `build/web`:

```
node tool/publish_web.mjs <folder with a checkout of gh-pages>
```

It builds from the current commit, gives the build its own addresses and version, removes source maps, refuses anything incomplete, and commits to that checkout. Pushing the commit publishes it. Open apps then offer the new version. A build published any other way has no version, and open apps would not notice it.

**First time only:** the version students had before this feature cannot show the notice. They may have to close and reopen the app, or wait ten minutes and refresh.

It opens in mainland China without a VPN, but the first visit is slow there: 25 to 60 KB/s when measured on 29 December 2026.

## Email

Supabase's own email reaches only members of the Supabase organisation, so the live project sends through a Gmail account (custom SMTP, entered by the owner in the Supabase dashboard, never in this repository). Site URL is the public address above, which is where confirmation and password links lead.

**Confirming a new account** works with the code in the email, typed in the app, or with its link. The code is needed because Gmail does not let people open links in its spam folder. The text of the email is in [docs/EMAIL.md](docs/EMAIL.md) and is entered in the Supabase dashboard by the owner, before this version of the website.

Links use the implicit flow, so they also work in another browser or on another device than the one that asked for them.

## What works today

| Area | With development data | With Supabase |
|---|---|---|
| Six-language interface, Arabic right-to-left | Working | Same code |
| Sign-up, sign-in, language saved to account | Simulated | Sign-up, email confirmation and sign-in used live by the owner; language saving not checked |
| Feed, comments, replies, upvotes and downvotes | Working | Database rules checked on the live project with temporary students; app screens not yet tried live |
| Photos in posts, comments and anonymous discussions | Working on the web | With or without words. Location and camera data removed on the device and again on the server. The installed Android and iOS apps show photos but cannot add them yet. No signed-in upload tried live yet |
| Stickers in comments and replies | Working on the web | Named and anonymous, alone or with text; not in posts, new discussions or messages. Twelve of our own, plus up to 60 from the student's pictures. The installed Android and iOS apps show and send stickers but cannot add new ones yet |
| Permanent @usernames, editable names and profile pictures | Live on the web | No real sign-up with a username, nor picture upload, tried yet. Pictures can be added on the web only, like photos |
| Edit and delete own posts, comments and anonymous entries | Working | Editing for five minutes after posting, enforced by the server. Not tried by two signed-in students yet |
| Anonymous discussions, per-thread aliases | Working | Database rules checked live; starting a discussion used in the app, comments not yet |
| Conversation requests and messages | Working | Database rules checked on the live project with temporary students; app screens not yet tried live |
| On-demand translation | Prepared sentences only | Web: works in the browser, all 30 directions run. Mobile: not available, no server engine deployed |
| Report and block | Simulated | Database rules tested, app link not run live |
| Chat list with last message, time and unread count; ticks for sent, delivered and read | Built, not live | Needs migration 22 first. Alias chats never show delivered. Not tried with two real phones |
| Photos in private and alias chats | Built, not live | Needs migration 23 first. Not tried on a real phone. Like other photos, they can be added on the web only |
| Voice messages in private and alias chats | Built, not live | Needs migration 24 and the photos function first. Recorded and played in a desktop browser with a simulated microphone; not tried on a real phone. Web only |
| Chat themes | Built, not live | Needs migration 25 first. Eight looks, chosen per chat, seen only by the student who chose |
| "Typing…" in chats | Built, not live | Needs migration 26 first. Not tried between two real phones |
| Group chat in Messages: an Official and an Anonymous side in every group, photos, replies, voice messages on the Official side, mute; earlier group posts become Topics | Built, not live | Needs migration 34 and the `push` function deployed again, both before the app. Not tried on real phones |
| Groups: one membership, an Official and an Anonymous side | Working | Live on the web since 2 January 2027; database rules checked there, not yet tried on a phone. Public groups, and invitation-only groups that only approved accounts can create. No photos, votes or translation in topics yet |
| Notifications from groups: invitations, comments and replies | Working | Live on the web since 2 January 2027; not yet tried on a phone |
| Admin page: accounts and sign-ins | Built, not live | Needs migration 29, then one statement by the owner to add the first admin |
| Interests on the profile (up to six, from a fixed list) | Built, not live | Needs migration 27 before the website |
| Chat screen: messages in order, your own on the right, hold or click a message to reply, translate or copy | Working | Tried in a browser with sample data at phone width; reply rules checked on the live database; not yet tried on two phones |
| Alias chats (tap USX0 in a discussion, chat without names, later become close friends) | Working | Database rules checked on the live project with temporary students; app screens not yet tried live |
| Close friend requests (tap a name on a post, accept, decline, cancel, list) | Working | Database rules checked on the live project with temporary students; app screens not yet tried live |
| Notifications (comments, replies, upvotes, friends, chats, close friends' posts) | Working | Database rules checked on the live project with temporary students; app screens not yet tried live |
| Notifications from anonymous discussions (a comment for the author, a reply for whoever was answered; alias only) | Working | Live since 29 December 2026 and checked there with a stand-in device; not yet seen on a real phone |
| `@USX2` mentions in anonymous discussions, with suggestions and a notification that leads to the comment | Working | Live on the web since 30 December 2026 |
| Live updates: posts, comments, anonymous discussions, chats and the bell change without a refresh | Working in automated tests | Live database announces the changes; not yet watched on two devices. Scores are announced too. |
| A tapped notification opens the exact post, comment, discussion or chat | Covered by automated tests | Live on the web since 30 December 2026. Not yet tried on a real phone |
| Notifications while the app is closed (web) | Sending checked end to end on 29 December 2026 with a test client on Mozilla's live service | Not yet tried on a real phone. iPhone and iPad: only after Add to Home Screen. Chrome uses Google's service, which did not answer from Shaoxing without a VPN; Apple's, Mozilla's and Microsoft's did. Not in the Android and iOS apps |
| Profile dashboard and private "My activity" (own posts, comments, anonymous threads and comments; never shown to others) | Built, covered by automated tests | Migration applied live on 29 December 2026 and checked there with temporary students; app screens not yet tried live |
| Password reset by emailed link | Simulated | Built; not yet tried with a real email |
| Moderation tools, account deletion screen | Not built | Not built |

## Documents

[Product requirements](docs/PRODUCT_REQUIREMENTS.md) · [Architecture](docs/ARCHITECTURE.md) · [Localization](docs/LOCALIZATION.md) · [Content translation](docs/TRANSLATION.md) · [Database](docs/DATABASE_DESIGN.md) · [Security and privacy](docs/SECURITY_AND_PRIVACY.md) · [Roadmap](docs/DEVELOPMENT_ROADMAP.md) · [Monetization research](docs/MONETIZATION_RESEARCH.md)
