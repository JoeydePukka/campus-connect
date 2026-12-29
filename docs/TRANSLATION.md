# Content translation

Translates posts, comments, replies, anonymous discussions, private messages and biographies **when a reader asks**. Marketplace, event, announcement, restaurant and menu text will use the same component once those features exist.

## Decision

**On the web, translate in the reader's own browser with Mozilla's Bergamot engine, the one inside Firefox.** It is free, needs no server and never sends the text anywhere. The server route (LibreTranslate or Azure) stays in the code for the mobile apps, but nothing is deployed for it, so Translate does not work on Android or iOS yet.

The output still needs scoring by native speakers.

## On-device translation (web)

- **Languages:** all 30 directions ran with real models on 29 December 2026. Each language has a model to and from English; other pairs go through English.
- **Files:** 24 to 38 MB per direction, so 25 to 75 MB the first time for a pair. The browser keeps them. Memory use is high, roughly 200 to 600 MB while translating, and is released after two idle minutes. Requests run one at a time and at most two models are ever loaded, so many quick taps cannot exceed this. Older phones may fail; that shows the normal error with Retry.
- **Delivery:** the npm packages `@langle/mt-*`, from the npmmirror.com mirror first and npmjs.org second. The mirror reached 5 to 14 MB/s from mainland China without a VPN; GitHub Pages, Mozilla's and Cloudflare's servers reached 0.02 to 0.12 MB/s.
- **Trust:** those packages are published by a third party. All model files were compared with Mozilla's official ones and are identical, except one English to Chinese shortlist, which is a speed-up and is not used. The app refuses any package whose SHA-256 differs from the one pinned in `web/translator/worker.js`.
- **Source language:** by script for Arabic and Chinese, by frequent words for the other four (`latin_language.dart`). Very short or mixed texts may not be recognised, and then fail with the normal error.
- **Privacy:** the text stays in the browser. The mirror sees the reader's IP address and which language files are fetched, not what is translated.
- **No shared cache or quota is needed,** because each translation costs us nothing.

Why not on our own free server: Supabase allows an edge function 256 MB of memory and 2 seconds of processor time. The Chinese models alone need about 330 MB. Free Hugging Face servers of this kind now need a paid account.

**To update the models**, download the new packages, compare the files with Mozilla's, then change the versions and hashes in `worker.js` and the cache name.

## Options compared (checked 29 December 2026)

| Option | Cost | Our six languages | Privacy | Verdict |
|---|---|---|---|---|
| **LibreTranslate, self-hosted** | Software free (AGPL-3.0). Needs a server with about 4 GB RAM | All 30 directions offered, most through English | Text stays with us | First choice for a server |
| Argos Translate (library) | Free (MIT) | Same models | Same | It is the engine inside LibreTranslate, which adds the web API we need |
| LibreTranslate, hosted | From $14, $29 or $58 a month | Same | Third party | No: pays for what we can host |
| **Azure Translator F0** | Free up to 2M characters a month | All, including `zh-Hans` | Leaves our servers | **Backup**. Needs an Azure account |
| **Mozilla Bergamot, in the browser** | Free (MPL-2.0), no server | All 30 directions, most through English | Text never leaves the device | **Chosen for the web** |
| Google Cloud Translation | First 500k characters a month free, then $20 per million | All | Leaves our servers | Smaller allowance; Google is unreliable from China |
| Alibaba Machine Translation | First 1M characters a month free, then ¥60 per million | Not verified for every pair | Stays in China | **Look again if we host in China** |
| Tencent, Baidu, Volcano Engine | Free tiers exist; official amounts not confirmed | Not verified | Stays in China | Same |
| DeepL API Free | Reports conflict on whether new sign-ups are still accepted | Not verified | Leaves our servers | Not relied on |
| NLLB-200 (Meta) | Free download | Yes | Self-hosted | **Rejected**: its licence (CC-BY-NC) forbids commercial use |
| M2M100 418M (MIT), Opus-MT (Apache-2.0/CC-BY), MADLAD-400 3B (Apache-2.0) | Free | M2M100 and MADLAD are multilingual | Self-hosted | Candidates if LibreTranslate scores poorly. We would have to build the service around them |

