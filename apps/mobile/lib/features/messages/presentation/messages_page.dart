import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/auth/session_storage.dart';
import '../../../core/data/dio_client.dart';
import '../../../core/localization/app_strings.dart';
import '../../../core/theme/design_tokens.dart';
import '../../../shared/widgets/amir_components.dart';

class MessagesPage extends StatefulWidget {
  const MessagesPage({super.key});

  @override
  State<MessagesPage> createState() => _MessagesPageState();
}

class _MessagesPageState extends State<MessagesPage> {
  bool _showFriends = false;
  bool _loading = true;
  bool _searching = false;
  String? _error;
  int _unreadCount = 0;
  List<Map<String, dynamic>> _friends = const [];
  List<Map<String, dynamic>> _requests = const [];
  List<Map<String, dynamic>> _searchResults = const [];
  List<Map<String, dynamic>> _conversations = const [];
  final _friendIdController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _friendIdController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final token = await SessionStorage().readToken();
    if (token == null || token.startsWith('local-')) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = AppStrings.of(context).walletSignInRequired;
      });
      return;
    }
    final options = Options(headers: {'Authorization': 'Bearer $token'});
    try {
      final client = createApiClient();
      final responses = await Future.wait([
        client.get<Map<String, dynamic>>('/api/friends', options: options),
        client.get<List<dynamic>>('/api/friends/requests', options: options),
        client.get<List<dynamic>>('/api/messaging/direct', options: options),
        client.get<Map<String, dynamic>>(
          '/api/notifications',
          options: options,
        ),
      ]);
      if (!mounted) return;
      final friendsData = Map<String, dynamic>.from(responses[0].data as Map);
      final notifications = Map<String, dynamic>.from(responses[3].data as Map);
      setState(() {
        _friends = _mapList(friendsData['items']);
        _requests = _mapList(responses[1].data);
        _conversations = _mapList(responses[2].data);
        _unreadCount = (notifications['unreadCount'] as num?)?.toInt() ?? 0;
        _error = null;
        _loading = false;
      });
    } on DioException {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = AppStrings.of(context).unavailable;
      });
    }
  }

  Future<void> _searchUsers() async {
    final query = _friendIdController.text.trim();
    if (query.length < 2) return;
    final token = await SessionStorage().readToken();
    if (!mounted) return;
    if (token == null || token.startsWith('local-')) {
      _showError(AppStrings.of(context).walletSignInRequired);
      return;
    }
    setState(() => _searching = true);
    try {
      final response = await createApiClient().get<List<dynamic>>(
        '/api/users/search',
        queryParameters: {'q': query},
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      if (!mounted) return;
      setState(() => _searchResults = _mapList(response.data));
    } on DioException {
      if (mounted) _showError(AppStrings.of(context).unavailable);
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _sendRequest(String userId) async {
    final token = await SessionStorage().readToken();
    if (token == null) return;
    try {
      await createApiClient().post<void>(
        '/api/friends/requests',
        data: {'userId': userId},
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      if (!mounted) return;
      _showError(
        AppStrings.of(
          context,
        ).text('Friend request sent.', 'تم إرسال طلب الصداقة.'),
      );
      await _load();
      await _searchUsers();
    } on DioException {
      if (mounted) _showError(AppStrings.of(context).unavailable);
    }
  }

  Future<void> _acceptRequest(String requestId) async {
    final token = await SessionStorage().readToken();
    if (token == null) return;
    try {
      await createApiClient().post<void>(
        '/api/friends/requests/${Uri.encodeComponent(requestId)}/accept',
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      await _load();
    } on DioException {
      if (mounted) _showError(AppStrings.of(context).unavailable);
    }
  }

  Future<void> _declineRequest(String requestId) async {
    final token = await SessionStorage().readToken();
    if (token == null) return;
    try {
      await createApiClient().post<void>(
        '/api/friends/requests/${Uri.encodeComponent(requestId)}/decline',
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      await _load();
    } on DioException {
      if (mounted) _showError(AppStrings.of(context).unavailable);
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  List<Map<String, dynamic>> _mapList(dynamic value) => (value as List? ?? [])
      .whereType<Map>()
      .map((item) => Map<String, dynamic>.from(item))
      .toList();

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            padding: const EdgeInsets.all(AmirSpace.lg),
            children: [
              PageHeading(
                title: strings.messages,
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: strings.searchUsers,
                      onPressed: () => setState(() => _showFriends = true),
                      icon: const Icon(Icons.search_rounded),
                    ),
                    IconButton(
                      tooltip: strings.settings,
                      onPressed: () => context.push('/settings'),
                      icon: const Icon(Icons.settings_outlined),
                    ),
                  ],
                ),
              ),
              if (_loading) const LinearProgressIndicator(),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: AmirSpace.sm),
                  child: Text(
                    _error!,
                    style: const TextStyle(color: AmirColors.muted),
                  ),
                ),
              const SizedBox(height: AmirSpace.md),
              Row(
                children: [
                  _MessagesTab(
                    label: strings.text('Messages', 'الرسائل'),
                    selected: !_showFriends,
                    onTap: () => setState(() => _showFriends = false),
                  ),
                  _MessagesTab(
                    label: strings.friends,
                    selected: _showFriends,
                    onTap: () => setState(() => _showFriends = true),
                  ),
                ],
              ),
              const SizedBox(height: AmirSpace.md),
              if (_showFriends)
                _buildFriends(strings)
              else
                _buildMessages(context, strings),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFriends(AppStrings strings) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SurfacePanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              strings.text(
                'Friends: ${_friends.length} / 100',
                'الأصدقاء: ${_friends.length} / 100',
              ),
              style: const TextStyle(
                color: AmirColors.goldLight,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: AmirSpace.md),
            TextField(
              controller: _friendIdController,
              textDirection: TextDirection.ltr,
              onSubmitted: (_) => _searchUsers(),
              decoration: InputDecoration(
                hintText: strings.text(
                  'Enter user ID or name',
                  'يرجى إدخال ID المستخدم أو اسمه',
                ),
                prefixIcon: const Icon(Icons.search_rounded),
              ),
            ),
            const SizedBox(height: AmirSpace.sm),
            OutlinedButton(
              onPressed: _searching ? null : _searchUsers,
              child: _searching
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(strings.text('Search', 'بحث')),
            ),
          ],
        ),
      ),
      for (final user in _searchResults)
        _personTile(
          user,
          trailing: IconButton(
            tooltip: strings.text('Add friend', 'إضافة صديق'),
            onPressed: _friends.any((friend) => friend['id'] == user['id'])
                ? null
                : () => _sendRequest(user['id'].toString()),
            icon: const Icon(Icons.person_add_alt_1_rounded),
          ),
        ),
      if (_requests.isNotEmpty) ...[
        const SizedBox(height: AmirSpace.lg),
        SectionHeading(strings.text('Friend requests', 'طلبات الصداقة')),
        for (final request in _requests)
          _personTile(
            _asMap(request['sender']),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: strings.text('Accept', 'قبول'),
                  onPressed: () =>
                      _acceptRequest(request['id']?.toString() ?? ''),
                  icon: const Icon(
                    Icons.check_circle_outline_rounded,
                    color: AmirColors.green,
                  ),
                ),
                IconButton(
                  tooltip: strings.text('Decline', 'رفض'),
                  onPressed: () =>
                      _declineRequest(request['id']?.toString() ?? ''),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
          ),
      ],
      if (_friends.isNotEmpty) ...[
        const SizedBox(height: AmirSpace.lg),
        SectionHeading(strings.friends),
        for (final friend in _friends)
          _personTile(
            friend,
            trailing: IconButton(
              tooltip: strings.text('Message', 'مراسلة'),
              onPressed: () => _openDirect(friend),
              icon: const Icon(Icons.chat_bubble_outline_rounded),
            ),
          ),
      ],
    ],
  );

  Widget _buildMessages(BuildContext context, AppStrings strings) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _ActivityTile(
        icon: Icons.notifications_active_rounded,
        color: AmirColors.rose,
        title: strings.text('Notifications', 'الإشعارات'),
        subtitle: _unreadCount == 0
            ? strings.text(
                'No unread notifications',
                'لا توجد إشعارات غير مقروءة',
              )
            : strings.text(
                '$_unreadCount unread notifications',
                '$_unreadCount إشعار غير مقروء',
              ),
        count: _unreadCount == 0 ? null : '$_unreadCount',
        onTap: () => context.push('/activity/notifications'),
      ),
      const SizedBox(height: AmirSpace.sm),
      _ActivityTile(
        icon: Icons.campaign_rounded,
        color: AmirColors.gold,
        title: strings.text('Events', 'الفعاليات'),
        subtitle: strings.text(
          'No active announcements',
          'لا توجد إعلانات حالية',
        ),
        onTap: () => context.push('/activity/events'),
      ),
      const SizedBox(height: AmirSpace.sm),
      _ActivityTile(
        icon: Icons.person_add_alt_1_rounded,
        color: AmirColors.blue,
        title: strings.text('New friends', 'أصدقاء جدد'),
        subtitle: _requests.isEmpty
            ? strings.text(
                'No new friend requests',
                'لا توجد طلبات صداقة جديدة',
              )
            : strings.text(
                '${_requests.length} pending requests',
                '${_requests.length} طلبات معلقة',
              ),
        count: _requests.isEmpty ? null : '${_requests.length}',
        onTap: () => context.push('/activity/friends'),
      ),
      const SizedBox(height: AmirSpace.xl),
      Text(
        strings.text('Conversations', 'المحادثات'),
        style: Theme.of(
          context,
        ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: AmirSpace.md),
      _conversationTile(
        context,
        name: strings.supportTeam,
        preview: strings.supportPreview,
        icon: Icons.support_agent_rounded,
        onTap: () => context.push('/messages/support'),
      ),
      for (final conversation in _conversations)
        _conversationTile(
          context,
          name: _displayName(_asMap(conversation['friend'])),
          preview:
              _asMap(conversation['lastMessage'])['body']?.toString() ??
              strings.text('Start a conversation', 'ابدأ المحادثة'),
          icon: Icons.person_rounded,
          onTap: () => _openDirect(_asMap(conversation['friend'])),
        ),
      if (_conversations.isEmpty && _friends.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AmirSpace.lg),
          child: Text(
            strings.text(
              'Add a friend to start a private conversation.',
              'أضف صديقاً لبدء محادثة خاصة.',
            ),
            textAlign: TextAlign.center,
            style: const TextStyle(color: AmirColors.muted),
          ),
        ),
    ],
  );

  Widget _personTile(Map<String, dynamic> user, {required Widget trailing}) {
    final name = _displayName(user);
    return Padding(
      padding: const EdgeInsets.only(top: AmirSpace.sm),
      child: SurfacePanel(
        padding: const EdgeInsetsDirectional.only(
          start: AmirSpace.md,
          end: AmirSpace.sm,
        ),
        child: Row(
          children: [
            const CircleAvatar(
              backgroundColor: AmirColors.surface,
              child: Icon(Icons.person_outline_rounded, color: AmirColors.gold),
            ),
            const SizedBox(width: AmirSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  Text(
                    user['handle']?.toString() ?? user['id']?.toString() ?? '',
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(
                      color: AmirColors.muted,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            trailing,
          ],
        ),
      ),
    );
  }

  Widget _conversationTile(
    BuildContext context, {
    required String name,
    required String preview,
    required IconData icon,
    required VoidCallback onTap,
  }) => Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AmirRadius.md),
      child: SurfacePanel(
        padding: const EdgeInsets.all(AmirSpace.lg),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: AmirColors.gold,
              child: Icon(icon, color: AmirColors.background),
            ),
            const SizedBox(width: AmirSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: AmirSpace.xs),
                  Text(
                    preview,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AmirColors.muted,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );

  void _openDirect(Map<String, dynamic> user) {
    final userId = user['id']?.toString();
    if (userId == null || userId.isEmpty) return;
    context.push(
      '/messages/direct/${Uri.encodeComponent(userId)}',
      extra: _displayName(user),
    );
  }

  String _displayName(Map<String, dynamic> user) =>
      user['displayName']?.toString().trim().isNotEmpty == true
      ? user['displayName'].toString()
      : user['handle']?.toString() ?? user['id']?.toString() ?? '';

  Map<String, dynamic> _asMap(dynamic value) =>
      value is Map ? Map<String, dynamic>.from(value) : const {};
}

class _MessagesTab extends StatelessWidget {
  const _MessagesTab({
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
    child: TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        foregroundColor: selected ? AmirColors.goldLight : AmirColors.muted,
      ),
      child: Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
    ),
  );
}

class _ActivityTile extends StatelessWidget {
  const _ActivityTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.count,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final String? count;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AmirRadius.md),
      child: SurfacePanel(
        padding: const EdgeInsets.symmetric(
          horizontal: AmirSpace.md,
          vertical: AmirSpace.sm,
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: color.withValues(alpha: .14),
                borderRadius: BorderRadius.circular(AmirRadius.sm),
              ),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: AmirSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: AmirSpace.xs),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: AmirColors.muted,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            if (count != null)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AmirSpace.sm,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  color: AmirColors.rose,
                  borderRadius: BorderRadius.circular(AmirRadius.pill),
                ),
                child: Text(
                  count!,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
