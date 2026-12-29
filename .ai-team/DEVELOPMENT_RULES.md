# Development rules

## Scope

1. Do the current task and nothing else, and wait for its review before another. Write other ideas in the report.
2. Do not rewrite working code without a stated reason. Prefer the smallest change that solves the problem.
3. Do not add a dependency unless the task allows it. State its purpose, licence and cost.

## Branches and commits

4. Each task has the branch `ai/<task-id>`, for example `ai/CC-0002`. In GitHub Actions the publishing script creates it and commits. One task, one branch, one pull request.
5. Commit messages say what changed and why, and include the task ID. Never rewrite published history.

## Checks

Toolchain: Flutter 3.50.4, and Node 24 or later for the backend tests.

```
flutter pub get
flutter analyze
flutter test
flutter build web --release --no-web-resources-cdn --dart-define-from-file=config/fixtures.json
cd supabase/tests && npm ci && npm test
```

In GitHub Actions, Claude cannot run these itself: a separate job does, and also updates `lib/l10n/generated/` and `pubspec.lock`.

6. Every check must pass. Do not remove, skip or loosen a test to get there.
7. New behaviour needs a test. A bug fix needs a test that failed before it.
8. A changed interface string changes in all six `.arb` files. Run `flutter gen-l10n` where you can, and commit the generated files. Mark machine-written translations as needing native review.
9. Check visible changes in Arabic and at phone and desktop widths.
10. Never edit a migration that has been applied to a live project. Add a new one.

## Honest reporting

11. State only what was actually run and seen. "Not tested" is a valid answer.
12. Never claim an iOS build without a Mac, or live behaviour from development data.
13. Update the documents in `docs/` that the change makes wrong.
