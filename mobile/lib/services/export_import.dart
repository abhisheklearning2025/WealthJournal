import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../models/models.dart';
import '../models/cats.dart';
import 'engine.dart';
import 'formatters.dart';

String _csvCell(dynamic v) {
  final s = v == null ? '' : v.toString();
  if (RegExp(r'[",\n]').hasMatch(s)) {
    return '"${s.replaceAll('"', '""')}"';
  }
  return s;
}

Future<void> exportJSON(AppState state) async {
  final text = const JsonEncoder.withIndent('  ').convert(state.toJson());
  final dir = await getTemporaryDirectory();
  final file = File('${dir.path}/networth-backup-${todayISO()}.json');
  await file.writeAsString(text);
  await Share.shareXFiles([XFile(file.path)], subject: 'Net Worth backup');
}

Future<void> exportCSV(AppState state, Engine eng) async {
  final b = StringBuffer();
  b.writeln('ACCOUNTS');
  b.writeln(
    'Name,Category,Type,Current Value,Currency,Institution,Cadence,Illiquid,Exclude From Liquid,Last Updated,Notes',
  );
  for (final a in state.accounts) {
    b.writeln(
      [
        a.name,
        CATS[a.category]?.label ?? a.category,
        a.type,
        a.currentValue,
        a.currency,
        a.institution,
        a.updateCadence,
        a.isIlliquid,
        a.excludeFromLiquid,
        a.lastUpdated,
        a.notes,
      ].map(_csvCell).join(','),
    );
  }
  b.writeln();
  b.writeln('SNAPSHOTS');
  b.writeln(
    'Month,Date,Total Assets,Total Liabilities,Net Worth,Net Worth Ex-Home,Change,Change %,Note',
  );
  for (final s in state.snapshots) {
    b.writeln(
      [
        monthLabel(s.month),
        s.date ?? '',
        s.totalAssets,
        s.totalLiabilities,
        s.netWorth,
        s.netWorthExHome,
        s.change,
        s.changePct.toStringAsFixed(2),
        s.note,
      ].map(_csvCell).join(','),
    );
  }
  b.writeln();
  b.writeln('TRANSACTIONS');
  b.writeln('Date,Kind,Amount,Category,Description,Counterparty,Account,Notes');
  for (final t in state.transactions) {
    b.writeln(
      [
        t.date,
        t.kind,
        t.amount,
        txCatLabel(t.category),
        t.description,
        t.counterparty,
        eng.accName(t.account),
        t.notes,
      ].map(_csvCell).join(','),
    );
  }
  b.writeln();
  b.writeln('LOANS (LENT / BORROWED)');
  b.writeln(
    'Date,Direction,Counterparty,Amount,Reason,Repaid,Outstanding,Status,Settled Date',
  );
  for (final l in state.loans) {
    b.writeln(
      [
        l.date,
        l.direction,
        l.counterparty,
        l.amount,
        l.reason,
        loanRepaidTotal(l),
        loanOutstandingAt(l),
        l.status,
        l.settledDate ?? '',
      ].map(_csvCell).join(','),
    );
  }
  final dir = await getTemporaryDirectory();
  final file = File('${dir.path}/networth-${todayISO()}.csv');
  await file.writeAsString(b.toString());
  await Share.shareXFiles([XFile(file.path)], subject: 'Net Worth CSV');
}

/// Validates the top-level shape of an imported backup: each known
/// collection field, if present, must be a list of maps, and `settings`
/// (if present) must itself be a map. Missing fields are fine — AppState
/// fills sensible defaults — but wrong *types* mean a structurally broken
/// file that would otherwise half-import or throw deep inside fromJson.
bool isValidBackupShape(dynamic data) {
  if (data is! Map) return false;
  for (final key in ['accounts', 'snapshots', 'transactions', 'loans']) {
    final v = data[key];
    if (v == null) continue;
    if (v is! List) return false;
    if (v.any((e) => e is! Map)) return false;
  }
  final settings = data['settings'];
  if (settings != null && settings is! Map) return false;
  return true;
}

/// Returns the parsed AppState (already migrated by caller) or null on failure.
Future<AppState?> pickImportJSON() async {
  final result = await FilePicker.platform.pickFiles(
    type: FileType.custom,
    allowedExtensions: ['json'],
  );
  if (result == null || result.files.single.path == null) return null;
  final file = File(result.files.single.path!);
  final data = jsonDecode(await file.readAsString());
  if (!isValidBackupShape(data)) {
    throw const FormatException('Not a valid backup');
  }
  return AppState.fromJson((data as Map).cast<String, dynamic>());
}
