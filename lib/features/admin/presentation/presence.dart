import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../backend/backend_providers.dart';

/// Tells the server now and then that the app is open, so that the admin page
/// can count how many are here. Nothing in the app shows it to students. Silent
/// while the app is out of sight; the server then forgets by itself.
final presenceProvider = Provider<void>((ref) {
  if (ref.watch(currentUserIdProvider) == null) return;
  final admin = ref.watch(backendProvider).admin;

  Future<void> say() async {
    try {
      await admin.stillHere();
    } catch (error) {
      // Only a number is missing. The next one follows.
      debugPrint('presence: ${error.runtimeType}');
    }
  }

  Timer? timer;
  void start() {
    if (timer != null) return;
    timer = Timer.periodic(presenceInterval, (_) => unawaited(say()));
    unawaited(say());
  }

  void stop() {
    timer?.cancel();
    timer = null;
  }

  final lifecycle = AppLifecycleListener(onShow: start, onHide: stop);
  ref.onDispose(() {
    lifecycle.dispose();
    stop();
  });
  final now = WidgetsBinding.instance.lifecycleState;
  if (now != AppLifecycleState.hidden && now != AppLifecycleState.paused) {
    start();
  }
});

/// The server counts someone as online for two minutes, so one may be lost.
const presenceInterval = Duration(minutes: 1);
