# Architecture

One Flutter codebase; one replaceable backend.

```
lib/
  core/       configuration, theme, routing, languages, errors, breakpoints
  shared/     content models and widgets used by several features
  features/   authentication, onboarding, campus_feed, anonymous, messaging,
              profile, safety, settings, translation, home (navigation shell)
              each: domain (interfaces) · data · presentation
  backend/    Backend = one object holding every repository
    supabase/   the real implementation
    fixtures/   development data, only with DEV_FIXTURES=true
supabase/     migration, translate function, backend tests
```

- **Screens know only interfaces.** Moving to a China-hosted backend means writing one more `Backend`.
- **The database enforces the rules**, not the app: who can read what, alias numbering, rate limits.
- **Navigation** adapts by width: bottom bar under 640, rail under 1080, sidebar above. Same screens throughout, with web addresses.
- **Errors** become an `AppFailure` with a translated message in one place per backend.

## Packages

| Package | Why |
|---|---|
| `material_ui` | Material 3. Flutter moved it out of the framework |
| `flutter_riverpod` | State and dependency injection |
| `go_router` | Web addresses, sign-in redirects, tabs that keep their state |
| `supabase_flutter` | First backend. Imported only in `backend/supabase` |
| `shared_preferences` | Language and theme on the device |
| `intl` | Dates, numbers, plurals, text direction |

## Beta infrastructure (about 100 users)

| Part | Choice | Cost |
|---|---|---|
| Accounts, database, live messages, functions | Supabase Free: 500 MB database, 5 GB transfer, pauses after a week without activity | 0 |
| Translation, web | Mozilla Bergamot in the browser | 0 |
| Translation, mobile (not deployed) | LibreTranslate, 4 GB server | about €5–7 a month, or 0 with Azure F0 |
| Web app | GitHub Pages, `gh-pages` branch | 0 |
| Web hosting | Any static host | 0 |

Supabase Free has **no automatic backups**. The owner's computer makes an encrypted copy every day once it is set up: [`BACKUPS.md`](BACKUPS.md). Pro is $25 a month.

## Mainland China

These affect whether the beta works at all, so test them first.

- **Supabase has no mainland region**, and overseas services can be slow or blocked there. No reliable measurements were found. Test sign-in, feed and messages from campus Wi-Fi and from China Mobile, Unicom and Telecom **without a VPN** before inviting anyone.
- **Google Play is not available** on most phones in China. Share the APK directly, or lead with the web version. App stores there have their own registration rules.
- **Google push notifications** do not work on most Chinese Android phones, so plan notifications inside the app first.
- **Web fonts**: Flutter downloads Arabic and Chinese fonts from Google when the browser needs them. Host them ourselves (`fontFallbackBaseUrl`) before a web beta in China. Phones use their own fonts.
- **Hosting inside China needs an ICP filing.** Foreign residents can file with a passport according to Huawei Cloud and Alibaba Cloud, but whether an individual may run an interactive community was not confirmed. Expect to need an organization, and get qualified advice.

Sources: [Supabase pricing](https://supabase.com/pricing) · [Alibaba Cloud ICP documents](https://help.aliyun.com/zh/icp-filing/required-materials) · [Huawei Cloud ICP documents](https://support.huaweicloud.com/prepare-icp/icp_02_0045.html) · [Vercel on access from China](https://vercel.com/guides/accessing-vercel-hosted-sites-from-mainland-china)
