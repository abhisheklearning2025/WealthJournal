import { recomputeLoan } from "./compute";
import { uid, todayISO } from "./format";
import type { AppState } from "@/types";

/* eslint-disable @typescript-eslint/no-explicit-any */
function isAccountShape(a: any): boolean {
  return (
    !!a &&
    typeof a === "object" &&
    typeof a.id === "string" &&
    typeof a.name === "string" &&
    typeof a.category === "string" &&
    (a.type === "asset" || a.type === "liability") &&
    typeof a.currentValue === "number"
  );
}
function isSnapshotShape(s: any): boolean {
  return !!s && typeof s === "object" && typeof s.month === "string" && typeof s.netWorth === "number";
}
function isTxShape(t: any): boolean {
  return (
    !!t &&
    typeof t === "object" &&
    typeof t.id === "string" &&
    typeof t.date === "string" &&
    (t.kind === "expense" || t.kind === "income") &&
    typeof t.amount === "number"
  );
}
function isLoanShape(l: any): boolean {
  return (
    !!l &&
    typeof l === "object" &&
    typeof l.id === "string" &&
    typeof l.date === "string" &&
    (l.direction === "lent" || l.direction === "borrowed") &&
    typeof l.amount === "number"
  );
}

/** Loose structural validation of a persisted/imported blob against the spec's data model
 *  (§2 of SPEC.md). Used to guard against corrupt localStorage and bad import files. */
export function isValidState(s: any): s is AppState {
  if (!s || typeof s !== "object") return false;
  if (!Array.isArray(s.accounts) || !s.accounts.every(isAccountShape)) return false;
  if (!Array.isArray(s.snapshots) || !s.snapshots.every(isSnapshotShape)) return false;
  if (s.transactions != null && (!Array.isArray(s.transactions) || !s.transactions.every(isTxShape))) return false;
  if (s.loans != null && (!Array.isArray(s.loans) || !s.loans.every(isLoanShape))) return false;
  if (s.settings != null && typeof s.settings !== "object") return false;
  return true;
}

export function migrate(s: AppState): AppState {
  if (!Array.isArray(s.accounts)) s.accounts = [];
  if (!Array.isArray(s.snapshots)) s.snapshots = [];
  if (!Array.isArray(s.transactions)) s.transactions = [];
  if (!Array.isArray(s.loans)) s.loans = [];
  s.loans.forEach((l) => {
    if (!Array.isArray(l.repayments)) l.repayments = [];
    recomputeLoan(l);
  });
  s.snapshots.sort((a, b) => (a.month < b.month ? -1 : 1));
  for (let i = 0; i < s.snapshots.length; i++) {
    const cur = s.snapshots[i],
      prev = s.snapshots[i - 1];
    cur.change = prev ? cur.netWorth - prev.netWorth : 0;
    cur.changePct = prev && prev.netWorth ? (cur.change / Math.abs(prev.netWorth)) * 100 : 0;
  }
  // Backfill per-record sync metadata for data created before sync existed.
  // Date-only fallbacks sort before any full-ISO edit on the same day, so a
  // real edit always wins a merge over a migrated default.
  const created = s.meta?.created || "1970-01-01";
  s.accounts.forEach((a) => (a.updatedAt ||= a.lastUpdated || created));
  s.transactions.forEach((t) => (t.updatedAt ||= t.date || created));
  s.loans.forEach((l) => (l.updatedAt ||= l.date || created));
  s.snapshots.forEach((sn) => (sn.updatedAt ||= sn.date || sn.month + "-01"));
  if (!s.tombstones || typeof s.tombstones !== "object") s.tombstones = {};
  s.settingsUpdatedAt ||= created;
  return s;
}

export function normalizeImport(data: any): AppState {
  data.accounts = (Array.isArray(data.accounts) ? data.accounts : []).map((a: any) =>
    Object.assign({ id: uid(), currency: "INR", valueHistory: [], updateCadence: "monthly", isIlliquid: false, excludeFromLiquid: false, institution: "", notes: "" }, a)
  );
  data.snapshots = Array.isArray(data.snapshots) ? data.snapshots : [];
  data.transactions = Array.isArray(data.transactions) ? data.transactions : [];
  data.loans = Array.isArray(data.loans) ? data.loans : [];
  data.settings = Object.assign({ reminderDay: 1, theme: "light", compactNumbers: false }, data.settings || {});
  if (!data.meta) data.meta = { created: todayISO() };
  return data as AppState;
}
