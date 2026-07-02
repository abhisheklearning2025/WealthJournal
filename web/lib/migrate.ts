import { recomputeLoan } from "./compute";
import { uid, todayISO } from "./format";
import type { AppState } from "@/types";

export function migrate(s: AppState): AppState {
  if (!s || !Array.isArray(s.snapshots)) return s;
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
  return s;
}

/* eslint-disable @typescript-eslint/no-explicit-any */
export function normalizeImport(data: any): AppState {
  data.accounts = data.accounts.map((a: any) =>
    Object.assign({ id: uid(), currency: "INR", valueHistory: [], updateCadence: "monthly", isIlliquid: false, excludeFromLiquid: false, institution: "", notes: "" }, a)
  );
  data.snapshots = Array.isArray(data.snapshots) ? data.snapshots : [];
  data.transactions = Array.isArray(data.transactions) ? data.transactions : [];
  data.loans = Array.isArray(data.loans) ? data.loans : [];
  data.settings = Object.assign({ reminderDay: 1, theme: "light", compactNumbers: false }, data.settings || {});
  if (!data.meta) data.meta = { created: todayISO() };
  return data as AppState;
}
