import 'dart:math';

String _pad2(int n) => n.toString().padLeft(2, '0');

String todayISO() {
  final d = DateTime.now();
  return '${d.year}-${_pad2(d.month)}-${_pad2(d.day)}';
}

String monthKeyOf([DateTime? d]) {
  d ??= DateTime.now();
  return '${d.year}-${_pad2(d.month)}';
}

/// Full ISO timestamp — used for per-record sync metadata (not business dates).
String nowISO() => DateTime.now().toUtc().toIso8601String();

final _rng = Random();

String _base36(int n) {
  if (n == 0) return '0';
  const digits = '0123456789abcdefghijklmnopqrstuvwxyz';
  var v = n.abs();
  final sb = StringBuffer();
  while (v > 0) {
    sb.write(digits[v % 36]);
    v ~/= 36;
  }
  return sb.toString().split('').reversed.join();
}

/// Mirrors: "a" + Math.random().toString(36).slice(2,9) + Date.now().toString(36).slice(-3)
String uid() {
  // random portion: 7 base-36 chars
  final randChars = StringBuffer();
  const digits = '0123456789abcdefghijklmnopqrstuvwxyz';
  while (randChars.length < 7) {
    randChars.write(digits[_rng.nextInt(36)]);
  }
  final now = _base36(DateTime.now().millisecondsSinceEpoch);
  final tail = now.length >= 3 ? now.substring(now.length - 3) : now;
  return 'a${randChars.toString().substring(0, 7)}$tail';
}

double asNum(dynamic v) {
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v) ?? 0;
  return 0;
}

class ValuePoint {
  String date;
  double value;
  ValuePoint(this.date, this.value);
  factory ValuePoint.fromJson(Map j) =>
      ValuePoint(j['date'] as String, asNum(j['value']));
  Map<String, dynamic> toJson() => {'date': date, 'value': value};
}

class Account {
  String id;
  String name;
  String category;
  String type; // asset | liability
  double currentValue;
  String currency;
  String lastUpdated;
  String updateCadence;
  bool isIlliquid;
  bool excludeFromLiquid;
  String institution;
  String notes;
  List<ValuePoint> valueHistory;

  /// Sync metadata: full ISO timestamp of the last edit (per-record merge).
  String? updatedAt;

  Account({
    required this.id,
    required this.name,
    required this.category,
    required this.type,
    required this.currentValue,
    this.currency = 'INR',
    required this.lastUpdated,
    required this.updateCadence,
    this.isIlliquid = false,
    this.excludeFromLiquid = false,
    this.institution = '',
    this.notes = '',
    List<ValuePoint>? valueHistory,
    this.updatedAt,
  }) : valueHistory = valueHistory ?? [];

  factory Account.fromJson(Map j) => Account(
    id: (j['id'] ?? uid()) as String,
    name: (j['name'] ?? '') as String,
    category: (j['category'] ?? 'cash') as String,
    type: (j['type'] ?? 'asset') as String,
    currentValue: asNum(j['currentValue']),
    currency: (j['currency'] ?? 'INR') as String,
    lastUpdated: (j['lastUpdated'] ?? todayISO()) as String,
    updateCadence: (j['updateCadence'] ?? 'monthly') as String,
    isIlliquid: j['isIlliquid'] == true,
    excludeFromLiquid: j['excludeFromLiquid'] == true,
    institution: (j['institution'] ?? '') as String,
    notes: (j['notes'] ?? '') as String,
    valueHistory: ((j['valueHistory'] as List?) ?? [])
        .map((e) => ValuePoint.fromJson(e as Map))
        .toList(),
    updatedAt: j['updatedAt'] as String?,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'category': category,
    'type': type,
    'currentValue': currentValue,
    'currency': currency,
    'lastUpdated': lastUpdated,
    'updateCadence': updateCadence,
    'isIlliquid': isIlliquid,
    'excludeFromLiquid': excludeFromLiquid,
    'institution': institution,
    'notes': notes,
    'valueHistory': valueHistory.map((e) => e.toJson()).toList(),
    'updatedAt': updatedAt,
  };
}

