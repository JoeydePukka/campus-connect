import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../backend/backend_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/common.dart';
import '../domain/admin_repository.dart';

final _adminProvider = Provider((ref) => ref.watch(backendProvider).admin);

/// Only decides what to show. The server decides what anyone gets.
final amAdminProvider = FutureProvider<bool>((ref) async {
  if (ref.watch(currentUserIdProvider) == null) return false;
  return ref.watch(_adminProvider).amAdmin();
});

final _overviewProvider = FutureProvider.autoDispose.family<AdminOverview, int>(
  (ref, days) {
    ref.watch(currentUserIdProvider);
    return ref.watch(_adminProvider).overview(days);
  },
);

final _accountsProvider = FutureProvider.autoDispose
    .family<AdminPage<AdminAccount>, AdminAccountQuery>((ref, query) {
      ref.watch(currentUserIdProvider);
      return ref.watch(_adminProvider).accounts(query);
    });

final _signInsProvider = FutureProvider.autoDispose
    .family<(AdminPage<AdminSignIn>, DateTime?), int>((ref, offset) {
      ref.watch(currentUserIdProvider);
      return ref.watch(_adminProvider).signIns(offset);
    });

class AdminScreen extends ConsumerWidget {
  const AdminScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final admin = ref.watch(amAdminProvider);
    if (admin.value != true) {
      return Scaffold(
        appBar: AppBar(
          leading: BackButton(onPressed: () => context.go('/home')),
        ),
        body: AsyncBody(
          value: admin,
          onRetry: () => ref.invalidate(amAdminProvider),
          builder: (_) => EmptyState(icon: Icons.search_off, text: l.notFound),
        ),
      );
    }
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        // Dark in both themes and without the tab bar: not a page of the app
        // that students use.
        appBar: AppBar(
          backgroundColor: AppColors.ink,
          foregroundColor: Colors.white,
          leading: BackButton(onPressed: () => context.go('/profile/settings')),
          title: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: AppSpacing.sm,
            children: [
              const Icon(Icons.shield_outlined),
              Flexible(child: Text(l.adminTitle)),
            ],
          ),
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.center,
            labelColor: Colors.white,
            unselectedLabelColor: AppColors.nightMuted,
            indicatorColor: Colors.white,
            tabs: [
              Tab(text: l.adminOverview),
              Tab(text: l.adminUsers),
              Tab(text: l.adminSignIns),
            ],
          ),
        ),
        body: const SafeArea(
          child: TabBarView(children: [_Overview(), _Accounts(), _SignIns()]),
        ),
      ),
    );
  }
}

class _Page extends StatelessWidget {
  const _Page(this.children);
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 960),
      child: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: children,
      ),
    ),
  );
}

class _Overview extends ConsumerStatefulWidget {
  const _Overview();

  @override
  ConsumerState<_Overview> createState() => _OverviewState();
}

class _OverviewState extends ConsumerState<_Overview> {
  int _days = 7;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final colors = CampusColors.of(context);
    final provider = _overviewProvider(_days);
    return _Page([
      Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.sm,
        children: [
          for (final days in [7, 30, 90])
            ChoiceChip(
              label: Text(l.adminPeriod(days)),
              selected: _days == days,
              onSelected: (_) => setState(() => _days = days),
            ),
          IconButton(
            tooltip: l.adminRefresh,
            onPressed: () => ref.invalidate(provider),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      const SizedBox(height: AppSpacing.md),
      AsyncBody(
        value: ref.watch(provider),
        onRetry: () => ref.invalidate(provider),
        builder: (o) => Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _Number(l.adminOnline, l.adminNow, o.online, colors.jade),
            _Number(l.adminOnline, l.adminRecent, o.active, colors.blue),
            _Number(l.adminTotal, null, o.accounts, colors.violet),
            _Number(
              l.adminNew,
              l.adminPeriod(_days),
              o.newAccounts,
              colors.jade,
            ),
            _Number(
              l.adminSignedIn,
              l.adminPeriod(_days),
              o.signedIn,
              colors.blue,
            ),
          ],
        ),
      ),
    ]);
  }
}

