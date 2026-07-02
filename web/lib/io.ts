import type { AppState } from "@/types";
import { CATS } from "./constants";
import { todayISO, txCatLabel, monthLabel } from "./format";
import { accName, loanRepaidTotal, loanOutstandingAt } from "./compute";

export function download(filename: string, text: string, type = "text/plain") {
  const blob = new Blob([text], { type });
  const url = URL.createObjectURL(blob);
  const a = document.createElement("a");
  a.href = url;
  a.download = filename;
  document.body.appendChild(a);
  a.click();
  setTimeout(() => {
    document.body.removeChild(a);
    URL.revokeObjectURL(url);
  }, 100);
}

export function exportJSON(state: AppState) {
  download(`networth-backup-${todayISO()}.json`, JSON.stringify(state, null, 2), "application/json");
}

function csvCell(v: unknown) {
  const s = String(v == null ? "" : v);
  return /[",\n]/.test(s) ? '"' + s.replace(/"/g, '""') + '"' : s;
}

export function exportCSV(state: AppState) {
  let csv = "ACCOUNTS\n";
  csv += "Name,Category,Type,Current Value,Currency,Institution,Cadence,Illiquid,Exclude From Liquid,Last Updated,Notes\n";
  for (const a of state.accounts) {
    csv +=
      [a.name, CATS[a.category] ? CATS[a.category].label : a.category, a.type, a.currentValue, a.currency, a.institution || "", a.updateCadence, a.isIlliquid, a.excludeFromLiquid, a.lastUpdated, a.notes || ""]
        .map(csvCell)
        .join(",") + "\n";
  }
  csv += "\nSNAPSHOTS\n";
  csv += "Month,Date,Total Assets,Total Liabilities,Net Worth,Net Worth Ex-Home,Change,Change %,Note\n";
  for (const s of state.snapshots) {
    csv +=
      [monthLabel(s.month), s.date || "", s.totalAssets, s.totalLiabilities, s.netWorth, s.netWorthExHome, s.change, (s.changePct || 0).toFixed(2), s.note || ""]
        .map(csvCell)
        .join(",") + "\n";
  }
  csv += "\nTRANSACTIONS\n";
  csv += "Date,Kind,Amount,Category,Description,Counterparty,Account,Notes\n";
  for (const t of state.transactions || []) {
    csv +=
      [t.date, t.kind, t.amount, txCatLabel(t.category), t.description || "", t.counterparty || "", accName(t.account) || "", t.notes || ""]
        .map(csvCell)
        .join(",") + "\n";
  }
  csv += "\nLOANS (LENT / BORROWED)\n";
  csv += "Date,Direction,Counterparty,Amount,Reason,Repaid,Outstanding,Status,Settled Date\n";
  for (const l of state.loans || []) {
    csv +=
      [l.date, l.direction, l.counterparty || "", l.amount, l.reason || "", loanRepaidTotal(l), loanOutstandingAt(l), l.status || "", l.settledDate || ""]
        .map(csvCell)
        .join(",") + "\n";
  }
  download(`networth-${todayISO()}.csv`, csv, "text/csv");
}

export function copyText(text: string, done: () => void) {
  if (navigator.clipboard && navigator.clipboard.writeText) {
    navigator.clipboard.writeText(text).then(done).catch(() => fallbackCopy(text, done));
  } else {
    fallbackCopy(text, done);
  }
}

function fallbackCopy(text: string, done: () => void) {
  const ta = document.createElement("textarea");
  ta.value = text;
  ta.style.position = "fixed";
  ta.style.opacity = "0";
  document.body.appendChild(ta);
  ta.focus();
  ta.select();
  try {
    document.execCommand("copy");
    done();
  } catch {
    alert("Copy didn't work — please select the report and copy manually.");
  }
  document.body.removeChild(ta);
}
