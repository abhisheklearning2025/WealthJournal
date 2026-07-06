import '../models/models.dart';

/* ────────────────────────────────────────────────────────────────────────
   Per-record sync merge (mirror of web/lib/merge.ts).

   The old sync pushed/pulled the WHOLE document with last-write-wins, so two
   devices editing different things would clobber each other. This merges at the
   record level instead:

   - Each record carries an `updatedAt` ISO timestamp; the newer side of a given
     id/month wins.
   - Deletions are tracked as tombstones (id -> deletedAt); a tombstone at least
     as new as the record suppresses it, so a delete isn't resurrected.
   - The singleton group (settings / lastCheckIn / bannerDismissed) merges as one
     unit by `settingsUpdatedAt`.

   Pure and deterministic: mergeStates(a, b) and mergeStates(b, a) yield the same
   record set, which is what makes it safe to run from either device.
   ──────────────────────────────────────────────────────────────────────── */

String _ts(String? v) => v ?? '';

List<T> _mergeById<T>(
  List<T> local,
  List<T> remote,
  String Function(T) id,
  String? Function(T) upd,
  Map<String, String> tombstones,
) {
  final byId = <String, T>{};
  for (final rec in [...local, ...remote]) {
    final existing = byId[id(rec)];
    if (existing == null || _ts(upd(rec)).compareTo(_ts(upd(existing))) >= 0) {
      byId[id(rec)] = rec;
    }
  }
  final out = <T>[];
  byId.forEach((key, rec) {
    final deletedAt = tombstones[id(rec)];
    if (deletedAt != null && _ts(deletedAt).compareTo(_ts(upd(rec))) >= 0) {
      return; // delete wins
    }
    out.add(rec);
  });
  return out;
}

List<Snapshot> _mergeSnapshots(List<Snapshot> local, List<Snapshot> remote) {
  final byMonth = <String, Snapshot>{};
  for (final s in [...local, ...remote]) {
    final existing = byMonth[s.month];
    if (existing == null ||
        _ts(s.updatedAt).compareTo(_ts(existing.updatedAt)) >= 0) {
      byMonth[s.month] = s;
    }
  }
  return byMonth.values.toList()..sort((a, b) => a.month.compareTo(b.month));
}

Map<String, String> _mergeTombstones(
  Map<String, String> a,
  Map<String, String> b,
) {
  final out = <String, String>{...a};
  b.forEach((id, t) {
    final cur = out[id];
    if (cur == null || t.compareTo(cur) > 0) out[id] = t;
  });
  return out;
}

/// Merge a local state with a remote copy (null = nothing in the cloud yet).
AppState mergeStates(AppState local, AppState? remote) {
  if (remote == null) return local;

  final tombstones = _mergeTombstones(local.tombstones, remote.tombstones);
  final localSU = _ts(local.settingsUpdatedAt);
  final remoteSU = _ts(remote.settingsUpdatedAt);
  final remoteNewer = remoteSU.compareTo(localSU) > 0;
  final singleton = remoteNewer ? remote : local;

  final createdL = local.meta['created'] as String?;
  final createdR = remote.meta['created'] as String?;
  final createds = [createdL, createdR]
      .whereType<String>()
      .where((s) => s.isNotEmpty)
      .toList()
    ..sort();
  final created = createds.isNotEmpty ? createds.first : (createdL ?? '');
  final seeded = local.meta['seeded'] == true || remote.meta['seeded'] == true;

  return AppState(
    accounts: _mergeById(
      local.accounts,
      remote.accounts,
      (a) => a.id,
      (a) => a.updatedAt,
      tombstones,
    ),
    transactions: _mergeById(
      local.transactions,
      remote.transactions,
      (t) => t.id,
      (t) => t.updatedAt,
      tombstones,
    ),
    loans: _mergeById(
      local.loans,
      remote.loans,
      (l) => l.id,
      (l) => l.updatedAt,
      tombstones,
    ),
    snapshots: _mergeSnapshots(local.snapshots, remote.snapshots),
    settings: singleton.settings,
    lastCheckIn: singleton.lastCheckIn,
    bannerDismissed: singleton.bannerDismissed,
    meta: {'created': created, 'seeded': seeded},
    tombstones: tombstones,
    settingsUpdatedAt: remoteNewer
        ? remote.settingsUpdatedAt
        : local.settingsUpdatedAt,
  );
}
