/// What a student can say they enjoy. A fixed list, so there is nothing to
/// moderate or translate. The database accepts only these [key]s.
enum Interest {
  football('football'),
  basketball('basketball'),
  badminton('badminton'),
  running('running'),
  fitness('fitness'),
  swimming('swimming'),
  hiking('hiking'),
  travel('travel'),
  music('music'),
  singing('singing'),
  dancing('dancing'),
  movies('movies'),
  anime('anime'),
  gaming('gaming'),
  boardGames('board_games'),
  reading('reading'),
  writing('writing'),
  photography('photography'),
  art('art'),
  cooking('cooking'),
  coffee('coffee'),
  languages('languages'),
  technology('technology'),
  volunteering('volunteering');

  const Interest(this.key);

  /// Stored. Never change one that has been released.
  final String key;

  static const most = 6;

  /// Leaves out what this version of the app does not know yet.
  static List<Interest> fromKeys(Iterable<Object?> keys) => [
    for (final key in keys) ...values.where((i) => i.key == key),
  ];
}
