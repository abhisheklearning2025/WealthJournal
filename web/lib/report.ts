import { RT } from "./rt";
import { CATS, PERIODS, MILESTONES } from "./constants";
import { fmt, fmtCompact, signFull, pctStr, monthLabel } from "./format";
import { reconstructAt, snapDate, sumKind, spendByCat, topCatLabel, loansBy, derivedReceivable, derivedPayable } from "./compute";
import type { Snapshot } from "@/types";

export const MILE_LABEL = (v: number) => fmtCompact(v);

export function shiftMonth(mk: string, delta: number) {
  const [y, m] = mk.split("-").map(Number);
  const idx = y * 12 + (m - 1) + delta;
  return Math.floor(idx / 12) + "-" + String((idx % 12) + 1).padStart(2, "0");
}
export function monthsBetween(a: string, b: string) {
  const [ay, am] = a.split("-").map(Number),
    [by, bm] = b.split("-").map(Number);
  return (by - ay) * 12 + (bm - am);
}
export function snapAtOrBefore(snaps: Snapshot[], targetMonth: string): Snapshot | null {
  let best: Snapshot | null = null;
  for (const s of snaps) {
    if (s.month <= targetMonth) best = s;
  }
  return best;
}
export function movingAvg(arr: number[], w: number) {
  return arr.map((_, i) => {
    const seg = arr.slice(Math.max(0, i - w + 1), i + 1);
    return seg.reduce((a, b) => a + b, 0) / seg.length;
  });
}
export function linePath(vals: number[], X: (i: number) => number, Y: (v: number) => number) {
  let d = "";
  vals.forEach((v, i) => {
    d += (i ? "L" : "M") + X(i).toFixed(1) + " " + Y(v).toFixed(1) + " ";
  });
  return d;
}

export function milestoneHits() {
  const snaps = RT.state.snapshots,
    hits: { value: number; month: string }[] = [];
  for (const m of MILESTONES) {
    const s = snaps.find((x) => x.netWorth >= m);
    if (s) hits.push({ value: m, month: s.month });
  }
  return hits;
}

export function growthCells() {
  const snaps = RT.state.snapshots,
    cur = snaps[snaps.length - 1];
  const defs: [string, number | "ytd" | null][] = [
    ["1M", 1],
    ["3M", 3],
    ["6M", 6],
    ["YTD", "ytd"],
    ["1Y", 12],
    ["All", null],
  ];
  return defs.map(([label, spec]) => {
    let base: Snapshot | null;
    if (spec === null) base = snaps[0];
    else if (spec === "ytd") {
      const y = new Date().getFullYear();
      base = snapAtOrBefore(snaps, y - 1 + "-12") || snaps[0];
    } else base = snapAtOrBefore(snaps, shiftMonth(cur.month, -spec));
    if (!base || base === cur || base.month === cur.month) return { label, ok: false } as const;
    const abs = cur.netWorth - base.netWorth,
      pct = base.netWorth ? (abs / Math.abs(base.netWorth)) * 100 : 0;
    return { label, ok: true, abs, pct };
  });
}

export function spendWindowCells() {
  const cur = RT.state.snapshots[RT.state.snapshots.length - 1].month;
  const defs: [string, number | "ytd" | null][] = [
    ["1M", 1],
    ["3M", 3],
    ["6M", 6],
    ["YTD", "ytd"],
    ["1Y", 12],
    ["All", null],
  ];
  return defs.map(([label, spec]) => {
    let fromMk: string;
    if (spec === null) fromMk = "0000-00";
    else if (spec === "ytd") fromMk = new Date().getFullYear() + "-01";
    else fromMk = shiftMonth(cur, -(spec - 1));
    const v = (RT.state.transactions || [])
      .filter((t) => t.kind === "expense" && t.date.slice(0, 7) >= fromMk && t.date.slice(0, 7) <= cur)
      .reduce((s, t) => s + t.amount, 0);
    return { label, v };
  });
}

