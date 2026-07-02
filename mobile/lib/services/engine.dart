import 'dart:math';
import 'package:flutter/material.dart';
import '../models/models.dart';
import '../models/cats.dart';
import 'formatters.dart';

/// recomputeLoan — mutates the loan's derived fields.
Loan recomputeLoan(Loan loan) {
  final repaid = loanRepaidTotal(loan);
  loan.outstandingBalance = max(0, loan.amount - repaid);
  if (loan.outstandingBalance <= 0) {
    loan.status = 'settled';
    if (loan.settledDate == null || loan.settledDate!.isEmpty) {
      loan.settledDate = loan.repayments.isNotEmpty
          ? loan.repayments.last.date
          : todayISO();
    }
  } else if (repaid > 0) {
    loan.status = 'partial';
    loan.settledDate = null;
  } else {
    loan.status = 'outstanding';
    loan.settledDate = null;
  }
  return loan;
}

double loanRepaidTotal(Loan loan, [String? dateISO]) {
  double s = 0;
  for (final r in loan.repayments) {
    if (dateISO == null || r.date.compareTo(dateISO) <= 0) s += r.amount;
  }
  return s;
}

double loanOutstandingAt(Loan loan, [String? dateISO]) {
  if (dateISO != null && loan.date.compareTo(dateISO) > 0) return 0;
  return max(0, loan.amount - loanRepaidTotal(loan, dateISO));
}

// ---- Data classes ----
class Totals {
  final double totalAssets,
      totalLiabilities,
      netWorth,
      netWorthExHome,
      liquidNetWorth,
      realEstate,
      receivable,
      payable;
  Totals(
    this.totalAssets,
    this.totalLiabilities,
    this.netWorth,
    this.netWorthExHome,
    this.liquidNetWorth,
    this.realEstate,
    this.receivable,
    this.payable,
  );
}

class AllocSlice {
  final String key, label;
  final Color color;
  final double value;
  AllocSlice(this.key, this.label, this.color, this.value);
}

class Recon {
  double assets = 0,
      liab = 0,
      liquid = 0,
      illiquid = 0,
      realEstate = 0,
      gold = 0;
  Map<String, double> cats = {};
  double get netWorth => assets - liab;
}

class GrowthCell {
  final String label;
  final bool ok;
  final double abs, pct;
  GrowthCell(this.label, this.ok, [this.abs = 0, this.pct = 0]);
}

class Mover {
  final String key, label;
  final double open, close, delta, pct;
  Mover(this.key, this.label, this.open, this.close, this.delta, this.pct);
}

class Observation {
  final String tone, text;
  Observation(this.tone, this.text);
}

class CmpRow {
  final String label, cur, prev;
  CmpRow(this.label, this.cur, this.prev);
}

class Person {
  final String name;
  double lent = 0, borrowed = 0;
  List<Loan> loans = [];
  double net = 0;
  bool hasOpen = false;
  Person(this.name);
}

class Report {
  final String period, pLabel;
  final Snapshot opening, closing;
  final double change, pct, liqNW;
  final String? topDriverLabel;
  final Mover? biggestMover;
  final List<Mover> movers;
  final bool hasYr;
  final double yrAbs, yrPct;
  final String? crossedLabel;
  final String headline, narr;
  final List<Observation> observations;
  final List<CmpRow> comparison;
  final double spend, prevSpend, income;
  final String? spendTopCat;
  final double spendPct, lentInWin, repaidToYou, owedNow, oweNow;
  final String fromMk;
  Report({
    required this.period,
    required this.pLabel,
    required this.opening,
    required this.closing,
    required this.change,
    required this.pct,
    required this.liqNW,
    required this.topDriverLabel,
    required this.biggestMover,
    required this.movers,
    required this.hasYr,
    required this.yrAbs,
    required this.yrPct,
    required this.crossedLabel,
    required this.headline,
    required this.narr,
    required this.observations,
    required this.comparison,
    required this.spend,
    required this.prevSpend,
    required this.income,
    required this.spendTopCat,
    required this.spendPct,
    required this.lentInWin,
    required this.repaidToYou,
    required this.owedNow,
    required this.oweNow,
    required this.fromMk,
  });
}

