import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/models.dart';
import '../models/cats.dart';
import '../services/engine.dart';
import '../services/storage.dart';
import '../services/formatters.dart';
import '../services/seed.dart';

/// Overridden in main() with the concrete StorageService.
final storageProvider = Provider<StorageService>((ref) {
  throw UnimplementedError();
});

/// Overridden in main() with the loaded initial AppState.
final initialStateProvider = Provider<AppState>((ref) {
  throw UnimplementedError();
});

final appControllerProvider = StateNotifierProvider<AppController, int>((ref) {
  return AppController(
    ref.watch(storageProvider),
    ref.watch(initialStateProvider),
  );
});

/// Holds the mutable AppState; bumps an int revision to notify listeners.
class AppController extends StateNotifier<int> {
  final StorageService storage;
  AppState appState;
  AppController(this.storage, this.appState) : super(0) {
    Fmt.compact = appState.settings.compactNumbers;
  }

  Engine get engine => Engine(appState);

  /// Fired after every successful local persist. The sync layer registers
  /// here to push changes to the cloud when signed in + sync is enabled.
  /// Kept as a callback so the controller has no dependency on the sync layer.
  void Function()? onLocalChange;

  void _save() {
    storage.write(appState);
    state = state + 1;
    onLocalChange?.call();
  }

  /// Record a deletion so it propagates on the next sync instead of being
  /// resurrected from another device's copy.
  void _tombstone(String id) {
    appState.tombstones[id] = nowISO();
  }

  /// Opt-in: replace the (empty) state with rich sample data so the user can
  /// explore a filled dashboard. Offered in onboarding and Settings.
  void loadSample() {
    appState = migrate(seed());
    Fmt.compact = appState.settings.compactNumbers;
    _save();
  }

  /// First-run setup: adopt the accounts the user entered during onboarding and
  /// stamp their opening net worth as the first monthly snapshot, so the trend
  /// line has a starting point and the dashboard opens populated (not empty).
  /// [categories] preserves the order the accounts should appear in; [values]
  /// maps a category key to its entered balance.
  void completeSetup(List<String> categories, Map<String, double> values) {
    final today = todayISO();
    final stamp = nowISO();
    for (final key in categories) {
      final cat = CATS[key];
      if (cat == null) continue;
      final v = values[key] ?? 0;
      appState.accounts.add(
        Account(
          id: uid(),
          name: cat.label,
          category: key,
          type: cat.type,
          currentValue: v,
          lastUpdated: today,
          updateCadence: cat.cadence,
          isIlliquid: cat.illiquid,
          excludeFromLiquid: cat.illiquid,
          institution: '',
          notes: '',
          valueHistory: [ValuePoint(today, v)],
          updatedAt: stamp,
        ),
      );
    }
    final t = engine.totals(appState.accounts);
    final mk = monthKeyOf();
    final snap = Snapshot(
      month: mk,
      date: today,
      totalAssets: t.totalAssets,
      totalLiabilities: t.totalLiabilities,
      netWorth: t.netWorth,
      netWorthExHome: t.netWorthExHome,
      change: 0.0,
      changePct: 0.0,
      note: 'Opening balance',
      updatedAt: stamp,
    );
    final exIdx = appState.snapshots.indexWhere((s) => s.month == mk);
    if (exIdx >= 0) {
      appState.snapshots[exIdx] = snap;
    } else {
      appState.snapshots.add(snap);
    }
    appState.snapshots.sort((a, b) => a.month.compareTo(b.month));
    appState.lastCheckIn = today;
    _save();
  }

  // ---- settings ----
  void setTheme(String t) {
    appState.settings.theme = t;
    appState.settingsUpdatedAt = nowISO();
    _save();
  }

  void toggleTheme() {
    appState.settings.theme = appState.settings.theme == 'dark'
        ? 'light'
        : 'dark';
    appState.settingsUpdatedAt = nowISO();
    _save();
  }

  void setCompact(bool v) {
    appState.settings.compactNumbers = v;
    Fmt.compact = v;
    appState.settingsUpdatedAt = nowISO();
    _save();
  }

  void setReminderDay(int d) {
    appState.settings.reminderDay = d;
    appState.settingsUpdatedAt = nowISO();
    _save();
  }

