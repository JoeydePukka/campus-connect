/// One page of a longer list.
class AdminPage<T> {
  const AdminPage(this.items, this.total);
  final List<T> items;
  final int total;
}

class AdminOverview {
  const AdminOverview({
    required this.accounts,
    required this.newAccounts,
    required this.signedIn,
  });
  final int accounts;

  /// In the chosen period.
  final int newAccounts;
  final int signedIn;
}

class AdminAccount {
  const AdminAccount({
    required this.createdAt,
    this.email,
    this.username,
    this.lastSignInAt,
  });
  final String? email;

  /// Null until chosen.
  final String? username;
  final DateTime createdAt;
  final DateTime? lastSignInAt;
}

class AdminSignIn {
  const AdminSignIn({
    required this.at,
    required this.earlier,
    this.email,
    this.username,
  });
  final String? email;
  final String? username;
  final DateTime at;

  /// From before sign-ins were recorded, when only some were still known.
  final bool earlier;
}

enum AdminOrder { created, signedIn, email, username }

typedef AdminAccountQuery = ({
  String search,
  AdminOrder order,
  bool descending,
  int offset,
});

/// For the people who run Campus Connect. The server refuses everyone else, so
/// hiding the page is only a courtesy. Times come to the hour.
abstract interface class AdminRepository {
  static const pageSize = 50;

  /// Whether to offer the page.
  Future<bool> amAdmin();
  Future<AdminOverview> overview(int days);
  Future<AdminPage<AdminAccount>> accounts(AdminAccountQuery query);

  /// Newest first, with the time from which the list is complete.
  Future<(AdminPage<AdminSignIn>, DateTime?)> signIns(int offset);
}
