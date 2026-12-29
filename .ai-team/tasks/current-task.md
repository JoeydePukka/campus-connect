---
id: CC-0001
title: Prepare the repository for the AI development workflow
status: in_review
---

# CC-0001: Prepare the repository for the AI development workflow

**Status:** see [workflow.json](../state/workflow.json) · **Attempt:** 3
**Approved by:** repository owner, 29 December 2026

This first task was carried out by hand, in a session with the owner. No automation was involved.

## Goal

Prepare instructions, a communication contract and a GitHub Actions design, so that two independent AI agents can later work through GitHub.

## In scope

- The `.ai-team/` directory, filled from the project's real requirements and documents
- The communication contract and structured state
- A documented design for four workflow files
- A report, on a dedicated branch with a pull request

- Attempt 2, requested by the owner: working automation on the Claude subscription, loop prevention, setup steps
- Attempt 3: the five findings in the [review of attempt 2](../reports/reviews/CC-0001-attempt-2.json), then the [review of attempt 3](../reports/reviews/CC-0001-attempt-3.json)

## Out of scope

- Application features or changes to application code
- API billing, storing secrets, activating the automation

## Acceptance criteria

- [x] Every requested file and directory exists
- [x] Existing and proposed architecture are clearly separated
- [x] The contract covers creating, receiving, reporting, reviewing, correcting, completing and escalating
- [x] State is valid JSON with ID, status, timestamps, attempts and report references
- [x] The design covers responsibilities, triggers, permissions, dependencies and security boundaries
- [x] No application file is changed
- [x] Subscription sign-in is officially supported
- [x] New tasks, implementation commits, reviews and finished tasks are told apart
- [x] Claude cannot start itself, and one task runs at a time
- [x] The job with the token runs no project code
- [x] Documents say plainly that reviews are started by the owner, and only the owner merges
- [x] A supervised, documentation-only test is prepared
- [ ] Independent technical audit
- [ ] Owner's infrastructure review and merge

## Required before activation, after this task

**Owner's decision, 29 December 2026 (AD-27):** the inactive automation may be merged before the supervised test. This replaces the earlier criterion "the supervised test has been run with the real token".

- [ ] The [supervised test](../SUPERVISED_TEST.md) has passed with the real token, and its result is recorded there

Until then, `AI_TEAM_ENABLED` stays off, except while running that test, and the automation is used for no other task.
