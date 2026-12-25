import 'package:flutter/material.dart';
import 'package:dio/dio.dart';

import '../../../core/auth/session_storage.dart';
import '../../../core/data/dio_client.dart';
import '../../../core/localization/app_strings.dart';
import '../../../core/theme/design_tokens.dart';
import '../../../shared/widgets/amir_components.dart';

class VipPage extends StatefulWidget {
  const VipPage({super.key});

  @override
  State<VipPage> createState() => _VipPageState();
}

class _VipPageState extends State<VipPage> {
  List<Map<String, dynamic>> _tiers = const [];
  Map<String, dynamic>? _active;
  int? _coinBalance;
  bool _loading = true;
  bool _purchasing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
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
    try {
      final client = createApiClient();
      final options = Options(headers: {'Authorization': 'Bearer $token'});
      final responses = await Future.wait([
        client.get<Map<String, dynamic>>(
          '/api/subscriptions/vip/catalog',
          options: options,
        ),
        client.get<Map<String, dynamic>>(
          '/api/subscriptions/vip',
          options: options,
        ),
      ]);
      if (!mounted) return;
      final catalog = responses[0].data ?? const <String, dynamic>{};
      final current = responses[1].data ?? const <String, dynamic>{};
      final wallet = current['wallet'] is Map
          ? Map<String, dynamic>.from(current['wallet'] as Map)
          : const <String, dynamic>{};
      setState(() {
        _tiers = (catalog['tiers'] as List? ?? const [])
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList();
        _active = current['active'] is Map
            ? Map<String, dynamic>.from(current['active'] as Map)
            : null;
        _coinBalance = (wallet['coinBalance'] as num?)?.toInt();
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

  Future<void> _purchase(int tier) async {
    if (_purchasing) return;
    setState(() => _purchasing = true);
    try {
      final token = await SessionStorage().readToken();
      if (token == null || token.startsWith('local-')) {
        throw StateError('A server account is required');
      }
      await createApiClient().post<void>(
        '/api/subscriptions/vip',
        data: {'tier': tier},
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppStrings.of(context).text(
              'VIP subscription activated for 30 days.',
              'تم تفعيل اشتراك VIP لمدة 30 يوماً.',
            ),
          ),
        ),
      );
      await _load();
    } on DioException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppStrings.of(context).unavailable)),
        );
      }
    } finally {
      if (mounted) setState(() => _purchasing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(strings.vip)),
      body: ListView(
        padding: const EdgeInsets.all(AmirSpace.lg),
        children: [
          Text(
            strings.text('VIP benefits preview', 'معاينة امتيازات VIP'),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: AmirSpace.sm),
          Text(
            _error ??
                strings.text(
                  'Subscriptions are charged in server-backed coins. Coin top-ups require verified Google Play billing.',
                  'تُخصم الاشتراكات من عملات الخادم. شحن العملات يتطلب تحقق Google Play.',
                ),
            style: const TextStyle(color: AmirColors.muted, fontSize: 12),
          ),
          if (_loading) const LinearProgressIndicator(),
          if (_coinBalance != null)
            Padding(
              padding: const EdgeInsets.only(top: AmirSpace.sm),
              child: Text(
                strings.text(
                  'Balance: $_coinBalance coins',
                  'الرصيد: $_coinBalance عملة',
                ),
              ),
            ),
          if (_active != null)
            Padding(
              padding: const EdgeInsets.only(top: AmirSpace.sm),
              child: Text(
                strings.text(
                  'Active VIP ${_active!['tier']} until ${_active!['expiresAt']}',
                  'اشتراك VIP ${_active!['tier']} سارٍ حتى ${_active!['expiresAt']}',
                ),
                style: const TextStyle(color: AmirColors.goldLight),
              ),
            ),
          const SizedBox(height: AmirSpace.md),
          SizedBox(
            height: 160,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _tiers.length,
              separatorBuilder: (_, _) => const SizedBox(width: AmirSpace.md),
              itemBuilder: (context, index) {
                final tier = _tiers[index];
                final tierId = (tier['tier'] as num).toInt();
                final price = (tier['priceCoins'] as num).toInt();
                final isActive = (_active?['tier'] as num?)?.toInt() == tierId;
                return SizedBox(
                  width: 235,
                  child: SurfacePanel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.workspace_premium_rounded,
                          color: tierId == 1
                              ? AmirColors.green
                              : const Color(0xFFB8C2D8),
                        ),
                        const SizedBox(height: AmirSpace.sm),
                        Text(
                          tier['name']?.toString() ?? 'VIP $tierId',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: AmirSpace.sm),
                        Text(
                          '$price ${strings.coins} · 30 days',
                          style: const TextStyle(color: AmirColors.muted),
                        ),
                        const Spacer(),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed:
                                _loading ||
                                    _purchasing ||
                                    _coinBalance == null ||
                                    _coinBalance! < price
                                ? null
                                : () => _purchase(tierId),
                            child: Text(
                              isActive
                                  ? strings.text('Renew', 'تجديد')
                                  : strings.text('Subscribe', 'اشتراك'),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: AmirSpace.xl),
          SectionHeading(
            strings.text('Privileges · 4 / 15', 'الامتيازات · 4 / 15'),
          ),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: 15,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: AmirSpace.md,
              crossAxisSpacing: AmirSpace.md,
              childAspectRatio: 1.08,
            ),
            itemBuilder: (context, index) => SurfacePanel(
              padding: const EdgeInsets.all(AmirSpace.sm),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    _privilegeIcons[index],
                    color: index < 4 ? AmirColors.gold : AmirColors.muted,
                    size: 24,
                  ),
                  const SizedBox(height: AmirSpace.xs),
                  Text(
                    strings.text('Privilege ${index + 1}', 'ميزة ${index + 1}'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 10),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class NobilityPage extends StatefulWidget {
  const NobilityPage({super.key});

  @override
  State<NobilityPage> createState() => _NobilityPageState();
}

class _NobilityPageState extends State<NobilityPage> {
  int _selected = 0;
  List<Map<String, dynamic>> _tiersFromServer = const [];
  Map<String, dynamic>? _active;
  int? _coinBalance;
  bool _loading = true;
  bool _purchasing = false;
  String? _error;

  static const _tiers = [
    ('BRONZE', 'Bronze', 'برونزي', Color(0xFFCD8B53)),
    ('SILVER', 'Silver', 'فضي', Color(0xFFC5CDD8)),
    ('GOLD', 'Gold', 'ذهبي', AmirColors.gold),
    ('DIAMOND', 'Diamond', 'ماسي', Color(0xFF65D4E8)),
    ('LEGENDARY', 'Legendary', 'أسطوري', AmirColors.purple),
    ('ROYAL', 'Royal', 'ملكي', AmirColors.rose),
  ];

  @override
  void initState() {
    super.initState();
    _load();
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
    try {
      final client = createApiClient();
      final options = Options(headers: {'Authorization': 'Bearer $token'});
      final responses = await Future.wait([
        client.get<Map<String, dynamic>>(
          '/api/subscriptions/nobility/catalog',
          options: options,
        ),
        client.get<Map<String, dynamic>>(
          '/api/subscriptions/nobility',
          options: options,
        ),
      ]);
      if (!mounted) return;
      final current = responses[1].data ?? const <String, dynamic>{};
      final wallet = current['wallet'] is Map
          ? Map<String, dynamic>.from(current['wallet'] as Map)
          : const <String, dynamic>{};
      setState(() {
        _tiersFromServer = (responses[0].data?['tiers'] as List? ?? const [])
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList();
        _active = current['active'] is Map
            ? Map<String, dynamic>.from(current['active'] as Map)
            : null;
        _coinBalance = (wallet['coinBalance'] as num?)?.toInt();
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

  Future<void> _purchase(String tier) async {
    if (_purchasing) return;
    setState(() => _purchasing = true);
    try {
      final token = await SessionStorage().readToken();
      if (token == null || token.startsWith('local-')) {
        throw StateError('A server account is required');
      }
      await createApiClient().post<void>(
        '/api/subscriptions/nobility',
        data: {'tier': tier},
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppStrings.of(context).text(
              'Nobility subscription activated for 30 days.',
              'تم تفعيل اشتراك النبالة لمدة 30 يوماً.',
            ),
          ),
        ),
      );
      await _load();
    } on DioException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppStrings.of(context).unavailable)),
        );
      }
    } finally {
      if (mounted) setState(() => _purchasing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final tier = _tiers[_selected];
    final serverTier = _tiersFromServer.where(
      (item) => item['tier'] == tier.$1,
    );
    final price = serverTier.isEmpty
        ? null
        : (serverTier.first['priceCoins'] as num?)?.toInt();
    return Scaffold(
      appBar: AppBar(title: Text(strings.text('Nobility', 'النبيل'))),
      body: Column(
        children: [
          SizedBox(
            height: 96,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(
                horizontal: AmirSpace.lg,
                vertical: AmirSpace.md,
              ),
              scrollDirection: Axis.horizontal,
              itemCount: _tiers.length,
              separatorBuilder: (_, _) => const SizedBox(width: AmirSpace.sm),
              itemBuilder: (context, index) {
                final item = _tiers[index];
                final selected = index == _selected;
                final serverItem = _tiersFromServer.where(
                  (entry) => entry['tier'] == item.$1,
                );
                final tierPrice = serverItem.isEmpty
                    ? null
                    : (serverItem.first['priceCoins'] as num?)?.toInt();
                return ChoiceChip(
                  selected: selected,
                  label: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(strings.text(item.$2, item.$3)),
                      Text(
                        tierPrice?.toString() ?? '—',
                        textDirection: TextDirection.ltr,
                        style: const TextStyle(fontSize: 9),
                      ),
                    ],
                  ),
                  selectedColor: item.$4.withValues(alpha: .25),
                  onSelected: (_) => setState(() => _selected = index),
                );
              },
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(AmirSpace.lg),
              children: [
                if (_loading) const LinearProgressIndicator(),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AmirSpace.md),
                    child: Text(
                      _error!,
                      style: const TextStyle(color: AmirColors.muted),
                    ),
                  ),
                if (_coinBalance != null)
                  Text(
                    strings.text(
                      'Balance: $_coinBalance coins',
                      'الرصيد: $_coinBalance عملة',
                    ),
                  ),
                if (_active != null)
                  Padding(
                    padding: const EdgeInsets.only(top: AmirSpace.sm),
                    child: Text(
                      strings.text(
                        'Active ${_active!['tier']} until ${_active!['expiresAt']}',
                        'المرتبة ${_active!['tier']} سارية حتى ${_active!['expiresAt']}',
                      ),
                      style: const TextStyle(color: AmirColors.goldLight),
                    ),
                  ),
                const SizedBox(height: AmirSpace.md),
                SurfacePanel(
                  child: Column(
                    children: [
                      Icon(
                        Icons.workspace_premium_rounded,
                        color: tier.$4,
                        size: 54,
                      ),
                      const SizedBox(height: AmirSpace.sm),
                      Text(
                        strings.text(tier.$2, tier.$3),
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      Text(
                        price == null
                            ? strings.text(
                                'Price unavailable',
                                'السعر غير متاح',
                              )
                            : '$price ${strings.coins}',
                        textDirection: TextDirection.ltr,
                        style: const TextStyle(color: AmirColors.muted),
                      ),
                      const SizedBox(height: AmirSpace.xs),
                    ],
                  ),
                ),
                const SizedBox(height: AmirSpace.lg),
                SectionHeading(
                  strings.text('Preview benefits', 'معاينة المزايا'),
                ),
                for (final item in [
                  (Icons.directions_car_rounded, 'Long vehicle', 'مركبة طويلة'),
                  (Icons.crop_square_rounded, 'Avatar frame', 'إطار'),
                  (Icons.login_rounded, 'Entry banner', 'شريط الدخول'),
                  (Icons.graphic_eq_rounded, 'Voice wave', 'موجة صوتية'),
                  (Icons.chat_bubble_rounded, 'Hello bubble', 'فقاعة Hello'),
                  (Icons.badge_rounded, 'Profile badge', 'شارة الملف'),
                  (Icons.credit_card_rounded, 'Profile card', 'بطاقة الملف'),
                  (Icons.text_fields_rounded, 'Name color', 'لون الاسم'),
                ])
                  Padding(
                    padding: const EdgeInsets.only(bottom: AmirSpace.sm),
                    child: SurfacePanel(
                      child: Row(
                        children: [
                          Icon(item.$1, color: tier.$4),
                          const SizedBox(width: AmirSpace.md),
                          Text(strings.text(item.$2, item.$3)),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: AmirSpace.md),
                Text(
                  strings.text(
                    'Purchases use server-backed coins. Coin top-ups require verified Google Play billing.',
                    'تُخصم المشتريات من عملات الخادم. شحن العملات يتطلب تحقق Google Play.',
                  ),
                  style: const TextStyle(color: AmirColors.muted, fontSize: 12),
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(AmirSpace.lg),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed:
                      _loading ||
                          _purchasing ||
                          price == null ||
                          _coinBalance == null ||
                          _coinBalance! < price
                      ? null
                      : () => _purchase(tier.$1),
                  child: Text(
                    _purchasing
                        ? strings.text('Processing…', 'جارٍ التنفيذ…')
                        : strings.text(
                            'Subscribe · 30 days',
                            'اشتراك · 30 يوماً',
                          ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ActivityDetailPage extends StatefulWidget {
  const ActivityDetailPage({required this.section, super.key});

  final String section;

  @override
  State<ActivityDetailPage> createState() => _ActivityDetailPageState();
}

class _ActivityDetailPageState extends State<ActivityDetailPage> {
  List<Map<String, dynamic>> _items = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (widget.section == 'events') {
      setState(() => _loading = false);
      return;
    }
    final token = await SessionStorage().readToken();
    if (token == null || token.startsWith('local-')) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = AppStrings.of(context).walletSignInRequired;
      });
      return;
    }
    try {
      final endpoint = widget.section == 'friends'
          ? '/api/friends/requests'
          : '/api/notifications';
      final response = await createApiClient().get<dynamic>(
        endpoint,
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      if (!mounted) return;
      final data = response.data;
      final items = data is Map ? data['items'] : data;
      setState(() {
        _items = (items as List? ?? [])
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList();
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

  Future<void> _markRead(String id) async {
    final token = await SessionStorage().readToken();
    if (token == null) return;
    try {
      await createApiClient().post<void>(
        '/api/notifications/${Uri.encodeComponent(id)}/read',
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      await _load();
    } on DioException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppStrings.of(context).unavailable)),
        );
      }
    }
  }

  Future<void> _respondToRequest(String id, {required bool accept}) async {
    final token = await SessionStorage().readToken();
    if (token == null) return;
    try {
      await createApiClient().post<void>(
        '/api/friends/requests/${Uri.encodeComponent(id)}/${accept ? 'accept' : 'decline'}',
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      await _load();
    } on DioException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppStrings.of(context).unavailable)),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final title = switch (widget.section) {
      'events' => strings.text('Events', 'الفعاليات'),
      'friends' => strings.text('New friends', 'أصدقاء جدد'),
      _ => strings.text('System notifications', 'إشعارات النظام'),
    };
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: widget.section == 'events'
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(AmirSpace.xl),
                child: PreviewStatePanel(
                  kind: PreviewStateKind.empty,
                  message: strings.text(
                    'There are no connected event announcements yet.',
                    'لا توجد إعلانات فعاليات متصلة حالياً.',
                  ),
                ),
              ),
            )
          : RefreshIndicator(
              onRefresh: _load,
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                  ? ListView(
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(AmirSpace.xl),
                          child: Text(
                            _error!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: AmirColors.muted),
                          ),
                        ),
                      ],
                    )
                  : _items.isEmpty
                  ? ListView(
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(AmirSpace.xl),
                          child: PreviewStatePanel(
                            kind: PreviewStateKind.empty,
                            message: strings.text(
                              'Nothing to show yet.',
                              'لا يوجد شيء لعرضه حالياً.',
                            ),
                          ),
                        ),
                      ],
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.all(AmirSpace.lg),
                      itemCount: _items.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: AmirSpace.sm),
                      itemBuilder: (context, index) {
                        final item = _items[index];
                        if (widget.section == 'friends') {
                          final sender = item['sender'] is Map
                              ? Map<String, dynamic>.from(item['sender'] as Map)
                              : const <String, dynamic>{};
                          final name =
                              sender['displayName']?.toString() ??
                              sender['handle']?.toString() ??
                              '';
                          final id = item['id']?.toString() ?? '';
                          return SurfacePanel(
                            child: Row(
                              children: [
                                const CircleAvatar(
                                  child: Icon(Icons.person_add_alt_1_rounded),
                                ),
                                const SizedBox(width: AmirSpace.md),
                                Expanded(child: Text(name)),
                                IconButton(
                                  onPressed: () =>
                                      _respondToRequest(id, accept: true),
                                  icon: const Icon(
                                    Icons.check_circle_rounded,
                                    color: AmirColors.green,
                                  ),
                                ),
                                IconButton(
                                  onPressed: () =>
                                      _respondToRequest(id, accept: false),
                                  icon: const Icon(Icons.close_rounded),
                                ),
                              ],
                            ),
                          );
                        }
                        final id = item['id']?.toString() ?? '';
                        final isUnread = item['readAt'] == null;
                        return SurfacePanel(
                          child: ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(
                              isUnread
                                  ? Icons.notifications_active_rounded
                                  : Icons.notifications_none_rounded,
                              color: isUnread
                                  ? AmirColors.gold
                                  : AmirColors.muted,
                            ),
                            title: Text(item['title']?.toString() ?? ''),
                            subtitle: Text(item['body']?.toString() ?? ''),
                            onTap: isUnread ? () => _markRead(id) : null,
                          ),
                        );
                      },
                    ),
            ),
    );
  }
}

