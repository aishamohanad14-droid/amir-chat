import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'dart:convert';
import 'dart:io';

import '../../../core/auth/session_storage.dart';
import '../../../core/data/dio_client.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/theme/design_tokens.dart';
import '../../../features/preview/data/local_demo_data.dart';
import '../../../shared/widgets/amir_components.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  String? _avatarUrl;
  String? _displayName;
  String? _handle;
  String? _userId;
  int? _coinBalance;
  bool _profileLoadFailed = false;
  static const _galleryChannel = MethodChannel('com.amirchat.mobile/gallery');

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final token = await SessionStorage().readToken();
    if (token == null) return;
    if (token.startsWith('local-')) {
      await _loadLocalProfile(token);
      return;
    }
    final dio = createApiClient();
    try {
      final response = await dio.get<Map<String, dynamic>>(
        '/api/profiles/me',
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      if (!mounted) return;
      setState(() {
        _avatarUrl = response.data?['avatarUrl'] as String?;
        _displayName = response.data?['displayName']?.toString();
        _handle = response.data?['handle']?.toString();
        _userId = response.data?['id']?.toString();
        _coinBalance = (response.data?['coinBalance'] as num?)?.toInt();
        _profileLoadFailed = false;
      });
    } on DioException {
      if (mounted) {
        setState(() {
          _avatarUrl = null;
          _displayName = null;
          _handle = null;
          _userId = null;
          _coinBalance = null;
          _profileLoadFailed = true;
        });
      }
    }
  }

  Future<void> _loadLocalProfile(String token) async {
    String handle;
    try {
      handle = utf8.decode(base64Url.decode(token.substring('local-'.length)));
    } on FormatException {
      if (mounted) setState(() => _profileLoadFailed = true);
      return;
    }
    final file = File(
      '/data/user/0/com.amirchat.mobile/files/amir_chat_accounts.json',
    );
    try {
      if (!await file.exists()) {
        if (mounted) {
          setState(() {
            _handle = handle;
            _displayName = handle;
          });
        }
        return;
      }
      final accounts = Map<String, dynamic>.from(
        jsonDecode(await file.readAsString()) as Map,
      );
      final account = accounts[handle];
      if (!mounted) return;
      setState(() {
        _handle = handle;
        _userId = handle;
        if (account is Map) {
          _avatarUrl = account['avatarDataUrl'] as String?;
          _displayName = account['displayName']?.toString() ?? handle;
          _coinBalance = (account['coinBalance'] as num?)?.toInt();
        } else {
          _displayName = handle;
          _coinBalance = null;
        }
        _profileLoadFailed = false;
      });
    } on FileSystemException {
      if (mounted) setState(() => _profileLoadFailed = true);
    } on FormatException {
      if (mounted) setState(() => _profileLoadFailed = true);
    } on TypeError {
      if (mounted) setState(() => _profileLoadFailed = true);
    }
  }

  String _profileUnavailableMessage(AppStrings strings) {
    if (_profileLoadFailed) {
      return strings.text(
        'Profile could not be loaded.',
        'تعذر تحميل الملف الشخصي.',
      );
    }
    return strings.text(
      'Sign in to view your profile',
      'سجّل الدخول لعرض ملفك الشخصي',
    );
  }

  void _showUnavailable(AppStrings strings) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(strings.unavailable)));
  }

  Future<void> _copyUserId(AppStrings strings) async {
    final id = _userId ?? _handle;
    if (id == null || id.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: id));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(strings.text('ID copied', 'تم نسخ المعرّف'))),
    );
  }

  void _openProfileDetail() {
    context.push(
      '/profile/detail',
      extra: <String, String?>{
        'displayName': _displayName,
        'handle': _handle,
        'userId': _userId,
        'isOwnProfile': 'true',
      },
    );
  }

  Future<void> _pickAvatar() async {
    try {
      final result = await _galleryChannel.invokeMethod<Map>('pickImage');
      if (result == null) return;
      final mimeType = result['mimeType'] as String? ?? 'image/jpeg';
      final base64 = result['base64'] as String?;
      if (base64 == null) return;
      final dataUrl = 'data:$mimeType;base64,$base64';
      if (!mounted) return;
      setState(() => _avatarUrl = dataUrl);
      final token = await SessionStorage().readToken();
      if (token != null && token.startsWith('local-')) {
        final handle = utf8.decode(
          base64Url.decode(token.substring('local-'.length)),
        );
        final file = File(
          '/data/user/0/com.amirchat.mobile/files/amir_chat_accounts.json',
        );
        if (await file.exists()) {
          final accounts = Map<String, dynamic>.from(
            jsonDecode(await file.readAsString()) as Map,
          );
          final account = accounts[handle];
          if (account is Map) {
            account['avatarDataUrl'] = dataUrl;
            accounts[handle] = account;
            await file.writeAsString(jsonEncode(accounts));
          }
        }
      }
    } on PlatformException {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppStrings.of(context).galleryOpenFailed)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final name = _displayName ?? '';
    final user = DemoUser(
      id: _handle ?? '',
      nameEn: name,
      nameAr: name,
      handle: _handle ?? '',
      initial: name.isEmpty ? '?' : name.substring(0, 1).toUpperCase(),
      color: const Color(0xFF9A6D83),
    );
    return CustomScrollView(
      key: const PageStorageKey('profile-scroll'),
      slivers: [
        SliverToBoxAdapter(
          child: PageHeading(
            title: strings.profile,
            trailing: IconButton(
              tooltip: strings.settings,
              onPressed: () => context.push('/settings'),
              icon: const Icon(Icons.settings_outlined),
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.all(AmirSpace.lg),
          sliver: SliverToBoxAdapter(
            child: Column(
              children: [
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: _openProfileDetail,
                    borderRadius: BorderRadius.circular(AmirRadius.lg),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(AmirSpace.xl),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF2A2339), AmirColors.surface],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(AmirRadius.lg),
                        border: Border.all(
                          color: AmirColors.gold.withValues(alpha: .18),
                        ),
                      ),
                      child: Column(
                        children: [
                          Stack(
                            alignment: Alignment.bottomRight,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: AmirColors.gold,
                                    width: 2,
                                  ),
                                ),
                                child: _avatarUrl == null
                                    ? DemoAvatar(
                                        user: user,
                                        size: 78,
                                        showStatus: true,
                                      )
                                    : CircleAvatar(
                                        radius: 39,
                                        backgroundImage:
                                            _avatarUrl!.startsWith('data:')
                                            ? MemoryImage(
                                                base64Decode(
                                                  _avatarUrl!.split(',').last,
                                                ),
                                              )
                                            : NetworkImage(_avatarUrl!),
                                      ),
                              ),
                              const PremiumBadge(),
                              Positioned(
                                right: 0,
                                bottom: 0,
                                child: IconButton.filled(
                                  tooltip: strings.changeProfilePhoto,
                                  onPressed: _pickAvatar,
                                  icon: const Icon(
                                    Icons.camera_alt_rounded,
                                    size: 18,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AmirSpace.md),
                          Text(
                            name.isEmpty
                                ? _profileUnavailableMessage(strings)
                                : user.name(strings.isArabic),
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          if (_handle != null) ...[
                            const SizedBox(height: AmirSpace.xs),
                            Directionality(
                              textDirection: TextDirection.ltr,
                              child: Text(
                                '@$_handle',
                                style: const TextStyle(color: AmirColors.muted),
                              ),
                            ),
                          ],
                          const SizedBox(height: AmirSpace.sm),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Directionality(
                                textDirection: TextDirection.ltr,
                                child: Text(
                                  'ID: ${_userId ?? _handle ?? '—'}',
                                  style: const TextStyle(
                                    color: AmirColors.muted,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                tooltip: strings.text('Copy ID', 'نسخ المعرّف'),
                                onPressed: () => _copyUserId(strings),
                                icon: const Icon(
                                  Icons.copy_rounded,
                                  size: 16,
                                  color: AmirColors.gold,
                                ),
                              ),
                              const Icon(
                                Icons.chevron_right_rounded,
                                color: AmirColors.muted,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AmirSpace.md),
                SurfacePanel(
                  padding: const EdgeInsets.symmetric(
                    vertical: AmirSpace.md,
                    horizontal: AmirSpace.sm,
                  ),
                  child: Row(
                    children: [
                      _ProfileStat(label: strings.followers, value: '—'),
                      _ProfileStat(label: strings.following, value: '—'),
                      _ProfileStat(
                        label: strings.text('Visitors', 'الزوار'),
                        value: '—',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AmirSpace.md),
                Row(
                  children: [
                    Expanded(
                      child: _ProfileFeatureCard(
                        title: strings.wallet,
                        subtitle: _coinBalance == null
                            ? strings.text(
                                'Balance unavailable',
                                'الرصيد غير متاح',
                              )
                            : '${_coinBalance!} ${strings.coins}',
                        icon: Icons.account_balance_wallet_rounded,
                        color: AmirColors.gold,
                        onTap: () => context.push('/wallet'),
                      ),
                    ),
                    const SizedBox(width: AmirSpace.md),
                    Expanded(
                      child: _ProfileFeatureCard(
                        title: strings.text('Agency', 'الوكالة'),
                        subtitle: strings.text('Unavailable', 'غير متاحة'),
                        icon: Icons.apartment_rounded,
                        color: AmirColors.blue,
                        onTap: () => _showUnavailable(strings),
                      ),
                    ),
                    const SizedBox(width: AmirSpace.md),
                    Expanded(
                      child: _ProfileFeatureCard(
                        title: strings.vip,
                        subtitle: strings.text(
                          'View membership preview',
                          'معاينة العضوية',
                        ),
                        icon: Icons.workspace_premium_rounded,
                        color: AmirColors.green,
                        onTap: () => context.push('/vip'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            AmirSpace.lg,
            0,
            AmirSpace.lg,
            AmirSpace.xl,
          ),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  strings.text('Quick access', 'وصول سريع'),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: AmirSpace.md),
                GridView.count(
                  crossAxisCount: 5,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: AmirSpace.sm,
                  crossAxisSpacing: AmirSpace.sm,
                  childAspectRatio: .78,
                  children: [
                    _ProfileTool(
                      icon: Icons.storefront_rounded,
                      label: strings.text('Store', 'المتجر'),
                      onTap: () => context.push('/wallet'),
                    ),
                    _ProfileTool(
                      icon: Icons.stars_rounded,
                      label: strings.level,
                      onTap: () => _showUnavailable(strings),
                    ),
                    _ProfileTool(
                      icon: Icons.groups_rounded,
                      label: strings.text('Family', 'الأسرة'),
                      onTap: () => _showUnavailable(strings),
                    ),
                    _ProfileTool(
                      icon: Icons.backpack_rounded,
                      label: strings.text('Bag', 'الحقيبة'),
                      onTap: () => _showUnavailable(strings),
                    ),
                    _ProfileTool(
                      icon: Icons.workspace_premium_rounded,
                      label: strings.aristocracy,
                      onTap: () => context.push('/nobility'),
                    ),
                  ],
                ),
                const SizedBox(height: AmirSpace.lg),
                _ProfileLink(
                  icon: Icons.favorite_outline_rounded,
                  title: 'CP',
                  subtitle: strings.text(
                    'Special relationship',
                    'العلاقة الخاصة',
                  ),
                  onTap: _openProfileDetail,
                ),
                const SizedBox(height: AmirSpace.sm),
                _ProfileLink(
                  icon: Icons.sticky_note_2_outlined,
                  title: strings.text('Notes', 'الملاحظات'),
                  subtitle: strings.text(
                    'Personal notes are unavailable',
                    'الملاحظات الشخصية غير متاحة',
                  ),
                  onTap: () => _showUnavailable(strings),
                ),
                const SizedBox(height: AmirSpace.sm),
                _ProfileLink(
                  icon: Icons.history_rounded,
                  title: strings.text('Gift history', 'سجل الهدايا'),
                  subtitle: strings.text(
                    'View your gift gallery',
                    'استعرض معرض الهدايا',
                  ),
                  onTap: () => context.push('/gifts'),
                ),
                const SizedBox(height: AmirSpace.sm),
                _ProfileLink(
                  icon: Icons.language_rounded,
                  title: strings.language,
                  subtitle: strings.text(
                    'Change app language',
                    'تغيير لغة التطبيق',
                  ),
                  onTap: () => context.push('/settings'),
                ),
                const SizedBox(height: AmirSpace.sm),
                _ProfileLink(
                  icon: Icons.card_giftcard_outlined,
                  title: strings.gifts,
                  subtitle: strings.giftGalleryDescription,
                  onTap: () => context.push('/gifts'),
                ),
                const SizedBox(height: AmirSpace.sm),
                _ProfileLink(
                  icon: Icons.settings_outlined,
                  title: strings.settings,
                  subtitle: strings.settingsDescription,
                  onTap: () => context.push('/settings'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ProfileStat extends StatelessWidget {
  const _ProfileStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            color: AmirColors.goldLight,
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: AmirSpace.xs),
        Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(color: AmirColors.muted, fontSize: 11),
        ),
      ],
    ),
  );
}

class _ProfileFeatureCard extends StatelessWidget {
  const _ProfileFeatureCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AmirRadius.md),
      child: SurfacePanel(
        padding: const EdgeInsets.all(AmirSpace.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: AmirSpace.sm),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
            ),
            const SizedBox(height: AmirSpace.xs),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: AmirColors.muted, fontSize: 10),
            ),
          ],
        ),
      ),
    ),
  );
}

class _ProfileTool extends StatelessWidget {
  const _ProfileTool({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AmirRadius.md),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AmirColors.elevated,
              borderRadius: BorderRadius.circular(AmirRadius.md),
            ),
            child: Icon(icon, color: AmirColors.gold),
          ),
          const SizedBox(height: AmirSpace.xs),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AmirColors.muted, fontSize: 10),
          ),
        ],
      ),
    ),
  );
}

