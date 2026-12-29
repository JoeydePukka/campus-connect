# CC-0003 implementation report, attempt 1

- task: CC-0003
- attempt: 1
- outcome: done

## What changed and why

Friend requests, end to end, on development fixtures and on the Supabase backend.

- **Domain:** `lib/features/friends/domain/friends_repository.dart` (`FriendsRepository`, `FriendsOverview`, `FriendRequest`, `Friend`). `Backend` gains a `friends` member.
- **Fixtures:** `_FixtureFriends` in `fixture_backend.dart` follows the same rules as the database functions. Seed data: one incoming request (Amina) and one friend (João).
- **Supabase:** `_SupabaseFriends` reads `friend_requests` and calls four functions. Only `lib/backend/supabase` touches `supabase_flutter`.
- **Migration:** new `supabase/migrations/20261229000002_friend_requests.sql`. The MVP migration is untouched.
  - One row per pair (unique index on the ordered pair), status `pending` or `accepted`, no self-requests, indexes, rate limit trigger (10 per minute).
  - Row-level security: select only for the two students, hidden while either has blocked the other.
  - No write grants. Changes go through `send_friend_request`, `accept_friend_request`, `decline_friend_request`, `cancel_friend_request` (security definer, fixed search path, execute granted to `authenticated` and `service_role` only).
  - Send is refused for yourself, another campus, a suspended account and a blocked student in either direction. A per-pair advisory lock plus the unique index handle simultaneous requests. Repeating a send returns the existing request. If the other student already asked, the request is accepted.
- **UI:** `FriendsScreen` at `/profile/friends`, reached from a "Friends" button on the Profile screen. It has three sections (incoming with Accept and Decline, sent with Cancel request, friends). "Add friend" is a new item in the post author's `SafetyMenu`, shown on the post card.
- **Localization:** 10 new keys in all six `.arb` files (two with placeholders in English). Machine-written translations in fr, es, pt, zh and ar need native review. I did not edit `lib/l10n/generated/`; the checks job regenerates it.
- **Tests:** `test/friends_test.dart` and a new test in `supabase/tests/database.test.ts`, which now loads both migrations.
- **Docs:** README status table, `docs/DATABASE_DESIGN.md`, `docs/PRODUCT_REQUIREMENTS.md`, `docs/DEVELOPMENT_ROADMAP.md`.

## Changed files

- New: `lib/features/friends/domain/friends_repository.dart`, `lib/features/friends/presentation/friends_providers.dart`, `lib/features/friends/presentation/friends_screen.dart`, `supabase/migrations/20261229000002_friend_requests.sql`, `test/friends_test.dart`
- Edited: `lib/backend/backend_providers.dart`, `lib/backend/fixtures/fixture_backend.dart`, `lib/backend/supabase/supabase_backend.dart`, `lib/core/routing/app_router.dart`, `lib/features/profile/presentation/profile_screen.dart`, `lib/features/safety/presentation/safety_menu.dart`, `lib/features/campus_feed/presentation/post_card.dart`, the six `lib/l10n/app_*.arb`, `supabase/tests/database.test.ts`, `README.md`, `docs/DATABASE_DESIGN.md`, `docs/PRODUCT_REQUIREMENTS.md`, `docs/DEVELOPMENT_ROADMAP.md`

## Acceptance criteria

I could not run anything, so "met" below means written to meet it, not verified.

- [x] Send from an author surface: "Add friend" in the post author menu. Written; not run.
- [x] Friends screen separates incoming, sent and friends, with accept, decline and cancel in the right direction. Written; not run.
- [x] Refused for self, other campus, blocked either way, and acting on someone else's request: in the database functions and in the fixtures, with tests for both. Not run.
- [x] Duplicates and concurrency: unique pair index, advisory lock, idempotent send and accept, no client write grants. Test written; not run. Real concurrency cannot occur on the embedded single-connection database, so the test submits simultaneous calls that run one after the other.
- [x] Fixture and Supabase implementations share one interface; the UI uses fixtures. Not run.
- [ ] "All existing and new quality checks pass": not known. The checks job decides.
- [x] Strings in all six languages. Arabic layout is covered by widget tests at 320 and 1440 px (Arabic and Portuguese), not run and not looked at by a person.
- [x] Docs separate local tests from live behaviour.
- [x] No unrelated feature, dependency, workflow or protected `.ai-team` file changed (this report is the only `.ai-team` file written).

## Not done or not verified

- Nothing was run: no analyzer, tests, build or `flutter gen-l10n`. `lib/l10n/generated/` and `pubspec.lock` are left to the checks job. If the generated files are not updated, the new getters will not compile.
- Nothing was run against a live Supabase project. The SQL has never been executed by me and may contain a syntax or behaviour error that the database tests will show.
- Visual check in Arabic and at phone and desktop widths not done by eye.
- Not implemented (outside the task): unfriending, notifications, friend suggestions.
- Behaviour choices to confirm: declining or cancelling deletes the row, and repeating one is refused as a permission error; a request from the other student turns a mutual pair into a friendship automatically. The fixture only models blocks made by the signed-in student.