class _Number extends StatelessWidget {
  const _Number(this.label, this.period, this.value, this.accent);
  final String label;
  final String? period;
  final int value;
  final Accent accent;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return MergeSemantics(
      child: Container(
        width: 288,
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: ShapeDecoration(color: accent.tint, shape: AppShapes.card),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _whole(context, value),
              style: text.displaySmall?.copyWith(
                color: accent.color,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(label, style: text.titleMedium),
            if (period case final period?) Text(period, style: text.bodySmall),
          ],
        ),
      ),
    );
  }
}

class _Accounts extends ConsumerStatefulWidget {
  const _Accounts();

  @override
  ConsumerState<_Accounts> createState() => _AccountsState();
}

class _AccountsState extends ConsumerState<_Accounts>
    with AutomaticKeepAliveClientMixin {
  AdminAccountQuery _query = (
    search: '',
    order: AdminOrder.created,
    descending: true,
    offset: 0,
  );
  Timer? _typing;

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _typing?.cancel();
    super.dispose();
  }

  void _ask({
    String? search,
    AdminOrder? order,
    bool? descending,
    int offset = 0,
  }) => setState(
    () => _query = (
      search: search ?? _query.search,
      order: order ?? _query.order,
      descending: descending ?? _query.descending,
      offset: offset,
    ),
  );

  void _search(String text, {bool now = false}) {
    _typing?.cancel();
    void ask() {
      if (mounted && text.trim() != _query.search) _ask(search: text.trim());
    }

    if (now) return ask();
    _typing = Timer(const Duration(milliseconds: 400), ask);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l = AppLocalizations.of(context);
    final provider = _accountsProvider(_query);
    return _Page([
      TextField(
        onChanged: _search,
        onSubmitted: (text) => _search(text, now: true),
        maxLength: 100,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          prefixIcon: const Icon(Icons.search),
          labelText: l.adminSearch,
          counterText: '',
        ),
      ),
      const SizedBox(height: AppSpacing.sm),
      Row(
        children: [
          Expanded(
            child: DropdownButton<AdminOrder>(
              isExpanded: true,
              itemHeight: null,
              value: _query.order,
              onChanged: (order) => _ask(
                order: order,
                descending:
                    order == AdminOrder.created || order == AdminOrder.signedIn,
              ),
              items: [
                for (final (order, label) in [
                  (AdminOrder.created, l.adminCreated),
                  (AdminOrder.signedIn, l.adminLastSignIn),
                  (AdminOrder.email, l.email),
                  (AdminOrder.username, l.username),
                ])
                  DropdownMenuItem(value: order, child: Text(label)),
              ],
            ),
          ),
          IconButton(
            tooltip: l.adminReverse,
            onPressed: () => _ask(descending: !_query.descending),
            icon: Icon(
              _query.descending ? Icons.arrow_downward : Icons.arrow_upward,
            ),
          ),
        ],
      ),
      Text(l.adminHourNote, style: Theme.of(context).textTheme.bodySmall),
      const SizedBox(height: AppSpacing.sm),
      AsyncBody(
        value: ref.watch(provider),
        onRetry: () => ref.invalidate(provider),
        builder: (page) => _List(
          page: page,
          offset: _query.offset,
          onOffset: (offset) => _ask(offset: offset),
          row: (a) => _Row(
            email: a.email,
            username: a.username,
            facts: [
              (l.adminCreated, _time(context, a.createdAt)),
              (
                l.adminLastSignIn,
                a.lastSignInAt == null
                    ? l.adminUnknown
                    : _time(context, a.lastSignInAt!),
              ),
            ],
          ),
        ),
      ),
    ]);
  }
}

class _SignIns extends ConsumerStatefulWidget {
  const _SignIns();

