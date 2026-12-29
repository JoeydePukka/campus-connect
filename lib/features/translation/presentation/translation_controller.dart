import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../backend/backend_providers.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/localization/preferences_controller.dart';
import '../../../shared/models/content.dart';
import '../data/caching_translation_repository.dart';
import '../models/translation.dart';
import '../services/translation_service.dart';

final translationServiceProvider = Provider<TranslationService>((ref) {
  // A new user gets an empty cache.
  ref.watch(currentUserIdProvider);
  return TranslationService(
    CachingTranslationRepository(ref.watch(backendProvider).translation),
  );
});

/// The original is always what is stored; this only decides what to display.
sealed class TranslationView {
  const TranslationView();
}

class ShowingOriginal extends TranslationView {
  const ShowingOriginal([this.ready]);

  /// Set once translated, so See translation is instant.
  final Translation? ready;
}

class Translating extends TranslationView {
  const Translating();
}

class ShowingTranslation extends TranslationView {
  const ShowingTranslation(this.translation);
  final Translation translation;
}

class TranslationFailed extends TranslationView {
  const TranslationFailed(this.failure);
  final AppFailure failure;
}

class TranslationController extends Notifier<TranslationView> {
  TranslationController(this.content);
  final ContentRef content;
  int _request = 0;

  @override
  TranslationView build() {
    // A new interface language means a new target, so start again.
    ref.watch(languageProvider);
    ref.watch(currentUserIdProvider);
    _request++;
    return const ShowingOriginal();
  }

  Future<void> translate(UserContent source) async {
    if (state is Translating) return;
    final request = ++_request;
    final target = ref.read(languageProvider);
    state = const Translating();
    TranslationView next;
    try {
      final result = await ref
          .read(translationServiceProvider)
          .translate(source, target);
      next = ShowingTranslation(result);
    } catch (error) {
      next = TranslationFailed(AppFailure.from(error));
    }
    // Ignore answers for a language or user that is no longer current.
    if (ref.mounted && request == _request) state = next;
  }

  void showOriginal() {
    if (state case ShowingTranslation(:final translation)) {
      state = ShowingOriginal(translation);
    }
  }

  void showTranslation() {
    if (state case ShowingOriginal(ready: final ready?)) {
      state = ShowingTranslation(ready);
    }
  }
}

final translationControllerProvider = NotifierProvider.autoDispose
    .family<TranslationController, TranslationView, ContentRef>(
      TranslationController.new,
    );
