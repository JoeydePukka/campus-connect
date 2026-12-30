import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'chat_receipts_providers.dart';

/// The chats in which the other student is typing right now, by id.
final typingProvider = NotifierProvider<_Typing, Set<String>>(_Typing.new);

class _Typing extends Notifier<Set<String>> {
  /// Longer than the four seconds between two signals. A signal that is never
  /// taken back, because an app was closed, ends by itself.
  static const _shown = Duration(seconds: 6);

  final _timers = <String, Timer>{};

  /// The last signal of each chat. Null until the chats have loaded: what was
  /// there before may be long over.
  Map<String, DateTime?>? _seen;

  @override
  Set<String> build() {
    ref.onDispose(() {
      for (final timer in _timers.values) {
        timer.cancel();
      }
      _timers.clear();
    });
    _seen = null;
    ref.listen(chatSummariesProvider, (_, chats) {
      if (chats.isLoading || !chats.hasValue) {
        _seen = null;
        return;
      }
      final now = {
        for (final chat in chats.requireValue.values)
          chat.chatId: chat.otherTyping,
      };
      final seen = _seen;
      _seen = now;
      if (seen == null) return;
      for (final id in {...state, ...now.keys}) {
        final signal = now[id];
        if (signal == null) {
          _hide(id);
        } else if (signal != seen[id]) {
          _timers.remove(id)?.cancel();
          _timers[id] = Timer(_shown, () => _hide(id));
          if (!state.contains(id)) state = {...state, id};
        }
      }
    }, fireImmediately: true);
    return const {};
  }

  void _hide(String id) {
    _timers.remove(id)?.cancel();
    if (state.contains(id)) state = {...state}..remove(id);
  }
}
