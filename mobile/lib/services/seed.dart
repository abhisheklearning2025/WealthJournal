import 'dart:math';
import '../models/models.dart';
import '../models/cats.dart';
import 'engine.dart';

String _pad2(int n) => n.toString().padLeft(2, '0');

/// Ports seed() from the bundle — today-relative synthesized data.
AppState seed() {
  final now = DateTime.now();
  String fmtLocal(DateTime dt) =>
      '${dt.year}-${_pad2(dt.month)}-${_pad2(dt.day)}';
  String back(int mo) => fmtLocal(DateTime(now.year, now.month - mo, 12));
  String d(int mo, int day) =>
      fmtLocal(DateTime(now.year, now.month - mo, day));

  List<ValuePoint> hist(double base, double growth, double vol) {
    final out = <ValuePoint>[];
    for (int i = 7; i >= 0; i--) {
      final drift = base * (1 + growth * (7 - i)) + (sin(i * 1.7) * vol * base);
      out.add(ValuePoint(back(i), drift.roundToDouble()));
    }
    return out;
  }

  Account acc(
    String name,
    String cat,
    double growth,
    double vol, {
    required double base,
    String institution = '',
    String notes = '',
  }) {
    final h = hist(base, growth, vol);
    final c = CATS[cat]!;
    return Account(
      id: uid(),
      name: name,
      category: cat,
      type: c.type,
      currentValue: h.last.value,
      currency: 'INR',
      lastUpdated: h.last.date,
      updateCadence: c.cadence,
      isIlliquid: c.illiquid,
      excludeFromLiquid: c.illiquid,
      institution: institution,
      notes: notes,
      valueHistory: h,
    );
  }

  final accounts = <Account>[
    acc(
      'HDFC Savings',
      'cash',
      0.005,
      0.03,
      base: 420000,
      institution: 'HDFC Bank',
    ),
    acc(
      'SBI Fixed Deposit',
      'fd',
      0.006,
      0.001,
      base: 600000,
      institution: 'State Bank of India',
    ),
    acc(
      'Parag Parikh Flexi Cap',
      'mf',
      0.013,
      0.05,
      base: 1180000,
      institution: 'PPFAS',
      notes: 'Monthly SIP ₹25,000',
    ),
    acc('PPF', 'ppf', 0.006, 0.0, base: 740000, institution: 'Post Office'),
    acc('Sovereign Gold Bonds', 'gold', 0.009, 0.04, base: 310000),
    acc(
      'HDFC Home Loan',
      'homeloan',
      -0.004,
      0.0,
      base: 3850000,
      institution: 'HDFC',
      notes: '22 yrs left',
    ),
    acc(
      'Whitefield Flat',
      'realestate',
      0.003,
      0.0,
      base: 9200000,
      notes: '2BHK, self-occupied',
    ),
  ];

  final loans = <Loan>[
    recomputeLoan(
      Loan(
        id: uid(),
        date: d(3, 8),
        direction: 'lent',
        counterparty: 'Rohan',
        amount: 50000,
        reason: 'Medical emergency',
        repayments: [Repayment(d(1, 12), 20000, 'First instalment')],
      ),
    ),
    recomputeLoan(
      Loan(
        id: uid(),
        date: d(5, 2),
        direction: 'borrowed',
        counterparty: 'Dad',
        amount: 100000,
        reason: 'Car down payment',
        repayments: [Repayment(d(2, 5), 25000, '')],
      ),
    ),
    recomputeLoan(
      Loan(
        id: uid(),
        date: d(4, 18),
        direction: 'lent',
        counterparty: 'Meera',
        amount: 15000,
        reason: 'Trip booking',
        repayments: [Repayment(d(3, 20), 15000, 'Settled in full')],
      ),
    ),
  ];

  double loanOutAt(String dir, String dISO) =>
      loans.where((l) => l.direction == dir).fold(0.0, (s, l) {
        if (l.date.compareTo(dISO) > 0) return s;
        final repaid = l.repayments
            .where((r) => r.date.compareTo(dISO) <= 0)
            .fold(0.0, (a, r) => a + r.amount);
        return s + max(0, l.amount - repaid);
      });

  final snaps = <Snapshot>[];
  for (int i = 0; i < 8; i++) {
    double a = 0, l = 0, re = 0;
    final dateForMonth = accounts[0].valueHistory[i].date;
    for (final acct in accounts) {
      final v = acct.valueHistory[i].value;
      if (acct.type == 'asset') {
        a += v;
        if (acct.category == 'realestate') re += v;
      } else {
        l += v;
      }
    }
    a += loanOutAt('lent', dateForMonth);
    l += loanOutAt('borrowed', dateForMonth);
    final nw = a - l;
    final prev = i > 0 ? snaps[i - 1] : null;
    final dt = DateTime.parse(dateForMonth);
    snaps.add(
      Snapshot(
        month: monthKeyOf(dt),
        date: dateForMonth,
        totalAssets: a,
        totalLiabilities: l,
        netWorth: nw,
        netWorthExHome: nw - re,
        change: prev != null ? nw - prev.netWorth : 0,
        changePct: prev != null && prev.netWorth != 0
            ? (nw - prev.netWorth) / prev.netWorth.abs() * 100
            : 0,
        note: i == 5 ? 'Bonus credited; topped up SIP' : '',
      ),
    );
  }

  final tx = <Tx>[];
  void t(
    String date,
    String kind,
    double amount,
    String category,
    String description, [
    String counterparty = '',
  ]) {
    tx.add(
      Tx(
        id: uid(),
        date: date,
        kind: kind,
        amount: amount,
        category: category,
        description: description,
        counterparty: counterparty,
      ),
    );
  }

  for (int mo = 4; mo >= 0; mo--) {
    t(d(mo, 1), 'income', 185000, 'salary', 'Monthly salary', 'Acme Corp');
    t(d(mo, 3), 'expense', 24500, 'rent', 'Flat rent', 'Landlord');
    t(
      d(mo, 5),
      'expense',
      2300 + (mo * 60),
      'utilities',
      'Electricity & water',
    );
    t(
      d(mo, 7),
      'expense',
      8200 + (mo * 120),
      'groceries',
      'BigBasket + local kirana',
    );
    t(d(mo, 11), 'expense', 3100, 'fuel', 'Petrol');
    t(d(mo, 14), 'expense', 1900 + (mo * 90), 'dining', 'Weekend eating out');
    t(d(mo, 16), 'expense', 6000, 'emi', 'Home loan EMI extra', 'HDFC');
    t(d(mo, 19), 'expense', 799, 'subscriptions', 'Streaming + music');
    if (mo % 2 == 0) {
      t(d(mo, 21), 'expense', 4200, 'shopping', 'Clothes & essentials');
    }
    if (mo == 2) {
      t(
        d(mo, 9),
        'income',
        42000,
        'freelance',
        'Design project',
        'Side client',
      );
    }
    if (mo == 1) {
      t(d(mo, 24), 'expense', 12500, 'health', 'Dental work', 'Apollo');
    }
  }

  return AppState(
    accounts: accounts,
    snapshots: snaps,
    transactions: tx,
    loans: loans,
    settings: Settings(reminderDay: 1, theme: 'light', compactNumbers: false),
    lastCheckIn: snaps.last.date,
    bannerDismissed: null,
    meta: {'created': todayISO(), 'seeded': true},
  );
}

