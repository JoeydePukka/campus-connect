# Implementation report: CC-0004, attempt 1

- task: CC-0004
- attempt: 1
- outcome: done

## What changed and why

- **Profile dashboard.** The profile screen keeps name, biography and "Edit bio", and now has a "Shortcuts" row with buttons to My activity, Friends and Settings. The settings icon in the app bar stays.
- **Private "My activity" screen** (`/profile/activity`) with three separate sections, each with its own loading, error and empty state:
  - own posts (date, preview, like and comment counts, opens the post);
  - own comments and replies (date, start of the parent post, opens the post);
  - own anonymous activity, labelled as private to the account owner (threads started and comments written, with date, discussion context, and a link to `/anonymous/:id`).
- **Database.** New migration `20261229000004_my_anonymous_activity.sql` adds `public.my_anonymous_activity()`. It takes no arguments and uses only `auth.uid()`. It is `security definer` with `search_path = ''`, and it raises 42501 with no signed-in caller. Execute is revoked from public, anon and authenticated, then granted to authenticated and service_role. It adds no helper function. It returns only kind, id, thread id, body, version, lang, created_at and the thread's public text. It returns no account id and no alias number. It is limited to 100 rows, newest first. No grant or view was added for `private.anonymous_participants`. No existing migration was edited.
- **Repository.** `ProfileRepository` gains `fetchMyPosts`, `fetchMyComments` and `fetchMyAnonymousActivity`, none of which takes a user id. The fixture backend and the Supabase backend both implement them. Posts and comments use the existing tables and their access rules, filtered to the caller. Anonymous activity uses the new RPC.
- **Strings.** 15 new keys in all six `.arb` files: `profileShortcuts`, `activityTitle`, `activityPosts`, `activityPostsEmpty`, `activityComments`, `activityCommentsEmpty`, `activityOnPost`, `activityContextUnavailable`, `activityAnonymous`, `activityAnonymousPrivate`, `activityAnonymousEmpty`, `activityAnonymousThread`, `activityAnonymousComment`, `activityInDiscussion`, `likeCount`. The French, Spanish, Portuguese, Arabic and Chinese texts are machine-written and **need native review**. I did not edit `lib/l10n/generated/`, because the later job regenerates it.
- **Docs.** README, product requirements, database design and roadmap now say what is built and what still needs live testing. The migration is not applied live.

## Changed files

- `supabase/migrations/20261229000004_my_anonymous_activity.sql` (new)
- `supabase/tests/database.test.ts`
- `lib/features/profile/domain/profile_repository.dart`
- `lib/features/profile/presentation/profile_screen.dart`
- `lib/features/profile/presentation/activity_screen.dart` (new)
- `lib/backend/fixtures/fixture_backend.dart`
- `lib/backend/supabase/supabase_backend.dart`
- `lib/core/routing/app_router.dart`
- `lib/l10n/app_{en,fr,ar,zh,es,pt}.arb`
- `test/activity_test.dart` (new)
- `README.md`, `docs/DATABASE_DESIGN.md`, `docs/PRODUCT_REQUIREMENTS.md`, `docs/DEVELOPMENT_ROADMAP.md`

## Acceptance criteria

The code and tests for each criterion below are written. I could not run anything, so none of the checks has run.

- Dashboard with navigation to Friends, Settings and activity, and biography editing kept: implemented.
- Own posts and comments, with a route to the post: implemented.
- Own anonymous threads and comments, with links to the thread: implemented.
- Anonymous activity visible only in the private area, with no query that takes another user's id: implemented. The anonymous page and the public models are unchanged.
- RPC derived from `auth.uid()`, fixed search_path, no client-executable helper, authenticated-only: implemented and covered by a database test (function properties, ACL, no-argument calls fail, anon and signed-out calls fail).
- Client cannot read `private.anonymous_participants`: unchanged, and re-checked in the new database test, which also checks that no view references it. Other students' histories are tested in the database test (Eve, Ben, Ana and an out-of-campus user each see only their own) and in the fixture tests.
- Fixture and Supabase follow the same contract: implemented. The parity is by construction and by reading the code. The live path was not run.
- Six languages, RTL and 320px layouts: strings added in all six. A 320px test in every language, including an Arabic direction check, is written. The generated localization files are not regenerated.
- Focused Flutter and database tests: written, not run by me.
- Documentation: updated.
- No automation, workflow, protected `.ai-team` state, unrelated feature or existing migration changed: true. Only the new report was added under `.ai-team`.

