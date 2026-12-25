import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../../../core/auth/session_storage.dart';
import '../../../core/data/dio_client.dart';
import '../../../core/localization/app_strings.dart';
import '../../../core/theme/design_tokens.dart';
import '../../../shared/widgets/amir_components.dart';

class GiftGalleryPage extends StatefulWidget {
  const GiftGalleryPage({super.key});

  @override
  State<GiftGalleryPage> createState() => _GiftGalleryPageState();
}

class _GiftGalleryPageState extends State<GiftGalleryPage> {
  String _category = 'all';
  List<Map<String, dynamic>> _gifts = const [];
  bool _loading = true;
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
      final response = await createApiClient().get<List<dynamic>>(
        '/api/gifts',
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      if (!mounted) return;
      setState(() {
        _gifts = (response.data ?? const [])
            .whereType<Map>()
            .map((gift) => Map<String, dynamic>.from(gift))
            .toList();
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

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final gifts = _gifts
        .where((gift) => _category == 'all' || gift['category'] == _category)
        .toList();
    return Scaffold(
      appBar: AppBar(leading: const BackButton(), title: Text(strings.gifts)),
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(AmirSpace.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SurfacePanel(
                    child: Row(
                      children: [
                        const Icon(
                          Icons.auto_awesome_rounded,
                          color: AmirColors.gold,
                          size: 23,
                        ),
                        const SizedBox(width: AmirSpace.md),
                        Expanded(
                          child: Text(
                            _error ??
                                strings.text(
                                  'Catalog and prices are loaded from the server. Gifts can only be sent to a seated room participant.',
                                  'تُحمّل قائمة الهدايا وأسعارها من الخادم. يمكن إرسال الهدية لمشارك جالس في غرفة فقط.',
                                ),
                            style: const TextStyle(
                              color: AmirColors.muted,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_loading) const LinearProgressIndicator(),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: SizedBox(
              height: 44,
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: AmirSpace.lg),
                scrollDirection: Axis.horizontal,
                children: [
                  _GiftFilter(
                    label: strings.all,
                    selected: _category == 'all',
                    onTap: () => setState(() => _category = 'all'),
                  ),
                  const SizedBox(width: AmirSpace.sm),
                  _GiftFilter(
                    label: strings.giftCategoryWarm,
                    selected: _category == 'warm',
                    onTap: () => setState(() => _category = 'warm'),
                  ),
                  const SizedBox(width: AmirSpace.sm),
                  _GiftFilter(
                    label: strings.giftCategorySpecial,
                    selected: _category == 'special',
                    onTap: () => setState(() => _category = 'special'),
                  ),
                ],
              ),
            ),
          ),
          if (_error != null && _gifts.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(AmirSpace.xl),
                  child: Text(
                    _error!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AmirColors.muted),
                  ),
                ),
              ),
            )
          else if (!_loading && gifts.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Text(
                  strings.text(
                    'No gifts are available.',
                    'لا توجد هدايا متاحة.',
                  ),
                  style: const TextStyle(color: AmirColors.muted),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.all(AmirSpace.lg),
              sliver: SliverGrid(
                delegate: SliverChildBuilderDelegate(
                  (context, index) => _ServerGiftTile(
                    gift: gifts[index],
                    isArabic: strings.isArabic,
                    onTap: () => _showGiftDetails(gifts[index]),
                  ),
                  childCount: gifts.length,
                ),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: AmirSpace.md,
                  crossAxisSpacing: AmirSpace.md,
                  childAspectRatio: .9,
                ),
              ),
            ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AmirSpace.lg,
                0,
                AmirSpace.lg,
                AmirSpace.xl,
              ),
              child: Text(
                strings.chooseGiftFromRoom,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AmirColors.muted, fontSize: 12),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showGiftDetails(Map<String, dynamic> gift) {
    final strings = AppStrings.of(context);
    final name = strings.isArabic
        ? gift['nameAr']?.toString() ?? ''
        : gift['nameEn']?.toString() ?? '';
    final price = (gift['price'] as num?)?.toInt();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AmirColors.surface,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AmirSpace.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.card_giftcard_rounded,
                size: 54,
                color: AmirColors.gold,
              ),
              const SizedBox(height: AmirSpace.md),
              Text(
                name,
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: AmirSpace.sm),
              Text(
                price == null ? strings.unavailable : '$price ${strings.coins}',
                style: const TextStyle(color: AmirColors.muted),
              ),
              const SizedBox(height: AmirSpace.lg),
              Text(
                strings.chooseGiftFromRoom,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AmirColors.muted),
              ),
              const SizedBox(height: AmirSpace.md),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(strings.close),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ServerGiftTile extends StatelessWidget {
  const _ServerGiftTile({
    required this.gift,
    required this.isArabic,
    required this.onTap,
  });

  final Map<String, dynamic> gift;
  final bool isArabic;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final name = isArabic
        ? gift['nameAr']?.toString() ?? ''
        : gift['nameEn']?.toString() ?? '';
    final price = (gift['price'] as num?)?.toInt();
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AmirRadius.lg),
        child: SurfacePanel(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.card_giftcard_rounded,
                size: 42,
                color: AmirColors.gold,
              ),
              const SizedBox(height: AmirSpace.md),
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: AmirSpace.xs),
              Text(
                price == null ? '—' : '$price',
                textDirection: TextDirection.ltr,
                style: const TextStyle(color: AmirColors.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GiftFilter extends StatelessWidget {
  const _GiftFilter({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ChoiceChip(
    label: Text(label),
    selected: selected,
    showCheckmark: false,
    onSelected: (_) => onTap(),
    selectedColor: AmirColors.gold,
    backgroundColor: AmirColors.surface,
    labelStyle: TextStyle(
      color: selected ? AmirColors.background : AmirColors.text,
      fontWeight: FontWeight.w600,
    ),
    side: BorderSide(color: selected ? AmirColors.gold : AmirColors.line),
  );
}
