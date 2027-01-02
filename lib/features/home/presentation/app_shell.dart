import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/app_config.dart';
import '../../../core/responsive/breakpoints.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../messaging/presentation/chat_receipts_providers.dart';
import 'section_tab.dart';

/// Floating bar on phones, rail on tablets, labelled sidebar on desktop. Rows
/// are directional, so in Arabic the sidebar moves to the right by itself.
class AppShell extends ConsumerWidget {
  const AppShell(this.shell, {super.key});
  final StatefulNavigationShell shell;

  void _go(int index) =>
      shell.goBranch(index, initialLocation: index == shell.currentIndex);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Messages arrive on whatever page is open.
    ref.listen(chatSummariesProvider, (_, _) {});
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final size = Breakpoints.of(context);
    final style = switch (size) {
      ScreenSize.compact => TabStyle.bar,
      ScreenSize.medium => TabStyle.rail,
      ScreenSize.expanded => TabStyle.side,
    };
    // In the order of the router's branches.
    final tabs = [
      for (final (section, icon, selectedIcon, label) in [
        (AppSection.home, Icons.home_outlined, Icons.home, l.navHome),
        (
          AppSection.anonymous,
          Icons.theater_comedy_outlined,
          Icons.theater_comedy,
          l.navAnonymous,
        ),
        (AppSection.groups, Icons.groups_outlined, Icons.groups, l.navGroups),
        (AppSection.messages, Icons.chat_outlined, Icons.chat, l.navMessages),
        (AppSection.profile, Icons.person_outline, Icons.person, l.navProfile),
      ])
        SectionTab(
          section: section,
          icon: icon,
          selectedIcon: selectedIcon,
          label: label,
          selected: section.index == shell.currentIndex,
          // Five tabs leave no room for a name on the narrowest phones.
          showName: MediaQuery.sizeOf(context).width >= 360,
          style: style,
          onTap: () => _go(section.index),
        ),
    ];

    if (size == ScreenSize.compact) {
      return Scaffold(
        // Pages scroll behind the bar. They learn its height as bottom padding.
        extendBody: true,
        body: shell,
        bottomNavigationBar: _FloatingBar(tabs, selected: shell.currentIndex),
      );
    }

    final side = size == ScreenSize.expanded;
    return Scaffold(
      body: Row(
        children: [
          Material(
            color: theme.colorScheme.surfaceContainerLow,
            child: SafeArea(
              child: SizedBox(
                width: side ? 240 : 92,
                height: double.infinity,
                child: SingleChildScrollView(
                  padding: EdgeInsets.symmetric(
                    vertical: 20,
                    horizontal: side ? 14 : 4,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 6,
                    children: [
                      if (side)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(10, 4, 10, 14),
                          child: Text.rich(
                            TextSpan(
                              text: '${AppConfig.appName}\n',
                              children: [
                                TextSpan(
                                  text: AppConfig.campusCode,
                                  style: TextStyle(
                                    color: theme.colorScheme.primary,
                                  ),
                                ),
                              ],
                            ),
                            style: theme.textTheme.titleLarge,
                          ),
                        ),
                      ...tabs,
                    ],
                  ),
                ),
              ),
            ),
          ),
          Expanded(child: shell),
        ],
      ),
    );
  }
}

class _FloatingBar extends StatelessWidget {
  const _FloatingBar(this.tabs, {required this.selected});
  final List<Widget> tabs;
  final int selected;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        14,
        0,
        14,
        math.max(12, MediaQuery.paddingOf(context).bottom),
      ),
      child: Center(
        heightFactor: 1,
        child: Container(
          height: 64,
          constraints: const BoxConstraints(maxWidth: 480),
          padding: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            color: colors.surfaceContainerLow,
            borderRadius: BorderRadius.circular(32),
            border: Border.all(color: colors.outlineVariant),
            boxShadow: const [
              BoxShadow(
                color: Color(0x47130F24),
                blurRadius: 22,
                offset: Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final (i, tab) in tabs.indexed)
                i == selected ? Flexible(child: tab) : tab,
            ],
          ),
        ),
      ),
    );
  }
}
