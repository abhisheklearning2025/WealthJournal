"use client";

import { useAppState, useUI } from "./ctx";
import { PERIODS, MILESTONES, CATS } from "@/lib/constants";
import {
  buildReport,
  buildReportText,
  growthCells,
  spendWindowCells,
  milestoneHits,
  MILE_LABEL,
  snapAtOrBefore,
  shiftMonth,
  monthsBetween,
  type Report,
} from "@/lib/report";
import {
  totals,
  reconstructAt,
  snapDate,
  derivedReceivable,
  derivedPayable,
  peopleLedger,
  loanOutstandingAt,
  sumKind,
  txForMonth,
  spendByCat,
  topPeople,
} from "@/lib/compute";
import { fmt, money, signFull, pctStr, dcls, monthLabel, todayISO, txCatLabel, txCatColor } from "@/lib/format";
import { exportCSV, copyText } from "@/lib/io";
import { EmptyState, ViewTitle } from "./ui";
import { CashflowChart, MovingAvgChart, Sparkline } from "./charts";

function CardEmpty({ title, msg }: { title: string; msg: string }) {
  return (
    <div className="card">
      <div className="section-h"><h2>{title}</h2></div>
      <p className="muted" style={{ padding: "6px 0" }}>{msg}</p>
    </div>
  );
}

/* ------------------------------- report card ------------------------------- */
function ReportCard({ rep, onToast }: { rep: Report; onToast: (m: string) => void }) {
  const kst: [string, string][] = [
    ["Opening net worth", fmt(rep.opening.netWorth)],
    ["Closing net worth", fmt(rep.closing.netWorth)],
    ["Change", `${signFull(rep.change)} · ${pctStr(rep.pct)}`],
    ["Total assets", fmt(rep.closing.totalAssets)],
    ["Total liabilities", fmt(rep.closing.totalLiabilities)],
    ["Biggest mover", rep.biggestMover ? rep.biggestMover.label : "—"],
  ];
  return (
    <div className="card" id="reportPrint" style={{ padding: 26 }}>
      <div className="report-eyebrow">Report · {rep.pLabel}</div>
      <h2 className="report-head">{rep.headline}</h2>
      <p className="report-narr">{rep.narr}</p>
      <div className="kstats">
        {kst.map(([l, v]) => (
          <div className="kstat" key={l}><div className="l">{l}</div><div className="v num">{v}</div></div>
        ))}
      </div>
      <div className="cmp-wrap">
        <div className="tbl-scroll">
          <table className="tbl">
            <thead><tr><th>Figure</th><th>This period</th><th>Previous</th></tr></thead>
            <tbody>
              {rep.comparison.map((r) => (
                <tr key={r.label}><td>{r.label}</td><td className="num">{r.cur}</td><td className="num">{r.prev}</td></tr>
              ))}
            </tbody>
          </table>
        </div>
      </div>
      {rep.observations.length > 0 && (
        <div className="obs">
          {rep.observations.map((o, i) => (
            <div className={`obs-item ${o.tone}`} key={i}><span className="dot" /><span>{o.text}</span></div>
          ))}
        </div>
      )}
      <div className="report-actions no-print">
        <button className="btn" onClick={() => window.print()}>Export report</button>
        <button className="btn ghost" onClick={() => copyText(buildReportText(rep), () => onToast("Report copied"))}>Copy as text</button>
      </div>
    </div>
  );
}