const Map<String, ({String label, int months})> PERIODS = {
  'monthly': (label: 'Monthly', months: 1),
  'quarterly': (label: 'Quarterly', months: 3),
  'yearly': (label: 'Yearly', months: 12),
};
const List<double> MILESTONES = [
  1000000,
  2500000,
  5000000,
  10000000,
  20000000,
  50000000,
  100000000,
  200000000,
  500000000,
];

String mileLabel(double v) => fmtCompact(v);

/// The computation engine — wraps a single AppState (mirrors global `state`).
class Engine {
  final AppState state;
  Engine(this.state);

  bool isStale(Account acc) {
    if (acc.lastUpdated.isEmpty) return true;
    final d = DateTime.parse('${normalizeDate(acc.lastUpdated)}T00:00:00');
    final days = DateTime.now().difference(d).inMilliseconds ~/ 86400000;
    return days > (CADENCE_DAYS[acc.updateCadence] ?? 31);
  }

  List<Loan> loansBy(String direction) =>
      state.loans.where((l) => l.direction == direction).toList();

  double derivedReceivable() =>
      loansBy('lent').fold(0.0, (s, l) => s + loanOutstandingAt(l));
  double derivedPayable() =>
      loansBy('borrowed').fold(0.0, (s, l) => s + loanOutstandingAt(l));
  double receivableAt(String d) =>
      loansBy('lent').fold(0.0, (s, l) => s + loanOutstandingAt(l, d));
  double payableAt(String d) =>
      loansBy('borrowed').fold(0.0, (s, l) => s + loanOutstandingAt(l, d));

  Totals totals(List<Account> accounts) {
    double a = 0, l = 0, realEstate = 0, liquidA = 0;
    for (final acc in accounts) {
      final v = acc.currentValue;
      if (acc.type == 'asset') {
        a += v;
        if (acc.category == 'realestate') realEstate += v;
        if (!acc.isIlliquid && !acc.excludeFromLiquid) liquidA += v;
      } else {
        l += v;
      }
    }
    final r = derivedReceivable(), p = derivedPayable();
    a += r;
    l += p;
    final nw = a - l;
    return Totals(a, l, nw, nw - realEstate, liquidA - l, realEstate, r, p);
  }

  List<AllocSlice> assetAllocation(List<Account> accounts) {
    final map = <String, double>{};
    for (final a in accounts) {
      if (a.type != 'asset' || a.currentValue <= 0) continue;
      map[a.category] = (map[a.category] ?? 0) + a.currentValue;
    }
    final r = derivedReceivable();
    if (r > 0) map['receivable'] = (map['receivable'] ?? 0) + r;
    var arr = map.entries
        .map(
          (e) => AllocSlice(
            e.key,
            CATS[e.key]!.label,
            CATS[e.key]!.color,
            e.value,
          ),
        )
        .toList();
    arr.sort((x, y) => y.value.compareTo(x.value));
    if (arr.length > 7) {
      final keep = arr.sublist(0, 6);
      final rest = arr.sublist(6).fold(0.0, (s, x) => s + x.value);
      keep.add(AllocSlice('_other', 'Other', const Color(0xFF9AA0A6), rest));
      arr = keep;
    }
    return arr;
  }

  double? accountValueAt(Account a, String dateISO) {
    double? val;
    for (final e in a.valueHistory) {
      if (e.date.compareTo(dateISO) <= 0) val = e.value;
    }
    return val;
  }

  Recon reconstructAt(String dateISO) {
    final r = Recon();
    for (final a in state.accounts) {
      final v = accountValueAt(a, dateISO);
      if (v == null) continue;
      if (a.type == 'asset') {
        r.assets += v;
        r.cats[a.category] = (r.cats[a.category] ?? 0) + v;
        if (a.isIlliquid || a.excludeFromLiquid) {
          r.illiquid += v;
        } else {
          r.liquid += v;
        }
        if (a.category == 'realestate') r.realEstate += v;
        if (a.category == 'gold') r.gold += v;
      } else {
        r.liab += v;
      }
    }
    final rec = receivableAt(dateISO), p = payableAt(dateISO);
    if (rec > 0) {
      r.assets += rec;
      r.illiquid += rec;
      r.cats['receivable'] = (r.cats['receivable'] ?? 0) + rec;
    }
    r.liab += p;
    return r;
  }

