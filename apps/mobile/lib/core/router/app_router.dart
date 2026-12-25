import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/presentation/auth_page.dart';
import '../../features/games/presentation/games_page.dart';
import '../../features/games/presentation/firebase_game_page.dart';
import '../../features/games/presentation/baloot_game_page.dart';
import '../../features/diagnostics/presentation/health_diagnostic_page.dart';
import '../../features/gifts/presentation/gift_gallery_page.dart';
import '../../features/profile/presentation/profile_page.dart';
import '../../features/profile/presentation/premium_pages.dart';
import '../../features/messages/presentation/messages_page.dart';
import '../../features/messages/presentation/support_chat_page.dart';
import '../../features/rooms/presentation/room_detail_page.dart';
import '../../features/rooms/presentation/rooms_page.dart';
import '../../features/settings/presentation/settings_page.dart';
import '../../features/wallet/presentation/wallet_page.dart';
import '../../shared/widgets/app_shell.dart';

List<RouteBase> debugHealthRoutes({required bool enabled}) {
  if (!enabled) {
    return const [];
  }
  return [
    GoRoute(
      path: '/debug/health',
      builder: (_, _) => const HealthDiagnosticPage(),
    ),
  ];
}

final appRouter = GoRouter(
  initialLocation: '/auth',
  routes: [
    GoRoute(path: '/', redirect: (context, state) => '/auth'),
    GoRoute(path: '/auth', builder: (_, _) => const AuthPage()),
    GoRoute(path: '/home', redirect: (context, state) => '/rooms'),
    GoRoute(path: '/discover', redirect: (context, state) => '/rooms'),
    GoRoute(path: '/moments', redirect: (context, state) => '/messages'),
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) =>
          AppShell(navigationShell: navigationShell),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/rooms',
              builder: (_, _) => const RoomsPage(),
              routes: [
                GoRoute(
                  path: 'room/:roomId',
                  builder: (context, state) => RoomDetailPage(
                    key: ValueKey(state.pathParameters['roomId']),
                    roomId: state.pathParameters['roomId']!,
                    autoJoinFirstSeat:
                        state.uri.queryParameters['autoJoin'] == '1',
                  ),
                ),
              ],
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(path: '/messages', builder: (_, _) => const MessagesPage()),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(path: '/profile', builder: (_, _) => const ProfilePage()),
          ],
        ),
      ],
    ),
    GoRoute(
      path: '/room/:roomId',
      redirect: (context, state) {
        final roomId = Uri.encodeComponent(state.pathParameters['roomId']!);
        final autoJoin = state.uri.queryParameters['autoJoin'] == '1'
            ? '?autoJoin=1'
            : '';
        return '/rooms/room/$roomId$autoJoin';
      },
    ),
    GoRoute(
      path: '/profile/detail',
      builder: (_, state) {
        final data = state.extra is Map
            ? Map<String, dynamic>.from(state.extra! as Map)
            : const <String, dynamic>{};
        return ProfileDetailPage(
          displayName: data['displayName']?.toString(),
          handle: data['handle']?.toString(),
          userId: data['userId']?.toString(),
          isOwnProfile:
              data['isOwnProfile'] == true || data['isOwnProfile'] == 'true',
        );
      },
    ),
    GoRoute(path: '/vip', builder: (_, _) => const VipPage()),
    GoRoute(path: '/nobility', builder: (_, _) => const NobilityPage()),
    GoRoute(
      path: '/activity/:section',
      builder: (_, state) =>
          ActivityDetailPage(section: state.pathParameters['section']!),
    ),
    GoRoute(
      path: '/room/:roomId/share',
      builder: (_, state) =>
          RoomSharePage(roomId: state.pathParameters['roomId']!),
    ),
    GoRoute(
      path: '/settings/blocked',
      builder: (_, _) => const BlockedListPage(),
    ),
    GoRoute(path: '/wallet', builder: (_, _) => const WalletPage()),
    GoRoute(
      path: '/messages/support',
      builder: (_, _) => const SupportChatPage(),
    ),
    GoRoute(
      path: '/messages/direct/:peerId',
      builder: (_, state) => SupportChatPage(
        peerId: state.pathParameters['peerId']!,
        peerName: state.extra?.toString(),
      ),
    ),
    GoRoute(path: '/gifts', builder: (_, _) => const GiftGalleryPage()),
    GoRoute(path: '/games', builder: (_, _) => const GamesPage()),
    GoRoute(
      path: '/games/:gameId',
      builder: (context, state) {
        final slug = state.pathParameters['gameId']!;
        if (slug == 'baloot') {
          return BalootGamePage(
            roomId: state.uri.queryParameters['roomId'] ?? '',
          );
        }
        if (slug == 'riddle' ||
            slug == 'mafia' ||
            slug == 'ludo' ||
            slug == 'trix') {
          final isRiddle = slug == 'riddle';
          final isMafia = slug == 'mafia';
          final isLudo = slug == 'ludo';
          final isTrix = slug == 'trix';
          return FirebaseGamePage(
            roomId: state.uri.queryParameters['roomId'] ?? '',
            assetPath: isRiddle
                ? 'assets/games/riddle.html'
                : isMafia
                ? 'assets/games/mafia.html'
                : isLudo
                ? 'assets/games/ludo.html'
                : isTrix
                ? 'assets/games/trix.html'
                : 'assets/games/liar.html',
            title: isRiddle
                ? 'اللغز الصوتي'
                : isMafia
                ? 'مافيا'
                : isLudo
                ? 'لودو'
                : isTrix
                ? 'تركس'
                : 'مين الكاذب',
          );
        }
        final name = GamesPage.nameFromSlug(slug);
        final description = state.extra is String
            ? state.extra as String
            : 'Room game session';
        return GameSessionPage(gameName: name, description: description);
      },
    ),
    GoRoute(path: '/settings', builder: (_, _) => const SettingsPage()),
    ...debugHealthRoutes(enabled: kDebugMode),
  ],
);
