import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:dio/dio.dart';
import 'package:socket_io_client/socket_io_client.dart' as socket_io;

import '../../../core/config/app_config.dart';
import '../../../core/localization/app_strings.dart';
import '../../../core/theme/design_tokens.dart';
import '../../../features/preview/data/local_demo_data.dart';
import '../../../shared/widgets/amir_components.dart';
import '../../../core/auth/session_storage.dart';
import '../../../core/data/dio_client.dart';

String roomCreationErrorMessage(DioException error, AppStrings strings) {
  final responseData = error.response?.data;
  final serverMessage = responseData is Map ? responseData['message'] : null;
  if (serverMessage is String && serverMessage.trim().isNotEmpty) {
    return serverMessage.trim();
  }
  if (serverMessage is List) {
    final messages = serverMessage
        .whereType<String>()
        .map((message) => message.trim())
        .where((message) => message.isNotEmpty)
        .toList();
    if (messages.isNotEmpty) return messages.join('\n');
  }

  final detail = error.message?.trim();
  if (detail != null && detail.isNotEmpty) {
    return strings.text(
      'Could not create room: $detail',
      'تعذر إنشاء الغرفة: $detail',
    );
  }
  return strings.text(
    'Could not create room. Check your connection and try again.',
    'تعذر إنشاء الغرفة. تحقق من اتصالك وحاول مجددًا.',
  );
}

class RoomsPage extends StatefulWidget {
  const RoomsPage({super.key});

  @override
  State<RoomsPage> createState() => _RoomsPageState();
}

class _RoomsPageState extends State<RoomsPage> {
  String _query = '';
  String _category = 'all';
  String _roomSection = 'popular';
  bool _searchVisible = false;
  bool _readInitialCategory = false;
  List<Map<String, dynamic>> _apiRooms = [];
  bool _remoteRoomsLoading = false;
  String? _remoteRoomsError;
  socket_io.Socket? _roomsSocket;
  String? _roomsSocketToken;

  @override
  void initState() {
    super.initState();
    _loadApiRooms();
  }

