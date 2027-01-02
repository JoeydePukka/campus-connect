import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../backend/backend_providers.dart';
import '../../features/admin/presentation/admin_screen.dart';
import '../../features/anonymous/presentation/anonymous_screens.dart';
import '../../features/authentication/presentation/auth_screen.dart';
import '../../features/authentication/presentation/choose_username_screen.dart';
import '../../features/authentication/presentation/new_password_screen.dart';
import '../../features/campus_feed/presentation/feed_screen.dart';
import '../../features/campus_feed/presentation/post_screen.dart';
import '../../features/friends/presentation/friends_screen.dart';
import '../../features/groups/domain/groups_repository.dart';
import '../../features/groups/presentation/find_groups_screen.dart';
import '../../features/groups/presentation/group_info_screen.dart';
import '../../features/groups/presentation/group_members_screen.dart';
import '../../features/groups/presentation/group_post_screen.dart';
import '../../features/groups/presentation/group_topics_screen.dart';
import '../../features/home/presentation/app_shell.dart';
import '../../features/messaging/presentation/messages_screen.dart';
import '../../features/notifications/presentation/notification_tap.dart';
import '../../features/notifications/presentation/notifications_screen.dart';
import '../../features/onboarding/presentation/onboarding_screen.dart';
import '../../features/profile/presentation/activity_screen.dart';
import '../../features/profile/presentation/profile_screen.dart';
import '../../features/settings/presentation/settings_screen.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../shared/widgets/common.dart';
import '../localization/preferences_controller.dart';

final _emailedLink = RegExp('^/?(access_token|error|error_code)=');

GroupSpace? _side(GoRouterState state) =>
    GroupSpace.values.asNameMap()[state.uri.queryParameters['side']];

/// Where a page is now that groups are in Messages. Links to the earlier places
/// are in chats, in notifications on phones and in browsers' histories.
String? _moved(Uri uri) => switch (uri.pathSegments) {
  ['groups'] => '/messages/groups',
  ['groups', final id] => '/messages/group/$id',
  ['groups', final id, 'members'] => '/messages/group/$id/members',
  ['groups', final id, 'post', final post] => Uri(
    path: '/messages/group/$id/topics/$post',
    query: uri.hasQuery ? uri.query : null,
  ).toString(),
  _ => null,
};

