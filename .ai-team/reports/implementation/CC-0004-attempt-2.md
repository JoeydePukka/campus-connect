# Implementation report: CC-0004, attempt 2

- task: CC-0004
- attempt: 2
- outcome: done

## What changed and why

- **Profile screen (F1).** The shortcut buttons (My activity, Friends, Settings) moved from the bottom of the list to directly under the name and avatar. The test log showed the "Minha atividade" button could not be found at 320px. My best explanation is that the buttons were off-screen, and a `ListView` only builds children near the visible area. I could not run the tests, so **this is a diagnosis, not a confirmed cause**. The log gave me only one of the 8 failures, the pt 320px one. I could not see the other 7. The same layout change may fix some or all of them, but I do not know that. The independent checks below will show it.
- **Migration (F2).** `service_role` is no longer granted execute on `my_anonymous_activity()`. The migration now revokes from `public, anon, authenticated, service_role` and grants only to `authenticated`. The migration is still new and unapplied, so no applied migration was edited.
- **Tests.**
  - The database test now also asserts `service_role` has no execute privilege on the function.
  - The Flutter source-check test expects the authenticated-only grant and rejects any `grant execute ... service_role`.
  - No test was removed or loosened.
- **Docs.** `docs/DATABASE_DESIGN.md` no longer mentions `service_role` for this function.

## Changed files (this attempt)

- `lib/features/profile/presentation/profile_screen.dart`
- `supabase/migrations/20261229000004_my_anonymous_activity.sql`
- `supabase/tests/database.test.ts`
- `test/activity_test.dart`
- `docs/DATABASE_DESIGN.md`

## Acceptance criteria

I could not run anything, so no check has been confirmed by me.

- Dashboard with navigation and bio editing: implemented. Buttons are now on the first screen.
- Own posts, comments and anonymous activity with links: implemented in attempt 1, unchanged.
- RPC authenticated-only, derived from `auth.uid()`, fixed search_path: implemented. It is now strictly authenticated-only.
- Six languages, RTL, 320px: strings unchanged. The 320px tests were failing and I attempted a fix. Not confirmed.
- Focused Flutter and database tests passing: **not confirmed**. See the independent checks.
- Docs: updated.
- No automation, workflow, protected `.ai-team` state, unrelated feature or applied migration changed: true. Only this report was added under `.ai-team`.

## Not done or not verified

- Nothing was run: no analyzer, tests, build or `flutter gen-l10n`.
- Only one of the 8 failing Flutter tests was visible to me. If others remain, they need the next run's output.
- Fixture seed data is still not extended, as in attempt 1. The live Supabase path is not run, and the migration is not applied live.

## Earlier findings

- **F1 (blocking): fixed, pending the independent run.** The cause I found is the lazy list hiding the buttons, and I moved them up. I did not see the other 7 failures, so I cannot say they are all resolved.
- **F2 (suggestion): fixed.** The `service_role` grant is removed. Both the database test and the Flutter source test now assert it.

## New dependencies, costs or risks

- No new dependencies and no cost.
- The migration is under `supabase/migrations/`, which security rule 9 marks for the owner's attention. This attempt narrows its permissions.

## Questions

None.

## Independent checks

Added by a script. Run after Claude finished, on a machine without its token.

| Check | Result |
|---|---|
| Packages | Passed |
| Language files | Passed |
| Analyzer | Passed |
| App tests | Passed |
| Web build | Passed |
| Backend packages | Passed |
| Backend tests | Passed |