/* ------------------------------- growth card ------------------------------- */
function GrowthCard() {
  const snaps = useAppState().snapshots;
  const cur = snaps[snaps.length - 1];
  const cells = growthCells();
  const span = monthsBetween(snaps[0].month, cur.month);
  let cagr: number | null = null;
  if (span >= 12 && snaps[0].netWorth > 0) cagr = (Math.pow(cur.netWorth / snaps[0].netWorth, 12 / span) - 1) * 100;
  return (
    <div className="card">
      <div className="section-h"><h2>Growth over periods</h2></div>
      <div className="grow-grid">
        {cells.map((c) => (
          <div className="grow-cell" key={c.label}>
            <div className="l">{c.label}</div>
            {c.ok ? (
              <><div className="v">{signFull(c.abs!)}</div><div className={`p ${dcls(c.abs!)}`}>{pctStr(c.pct!)}</div></>
            ) : (
              <><div className="v muted-2" style={{ fontSize: 13 }}>—</div><div className="p muted-2">not yet</div></>
            )}
          </div>
        ))}
      </div>
      <div style={{ marginTop: 14, paddingTop: 14, borderTop: "1px solid var(--divider)", display: "flex", justifyContent: "space-between", alignItems: "baseline", fontSize: 13.5 }}>
        <span className="muted">Annualized growth (CAGR)</span>
        <b className={cagr == null ? "muted-2" : dcls(cagr)}>{cagr == null ? "Needs 12+ months" : pctStr(cagr)}</b>
      </div>
    </div>
  );
}

function BestWorstCard() {
  const snaps = useAppState().snapshots;
  let best = null, worst = null;
  for (let i = 1; i < snaps.length; i++) {
    const c = snaps[i].change;
    if (best === null || c > best.change) best = snaps[i];
    if (worst === null || c < worst.change) worst = snaps[i];
  }
  return (
    <div className="card">
      <div className="section-h"><h2>Best &amp; toughest months</h2></div>
      <div className="bw-row">
        <div><div className="l">Best month</div><div className="m">{best ? monthLabel(best.month) : "—"}</div></div>
        <div className="v pos">{best ? signFull(best.change) : ""}</div>
      </div>
      <div className="bw-row">
        <div><div className="l">Toughest month</div><div className="m">{worst ? monthLabel(worst.month) : "—"}</div></div>
        <div className={"v " + (worst && worst.change < 0 ? "neg" : "")}>{worst ? signFull(worst.change) : ""}</div>
      </div>
      <p className="help-line" style={{ marginTop: 8 }}>Every record has quieter months — they&apos;re part of the picture, not a setback.</p>
    </div>
  );
}

function AnalyticsTrendCard() {
  const snaps = useAppState().snapshots;
  const cur = snaps[snaps.length - 1];
  const y12 = snapAtOrBefore(snaps, shiftMonth(cur.month, -12));
  const roll = y12 && y12.month !== cur.month ? cur.netWorth - y12.netWorth : null;
  return (
    <div className="card">
      <div className="section-h"><h2>Net worth &amp; 3-month average</h2></div>
      <MovingAvgChart snaps={snaps} />
      <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", gap: 12, flexWrap: "wrap", marginTop: 12, fontSize: 13 }}>
        <span className="muted" style={{ display: "flex", gap: 16 }}>
          <span><span className="lg-dot" style={{ background: "var(--accent)" }} />Net worth</span>
          <span><span className="lg-dash" />3-mo average</span>
        </span>
        <span className="muted">
          {roll == null ? (
            <span className="muted-2">Rolling 12-mo change · not enough history yet</span>
          ) : (
            <>Rolling 12-mo change <b className={dcls(roll)}>{signFull(roll)}</b></>
          )}
        </span>
      </div>
    </div>
  );
}

