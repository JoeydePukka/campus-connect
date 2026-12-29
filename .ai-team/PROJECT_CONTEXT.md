# Project context

A summary for the agents. The linked documents are authoritative.

**Campus Connect** (*One platform. Every campus.*), launching as **Campus Connect · USX**: a multilingual community app for students at Shaoxing University, China. The first beta targets about 100 students. It is a student project and must never imply university endorsement.

## Current state (29 December 2026)

- **Built, working on development data:** six-language interface with Arabic right-to-left, sign-in screens, feed, comments, anonymous discussions, conversation requests and messages, on-demand translation, report and block.
- **Tested locally:** database access rules, alias assignment, translation server logic.
- **Live since 29 December 2026:** a free Supabase project in Singapore holds the schema. The app is not deployed anywhere yet, and no real translation engine has been run.
- **Not built:** friend requests, notifications, moderation tools, password reset, account deletion screen.
- **Platforms:** see the status table in the [README](../README.md). iOS has never been built.

"Working" here never means "works against a real server". Keep that distinction in every report.

## Requirements that are easy to get wrong

1. **Two separate language systems.** *Interface localization* translates the app. *Content translation* translates what people wrote, only when a reader asks. Never merge them.
2. **Originals are never changed.** A translation is labelled, and the original is always one tap away.
3. **Aliases belong to one discussion.** The author is USX0, the next participant USX1, and so on. The link to an account never leaves the server.
4. **Never describe the app as untraceable.**
5. **Near-zero cost.** No paid service or subscription without a comparison and the owner's approval.
6. **Mainland China.** Do not assume an overseas service is reachable there.

Not in the beta: marketplace, food ordering, events, other universities, advertising, payments.

## Open questions, for the owner

- Is Supabase usable from campus without a VPN? This could change the backend.
- Which translation engine, after measuring quality?
- How do students prove they belong to USX? Anyone who signs up currently joins.
- Legal, licensing and university approval.

## Sources

[README](../README.md) · [Requirements](../docs/PRODUCT_REQUIREMENTS.md) · [Architecture](../docs/ARCHITECTURE.md) · [Database](../docs/DATABASE_DESIGN.md) · [Localization](../docs/LOCALIZATION.md) · [Translation](../docs/TRANSLATION.md) · [Security and privacy](../docs/SECURITY_AND_PRIVACY.md) · [Roadmap](../docs/DEVELOPMENT_ROADMAP.md) · [Monetization](../docs/MONETIZATION_RESEARCH.md)
