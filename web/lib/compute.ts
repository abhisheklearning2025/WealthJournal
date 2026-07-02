import { RT } from "./rt";
import { CATS } from "./constants";
import { txCatLabel, monthKey } from "./format";
import type { Account, Loan, Tx } from "@/types";

/* ----------------------------- Check-in cadence ----------------------------- */
export function dueForCheckin(): boolean {
  const s = RT.state;
  const last = s.lastCheckIn ? new Date(s.lastCheckIn + "T00:00:00") : null;
  if (!last) return true;
  const days = Math.floor((Date.now() - last.getTime()) / 86400000);
  if (days >= 30) return true;
  const day = new Date().getDate();
  if (day >= (s.settings.reminderDay || 1) && monthKey(last) !== monthKey()) return true;
  return false;
}

export function monthsLogged(): number {
  const snaps = RT.state.snapshots;
  if (!snaps.length) return 0;
  const now = new Date();
  let logged = 0;
  for (let i = 0; i < 12; i++) {
    const k = monthKey(new Date(now.getFullYear(), now.getMonth() - i, 1));
    if (snaps.some((s) => s.month === k)) logged++;
  }
  return logged;
}

/* ----------------------------- Ledger / derived accounts ----------------------------- */
export function loanRepaidTotal(loan: Loan, dateISO?: string) {
  return (loan.repayments || []).reduce((s, r) => (!dateISO || r.date <= dateISO ? s + (r.amount || 0) : s), 0);
}
export function loanOutstandingAt(loan: Loan, dateISO?: string) {
  if (dateISO && loan.date > dateISO) return 0;
  return Math.max(0, (loan.amount || 0) - loanRepaidTotal(loan, dateISO));
}
export function recomputeLoan(loan: Loan) {
  const repaid = loanRepaidTotal(loan);
  loan.outstandingBalance = Math.max(0, (loan.amount || 0) - repaid);
  if (loan.outstandingBalance <= 0) {
    loan.status = "settled";
    if (!loan.settledDate) {
      const last = (loan.repayments || []).slice(-1)[0];
      loan.settledDate = last ? last.date : todayISOLocal();
    }
  } else if (repaid > 0) {
    loan.status = "partial";
    loan.settledDate = null;
  } else {
    loan.status = "outstanding";
    loan.settledDate = null;
  }
  return loan;
}
function todayISOLocal() {
  const d = new Date();
  const p = (n: number) => String(n).padStart(2, "0");
  return d.getFullYear() + "-" + p(d.getMonth() + 1) + "-" + p(d.getDate());
}
export function loansBy(direction: string) {
  return (RT.state.loans || []).filter((l) => l.direction === direction);
}
export function derivedReceivable() {
  return loansBy("lent").reduce((s, l) => s + loanOutstandingAt(l), 0);
}
export function derivedPayable() {
  return loansBy("borrowed").reduce((s, l) => s + loanOutstandingAt(l), 0);
}
export function receivableAt(d: string) {
  return loansBy("lent").reduce((s, l) => s + loanOutstandingAt(l, d), 0);
}
export function payableAt(d: string) {
  return loansBy("borrowed").reduce((s, l) => s + loanOutstandingAt(l, d), 0);
}

/* ----------------------------- Computations ----------------------------- */
export interface Totals {
  totalAssets: number;
  totalLiabilities: number;
  netWorth: number;
  netWorthExHome: number;
  liquidNetWorth: number;
  realEstate: number;
  receivable: number;
  payable: number;
}
export function totals(accounts: Account[]): Totals {
  let A = 0,
    L = 0,
    realEstate = 0,
    liquidA = 0;
  for (const a of accounts) {
    const v = a.currentValue || 0;
    if (a.type === "asset") {
      A += v;
      if (a.category === "realestate") realEstate += v;
      if (!a.isIlliquid && !a.excludeFromLiquid) liquidA += v;
    } else {
      L += v;
    }
  }
  const r = derivedReceivable(),
    p = derivedPayable();
  A += r;
  L += p;
  const nw = A - L;
  return { totalAssets: A, totalLiabilities: L, netWorth: nw, netWorthExHome: nw - realEstate, liquidNetWorth: liquidA - L, realEstate, receivable: r, payable: p };
}

export interface AllocSlice {
  key: string;
  label: string;
  color: string;
  value: number;
}
export function assetAllocation(accounts: Account[]): AllocSlice[] {
  const map: Record<string, number> = {};
  for (const a of accounts) {
    if (a.type !== "asset" || (a.currentValue || 0) <= 0) continue;
    map[a.category] = (map[a.category] || 0) + a.currentValue;
  }
  const r = derivedReceivable();
  if (r > 0) map.receivable = (map.receivable || 0) + r;
  let arr = Object.entries(map).map(([k, v]) => ({ key: k, label: CATS[k].label, color: CATS[k].color, value: v }));
  arr.sort((x, y) => y.value - x.value);
  if (arr.length > 7) {
    const keep = arr.slice(0, 6);
    const rest = arr.slice(6).reduce((s, x) => s + x.value, 0);
    keep.push({ key: "_other", label: "Other", color: "#9AA0A6", value: rest });
    arr = keep;
  }
  return arr;
}