export function periodLabel(period: string, closingMonth: string) {
  const lbl = monthLabel(closingMonth);
  if (period === "monthly") return lbl;
  if (period === "quarterly") return "the quarter to " + lbl;
  return "the year to " + lbl;
}

export interface Mover {
  key: string;
  label: string;
  open: number;
  close: number;
  delta: number;
  pct: number;
}
export interface Report {
  period: string;
  pLabel: string;
  opening: Snapshot;
  closing: Snapshot;
  change: number;
  pct: number;
  liqNW: number;
  topDriverLabel: string | null;
  biggestMover: Mover | null;
  movers: Mover[];
  hasYr: boolean;
  yrAbs: number;
  yrPct: number;
  crossedLabel: string | null;
  headline: string;
  narr: string;
  observations: { tone: string; text: string }[];
  comparison: { label: string; cur: string; prev: string }[];
  spend: number;
  prevSpend: number;
  income: number;
  spendTopCat: string | null;
  spendPct: number;
  lentInWin: number;
  repaidToYou: number;
  owedNow: number;
  oweNow: number;
  fromMk: string;
}

export function buildReport(period: string): Report | null {
  const snaps = RT.state.snapshots;
  if (snaps.length < 2) return null;
  const months = PERIODS[period].months;
  const closing = snaps[snaps.length - 1];
  let opening = snapAtOrBefore(snaps, shiftMonth(closing.month, -months)) || snaps[0];
  if (opening.month === closing.month) opening = snaps[snaps.length - 2];
  const prevOpening = snapAtOrBefore(snaps, shiftMonth(opening.month, -months));
  const change = closing.netWorth - opening.netWorth;
  const pct = opening.netWorth ? (change / Math.abs(opening.netWorth)) * 100 : 0;

  const ao = reconstructAt(snapDate(opening)),
    ac = reconstructAt(snapDate(closing));
  const keys = new Set([...Object.keys(ao.cats), ...Object.keys(ac.cats)]);
  const movers: Mover[] = [...keys].map((k) => {
    const o = ao.cats[k] || 0,
      c = ac.cats[k] || 0;
    return { key: k, label: CATS[k] ? CATS[k].label : k, open: o, close: c, delta: c - o, pct: o ? ((c - o) / o) * 100 : c > 0 ? 100 : 0 };
  });
  movers.sort((a, b) => Math.abs(b.delta) - Math.abs(a.delta));
  const topDriver = movers.find((m) => m.delta > 0) || null;
  const biggestMover = movers[0] || null;
  const liqNW = ac.liquid - ac.liab;

  const y1 = snapAtOrBefore(snaps, shiftMonth(closing.month, -12));
  const hasYr = !!y1 && y1.month !== closing.month;
  const yrAbs = hasYr ? closing.netWorth - y1!.netWorth : 0;
  const yrPct = hasYr && y1!.netWorth ? (yrAbs / Math.abs(y1!.netWorth)) * 100 : 0;

  const milesInWindow = milestoneHits().filter((h) => h.month > opening.month && h.month <= closing.month);
  const crossedLabel = milesInWindow.length ? MILE_LABEL(milesInWindow[milesInWindow.length - 1].value) : null;

  const pLabel = periodLabel(period, closing.month);
  const headline = `Net worth ${change > 0 ? "rose to" : change < 0 ? "eased to" : "held at"} ${fmt(closing.netWorth)}`;
  const ld = closing.totalLiabilities - opening.totalLiabilities;
  let driverClause = "";
  if (change > 0 && topDriver) driverClause = `, mostly from your ${topDriver.label.toLowerCase()}`;
  else if (change < 0) {
    const drag = movers.filter((m) => m.delta < 0).sort((a, b) => a.delta - b.delta)[0];
    if (drag) driverClause = `, mainly your ${drag.label.toLowerCase()} easing back`;
  }
  const s1 = `In ${pLabel}, your net worth ${change > 0 ? "rose" : change < 0 ? "dipped" : "held steady"} ${fmt(Math.abs(change))} (${pctStr(pct)}) to ${fmt(closing.netWorth)}${driverClause}.`;
  const s2 = Math.abs(ld) < 1 ? `Liabilities held steady at ${fmt(closing.totalLiabilities)}.` : `Liabilities ${ld < 0 ? "fell" : "rose"} ${fmt(Math.abs(ld))} to ${fmt(closing.totalLiabilities)}.`;
  const s3 = `Your liquid net worth is now ${fmt(liqNW)}.`;
  const s4 = hasYr ? `Over the last 12 months you're ${yrAbs >= 0 ? "up" : "down"} ${fmt(Math.abs(yrAbs))} (${pctStr(yrPct)}).` : "";
  const s5 = crossedLabel ? `You also crossed ${crossedLabel} during this period.` : "";

  const fromMk = shiftMonth(closing.month, -(months - 1));
  const inWin = (t: { date: string }) => {
    const mk = t.date.slice(0, 7);
    return mk >= fromMk && mk <= closing.month;
  };
  const inPrev = (t: { date: string }) => {
    const mk = t.date.slice(0, 7);
    return mk >= shiftMonth(fromMk, -months) && mk <= shiftMonth(closing.month, -months);
  };
  const winTx = (RT.state.transactions || []).filter(inWin);
  const spend = sumKind(winTx, "expense"),
    income = sumKind(winTx, "income");
  const prevSpend = sumKind((RT.state.transactions || []).filter(inPrev), "expense");
  const spendTopCat = topCatLabel(spendByCat(winTx));
  const spendPct = prevSpend ? ((spend - prevSpend) / prevSpend) * 100 : 0;
  let s6 = "";
  if (spend > 0) {
    const tl = period === "monthly" ? "This month" : "This period";
    s6 = `${tl} you spent ${fmt(spend)}${prevSpend ? ` (${pctStr(spendPct)} vs the period before)` : ""}${spendTopCat ? `, mostly on ${spendTopCat.toLowerCase()}` : ""}${income > 0 ? `, against ${fmt(income)} received` : ""}.`;
  }
  const lentInWin = loansBy("lent")
    .filter((l) => inWin({ date: l.date }))
    .reduce((s, l) => s + l.amount, 0);
  const repaidToYou = loansBy("lent").reduce((s, l) => s + (l.repayments || []).filter(inWin).reduce((a, r) => a + r.amount, 0), 0);
  const owedNow = derivedReceivable(),
    oweNow = derivedPayable();
  let s7 = "";
  if (lentInWin > 0 || repaidToYou > 0) s7 = `You lent ${fmt(lentInWin)} and were repaid ${fmt(repaidToYou)} this period.`;
  let s8 = "";
  if (owedNow > 0 || oweNow > 0) s8 = `You're currently owed ${fmt(owedNow)} and owe ${fmt(oweNow)}.`;

  const narr = [s1, s2, s3, s4, s5, s6, s7, s8].filter(Boolean).join(" ");

  const obs: { tone: string; text: string }[] = [];
  if (crossedLabel) obs.push({ tone: "good", text: `You crossed ${crossedLabel} this period — a quiet milestone worth noting.` });
  if (pct >= 3) obs.push({ tone: "good", text: `A strong ${period === "monthly" ? "month" : "period"} — net worth grew ${pctStr(pct)}.` });
  if (ld < 0) obs.push({ tone: "good", text: `Your debt fell ${fmt(Math.abs(ld))} — steady progress on what you owe.` });
  let topCat: string | null = null,
    topVal = 0;
  for (const k in ac.cats) {
    if (ac.cats[k] > topVal) {
      topVal = ac.cats[k];
      topCat = k;
    }
  }
  if (ac.assets > 0 && topVal / ac.assets >= 0.5) obs.push({ tone: "calm", text: `${topCat && CATS[topCat] ? CATS[topCat].label : topCat} makes up ${Math.round((topVal / ac.assets) * 100)}% of your assets — a concentrated position to be aware of.` });
  if (ac.assets > 0 && (ac.realEstate + ac.gold) / ac.assets >= 0.55) obs.push({ tone: "note", text: `Most of your wealth is in property and gold — typical in India, but worth noting for liquidity.` });
  const liqShare = closing.netWorth ? (liqNW / closing.netWorth) * 100 : 0;
  if (closing.netWorth > 0 && liqShare < 20) obs.push({ tone: "note", text: `Only about ${Math.round(liqShare)}% of your net worth is easily accessible — fine by design, just good to know.` });
  const observations = obs.slice(0, 4);

  const prevNWChange = prevOpening ? opening.netWorth - prevOpening.netWorth : null;
  const comparison = [
    { label: "Net worth", cur: fmt(closing.netWorth), prev: fmt(opening.netWorth) },
    { label: "Total assets", cur: fmt(closing.totalAssets), prev: fmt(opening.totalAssets) },
    { label: "Total liabilities", cur: fmt(closing.totalLiabilities), prev: fmt(opening.totalLiabilities) },
    { label: "Net change", cur: signFull(change), prev: prevNWChange == null ? "—" : signFull(prevNWChange) },
  ];

  return {
    period,
    pLabel,
    opening,
    closing,
    change,
    pct,
    liqNW,
    topDriverLabel: topDriver ? topDriver.label : null,
    biggestMover,
    movers,
    hasYr,
    yrAbs,
    yrPct,
    crossedLabel,
    headline,
    narr,
    observations,
    comparison,
    spend,
    prevSpend,
    income,
    spendTopCat,
    spendPct,
    lentInWin,
    repaidToYou,
    owedNow,
    oweNow,
    fromMk,
  };
}