## Not done or not verified

- Nothing was run: no analyzer, tests, build or `flutter gen-l10n`. Compile errors, test failures and layout overflow are possible. The independent checks will show them.
- The fixture seed data was **not** extended. `translation_test.dart` expects exactly one seeded anonymous thread, and other tests depend on the seeded feed. A fresh fixture student therefore starts with an empty activity area until they post. The tests create their own content.
- The live Supabase path (`post_comments` with the embedded `posts` row, and the RPC result shape) was not run against a real server. The migration is not applied to the live project.
- Fixture "comments under a blocked student's post are hidden" is modelled on the database's access rules. It is not proven against the live database.
- Limit of 100 entries per section, with no pagination. Chosen for simplicity.

## Earlier findings

None. No `.review.json` exists and this is attempt 1.

## New dependencies, costs or risks

- No new dependencies and no cost.
- Risk to flag for the owner: a new migration under `supabase/migrations/`, which security rule 9 marks for special attention. It adds one security-definer function that reads the private identity mapping. Please review it before it is applied live.

## Questions

None.

## Ideas, not done

- Add a few seeded own-activity items to the fixtures, once the `translation_test.dart` assumption is relaxed by a task.
- Paginate the activity lists.

## Independent checks

Added by a script. Run after Claude finished, on a machine without its token.

| Check | Result |
|---|---|
| Packages | Passed |
| Language files | Passed |
| Analyzer | Passed |
| App tests | **Failed** |
| Web build | Passed |
| Backend packages | Passed |
| Backend tests | Passed |

### App tests: end of the output

```text
 EXCEPTION CAUGHT BY FLUTTER TEST FRAMEWORK 
The following assertion was thrown running a test:
The finder "Found 0 widgets with text "Minha atividade": []" (used in a call to "tap()") could not
find any matching widgets.

When the exception was thrown, this was the stack:
#0      WidgetController._getElementPoint (package:flutter_test/src/controller.dart:2094:7)
#1      WidgetController.getCenter (package:flutter_test/src/controller.dart:1946:12)
#2      WidgetController.tap (package:flutter_test/src/controller.dart:1079:7)
#3      main.<anonymous closure>.openActivity (file:///home/runner/work/campus-connect/campus-connect/work/test/activity_test.dart:186:20)
<asynchronous suspension>
#4      main.<anonymous closure>.<anonymous closure> (file:///home/runner/work/campus-connect/campus-connect/work/test/activity_test.dart:275:9)
<asynchronous suspension>
#5      testWidgets.<anonymous closure>.<anonymous closure> (package:flutter_test/src/widget_tester.dart:192:15)
<asynchronous suspension>
#6      TestWidgetsFlutterBinding._runTestBody (package:flutter_test/src/binding.dart:1968:5)
<asynchronous suspension>
<asynchronous suspension>
(elided one frame from package:stack_trace)

The test description was:
  activity fits a 320px phone in pt

Test failed. See exception logs above.
The test description was: activity fits a 320px phone in pt

::endgroup::
::group:: Passing tests
 /home/runner/work/campus-connect/campus-connect/work/test/localization_test.dart: all main screens are in es
 /home/runner/work/campus-connect/campus-connect/work/test/localization_test.dart: all main screens are in pt
 /home/runner/work/campus-connect/campus-connect/work/test/localization_test.dart: first launch picks a language, which survives a restart
 /home/runner/work/campus-connect/campus-connect/work/test/localization_test.dart: switching language keeps the session, page and draft
 /home/runner/work/campus-connect/campus-connect/work/test/localization_test.dart: Arabic mirrors the desktop sidebar to the right
 /home/runner/work/campus-connect/campus-connect/work/test/localization_test.dart: Arabic uses one digit style for times and counts
 /home/runner/work/campus-connect/campus-connect/work/test/localization_test.dart: longest translations fit on a small phone
 /home/runner/work/campus-connect/campus-connect/work/test/localization_test.dart: longest translations fit on a tablet
 /home/runner/work/campus-connect/campus-connect/work/test/localization_test.dart: longest translations fit on a desktop
::endgroup::

::error::72 tests passed, 8 failed.
```