class RoomSharePage extends StatefulWidget {
  const RoomSharePage({required this.roomId, super.key});

  final String roomId;

  @override
  State<RoomSharePage> createState() => _RoomSharePageState();
}

class _RoomSharePageState extends State<RoomSharePage> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(strings.text('Share room', 'مشاركة الغرفة'))),
      body: ListView(
        padding: const EdgeInsets.all(AmirSpace.lg),
        children: [
          Directionality(
            textDirection: TextDirection.ltr,
            child: SurfacePanel(
              child: SelectableText('Room ID: ${widget.roomId}'),
            ),
          ),
          const SizedBox(height: AmirSpace.md),
          TextField(
            controller: _controller,
            textDirection: TextDirection.ltr,
            decoration: InputDecoration(
              hintText: strings.text(
                'Search by user ID',
                'البحث بمعرّف المستخدم',
              ),
              prefixIcon: const Icon(Icons.search_rounded),
            ),
          ),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton(
              onPressed: null,
              child: Text(strings.text('Select all', 'تحديد الكل')),
            ),
          ),
          const SizedBox(height: AmirSpace.lg),
          PreviewStatePanel(
            kind: PreviewStateKind.empty,
            message: strings.text(
              'Sharing with friends is unavailable until the friends service is connected.',
              'مشاركة الغرفة مع الأصدقاء غير متاحة حتى ربط خدمة الأصدقاء.',
            ),
          ),
        ],
      ),
    );
  }
}

const _privilegeIcons = [
  Icons.workspace_premium_rounded,
  Icons.badge_rounded,
  Icons.face_retouching_natural_rounded,
  Icons.palette_rounded,
  Icons.card_giftcard_rounded,
  Icons.directions_car_rounded,
  Icons.graphic_eq_rounded,
  Icons.chat_bubble_rounded,
  Icons.star_rounded,
  Icons.shield_rounded,
  Icons.favorite_rounded,
  Icons.mic_rounded,
  Icons.auto_awesome_rounded,
  Icons.crop_square_rounded,
  Icons.diamond_rounded,
];
