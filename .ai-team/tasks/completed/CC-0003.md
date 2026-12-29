---
id: CC-0003
title: Implement friend requests
status: ready
---

# CC-0003: Implement friend requests

The owner confirms that the supervised automation test passed. The successful Claude developer run is [run 52533435671](https://github.com/JoeydePukka/campus-connect/actions/runs/52533435671): implement, verify and publish all completed successfully. The older failure entry in .ai-team/SUPERVISED_TEST.md is stale. Do not rerun the automation test or change protected automation files as part of this task.

## Goal

Let students connect with one another through friend requests, with a clear and safe request lifecycle. This is the first new social feature after the foundation work.

## In scope

- Add a friend-request domain model and repository interface that follows the existing backend-independent architecture.
- Implement the feature in both development fixtures and the Supabase backend.
- Add a new Supabase migration; do not edit the existing MVP migration. Include database constraints, indexes, row-level security and narrowly scoped database functions so users can only send, view and act on requests involving themselves.
- Support sending a request, viewing incoming and outgoing pending requests, accepting or declining an incoming request, cancelling an outgoing request, and viewing accepted friends.
- Prevent self-requests and duplicate active relationships. Respect campus boundaries and existing block rules in both directions. Handle simultaneous or repeated requests safely.
- Add a discoverable Friends screen and an obvious way to send a request from an existing student's post or other existing author surface. Keep the UI consistent with the current design and responsive layouts.
- Add all new interface text to all six supported localization files and regenerate localization output.
- Add focused Flutter and database tests for successful flows, invalid actions, duplicate/concurrent requests, cross-campus access and blocked users.
- Update the relevant public product, database and roadmap documentation to reflect what is implemented and what remains untested.

## Out of scope

- Push notifications or notification settings.
- Friend recommendations, contact syncing, public student search or a people directory.
- Group friendships, group chat or changes to anonymous discussion identity.
- Applying migrations to a live Supabase project, creating a live project, deploying services or using real student data.
- Paid services or new dependencies.

## Acceptance criteria

- [ ] A signed-in student can send a friend request to another eligible student from an existing author surface.
- [ ] The Friends screen clearly separates incoming requests, outgoing pending requests and accepted friends, and supports accept, decline and cancel actions in the correct direction.
- [ ] A request cannot be sent to oneself, across campuses, or when either student has blocked the other; a student cannot accept, decline or cancel someone else's request.
- [ ] Database constraints and server-side functions prevent duplicate active requests and handle repeated or concurrent actions safely; clients cannot bypass these rules with direct table writes.
- [ ] The fixture and Supabase implementations follow the same repository contract, and the UI works with development fixtures.
- [ ] Tests cover the request lifecycle, authorization and the listed edge cases. All existing and new quality checks pass.
- [ ] New interface strings exist in English, French, Arabic, Simplified Chinese, Spanish and Portuguese; Arabic layout remains correct.
- [ ] Documentation accurately distinguishes locally tested implementation from behaviour that has not been tested against a live Supabase project.
- [ ] No unrelated feature, dependency, automation workflow or protected .ai-team file is changed.