  void dismissBanner() {
    appState.bannerDismissed = monthKeyOf();
    appState.settingsUpdatedAt = nowISO();
    _save();
  }

  // ---- accounts ----
  void addAccount({
    required String name,
    required String type,
    required String category,
    required double value,
    required String institution,
    required String notes,
    required String cadence,
    required bool illiquid,
    required bool excludeFromLiquid,
  }) {
    appState.accounts.add(
      Account(
        id: uid(),
        name: name,
        category: category,
        type: type,
        currentValue: value,
        lastUpdated: todayISO(),
        updateCadence: cadence,
        isIlliquid: illiquid,
        excludeFromLiquid: excludeFromLiquid,
        institution: institution,
        notes: notes,
        valueHistory: [ValuePoint(todayISO(), value)],
        updatedAt: nowISO(),
      ),
    );
    _save();
  }

  void updateAccount(
    String id, {
    required String name,
    required String type,
    required String category,
    required double value,
    required String institution,
    required String notes,
    required String cadence,
    required bool illiquid,
    required bool excludeFromLiquid,
  }) {
    final a = engine.findAcc(id);
    if (a == null) return;
    if (a.currentValue != value) {
      a.valueHistory.add(ValuePoint(todayISO(), value));
      a.lastUpdated = todayISO();
    }
    a.name = name;
    a.type = type;
    a.category = category;
    a.currentValue = value;
    a.institution = institution;
    a.notes = notes;
    a.updateCadence = cadence;
    a.isIlliquid = illiquid;
    a.excludeFromLiquid = excludeFromLiquid;
    a.updatedAt = nowISO();
    _save();
  }

  void deleteAccount(String id) {
    _tombstone(id);
    appState.accounts.removeWhere((x) => x.id == id);
    _save();
  }

  void markUpdated(String id) {
    final a = engine.findAcc(id);
    if (a == null) return;
    a.lastUpdated = todayISO();
    a.updatedAt = nowISO();
    _save();
  }

  /// Returns true if a change was committed.
  bool commitInlineValue(String id, String raw) {
    final a = engine.findAcc(id);
    if (a == null) return false;
    final nv = parseNum(raw);
    if (nv != a.currentValue) {
      a.currentValue = nv;
      a.lastUpdated = todayISO();
      a.updatedAt = nowISO();
      a.valueHistory.add(ValuePoint(todayISO(), nv));
      _save();
      return true;
    }
    return false;
  }

  // ---- check-in ----
  void saveCheckin(Map<String, String> values, String note) {
    final today = todayISO();
    final stamp = nowISO();
    for (final a in appState.accounts) {
      final nv = parseNum(values[a.id] ?? a.currentValue);
      if (nv != a.currentValue) {
        a.valueHistory.add(ValuePoint(today, nv));
        a.updatedAt = stamp;
      }
      a.currentValue = nv;
      a.lastUpdated = today;
    }
    final t = engine.totals(appState.accounts);
    final mk = monthKeyOf();
    final priorSnaps = appState.snapshots.where((s) => s.month != mk).toList();
    final prev = priorSnaps.isNotEmpty ? priorSnaps.last : null;
    final change = prev != null ? t.netWorth - prev.netWorth : 0.0;
    final changePct = prev != null && prev.netWorth != 0
        ? change / prev.netWorth.abs() * 100
        : 0.0;
    final snap = Snapshot(
      month: mk,
      date: today,
      totalAssets: t.totalAssets,
      totalLiabilities: t.totalLiabilities,
      netWorth: t.netWorth,
      netWorthExHome: t.netWorthExHome,
      change: change,
      changePct: changePct,
      note: note.trim(),
      updatedAt: stamp,
    );
    final exIdx = appState.snapshots.indexWhere((s) => s.month == mk);
    if (exIdx >= 0) {
      appState.snapshots[exIdx] = snap;
    } else {
      appState.snapshots.add(snap);
    }
    appState.snapshots.sort((a, b) => a.month.compareTo(b.month));
    appState.lastCheckIn = today;
    appState.settingsUpdatedAt = stamp;
    _save();
  }