/* ----------------------------- Ledger helpers ----------------------------- */
export function txForMonth(mk: string) {
  return (RT.state.transactions || []).filter((t) => t.date.slice(0, 7) === mk);
}
export function sumKind(list: Tx[], kind: string) {
  return list.filter((t) => t.kind === kind).reduce((s, t) => s + (t.amount || 0), 0);
}
export function spendByCat(list: Tx[]) {
  const m: Record<string, number> = {};
  list.filter((t) => t.kind === "expense").forEach((t) => (m[t.category] = (m[t.category] || 0) + (t.amount || 0)));
  return m;
}
export function txBetween(fromISO: string, toISO: string) {
  return (RT.state.transactions || []).filter((t) => t.date >= fromISO && t.date <= toISO);
}
export function topCatLabel(map: Record<string, number>) {
  let k: string | null = null,
    v = 0;
  for (const c in map) {
    if (map[c] > v) {
      v = map[c];
      k = c;
    }
  }
  return k ? txCatLabel(k) : null;
}
export function topPeople(list: Tx[], kind: string, n?: number) {
  const m: Record<string, number> = {};
  list.filter((t) => t.kind === kind && t.counterparty).forEach((t) => (m[t.counterparty] = (m[t.counterparty] || 0) + (t.amount || 0)));
  return Object.entries(m)
    .map(([name, v]) => ({ name, v }))
    .sort((a, b) => b.v - a.v)
    .slice(0, n || 3);
}
export interface Person {
  name: string;
  lent: number;
  borrowed: number;
  loans: Loan[];
  net: number;
  hasOpen: boolean;
}
export function peopleLedger(): Person[] {
  const map: Record<string, Person> = {};
  for (const l of RT.state.loans || []) {
    const name = l.counterparty || "Someone";
    if (!map[name]) map[name] = { name, lent: 0, borrowed: 0, loans: [], net: 0, hasOpen: false };
    map[name].loans.push(l);
    const out = loanOutstandingAt(l);
    if (l.direction === "lent") map[name].lent += out;
    else map[name].borrowed += out;
  }
  return Object.values(map)
    .map((p) => {
      p.net = p.lent - p.borrowed;
      p.hasOpen = p.lent > 0 || p.borrowed > 0;
      return p;
    })
    .sort((a, b) => Number(b.hasOpen) - Number(a.hasOpen) || Math.abs(b.net) - Math.abs(a.net));
}
export function openLoans() {
  return (RT.state.loans || []).filter((l) => loanOutstandingAt(l) > 0);
}
export function filteredTx() {
  const f = RT.txFilter;
  const list = (RT.state.transactions || []).filter((t) => {
    if (f.kind !== "all" && t.kind !== f.kind) return false;
    if (f.cat !== "all" && t.category !== f.cat) return false;
    if (f.person !== "all" && (t.counterparty || "") !== f.person) return false;
    if (f.from && t.date < f.from) return false;
    if (f.to && t.date > f.to) return false;
    if (f.q) {
      const q = f.q.toLowerCase();
      const hay = ((t.description || "") + " " + (t.counterparty || "") + " " + txCatLabel(t.category)).toLowerCase();
      if (!hay.includes(q)) return false;
    }
    return true;
  });
  list.sort((a, b) => (a.date < b.date ? 1 : a.date > b.date ? -1 : a.id < b.id ? 1 : -1));
  return list;
}
export function findAcc(id: string) {
  return RT.state.accounts.find((a) => a.id === id);
}
export function findLoan(id: string) {
  return (RT.state.loans || []).find((l) => l.id === id);
}
export function accName(id: string) {
  const a = findAcc(id);
  return a ? a.name : "";
}

/* ----------------------------- Reconstruction ----------------------------- */
export function accountValueAt(a: Account, dateISO: string): number | null {
  const h = a.valueHistory || [];
  let val: number | null = null;
  for (const e of h) {
    if (e.date <= dateISO) val = e.value;
  }
  return val;
}
export interface Reconstructed {
  assets: number;
  liab: number;
  netWorth: number;
  liquid: number;
  illiquid: number;
  realEstate: number;
  gold: number;
  cats: Record<string, number>;
}
export function reconstructAt(dateISO: string): Reconstructed {
  let assets = 0,
    liab = 0,
    liquid = 0,
    illiquid = 0,
    realEstate = 0,
    gold = 0;
  const cats: Record<string, number> = {};
  for (const a of RT.state.accounts) {
    const v = accountValueAt(a, dateISO);
    if (v == null) continue;
    if (a.type === "asset") {
      assets += v;
      cats[a.category] = (cats[a.category] || 0) + v;
      if (a.isIlliquid || a.excludeFromLiquid) illiquid += v;
      else liquid += v;
      if (a.category === "realestate") realEstate += v;
      if (a.category === "gold") gold += v;
    } else liab += v;
  }
  const r = receivableAt(dateISO),
    p = payableAt(dateISO);
  if (r > 0) {
    assets += r;
    illiquid += r;
    cats.receivable = (cats.receivable || 0) + r;
  }
  liab += p;
  return { assets, liab, netWorth: assets - liab, liquid, illiquid, realEstate, gold, cats };
}
export function snapDate(s: { date?: string; month: string }) {
  return s.date || s.month + "-15";
}
