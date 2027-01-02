# Proposal: feeds, group chats, search and scanning

**Design only. Nothing here is built.** On 2 January 2027 the owner said they like the design and that building may start once the independent reviewer approves it too. They have seen and approved the part "Invited without the app" as well. The permanent Anonymous chat follows the clarification in #93; an earlier version of the group settings had a switch for it.

Everything is drawn with the colours, letters, cards, icons and stickers of the app as it is. Names and posts are invented. Each screen is marked *existing*, *changed* or *new*.

## Screens
1. [Home, Anonymous, Feeds, Search](1-home-anonymous-feeds-search.png)
2. [Messages and groups](2-messages-groups.png)
3. [Profiles, scanning, notifications, settings](3-profiles-scan-settings.png)
4. [On a computer](4-computer.png)
5. [Dark mode](5-dark.png)
6. [The 15 decisions, with today's behaviour](6-decisions.png)
7. [Invited without the app](7-invited-without-the-app.png)
8. [How the screens connect](8-map.png)
9. [The two sides of a group](9-two-sides-of-a-group.png)

## How it works
- **Tabs:** Home, Anonymous, Feeds, Messages, Profile. Groups move into Messages. Search and the scanner are buttons, not tabs.
- **Feeds** are open to read without joining. A post made on Home with a feed chosen is one post, shown on Home and on the feed's Official side, with one set of comments. The same holds for Anonymous and the feed's Anonymous side.
- **Groups** open as a chat. Every group has two chats, Official and Anonymous, with one membership and one switch at the top. Neither can be turned off or hidden by anybody. Each has its own history, and the line above the text field always says which name is used. Today's group posts and comments become Topics; nothing is deleted.
- **Anonymous side:** a new name every day as now, old entries keep their name, no voice messages, reactions show a number and never names. Group admins can remove a message and never see who wrote it.
- **Search** covers people, feeds, public groups, posts, and topics in one's own groups. Private groups, private messages and the accounts behind aliases never appear.
- **One scanner** for people, groups and feeds. Scanning opens a page; it never adds, joins or sends a request.

## Invited without the app
1. Someone scans the group's code with the phone's camera, or opens the link. `mycampusconnect.app/i/<random key>` shows the group.
2. They continue in the browser, create an account and type the emailed code. The invitation is kept.
3. They are back at the invitation and tap Join, or Ask to join.
4. Only then does the app offer to be added to the phone.

Why joining comes before adding the app: on an iPhone the app on the Home Screen and Safari do not share a sign-in, so somebody who adds the app first arrives without the invitation. That way is still offered, with "Copy my invitation" and "Paste an invitation". The pages never claim that a website installs itself, or that it knows whether the app is there.

- **The key** is random, is checked by the server, and holds no group or account id. It works for 7 days for any number of people; a new code stops the old one.
- **Before signing in,** a public group shows name, picture, description and number of members. A private group shows name and picture only.
- **Expired, stopped and wrong links get the same answer,** so that nobody can test which groups exist.
- **Not checked yet:** WeChat's own browser, real iPhones and Android phones. WeChat may warn about or block outside links. This must be tried on real phones before release.

## Where this differs from earlier plans
- Issue #93 kept anonymity to topics only. The later design brief asked for an Official and an Anonymous mode in the group chat, and the clarification in #93 makes both permanent.
- Issue #92 (QR codes, migration 33) is built but not released. It lets a signed-in student join directly. This design adds the page for people without an account, and asking an admin for private groups.
- "Close friends" becomes "Friends". What friends can see stays as it is.

## Proposed order of building
Each step is its own pull request, with tests, and stays usable on its own.
1. **Group chat in Messages, both sides together:** live messages, photos, replies, unread count, mute; today's posts become Topics. Live updates and every read check membership on the server. The Anonymous side gets a privacy review of its own before release.
2. **Group QR codes and invitation links,** with the page for people without the app.
3. **Running a group:** who may join and invite, requests, announcement, pins, mentions.
4. **Public Feeds.**
5. **Search,** then **profile links, profile QR codes and the one scanner.**
6. **Privacy settings, help, reactions.**

Settings that other steps depend on (who may invite me, who may find me) come with the step that needs them.

## Questions for the reviewer
1. Is anything in the 15 decisions wrong or unsafe?
2. In a very small group, times and style can give people away. As the Anonymous chat always exists, is a clear warning there enough?
3. Is the order right, above all group chat before feeds?
4. May a private group's name be shown to somebody who has the link but is not signed in?
