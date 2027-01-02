# Visual design

Colours, shapes and the title font live in [app_theme.dart](../../lib/core/theme/app_theme.dart) and nowhere else. The owner approved the direction on 30 December 2026 (issue #30). Step 1 was the posts; step 2 is the header and the tabs.

- **Every post has one of eight colours**, worked out from its own id. It never depends on the author or alias, so it says nothing about who wrote it. Two neighbours can share a colour.
- **Bold on Home, soft in Anonymous, deep and dull in the dark theme.**
- **One tight corner** makes a card a speech bubble. It changes sides in Arabic.
- **Titles** use Bricolage Grotesque Bold, cut down to Latin letters ([licence](../../assets/fonts/BricolageGrotesque-OFL.txt)). Everything else, and Arabic and Chinese titles, keep their fonts.
- **Each section has its own colour** in the header and its tab: Home orange, Anonymous violet, Messages blue, Profile green.
- **Tabs** float at the bottom on phones, and the chosen one opens to show its name. Tablets get a rail and desktops a sidebar.
- **Tap areas** in the post buttons are 48 high, and 44 for the flag and arrows, although they are drawn smaller.
- **Contrast** is at least 4.5 to 1 for every pair in `test/theme_test.dart`.

**Proposed, not built:** [feeds, group chats, search and scanning](complete/README.md).

## See it

```
flutter run -d chrome -t tool/design_preview.dart
```

Sample data only. Add `?board` to the address for the colour board, which is drawn from the theme itself.

## Real screenshots

![Home and Anonymous on a phone, light and dark](phones.png)
![Messages, Profile, Arabic and an open discussion](more-phones.png)
![Tablet, and desktop in the dark theme](tablet-desktop.png)
![Colour board](palette.png)

## Photos and votes in a post

`home-layout/` shows sample posts before and after homepage feedback 1 (issue #46): phone, desktop, a 320-pixel phone and Arabic. To see the same posts, open the design preview with `?photos#/home`.

## Starting an anonymous discussion

`write-button/` shows sample discussions before and after issue #48: before, at the top, scrolled down, writing, dark, and Arabic on a 320-pixel phone; then tablet and desktop.

## Messages

`messages/` shows the coloured Messages screens with sample chats (issue #49, part A). To see them, open the design preview with `?chats#/messages`.

## Stickers

`stickers/` shows comments with stickers (issue #52), from sample data. To see them live, open the design preview with `?stickers`. The pack is drawn by `tool/stickers/draw.py`; all artwork is original.

![The tray, My stickers, and named comments](stickers/named-comments.png)
![Anonymous: an own sticker ready to send, comments in the dark theme, and a new discussion without stickers](stickers/anonymous.png)
![Arabic, and desktop](stickers/arabic-desktop.png)