/// Created once. Session changes refresh redirects; language changes do not
/// touch the router, so the current page is kept.
final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier(0);
  ref.listen(sessionProvider, (_, _) => refresh.value++);
  final router = GoRouter(
    initialLocation: '/home',
    refreshListenable: refresh,
    redirect: (context, state) {
      // Emailed links end in "#access_token=..." or "#error=...", which looks
      // like a page. Supabase has handled it by now, so never keep it.
      if (_emailedLink.hasMatch(state.uri.toString())) return '/home';
      final session = ref.read(sessionProvider);
      final path = state.uri.path;
      if (session.isLoading && !session.hasValue) {
        return path == '/loading'
            ? null
            : Uri(
                path: '/loading',
                queryParameters: {'from': state.uri.toString()},
              ).toString();
      }
      final from = state.uri.queryParameters['from'];
      final public = const {
        '/loading',
        '/welcome',
        '/sign-in',
        '/new-password',
        '/choose-username',
      }.contains(path);
      if (session.value == null) {
        if (path == '/welcome' || path == '/sign-in') return null;
        final start = ref.read(languageProvider.notifier).hasChosen
            ? '/sign-in'
            : '/welcome';
        return Uri(
          path: start,
          queryParameters: public
              ? (from == null ? null : {'from': from})
              : {'from': state.uri.toString()},
        ).toString();
      }
      // These steps come first, and then the page that was asked for.
      String? step(String page) => path == page
          ? null
          : Uri(
              path: page,
              queryParameters: public
                  ? (from == null ? null : {'from': from})
                  : {'from': state.uri.toString()},
            ).toString();
      if (session.value!.mustSetPassword) return step('/new-password');
      if (session.value!.mustChooseUsername) return step('/choose-username');
      if (!public) return _moved(state.uri);
      // Only ever return to a page inside the app.
      return from != null && from.startsWith('/') && !from.startsWith('//')
          ? from
          : '/home';
    },
    errorBuilder: (context, _) => Scaffold(
      appBar: AppBar(),
      body: EmptyState(
        icon: Icons.search_off,
        text: AppLocalizations.of(context).notFound,
      ),
    ),
    routes: [
      GoRoute(
        path: '/loading',
        builder: (_, _) =>
            const Scaffold(body: Center(child: CircularProgressIndicator())),
      ),
      GoRoute(path: '/welcome', builder: (_, _) => const OnboardingScreen()),
      GoRoute(path: '/sign-in', builder: (_, _) => const AuthScreen()),
      GoRoute(
        path: '/new-password',
        builder: (_, _) => const NewPasswordScreen(),
      ),
      GoRoute(
        path: '/choose-username',
        builder: (_, _) => const ChooseUsernameScreen(),
      ),
      GoRoute(path: '/admin', builder: (_, _) => const AdminScreen()),
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => AppShell(shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home',
                builder: (_, _) => const FeedScreen(),
                routes: [
                  GoRoute(
                    path: 'notifications',
                    builder: (_, s) => switch (s.uri.queryParameters['open']) {
                      null || '' => const NotificationsScreen(),
                      final id => NotificationTap(id, key: ValueKey(id)),
                    },
                  ),
                  GoRoute(
                    path: 'post/:id',
                    builder: (_, s) => PostScreen(
                      s.pathParameters['id']!,
                      showComment: s.uri.queryParameters['comment'],
                      startWithReply: s.uri.queryParameters['reply'] == '1',
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/anonymous',
                builder: (_, _) => const AnonymousScreen(),
                routes: [
                  GoRoute(
                    path: ':id',
                    builder: (_, s) => AnonymousThreadScreen(
                      s.pathParameters['id']!,
                      showComment: s.uri.queryParameters['comment'],
                      startWithReply: s.uri.queryParameters['reply'] == '1',
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/messages',
                builder: (_, _) => const MessagesScreen(),
              ),
              GoRoute(
                path: '/messages/groups',
                builder: (_, _) => const FindGroupsScreen(),
              ),
              GoRoute(
                path: '/messages/group/:id',
                builder: (_, s) => MessagesScreen(
                  groupId: s.pathParameters['id'],
                  groupSide: _side(s),
                ),
                // Above the chat, which keeps its place and what was being
                // written.
                routes: [
                  GoRoute(
                    path: 'info',
                    builder: (_, s) => GroupInfoScreen(
                      s.pathParameters['id']!,
                      key: ValueKey(s.pathParameters['id']),
                    ),
                  ),
                  GoRoute(
                    path: 'members',
                    builder: (_, s) =>
                        GroupMembersScreen(s.pathParameters['id']!),
                  ),
                  GoRoute(
                    path: 'topics',
                    builder: (_, s) => GroupTopicsScreen(
                      s.pathParameters['id']!,
                      side: _side(s),
                      key: ValueKey(s.pathParameters['id']),
                    ),
                    routes: [
                      GoRoute(
                        path: ':post',
                        builder: (_, s) => GroupPostScreen(
                          s.pathParameters['id']!,
                          s.pathParameters['post']!,
                          showComment: s.uri.queryParameters['comment'],
                          key: ValueKey(s.pathParameters['post']),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              GoRoute(
                path: '/messages/:id',
                builder: (_, s) =>
                    MessagesScreen(conversationId: s.pathParameters['id']),
              ),
              GoRoute(
                path: '/messages/alias/:id',
                builder: (_, s) =>
                    MessagesScreen(aliasChatId: s.pathParameters['id']),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/profile',
                builder: (_, _) => const ProfileScreen(),
                routes: [
                  GoRoute(
                    path: 'friends',
                    builder: (_, _) => const FriendsScreen(),
                  ),
                  GoRoute(
                    path: 'activity',
                    builder: (_, _) => const ActivityScreen(),
                  ),
                  GoRoute(
                    path: 'settings',
                    builder: (_, _) => const SettingsScreen(),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
  );
  ref.onDispose(() {
    router.dispose();
    refresh.dispose();
  });
  return router;
});
