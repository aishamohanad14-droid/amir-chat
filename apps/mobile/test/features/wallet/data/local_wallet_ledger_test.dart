import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/wallet/data/local_wallet_ledger.dart';

void main() {
  late Directory directory;
  late LocalWalletLedger ledger;
  final token = 'local-${base64Url.encode(utf8.encode('@test'))}';

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('amir-wallet-test-');
    ledger = LocalWalletLedger(directory: directory);
    await File(
      '${directory.path}${Platform.pathSeparator}amir_chat_accounts.json',
    ).writeAsString(
      jsonEncode({
        '@test': {'coinBalance': 100, 'coinTransactions': <dynamic>[]},
      }),
    );
  });

  tearDown(() async {
    await directory.delete(recursive: true);
  });

  test('records local balance changes in the transaction history', () async {
    final result = await ledger.record(
      token: token,
      amount: -12,
      kind: 'GIFT_SENT',
      reference: 'rose',
    );

    expect(result?.balance, 88);
    expect(result?.transactions, hasLength(1));
    expect(result?.transactions.single.amount, -12);
    expect(result?.transactions.single.kind, 'GIFT_SENT');
    expect(result?.transactions.single.reference, 'rose');
  });

  test('does not allow a local transaction to overdraw the wallet', () async {
    await expectLater(
      ledger.record(token: token, amount: -101, kind: 'GIFT_SENT'),
      throwsStateError,
    );

    expect((await ledger.load(token))?.balance, 100);
  });
}
