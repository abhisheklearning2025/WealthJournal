import { create } from "zustand";
import { RT } from "./rt";
import { seed } from "./seed";
import { migrate, normalizeImport } from "./migrate";
import { recomputeLoan, totals, loanOutstandingAt, findAcc, findLoan } from "./compute";
import { todayISO, monthKey, parseNum } from "./format";
import type { AppState, Account, Tx, Loan, Repayment } from "@/types";

const KEY = "networth.v1";

function read(): AppState | null {
  try {
    return JSON.parse(localStorage.getItem(KEY) || "null");
  } catch {
    return null;
  }
}
function write(state: AppState) {
  try {
    localStorage.setItem(KEY, JSON.stringify(state));
  } catch (e) {
    console.warn("persist failed", e);
  }
}

interface Store {
  state: AppState;
  hydrated: boolean;
  rev: number;
  hydrate: () => void;
  save: () => void;
  replace: (s: AppState) => void;
  wipeAll: () => void;
  addAccount: (a: Account) => void;
  updateAccount: (id: string, patch: Partial<Account>, newValue?: number | null) => void;
  deleteAccount: (id: string) => void;
  commitInlineValue: (id: string, value: number) => void;
  markUpdated: (id: string) => void;
  addTx: (t: Tx) => void;
  deleteTx: (id: string) => void;
  addLoan: (l: Loan) => void;
  addRepayment: (loanId: string, r: Repayment) => void;
  settleLoanFull: (loanId: string) => void;
  saveCheckinSnapshot: (values: Record<string, string | number>, note: string) => void;
  setSetting: (key: "reminderDay" | "compactNumbers" | "theme", value: number | boolean | string) => void;
  dismissBanner: () => void;
}

export const useStore = create<Store>((set, get) => {
  const bump = () => set({ state: RT.state, rev: get() ? get().rev + 1 : 1 });
  const persist = () => {
    write(RT.state);
    bump();
  };
  return {
    state: RT.state,
    hydrated: false,
    rev: 0,
    hydrate() {
      RT.state = migrate(read() || seed());
      write(RT.state);
      set({ state: RT.state, hydrated: true, rev: get().rev + 1 });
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
      RT.state = {
        accounts: [],
        snapshots: [],
        transactions: [],
        loans: [],
        settings: { reminderDay: 1, theme: RT.state.settings.theme || "light", compactNumbers: false },
        lastCheckIn: null,
        bannerDismissed: null,
        meta: { created: todayISO() },
      };
      persist();
    },
    addAccount(a) {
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
      persist();
    },
    deleteAccount(id) {
      RT.state.accounts = RT.state.accounts.filter((x) => x.id !== id);
      persist();
    },
    commitInlineValue(id, nv) {
      const a = findAcc(id);
      if (!a) return;
      a.currentValue = nv;
      a.lastUpdated = todayISO();
      a.valueHistory = a.valueHistory || [];
      a.valueHistory.push({ date: todayISO(), value: nv });
      persist();
    },
    markUpdated(id) {
      const a = findAcc(id);
      if (!a) return;
      a.lastUpdated = todayISO();
      persist();
    },
    addTx(t) {
      RT.state.transactions.push(t);
      persist();
    },
    deleteTx(id) {
      RT.state.transactions = (RT.state.transactions || []).filter((t) => t.id !== id);
      persist();
    },
    addLoan(l) {
      RT.state.loans.push(l);
      persist();
    },
    addRepayment(loanId, r) {
      const loan = findLoan(loanId);
      if (!loan) return;
      loan.repayments.push(r);
      recomputeLoan(loan);
      persist();
    },
    settleLoanFull(loanId) {
      const l = findLoan(loanId);
      if (!l) return;
      const out = loanOutstandingAt(l);
      if (out <= 0) return;
      l.repayments.push({ date: todayISO(), amount: out, note: "Settled" });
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
        }
        a.currentValue = nv;
        a.lastUpdated = today;
      }
      const t = totals(RT.state.accounts);
      const mk = monthKey();
      const prev = RT.state.snapshots[RT.state.snapshots.length - 1];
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
      };
      const exIdx = RT.state.snapshots.findIndex((s) => s.month === mk);
      if (exIdx >= 0) RT.state.snapshots[exIdx] = snap;
      else RT.state.snapshots.push(snap);
      RT.state.snapshots.sort((a, b) => (a.month < b.month ? -1 : 1));
      RT.state.lastCheckIn = today;
      persist();
    },
    setSetting(key, value) {
      if (key === "reminderDay") RT.state.settings.reminderDay = value as number;
      else if (key === "compactNumbers") RT.state.settings.compactNumbers = value as boolean;
      else if (key === "theme") RT.state.settings.theme = value as "light" | "dark";
      persist();
    },
    dismissBanner() {
      RT.state.bannerDismissed = monthKey();
      persist();
    },
  };
});