  @override
  ConsumerState<_SignIns> createState() => _SignInsState();
}

class _SignInsState extends ConsumerState<_SignIns>
    with AutomaticKeepAliveClientMixin {
  int _offset = 0;

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l = AppLocalizations.of(context);
    final small = Theme.of(context).textTheme.bodySmall;
    final provider = _signInsProvider(_offset);
    return _Page([
      AsyncBody(
        value: ref.watch(provider),
        onRetry: () => ref.invalidate(provider),
        builder: (data) {
          final (page, since) = data;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (since != null)
                Text(l.adminSince(_time(context, since)), style: small),
              Text(l.adminHourNote, style: small),
              const SizedBox(height: AppSpacing.sm),
              _List(
                page: page,
                offset: _offset,
                onOffset: (offset) => setState(() => _offset = offset),
                row: (s) => _Row(
                  email: s.email,
                  username: s.username,
                  facts: [
                    (
                      s.earlier ? l.adminEarlier : l.adminSucceeded,
                      _time(context, s.at),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    ]);
  }
}

class _List<T> extends StatelessWidget {
  const _List({
    required this.page,
    required this.offset,
    required this.onOffset,
    required this.row,
  });
  final AdminPage<T> page;
  final int offset;
  final ValueChanged<int> onOffset;
  final Widget Function(T item) row;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    if (page.items.isEmpty && offset == 0) {
      return EmptyState(icon: Icons.inbox_outlined, text: l.adminNone);
    }
    final end = offset + page.items.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final item in page.items) ...[row(item), const Divider(height: 1)],
        const SizedBox(height: AppSpacing.sm),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: AppSpacing.sm,
          children: [
            IconButton(
              tooltip: l.adminPrevious,
              onPressed: offset == 0
                  ? null
                  : () => onOffset(offset - AdminRepository.pageSize),
              icon: const Icon(Icons.chevron_left),
            ),
            if (page.items.isNotEmpty)
              Flexible(
                child: Text(
                  l.adminRange(
                    _whole(context, offset + 1),
                    _whole(context, end),
                    _whole(context, page.total),
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            IconButton(
              tooltip: l.adminNext,
              onPressed: page.items.isEmpty || end >= page.total
                  ? null
                  : () => onOffset(offset + AdminRepository.pageSize),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
      ],
    );
  }
}

/// Side by side where there is room, below each other on a phone.
class _Row extends StatelessWidget {
  const _Row({
    required this.email,
    required this.username,
    required this.facts,
  });
  final String? email;
  final String? username;
  final List<(String, String)> facts;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final muted = text.bodySmall?.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    final who = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Left to right in Arabic too.
        Text(
          email == null ? l.adminUnknown : '\u2066$email\u2069',
          style: text.titleSmall,
        ),
        Text(
          username == null
              ? '${l.username}: ${l.adminUnknown}'
              : atUsername(username!),
        ),
      ],
    );
    final cells = [
      for (final (label, value) in facts)
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: muted),
            Text(value),
          ],
        ),
    ];
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: LayoutBuilder(
          builder: (context, space) =>
              space.maxWidth >= MediaQuery.textScalerOf(context).scale(620)
              ? Row(
                  spacing: AppSpacing.md,
                  children: [
                    Expanded(flex: 2, child: who),
                    for (final cell in cells) Expanded(child: cell),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: AppSpacing.sm,
                  children: [
                    who,
                    Wrap(
                      spacing: AppSpacing.lg,
                      runSpacing: AppSpacing.sm,
                      children: cells,
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

String _time(BuildContext context, DateTime time) => (DateFormat.yMMMd(
  Localizations.localeOf(context).toString(),
).add_jm()..useNativeDigits = false).format(time);

/// Every digit: "1.2K" is not an answer here.
String _whole(BuildContext context, int value) =>
    NumberFormat.decimalPattern(Localizations.localeOf(context).toString())
        .format(value);