class _ProfileLink extends StatelessWidget {
  const _ProfileLink({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AmirRadius.md),
      child: SurfacePanel(
        padding: const EdgeInsets.all(AmirSpace.lg),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: AmirColors.gold.withValues(alpha: .1),
                borderRadius: BorderRadius.circular(AmirRadius.sm),
              ),
              child: Icon(icon, color: AmirColors.gold),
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
            Icon(
              Directionality.of(context) == TextDirection.rtl
                  ? Icons.chevron_left_rounded
                  : Icons.chevron_right_rounded,
              color: AmirColors.muted,
            ),
          ],
        ),
      ),
    ),
  );
}

class ProfileDetailPage extends StatelessWidget {
  const ProfileDetailPage({
    this.displayName,
    this.handle,
    this.userId,
    this.isOwnProfile = false,
    super.key,
  });

  final String? displayName;
  final String? handle;
  final String? userId;
  final bool isOwnProfile;

  void _showUnavailable(BuildContext context, AppStrings strings) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(strings.unavailable)));
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(strings.text('My profile', 'ملفي الشخصي')),
        actions: [
          if (!isOwnProfile && userId?.isNotEmpty == true)
            PopupMenuButton<String>(
              tooltip: strings.text('More options', 'خيارات إضافية'),
              icon: const Icon(Icons.more_vert_rounded),
              onSelected: (action) =>
                  _handleProfileAction(context, strings, action),
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: 'unfollow',
                  child: Text(strings.text('Unfollow', 'إلغاء المتابعة')),
                ),
                PopupMenuItem(
                  value: 'relationship',
                  child: Text(
                    strings.text('End relationship', 'إنهاء العلاقة'),
                  ),
                ),
                PopupMenuItem(
                  value: 'block',
                  child: Text(strings.text('Block', 'حظر')),
                ),
                PopupMenuItem(
                  value: 'report',
                  child: Text(strings.text('Report', 'إبلاغ')),
                ),
              ],
            ),
          IconButton(
            tooltip: strings.text('Edit profile', 'تعديل الملف'),
            onPressed: () => _showUnavailable(context, strings),
            icon: const Icon(Icons.edit_outlined),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AmirSpace.lg),
        children: [
          Container(
            height: 150,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF4A315F), Color(0xFF9C6530)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(AmirRadius.lg),
              border: Border.all(color: AmirColors.gold.withValues(alpha: .3)),
            ),
            child: Align(
              alignment: Alignment.bottomRight,
              child: Padding(
                padding: const EdgeInsets.all(AmirSpace.md),
                child: IconButton.filledTonal(
                  tooltip: strings.text('Edit cover', 'تعديل الغلاف'),
                  onPressed: () => _showUnavailable(context, strings),
                  icon: const Icon(Icons.edit_rounded),
                ),
              ),
            ),
          ),
          const SizedBox(height: AmirSpace.lg),
          SurfacePanel(
            child: Row(
              children: [
                const CircleAvatar(
                  backgroundColor: AmirColors.elevated,
                  child: Icon(Icons.person_rounded, color: AmirColors.gold),
                ),
                const SizedBox(width: AmirSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        displayName?.isNotEmpty == true
                            ? displayName!
                            : strings.text('My profile', 'ملفي الشخصي'),
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      if (handle?.isNotEmpty == true)
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            '@$handle',
                            style: const TextStyle(
                              color: AmirColors.muted,
                              fontSize: 12,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Text(
                  strings.text(
                    'Presence unavailable',
                    'حالة الاتصال غير متاحة',
                  ),
                  style: const TextStyle(color: AmirColors.muted, fontSize: 10),
                ),
              ],
            ),
          ),
          if (userId?.isNotEmpty == true) ...[
            const SizedBox(height: AmirSpace.sm),
            Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                'ID: $userId',
                style: const TextStyle(color: AmirColors.muted, fontSize: 11),
              ),
            ),
          ],
          const SizedBox(height: AmirSpace.md),
          SurfacePanel(
            padding: const EdgeInsets.all(AmirSpace.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.favorite_rounded, color: AmirColors.rose),
                    const SizedBox(width: AmirSpace.sm),
                    Expanded(
                      child: Text(
                        strings.text(
                          'Special relationship (CP)',
                          'العلاقة الخاصة (CP)',
                        ),
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                    const PremiumBadge(),
                  ],
                ),
                const SizedBox(height: AmirSpace.md),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _showUnavailable(context, strings),
                        icon: const Icon(Icons.add_rounded),
                        label: Text(strings.text('Add partner', 'إضافة شريك')),
                      ),
                    ),
                    const SizedBox(width: AmirSpace.md),
                    const Chip(label: Text('LV.1')),
                  ],
                ),
                const SizedBox(height: AmirSpace.sm),
                Row(
                  children: List.generate(
                    3,
                    (index) => Expanded(
                      child: Padding(
                        padding: EdgeInsetsDirectional.only(
                          end: index == 2 ? 0 : AmirSpace.sm,
                        ),
                        child: InkWell(
                          onTap: () => _showUnavailable(context, strings),
                          borderRadius: BorderRadius.circular(AmirRadius.md),
                          child: Container(
                            height: 58,
                            decoration: BoxDecoration(
                              color: AmirColors.elevated,
                              borderRadius: BorderRadius.circular(
                                AmirRadius.md,
                              ),
                              border: Border.all(color: AmirColors.goldBorder),
                            ),
                            child: const Icon(
                              Icons.add_rounded,
                              color: AmirColors.muted,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AmirSpace.md),
          _DetailSection(
            title: strings.text('Badges', 'الأوسمة'),
            icon: Icons.military_tech_rounded,
            onTap: () => _showUnavailable(context, strings),
          ),
          const SizedBox(height: AmirSpace.sm),
          _DetailSection(
            title: strings.text('Vehicle', 'مركبة'),
            icon: Icons.directions_car_filled_rounded,
            onTap: () => _showUnavailable(context, strings),
          ),
          const SizedBox(height: AmirSpace.sm),
          _DetailSection(
            title: strings.text('Gifts', 'الهدايا'),
            icon: Icons.card_giftcard_rounded,
            onTap: () => context.push('/gifts'),
          ),
        ],
      ),
    );
  }

  Future<void> _handleProfileAction(
    BuildContext context,
    AppStrings strings,
    String action,
  ) async {
    switch (action) {
      case 'block':
        try {
          final targetId = userId;
          if (targetId == null || targetId.isEmpty) {
            throw const FormatException('Profile user ID is unavailable');
          }
          final token = await SessionStorage().readToken();
          if (token == null || token.startsWith('local-')) {
            await SessionStorage().addBlockedUserId(targetId);
          } else {
            await createApiClient().post<void>(
              '/api/users/blocks/users/${Uri.encodeComponent(targetId)}',
              options: Options(headers: {'Authorization': 'Bearer $token'}),
            );
          }
          if (!context.mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                token == null || token.startsWith('local-')
                    ? strings.text(
                        'Added to the local blocked list. Server-side blocking requires an account.',
                        'أُضيف المستخدم إلى قائمة الحظر المحلية. يتطلب الحظر من الخادم حساباً.',
                      )
                    : strings.text('User blocked.', 'تم حظر المستخدم.'),
              ),
            ),
          );
        } on FormatException {
          if (!context.mounted) return;
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(strings.unavailable)));
        } on DioException {
          if (!context.mounted) return;
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(strings.unavailable)));
        }
        break;
      case 'report':
        await _showReportDialog(context, strings);
        break;
      case 'unfollow':
      case 'relationship':
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              strings.text(
                'This action is unavailable because the social service is not connected.',
                'هذا الإجراء غير متاح لأن خدمة العلاقات الاجتماعية غير متصلة.',
              ),
            ),
          ),
        );
        break;
    }
  }

  Future<void> _showReportDialog(
    BuildContext context,
    AppStrings strings,
  ) async {
    final reasonController = TextEditingController();
    try {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(strings.text('Report user', 'الإبلاغ عن مستخدم')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: reasonController,
                maxLines: 3,
                maxLength: 300,
                decoration: InputDecoration(
                  hintText: strings.text('Reason', 'سبب الإبلاغ'),
                ),
              ),
              Text(
                strings.text(
                  'Reports cannot be submitted until a moderation service is connected.',
                  'لا يمكن إرسال البلاغ قبل ربط خدمة الإشراف.',
                ),
                style: const TextStyle(color: AmirColors.muted, fontSize: 11),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(strings.close),
            ),
            FilledButton(
              onPressed: null,
              child: Text(strings.text('Submit', 'إرسال')),
            ),
          ],
        ),
      );
    } finally {
      reasonController.dispose();
    }
  }
}

class _DetailSection extends StatelessWidget {
  const _DetailSection({
    required this.title,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SurfacePanel(
    child: Material(
      color: AmirColors.surface,
      borderRadius: BorderRadius.circular(AmirRadius.md),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        leading: Icon(icon, color: AmirColors.gold),
        title: Text(title),
        trailing: const Icon(Icons.expand_more_rounded),
        onExpansionChanged: (expanded) {
          if (expanded) onTap();
        },
        children: [
          Padding(
            padding: const EdgeInsets.all(AmirSpace.md),
            child: Text(
              AppStrings.of(context).unavailable,
              style: const TextStyle(color: AmirColors.muted),
            ),
          ),
        ],
      ),
    ),
  );
}
