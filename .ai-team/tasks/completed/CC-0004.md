---
id: CC-0004
title: Build the private profile and activity dashboard
status: ready
---

# CC-0004: Build the private profile and activity dashboard

## Goal

Turn the signed-in student's Profile area into a useful personal dashboard. Students should be able to manage their basic profile and find the content they have contributed, including their own anonymous discussions, without weakening the anonymity of the campus-wide anonymous page.

## In scope

- Inspect the existing profile, feed, comments, anonymous discussion, friends, notifications, settings and backend architecture before changing code. Reuse the existing repository abstractions and design system; do not create a parallel backend architecture.
- Build a clear profile dashboard with the student's display name and biography, edit biography, and obvious navigation to Friends, Settings and a new private activity area. Keep the screen responsive on phone, tablet and desktop.
- Add a private "My activity" area with clearly separated sections for:
  - Posts authored by the signed-in student, with date, content preview, engagement counts where already available, and a route to the post.
  - Comments/replies authored by the signed-in student, with a useful parent-post context and a route to the post.
  - Anonymous activity authored by the signed-in student: anonymous threads they started and anonymous comments/replies they contributed, with dates and links back to the relevant anonymous thread. Label this section clearly as private to the account owner.
- Keep anonymous activity completely separate from public profile data and the ordinary anonymous feed. It must never expose the student's real identity, account ID, email, profile name, or a cross-reference from an anonymous alias to a user to other students.
- Implement the anonymous activity query using a narrowly scoped, authenticated database function/RPC that derives the caller exclusively from auth.uid(). It must not accept a user ID or any other caller-selectable identity parameter. It may return only the current caller's own activity and the minimum fields needed to render the private activity list. Do not grant clients access to private.anonymous_participants or expose that table through a view.
- Add a new migration; never edit an already-applied migration. Include appropriate function ownership/search_path, revoke default execution, grant execute only to authenticated users, and ensure unauthenticated calls and attempts to retrieve another user's activity fail or return no data. Follow existing security-definer and RLS conventions.
- Add matching methods to the domain repository and implement them in both the fixture backend and Supabase backend. Keep fixture and live behaviour consistent.
- Add all new interface strings to English, French, Arabic, Simplified Chinese, Spanish and Portuguese, then regenerate localization output. Ensure Arabic RTL and narrow-screen layouts remain correct.
- Add focused Flutter and database tests for own posts/comments, own anonymous thread/comment history, empty activity, navigation, fixture parity, and authorization/privacy boundaries. Include tests demonstrating that one signed-in student cannot retrieve another student's anonymous activity and that no public profile/feed response gains identity-mapping fields.
- Update README, product requirements, database design and roadmap to distinguish implemented behaviour from what still needs live app testing.

## Out of scope

- Publicly showing anonymous activity or linking an anonymous alias to a profile.
- Changing anonymous alias generation, public anonymous feed behaviour or anonymous discussion content.
- Moderator identity-reveal tools, moderation dashboards, voting, reporting redesign or automatic moderation.
- New social discovery, follower counts, profile photos, public email/phone fields or custom profile URLs.
- Password reset, account deletion or changes to authentication providers.
- Applying migrations to the live Supabase project, using real student data, deploying the app, or adding paid services.
- New dependencies unless essential and justified in the implementation report.

## Acceptance criteria

- [ ] Profile is a useful dashboard with clear navigation to Friends, Settings and private activity, while retaining biography editing.
- [ ] A signed-in student can view their own authored posts and comments/replies and navigate to their parent content.
- [ ] A signed-in student can view anonymous threads they started and anonymous comments/replies they authored, with working links to the relevant anonymous threads.
- [ ] Anonymous activity is visible only inside the authenticated account's private activity area. It is never exposed on public profiles, public feeds, notifications or any query accepting another user's ID.
- [ ] The anonymous activity RPC derives identity only from auth.uid(), has a fixed safe search_path, has no client-executable internal helper, and grants execution only to authenticated users.
- [ ] The client cannot read private.anonymous_participants directly. Tests verify another user cannot retrieve the current user's or a third party's anonymous history.
- [ ] Fixture and Supabase repository implementations follow the same contract; fixture mode works without a live database.
- [ ] All new strings exist in all six supported languages; generated localization is current; Arabic RTL and 320px-wide layouts pass.
- [ ] Focused Flutter and database tests pass, along with every existing quality check.
- [ ] Documentation accurately describes the private-only design and remaining live app validation.
- [ ] No automation, workflow, protected .ai-team state, unrelated feature or existing migration is changed.
