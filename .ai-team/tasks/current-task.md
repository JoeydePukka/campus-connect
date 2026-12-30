---
id: CC-0005
title: Priority 1 — WeChat-inspired stickers for comments and replies
status: ready
issue: 52
---

# CC-0005: Build WeChat-inspired stickers for Campus Connect

## Goal

Deliver a fun, reliable WeChat-inspired sticker experience in Campus Connect, focused on importing personal stickers and using them in comments and replies.

## In scope

Implement issue #52: inspect the existing Flutter composer, Supabase schema/storage/RLS, repositories and fixture backend; build a compact sticker picker, a small original/licensed starter pack, private personal sticker import and management, and sticker-only or text-plus-sticker comments in named and anonymous comment contexts. Preserve anonymity, moderation, reporting, accessibility, six locales and responsive layouts. Keep anonymous root discussion posts sticker-free. Add focused tests and screenshots, then merge and publish after review and passing checks.

## Out of scope

Do not work on Messages/Profile/Interests (#49), photo-only posting (#53), unrelated features, public sticker marketplaces, or anonymous root-post stickers. Messaging is excluded unless the existing architecture makes support genuinely small and safe; otherwise record it as a follow-up.

## Acceptance criteria

- Students can open the sticker tray in named and anonymous comment/reply composers.
- Students can use curated stickers and privately import, preview, remove and reuse their own images.
- Sticker-only comments/replies and text-plus-sticker comments work without requiring caption text.
- Anonymous root discussion composer has no sticker option; anonymous comments do not reveal the sticker owner's identity or private-library metadata.
- Storage and RLS prevent access to another student's private sticker library; sent sticker references remain safe and render consistently.
- Existing moderation, reporting, blocked-user and deletion semantics are preserved and tested.
- Fixture and Supabase implementations agree; tests cover errors, retry, privacy, locales, RTL, accessibility and responsive layouts.
- All required CI checks pass and screenshots demonstrate the required contexts.

## Priority override

This task supersedes the previous profile/activity task. The owner has explicitly paused all other feature work. Do not continue #49 Messages/Profile/Interests, do not start photo-only posting #53, and do not take on unrelated feature work. Focus exclusively on GitHub issue #52 until the sticker feature is implemented, reviewed, merged and published.

## Source of truth

Read and follow the full requirements in https://github.com/JoeydePukka/campus-connect/issues/52. The owner wants a fun, expressive WeChat-inspired sticker experience, especially personal sticker importing and sticker use in comments/replies.

Key product boundaries:
- Sticker picker in eligible comment/reply composers.
- Students can import personal images as stickers, manage/remove them, and reuse them.
- Support sticker-only comments/replies and text + sticker where practical.
- Support named feed comments and anonymous discussion comments.
- Do NOT allow stickers in anonymous discussion root posts.
- Preserve anonymity: never expose the owner's identity or private sticker-library metadata in anonymous contexts.
- Do not copy WeChat art or build a public marketplace.
- Inspect the schema, Supabase storage/RLS, content models and fixture implementation before designing the data shape.
- Keep all six locales, Arabic RTL, accessibility, responsive layouts and existing moderation/reporting guarantees.

## Delivery

Make a focused, reviewable implementation. Add migration and RLS/database tests if needed; never edit already-applied migrations. Add fixture parity and Flutter tests. Include screenshots of the picker, personal collection/import, named comment and anonymous comment; demonstrate that anonymous root composer has no sticker control. Run all required CI checks. Once the implementation is ready and all required checks pass, merge and publish immediately using the repository's required publishing workflow. Report the exact commit, CI status, deployment/build ID and what has or has not been tested on real devices.

Do not ask the owner routine technical questions. Raise only genuine product/privacy decisions that cannot be safely resolved from issue #52.
