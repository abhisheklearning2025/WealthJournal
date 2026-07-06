/* Runnable with zero dependencies:  node --test lib/merge.test.ts
   (Node 22+ strips the type-only import automatically.) */
import { test } from "node:test";
import assert from "node:assert/strict";
import { mergeStates } from "./merge.ts";
import type { AppState, Account } from "@/types";

function acc(id: string, value: number, updatedAt: string): Account {
  return {
    id,
    name: id,
    category: "cash",
    type: "asset",
    currentValue: value,
    currency: "INR",
    lastUpdated: updatedAt,
    updateCadence: "monthly",
    isIlliquid: false,
    excludeFromLiquid: false,
    institution: "",
    notes: "",
    valueHistory: [],
    updatedAt,
  };
}

function state(partial: Partial<AppState>): AppState {
  return {
    accounts: [],
    snapshots: [],
    transactions: [],
    loans: [],
    settings: { reminderDay: 1, theme: "light", compactNumbers: false },
    lastCheckIn: null,
    bannerDismissed: null,
    meta: { created: "2024-01-01" },
    tombstones: {},
    settingsUpdatedAt: "2024-01-01",
    ...partial,
  };
}

const ids = (s: AppState) => s.accounts.map((a) => a.id).sort();

test("null remote returns local unchanged", () => {
  const local = state({ accounts: [acc("a", 10, "2024-05-01T00:00:00Z")] });
  assert.deepEqual(mergeStates(local, null), local);
});

test("union of records edited on different devices — nothing lost", () => {
  const local = state({ accounts: [acc("a", 10, "2024-05-01T00:00:00Z")] });
  const remote = state({ accounts: [acc("b", 20, "2024-05-02T00:00:00Z")] });
  assert.deepEqual(ids(mergeStates(local, remote)), ["a", "b"]);
});

test("newer edit of same record wins (both directions)", () => {
  const older = state({ accounts: [acc("a", 10, "2024-05-01T00:00:00Z")] });
  const newer = state({ accounts: [acc("a", 99, "2024-06-01T00:00:00Z")] });
  assert.equal(mergeStates(older, newer).accounts[0].currentValue, 99);
  assert.equal(mergeStates(newer, older).accounts[0].currentValue, 99);
});

test("a delete is not resurrected by a stale copy on the other device", () => {
  // Device A still has the record; device B deleted it later.
  const withRecord = state({ accounts: [acc("a", 10, "2024-05-01T00:00:00Z")] });
  const deleted = state({ accounts: [], tombstones: { a: "2024-05-10T00:00:00Z" } });
  assert.deepEqual(ids(mergeStates(withRecord, deleted)), []);
  assert.deepEqual(ids(mergeStates(deleted, withRecord)), []);
});

test("a record re-added after an old delete survives (edit newer than tombstone)", () => {
  const readded = state({ accounts: [acc("a", 10, "2024-06-01T00:00:00Z")] });
  const oldDelete = state({ accounts: [], tombstones: { a: "2024-05-01T00:00:00Z" } });
  assert.deepEqual(ids(mergeStates(readded, oldDelete)), ["a"]);
});

test("singleton settings group follows the newer settingsUpdatedAt", () => {
  const a = state({ settings: { reminderDay: 5, theme: "light", compactNumbers: false }, settingsUpdatedAt: "2024-05-01T00:00:00Z" });
  const b = state({ settings: { reminderDay: 20, theme: "dark", compactNumbers: true }, settingsUpdatedAt: "2024-06-01T00:00:00Z" });
  assert.equal(mergeStates(a, b).settings.reminderDay, 20);
  assert.equal(mergeStates(a, b).settings.theme, "dark");
});

test("commutative on record identity — same id set regardless of order", () => {
  const a = state({ accounts: [acc("a", 1, "2024-05-01T00:00:00Z"), acc("b", 2, "2024-05-02T00:00:00Z")] });
  const b = state({ accounts: [acc("b", 9, "2024-06-02T00:00:00Z"), acc("c", 3, "2024-06-03T00:00:00Z")] });
  assert.deepEqual(ids(mergeStates(a, b)), ids(mergeStates(b, a)));
});

test("empty local adopts all remote records (fresh device)", () => {
  const fresh = state({});
  const remote = state({ accounts: [acc("a", 10, "2024-05-01T00:00:00Z"), acc("b", 20, "2024-05-02T00:00:00Z")] });
  assert.deepEqual(ids(mergeStates(fresh, remote)), ["a", "b"]);
});
