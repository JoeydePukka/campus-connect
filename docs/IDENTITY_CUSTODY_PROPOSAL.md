# Proposal: no single person can read who is behind an alias

Status: **a proposal, not built and not approved.** From issue 77.

Today one person with owner access to the Supabase project can read the link between accounts and aliases. That is acceptable for a beta of about 100 students only if students are told, and if one or two trusted people have that access.

## Options

| | What changes | What it costs | What stays possible |
|---|---|---|---|
| **1. Fewer people, better habits** (recommended now) | At most two project owners, both with two-step sign-in. No shared logins. Read the link only for a serious case, and write down who, when and why outside the database | Nothing | The owner can still look, unrecorded |
| **2. Recording reads** with the database extension `pgaudit` | Reads of the link by the owner are written to Supabase's logs | More logs. The same owner can switch it off, and the logs are kept only briefly | Hiding a look by switching it off first |
| **3. Encrypting the link, key in two halves** | The account in each link is encrypted with a public key. Two people each hold half of the private key, offline | See below | Supabase's request logs still show who called what, and when |

## Why option 3 is not a small change

The app itself needs the link all the time: to give a student the same alias again, to notify the author of an answer, to deliver alias chats, and to suspend by alias. The database would need a second value that it can compare but that names nobody, such as a keyed hash of the account and the discussion. Whoever holds that key can still test each of 100 accounts, so the key would have to live outside the database, in a separate service.

Notifications and alias chats need to reach a real account, so they would stay a second way to the link unless they were redesigned too. A lost half of the key would make every legally required answer impossible.

## Recommendation

1. Do option 1 before inviting students.
2. Decide on option 3 only with a security specialist, and with legal advice on when identities must be disclosed in China.
3. Until then, never say that Campus Connect is untraceable or that nobody can find out who wrote something.
