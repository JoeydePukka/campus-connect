# Architecture rules

Changing anything under "Existing" needs an accepted entry in the [decision log](decisions/architecture-decisions.md).

## Existing: in the code today

1. One Flutter codebase for Android, iOS and web. Material comes from the `material_ui` package.
2. Riverpod for state, GoRouter for navigation.
3. **Screens depend on interfaces.** Only `lib/backend/supabase` may import `supabase_flutter`.
4. `Backend` holds every repository. Development data lives in `lib/backend/fixtures`, needs `DEV_FIXTURES=true`, and always shows its banner.
5. Features are split into `domain`, `data` and `presentation` where they need it. No business logic in widgets.
6. **The database enforces access**, using row-level security and column grants. A check in the app is a convenience, not protection.
7. Alias numbers are assigned in the database under a lock. The account link sits in a private schema.
8. For translation the app sends a **reference** to content, never the text. The server loads it with the reader's own permissions, then uses the shared cache, the quota and a replaceable engine.
9. Editing content clears its cached translations.
10. Interface text lives in `lib/l10n/*.arb`, in all six languages. Colours and spacing come from the theme.
11. Layout adapts at 640 and 1080 pixels. The same screens serve every size.

## Proposed: not decided

- Final backend for production. Supabase is the first choice for the beta, still to be tested from campus.
- Translation engine. LibreTranslate is the default in the design, with Azure Translator's free tier as the alternative; quality has not been measured.
- A China-hosted backend. The interfaces allow for one; none has been selected.
- Everything in [ACTIONS_DESIGN.md](ACTIONS_DESIGN.md).

Agents must not treat a proposed item as settled, or build on it without a task that says so.
