import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import 'dart:io';

import '../../../core/localization/app_strings.dart';
import '../../../core/theme/design_tokens.dart';
import '../../../shared/widgets/amir_components.dart';
import '../../../core/auth/session_storage.dart';
import '../../../core/data/dio_client.dart';
import '../data/local_wallet_ledger.dart';

class WalletPage extends StatefulWidget {
  const WalletPage({super.key});

  @override
  State<WalletPage> createState() => _WalletPageState();
}

class _WalletPageState extends State<WalletPage> {
  int _balance = 0;
  List<WalletTransaction> _transactions = const [];
  bool _loaded = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final token = await SessionStorage().readToken();
    if (token == null) {
      if (mounted) {
        setState(() {
          _loaded = true;
          _loadError = stringsFor(context).walletSignInRequired;
        });
      }
      return;
    }

    if (token.startsWith('local-')) {
      try {
        final snapshot = await LocalWalletLedger().load(token);
        if (!mounted) return;
        setState(() {
          _balance = snapshot?.balance ?? 0;
          _transactions = snapshot?.transactions ?? const [];
          _loaded = true;
          if (snapshot == null) {
            _loadError = stringsFor(context).walletSignInRequired;
          }
        });
      } on FormatException {
        if (mounted) {
          setState(() {
            _loaded = true;
            _loadError = stringsFor(context).unavailable;
          });
        }
      } on FileSystemException {
        if (mounted) {
          setState(() {
            _loaded = true;
            _loadError = stringsFor(context).unavailable;
          });
        }
      }
      return;
    }