  String snapDate(Snapshot s) => s.date ?? '${s.month}-15';

  // ---- month helpers ----
  static String shiftMonth(String mk, int delta) {
    final parts = mk.split('-').map(int.parse).toList();
    final idx = parts[0] * 12 + (parts[1] - 1) + delta;
    return '${idx ~/ 12}-${(idx % 12 + 1).toString().padLeft(2, '0')}';
  }

  static int monthsBetween(String a, String b) {
    final pa = a.split('-').map(int.parse).toList();
    final pb = b.split('-').map(int.parse).toList();
    return (pb[0] - pa[0]) * 12 + (pb[1] - pa[1]);
  }

  Snapshot? snapAtOrBefore(List<Snapshot> snaps, String targetMonth) {
    Snapshot? best;
    for (final s in snaps) {
      if (s.month.compareTo(targetMonth) <= 0) best = s;
    }
    return best;
  }

  static List<double> movingAvg(List<double> arr, int w) {
    return List.generate(arr.length, (i) {
      final seg = arr.sublist(max(0, i - w + 1), i + 1);
      return seg.fold(0.0, (a, b) => a + b) / seg.length;
    });
  }

  // ---- ledger ----
  List<Tx> txForMonth(String mk) =>
      state.transactions.where((t) => t.date.substring(0, 7) == mk).toList();

  static double sumKind(List<Tx> list, String kind) =>
      list.where((t) => t.kind == kind).fold(0.0, (s, t) => s + t.amount);

  static Map<String, double> spendByCat(List<Tx> list) {
    final m = <String, double>{};
    for (final t in list.where((t) => t.kind == 'expense')) {
      m[t.category] = (m[t.category] ?? 0) + t.amount;
    }
    return m;
  }

  static String? topCatLabel(Map<String, double> map) {
    String? k;
    double v = 0;
    map.forEach((c, val) {
      if (val > v) {
        v = val;
        k = c;
      }
    });
    return k != null ? txCatLabel(k) : null;
  }

  List<({String name, double v})> topPeople(List<Tx> list, String kind, int n) {
    final m = <String, double>{};
    for (final t in list.where(
      (t) => t.kind == kind && t.counterparty.isNotEmpty,
    )) {
      m[t.counterparty] = (m[t.counterparty] ?? 0) + t.amount;
    }
    final arr = m.entries.map((e) => (name: e.key, v: e.value)).toList();
    arr.sort((a, b) => b.v.compareTo(a.v));
    return arr.take(n).toList();
  }

  List<Person> peopleLedger() {
    final map = <String, Person>{};
    for (final l in state.loans) {
      final name = l.counterparty.isEmpty ? 'Someone' : l.counterparty;
      final p = map.putIfAbsent(name, () => Person(name));
      p.loans.add(l);
      final out = loanOutstandingAt(l);
      if (l.direction == 'lent') {
        p.lent += out;
      } else {
        p.borrowed += out;
      }
    }
    final list = map.values.toList();
    for (final p in list) {
      p.net = p.lent - p.borrowed;
      p.hasOpen = p.lent > 0 || p.borrowed > 0;
    }
    list.sort((a, b) {
      final ho = (b.hasOpen ? 1 : 0) - (a.hasOpen ? 1 : 0);
      if (ho != 0) return ho;
      return b.net.abs().compareTo(a.net.abs());
    });
    return list;
  }

  List<Loan> openLoans() =>
      state.loans.where((l) => loanOutstandingAt(l) > 0).toList();

  Account? findAcc(String id) {
    for (final a in state.accounts) {
      if (a.id == id) return a;
    }
    return null;
  }

  Loan? findLoan(String id) {
    for (final l in state.loans) {
      if (l.id == id) return l;
    }
    return null;
  }

  String accName(String id) => findAcc(id)?.name ?? '';

  // ---- dashboard helpers ----
  bool dueForCheckin() {
    final last = state.lastCheckIn != null
        ? DateTime.parse('${normalizeDate(state.lastCheckIn!)}T00:00:00')
        : null;
    if (last == null) return true;
    final days = DateTime.now().difference(last).inMilliseconds ~/ 86400000;
    if (days >= 30) return true;
    final day = DateTime.now().day;
    if (day >= (state.settings.reminderDay) &&
        monthKeyOf(last) != monthKeyOf()) {
      return true;
    }
    return false;
  }

