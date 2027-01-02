import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../domain/interest.dart';

extension InterestLook on Interest {
  String label(AppLocalizations l) => switch (this) {
    Interest.football => l.interestFootball,
    Interest.basketball => l.interestBasketball,
    Interest.badminton => l.interestBadminton,
    Interest.running => l.interestRunning,
    Interest.fitness => l.interestFitness,
    Interest.swimming => l.interestSwimming,
    Interest.hiking => l.interestHiking,
    Interest.travel => l.interestTravel,
    Interest.music => l.interestMusic,
    Interest.singing => l.interestSinging,
    Interest.dancing => l.interestDancing,
    Interest.movies => l.interestMovies,
    Interest.anime => l.interestAnime,
    Interest.gaming => l.interestGaming,
    Interest.boardGames => l.interestBoardGames,
    Interest.reading => l.interestReading,
    Interest.writing => l.interestWriting,
    Interest.photography => l.interestPhotography,
    Interest.art => l.interestArt,
    Interest.cooking => l.interestCooking,
    Interest.coffee => l.interestCoffee,
    Interest.languages => l.interestLanguages,
    Interest.technology => l.interestTechnology,
    Interest.volunteering => l.interestVolunteering,
  };

  IconData get icon => switch (this) {
    Interest.football => Icons.sports_soccer,
    Interest.basketball => Icons.sports_basketball_outlined,
    Interest.badminton => Icons.sports_tennis,
    Interest.running => Icons.directions_run,
    Interest.fitness => Icons.fitness_center,
    Interest.swimming => Icons.pool,
    Interest.hiking => Icons.terrain,
    Interest.travel => Icons.flight_takeoff,
    Interest.music => Icons.headphones_outlined,
    Interest.singing => Icons.mic_none,
    Interest.dancing => Icons.nightlife,
    Interest.movies => Icons.movie_outlined,
    Interest.anime => Icons.auto_awesome_outlined,
    Interest.gaming => Icons.sports_esports_outlined,
    Interest.boardGames => Icons.casino_outlined,
    Interest.reading => Icons.menu_book_outlined,
    Interest.writing => Icons.draw_outlined,
    Interest.photography => Icons.photo_camera_outlined,
    Interest.art => Icons.palette_outlined,
    Interest.cooking => Icons.soup_kitchen_outlined,
    Interest.coffee => Icons.local_cafe_outlined,
    Interest.languages => Icons.translate,
    Interest.technology => Icons.computer,
    Interest.volunteering => Icons.volunteer_activism_outlined,
  };

  /// The same everywhere, so an interest is recognised by its colour too.
  Accent accent(CampusColors c) =>
      [c.persimmon, c.blue, c.jade, c.plum, c.lamplight, c.violet][index % 6];
}

/// Only for named profiles. Never beside an alias: a rare mix could show who
/// someone is.
class InterestChips extends StatelessWidget {
  const InterestChips(this.interests, {super.key});
  final List<Interest> interests;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final colors = CampusColors.of(context);
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: [
        for (final interest in interests)
          DecoratedBox(
            decoration: ShapeDecoration(
              color: interest.accent(colors).tint,
              shape: const StadiumBorder(),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 6,
                children: [
                  Icon(
                    interest.icon,
                    size: 18,
                    color: interest.accent(colors).color,
                  ),
                  Flexible(
                    child: Text(
                      interest.label(l),
                      style: Theme.of(context).textTheme.labelLarge
                          ?.copyWith(color: interest.accent(colors).color),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// The new choice, or null when nothing should change.
Future<List<Interest>?> chooseInterests(
  BuildContext context,
  List<Interest> current,
) => showDialog<List<Interest>>(
  context: context,
  builder: (_) => _InterestsDialog(current),
);

class _InterestsDialog extends StatefulWidget {
  const _InterestsDialog(this.current);
  final List<Interest> current;

  @override
  State<_InterestsDialog> createState() => _InterestsDialogState();
}

class _InterestsDialogState extends State<_InterestsDialog> {
  late final _chosen = [...widget.current];

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = CampusColors.of(context);
    final full = _chosen.length >= Interest.most;
    return AlertDialog(
      title: Text(l.editInterests),
      scrollable: true,
      content: SizedBox(
        width: 420,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSpacing.md,
          children: [
            Text(l.interestsHint(Interest.most)),
            Semantics(
              liveRegion: true,
              child: Text(
                l.interestsChosen(_chosen.length, Interest.most),
                style: theme.textTheme.labelLarge,
              ),
            ),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: [
                for (final interest in Interest.values)
                  () {
                    final chosen = _chosen.contains(interest);
                    final accent = interest.accent(colors);
                    return FilterChip(
                      avatar: chosen ? null : Icon(interest.icon, size: 18),
                      label: Text(interest.label(l)),
                      labelStyle: chosen
                          ? theme.textTheme.labelLarge?.copyWith(
                              color: accent.color,
                            )
                          : null,
                      selected: chosen,
                      selectedColor: accent.tint,
                      checkmarkColor: accent.color,
                      onSelected: full && !chosen
                          ? null
                          : (on) => setState(
                              () => on
                                  ? _chosen.add(interest)
                                  : _chosen.remove(interest),
                            ),
                    );
                  }(),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _chosen),
          child: Text(l.save),
        ),
      ],
    );
  }
}
