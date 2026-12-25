import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/auth/auth_api.dart';
import '../../../core/auth/session_storage.dart';
import '../../../core/config/app_config.dart';
import '../../../core/data/dio_client.dart';
import '../../../core/localization/app_strings.dart';
import '../../../core/state/app_locale_controller.dart';
import '../../../core/theme/design_tokens.dart';
import '../../../shared/widgets/amir_components.dart';

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  late final TextEditingController _serverUrlController;
  bool _savingServerUrl = false;
  bool _loggingOut = false;

  @override
  void initState() {
    super.initState();
    _serverUrlController = TextEditingController(text: AppConfig.apiBaseUrl);
  }

  @override
  void dispose() {
    _serverUrlController.dispose();
    super.dispose();
  }

  Future<void> _saveServerUrl(AppStrings strings) async {
    if (_savingServerUrl) return;
    late final String serverUrl;
    try {
      serverUrl = AppConfig.normalizeApiBaseUrl(_serverUrlController.text);
    } on FormatException {
      _showMessage(
        strings.text(
          'Enter a valid HTTP or HTTPS server URL.',
          'أدخل رابط خادم صالحاً يبدأ بـ HTTP أو HTTPS.',
        ),
      );
      return;
    }

    setState(() => _savingServerUrl = true);
    final probe = Dio(
      BaseOptions(
        baseUrl: serverUrl,
        connectTimeout: const Duration(seconds: 8),
        receiveTimeout: const Duration(seconds: 8),
      ),
    );
    try {
      final response = await probe.get<Map<String, dynamic>>('/api/liveness');
      if (response.data?['status'] != 'ok') {
        throw const FormatException('Server liveness check failed.');
      }
      await AppConfig.saveApiBaseUrl(serverUrl);
      _serverUrlController.text = serverUrl;
      _showMessage(
        strings.text(
          'Server saved. Restart AMIR CHAT to apply it to all connections.',
          'تم حفظ الخادم. أعد تشغيل AMIR CHAT لتطبيقه على جميع الاتصالات.',
        ),
      );
    } on DioException {
      _showMessage(
        strings.text(
          'Could not reach that server. Check the URL and network.',
          'تعذر الوصول إلى الخادم. تحقق من الرابط والشبكة.',
        ),
      );
    } on FormatException {
      _showMessage(
        strings.text(
          'The server did not pass its health check.',
          'لم يجتز الخادم فحص الاتصال.',
        ),
      );
    } finally {
      probe.close(force: true);
      if (mounted) setState(() => _savingServerUrl = false);
    }
  }

  Future<void> _resetServerUrl(AppStrings strings) async {
    await AppConfig.resetApiBaseUrl();
    if (!mounted) return;
    _serverUrlController.text = AppConfig.defaultApiBaseUrl;
    _showMessage(
      strings.text(
        'Restored the built-in server URL. Restart AMIR CHAT to apply it.',
        'تمت استعادة رابط الخادم الافتراضي. أعد تشغيل AMIR CHAT لتطبيقه.',
      ),
    );
  }

  Future<void> _logout(AppStrings strings) async {
    if (_loggingOut) return;
    setState(() => _loggingOut = true);
    try {
      final storage = SessionStorage();
      final token = await storage.readToken();
      if (token != null && !token.startsWith('local-')) {
        await AuthApi(createApiClient()).logout();
      }
      await storage.clear();
      if (!mounted) return;
      context.go('/auth');
    } on DioException {
      _showMessage(
        strings.text(
          'Could not sign out from the server. Try again.',
          'تعذر تسجيل الخروج من الخادم. حاول مجدداً.',
        ),
      );
    } finally {
      if (mounted) setState(() => _loggingOut = false);
    }
  }

  void _showUnavailable(AppStrings strings) {
    _showMessage(strings.unavailable);
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          backgroundColor: AmirColors.elevated,
          content: Text(
            message,
            style: const TextStyle(color: AmirColors.text),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final locale = ref.watch(appLocaleProvider);
    return Scaffold(
      appBar: AppBar(
        leading: const BackButton(),
        title: Text(strings.settings),
      ),
      body: ListView(
        padding: const EdgeInsets.all(AmirSpace.lg),
        children: [
          PageHeading(
            title: strings.settingsTitle,
            subtitle: strings.text(
              'Choose a language or server',
              'اختر اللغة أو الخادم',
            ),
          ),
          const SizedBox(height: AmirSpace.xl),
          Text(
            strings.text('Server connection', 'اتصال الخادم'),
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AmirSpace.sm),
          SurfacePanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  strings.text(
                    'Use the API URL for the Wi-Fi/hotspot you are connected to.',
                    'استخدم رابط API الخاص بشبكة Wi-Fi أو نقطة الاتصال الحالية.',
                  ),
                  style: const TextStyle(color: AmirColors.muted),
                ),
                const SizedBox(height: AmirSpace.md),
                TextField(
                  controller: _serverUrlController,
                  keyboardType: TextInputType.url,
                  textDirection: TextDirection.ltr,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: InputDecoration(
                    labelText: strings.text('API server URL', 'رابط خادم API'),
                    hintText: 'http://192.168.1.16:3001',
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: AmirSpace.md),
                FilledButton(
                  onPressed: _savingServerUrl
                      ? null
                      : () => _saveServerUrl(strings),
                  child: _savingServerUrl
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(strings.text('Test and save', 'اختبر واحفظ')),
                ),
                TextButton(
                  onPressed: _savingServerUrl
                      ? null
                      : () => _resetServerUrl(strings),
                  child: Text(
                    strings.text(
                      'Restore built-in server URL',
                      'استعادة رابط الخادم الافتراضي',
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AmirSpace.xl),
          Text(
            strings.language,
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AmirSpace.sm),
          SurfacePanel(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                Material(
                  color: Colors.transparent,
                  child: _LanguageTile(
                    title: strings.english,
                    subtitle: 'English · LTR',
                    selected: locale.languageCode == 'en',
                    onTap: () =>
                        ref.read(appLocaleProvider.notifier).setLanguage('en'),
                  ),
                ),
                const Divider(height: 1),
                Material(
                  color: Colors.transparent,
                  child: _LanguageTile(
                    title: strings.arabic,
                    subtitle: 'العربية · RTL',
                    selected: locale.languageCode == 'ar',
                    onTap: () =>
                        ref.read(appLocaleProvider.notifier).setLanguage('ar'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AmirSpace.xl),
          SectionHeading(
            strings.text('Privacy and account', 'الخصوصية والحساب'),
          ),
          SurfacePanel(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                _SettingsAction(
                  icon: Icons.block_rounded,
                  title: strings.text('Blocked list', 'قائمة المحظورين'),
                  subtitle: strings.text(
                    'Blocked users and rooms',
                    'المستخدمون والغرف المحظورة',
                  ),
                  onTap: () => context.push('/settings/blocked'),
                ),
                const Divider(height: 1),
                _SettingsAction(
                  icon: Icons.phone_android_rounded,
                  title: strings.text('Phone number', 'رقم الهاتف'),
                  subtitle: '+966 · ${strings.unavailable}',
                  onTap: () => _showUnavailable(strings),
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.all(AmirSpace.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        strings.text('VIP privacy', 'خصوصية VIP'),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        strings.text(
                          'These options are disabled until the account service supports them.',
                          'هذه الخيارات معطلة حتى تدعمها خدمة الحساب.',
                        ),
                        style: const TextStyle(
                          color: AmirColors.muted,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                for (final option in [
                  strings.text('Hide online status', 'إخفاء حالة الاتصال'),
                  strings.text('Hide VIP badge', 'إخفاء شارة VIP'),
                  strings.text('Hide profile visits', 'إخفاء زيارات الملف'),
                  strings.text('Hide gifts', 'إخفاء الهدايا'),
                  strings.text('Private room history', 'سجل الغرف الخاص'),
                ])
                  Material(
                    color: AmirColors.surface,
                    child: SwitchListTile(
                      value: false,
                      onChanged: null,
                      title: Text(option, style: const TextStyle(fontSize: 13)),
                    ),
                  ),
                const Divider(height: 1),
                _SettingsAction(
                  icon: Icons.favorite_outline_rounded,
                  title: strings.text('CP pairing', 'العلاقة الخاصة CP'),
                  subtitle: strings.text(
                    'Pairing controls are unavailable.',
                    'إعدادات العلاقة غير متاحة.',
                  ),
                  onTap: () => _showUnavailable(strings),
                ),
                const Divider(height: 1),
                _SettingsAction(
                  icon: Icons.privacy_tip_outlined,
                  title: strings.text('Privacy policy', 'سياسة الخصوصية'),
                  subtitle: strings.unavailable,
                  onTap: () => _showUnavailable(strings),
                ),
                const Divider(height: 1),
                _SettingsAction(
                  icon: Icons.delete_outline_rounded,
                  title: strings.text('Delete account', 'حذف الحساب'),
                  subtitle: strings.text(
                    'Account deletion is not available.',
                    'حذف الحساب غير متاح حالياً.',
                  ),
                  onTap: () => _showUnavailable(strings),
                ),
              ],
            ),
          ),
          const SizedBox(height: AmirSpace.md),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _loggingOut ? null : () => _logout(strings),
              icon: _loggingOut
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.logout_rounded),
              label: Text(strings.text('Sign out', 'تسجيل الخروج')),
            ),
          ),
          const SizedBox(height: AmirSpace.lg),
        ],
      ),
    );
  }
}

class _SettingsAction extends StatelessWidget {
  const _SettingsAction({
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
    color: AmirColors.surface,
    child: ListTile(
      leading: Icon(icon, color: AmirColors.gold),
      title: Text(title),
      subtitle: Text(subtitle, style: const TextStyle(fontSize: 11)),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: onTap,
    ),
  );
}

class _LanguageTile extends StatelessWidget {
  const _LanguageTile({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
    subtitle: Text(subtitle, style: const TextStyle(color: AmirColors.muted)),
    trailing: selected
        ? const Icon(Icons.check_circle_rounded, color: AmirColors.gold)
        : const Icon(Icons.radio_button_off_rounded, color: AmirColors.muted),
    onTap: onTap,
  );
}

class BlockedListPage extends StatefulWidget {
  const BlockedListPage({super.key});

  @override
  State<BlockedListPage> createState() => _BlockedListPageState();
}

class _BlockedListPageState extends State<BlockedListPage> {
  int _tab = 0;
  List<(String, bool)> _blockedItems = const [];
  bool _loading = true;
  bool _localOnly = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final token = await SessionStorage().readToken();
    if (token == null || token.startsWith('local-')) {
      final ids = await SessionStorage().readBlockedUserIds();
      if (!mounted) return;
      setState(() {
        _blockedItems = ids.map((id) => (id, false)).toList();
        _localOnly = true;
        _loading = false;
      });
      return;
    }
    try {
      final response = await createApiClient().get<List<dynamic>>(
        '/api/users/blocks',
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      final items = (response.data ?? const [])
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .map((item) {
            final userId = item['targetUserId']?.toString();
            final roomId = item['roomId']?.toString();
            return userId != null && userId.isNotEmpty
                ? (userId, false)
                : (roomId ?? '', true);
          })
          .where((item) => item.$1.isNotEmpty)
          .toList();
      if (!mounted) return;
      setState(() {
        _blockedItems = items;
        _loading = false;
      });
    } on DioException {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = AppStrings.of(context).unavailable;
      });
    }
  }

  Future<void> _remove(String id, bool isRoom) async {
    try {
      if (_localOnly) {
        await SessionStorage().removeBlockedUserId(id);
      } else {
        final token = await SessionStorage().readToken();
        if (token == null || token.startsWith('local-')) {
          throw StateError('A server account is required to unblock this item');
        }
        final path = isRoom ? 'rooms' : 'users';
        await createApiClient().delete<void>(
          '/api/users/blocks/$path/${Uri.encodeComponent(id)}',
          options: Options(headers: {'Authorization': 'Bearer $token'}),
        );
      }
    } on DioException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppStrings.of(context).unavailable)),
        );
      }
      return;
    }
    if (!mounted) return;
    setState(() => _blockedItems.removeWhere((item) => item.$1 == id));
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(strings.text('Blocked list', 'قائمة المحظورين')),
      ),
      body: ListView(
        padding: const EdgeInsets.all(AmirSpace.lg),
        children: [
          Row(
            children: [
              ChoiceChip(
                label: Text(strings.text('Users', 'المستخدمون')),
                selected: _tab == 0,
                onSelected: (_) => setState(() => _tab = 0),
              ),
              const SizedBox(width: AmirSpace.sm),
              ChoiceChip(
                label: Text(strings.text('Rooms', 'الغرف')),
                selected: _tab == 1,
                onSelected: (_) => setState(() => _tab = 1),
              ),
            ],
          ),
          const SizedBox(height: AmirSpace.md),
          Text(
            _localOnly
                ? strings.text(
                    'This device-only list does not block users on the server.',
                    'هذه القائمة على الجهاز فقط ولا تحظر المستخدمين على الخادم.',
                  )
                : strings.text(
                    'Blocked users and rooms are enforced by the server.',
                    'يفرض الخادم حظر المستخدمين والغرف.',
                  ),
            style: const TextStyle(color: AmirColors.muted, fontSize: 12),
          ),
          const SizedBox(height: AmirSpace.md),
          if (_loadError != null)
            Text(_loadError!, style: const TextStyle(color: AmirColors.rose)),
          if (_loading)
            const Center(child: CircularProgressIndicator())
          else if (_blockedItems
              .where((item) => item.$2 == (_tab == 1))
              .isEmpty)
            PreviewStatePanel(
              kind: PreviewStateKind.empty,
              message: _tab == 1
                  ? strings.text('No blocked rooms.', 'لا توجد غرف محظورة.')
                  : strings.text(
                      'No blocked users.',
                      'لا يوجد مستخدمون محظورون.',
                    ),
            )
          else
            for (final item in _blockedItems.where(
              (item) => item.$2 == (_tab == 1),
            ))
              Padding(
                padding: const EdgeInsets.only(bottom: AmirSpace.sm),
                child: SurfacePanel(
                  padding: EdgeInsets.zero,
                  child: Material(
                    color: AmirColors.surface,
                    child: ListTile(
                      leading: Icon(
                        item.$2
                            ? Icons.meeting_room_outlined
                            : Icons.person_off_rounded,
                        color: AmirColors.rose,
                      ),
                      title: Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(item.$1),
                      ),
                      trailing: IconButton(
                        tooltip: strings.text('Unblock', 'إلغاء الحظر'),
                        onPressed: () => _remove(item.$1, item.$2),
                        icon: const Icon(Icons.remove_circle_outline_rounded),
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