  int monthsLogged() {
    final snaps = state.snapshots;
    if (snaps.isEmpty) return 0;
    final now = DateTime.now();
    int logged = 0;
    for (int i = 0; i < 12; i++) {
      final k = monthKeyOf(DateTime(now.year, now.month - i, 1));
      if (snaps.any((s) => s.month == k)) logged++;
    }
    return logged;
  }

  // ---- analytics ----
  List<({double value, String month})> milestoneHits() {
    final hits = <({double value, String month})>[];
    for (final m in MILESTONES) {
      Snapshot? s;
      for (final x in state.snapshots) {
        if (x.netWorth >= m) {
          s = x;
          break;
        }
      }
      if (s != null) hits.add((value: m, month: s.month));
    }
    return hits;
  }

  List<GrowthCell> growthCells() {
    final snaps = state.snapshots;
    final cur = snaps.last;
    final defs = <(String, dynamic)>[
      ('1M', 1),
      ('3M', 3),
      ('6M', 6),
      ('YTD', 'ytd'),
      ('1Y', 12),
      ('All', null),
    ];
    return defs.map((d) {
      final label = d.$1;
      final spec = d.$2;
      Snapshot? base;
      if (spec == null) {
        base = snaps.first;
      } else if (spec == 'ytd') {
        final y = DateTime.now().year;
        base = snapAtOrBefore(snaps, '${y - 1}-12');
      } else {
        base = snapAtOrBefore(snaps, shiftMonth(cur.month, -(spec as int)));
      }
      if (base == null || identical(base, cur) || base.month == cur.month) {
        return GrowthCell(label, false);
      }
      final abs = cur.netWorth - base.netWorth;
      final pct = base.netWorth != 0 ? abs / base.netWorth.abs() * 100 : 0;
      return GrowthCell(label, true, abs, pct.toDouble());
    }).toList();
  }

  List<({String label, double v})> spendWindowCells() {
    final cur = state.snapshots.last.month;
    final defs = <(String, dynamic)>[
      ('1M', 1),
      ('3M', 3),
      ('6M', 6),
      ('YTD', 'ytd'),
      ('1Y', 12),
      ('All', null),
    ];
    return defs.map((d) {
      final label = d.$1;
      final spec = d.$2;
      String fromMk;
      if (spec == null) {
        fromMk = '0000-00';
      } else if (spec == 'ytd') {
        fromMk = '${DateTime.now().year}-01';
      } else {
        fromMk = shiftMonth(cur, -((spec as int) - 1));
      }
      final v = state.transactions
          .where(
            (t) =>
                t.kind == 'expense' &&
                t.date.substring(0, 7).compareTo(fromMk) >= 0 &&
                t.date.substring(0, 7).compareTo(cur) <= 0,
          )
          .fold(0.0, (s, t) => s + t.amount);
      return (label: label, v: v);
    }).toList();
  }

  String periodLabel(String period, String closingMonth) {
    final lbl = monthLabel(closingMonth);
    if (period == 'monthly') return lbl;
    if (period == 'quarterly') return 'the quarter to $lbl';
    return 'the year to $lbl';
  }