    try {
      final client = createApiClient();
      final options = Options(headers: {'Authorization': 'Bearer $token'});
      final response = await client.get<Map<String, dynamic>>(
        '/api/wallet',
        options: options,
      );
      final transactionResponse = await client.get<List<dynamic>>(
        '/api/wallet/transactions',
        options: options,
      );
      if (!mounted) return;
      setState(() {
        _balance = response.data?['coinBalance'] as int? ?? 0;
        _transactions = (transactionResponse.data ?? const [])
            .whereType<Map>()
            .map(
              (entry) =>
                  WalletTransaction.fromJson(Map<String, dynamic>.from(entry)),
            )
            .toList();
        _loaded = true;
      });
    } on DioException {
      if (!mounted) return;
      setState(() {
        _loaded = true;
        _loadError = stringsFor(context).unavailable;
      });
    }
  }

  Future<void> _showTopUpUnavailable(String package) async {
    final strings = AppStrings.of(context);
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(strings.paidCoinPurchase),
        content: Text(
          '$package ${strings.coins}\n\n${strings.paymentNotConfigured}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(strings.close),
          ),
        ],
      ),
    );
  }

  AppStrings stringsFor(BuildContext context) => AppStrings.of(context);

  String _transactionTitle(WalletTransaction transaction, AppStrings strings) {
    switch (transaction.kind) {
      case 'GIFT_SENT':
        return strings.giftSent;
      case 'GIFT_REFUND':
        return strings.giftRefund;
      case 'PAID_COINS':
        return strings.coinPurchase;
      case 'WELCOME_TRIAL':
        return strings.welcomeCoins;
      case 'ARISTOCRACY_UPGRADE':
        return strings.aristocracyPurchase;
      default:
        return strings.unknownTransaction;
    }
  }

  IconData _transactionIcon(String kind) {
    switch (kind) {
      case 'GIFT_SENT':
      case 'GIFT_REFUND':
        return Icons.card_giftcard_rounded;
      case 'PAID_COINS':
      case 'WELCOME_TRIAL':
        return Icons.monetization_on_outlined;
      case 'ARISTOCRACY_UPGRADE':
        return Icons.workspace_premium_rounded;
      default:
        return Icons.receipt_long_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final packages = ['1,000', '5,500', '12,000'];
    return Scaffold(
      appBar: AppBar(leading: const BackButton(), title: Text(strings.wallet)),
      body: ListView(
        padding: const EdgeInsets.all(AmirSpace.lg),
        children: [
          if (!_loaded) const LinearProgressIndicator(),
          if (_loadError != null) ...[
            const SizedBox(height: AmirSpace.md),
            Text(_loadError!, style: const TextStyle(color: AmirColors.muted)),
          ],
          const SizedBox(height: AmirSpace.lg),
          Container(
            padding: const EdgeInsets.all(AmirSpace.xl),
            decoration: BoxDecoration(
              gradient: AmirColors.roomGradient,
              borderRadius: BorderRadius.circular(AmirRadius.lg),
              border: Border.all(color: AmirColors.gold.withValues(alpha: .22)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  strings.currentBalance,
                  style: const TextStyle(
                    color: AmirColors.muted,
                    fontSize: 11,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: AmirSpace.md),
                Row(
                  children: [
                    const Icon(Icons.circle, color: AmirColors.gold, size: 24),
                    const SizedBox(width: AmirSpace.md),
                    Text(
                      _balance.toString(),
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const Spacer(),
                    const Icon(
                      Icons.account_balance_wallet_rounded,
                      color: AmirColors.gold,
                      size: 27,
                    ),
                  ],
                ),
                const SizedBox(height: AmirSpace.lg),
                Text(
                  '${strings.giftBalance}: $_balance ${strings.coins}',
                  textDirection: strings.isArabic
                      ? TextDirection.rtl
                      : TextDirection.ltr,
                  style: const TextStyle(color: AmirColors.muted),
                ),
              ],
            ),
          ),
          const SizedBox(height: AmirSpace.xl),
          SectionHeading(strings.topUpOptions),
          ...packages.map(
            (package) => Padding(
              padding: const EdgeInsets.only(bottom: AmirSpace.sm),
              child: Material(
                color: AmirColors.surface,
                borderRadius: BorderRadius.circular(AmirRadius.sm),
                child: ListTile(
                  leading: const Icon(
                    Icons.monetization_on_outlined,
                    color: AmirColors.gold,
                  ),
                  title: Text('$package ${strings.coins}'),
                  subtitle: Text(strings.paidPackage),
                  trailing: Icon(
                    Directionality.of(context) == TextDirection.rtl
                        ? Icons.chevron_left_rounded
                        : Icons.chevron_right_rounded,
                  ),
                  onTap: () => _showTopUpUnavailable(package),
                ),
              ),
            ),
          ),
          const SizedBox(height: AmirSpace.lg),
          SectionHeading(strings.transactions),
          SurfacePanel(
            child: Column(
              children: _transactions.isEmpty
                  ? [
                      Text(
                        strings.noTransactions,
                        style: const TextStyle(color: AmirColors.muted),
                      ),
                      const SizedBox(height: AmirSpace.sm),
                      Text(
                        strings.noPayments,
                        style: const TextStyle(
                          color: AmirColors.muted,
                          fontSize: 12,
                        ),
                      ),
                    ]
                  : [
                      for (
                        var index = 0;
                        index < _transactions.length;
                        index++
                      ) ...[
                        if (index > 0) const Divider(height: AmirSpace.xl),
                        _ActivityRow(
                          icon: _transactionIcon(_transactions[index].kind),
                          title: _transactionTitle(
                            _transactions[index],
                            strings,
                          ),
                          subtitle:
                              _transactions[index].reference ??
                              _transactions[index].createdAt
                                  .toLocal()
                                  .toString()
                                  .substring(0, 16),
                          amount: _transactions[index].amount,
                          coinLabel: strings.coins,
                        ),
                      ],
                    ],
            ),
          ),
          const SizedBox(height: AmirSpace.xl),
        ],
      ),
    );
  }
}

class _ActivityRow extends StatelessWidget {
  const _ActivityRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.amount,
    required this.coinLabel,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final int amount;
  final String coinLabel;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, color: AmirColors.gold, size: 20),
      const SizedBox(width: AmirSpace.md),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: AmirColors.muted, fontSize: 11),
            ),
          ],
        ),
      ),
      Text(
        '${amount > 0 ? '+' : ''}$amount $coinLabel',
        textDirection: TextDirection.ltr,
        style: const TextStyle(
          color: AmirColors.muted,
          fontWeight: FontWeight.w700,
        ),
      ),
    ],
  );
}
