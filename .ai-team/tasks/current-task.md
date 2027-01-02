---
id: CC-0006
title: Correct the README after notification-tap rollout
status: ready
issue: 61
---

# CC-0006: Correct the README after notification-tap rollout

## Goal

Make the public README accurately describe the notification-tap feature's live rollout without overstating real-device verification.

## In scope

Update only the root `README.md` notification-related status rows and any immediately related rollout wording. The live release has been verified: Supabase migration `20261230000021_notification_taps` is applied, the `push` Edge Function is ACTIVE at version 4, and GitHub Pages successfully deployed a build from main commit `d31115493a0219b4a8a4a35f60c826c5c1a94718` on 30 December 2026.

## Out of scope

Do not change application code, database migrations, Edge Functions, deployment configuration, or unrelated README sections. Do not claim real-device testing has passed.

## Acceptance criteria

- Remove the stale statement that migration 21, the updated push function and the web app are not live.
- Mark notification taps as deployed/working on the web only, with the rollout date 30 December 2026.
- State clearly that real push notification taps have not yet been verified on a physical phone.
- Keep the existing six-language and privacy claims unchanged unless a correction is strictly necessary.
- Check that the README does not contradict the verified migration, function and Pages deployment state.

## Evidence

- PR #63: https://github.com/JoeydePukka/campus-connect/pull/63
- Supabase migration: `20261230000021_notification_taps` (applied).
- Supabase `push` Edge Function: version 4, ACTIVE.
- GitHub Pages deployment: https://github.com/JoeydePukka/campus-connect/actions/runs/52750100499

## Delivery

Make a small documentation-only PR. Do not merge or publish anything else. Report the exact commit and confirm that no application code or backend state was changed.
