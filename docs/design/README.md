# Visual design

Colours, shapes and the title font live in [app_theme.dart](../../lib/core/theme/app_theme.dart) and nowhere else. The owner approved the direction on 30 December 2026 (issue #30). This is step 1 of the build.

- **Every post has one of eight colours**, worked out from its own id. It never depends on the author or alias, so it says nothing about who wrote it. Two neighbours can share a colour.
- **Bold on Home, soft in Anonymous, deep and dull in the dark theme.**
- **One tight corner** makes a card a speech bubble. It changes sides in Arabic.
- **Titles** use Bricolage Grotesque Bold, cut down to Latin letters ([licence](../../assets/fonts/BricolageGrotesque-OFL.txt)). Everything else, and Arabic and Chinese titles, keep their fonts.
- **Contrast** is at least 4.5 to 1 for every pair in `test/theme_test.dart`.

## See it

```
flutter run -d chrome -t tool/design_preview.dart
```

Sample data only. Add `?board` to the address for the colour board, which is drawn from the theme itself.

## Real screenshots

![Home and Anonymous on a phone, light and dark](phones.png)
![Arabic, an open discussion, and a tablet](arabic-discussion-tablet.png)
![Desktop, dark](desktop-dark.png)
![Colour board](palette.png)