  Report? buildReport(String period) {
    final snaps = state.snapshots;
    if (snaps.length < 2) return null;
    final months = PERIODS[period]!.months;
    final closing = snaps.last;
    var opening =
        snapAtOrBefore(snaps, shiftMonth(closing.month, -months)) ??
        snaps.first;
    if (opening.month == closing.month) opening = snaps[snaps.length - 2];
    final prevOpening = snapAtOrBefore(
      snaps,
      shiftMonth(opening.month, -months),
    );
    final change = closing.netWorth - opening.netWorth;
    final pct = opening.netWorth != 0
        ? change / opening.netWorth.abs() * 100
        : 0.0;

    final ao = reconstructAt(snapDate(opening)),
        ac = reconstructAt(snapDate(closing));
    final keys = {...ao.cats.keys, ...ac.cats.keys};
    var movers = keys.map((k) {
      final o = ao.cats[k] ?? 0, c = ac.cats[k] ?? 0;
      return Mover(
        k,
        CATS[k]?.label ?? k,
        o,
        c,
        c - o,
        o != 0 ? (c - o) / o * 100 : (c > 0 ? 100 : 0),
      );
    }).toList();
    movers.sort((a, b) => b.delta.abs().compareTo(a.delta.abs()));
    Mover? topDriver;
    for (final m in movers) {
      if (m.delta > 0) {
        topDriver = m;
        break;
      }
    }
    final biggestMover = movers.isNotEmpty ? movers[0] : null;
    final liqNW = ac.liquid - ac.liab;

    final y1 = snapAtOrBefore(snaps, shiftMonth(closing.month, -12));
    final hasYr = y1 != null && y1.month != closing.month;
    final yrAbs = hasYr ? closing.netWorth - y1.netWorth : 0.0;
    final yrPct = hasYr && y1.netWorth != 0
        ? yrAbs / y1.netWorth.abs() * 100
        : 0.0;

    final milesInWindow = milestoneHits()
        .where(
          (h) =>
              h.month.compareTo(opening.month) > 0 &&
              h.month.compareTo(closing.month) <= 0,
        )
        .toList();
    final crossedLabel = milesInWindow.isNotEmpty
        ? mileLabel(milesInWindow.last.value)
        : null;

    final pLabel = periodLabel(period, closing.month);
    final headline =
        'Net worth ${change > 0 ? 'rose to' : (change < 0 ? 'eased to' : 'held at')} ${fmt(closing.netWorth)}';
    final ld = closing.totalLiabilities - opening.totalLiabilities;
    String driverClause = '';
    if (change > 0 && topDriver != null) {
      driverClause = ', mostly from your ${topDriver.label.toLowerCase()}';
    } else if (change < 0) {
      final drags = movers.where((m) => m.delta < 0).toList()
        ..sort((a, b) => a.delta.compareTo(b.delta));
      if (drags.isNotEmpty) {
        driverClause =
            ', mainly your ${drags.first.label.toLowerCase()} easing back';
      }
    }
    final s1 =
        'In $pLabel, your net worth ${change > 0 ? 'rose' : (change < 0 ? 'dipped' : 'held steady')} ${fmt(change.abs())} (${pctStr(pct)}) to ${fmt(closing.netWorth)}$driverClause.';
    final s2 = ld.abs() < 1
        ? 'Liabilities held steady at ${fmt(closing.totalLiabilities)}.'
        : 'Liabilities ${ld < 0 ? 'fell' : 'rose'} ${fmt(ld.abs())} to ${fmt(closing.totalLiabilities)}.';
    final s3 = 'Your liquid net worth is now ${fmt(liqNW)}.';
    final s4 = hasYr
        ? 'Over the last 12 months you\'re ${yrAbs >= 0 ? 'up' : 'down'} ${fmt(yrAbs.abs())} (${pctStr(yrPct)}).'
        : '';
    final s5 = crossedLabel != null
        ? 'You also crossed $crossedLabel during this period.'
        : '';

    final fromMk = shiftMonth(closing.month, -(months - 1));
    bool inWin(String date) {
      final mk = date.substring(0, 7);
      return mk.compareTo(fromMk) >= 0 && mk.compareTo(closing.month) <= 0;
    }

    bool inPrev(String date) {
      final mk = date.substring(0, 7);
      return mk.compareTo(shiftMonth(fromMk, -months)) >= 0 &&
          mk.compareTo(shiftMonth(closing.month, -months)) <= 0;
    }

    final winTx = state.transactions.where((t) => inWin(t.date)).toList();
    final spend = sumKind(winTx, 'expense'), income = sumKind(winTx, 'income');
    final prevSpend = sumKind(
      state.transactions.where((t) => inPrev(t.date)).toList(),
      'expense',
    );
    final spendTopCat = topCatLabel(spendByCat(winTx));
    final spendPct = prevSpend != 0
        ? (spend - prevSpend) / prevSpend * 100
        : 0.0;
    String s6 = '';
    if (spend > 0) {
      final tl = period == 'monthly' ? 'This month' : 'This period';
      s6 =
          '$tl you spent ${fmt(spend)}${prevSpend != 0 ? ' (${pctStr(spendPct)} vs the period before)' : ''}${spendTopCat != null ? ', mostly on ${spendTopCat.toLowerCase()}' : ''}${income > 0 ? ', against ${fmt(income)} received' : ''}.';
    }
    final lentInWin = loansBy(
      'lent',
    ).where((l) => inWin(l.date)).fold(0.0, (s, l) => s + l.amount);
    final repaidToYou = loansBy('lent').fold(
      0.0,
      (s, l) =>
          s +
          l.repayments
              .where((r) => inWin(r.date))
              .fold(0.0, (a, r) => a + r.amount),
    );
    final owedNow = derivedReceivable(), oweNow = derivedPayable();
    String s7 = '';
    if (lentInWin > 0 || repaidToYou > 0) {
      s7 =
          'You lent ${fmt(lentInWin)} and were repaid ${fmt(repaidToYou)} this period.';
    }
    String s8 = '';
    if (owedNow > 0 || oweNow > 0) {
      s8 = 'You\'re currently owed ${fmt(owedNow)} and owe ${fmt(oweNow)}.';
    }
    final narr = [
      s1,
      s2,
      s3,
      s4,
      s5,
      s6,
      s7,
      s8,
    ].where((s) => s.isNotEmpty).join(' ');

    final obs = <Observation>[];
    if (crossedLabel != null) {
      obs.add(
        Observation(
          'good',
          'You crossed $crossedLabel this period — a quiet milestone worth noting.',
        ),
      );
    }
    if (pct >= 3) {
      obs.add(
        Observation(
          'good',
          'A strong ${period == 'monthly' ? 'month' : 'period'} — net worth grew ${pctStr(pct)}.',
        ),
      );
    }
    if (ld < 0) {
      obs.add(
        Observation(
          'good',
          'Your debt fell ${fmt(ld.abs())} — steady progress on what you owe.',
        ),
      );
    }
    String? topCat;
    double topVal = 0;
    ac.cats.forEach((k, v) {
      if (v > topVal) {
        topVal = v;
        topCat = k;
      }
    });
    if (ac.assets > 0 && topVal / ac.assets >= 0.5) {
      obs.add(
        Observation(
          'calm',
          '${CATS[topCat]?.label ?? topCat} makes up ${(topVal / ac.assets * 100).round()}% of your assets — a concentrated position to be aware of.',
        ),
      );
    }
    if (ac.assets > 0 && (ac.realEstate + ac.gold) / ac.assets >= 0.55) {
      obs.add(
        Observation(
          'note',
          'Most of your wealth is in property and gold — typical in India, but worth noting for liquidity.',
        ),
      );
    }
    final liqShare = closing.netWorth != 0 ? liqNW / closing.netWorth * 100 : 0;
    if (closing.netWorth > 0 && liqShare < 20) {
      obs.add(
        Observation(
          'note',
          'Only about ${liqShare.round()}% of your net worth is easily accessible — fine by design, just good to know.',
        ),
      );
    }
    final observations = obs.take(4).toList();

    final prevNWChange = prevOpening != null
        ? opening.netWorth - prevOpening.netWorth
        : null;
    final comparison = <CmpRow>[
      CmpRow('Net worth', fmt(closing.netWorth), fmt(opening.netWorth)),
      CmpRow(
        'Total assets',
        fmt(closing.totalAssets),
        fmt(opening.totalAssets),
      ),
      CmpRow(
        'Total liabilities',
        fmt(closing.totalLiabilities),
        fmt(opening.totalLiabilities),
      ),
      CmpRow(
        'Net change',
        signFull(change),
        prevNWChange == null ? '—' : signFull(prevNWChange),
      ),
    ];

    return Report(
      period: period,
      pLabel: pLabel,
      opening: opening,
      closing: closing,
      change: change,
      pct: pct.toDouble(),
      liqNW: liqNW,
      topDriverLabel: topDriver?.label,
      biggestMover: biggestMover,
      movers: movers,
      hasYr: hasYr,
      yrAbs: yrAbs,
      yrPct: yrPct,
      crossedLabel: crossedLabel,
      headline: headline,
      narr: narr,
      observations: observations,
      comparison: comparison,
      spend: spend,
      prevSpend: prevSpend,
      income: income,
      spendTopCat: spendTopCat,
      spendPct: spendPct,
      lentInWin: lentInWin,
      repaidToYou: repaidToYou,
      owedNow: owedNow,
      oweNow: oweNow,
      fromMk: fromMk,
    );
  }

