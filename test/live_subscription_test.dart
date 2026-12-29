import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:campus_connect/backend/supabase/supabase_backend.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('asks for new and changed rows, never for deletions', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    final joined = Completer<String>();
    server.listen((request) async {
      final socket = await WebSocketTransformer.upgrade(request);
      socket.listen((message) {
        if ('$message'.contains('phx_join') && !joined.isCompleted) {
          joined.complete('$message');
        }
      });
    });

    final client = SupabaseClient('http://127.0.0.1:${server.port}', 'key');
    addTearDown(client.dispose);
    final listening = SupabaseLive(client).watchChanges().listen((_) {});
    addTearDown(listening.cancel);

    final message = await joined.future.timeout(const Duration(seconds: 10));
    final asked = <String>{};
    void collect(Object? value) {
      if (value is List) value.forEach(collect);
      if (value is! Map) return;
      if (value['postgres_changes'] case final List<dynamic> changes) {
        for (final change in changes.cast<Map<String, dynamic>>()) {
          asked.add('${change['table']} ${change['event']}');
        }
      }
      value.values.forEach(collect);
    }

    collect(jsonDecode(message));
    expect(asked, {
      for (final table in [
        'posts',
        'post_comments',
        'anonymous_threads',
        'anonymous_comments',
      ])
        for (final event in ['INSERT', 'UPDATE']) '$table $event',
    });
  });
}
