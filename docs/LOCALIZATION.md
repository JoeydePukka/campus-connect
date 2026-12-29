# Application localization

This covers the app's **own interface**. Translating what users write is a separate system: see [TRANSLATION.md](TRANSLATION.md). The two share only the list of languages.

| Language | Tag saved on the account | File |
|---|---|---|
| English (default and fallback) | `en` | `lib/l10n/app_en.arb` |
| French | `fr` | `app_fr.arb` |
| Arabic (right-to-left) | `ar` | `app_ar.arb` |
| Simplified Chinese | `zh-Hans` | `app_zh.arb` |
| Spanish | `es` | `app_es.arb` |
| Portuguese (Brazilian usage) | `pt` | `app_pt.arb` |

## How it behaves

- The first launch suggests the device language and asks. The choice can be changed on the sign-in screen and in Settings.
- It is stored on the device and on the account (`user_settings.preferred_language`). At sign-in the account's choice wins, so it follows the user to a new device.
- Changing language keeps the session, current page and unsent drafts.
- Dates, times, numbers and plurals follow the language, including Arabic's six plural forms.
- It never affects what language someone writes in.

## Arabic

Layouts use start/end instead of left/right, so navigation, padding, chat bubbles and icons mirror together. User text ignores the interface direction and follows its own, both when read and while typing, so English posts read correctly in an Arabic interface and the reverse. Email and password fields stay left-to-right.

## Rules

- No visible text in widgets. Add it to `app_en.arb` and all five others. A test fails if a file is missing a string or a widget contains hardcoded text.
- Tests open the main screens in all six languages, and at phone, tablet and desktop sizes to catch text that does not fit.
- The translations were written by an AI. **Have a native speaker review each language before the beta**, Arabic first.

## Adding a language

1. Add `app_xx.arb`.
2. Add it to `AppLanguage` in `lib/core/localization/app_language.dart`, plus a `langXx` name string in every file.
3. Add the tag to the `preferred_language` check in a new migration, to `new_user()`, and to `LANGUAGES` in `supabase/functions/translate/core.ts`.
4. Check that the translation engine supports it.
