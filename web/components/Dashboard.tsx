"use client";

import { useStore } from "@/lib/store";
import { useAppState, useUI } from "./ctx";
import {
  totals,
  derivedReceivable,
  derivedPayable,
  txForMonth,
  sumKind,
  spendByCat,
  topCatLabel,
  dueForCheckin,
  monthsLogged,
} from "@/lib/compute";
import { buildReport } from "@/lib/report";
import { money, signFull, dcls, monthLabel, fmt, monthKey } from "@/lib/format";
import { BarRow, EmptyState, Icon, SectionH } from "./ui";
import { TrendChart, Donut } from "./charts";

export default function Dashboard() {
  const state = useAppState();
  const ui = useUI();
  const dismissBanner = useStore((s) => s.dismissBanner);

  if (state.accounts.length === 0) {
    return (
      <div style={{ marginTop: 22 }}>
        <EmptyState
          title="Add your first account to see your net worth"
          body="Everything stays in this browser. Add what you own and owe — start with just one."
          cta="Add your first account"
          onCta={() => ui.openAccountModal()}
        />
      </div>
    );
  }

  const t = totals(state.accounts);
  const snaps = state.snapshots;
  const last = snaps[snaps.length - 1];
  const prev = snaps[snaps.length - 2];
  const change = last && prev ? last.netWorth - prev.netWorth : 0;
  const changePct = prev && prev.netWorth ? (change / Math.abs(prev.netWorth)) * 100 : 0;
  const dir = change > 0 ? "up" : change < 0 ? "down" : "flat";
  const asof = last ? monthLabel(last.month) : "today";
  const ref12 = snaps.length > 1 ? snaps[Math.max(0, snaps.length - 13)] : null;
  const yr = ref12 ? t.netWorth - ref12.netWorth : 0;

  const showBanner = dueForCheckin() && state.bannerDismissed !== monthKey();

  let insight = "";
  if (snaps.length >= 2) {
    const rep = buildReport("monthly");
    const drv = rep && rep.topDriverLabel ? rep.topDriverLabel.toLowerCase() : "";
    let s: string;
    if (dir === "up") s = `Up ${money(Math.abs(change))} (+${Math.abs(changePct).toFixed(1)}%) this month${drv ? `, mostly from your ${drv}` : ""}.`;
    else if (dir === "down") s = `Down ${money(Math.abs(change))} (−${Math.abs(changePct).toFixed(1)}%) this month — markets move.${yr > 0 ? ` You're still up ${money(yr)} over the past year.` : ""}`;
    else s = `Little changed this month — a calm, steady month.`;
    const mtx0 = txForMonth(monthKey());
    const mSpent0 = sumKind(mtx0, "expense");
    const topC = topCatLabel(spendByCat(mtx0));
    if (mSpent0 > 0) s += ` You spent ${money(mSpent0)} this month${topC ? `, mostly on ${topC.toLowerCase()}` : ""}.`;
    insight = s;
  }

  const mtx = txForMonth(monthKey());
  const spent = sumKind(mtx, "expense");
  const recv = sumKind(mtx, "income");
  const netcf = recv - spent;
  const owed = derivedReceivable();
  const owe = derivedPayable();
  const hasTx = (state.transactions || []).length > 0;
  const hasLoans = (state.loans || []).length > 0;

  const logged = monthsLogged();
  const nwShown = ui.trendMode === "without" ? t.netWorthExHome : t.netWorth;

  return (
    <>
      {showBanner && (
        <div className="banner">
          <div className="bd">
            <b>It&apos;s been a month — ready for your 5-minute check-in?</b>
            <p>Update your balances and we&apos;ll save a fresh snapshot.</p>
          </div>
          <button className="btn primary" onClick={() => ui.go("checkin")}>Start</button>
          <button className="dismiss" aria-label="Dismiss" onClick={() => dismissBanner()}>
            <Icon name="x" />
          </button>
        </div>
      )}

      <div className="card hero" style={{ marginTop: 22 }}>
        <div className="label">Net worth{ui.trendMode === "without" ? " · without home" : ""}</div>
        <div className="nw num" title={fmt(nwShown)}>{money(nwShown)}</div>
        <div className="hero-row">
          {dir === "flat" ? (
            <span className="chip flat">No change yet</span>
          ) : (
            <span className={`chip ${dir}`}>
              {dir === "up" ? "▲" : "▼"} {money(Math.abs(change))}{" "}
              <span className="pct">{changePct >= 0 ? "+" : "−"}{Math.abs(changePct).toFixed(1)}%</span>
            </span>
          )}
          <span className="asof">
            Data as of {asof}
            {logged > 0 && <span className="asof"> · You&apos;ve logged {logged} of the last 12 months</span>}
          </span>
        </div>
        {insight && (
          <div className="insight">
            {insight}{" "}
            <a onClick={(e) => { e.preventDefault(); ui.go("trends"); }}>Read full report →</a>
          </div>
        )}
      </div>

      {(hasTx || hasLoans) && (
        <div className="grid2 section-block">
          {hasTx && (
            <div className="card tile">
              <div className="tile-row">
                <div className="tile-l">This month · cash flow</div>
                <a className="tile-link" onClick={(e) => { e.preventDefault(); ui.go("txns"); }}>Open log →</a>
              </div>
              <div className={`tile-v ${dcls(netcf)}`}>{signFull(netcf)}</div>
              <div className="cf-bars">
                <div className="cf-col">
                  <div className="l">Received <b className="pos">{money(recv)}</b></div>
                  <div className="bar-track"><div className="bar-fill" style={{ width: `${recv + spent ? Math.round((recv / (recv + spent)) * 100) : 0}%`, background: "var(--gain)" }} /></div>
                </div>
                <div className="cf-col">
                  <div className="l">Spent <b>{money(spent)}</b></div>
                  <div className="bar-track"><div className="bar-fill" style={{ width: `${recv + spent ? Math.round((spent / (recv + spent)) * 100) : 0}%`, background: "var(--decline)" }} /></div>
                </div>
              </div>
            </div>
          )}
          <div className="card tile">
            <div className="tile-row">
              <div className="tile-l">Lent &amp; borrowed</div>
              <a className="tile-link" onClick={(e) => { e.preventDefault(); ui.go("txns"); }}>Ledger →</a>
            </div>
            <div style={{ display: "flex", gap: 26, marginTop: 10, flexWrap: "wrap" }}>
              <div><div className="tile-s">Owed to you</div><div className="tile-v pos" style={{ fontSize: 22 }}>{money(owed)}</div></div>
              <div><div className="tile-s">You owe</div><div className="tile-v" style={{ fontSize: 22 }}>{money(owe)}</div></div>
            </div>
            <div className="tile-s" style={{ marginTop: 10 }}>Already counted inside your net worth.</div>
          </div>
        </div>
      )}

      <div className="card section-block">
        <SectionH
          title="Trend"
          right={
            <div className="seg">
              <button className={ui.trendMode === "with" ? "active" : ""} onClick={() => ui.setTrendMode("with")}>With home</button>
              <button className={ui.trendMode === "without" ? "active" : ""} onClick={() => ui.setTrendMode("without")}>Without home</button>
            </div>
          }
        />
        <TrendChart pts={snaps.map((s) => ({ y: ui.trendMode === "without" ? s.netWorthExHome : s.netWorth, label: monthLabel(s.month) }))} />
      </div>

      <div className="grid2 section-block">
        <div className="card">
          <SectionH title="Assets vs Liabilities" />
          <BarRow label="Assets" value={t.totalAssets} max={t.totalAssets} color="var(--accent)" />
          <BarRow label="Liabilities" value={t.totalLiabilities} max={t.totalAssets} color="var(--decline)" />
          <div style={{ display: "flex", justifyContent: "space-between", marginTop: 16, paddingTop: 14, borderTop: "1px solid var(--divider)", fontSize: 14 }}>
            <span className="muted">Net worth</span>
            <b className="num">{money(t.netWorth)}</b>
          </div>
        </div>
        <div className="card">
          <SectionH title="Asset allocation" />
          <Donut accounts={state.accounts} centerVal={t.netWorth} />
        </div>
      </div>

      <div className="card section-block">
        <SectionH title="Liquid vs total" />
        <BarRow label="Liquid net worth" value={Math.max(0, t.liquidNetWorth)} max={Math.max(t.netWorth, t.liquidNetWorth, 1)} color="var(--gain)" displayVal={t.liquidNetWorth} />
        <BarRow label="Total net worth" value={Math.max(0, t.netWorth)} max={Math.max(t.netWorth, t.liquidNetWorth, 1)} color="var(--accent)" displayVal={t.netWorth} />
        <p className="help-line" style={{ marginTop: 14 }}>Liquid excludes property, vehicles and anything you&apos;ve marked illiquid.</p>
      </div>
    </>
  );
}
