import 'package:intl/intl.dart';

/// Global formatting settings mirror (JS reads state.settings.compactNumbers).
class Fmt {
  static bool compact = false;
}

final NumberFormat _inr = NumberFormat.currency(
  locale: 'en_IN',
  symbol: '₹',
  decimalDigits: 0,
);
final NumberFormat _trim = NumberFormat('#,##,##0.##', 'en_IN');

/// fmt(v) = inrFmt.format(round(v))  →  ₹4,20,000
String fmt(num v) {
  final r = v.round();
  if (r < 0) return '-${_inr.format(-r)}';
  return _inr.format(r);
}

/// trim(n) = round to 2dp, en-IN grouping, max 2 frac.
String trim(num n) {
  final r = (n * 100).round() / 100;
  return _trim.format(r);
}

/// fmtCompact(v): ≥1e7 Cr, ≥1e5 L, else fmt.
String fmtCompact(num v) {
  final a = v.abs();
  final s = v < 0 ? '−' : '';
  if (a >= 1e7) return '$s₹${trim(a / 1e7)} Cr';
  if (a >= 1e5) return '$s₹${trim(a / 1e5)} L';
  return fmt(v);
}

String money(num v) => Fmt.compact ? fmtCompact(v) : fmt(v);

String signMoney(num v) {
  final s = v > 0 ? '+' : (v < 0 ? '−' : '');
  return '$s${money(v.abs())}';
}

String signFull(num v) {
  final s = v > 0 ? '+' : (v < 0 ? '−' : '');
  return '$s${fmt(v.abs())}';
}

String pctStr(num p) {
  if (!p.isFinite) p = 0;
  return '${p >= 0 ? '+' : '−'}${p.abs().toStringAsFixed(1)}%';
}

/// "pos" / "neg" / "".
String dcls(num v) => v > 0 ? 'pos' : (v < 0 ? 'neg' : '');

DateTime _parseIso(String iso) {
  // iso may be YYYY-MM-DD or full ISO
  final datePart = iso.length >= 10 ? iso.substring(0, 10) : iso;
  final p = datePart.split('-');
  return DateTime(int.parse(p[0]), int.parse(p[1]), int.parse(p[2]));
}

/// Normalizes a plain-date or full-ISO-timestamp string to `YYYY-MM-DD`.
String normalizeDate(String iso) =>
    iso.length >= 10 ? iso.substring(0, 10) : iso;

String relDate(String? iso) {
  if (iso == null || iso.isEmpty) return 'never';
  final d = _parseIso(iso);
  final now = DateTime.now();
  final days =
      (DateTime(
                now.year,
                now.month,
                now.day,
              ).difference(DateTime(d.year, d.month, d.day)).inMilliseconds ~/
              86400000)
          .toInt();
  final realDays = now.difference(d).inMilliseconds ~/ 86400000;
  final dd = realDays < days ? realDays : days;
  if (dd <= 0) return 'today';
  if (dd == 1) return 'yesterday';
  if (dd < 30) return '$dd days ago';
  final m = dd ~/ 30;
  if (m == 1) return 'a month ago';
  if (m < 12) return '$m months ago';
  final y = dd ~/ 365;
  return y <= 1 ? 'a year ago' : '$y years ago';
}

final DateFormat _monthFmt = DateFormat('MMM y', 'en_IN');
final DateFormat _dayFmt = DateFormat('d MMM', 'en_IN');

String monthLabel(String key) {
  final p = key.split('-');
  final d = DateTime(int.parse(p[0]), int.parse(p[1]), 1);
  return _monthFmt.format(d);
}

String fmtDate(String iso) {
  final p = iso.split('-');
  final d = DateTime(int.parse(p[0]), int.parse(p[1]), int.parse(p[2]));
  return _dayFmt.format(d);
}

String ordinal(int d) {
  if (d > 3 && d < 21) return 'th';
  switch (d % 10) {
    case 1:
      return 'st';
    case 2:
      return 'nd';
    case 3:
      return 'rd';
    default:
      return 'th';
  }
}

double parseNum(dynamic str) {
  if (str is num) return str.toDouble();
  final cleaned = str.toString().replaceAll(RegExp(r'[^0-9.\-]'), '');
  return double.tryParse(cleaned) ?? 0;
}
