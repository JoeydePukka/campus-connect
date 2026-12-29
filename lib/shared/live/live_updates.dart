import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../backend/backend_providers.dart';

/// Parts of the app that change when other students write.
enum LiveArea { feed, anonymous }

abstract interface class LiveUpdates {
  /// Says that something in an area changed, never what: readers fetch again,
  /// so access rules apply and nothing can be shown twice. Also emits after a
  /// lost connection returns, because changes may have been missed.
  Stream<LiveArea> watchChanges();
}

/// Counts returns to the app. While it is in the background the connection may
/// have been closed, so whatever watches this reads again.
final resumeProvider = NotifierProvider<_Resume, int>(_Resume.new);

class _Resume extends Notifier<int> {
  @override
  int build() {
    final listener = AppLifecycleListener(onResume: () => state++);
    ref.onDispose(listener.dispose);
    return 0;
  }
}

final _changesProvider = Provider<Stream<LiveArea>>((ref) {
  if (ref.watch(currentUserIdProvider) == null) return const Stream.empty();
  return ref.watch(backendProvider).live.watchChanges();
});

/// Watched by data that should stay current. Many changes at once cause one
/// new read, not one each.
final liveProvider = NotifierProvider.family<_Live, int, LiveArea>(_Live.new);

class _Live extends Notifier<int> {
  _Live(this.area);
  final LiveArea area;

  static const _pause = Duration(milliseconds: 500);
  int _count = 0;

  @override
  int build() {
    Timer? timer;
    final changes = ref
        .watch(_changesProvider)
        .where((changed) => changed == area)
        .listen(
          (_) => timer ??= Timer(_pause, () {
            timer = null;
            state = ++_count;
          }),
        );
    ref.onDispose(() {
      timer?.cancel();
      unawaited(changes.cancel());
    });
    ref.watch(resumeProvider);
    return ++_count;
  }
}
