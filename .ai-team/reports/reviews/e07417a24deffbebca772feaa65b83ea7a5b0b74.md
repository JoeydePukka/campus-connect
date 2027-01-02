# Independent review — e07417a24deffbebca772feaa65b83ea7a5b0b74

**Date:** 31 December 2026  
**Repository:** `JoeydePukka/campus-connect`  
**Base reviewed previously:** `d31115493a0219b4a8a4a35f60c826c5c1a94718`  
**Candidate head:** `e07417a24deffbebca772feaa65b83ea7a5b0b74`  
**Decision:** **Partial review only — not approved as a complete review of the candidate head.**

## Scope and evidence

The candidate is 12 commits ahead of the previous reviewed baseline. GitHub compare reports 100+ changed paths, spanning chat receipts, chat photos, voice messages, themes, typing, profile/feed/anonymous UI, localization, publishing and tests. This is materially larger than a single-commit change and cannot responsibly be certified from the latest commit alone.

Inspected:
- The complete diff for the latest commit (#83) and preceding publishing commit (#82).
- Current `tool/publish_web.mjs`.
- Migrations 22–26, including chat receipt state, chat photo access, voice upload/message access, per-user themes and typing.
- Voice upload Edge Function path and its voice-format validator.
- Voice database tests and selected app tests.
- Current workflow state, current task, architecture decisions, README and roadmap.

CI evidence:
- GitHub Actions “Quality checks” for candidate head `e07417a`: completed, conclusion **success** (run #165).
- The combined commit-status endpoint returned no status entries. The workflow-run result is the evidence for the successful run; no additional status checks are claimed.
- No real-device verification is established by this review.

## Findings

### 1. Latest publishing changes — no defect found in inspected diff

Commit #82 changes Flutter's web base href from `/campus-connect/` to `/`, matching the custom-domain deployment model. Commit #83 writes `CNAME` with `mycampusconnect.app` after copying the verified build into the `gh-pages` checkout.

The publisher checks the target branch, repository remotes, clean worktrees and that the site checkout is outside the source checkout before replacing its contents. It verifies the build before committing. The inspected changes are consistent with preserving the custom domain. I did not execute the publisher or deploy anything.

### 2. Voice and chat data access — no direct critical defect found in inspected sections

- Voice uploads are claimed through a service-role-only RPC. The Edge Function first validates the bearer token with Supabase Auth and supplies the verified user's ID.
- Voice storage is private; reads require a corresponding `voice_notes` row. That row is readable only when its message is visible in a named conversation or accepted alias chat.
- Voice attachments are single-use, owner-bound, time-limited, and constrained to 1–120 seconds. The server validates the custom format and the database tests cover outsider access, blocked/ended chats, reuse, suspension and cleanup.
- Chat-state rows are readable only by their owner. The inspected alias-chat paths avoid exposing delivery receipts and do not send typing state after an alias chat ends.
- These are source-level findings, not proof that the live Supabase project has migrations 22–26 applied or that two real devices behave correctly.

### 3. Workflow state is inconsistent — must be reconciled

The checked-in `.ai-team/state/workflow.json` still identifies CC-0004 as current and escalated. The checked-in `.ai-team/tasks/current-task.md` identifies CC-0005 as current and ready. The state also has no recorded last-reviewed SHA. These files disagree, so the workflow cannot reliably decide what Claude should pick up next.

The task file still describes sticker implementation, while the README now reports stickers working on the web and sending on installed apps (with personal imports not yet available on installed apps). This is not enough evidence to mark CC-0005 completed or merged; reconcile it against the actual issue/PR and implementation report before changing task status.

## Why this is not a full approval

The 12-commit range includes extensive changes beyond #82/#83. Although several security-sensitive migrations and voice paths were sampled, the entire diff and every affected feature path were not exhaustively reviewed. In particular, the profile/feed/anonymous UI refactors, all notification/chat interactions, complete RLS behaviour for every migration, and live backend rollout state need a staged review. The successful quality-check run does not substitute for that review.

## Required next steps

1. Keep this candidate head **not approved for integration on the strength of this review**. The owner retains the merge decision.
2. Reconcile `.ai-team/state/workflow.json` with `.ai-team/tasks/current-task.md`; establish one authoritative current task and record the last fully reviewed SHA.
3. Complete a staged review of the remaining changes since `d311154`, prioritising anonymous identity isolation, message/photo/voice storage RLS, notifications and the profile/activity privacy boundary.
4. Follow the roadmap's first Phase 2 priority: test Supabase connectivity from campus without a VPN. Then run the real two-account app flows. Automated tests and this source review cannot perform that on-campus/device validation.
5. Do not claim the latest build is production-ready. README still records outstanding account deletion, moderation tools, Android signing and real-device validation.

No application code, deployment or merge was performed by this review.
