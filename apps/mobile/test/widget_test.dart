import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/state/app_locale_controller.dart';
import 'package:mobile/core/state/active_room_overlay.dart';
import 'package:mobile/core/router/app_router.dart';
import 'package:mobile/core/auth/session_storage.dart';
import 'package:mobile/core/localization/app_strings.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/core/theme/design_tokens.dart';
import 'package:mobile/features/auth/presentation/auth_page.dart';
import 'package:mobile/features/games/presentation/games_page.dart';
import 'package:mobile/features/rooms/presentation/rooms_page.dart';
import 'package:mobile/app.dart';
import 'package:mobile/shared/widgets/amir_components.dart';
import 'support/memory_secure_key_value_store.dart';

void main() {
  setUp(() {
    SessionStorage.setTestBackend(MemorySecureKeyValueStore());
    activeRoomOverlay.clear();
  });

  testWidgets('application starts in Arabic RTL', (tester) async {
    appRouter.go('/rooms');
    await tester.pumpWidget(const ProviderScope(child: AmirChatApp()));
    await tester.pumpAndSettle();

    expect(find.text('الغرف الصوتية'), findsWidgets);
    expect(
      Directionality.of(tester.element(find.text('الغرف الصوتية').first)),
      TextDirection.rtl,
    );
  });

  test('snackbars use high-contrast message and action colors', () {
    final snackBarTheme = AppTheme.dark().snackBarTheme;

    expect(snackBarTheme.contentTextStyle?.color, AmirColors.text);
    expect(snackBarTheme.actionTextColor, AmirColors.gold);
  });

  testWidgets('main destinations open their screens', (tester) async {
    await _pumpHome(tester);
    expect(find.text('Voice Rooms'), findsWidgets);

    final navigationBar = find.byType(NavigationBar);
    for (final destination in ['Messages', 'Profile']) {
      await tester.tap(
        find.descendant(of: navigationBar, matching: find.text(destination)),
      );
      await tester.pumpAndSettle();
      expect(find.text(destination), findsWidgets);
    }
  });

  testWidgets('room search requires a server account and shows no fake rooms', (
    tester,
  ) async {
    await _pumpHome(tester);
    final navigationBar = find.byType(NavigationBar);
    await tester.tap(
      find.descendant(of: navigationBar, matching: find.text('Voice Rooms')),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Search rooms or communities'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'room');
    await tester.pumpAndSettle();
    expect(find.byType(RoomCard), findsNothing);
  });

  testWidgets('room categories show no demo rooms', (tester) async {
    await _pumpHome(tester);
    final navigationBar = find.byType(NavigationBar);
    await tester.tap(
      find.descendant(of: navigationBar, matching: find.text('Voice Rooms')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Music'));
    await tester.pumpAndSettle();

    expect(find.byType(RoomCard), findsNothing);
  });

  testWidgets('guests are sent to sign in before opening room creation', (
    tester,
  ) async {
    await SessionStorage().clear();
    addTearDown(() => SessionStorage().clear());
    await _pumpHome(tester);

    await tester.tap(find.byTooltip('Create room'));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(AuthPage), findsOneWidget);
    expect(
      find.text('Sign in with a server account to create a room.'),
      findsOneWidget,
    );
  });

  testWidgets('debug builds expose the quick test account sign-in', (
    tester,
  ) async {
    appRouter.go('/auth');
    await tester.pumpWidget(const ProviderScope(child: AmirChatApp()));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.science_outlined), findsOneWidget);
  });

  testWidgets('room title validation rejects a one-character title', (
    tester,
  ) async {
    await SessionStorage().clear();
    addTearDown(() => SessionStorage().clear());
    await _pumpHome(tester);
    await SessionStorage().writeSession('test-server-token');

    await tester.tap(find.byTooltip('Create room'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'a');
    await tester.tap(find.widgetWithText(FilledButton, 'Create'));
    await tester.pumpAndSettle();

    expect(find.text('Use at least 2 characters.'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('room creation error displays the server response message', (
    tester,
  ) async {
    late AppStrings strings;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            strings = AppStrings.of(context);
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    final request = RequestOptions(path: '/api/rooms');
    final error = DioException(
      requestOptions: request,
      response: Response(
        requestOptions: request,
        statusCode: 401,
        data: {'message': 'Authentication is required.'},
      ),
    );

    expect(
      roomCreationErrorMessage(error, strings),
      'Authentication is required.',
    );
  });

  testWidgets('messages and profile use the Emperor shell', (tester) async {
    await _pumpHome(tester);
    final navigationBar = find.byType(NavigationBar);
    await tester.tap(
      find.descendant(of: navigationBar, matching: find.text('Messages')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Messages'), findsWidgets);

    await tester.tap(
      find.descendant(of: navigationBar, matching: find.text('Profile')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Profile'), findsWidgets);
  });

  testWidgets('profile detail exposes CP and unavailable feature states', (
    tester,
  ) async {
    await _pumpHome(tester);
    appRouter.go('/profile/detail');
    await tester.pumpAndSettle();

    expect(find.text('Special relationship (CP)'), findsOneWidget);
    expect(find.text('Badges'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('other-user profile menu offers block and records it locally', (
    tester,
  ) async {
    await _pumpHome(tester);
    appRouter.go(
      '/profile/detail',
      extra: <String, dynamic>{'userId': 'user-123'},
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Block').last);
    await tester.pumpAndSettle();

    expect(await SessionStorage().readBlockedUserIds(), ['user-123']);
    appRouter.go('/settings/blocked');
    await tester.pumpAndSettle();
    expect(find.text('user-123'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('friends tab exposes the server-backed friend search', (
    tester,
  ) async {
    await _pumpHome(tester);
    final navigationBar = find.byType(NavigationBar);
    await tester.tap(
      find.descendant(of: navigationBar, matching: find.text('Messages')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Friends'));
    await tester.pumpAndSettle();

    expect(find.text('Friends: 0 / 100'), findsOneWidget);
    expect(find.text('Search'), findsOneWidget);
    expect(
      find.text(
        'Friend search is unavailable until the friends API is configured.',
      ),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('VIP preview does not offer a fake purchase', (tester) async {
    await _pumpHome(tester);
    appRouter.go('/vip');
    await tester.pumpAndSettle();

    expect(find.text('VIP benefits preview'), findsOneWidget);
    expect(find.text('Sign in to view your wallet.'), findsWidgets);
    expect(find.text('Subscribe'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'nobility purchase requires server catalog and room sharing is explicit',
    (tester) async {
      await _pumpHome(tester);
      appRouter.go('/nobility');
      await tester.pumpAndSettle();
      expect(find.text('Nobility'), findsOneWidget);
      final subscriptionButton = find.widgetWithText(
        FilledButton,
        'Subscribe · 30 days',
      );
      await tester.ensureVisible(subscriptionButton);
      await tester.pumpAndSettle();
      expect(subscriptionButton, findsOneWidget);
      expect(tester.widget<FilledButton>(subscriptionButton).onPressed, isNull);

      appRouter.go('/room/share-room/share');
      await tester.pumpAndSettle();
      expect(find.text('Room ID: share-room'), findsOneWidget);
      expect(
        find.text(
          'Sharing with friends is unavailable until the friends service is connected.',
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('language setting switches interface direction to RTL', (
    tester,
  ) async {
    await _pumpHome(tester);
    final navigationBar = find.byType(NavigationBar);
    await tester.tap(
      find.descendant(of: navigationBar, matching: find.text('Profile')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('العربية'));
    await tester.pumpAndSettle();

    expect(
      Directionality.of(tester.element(find.text('تفضيلات التطبيق'))),
      TextDirection.rtl,
    );
    appRouter.go('/rooms');
    await tester.pumpAndSettle();
    expect(find.text('الغرف الصوتية'), findsWidgets);

    appRouter.go('/profile');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('الإعدادات'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    expect(
      Directionality.of(tester.element(find.text('App preferences'))),
      TextDirection.ltr,
    );
    expect(find.text('App preferences'), findsOneWidget);
  });

  testWidgets('wallet and gift actions are product surfaces', (tester) async {
    await _pumpHome(tester);
    final navigationBar = find.byType(NavigationBar);
    await tester.tap(
      find.descendant(of: navigationBar, matching: find.text('Profile')),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Wallet'));
    await tester.tap(find.text('Wallet'));
    await tester.pumpAndSettle();
    expect(find.text('Paid coin purchase'), findsNothing);

    await tester.tap(find.byType(BackButton).first);
    await tester.pumpAndSettle();
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -700));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Gift gallery'));
    await tester.tap(find.text('Gift gallery'));
    await tester.pumpAndSettle();
    expect(find.text('Rose'), findsNothing);
    expect(find.text('Sign in to view your wallet.'), findsWidgets);
  });

  testWidgets('health diagnostic is hidden from general settings', (
    tester,
  ) async {
    await _pumpHome(tester);
    appRouter.go('/settings');
    await tester.pumpAndSettle();

    expect(find.text('API health diagnostic (debug)'), findsNothing);
  });

  testWidgets('home layout has no overflow on a small phone width', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _pumpHome(tester);
    expect(tester.takeException(), isNull);
    await tester.drag(
      find.byType(CustomScrollView).first,
      const Offset(0, -420),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('room detail app bar fits a compact phone width', (tester) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _pumpHome(tester);
    appRouter.go('/room/late-night');
    await tester.pumpAndSettle();

    expect(
      find.textContaining('could not be loaded from the server'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('room details do not fabricate seats without a server room', (
    tester,
  ) async {
    await _pumpHome(tester);
    appRouter.go('/room/late-night');
    await tester.pumpAndSettle();

    expect(
      find.textContaining('could not be loaded from the server'),
      findsOneWidget,
    );
    expect(find.text('Seat 5'), findsNothing);
    expect(find.byType(GlowingVoiceSeat), findsNothing);
  });

  testWidgets('room notifications use a messenger isolated from the shell', (
    tester,
  ) async {
    await _pumpHome(tester);
    appRouter.go('/room/notification-test');
    await tester.pumpAndSettle();

    expect(find.byType(ScaffoldMessenger), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('minimizing a room keeps a restorable floating room bubble', (
    tester,
  ) async {
    await _pumpHome(tester);
    appRouter.go('/rooms/room/minimize-test');
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Room options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keep'));
    await tester.pumpAndSettle();

    expect(activeRoomOverlay.isMinimized, isTrue);
    expect(find.byIcon(Icons.close_rounded), findsOneWidget);
    expect(find.text('Messages'), findsWidgets);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const ValueKey('floating-room-restore')));
    await tester.pumpAndSettle();
    expect(activeRoomOverlay.isMinimized, isFalse);
    expect(
      find.textContaining('could not be loaded from the server'),
      findsOneWidget,
    );

    await tester.tap(find.byTooltip('Room options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keep'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();
    expect(activeRoomOverlay.isMinimized, isFalse);
    expect(activeRoomOverlay.roomId, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('support conversation accepts local messages transparently', (
    tester,
  ) async {
    await _pumpHome(tester);
    final navigationBar = find.byType(NavigationBar);
    await tester.tap(
      find.descendant(of: navigationBar, matching: find.text('Messages')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('AMIR CHAT Support'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Local mode:'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Hello support');
    await tester.tap(find.byTooltip('Send'));
    await tester.pumpAndSettle();

    expect(find.text('Hello support'), findsOneWidget);
  });

  testWidgets('private conversations require an authenticated server session', (
    tester,
  ) async {
    await _pumpHome(tester);
    appRouter.go('/messages/direct/user-123', extra: 'Test friend');
    await tester.pumpAndSettle();

    final sendButton = find.byWidgetPredicate(
      (widget) => widget is IconButton && widget.tooltip == 'Send',
    );
    expect(sendButton, findsOneWidget);
    expect(tester.widget<IconButton>(sendButton).onPressed, isNull);
    expect(find.text('Sign in to view your wallet.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('solo liar game starts and supports a vote round', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: GameSessionPage(
          gameName: 'مين الكذاب',
          description: 'Quick questions and voting',
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Solo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start game'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Everyone receives a secret word'),
      findsOneWidget,
    );

    await tester.tap(find.text('Start voting'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(ChoiceChip).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cast vote'));
    await tester.pumpAndSettle();
    expect(find.text('New round'), findsOneWidget);
  });
}

Future<void> _pumpHome(WidgetTester tester) async {
  appRouter.go('/rooms');
  await tester.pumpWidget(const ProviderScope(child: AmirChatApp()));
  ProviderScope.containerOf(
    tester.element(find.byType(AmirChatApp)),
  ).read(appLocaleProvider.notifier).setLanguage('en');
  await tester.pumpAndSettle();
}
