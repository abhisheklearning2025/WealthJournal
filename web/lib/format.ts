import { RT } from "./rt";
import { CADENCE_DAYS, TXCAT, TX_PALETTE } from "./constants";
import type { Account } from "@/types";

export const uid = () => "a" + Math.random().toString(36).slice(2, 9) + Date.now().toString(36).slice(-3);
export const pad2 = (n: number) => String(n).padStart(2, "0");
export const todayISO = () => {
  const d = new Date();
  return d.getFullYear() + "-" + pad2(d.getMonth() + 1) + "-" + pad2(d.getDate());
};
export const monthKey = (d = new Date()) => d.getFullYear() + "-" + pad2(d.getMonth() + 1);
/** Full ISO timestamp — used for per-record sync metadata (not business dates). */
export const nowISO = () => new Date().toISOString();

const inrFmt = new Intl.NumberFormat("en-IN", { style: "currency", currency: "INR", maximumFractionDigits: 0 });
export const fmt = (v: number) => inrFmt.format(Math.round(v || 0));

export function trim(n: number) {
  return (Math.round(n * 100) / 100).toLocaleString("en-IN", { maximumFractionDigits: 2 });
}
export function fmtCompact(v: number) {
  const a = Math.abs(v || 0),
    s = v < 0 ? "−" : "";
  if (a >= 1e7) return s + "₹" + trim(a / 1e7) + " Cr";
  if (a >= 1e5) return s + "₹" + trim(a / 1e5) + " L";
  return fmt(v);
}
export function money(v: number) {
  return RT.state.settings.compactNumbers ? fmtCompact(v) : fmt(v);
}
export function signMoney(v: number) {
  const s = v > 0 ? "+" : v < 0 ? "−" : "";
  return s + money(Math.abs(v));
}
export function signFull(v: number) {
  return (v > 0 ? "+" : v < 0 ? "−" : "") + fmt(Math.abs(v));
}
export function pctStr(p: number) {
  if (!isFinite(p)) p = 0;
  return (p >= 0 ? "+" : "−") + Math.abs(p).toFixed(1) + "%";
}
export function dcls(v: number) {
  return v > 0 ? "pos" : v < 0 ? "neg" : "";
}
/** Normalize a plain-date or full-ISO-timestamp string down to its YYYY-MM-DD date part. */
function dateOnly(iso: string) {
  return iso.length > 10 ? iso.slice(0, 10) : iso;
}
export function relDate(iso: string | null | undefined) {
  if (!iso) return "never";
  const d = new Date(dateOnly(iso) + "T00:00:00"),
    now = new Date();
  const days = Math.floor((now.getTime() - d.getTime()) / 86400000);
  if (days <= 0) return "today";
  if (days === 1) return "yesterday";
  if (days < 30) return days + " days ago";
  const m = Math.floor(days / 30);
  if (m === 1) return "a month ago";
  if (m < 12) return m + " months ago";
  const y = Math.floor(days / 365);
  return y === 1 ? "a year ago" : y + " years ago";
}
export function monthLabel(key: string) {
  const [y, m] = key.split("-");
  return new Date(Number(y), Number(m) - 1, 1).toLocaleDateString("en-IN", { month: "short", year: "numeric" });
}
export function isStale(acc: Account) {
  if (!acc.lastUpdated) return true;
  const days = Math.floor((Date.now() - new Date(dateOnly(acc.lastUpdated) + "T00:00:00").getTime()) / 86400000);
  return days > (CADENCE_DAYS[acc.updateCadence] || 31);
}
export function esc(s: unknown) {
  return String(s == null ? "" : s).replace(/[&<>"]/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" }[c] as string));
}
export function parseNum(str: unknown): number {
  if (typeof str === "number") return str;
  const cleaned = String(str).replace(/[^0-9.\-]/g, "");
  const n = parseFloat(cleaned);
  return isNaN(n) ? 0 : n;
}
export function fmtDate(iso: string) {
  const [y, m, dd] = iso.split("-");
  return new Date(Number(y), Number(m) - 1, Number(dd)).toLocaleDateString("en-IN", { day: "numeric", month: "short" });
}
export function ordinal(d: number) {
  if (d > 3 && d < 21) return "th";
  return ({ 1: "st", 2: "nd", 3: "rd" } as Record<number, string>)[d % 10] || "th";
}
export function txCatLabel(k: string) {
  return TXCAT[k] ? TXCAT[k].label : k || "Uncategorised";
}
export function txCatColor(k: string) {
  let h = 0;
  const s = String(k || "x");
  for (let i = 0; i < s.length; i++) h = (h * 31 + s.charCodeAt(i)) >>> 0;
  return TX_PALETTE[h % TX_PALETTE.length];
}
