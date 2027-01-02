import '../../core/errors/app_failure.dart';
import '../../features/admin/domain/admin_repository.dart';

/// Made-up accounts. As on the server, nobody is an admin unless it is said.
class FixtureAdmin implements AdminRepository {
  bool isAdmin = false;

  /// Makes the next request fail.
  AppFailure? failure;

  static final _start = DateTime(2026, 12, 30, 17);

  final _accounts = [
    for (var i = 0; i < 62; i++)
      AdminAccount(
        email: 'student$i@example.test',
        username: i == 1 ? null : 'student_$i',
        createdAt: _start.subtract(Duration(days: i)),
        lastSignInAt: i == 2 ? null : _start.subtract(Duration(hours: i * 3)),
      ),
  ];

  void _check() {
    if (!isAdmin) throw const AppFailure(FailureCode.permission);
    if (failure case final failure?) {
      this.failure = null;
      throw failure;
    }
  }

  static AdminPage<T> _page<T>(List<T> all, int offset) => AdminPage(
    all.skip(offset).take(AdminRepository.pageSize).toList(),
    all.length,
  );

  /// How often the app said that it is open.
  int signals = 0;
  int online = 5;

  @override
  Future<void> stillHere() async => signals++;

  @override
  Future<bool> amAdmin() async => isAdmin;

  @override
  Future<AdminOverview> overview(int days) async {
    _check();
    final from = _start.subtract(Duration(days: days));
    return AdminOverview(
      accounts: _accounts.length,
      newAccounts: _accounts.where((a) => a.createdAt.isAfter(from)).length,
      signedIn: _accounts
          .where((a) => a.lastSignInAt?.isAfter(from) ?? false)
          .length,
      online: online,
      active: 12,
    );
  }

  @override
  Future<AdminPage<AdminAccount>> accounts(AdminAccountQuery query) async {
    _check();
    final wanted = query.search.toLowerCase();
    final found = [
      for (final a in _accounts)
        if (a.email!.contains(wanted) || (a.username ?? '').contains(wanted)) a,
    ];
    Comparable<Object>? key(AdminAccount a) => switch (query.order) {
      AdminOrder.created => a.createdAt,
      AdminOrder.signedIn => a.lastSignInAt,
      AdminOrder.email => a.email,
      AdminOrder.username => a.username,
    };
    found.sort((a, b) {
      final (x, y) = (key(a), key(b));
      if (x == null || y == null) {
        return (x == null ? 1 : 0) - (y == null ? 1 : 0);
      }
      return query.descending ? y.compareTo(x) : x.compareTo(y);
    });
    return _page(found, query.offset);
  }

  @override
  Future<(AdminPage<AdminSignIn>, DateTime?)> signIns(int offset) async {
    _check();
    return (
      _page([
        for (final (i, a) in _accounts.indexed)
          if (a.lastSignInAt case final at?)
            AdminSignIn(
              email: a.email,
              username: a.username,
              at: at,
              earlier: i > 20,
            ),
      ], offset),
      _start.subtract(const Duration(hours: 60)),
    );
  }
}
