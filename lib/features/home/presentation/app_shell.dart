import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/app_config.dart';
import '../../../core/responsive/breakpoints.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';

/// Bottom bar on phones, rail on tablets, labelled sidebar on desktop. Rows are
/// directional, so in Arabic the sidebar moves to the right by itself.
class AppShell extends StatelessWidget {
  const AppShell(this.shell, {super.key});
  final StatefulNavigationShell shell;

  void _go(int index) =>
      shell.goBranch(index, initialLocation: index == shell.currentIndex);

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final size = Breakpoints.of(context);
    final items = [
      (Icons.home_outlined, Icons.home, l.navHome),
      (Icons.theater_comedy_outlined, Icons.theater_comedy, l.navAnonymous),
      (Icons.chat_outlined, Icons.chat, l.navMessages),
      (Icons.person_outline, Icons.person, l.navProfile),
    ];

    if (size == ScreenSize.compact) {
      return Scaffold(
        body: shell,
        bottomNavigationBar: NavigationBar(
          selectedIndex: shell.currentIndex,
          onDestinationSelected: _go,
          destinations: [
            for (final (icon, selected, label) in items)
              NavigationDestination(
                icon: Icon(icon),
                selectedIcon: Icon(selected),
                label: label,
              ),
          ],
        ),
      );
    }

    final extended = size == ScreenSize.expanded;
    return Scaffold(
      body: Row(
        children: [
          NavigationRail(
            extended: extended,
            minExtendedWidth: 240,
            labelType: extended ? null : NavigationRailLabelType.all,
            selectedIndex: shell.currentIndex,
            onDestinationSelected: _go,
            leading: extended
                ? Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.md,
                    ),
                    child: Text(
                      '${AppConfig.appName} · ${AppConfig.campusCode}',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  )
                : null,
            destinations: [
              for (final (icon, selected, label) in items)
                NavigationRailDestination(
                  icon: Icon(icon),
                  selectedIcon: Icon(selected),
                  label: Text(label),
                ),
            ],
          ),
          const VerticalDivider(width: 1),
          Expanded(child: shell),
        ],
      ),
    );
  }
}