function AllocationDriftCard() {
  const snaps = useAppState().snapshots;
  const cur = snaps[snaps.length - 1];
  const now = reconstructAt(todayISO());
  if (now.assets <= 0) return <CardEmpty title="Allocation drift" msg="Add assets to see how your mix shifts over time." />;
  const y = snapAtOrBefore(snaps, shiftMonth(cur.month, -12));
  const base = y && y.month !== cur.month ? y : snaps[0];
  const then = reconstructAt(snapDate(base));
  const since = y && y.month !== cur.month ? "12 months ago" : "since " + monthLabel(snaps[0].month);
  const keys = new Set([...Object.keys(now.cats), ...Object.keys(then.cats)]);
  let rows = [...keys].map((k) => {
    const nS = now.assets ? ((now.cats[k] || 0) / now.assets) * 100 : 0;
    const tS = then.assets ? ((then.cats[k] || 0) / then.assets) * 100 : 0;
    return { label: CATS[k] ? CATS[k].label : k, nS, tS, d: nS - tS };
  });
  rows = rows.filter((r) => r.nS >= 0.5 || r.tS >= 0.5).sort((a, b) => b.nS - a.nS).slice(0, 6);
  return (
    <div className="card">
      <div className="section-h"><h2>Allocation drift</h2><span className="muted-2" style={{ fontSize: 12 }}>{since} → today</span></div>
      {rows.length ? rows.map((r) => (
        <div className="drift-row" key={r.label}>
          <span className="nm">{r.label}</span>
          <span className="muted-2">{r.tS.toFixed(0)}%</span>
          <span className="arrow">→</span>
          <span><b>{r.nS.toFixed(0)}%</b></span>
          <span className={dcls(r.d)} style={{ width: 46, textAlign: "right" }}>{(r.d >= 0 ? "+" : "−") + Math.abs(r.d).toFixed(0)}</span>
        </div>
      )) : <p className="muted" style={{ padding: "6px 0" }}>Not enough history yet.</p>}
    </div>
  );
}

function ConcentrationCard() {
  const accounts = useAppState().accounts.filter((a) => a.type === "asset" && a.currentValue > 0).sort((x, y) => y.currentValue - x.currentValue);
  const total = accounts.reduce((s, a) => s + a.currentValue, 0);
  if (total <= 0) return <CardEmpty title="Concentration" msg="Add some assets to see how concentrated your wealth is." />;
  const largest = accounts[0];
  const top3 = accounts.slice(0, 3).reduce((s, a) => s + a.currentValue, 0);
  const re = accounts.filter((a) => a.category === "realestate").reduce((s, a) => s + a.currentValue, 0);
  const gold = accounts.filter((a) => a.category === "gold").reduce((s, a) => s + a.currentValue, 0);
  const reGoldPct = ((re + gold) / total) * 100;
  return (
    <div className="card">
      <div className="section-h"><h2>Concentration</h2></div>
      <div className="kv"><span className="muted">Largest single holding</span><b>{largest.name} · {Math.round((largest.currentValue / total) * 100)}%</b></div>
      <div className="kv"><span className="muted">Top 3 holdings</span><b>{Math.round((top3 / total) * 100)}% of assets</b></div>
      <div className="kv"><span className="muted">Property + gold</span><b>{Math.round(reGoldPct)}% of assets</b></div>
      {reGoldPct >= 55 && (
        <div className="obs-item note" style={{ marginTop: 14 }}><span className="dot" /><span>Most of your wealth is in property and gold — typical in India, but worth keeping an eye on for liquidity.</span></div>
      )}
    </div>
  );
}

function LiquidityCard() {
  const state = useAppState();
  const t = totals(state.accounts);
  const liqNW = t.liquidNetWorth;
  const liqShare = t.netWorth ? (liqNW / t.netWorth) * 100 : 0;
  const snaps = state.snapshots;
  const cur = snaps[snaps.length - 1];
  const y = snapAtOrBefore(snaps, shiftMonth(cur.month, -12));
  let trend: React.ReactNode;
  if (y && y.month !== cur.month) {
    const r = reconstructAt(snapDate(y));
    const pShare = r.netWorth ? ((r.liquid - r.liab) / r.netWorth) * 100 : 0;
    const d = liqShare - pShare;
    trend = <div className="kv"><span className="muted">vs 12 months ago</span><b className={dcls(d)}>{(d >= 0 ? "+" : "−") + Math.abs(d).toFixed(0)} pts</b></div>;
  } else {
    trend = <div className="kv"><span className="muted">vs 12 months ago</span><b className="muted-2">Needs 12+ months</b></div>;
  }
  return (
    <div className="card">
      <div className="section-h"><h2>Liquidity</h2></div>
      <div className="kv"><span className="muted">Liquid net worth</span><b>{fmt(liqNW)}</b></div>
      <div className="kv"><span className="muted">Liquid share of net worth</span><b>{Math.round(liqShare)}%</b></div>
      {trend}
      <div className="bar-track" style={{ marginTop: 14 }}><div className="bar-fill" style={{ width: `${Math.max(0, Math.min(100, liqShare))}%`, background: "var(--gain)" }} /></div>
      <p className="help-line" style={{ marginTop: 10 }}>Liquid excludes property, vehicles and anything marked illiquid.</p>
    </div>
  );
}