  String buildReportText(Report rep) {
    final L = <String>[];
    L.add('NET WORTH REPORT — ${rep.pLabel}');
    L.add('');
    L.add(rep.headline);
    L.add('');
    L.add(rep.narr);
    L.add('');
    L.add('KEY FIGURES');
    L.add('  Opening net worth: ${fmt(rep.opening.netWorth)}');
    L.add('  Closing net worth: ${fmt(rep.closing.netWorth)}');
    L.add('  Change: ${signFull(rep.change)} (${pctStr(rep.pct)})');
    L.add('  Total assets: ${fmt(rep.closing.totalAssets)}');
    L.add('  Total liabilities: ${fmt(rep.closing.totalLiabilities)}');
    L.add('  Liquid net worth: ${fmt(rep.liqNW)}');
    if (rep.biggestMover != null) {
      L.add(
        '  Biggest mover: ${rep.biggestMover!.label} (${signFull(rep.biggestMover!.delta)})',
      );
    }
    L.add('');
    L.add('THIS PERIOD vs PREVIOUS');
    for (final r in rep.comparison) {
      L.add('  ${r.label}: ${r.cur}   |   prev ${r.prev}');
    }
    if (rep.observations.isNotEmpty) {
      L.add('');
      L.add('OBSERVATIONS');
      for (final o in rep.observations) {
        L.add('  • ${o.text}');
      }
    }
    if (rep.spend > 0 || rep.owedNow > 0 || rep.oweNow > 0) {
      L.add('');
      L.add('LEDGER');
      if (rep.spend > 0) {
        L.add(
          '  Spent this period: ${fmt(rep.spend)}${rep.spendTopCat != null ? ' (mostly ${rep.spendTopCat})' : ''}',
        );
      }
      if (rep.income > 0) L.add('  Received this period: ${fmt(rep.income)}');
      if (rep.owedNow > 0) L.add('  Owed to you: ${fmt(rep.owedNow)}');
      if (rep.oweNow > 0) L.add('  You owe: ${fmt(rep.oweNow)}');
    }
    L.add('');
    L.add('Generated locally · figures in INR · manual net-worth tracker');
    return L.join('\n');
  }

