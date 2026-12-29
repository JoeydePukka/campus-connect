# Monetization research

29 December 2026. **Recommendation: earn nothing during the beta. Then try hand-sold local sponsorships, not an ad network.** Nothing has been implemented.

## Why not ads at 100 users

An illustration, not a forecast: 40 daily users seeing 5 ads each is 6,000 views a month. At an assumed $1 per thousand views, that is **$6 a month**, in exchange for tracking students and a worse app. A single restaurant paying ¥200 for a clearly labelled post would earn several times more.

## Options compared

| Option | For | Against | Needs | When |
|---|---|---|---|---|
| **Local restaurant promotions** | Useful to students; you can sell it in person | Takes legwork | Labelled post type | First, at about 300 weekly users |
| **Sponsored campus events** | Fits the community | Irregular | Events feature | Same |
| Sponsored posts | Simple to build | Too many ruins the feed | "Sponsored" label, a limit of about 1 in 15 posts | After the above |
| Restaurant partnerships | Repeat income | Food ordering is a business of its own | Ordering, payments, support | Much later |
| Featured marketplace listings | Sellers choose to pay | Needs a busy marketplace first | Marketplace, payments | Later |
| Student business promotions | Goodwill | Tiny budgets | Same as sponsored posts | Offer free or cheap |
| University partnership | Could solve legitimacy, hosting and student checks as well as money | Slow; may affect independence and anonymity | A formal agreement | Start talking now, for approval rather than money |
| Premium features | No ads needed | Students pay little; charging for translation would harm the core purpose | Payments | Later; never charge for safety or basic translation |
| Ad networks | Runs itself | Almost no income at this size, privacy cost, China problems | See below | Not before several thousand daily users |

Labels, prices and thresholds above are judgement, to be tested.

## Ad networks: what was and was not confirmed

| | Flutter web | Android / iOS | Users in mainland China |
|---|---|---|---|
| Google AdMob | No | Yes, official plugin | Google does not list China as excluded, but warns of disruption, and developers have reported almost no ads shown (reports from 2017–18) |
| Google AdSense | Google publishes a Flutter web plugin; described as experimental in the past | No | Same routing problem |
| Pangle (穿山甲), Tencent (优量汇) | Not confirmed | Made for apps in China | Yes, but **whether an individual, or a foreign resident, can register and be paid was not confirmed** |

Google's payment notes mention that publishers in China can be paid through Hyperwallet. Check each network's current terms directly before relying on any of this. Ad networks also have rules for user-written content, which would mean stronger moderation first.

## Legal and privacy

- Taking money may count as commercial activity, which can require a business registration and a different class of licence in China. **International students should check that their visa allows it before accepting any payment.**
- Sponsored content must be clearly labelled.
- Never use posts, messages, translations, anonymous activity or language to target ads. Choose sponsors by campus only.

## Cost of trying the recommended option

A "Sponsored" label and an expiry date: a small change once the feed is live. No subscription needed. Agree payment outside the app at first.

## Go ahead only when

At least 300 weekly users for 8 weeks, one local business has asked or agreed to pay, the legal questions are answered, and reports are handled on time.

## Sources

[AdMob and mainland China](https://support.google.com/admob/answer/12833706) · [AdMob release notes](https://support.google.com/admob/release-notes/3369520?hl=en-GB) · [Developer reports](https://groups.google.com/g/google-admob-ads-sdk/c/c-APhWz-GjI) · [Google ads plugin on platforms other than mobile](https://groups.google.com/g/google-admob-ads-sdk/c/yyFFvx8unzs) · [Flutter web AdSense plugin](https://flutter.googlesource.com/mirrors/packages/+/HEAD/packages/google_adsense)