function DebtCard() {
  const state = useAppState();
  const t = totals(state.accounts);
  if (t.totalLiabilities <= 0) {
    return (
      <div className="card">
        <div className="section-h"><h2>Debt</h2></div>
        <p className="muted" style={{ padding: "6px 0" }}>No liabilities recorded — nothing owed. A calm place to be.</p>
      </div>
    );
  }
  const ratio = t.totalAssets ? (t.totalLiabilities / t.totalAssets) * 100 : 0;
  const snaps = state.snapshots;
  const cur = snaps[snaps.length - 1];
  const y = snapAtOrBefore(snaps, shiftMonth(cur.month, -12));
  let trend: React.ReactNode = null;
  if (y && y.month !== cur.month) {
    const pr = y.totalAssets ? (y.totalLiabilities / y.totalAssets) * 100 : 0;
    const d = ratio - pr;
    trend = <div className="kv"><span className="muted">Debt-to-asset vs 12 mo ago</span><b className={d <= 0 ? "pos" : "neg"}>{(d >= 0 ? "+" : "−") + Math.abs(d).toFixed(0)} pts</b></div>;
  }
  return (
    <div className="card">
      <div className="section-h"><h2>Debt</h2></div>
      <div className="kv"><span className="muted">Total liabilities</span><b>{fmt(t.totalLiabilities)}</b></div>
      <div className="kv"><span className="muted">Debt-to-asset ratio</span><b>{ratio.toFixed(0)}%</b></div>
      {trend}
      <Sparkline vals={snaps.map((s) => s.totalLiabilities)} color="var(--decline)" />
    </div>
  );
}

function LeaderboardCard({ rep }: { rep: Report | null }) {
  if (!rep) return <CardEmpty title="Category leaderboard" msg="Not enough history yet." />;
  const grew = rep.movers.filter((m) => m.delta > 0).slice(0, 3);
  const shr = rep.movers.filter((m) => m.delta < 0).sort((a, b) => a.delta - b.delta).slice(0, 3);
  const row = (m: Report["movers"][number]) => (
    <div className="kv" key={m.key}>
      <span className="muted">{m.label}</span>
      <b className={dcls(m.delta)}>{signFull(m.delta)} <span className="muted-2" style={{ fontWeight: 400 }}>({pctStr(m.pct)})</span></b>
    </div>
  );
  return (
    <div className="card">
      <div className="section-h"><h2>Category leaderboard</h2><span className="muted-2" style={{ fontSize: 12 }}>{rep.pLabel}</span></div>
      <div className="cat-head" style={{ padding: "6px 0 2px", color: "var(--text-3)" }}>Grew most</div>
      {grew.length ? grew.map(row) : <p className="muted" style={{ margin: "4px 0" }}>No gains this period.</p>}
      <div className="cat-head" style={{ padding: "14px 0 2px", color: "var(--text-3)" }}>Eased most</div>
      {shr.length ? shr.map(row) : <p className="muted" style={{ margin: "4px 0" }}>Nothing eased this period.</p>}
    </div>
  );
}