  // ---- filtered tx for log ----
  List<Tx> filteredTx(TxFilter f) {
    var list = state.transactions.where((t) {
      if (f.kind != 'all' && t.kind != f.kind) return false;
      if (f.cat != 'all' && t.category != f.cat) return false;
      if (f.person != 'all' && t.counterparty != f.person) return false;
      if (f.from.isNotEmpty && t.date.compareTo(f.from) < 0) return false;
      if (f.to.isNotEmpty && t.date.compareTo(f.to) > 0) return false;
      if (f.q.isNotEmpty) {
        final q = f.q.toLowerCase();
        final hay =
            ('${t.description} ${t.counterparty} ${txCatLabel(t.category)}')
                .toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();
    list.sort((a, b) {
      if (a.date != b.date) return b.date.compareTo(a.date);
      return b.id.compareTo(a.id);
    });
    return list;
  }
}

/// Transaction filter (ui state).
class TxFilter {
  final String kind, cat, person, q, from, to;
  const TxFilter({
    this.kind = 'all',
    this.cat = 'all',
    this.person = 'all',
    this.q = '',
    this.from = '',
    this.to = '',
  });
  TxFilter copyWith({
    String? kind,
    String? cat,
    String? person,
    String? q,
    String? from,
    String? to,
  }) => TxFilter(
    kind: kind ?? this.kind,
    cat: cat ?? this.cat,
    person: person ?? this.person,
    q: q ?? this.q,
    from: from ?? this.from,
    to: to ?? this.to,
  );
  bool get active =>
      q.isNotEmpty ||
      kind != 'all' ||
      cat != 'all' ||
      person != 'all' ||
      from.isNotEmpty ||
      to.isNotEmpty;
}
