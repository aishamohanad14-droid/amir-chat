import 'dart:convert';
import 'dart:io';

class WalletTransaction {
  const WalletTransaction({
    required this.amount,
    required this.kind,
    required this.createdAt,
    this.reference,
  });

  final int amount;
  final String kind;
  final DateTime createdAt;
  final String? reference;

  factory WalletTransaction.fromJson(Map<String, dynamic> json) {
    final parsedDate = DateTime.tryParse(json['createdAt']?.toString() ?? '');
    return WalletTransaction(
      amount: (json['amount'] as num?)?.toInt() ?? 0,
      kind: json['kind']?.toString() ?? 'UNKNOWN',
      createdAt: parsedDate ?? DateTime.fromMillisecondsSinceEpoch(0),
      reference: json['reference']?.toString(),
    );
  }
}

class LocalWalletSnapshot {
  const LocalWalletSnapshot({
    required this.balance,
    required this.transactions,
  });

  final int balance;
  final List<WalletTransaction> transactions;
}

class LocalWalletLedger {
  LocalWalletLedger({Directory? directory})
    : _directory =
          directory ?? Directory('/data/user/0/com.amirchat.mobile/files');

  final Directory _directory;

  File get _accountsFile => File(
    '${_directory.path}${Platform.pathSeparator}amir_chat_accounts.json',
  );

  Future<LocalWalletSnapshot?> load(String token) async {
    final handle = _handleFromToken(token);
    if (handle == null || !await _accountsFile.exists()) return null;

    final decoded = jsonDecode(await _accountsFile.readAsString());
    if (decoded is! Map) return null;
    final account = decoded[handle];
    if (account is! Map) return null;

    final rawTransactions = account['coinTransactions'];
    final transactions = rawTransactions is List
        ? rawTransactions
              .whereType<Map>()
              .map(
                (entry) => WalletTransaction.fromJson(
                  Map<String, dynamic>.from(entry),
                ),
              )
              .toList()
        : <WalletTransaction>[];

    return LocalWalletSnapshot(
      balance: (account['coinBalance'] as num?)?.toInt() ?? 0,
      transactions: transactions,
    );
  }

  Future<LocalWalletSnapshot?> record({
    required String token,
    required int amount,
    required String kind,
    String? reference,
    Map<String, Object?> accountUpdates = const {},
  }) async {
    final handle = _handleFromToken(token);
    if (handle == null || !await _accountsFile.exists()) return null;

    final decoded = jsonDecode(await _accountsFile.readAsString());
    if (decoded is! Map) return null;
    final accounts = Map<String, dynamic>.from(decoded);
    final rawAccount = accounts[handle];
    if (rawAccount is! Map) return null;

    final account = Map<String, dynamic>.from(rawAccount);
    final balance = (account['coinBalance'] as num?)?.toInt() ?? 0;
    final nextBalance = balance + amount;
    if (nextBalance < 0) {
      throw StateError('Insufficient local coin balance');
    }

    final transactions = account['coinTransactions'] is List
        ? List<dynamic>.from(account['coinTransactions'] as List)
        : <dynamic>[];
    transactions.insert(0, {
      'amount': amount,
      'kind': kind,
      'reference': reference,
      'createdAt': DateTime.now().toUtc().toIso8601String(),
    });

    account
      ..['coinBalance'] = nextBalance
      ..['coinTransactions'] = transactions.take(100).toList()
      ..addAll(accountUpdates);
    accounts[handle] = account;
    await _accountsFile.writeAsString(jsonEncode(accounts));

    return load(token);
  }

  String? _handleFromToken(String token) {
    if (!token.startsWith('local-')) return null;
    try {
      return utf8.decode(base64Url.decode(token.substring('local-'.length)));
    } on FormatException {
      return null;
    }
  }
}