/// migrate(s) — ensure arrays, recompute loans, sort + recompute snapshot deltas,
/// and backfill per-record sync metadata for data created before sync existed.
AppState migrate(AppState s) {
  for (final l in s.loans) {
    recomputeLoan(l);
  }
  s.snapshots.sort((a, b) => a.month.compareTo(b.month));
  for (int i = 0; i < s.snapshots.length; i++) {
    final cur = s.snapshots[i];
    final prev = i > 0 ? s.snapshots[i - 1] : null;
    cur.change = prev != null ? cur.netWorth - prev.netWorth : 0;
    cur.changePct = prev != null && prev.netWorth != 0
        ? cur.change / prev.netWorth.abs() * 100
        : 0;
  }
  // Date-only fallbacks sort before any full-ISO edit on the same day, so a real
  // edit always wins a merge over a migrated default.
  final created = (s.meta['created'] as String?) ?? '1970-01-01';
  for (final a in s.accounts) {
    a.updatedAt ??= a.lastUpdated.isNotEmpty ? a.lastUpdated : created;
  }
  for (final t in s.transactions) {
    t.updatedAt ??= t.date.isNotEmpty ? t.date : created;
  }
  for (final l in s.loans) {
    l.updatedAt ??= l.date.isNotEmpty ? l.date : created;
  }
  for (final sn in s.snapshots) {
    sn.updatedAt ??= (sn.date != null && sn.date!.isNotEmpty)
        ? sn.date
        : '${sn.month}-01';
  }
  s.settingsUpdatedAt ??= created;
  return s;
}

/// normalizeImport — fill defaults on imported accounts/settings.
AppState normalizeImport(Map<String, dynamic> data) {
  return AppState.fromJson(data);
}

/// A brand-new, completely empty AppState. New users start here — no sample
/// data. Every screen renders its own empty-state guidance until the user
/// adds their first real entry. Sample/demo data is opt-in only (see [seed]).
AppState emptyState() {
  return AppState(
    accounts: [],
    snapshots: [],
    transactions: [],
    loans: [],
    settings: Settings(reminderDay: 1, theme: 'light', compactNumbers: false),
    lastCheckIn: null,
    bannerDismissed: null,
    meta: {'created': todayISO(), 'seeded': false},
  );
}
