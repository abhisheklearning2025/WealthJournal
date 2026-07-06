import type { AppState, Snapshot } from "@/types";

/* ────────────────────────────────────────────────────────────────────────
   Per-record sync merge.

   The old sync pushed/pulled the WHOLE document with last-write-wins, so two
   devices editing different things would clobber each other. This merges at the
   record level instead:

   - Each record (account / transaction / loan / snapshot) carries an `updatedAt`
     ISO timestamp; the newer side of a given id/month wins.
   - Deletions are tracked as tombstones (id -> deletedAt). A tombstone that is
     at least as new as the record suppresses it, so a delete on one device isn't
     resurrected by a stale copy on another.
   - The singleton group (settings / lastCheckIn / bannerDismissed) is merged as
     one unit by `settingsUpdatedAt`.

   Pure and deterministic: mergeStates(a, b) and mergeStates(b, a) yield the same
   record set, which is what makes it safe to run from either device.
   ──────────────────────────────────────────────────────────────────────── */

const ts = (v?: string): string => v || "";

function mergeById<T extends { id: string; updatedAt?: string }>(
  local: T[],
  remote: T[],
  tombstones: Record<string, string>,
): T[] {
  const byId = new Map<string, T>();
  for (const rec of [...local, ...remote]) {
    const existing = byId.get(rec.id);
    if (!existing || ts(rec.updatedAt) >= ts(existing.updatedAt)) byId.set(rec.id, rec);
  }
  const out: T[] = [];
  for (const rec of byId.values()) {
    const deletedAt = tombstones[rec.id];
    if (deletedAt && ts(deletedAt) >= ts(rec.updatedAt)) continue; // delete wins
    out.push(rec);
  }
  return out;
}

function mergeSnapshots(local: Snapshot[], remote: Snapshot[]): Snapshot[] {
  const byMonth = new Map<string, Snapshot>();
  for (const s of [...local, ...remote]) {
    const existing = byMonth.get(s.month);
    if (!existing || ts(s.updatedAt) >= ts(existing.updatedAt)) byMonth.set(s.month, s);
  }
  return [...byMonth.values()].sort((a, b) => (a.month < b.month ? -1 : 1));
}

function mergeTombstones(
  a: Record<string, string> = {},
  b: Record<string, string> = {},
): Record<string, string> {
  const out: Record<string, string> = { ...a };
  for (const [id, t] of Object.entries(b)) {
    if (!out[id] || ts(t) > ts(out[id])) out[id] = t;
  }
  return out;
}

/** Merge a local state with a remote copy (null = nothing in the cloud yet). */
export function mergeStates(local: AppState, remote: AppState | null): AppState {
  if (!remote) return local;

  const tombstones = mergeTombstones(local.tombstones, remote.tombstones);
  const localSU = ts(local.settingsUpdatedAt);
  const remoteSU = ts(remote.settingsUpdatedAt);
  const singleton = remoteSU > localSU ? remote : local;

  const createdCandidates = [local.meta?.created, remote.meta?.created].filter(Boolean).sort();
  const created = createdCandidates[0] || local.meta?.created || "";

  return {
    accounts: mergeById(local.accounts, remote.accounts, tombstones),
    transactions: mergeById(local.transactions || [], remote.transactions || [], tombstones),
    loans: mergeById(local.loans || [], remote.loans || [], tombstones),
    snapshots: mergeSnapshots(local.snapshots || [], remote.snapshots || []),
    settings: singleton.settings,
    lastCheckIn: singleton.lastCheckIn,
    bannerDismissed: singleton.bannerDismissed,
    meta: { created, seeded: !!(local.meta?.seeded || remote.meta?.seeded) },
    tombstones,
    settingsUpdatedAt: (remoteSU > localSU ? remoteSU : localSU) || undefined,
  };
}