class Snapshot {
  String month;
  String? date;
  double totalAssets;
  double totalLiabilities;
  double netWorth;
  double netWorthExHome;
  double change;
  double changePct;
  String note;
  String? updatedAt;

  Snapshot({
    required this.month,
    this.date,
    required this.totalAssets,
    required this.totalLiabilities,
    required this.netWorth,
    required this.netWorthExHome,
    this.change = 0,
    this.changePct = 0,
    this.note = '',
    this.updatedAt,
  });

  factory Snapshot.fromJson(Map j) => Snapshot(
    month: j['month'] as String,
    date: j['date'] as String?,
    totalAssets: asNum(j['totalAssets']),
    totalLiabilities: asNum(j['totalLiabilities']),
    netWorth: asNum(j['netWorth']),
    netWorthExHome: asNum(j['netWorthExHome']),
    change: asNum(j['change']),
    changePct: asNum(j['changePct']),
    note: (j['note'] ?? '') as String,
    updatedAt: j['updatedAt'] as String?,
  );

  Map<String, dynamic> toJson() => {
    'month': month,
    'date': date,
    'totalAssets': totalAssets,
    'totalLiabilities': totalLiabilities,
    'netWorth': netWorth,
    'netWorthExHome': netWorthExHome,
    'change': change,
    'changePct': changePct,
    'note': note,
    'updatedAt': updatedAt,
  };
}

class Tx {
  String id;
  String date;
  String kind; // expense | income
  double amount;
  String category;
  String description;
  String counterparty;
  String account;
  String notes;
  String? updatedAt;

  Tx({
    required this.id,
    required this.date,
    required this.kind,
    required this.amount,
    required this.category,
    this.description = '',
    this.counterparty = '',
    this.account = '',
    this.notes = '',
    this.updatedAt,
  });

  factory Tx.fromJson(Map j) => Tx(
    id: (j['id'] ?? uid()) as String,
    date: j['date'] as String,
    kind: j['kind'] as String,
    amount: asNum(j['amount']),
    category: (j['category'] ?? 'misc') as String,
    description: (j['description'] ?? '') as String,
    counterparty: (j['counterparty'] ?? '') as String,
    account: (j['account'] ?? '') as String,
    notes: (j['notes'] ?? '') as String,
    updatedAt: j['updatedAt'] as String?,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'date': date,
    'kind': kind,
    'amount': amount,
    'category': category,
    'description': description,
    'counterparty': counterparty,
    'account': account,
    'notes': notes,
    'updatedAt': updatedAt,
  };
}

class Repayment {
  String date;
  double amount;
  String note;
  Repayment(this.date, this.amount, this.note);
  factory Repayment.fromJson(Map j) => Repayment(
    j['date'] as String,
    asNum(j['amount']),
    (j['note'] ?? '') as String,
  );
  Map<String, dynamic> toJson() => {
    'date': date,
    'amount': amount,
    'note': note,
  };
}

class Loan {
  String id;
  String date;
  String direction; // lent | borrowed
  String counterparty;
  double amount;
  String reason;
  List<Repayment> repayments;
  String notes;
  // derived
  double outstandingBalance;
  String status;
  String? settledDate;
  String? updatedAt;

  Loan({
    required this.id,
    required this.date,
    required this.direction,
    required this.counterparty,
    required this.amount,
    this.reason = '',
    List<Repayment>? repayments,
    this.notes = '',
    this.outstandingBalance = 0,
    this.status = 'outstanding',
    this.settledDate,
    this.updatedAt,
  }) : repayments = repayments ?? [];