### Which directions really exist

From the live Argos package index. "via en" means two translations in a row, so errors add up.

| From \ To | en | fr | ar | zh | es | pt |
|---|---|---|---|---|---|---|
| **en** | – | direct | direct | direct | direct | direct |
| **fr** | direct | – | via en | via en | via en | via en |
| **ar** | direct | via en | – | via en | via en | via en |
| **zh** | direct | via en | via en | – | via en | via en |
| **es** | direct | via en | via en | via en | – | direct |
| **pt** | direct | via en | via en | via en | direct | – |

LibreTranslate's language list confirms it offers every combination. The Arabic models (both ways) and English → Spanish are version 1.0, older than the 1.9 models used for French, Chinese and Portuguese.

### LibreTranslate quality: not yet measured

Its model download site refused automated requests, so **it has not produced a translation here**. If it is needed for the mobile apps:

1. Start LibreTranslate and run `node tool/benchmark_translation.mjs http://localhost:5000`.
2. Have native speakers score the resulting sheet from 1 to 5, including the slang.
3. If any direction averages below 3, run the same sentences through Azure F0 and compare. Watch Arabic ↔ Chinese most closely: old models and two steps.

## Cost for 100 users

At 5 translations per user per day and 100 characters each, that is 1.5M characters a month before caching. If half are repeats, about **0.75M** reach the engine: within Azure's and Alibaba's free amounts, above Google's.

| Setup | Monthly cost |
|---|---|
| LibreTranslate on your own computer (development) | 0 |
| LibreTranslate on a 4 GB server | roughly €5–7 at a budget host such as Hetzner; check stock and price |
| LibreTranslate on Oracle's free ARM server | 0, but the allowance was reportedly halved in 2026 and servers have been switched off. Not for anything important |
| Azure F0 | 0 within the limit |

Memory figures online conflict (from 200 MB per language to over 1 GB per pair). Measure before buying.

## How the server route works

```
TranslatableText → TranslationController → TranslationService → CachingTranslationRepository
   (buttons)          (what to show)        (limits, checks)        (memory only)
                                                                         │ TranslationProvider
                                                                         ▼
                                      server function "translate" → Engine (LibreTranslate or Azure)
```

1. The app sends **which** content and the target language, never the text.
2. The server loads the text *with the reader's permissions*. If they cannot read it, the answer is "not found".
3. If it is already in the target language, or in the shared cache, it is returned at no cost.
4. Otherwise quota is reserved, the engine is called and the result is stored.

**To change engine**, set `TRANSLATION_ENGINE`. To add one, implement `Engine` in `supabase/functions/translate/core.ts`. The app does not change.

**Source language** is found by script on the device for Arabic and Chinese (free) and by the engine otherwise, then saved on the content.

## Cache and cost control

- Key: content type and id, content version, target language, engine and model version. The source language and result are stored alongside.
- Editing raises the version and deletes old translations. Deleting content deletes them. A slow result for an old version is refused.
- Limits: 2,000 characters per request, 20 a minute per device, 100 a day per user, and 1.5M characters a month in total, which stops spending rather than exceeding a free tier.
- Nothing is translated automatically.

## Privacy

- Translations are readable only through the server function, never directly.
- Private messages are refused by any engine marked `external`, unless `ALLOW_EXTERNAL_PRIVATE_MESSAGES=true`. Turning that on requires changing the privacy text in Settings first.
- Anonymous content is loaded without any user id, so none can leak to the engine.

## Sources

[Argos package index](https://github.com/argosopentech/argospm-index) · [LibreTranslate languages](https://libretranslate.com/languages) · [LibreTranslate hosted prices](https://portal.libretranslate.com/) · [Azure prices](https://azure.microsoft.com/en-us/pricing/details/translator/) · [Google prices](https://cloud.google.com/translate/pricing) · [Alibaba prices](https://help.aliyun.com/document_detail/158288.html) · [NLLB-200 licence](https://huggingface.co/facebook/nllb-200-distilled-600M) · [Hetzner price change](https://docs.hetzner.com/general/infrastructure-and-availability/price-adjustment/) · [Oracle free tier change](https://infoq.com/news/2026/07/oracle-cloud-free-tier-limits/)