function MilestonesCard() {
  const snaps = useAppState().snapshots;
  const hits = milestoneHits();
  const curNW = snaps[snaps.length - 1].netWorth;
  const next = MILESTONES.find((m) => m > curNW);
  return (
    <div className="card">
      <div className="section-h"><h2>Milestones</h2></div>
      {hits.length ? hits.map((h) => (
        <div className="kv" key={h.value}><span className="muted">Crossed {MILE_LABEL(h.value)}</span><b>{monthLabel(h.month)}</b></div>
      )) : <p className="muted" style={{ padding: "4px 0" }}>No thresholds crossed yet — they&apos;ll appear here as you grow.</p>}
      {next && (
        <div className="kv" style={{ borderBottom: 0 }}><span className="muted-2">Next</span><b className="muted-2">{MILE_LABEL(next)} · {fmt(next - curNW)} to go</b></div>
      )}
    </div>
  );
}

/* --------------------------- spending / cash flow --------------------------- */
function SpendOverviewCard({ rep }: { rep: Report | null }) {
  const cells = spendWindowCells();
  return (
    <div className="card">
      <div className="section-h"><h2>Total spend by window</h2></div>
      <div className="grow-grid">
        {cells.map((c) => (
          <div className="grow-cell" key={c.label}><div className="l">{c.label}</div><div className="v">{c.v > 0 ? money(c.v) : <span className="muted-2">—</span>}</div></div>
        ))}
      </div>
      {rep && rep.spend > 0 && (
        <div style={{ marginTop: 14, paddingTop: 14, borderTop: "1px solid var(--divider)", display: "flex", justifyContent: "space-between", alignItems: "baseline", fontSize: 13.5 }}>
          <span className="muted">{rep.period === "monthly" ? "This month" : "This period"} vs previous</span>
          <b className={rep.prevSpend ? (rep.spend <= rep.prevSpend ? "pos" : "neg") : "muted-2"}>{rep.prevSpend ? pctStr(rep.spendPct) : "No prior period"}</b>
        </div>
      )}
      <p className="help-line" style={{ marginTop: 12 }}>A record, not a budget — there&apos;s no target to hit here.</p>
    </div>
  );
}

function SpendCategoryCard({ rep }: { rep: Report | null }) {
  const snaps = useAppState().snapshots;
  const fromMk = rep ? rep.fromMk : snaps[snaps.length - 1].month;
  const cur = snaps[snaps.length - 1].month;
  const win = (useAppState().transactions || []).filter((t) => t.date.slice(0, 7) >= fromMk && t.date.slice(0, 7) <= cur);
  const map = spendByCat(win);
  const arr = Object.entries(map).map(([k, v]) => ({ k, v, label: txCatLabel(k), color: txCatColor(k) })).sort((a, b) => b.v - a.v);
  if (!arr.length) return <CardEmpty title="Where it went" msg="No spending logged for this period yet." />;
  const total = arr.reduce((s, x) => s + x.v, 0);
  const top = arr.slice(0, 6);
  const restV = arr.slice(6).reduce((s, x) => s + x.v, 0);
  if (restV > 0) top.push({ k: "_rest", label: "Other", color: "#9AA0A6", v: restV });
  const people = topPeople(win, "expense", 3);
  return (
    <div className="card">
      <div className="section-h"><h2>Where it went · {rep ? rep.pLabel : ""}</h2></div>
      {top.map((x) => (
        <div className="bar-row" style={{ margin: "11px 0" }} key={x.k}>
          <div className="top"><span className="muted">{x.label}</span><span className="v num">{money(x.v)}</span></div>
          <div className="bar-track"><div className="bar-fill" style={{ width: `${Math.round((x.v / total) * 100)}%`, background: x.color }} /></div>
        </div>
      ))}
      {people.length > 0 && (
        <div style={{ marginTop: 14, paddingTop: 14, borderTop: "1px solid var(--divider)" }}>
          <div className="help-line" style={{ marginBottom: 6 }}>Top counterparties</div>
          {people.map((p) => <div className="kv" style={{ padding: "7px 0" }} key={p.name}><span className="muted">{p.name}</span><b>{money(p.v)}</b></div>)}
        </div>
      )}
    </div>
  );
}