  factory Loan.fromJson(Map j) => Loan(
    id: (j['id'] ?? uid()) as String,
    date: j['date'] as String,
    direction: j['direction'] as String,
    counterparty: (j['counterparty'] ?? '') as String,
    amount: asNum(j['amount']),
    reason: (j['reason'] ?? '') as String,
    repayments: ((j['repayments'] as List?) ?? [])
        .map((e) => Repayment.fromJson(e as Map))
        .toList(),
    notes: (j['notes'] ?? '') as String,
    outstandingBalance: asNum(j['outstandingBalance']),
    status: (j['status'] ?? 'outstanding') as String,
    settledDate: j['settledDate'] as String?,
    updatedAt: j['updatedAt'] as String?,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'date': date,
    'direction': direction,
    'counterparty': counterparty,
    'amount': amount,
    'reason': reason,
    'repayments': repayments.map((e) => e.toJson()).toList(),
    'notes': notes,
    'outstandingBalance': outstandingBalance,
    'status': status,
    'settledDate': settledDate,
    'updatedAt': updatedAt,
  };
}

class Settings {
  int reminderDay;
  String theme; // light | dark
  bool compactNumbers;
  Settings({
    this.reminderDay = 1,
    this.theme = 'light',
    this.compactNumbers = false,
  });
  factory Settings.fromJson(Map j) => Settings(
    reminderDay: (j['reminderDay'] as num?)?.toInt() ?? 1,
    theme: (j['theme'] ?? 'light') as String,
    compactNumbers: j['compactNumbers'] == true,
  );
  Map<String, dynamic> toJson() => {
    'reminderDay': reminderDay,
    'theme': theme,
    'compactNumbers': compactNumbers,
  };
}

class AppState {
  List<Account> accounts;
  List<Snapshot> snapshots;
  List<Tx> transactions;
  List<Loan> loans;
  Settings settings;
  String? lastCheckIn;
  String? bannerDismissed;
  Map<String, dynamic> meta;

  /// Sync metadata: id -> ISO timestamp of deletion, so removals propagate
  /// across devices instead of being resurrected by a merge.
  Map<String, String> tombstones;

  /// Sync metadata: last-edit timestamp for the singleton group
  /// (settings / lastCheckIn / bannerDismissed), merged last-write-wins.
  String? settingsUpdatedAt;

  AppState({
    required this.accounts,
    required this.snapshots,
    required this.transactions,
    required this.loans,
    required this.settings,
    this.lastCheckIn,
    this.bannerDismissed,
    Map<String, dynamic>? meta,
    Map<String, String>? tombstones,
    this.settingsUpdatedAt,
  }) : meta = meta ?? {},
       tombstones = tombstones ?? {};

  factory AppState.fromJson(Map j) => AppState(
    accounts: ((j['accounts'] as List?) ?? [])
        .map((e) => Account.fromJson(e as Map))
        .toList(),
    snapshots: ((j['snapshots'] as List?) ?? [])
        .map((e) => Snapshot.fromJson(e as Map))
        .toList(),
    transactions: ((j['transactions'] as List?) ?? [])
        .map((e) => Tx.fromJson(e as Map))
        .toList(),
    loans: ((j['loans'] as List?) ?? [])
        .map((e) => Loan.fromJson(e as Map))
        .toList(),
    settings: Settings.fromJson((j['settings'] as Map?) ?? {}),
    lastCheckIn: j['lastCheckIn'] as String?,
    bannerDismissed: j['bannerDismissed'] as String?,
    meta: (j['meta'] as Map?)?.cast<String, dynamic>() ?? {},
    tombstones:
        (j['tombstones'] as Map?)?.map(
          (k, v) => MapEntry(k as String, v as String),
        ) ??
        {},
    settingsUpdatedAt: j['settingsUpdatedAt'] as String?,
  );

  Map<String, dynamic> toJson() => {
    'accounts': accounts.map((e) => e.toJson()).toList(),
    'snapshots': snapshots.map((e) => e.toJson()).toList(),
    'transactions': transactions.map((e) => e.toJson()).toList(),
    'loans': loans.map((e) => e.toJson()).toList(),
    'settings': settings.toJson(),
    'lastCheckIn': lastCheckIn,
    'bannerDismissed': bannerDismissed,
    'meta': meta,
    'tombstones': tombstones,
    'settingsUpdatedAt': settingsUpdatedAt,
  };
}
