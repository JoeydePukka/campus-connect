import '../../../shared/models/content.dart';

enum ReportReason { harassment, privacy, sexual, spam, other }

abstract interface class SafetyRepository {
  Future<void> report(ContentRef content, ReportReason reason);
  Future<void> block(String userId);
}
