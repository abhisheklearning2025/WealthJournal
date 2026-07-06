import { create } from "zustand";
import { RT } from "./rt";
import { seed } from "./seed";
import { emptyState } from "./empty";
import { migrate, normalizeImport, isValidState } from "./migrate";
import { recomputeLoan, totals, loanOutstandingAt, findAcc, findLoan } from "./compute";
import { todayISO, monthKey, parseNum, nowISO } from "./format";
import type { AppState, Account, Tx, Loan, Repayment } from "@/types";

const KEY = "networth.v1";
const CORRUPT_KEY = "networth.v1.corrupt";

function readRaw(): string | null {
  try {
    return localStorage.getItem(KEY);
  } catch {
    return null;
  }
}
function writeRaw(key: string, text: string) {
  try {
    localStorage.setItem(key, text);
  } catch (e) {
    console.warn("persist failed", e);
  }
}
function write(state: AppState): boolean {
  try {
    localStorage.setItem(KEY, JSON.stringify(state));
    return true;
  } catch (e) {
    console.warn("persist failed", e);
    return false;
  }
}

/* Optional hook fired after every successful local persist. The session/sync
   layer registers here to push changes to the cloud when the user has signed
   in and enabled sync. Kept as a registration (not a static import) so the
   data store has zero dependency on the sync layer. */
let onLocalChange: (() => void) | null = null;
export function registerLocalChangeHook(fn: () => void) {
  onLocalChange = fn;
}

interface Store {
  state: AppState;
  hydrated: boolean;
  rev: number;
  corrupted: boolean;
  saveError: boolean;
  hydrate: () => void;
  save: () => void;
  replace: (s: AppState) => void;
  wipeAll: () => void;
  loadSample: () => void;
  completeSetup: (accounts: Account[]) => void;
  addAccount: (a: Account) => void;
  updateAccount: (id: string, patch: Partial<Account>, newValue?: number | null) => void;
  deleteAccount: (id: string) => void;
  commitInlineValue: (id: string, value: number) => void;
  markUpdated: (id: string) => void;
  addTx: (t: Tx) => void;
  updateTx: (id: string, patch: Partial<Tx>) => void;
  deleteTx: (id: string) => void;
  addLoan: (l: Loan) => void;
  addRepayment: (loanId: string, r: Repayment) => void;
  settleLoanFull: (loanId: string) => void;
  saveCheckinSnapshot: (values: Record<string, string | number>, note: string) => void;
  setSetting: (key: "reminderDay" | "compactNumbers" | "theme", value: number | boolean | string) => void;
  dismissBanner: () => void;
}