export function buildReportText(rep: Report) {
  const L: string[] = [];
  L.push(`NET WORTH REPORT — ${rep.pLabel}`);
  L.push("");
  L.push(rep.headline);
  L.push("");
  L.push(rep.narr);
  L.push("");
  L.push("KEY FIGURES");
  L.push(`  Opening net worth: ${fmt(rep.opening.netWorth)}`);
  L.push(`  Closing net worth: ${fmt(rep.closing.netWorth)}`);
  L.push(`  Change: ${signFull(rep.change)} (${pctStr(rep.pct)})`);
  L.push(`  Total assets: ${fmt(rep.closing.totalAssets)}`);
  L.push(`  Total liabilities: ${fmt(rep.closing.totalLiabilities)}`);
  L.push(`  Liquid net worth: ${fmt(rep.liqNW)}`);
  if (rep.biggestMover) L.push(`  Biggest mover: ${rep.biggestMover.label} (${signFull(rep.biggestMover.delta)})`);
  L.push("");
  L.push("THIS PERIOD vs PREVIOUS");
  rep.comparison.forEach((r) => L.push(`  ${r.label}: ${r.cur}   |   prev ${r.prev}`));
  if (rep.observations.length) {
    L.push("");
    L.push("OBSERVATIONS");
    rep.observations.forEach((o) => L.push(`  • ${o.text}`));
  }
  if (rep.spend > 0 || rep.owedNow > 0 || rep.oweNow > 0) {
    L.push("");
    L.push("LEDGER");
    if (rep.spend > 0) L.push(`  Spent this period: ${fmt(rep.spend)}${rep.spendTopCat ? ` (mostly ${rep.spendTopCat})` : ""}`);
    if (rep.income > 0) L.push(`  Received this period: ${fmt(rep.income)}`);
    if (rep.owedNow > 0) L.push(`  Owed to you: ${fmt(rep.owedNow)}`);
    if (rep.oweNow > 0) L.push(`  You owe: ${fmt(rep.oweNow)}`);
  }
  L.push("");
  L.push("Generated locally · figures in INR · manual net-worth tracker");
  return L.join("\n");
}