  @override
  void dispose() {
    _roomsSocket?.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_readInitialCategory) {
      _category =
          GoRouterState.of(context).uri.queryParameters['category'] ?? 'all';
      _readInitialCategory = true;
    }
  }

  Future<void> _loadApiRooms() async {
    if (_remoteRoomsLoading) return;
    final token = (await SessionStorage().readToken())?.trim();
    if (!mounted) return;
    if (token == null || token.isEmpty || token.startsWith('local-')) {
      _roomsSocket?.dispose();
      _roomsSocket = null;
      _roomsSocketToken = null;
      setState(() {
        _remoteRoomsLoading = false;
        _remoteRoomsError = AppStrings.of(context).text(
          'Sign in with a server account to view live rooms.',
          'سجّل الدخول بحساب خادم لعرض الغرف المباشرة.',
        );
      });
      return;
    }
    if (mounted) {
      setState(() {
        _remoteRoomsLoading = true;
        _remoteRoomsError = null;
      });
    }
    try {
      final response = await createApiClient().get<List<dynamic>>('/api/rooms');
      if (!mounted) return;
      final currentToken = await SessionStorage().readToken();
      if (!mounted) return;
      if (currentToken != null && currentToken.isNotEmpty) {
        _ensureRoomsSocket(currentToken);
      }
      setState(() {
        _apiRooms = (response.data ?? const [])
            .whereType<Map>()
            .map((room) => Map<String, dynamic>.from(room))
            .toList();
        _remoteRoomsLoading = false;
      });
    } on DioException catch (error) {
      if (!mounted) return;
      final strings = AppStrings.of(context);
      setState(() {
        _remoteRoomsLoading = false;
        _remoteRoomsError = strings.text(
          'Could not load live rooms: ${error.message ?? 'API unavailable'}',
          'تعذر تحميل الغرف المباشرة: ${error.message ?? 'الخادم غير متاح'}',
        );
      });
    }
  }

  void _ensureRoomsSocket(String token) {
    if (_roomsSocketToken == token) return;
    _roomsSocket?.dispose();
    _roomsSocketToken = token;
    final socket = socket_io.io(
      AppConfig.socketIoNamespaceUrl('/rooms'),
      socket_io.OptionBuilder()
          .setTransports(['websocket'])
          .setAuth({'token': token})
          .disableAutoConnect()
          .build(),
    );
    _roomsSocket = socket
      ..onConnect((_) => unawaited(_loadApiRooms()))
      ..on('roomsUpdated', (_) => unawaited(_loadApiRooms()));
    socket.connect();
  }

  DemoRoom _apiRoomToDemo(Map<String, dynamic> data) {
    final host = data['host'] is Map
        ? Map<String, dynamic>.from(data['host'] as Map)
        : <String, dynamic>{};
    return DemoRoom(
      id: data['id']?.toString() ?? '',
      titleEn: data['title']?.toString() ?? '',
      titleAr: data['title']?.toString() ?? '',
      category: data['category']?.toString() ?? 'talk',
      hostId: host['id']?.toString() ?? '',
      listeners:
          (data['_count'] is Map
                  ? (data['_count'] as Map)['seats'] as num?
                  : null)
              ?.toInt() ??
          0,
      descriptionEn: data['description']?.toString() ?? '',
      descriptionAr: data['description']?.toString() ?? '',
      colors: const [Color(0xFF604B76), Color(0xFF24202F)],
      ownerHandle: host['handle']?.toString(),
      seatCount: (data['seatCount'] as num?)?.toInt() ?? 15,
    );
  }

  Future<void> _showCreateRoom() async {
    final token = (await SessionStorage().readToken())?.trim();
    if (!mounted) return;
    if (token == null || token.isEmpty || token.startsWith('local-')) {
      final strings = AppStrings.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            strings.text(
              'Sign in with a server account to create a room.',
              'سجّل الدخول بحساب خادم لإنشاء غرفة.',
            ),
          ),
        ),
      );
      context.go('/auth');
      return;
    }

    final pageContext = context;
    final formKey = GlobalKey<FormState>();
    var title = '';
    var description = '';
    String category = 'talk';
    String? creationError;
    var isCreating = false;
    var creationDialogOpen = true;
    String? createdRoomId;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => PopScope<void>(
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) creationDialogOpen = false;
        },
        child: StatefulBuilder(
          builder: (context, setDialogState) {
            final strings = AppStrings.of(context);
            return AlertDialog(
              title: Text(strings.text('Create room', 'إنشاء غرفة')),
              content: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextFormField(
                        enabled: !isCreating,
                        onChanged: (value) => title = value,
                        maxLength: 80,
                        autovalidateMode: AutovalidateMode.onUserInteraction,
                        validator: (value) {
                          final title = value?.trim() ?? '';
                          if (title.isEmpty) {
                            return strings.text(
                              'Enter a room name.',
                              'أدخل اسم الغرفة.',
                            );
                          }
                          if (title.length < 2) {
                            return strings.text(
                              'Use at least 2 characters.',
                              'يجب أن يتكون الاسم من حرفين على الأقل.',
                            );
                          }
                          if (title.length > 80) {
                            return strings.text(
                              'Room name must be 80 characters or fewer.',
                              'يجب ألا يتجاوز اسم الغرفة 80 حرفًا.',
                            );
                          }
                          return null;
                        },
                        decoration: InputDecoration(
                          labelText: strings.text('Room title', 'اسم الغرفة'),
                        ),
                      ),
                      const SizedBox(height: AmirSpace.md),
                      TextFormField(
                        enabled: !isCreating,
                        onChanged: (value) => description = value,
                        maxLength: 600,
                        maxLines: 3,
                        validator: (value) {
                          if ((value?.trim().length ?? 0) > 600) {
                            return strings.text(
                              'Description must be 600 characters or fewer.',
                              'يجب ألا يتجاوز الوصف 600 حرف.',
                            );
                          }
                          return null;
                        },
                        decoration: InputDecoration(
                          labelText: strings.text('Description', 'الوصف'),
                        ),
                      ),
                      const SizedBox(height: AmirSpace.md),
                      DropdownButtonFormField<String>(
                        initialValue: category,
                        items: [
                          DropdownMenuItem(
                            value: 'talk',
                            child: Text(strings.text('Talk', 'دردشة')),
                          ),
                          DropdownMenuItem(
                            value: 'music',
                            child: Text(strings.music),
                          ),
                          DropdownMenuItem(
                            value: 'culture',
                            child: Text(strings.culture),
                          ),
                          DropdownMenuItem(
                            value: 'games',
                            child: Text(strings.games),
                          ),
                        ],
                        onChanged: isCreating
                            ? null
                            : (value) {
                                if (value != null) {
                                  setDialogState(() => category = value);
                                }
                              },
                        decoration: InputDecoration(
                          labelText: strings.text('Category', 'التصنيف'),
                        ),
                      ),
                      if (creationError != null) ...[
                        const SizedBox(height: AmirSpace.sm),
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: Text(
                            creationError!,
                            style: const TextStyle(color: AmirColors.red),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isCreating
                      ? null
                      : () {
                          creationDialogOpen = false;
                          Navigator.pop(dialogContext);
                        },
                  child: Text(strings.text('Cancel', 'إلغاء')),
                ),
                FilledButton(
                  onPressed: isCreating
                      ? null
                      : () async {
                          if (!(formKey.currentState?.validate() ?? false)) {
                            return;
                          }
                          setDialogState(() {
                            isCreating = true;
                            creationError = null;
                          });
                          try {
                            final roomTitle = title.trim();
                            final response = await createApiClient()
                                .post<Map<String, dynamic>>(
                                  '/api/rooms',
                                  data: {
                                    'title': roomTitle,
                                    'description': description.trim(),
                                    'category': category,
                                  },
                                );
                            final roomData = response.data;
                            if (roomData == null || roomData['id'] == null) {
                              throw const FormatException(
                                'The API did not return the created room',
                              );
                            }
                            if (!dialogContext.mounted) return;
                            createdRoomId = roomData['id'].toString();
                            creationDialogOpen = false;
                            Navigator.pop(dialogContext);
                          } on DioException catch (error) {
                            if (!dialogContext.mounted || !creationDialogOpen) {
                              return;
                            }
                            setDialogState(
                              () => creationError = roomCreationErrorMessage(
                                error,
                                strings,
                              ),
                            );
                          } on FormatException catch (error) {
                            if (!dialogContext.mounted || !creationDialogOpen) {
                              return;
                            }
                            setDialogState(() => creationError = error.message);
                          } finally {
                            if (dialogContext.mounted &&
                                creationDialogOpen &&
                                createdRoomId == null) {
                              setDialogState(() => isCreating = false);
                            }
                          }
                        },
                  child: isCreating
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(strings.text('Create', 'إنشاء')),
                ),
              ],
            );
          },
        ),
      ),
    );
    if (createdRoomId != null && pageContext.mounted) {
      await _loadApiRooms();
      if (!pageContext.mounted) return;
      pageContext.push('/room/$createdRoomId?autoJoin=1');
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final sectionRooms = _roomSection == 'popular'
        ? _apiRooms
        : <Map<String, dynamic>>[];
    final apiRooms = sectionRooms.where((data) {
      final room = _apiRoomToDemo(data);
      final matchesCategory = _category == 'all' || room.category == _category;
      final matchesQuery = room
          .title(strings.isArabic)
          .toLowerCase()
          .contains(_query.trim().toLowerCase());
      return matchesCategory && matchesQuery;
    }).toList();
    return Scaffold(
      appBar: AppBar(
        title: Text(
          strings.text('AMIR CHAT', 'أمير شات'),
          style: const TextStyle(
            fontWeight: FontWeight.w900,
            letterSpacing: .4,
          ),
        ),
        actions: [
          IconButton(
            tooltip: strings.search,
            onPressed: () => setState(() => _searchVisible = !_searchVisible),
            icon: const Icon(Icons.search_rounded),
          ),
        ],
      ),
      body: CustomScrollView(
        key: const PageStorageKey('rooms-scroll'),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                AmirSpace.lg,
                AmirSpace.sm,
                AmirSpace.lg,
                AmirSpace.md,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _RoomTopTab(
                            label: strings.text('My rooms', 'حسابي'),
                            selected: _roomSection == 'mine',
                            onTap: () => setState(() => _roomSection = 'mine'),
                          ),
                          _RoomTopTab(
                            label: strings.text('Popular', 'الشائع'),
                            selected: _roomSection == 'popular',
                            onTap: () =>
                                setState(() => _roomSection = 'popular'),
                          ),
                          _RoomTopTab(
                            label: strings.text('Events', 'الفعاليات'),
                            selected: _roomSection == 'events',
                            onTap: () =>
                                setState(() => _roomSection = 'events'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: AmirSpace.sm),
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: AmirColors.elevated,
                      borderRadius: BorderRadius.circular(AmirRadius.pill),
                    ),
                    child: const Icon(
                      Icons.graphic_eq_rounded,
                      color: AmirColors.gold,
                      size: 19,
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AmirSpace.lg),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AmirSpace.md,
                  vertical: AmirSpace.sm,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF211A28),
                  borderRadius: BorderRadius.circular(AmirRadius.md),
                  border: Border.all(
                    color: AmirColors.purple.withValues(alpha: .2),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.auto_awesome_rounded,
                      color: AmirColors.gold,
                      size: 19,
                    ),
                    const SizedBox(width: AmirSpace.sm),
                    Expanded(
                      child: Text(
                        strings.text(
                          'Find your people. Join a live conversation.',
                          'اكتشف مجتمعك وانضم إلى حديث مباشر.',
                        ),
                        style: const TextStyle(
                          color: AmirColors.text,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: AmirColors.muted,
                    ),
                  ],
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AmirSpace.lg,
                AmirSpace.md,
                AmirSpace.lg,
                0,
              ),
              child: Material(
                color: Colors.transparent,
                child: Tooltip(
                  message: strings.text('Create room', 'إنشاء غرفة'),
                  child: InkWell(
                    onTap: _showCreateRoom,
                    borderRadius: BorderRadius.circular(AmirRadius.lg),
                    child: Ink(
                      padding: const EdgeInsets.all(AmirSpace.lg),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF75491A), Color(0xFF332315)],
                          begin: AlignmentDirectional.topStart,
                          end: AlignmentDirectional.bottomEnd,
                        ),
                        borderRadius: BorderRadius.circular(AmirRadius.lg),
                        border: Border.all(
                          color: AmirColors.gold.withValues(alpha: .42),
                        ),
                        boxShadow: const [AmirElevation.orangeGlow],
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 52,
                            height: 52,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: .12),
                              borderRadius: BorderRadius.circular(
                                AmirRadius.md,
                              ),
                            ),
                            child: const Icon(
                              Icons.add_rounded,
                              color: AmirColors.goldLight,
                              size: 34,
                            ),
                          ),
                          const SizedBox(width: AmirSpace.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  strings.text(
                                    'Create your room',
                                    'أنشئ غرفتك',
                                  ),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: AmirSpace.xs),
                                Text(
                                  strings.text(
                                    'Start a conversation with your community',
                                    'ابدأ حواراً مع مجتمعك',
                                  ),
                                  style: const TextStyle(
                                    color: Color(0xFFE7D6BB),
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            width: 52,
                            height: 52,
                            decoration: const BoxDecoration(
                              gradient: AmirColors.goldGradient,
                              shape: BoxShape.circle,
                              boxShadow: [AmirElevation.glow],
                            ),
                            alignment: Alignment.center,
                            child: const Text(
                              'GO',
                              style: TextStyle(
                                color: Color(0xFF261707),
                                fontWeight: FontWeight.w900,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (_searchVisible)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(top: AmirSpace.md),
                child: SearchField(
                  hint: strings.search,
                  onChanged: (value) => setState(() => _query = value),
                ),
              ),
            ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(top: AmirSpace.lg),
              child: SectionHeading(
                strings.text('Live rooms', 'الغرف المباشرة'),
                action: strings.text('Refresh', 'تحديث'),
                onAction: () => unawaited(_loadApiRooms()),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(bottom: AmirSpace.md),
              child: CategoryChips(
                selected: _category,
                onSelected: (value) => setState(() => _category = value),
              ),
            ),
          ),
          if (_remoteRoomsLoading)
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.all(AmirSpace.lg),
                child: LinearProgressIndicator(),
              ),
            ),
          if (_remoteRoomsError != null)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(AmirSpace.lg),
                child: Text(
                  _remoteRoomsError!,
                  style: const TextStyle(color: AmirColors.muted),
                ),
              ),
            ),
          if (apiRooms.isEmpty &&
              sectionRooms.isNotEmpty &&
              _remoteRoomsError == null)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(AmirSpace.lg),
                child: Text(
                  strings.noResults,
                  style: const TextStyle(color: AmirColors.muted),
                ),
              ),
            ),
          if (apiRooms.isEmpty &&
              !_remoteRoomsLoading &&
              _remoteRoomsError == null &&
              sectionRooms.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(AmirSpace.lg),
                  child: PreviewStatePanel(
                    kind: PreviewStateKind.empty,
                    message: strings.text(
                      _roomSection == 'mine'
                          ? 'Your hosted rooms will appear here.'
                          : _roomSection == 'events'
                          ? 'There are no connected events to show.'
                          : 'No live rooms are available yet.',
                      _roomSection == 'mine'
                          ? 'ستظهر الغرف التي تستضيفها هنا.'
                          : _roomSection == 'events'
                          ? 'لا توجد فعاليات متصلة لعرضها.'
                          : 'لا توجد غرف مباشرة حتى الآن.',
                    ),
                  ),
                ),
              ),
            ),
          if (apiRooms.isNotEmpty)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                AmirSpace.lg,
                0,
                AmirSpace.lg,
                AmirSpace.lg,
              ),
              sliver: SliverList.separated(
                itemCount: apiRooms.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: AmirSpace.md),
                itemBuilder: (context, index) {
                  final room = _apiRoomToDemo(apiRooms[index]);
                  return RoomCard(
                    room: room,
                    onTap: () => context.push('/room/${room.id}'),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _RoomTopTab extends StatelessWidget {
  const _RoomTopTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.only(end: AmirSpace.lg),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AmirRadius.pill),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AmirSpace.sm),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                color: selected ? AmirColors.text : AmirColors.muted,
                fontSize: 14,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
              ),
            ),
            const SizedBox(height: 4),
            AnimatedContainer(
              duration: AmirMotion.short,
              width: selected ? 22 : 0,
              height: 3,
              decoration: BoxDecoration(
                color: AmirColors.gold,
                borderRadius: BorderRadius.circular(AmirRadius.pill),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
