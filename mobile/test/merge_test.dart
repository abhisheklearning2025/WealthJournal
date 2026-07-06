import 'package:flutter_test/flutter_test.dart';
import 'package:wealthjournal/models/models.dart';
import 'package:wealthjournal/services/merge.dart';

Account _acc(String id, double value, String updatedAt) => Account(
  id: id,
  name: id,
  category: 'cash',
  type: 'asset',
  currentValue: value,
  lastUpdated: updatedAt,
  updateCadence: 'monthly',
  valueHistory: [],
  updatedAt: updatedAt,
);

AppState _state({
  List<Account>? accounts,
  Map<String, String>? tombstones,
  Settings? settings,
  String? settingsUpdatedAt,
}) => AppState(
  accounts: accounts ?? [],
  snapshots: [],
  transactions: [],
  loans: [],
  settings: settings ?? Settings(reminderDay: 1, theme: 'light'),
  meta: {'created': '2024-01-01'},
  tombstones: tombstones ?? {},
  settingsUpdatedAt: settingsUpdatedAt ?? '2024-01-01',
);

List<String> _ids(AppState s) => s.accounts.map((a) => a.id).toList()..sort();

void main() {
  test('null remote returns local unchanged', () {
    final local = _state(accounts: [_acc('a', 10, '2024-05-01T00:00:00Z')]);
    expect(identical(mergeStates(local, null), local), isTrue);
  });

  test('union of records edited on different devices — nothing lost', () {
    final local = _state(accounts: [_acc('a', 10, '2024-05-01T00:00:00Z')]);
    final remote = _state(accounts: [_acc('b', 20, '2024-05-02T00:00:00Z')]);
    expect(_ids(mergeStates(local, remote)), ['a', 'b']);
  });

  test('newer edit of same record wins (both directions)', () {
    final older = _state(accounts: [_acc('a', 10, '2024-05-01T00:00:00Z')]);
    final newer = _state(accounts: [_acc('a', 99, '2024-06-01T00:00:00Z')]);
    expect(mergeStates(older, newer).accounts.first.currentValue, 99);
    expect(mergeStates(newer, older).accounts.first.currentValue, 99);
  });

  test('a delete is not resurrected by a stale copy on the other device', () {
    final withRecord = _state(accounts: [_acc('a', 10, '2024-05-01T00:00:00Z')]);
    final deleted = _state(tombstones: {'a': '2024-05-10T00:00:00Z'});
    expect(_ids(mergeStates(withRecord, deleted)), isEmpty);
    expect(_ids(mergeStates(deleted, withRecord)), isEmpty);
  });

  test('a record re-added after an old delete survives', () {
    final readded = _state(accounts: [_acc('a', 10, '2024-06-01T00:00:00Z')]);
    final oldDelete = _state(tombstones: {'a': '2024-05-01T00:00:00Z'});
    expect(_ids(mergeStates(readded, oldDelete)), ['a']);
  });

  test('singleton settings group follows the newer settingsUpdatedAt', () {
    final a = _state(
      settings: Settings(reminderDay: 5, theme: 'light'),
      settingsUpdatedAt: '2024-05-01T00:00:00Z',
    );
    final b = _state(
      settings: Settings(reminderDay: 20, theme: 'dark'),
      settingsUpdatedAt: '2024-06-01T00:00:00Z',
    );
    expect(mergeStates(a, b).settings.reminderDay, 20);
    expect(mergeStates(a, b).settings.theme, 'dark');
  });

  test('commutative on record identity — same id set regardless of order', () {
    final a = _state(
      accounts: [
        _acc('a', 1, '2024-05-01T00:00:00Z'),
        _acc('b', 2, '2024-05-02T00:00:00Z'),
      ],
    );
    final b = _state(
      accounts: [
        _acc('b', 9, '2024-06-02T00:00:00Z'),
        _acc('c', 3, '2024-06-03T00:00:00Z'),
      ],
    );
    expect(_ids(mergeStates(a, b)), _ids(mergeStates(b, a)));
  });

  test('empty local adopts all remote records (fresh device)', () {
    final fresh = _state();
    final remote = _state(
      accounts: [
        _acc('a', 10, '2024-05-01T00:00:00Z'),
        _acc('b', 20, '2024-05-02T00:00:00Z'),
      ],
    );
    expect(_ids(mergeStates(fresh, remote)), ['a', 'b']);
  });
}
