import '../domain/translation_provider.dart';
import '../domain/translation_repository.dart';
import '../models/translation.dart';

/// Keeps recent translations in memory and merges identical requests.
///
/// The shared, permanent cache is on the server. This one is never written to
/// disk because it can hold private messages, and it is discarded when the
/// signed-in user changes. Failures are not cached, so Retry works.
class CachingTranslationRepository implements TranslationRepository {
  CachingTranslationRepository(this._provider, {this.capacity = 200});

  final TranslationProvider _provider;
  final int capacity;
  // Dart maps keep insertion order, which gives least-recently-used eviction.
  final _cache = <TranslationRequest, Translation>{};
  final _inFlight = <TranslationRequest, Future<Translation>>{};

  @override
  Future<Translation> get(TranslationRequest request) {
    final hit = _cache.remove(request);
    if (hit != null) {
      _cache[request] = hit;
      return Future.value(hit);
    }
    return _inFlight[request] ??= _fetch(request);
  }

  Future<Translation> _fetch(TranslationRequest request) async {
    try {
      final result = await _provider.translate(request);
      _cache[request] = result;
      if (_cache.length > capacity) _cache.remove(_cache.keys.first);
      return result;
    } finally {
      _inFlight.remove(request);
    }
  }
}
