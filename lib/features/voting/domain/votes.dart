import '../../../shared/models/content.dart';

enum Vote {
  up(1),
  down(-1);

  const Vote(this.value);
  final int value;

  static Vote? of(int value) => switch (value) {
    1 => up,
    -1 => down,
    _ => null,
  };
}

/// Upvotes minus downvotes, and the reader's own vote. Who else voted is never
/// sent to the app.
class Votes {
  const Votes({this.score = 0, this.mine});

  final int score;
  final Vote? mine;

  /// The same item once the reader votes [next], or takes the vote back.
  Votes after(Vote? next) =>
      Votes(score: score - (mine?.value ?? 0) + (next?.value ?? 0), mine: next);

  @override
  bool operator ==(Object other) =>
      other is Votes && other.score == score && other.mine == mine;

  @override
  int get hashCode => Object.hash(score, mine);
}

abstract interface class VotesRepository {
  /// Null takes the vote back. Voting the same way twice changes nothing.
  Future<void> cast(ContentRef item, Vote? vote);
}