export const useStore = create<Store>((set, get) => {
  const persist = () => {
    const ok = write(RT.state);
    set({ state: RT.state, rev: get().rev + 1, saveError: !ok });
    if (ok && onLocalChange) onLocalChange();
  };
  // Record a deletion so it propagates on the next sync instead of being
  // resurrected from another device's copy.
  const tombstone = (id: string) => {
    RT.state.tombstones = RT.state.tombstones || {};
    RT.state.tombstones[id] = nowISO();
  };
  return {
    state: RT.state,
    hydrated: false,
    rev: 0,
    corrupted: false,
    saveError: false,
    hydrate() {
      const raw = readRaw();
      let base: AppState | null = null;
      let corrupted = false;
      if (raw != null) {
        try {
          const parsed = JSON.parse(raw);
          if (isValidState(parsed)) base = parsed;
          else corrupted = true;
        } catch {
          corrupted = true;
        }
      }
      if (corrupted && raw != null) writeRaw(CORRUPT_KEY, raw);
      RT.state = migrate(base || emptyState());
      write(RT.state);
      set({ state: RT.state, hydrated: true, rev: get().rev + 1, corrupted });
    },
    save() {
      persist();
    },
    replace(s: AppState) {
      RT.state = migrate(normalizeImport(s));
      persist();
    },
    wipeAll() {
      try {
        localStorage.removeItem(KEY);
      } catch {}
      RT.state = migrate(emptyState());
      write(RT.state);
      set({ state: RT.state, rev: get().rev + 1, saveError: false });
    },
    loadSample() {
      RT.state = migrate(seed());
      persist();
    },
    /* First-run setup: adopt the accounts the user entered during onboarding and
       stamp their opening net worth as the first monthly snapshot, so the trend
       line has a starting point and the dashboard opens populated (not empty). */
    completeSetup(accounts) {
      const stamp = nowISO();
      for (const a of accounts) {
        a.updatedAt = stamp;
        RT.state.accounts.push(a);
      }
      const today = todayISO();
      const mk = monthKey();
      const t = totals(RT.state.accounts);
      const snap = {
        month: mk,
        date: today,
        totalAssets: t.totalAssets,
        totalLiabilities: t.totalLiabilities,
        netWorth: t.netWorth,
        netWorthExHome: t.netWorthExHome,
        change: 0,
        changePct: 0,
        note: "Opening balance",
        updatedAt: stamp,
      };
      const exIdx = RT.state.snapshots.findIndex((s) => s.month === mk);
      if (exIdx >= 0) RT.state.snapshots[exIdx] = snap;
      else RT.state.snapshots.push(snap);
      RT.state.snapshots.sort((a, b) => (a.month < b.month ? -1 : 1));
      RT.state.lastCheckIn = today;
      persist();
    },
    addAccount(a) {
      a.updatedAt = nowISO();
      RT.state.accounts.push(a);
      persist();
    },
    updateAccount(id, patch, newValue) {
      const a = findAcc(id);
      if (!a) return;
      if (newValue != null && a.currentValue !== newValue) {
        a.valueHistory = a.valueHistory || [];
        a.valueHistory.push({ date: todayISO(), value: newValue });
        a.lastUpdated = todayISO();
      }
      Object.assign(a, patch);
      a.updatedAt = nowISO();
      persist();
    },
    deleteAccount(id) {
      tombstone(id);
      RT.state.accounts = RT.state.accounts.filter((x) => x.id !== id);
      persist();
    },
    commitInlineValue(id, nv) {
      const a = findAcc(id);
      if (!a) return;
      a.currentValue = nv;
      a.lastUpdated = todayISO();
      a.updatedAt = nowISO();
      a.valueHistory = a.valueHistory || [];
      a.valueHistory.push({ date: todayISO(), value: nv });
      persist();
    },
    markUpdated(id) {
      const a = findAcc(id);
      if (!a) return;
      a.lastUpdated = todayISO();
      a.updatedAt = nowISO();
      persist();
    },
    addTx(t) {
      t.updatedAt = nowISO();
      RT.state.transactions.push(t);
      persist();
    },
    updateTx(id, patch) {
      const t = (RT.state.transactions || []).find((x) => x.id === id);
      if (!t) return;
      Object.assign(t, patch);
      t.updatedAt = nowISO();
      persist();
    },
    deleteTx(id) {
      tombstone(id);
      RT.state.transactions = (RT.state.transactions || []).filter((t) => t.id !== id);
      persist();
    },
    addLoan(l) {
      l.updatedAt = nowISO();
      RT.state.loans.push(l);
      persist();
    },
    addRepayment(loanId, r) {
      const loan = findLoan(loanId);
      if (!loan) return;
      loan.repayments.push(r);
      loan.updatedAt = nowISO();
      recomputeLoan(loan);
      persist();
    },
    settleLoanFull(loanId) {
      const l = findLoan(loanId);
      if (!l) return;
      const out = loanOutstandingAt(l);
      if (out <= 0) return;
      l.repayments.push({ date: todayISO(), amount: out, note: "Settled" });
      l.updatedAt = nowISO();
      recomputeLoan(l);
      persist();
    },
    saveCheckinSnapshot(values, note) {
      const today = todayISO();
      for (const a of RT.state.accounts) {
        const nv = parseNum(values[a.id]);
        if (nv !== a.currentValue) {
          a.valueHistory = a.valueHistory || [];
          a.valueHistory.push({ date: today, value: nv });
          a.currentValue = nv;
          a.lastUpdated = today;
          a.updatedAt = nowISO();
        }
      }
      const t = totals(RT.state.accounts);
      const mk = monthKey();
      let prev: AppState["snapshots"][number] | null = null;
      for (let i = RT.state.snapshots.length - 1; i >= 0; i--) {
        if (RT.state.snapshots[i].month !== mk) {
          prev = RT.state.snapshots[i];
          break;
        }
      }
      const change = prev ? t.netWorth - prev.netWorth : 0;
      const changePct = prev && prev.netWorth ? (change / Math.abs(prev.netWorth)) * 100 : 0;
      const snap = {
        month: mk,
        date: today,
        totalAssets: t.totalAssets,
        totalLiabilities: t.totalLiabilities,
        netWorth: t.netWorth,
        netWorthExHome: t.netWorthExHome,
        change,
        changePct,
        note: (note || "").trim(),
        updatedAt: nowISO(),
      };
      const exIdx = RT.state.snapshots.findIndex((s) => s.month === mk);
      if (exIdx >= 0) RT.state.snapshots[exIdx] = snap;
      else RT.state.snapshots.push(snap);
      RT.state.snapshots.sort((a, b) => (a.month < b.month ? -1 : 1));
      RT.state.lastCheckIn = today;
      RT.state.settingsUpdatedAt = nowISO();
      persist();
    },
    setSetting(key, value) {
      if (key === "reminderDay") RT.state.settings.reminderDay = value as number;
      else if (key === "compactNumbers") RT.state.settings.compactNumbers = value as boolean;
      else if (key === "theme") RT.state.settings.theme = value as "light" | "dark";
      RT.state.settingsUpdatedAt = nowISO();
      persist();
    },
    dismissBanner() {
      RT.state.bannerDismissed = monthKey();
      RT.state.settingsUpdatedAt = nowISO();
      persist();
    },
  };
});
