import '../models/translation.dart';

abstract interface class TranslationRepository {
  Future<Translation> get(TranslationRequest request);
}