## Earlier findings

None: this is attempt 1 and there is no `.review.json`.

## New dependencies, costs, risks

No dependencies, no cost. Marked for the owner's attention (security rule 9): a new migration under `supabase/migrations/`, with security definer functions and RLS. Please review it with care.

## Questions

- Should accepted friends be removable (unfriend) in a later task?
- Should a blocked pending request be deleted on block instead of hidden?

## Independent checks

Added by a script. Run after Claude finished, on a machine without its token.

| Check | Result |
|---|---|
| Packages | Passed |
| Language files | Passed |
| Analyzer | **Failed** |
| App tests | **Failed** |
| Web build | Passed |
| Backend packages | Passed |
| Backend tests | Passed |

### Analyzer: end of the output

```text
Resolving dependencies...
Downloading packages...
  material_color_utilities 0.13.0 (0.13.1 available)
  test_api 0.7.14 (0.7.16 available)
  vector_math 2.4.3 (2.4.4 available)
Got dependencies!
3 packages have newer versions incompatible with dependency constraints.
Try 'flutter pub outdated' for more information.
Analyzing work...                                               

warning  Unused import: '../domain/friends_repository.dart'. Try removing the import directive  lib/features/friends/presentation/friends_screen.dart:9:8  unused_import
  error  The name 'Size' isn't a class. Try correcting the name to match an existing class  test/friends_test.dart:172:31  creation_with_non_type
  error  The name 'Size' isn't a class. Try correcting the name to match an existing class  test/friends_test.dart:172:53  creation_with_non_type

3 issues found. (ran in 7.4s)
```


### App tests: end of the output

```text
rt: all main screens are in zh
 /home/runner/work/campus-connect/campus-connect/work/test/translation_test.dart: in the app a reply in another language
 /home/runner/work/campus-connect/campus-connect/work/test/localization_test.dart: all main screens are in es
 /home/runner/work/campus-connect/campus-connect/work/test/translation_test.dart: in the app a Portuguese private message to English
 /home/runner/work/campus-connect/campus-connect/work/test/localization_test.dart: all main screens are in pt
 /home/runner/work/campus-connect/campus-connect/work/test/translation_test.dart: in the app an anonymous discussion and its comments
 /home/runner/work/campus-connect/campus-connect/work/test/localization_test.dart: first launch picks a language, which survives a restart
 /home/runner/work/campus-connect/campus-connect/work/test/translation_test.dart: in the app failure shows Retry and leaves the original readable
 /home/runner/work/campus-connect/campus-connect/work/test/translation_test.dart: anonymous aliases restart in each discussion
::endgroup::
::group:: loading /home/runner/work/campus-connect/campus-connect/work/test/friends_test.dart (failed)
Failed to load "/home/runner/work/campus-connect/campus-connect/work/test/friends_test.dart":
Compilation failed for testPath=/home/runner/work/campus-connect/campus-connect/work/test/friends_test.dart: test/friends_test.dart:172:31: Error: Couldn't find constructor 'Size'.
    for (final size in [const Size(320, 568), const Size(1440, 900)]) {
                              ^^^^
test/friends_test.dart:172:53: Error: Couldn't find constructor 'Size'.
    for (final size in [const Size(320, 568), const Size(1440, 900)]) {
                                                    ^^^^
.

::endgroup::
::group:: Passing tests
 /home/runner/work/campus-connect/campus-connect/work/test/localization_test.dart: switching language keeps the session, page and draft
 /home/runner/work/campus-connect/campus-connect/work/test/localization_test.dart: Arabic mirrors the desktop sidebar to the right
 /home/runner/work/campus-connect/campus-connect/work/test/localization_test.dart: Arabic uses one digit style for times and counts
 /home/runner/work/campus-connect/campus-connect/work/test/localization_test.dart: longest translations fit on a small phone
 /home/runner/work/campus-connect/campus-connect/work/test/localization_test.dart: longest translations fit on a tablet
 /home/runner/work/campus-connect/campus-connect/work/test/localization_test.dart: longest translations fit on a desktop
::endgroup::

::error::35 tests passed, 1 failed.
test/friends_test.dart:172:31: Error: Couldn't find constructor 'Size'.
    for (final size in [const Size(320, 568), const Size(1440, 900)]) {
                              ^^^^
test/friends_test.dart:172:53: Error: Couldn't find constructor 'Size'.
    for (final size in [const Size(320, 568), const Size(1440, 900)]) {
                                                    ^^^^
```