function CashflowCard() {
  const snaps = useAppState().snapshots;
  const months = snaps.map((s) => s.month);
  const inc = months.map((mk) => sumKind(txForMonth(mk), "income"));
  const spd = months.map((mk) => sumKind(txForMonth(mk), "expense"));
  if (inc.every((v) => v === 0) && spd.every((v) => v === 0)) return <CardEmpty title="Income vs spending" msg="Log income and expenses to see your monthly cash flow." />;
  const lastNet = inc[inc.length - 1] - spd[spd.length - 1];
  return (
    <div className="card">
      <div className="section-h"><h2>Income vs spending · net</h2></div>
      <CashflowChart snaps={snaps} />
      <div style={{ display: "flex", justifyContent: "space-between", marginTop: 12, fontSize: 13.5 }}>
        <span className="muted">Latest month net</span>
        <b className={dcls(lastNet)}>{signFull(lastNet)}</b>
      </div>
    </div>
  );
}

function LendBorrowCard() {
  const state = useAppState();
  const recv = derivedReceivable();
  const pay = derivedPayable();
  const lentPpl = peopleLedger().filter((p) => p.lent > 0).slice(0, 3);
  const owePpl = peopleLedger().filter((p) => p.borrowed > 0).slice(0, 3);
  if (recv <= 0 && pay <= 0 && !(state.loans || []).length) return <CardEmpty title="Receivables &amp; payables" msg="Record a loan to see who owes you and whom you owe." />;
  return (
    <div className="card">
      <div className="section-h"><h2>Outstanding</h2></div>
      <div className="kv"><span className="muted">Owed to you (receivable)</span><b className="pos">{fmt(recv)}</b></div>
      <div className="kv"><span className="muted">You owe (payable)</span><b>{fmt(pay)}</b></div>
      <div className="kv"><span className="muted">Net position</span><b className={dcls(recv - pay)}>{signFull(recv - pay)}</b></div>
      {lentPpl.length > 0 && (<><div className="help-line" style={{ margin: "14px 0 4px" }}>Who owes you most</div>{lentPpl.map((p) => <div className="kv" style={{ padding: "7px 0" }} key={p.name}><span className="muted">{p.name}</span><b>{fmt(p.lent)}</b></div>)}</>)}
      {owePpl.length > 0 && (<><div className="help-line" style={{ margin: "14px 0 4px" }}>Whom you owe most</div>{owePpl.map((p) => <div className="kv" style={{ padding: "7px 0" }} key={p.name}><span className="muted">{p.name}</span><b>{fmt(p.borrowed)}</b></div>)}</>)}
    </div>
  );
}

function SettleCard() {
  const loans = useAppState().loans || [];
  if (!loans.length) return <CardEmpty title="Settled vs outstanding" msg="Nothing in your udhaar book yet." />;
  const open = loans.filter((l) => loanOutstandingAt(l) > 0).length;
  const settled = loans.filter((l) => loanOutstandingAt(l) <= 0).length;
  const durs = loans.filter((l) => loanOutstandingAt(l) <= 0 && l.settledDate).map((l) => Math.max(0, Math.round((new Date(l.settledDate!).getTime() - new Date(l.date).getTime()) / 86400000)));
  const avg = durs.length ? Math.round(durs.reduce((a, b) => a + b, 0) / durs.length) : null;
  const total = open + settled;
  return (
    <div className="card">
      <div className="section-h"><h2>Settled vs outstanding</h2></div>
      <div className="bar-track" style={{ height: 14, margin: "6px 0 14px" }}><div className="bar-fill" style={{ width: `${total ? Math.round((settled / total) * 100) : 0}%`, background: "var(--gain)" }} /></div>
      <div className="kv"><span className="muted">Settled</span><b>{settled} of {total}</b></div>
      <div className="kv"><span className="muted">Still open</span><b>{open}</b></div>
      <div className="kv"><span className="muted">Average time to settle</span><b>{avg == null ? <span className="muted-2">Not enough data</span> : avg + " days"}</b></div>
      <p className="help-line" style={{ marginTop: 10 }}>Settling takes the time it takes — no clock to beat.</p>
    </div>
  );
}

