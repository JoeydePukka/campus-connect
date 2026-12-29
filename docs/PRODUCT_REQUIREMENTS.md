# Product requirements

**Campus Connect** · *One platform. Every campus.* Launching as **Campus Connect · USX**.

**For:** Chinese and international students at Shaoxing University, about 100 in the first beta. Later: other universities.

**Problem:** students who do not share a language struggle to join the same campus conversations.

## Beta scope

| Need | Requirement | State |
|---|---|---|
| Join | Sign up, choose a language, belong to a campus | Built; student check undecided |
| Use it in your language | Whole interface in six languages, Arabic right-to-left | Built; needs native review |
| Take part | Posts, comments, replies, likes | Built |
| Speak freely | Anonymous discussions, new alias in each | Built |
| Talk privately | Conversation requests, messages | Built |
| Understand each other | Translate on demand, original always available | Works on the web; not in the mobile apps yet |
| Stay safe | Report, block | Built; moderation tool missing |
| Know people | Friend requests | Built; database rules checked live |
| Keep up | Basic notifications | Built; database rules checked live |
| See my own contributions | Profile dashboard and private "My activity": own posts, comments, and anonymous threads and comments, visible only to the account owner | Built and tested on development data and embedded Postgres; the migration is not applied live and the screens are not yet tried against a real server |

"Built" means working on development data. See the README for what has run against a real server.

**Not in the beta:** marketplace, food ordering, events, other universities, advertising, payments.

## Principles

1. What someone wrote is never changed. Translation is an addition and is always labelled.
2. Interface language and writing language are independent.
3. Free first. No paid service without a comparison and approval.
4. Never imply the university endorses the app.

## Signs the beta works

Of 100 invited: 40 active weekly in week 4, half of active users writing something, translation used by a third of active users with failures under 5%, reports answered within 24 hours. These are proposals to adjust.