  // ---- transactions ----
  void addTx({
    required String date,
    required String kind,
    required double amount,
    required String category,
    required String description,
    required String counterparty,
    required String account,
    required String notes,
  }) {
    appState.transactions.add(
      Tx(
        id: uid(),
        date: date,
        kind: kind,
        amount: amount,
        category: category,
        description: description,
        counterparty: counterparty,
        account: account,
        notes: notes,
        updatedAt: nowISO(),
      ),
    );
    _save();
  }

  void updateTx(
    String id, {
    required String date,
    required String kind,
    required double amount,
    required String category,
    required String description,
    required String counterparty,
    required String account,
    required String notes,
  }) {
    final i = appState.transactions.indexWhere((t) => t.id == id);
    if (i < 0) return;
    appState.transactions[i] = Tx(
      id: id,
      date: date,
      kind: kind,
      amount: amount,
      category: category,
      description: description,
      counterparty: counterparty,
      account: account,
      notes: notes,
      updatedAt: nowISO(),
    );
    _save();
  }

  void deleteTx(String id) {
    _tombstone(id);
    appState.transactions.removeWhere((t) => t.id == id);
    _save();
  }

  // ---- loans ----
  void addLoan({
    required String direction,
    required String counterparty,
    required double amount,
    required String reason,
    required String date,
    required String notes,
  }) {
    appState.loans.add(
      recomputeLoan(
        Loan(
          id: uid(),
          date: date,
          direction: direction,
          counterparty: counterparty,
          amount: amount,
          reason: reason,
          repayments: [],
          notes: notes,
          updatedAt: nowISO(),
        ),
      ),
    );
    _save();
  }

  /// Returns true if the loan became fully settled.
  bool addRepayment(String loanId, double amount, String date, String note) {
    final loan = engine.findLoan(loanId);
    if (loan == null) return false;
    final out = loanOutstandingAt(loan);
    var amt = amount;
    if (amt > out) amt = out;
    loan.repayments.add(Repayment(date, amt, note));
    loan.updatedAt = nowISO();
    recomputeLoan(loan);
    _save();
    return loan.outstandingBalance <= 0;
  }

  void settleLoan(String id) {
    final l = engine.findLoan(id);
    if (l == null) return;
    final out = loanOutstandingAt(l);
    if (out <= 0) return;
    l.repayments.add(Repayment(todayISO(), out, 'Settled'));
    l.updatedAt = nowISO();
    recomputeLoan(l);
    _save();
  }

  // ---- data ----
  void replaceState(AppState s) {
    appState = migrate(s);
    Fmt.compact = appState.settings.compactNumbers;
    _save();
  }

  void clearAll() {
    storage.wipe();
    appState = AppState(
      accounts: [],
      snapshots: [],
      transactions: [],
      loans: [],
      settings: Settings(
        reminderDay: 1,
        theme: appState.settings.theme,
        compactNumbers: false,
      ),
      lastCheckIn: null,
      bannerDismissed: null,
      meta: {'created': todayISO()},
    );
    Fmt.compact = false;
    _save();
  }
}

/// Set (once) in main() when boot found an unparseable saved blob; the
/// shell shows a toast and clears it so it only fires once.
final corruptionDetectedProvider = StateProvider<bool>((ref) => false);

/// In-progress check-in edits, lifted to app-level state so they survive
/// navigating to another tab and back (spec keeps `checkinDraft` here too).
class CheckinDraft {
  final Map<String, double> values;
  final String note;
  const CheckinDraft({this.values = const {}, this.note = ''});
  CheckinDraft copyWith({Map<String, double>? values, String? note}) =>
      CheckinDraft(values: values ?? this.values, note: note ?? this.note);
}

final checkinDraftProvider = StateProvider<CheckinDraft>(
  (ref) => const CheckinDraft(),
);

// ---- UI (in-memory) state ----
final viewProvider = StateProvider<String>((ref) => 'dashboard');
final trendModeProvider = StateProvider<String>((ref) => 'with');
final trendsPeriodProvider = StateProvider<String>((ref) => 'monthly');
final txSubProvider = StateProvider<String>((ref) => 'log');
final txFilterProvider = StateProvider<TxFilter>((ref) => const TxFilter());

/// Convenience: watch revision + expose engine/state.
extension RefEngine on WidgetRef {
  AppController get ctl => read(appControllerProvider.notifier);
}