function SnapshotTable({ onToast }: { onToast: (m: string) => void }) {
  const state = useAppState();
  const snaps = [...state.snapshots].reverse();
  return (
    <div className="card section-block" style={{ padding: "18px 22px" }}>
      <div className="section-h">
        <h2>Snapshot history</h2>
        <button className="btn ghost" style={{ minHeight: 38, padding: "8px 14px", fontSize: 13 }} onClick={() => { exportCSV(state); onToast("CSV downloaded"); }}>Export CSV</button>
      </div>
      <div className="tbl-scroll">
        <table className="tbl">
          <thead><tr><th>Month</th><th>Assets</th><th>Liabilities</th><th>Net worth</th><th>Change</th><th style={{ textAlign: "left" }}>Note</th></tr></thead>
          <tbody>
            {snaps.map((s) => {
              const dir = s.change > 0 ? "up" : s.change < 0 ? "down" : "";
              return (
                <tr key={s.month}>
                  <td>{monthLabel(s.month)}</td>
                  <td className="num">{money(s.totalAssets)}</td>
                  <td className="num">{money(s.totalLiabilities)}</td>
                  <td className="num"><b>{money(s.netWorth)}</b></td>
                  <td className={`num ch ${dir}`}>{s.change === 0 ? "—" : `${s.change > 0 ? "▲" : "▼"} ${money(Math.abs(s.change))}`}</td>
                  <td className="note-cell">{s.note || ""}</td>
                </tr>
              );
            })}
          </tbody>
        </table>
      </div>
    </div>
  );
}

/* --------------------------------- screen --------------------------------- */
export default function Trends() {
  const state = useAppState();
  const ui = useUI();

  if (state.snapshots.length < 2) {
    return (
      <>
        <ViewTitle title="Trends" sub="A quiet look back — your written report first, then the numbers behind it." />
        <EmptyState title="Not enough history yet" body="Save a couple of monthly check-ins and your report and trends will appear here." cta="Start a check-in" onCta={() => ui.go("checkin")} />
      </>
    );
  }

  const rep = buildReport(ui.trendsPeriod);
  const hasLedger = (state.transactions || []).length > 0 || (state.loans || []).length > 0;

  return (
    <>
      <ViewTitle title="Trends" sub="A quiet look back — your written report first, then the numbers behind it." />
      <div className="period-bar no-print">
        <div className="seg">
          {Object.keys(PERIODS).map((p) => (
            <button key={p} className={ui.trendsPeriod === p ? "active" : ""} onClick={() => ui.setTrendsPeriod(p)}>{PERIODS[p].label}</button>
          ))}
        </div>
      </div>

      {rep && <ReportCard rep={rep} onToast={ui.toast} />}

      <div className="cat-head" style={{ color: "var(--text-2)", padding: "34px 4px 4px" }}>Where these numbers come from</div>
      <div className="an-grid"><GrowthCard /><BestWorstCard /></div>
      <div className="section-block"><AnalyticsTrendCard /></div>
      <div className="an-grid section-block"><AllocationDriftCard /><ConcentrationCard /></div>
      <div className="an-grid section-block"><LiquidityCard /><DebtCard /></div>
      <div className="an-grid section-block"><LeaderboardCard rep={rep} /><MilestonesCard /></div>

      {hasLedger && (
        <>
          <div className="cat-head" style={{ color: "var(--text-2)", padding: "34px 4px 4px" }}>Spending &amp; cash flow</div>
          <div className="section-block"><SpendOverviewCard rep={rep} /></div>
          <div className="an-grid section-block"><SpendCategoryCard rep={rep} /><CashflowCard /></div>
          <div className="cat-head" style={{ color: "var(--text-2)", padding: "34px 4px 4px" }}>Lent &amp; borrowed</div>
          <div className="an-grid section-block"><LendBorrowCard /><SettleCard /></div>
        </>
      )}

      <SnapshotTable onToast={ui.toast} />
    </>
  );
}
