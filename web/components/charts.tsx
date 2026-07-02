"use client";

import { useState } from "react";
import type { Account, Snapshot } from "@/types";
import { assetAllocation, sumKind, txForMonth } from "@/lib/compute";
import { linePath, movingAvg } from "@/lib/report";
import { fmt, fmtCompact, monthLabel, esc } from "@/lib/format";

/* ------------------------------- Trend chart ------------------------------- */
export function TrendChart({ pts }: { pts: { y: number; label: string }[] }) {
  const [tip, setTip] = useState<{ left: number; top: number; m: string; v: string } | null>(null);
  if (pts.length < 2) {
    return (
      <p className="muted" style={{ padding: "18px 0" }}>
        Your trend line appears once you&apos;ve saved a couple of monthly check-ins.
      </p>
    );
  }
  const W = 900, H = 200, padL = 8, padR = 8, padT = 18, padB = 26;
  const ys = pts.map((p) => p.y);
  let min = Math.min(...ys), max = Math.max(...ys);
  if (min === max) { min -= 1; max += 1; }
  const range = max - min, pad = range * 0.18;
  min -= pad; max += pad;
  const X = (i: number) => padL + (i / (pts.length - 1)) * (W - padL - padR);
  const Y = (v: number) => padT + (1 - (v - min) / (max - min)) * (H - padT - padB);
  let line = "";
  pts.forEach((p, i) => { line += (i ? "L" : "M") + X(i).toFixed(1) + " " + Y(p.y).toFixed(1) + " "; });
  const area = line + `L ${X(pts.length - 1).toFixed(1)} ${(H - padB).toFixed(1)} L ${padL} ${(H - padB).toFixed(1)} Z`;
  const step = Math.ceil(pts.length / 5);
  return (
    <div className="trend-wrap">
      <svg viewBox={`0 0 ${W} ${H}`} width="100%" height={H} preserveAspectRatio="none" style={{ display: "block" }}>
        <defs>
          <linearGradient id="g1" x1="0" x2="0" y1="0" y2="1">
            <stop offset="0" stopColor="var(--accent)" stopOpacity="0.16" />
            <stop offset="1" stopColor="var(--accent)" stopOpacity="0" />
          </linearGradient>
        </defs>
        <path d={area} fill="url(#g1)" />
        <path d={line} fill="none" stroke="var(--accent)" strokeWidth="2.4" strokeLinecap="round" strokeLinejoin="round" />
        {pts.map((p, i) => {
          const show = () => setTip({ left: (X(i) / W) * 100, top: Y(p.y) - 8, m: p.label, v: esc(fmt(p.y)) });
          return (
            <circle
              key={i}
              cx={X(i).toFixed(1)}
              cy={Y(p.y).toFixed(1)}
              r={tip && tip.m === p.label ? 4.6 : 3.2}
              fill="var(--surface)"
              stroke="var(--accent)"
              strokeWidth="2"
              tabIndex={0}
              role="button"
              aria-label={`${p.label}: ${fmt(p.y)}`}
              style={{ cursor: "pointer" }}
              onMouseEnter={show}
              onMouseLeave={() => setTip(null)}
              onFocus={show}
              onBlur={() => setTip(null)}
              onTouchStart={show}
            />
          );
        })}
        {pts.map((p, i) =>
          i % step === 0 || i === pts.length - 1 ? (
            <text
              key={"t" + i}
              x={X(i).toFixed(1)}
              y={H - 7}
              fill="var(--text-3)"
              fontSize="11"
              textAnchor={i === 0 ? "start" : i === pts.length - 1 ? "end" : "middle"}
            >
              {p.label}
            </text>
          ) : null
        )}
      </svg>
      <div className={"trend-tip" + (tip ? " show" : "")} style={tip ? { left: `${tip.left}%`, top: `${tip.top}px` } : undefined}>
        {tip && (
          <>
            <div className="t-m">{tip.m}</div>
            {tip.v}
          </>
        )}
      </div>
    </div>
  );
}

/* ---------------------------------- Donut ---------------------------------- */
export function Donut({ accounts, centerVal }: { accounts: Account[]; centerVal: number }) {
  const slices = assetAllocation(accounts);
  const total = slices.reduce((s, x) => s + x.value, 0);
  if (total <= 0) {
    return (
      <p className="muted" style={{ padding: "12px 0" }}>
        Add some assets to see how they&apos;re spread.
      </p>
    );
  }
  const R = 58, sw = 18, C = 2 * Math.PI * R, cx = 70, cy = 70;
  const lens = slices.map((s) => (s.value / total) * C);
  const arcs = slices.map((s, idx) => {
    const len = lens[idx];
    const off = lens.slice(0, idx).reduce((a, b) => a + b, 0);
    return (
      <circle
        key={idx}
        cx={cx}
        cy={cy}
        r={R}
        fill="none"
        stroke={s.color}
        strokeWidth={sw}
        strokeDasharray={`${len.toFixed(2)} ${(C - len).toFixed(2)}`}
        strokeDashoffset={(-off).toFixed(2)}
        transform={`rotate(-90 ${cx} ${cy})`}
      />
    );
  });
  return (
    <div className="donut-wrap">
      <svg className="donut-svg" width="140" height="140" viewBox="0 0 140 140">
        {arcs}
        <text x="70" y="64" textAnchor="middle" fontSize="10" fill="var(--text-3)">Net worth</text>
        <text x="70" y="80" textAnchor="middle" fontSize="15" fontWeight="660" fill="var(--text)" className="num">
          {fmtCompact(centerVal)}
        </text>
      </svg>
      <div className="legend">
        {slices.map((s, i) => (
          <div className="legend-item" key={i}>
            <span className="dot" style={{ background: s.color }} />
            <span className="nm">{s.label}</span>
            <span className="pc">{Math.round((s.value / total) * 100)}%</span>
          </div>
        ))}
      </div>
    </div>
  );
}

/* ------------------------------ Cashflow chart ----------------------------- */
export function CashflowChart({ snaps }: { snaps: Snapshot[] }) {
  const months = snaps.map((s) => s.month);
  const inc = months.map((mk) => sumKind(txForMonth(mk), "income"));
  const spd = months.map((mk) => sumKind(txForMonth(mk), "expense"));
  const net = months.map((_, i) => inc[i] - spd[i]);
  const W = 900, H = 190, padL = 8, padR = 8, padT = 16, padB = 26;
  const all = net.concat([0]);
  let min = Math.min(...all), max = Math.max(...all);
  if (min === max) { min -= 1; max += 1; }
  const range = max - min, pad = range * 0.16;
  min -= pad; max += pad;
  const X = (i: number) => padL + (months.length > 1 ? i / (months.length - 1) : 0) * (W - padL - padR);
  const Y = (v: number) => padT + (1 - (v - min) / (max - min)) * (H - padT - padB);
  const zeroY = Y(0).toFixed(1);
  const step = Math.ceil(months.length / 5);
  return (
    <svg viewBox={`0 0 ${W} ${H}`} width="100%" height={H} preserveAspectRatio="none" style={{ display: "block" }}>
      <line x1={padL} y1={zeroY} x2={W - padR} y2={zeroY} stroke="var(--divider-2)" strokeWidth="1" />
      <path d={linePath(net, X, Y)} fill="none" stroke="var(--accent)" strokeWidth="2.4" strokeLinecap="round" strokeLinejoin="round" />
      {net.map((v, i) => (
        <circle key={i} cx={X(i).toFixed(1)} cy={Y(v).toFixed(1)} r="2.6" fill="var(--surface)" stroke={v >= 0 ? "var(--gain)" : "var(--decline)"} strokeWidth="2" />
      ))}
      {months.map((mk, i) =>
        i % step === 0 || i === months.length - 1 ? (
          <text key={"t" + i} x={X(i).toFixed(1)} y={H - 7} fill="var(--text-3)" fontSize="11" textAnchor={i === 0 ? "start" : i === months.length - 1 ? "end" : "middle"}>
            {monthLabel(mk)}
          </text>
        ) : null
      )}
    </svg>
  );
}

/* --------------------- Net worth + 3-month moving average ------------------ */
export function MovingAvgChart({ snaps }: { snaps: Snapshot[] }) {
  const nw = snaps.map((s) => s.netWorth);
  const ma = movingAvg(nw, 3);
  const W = 900, H = 200, padL = 8, padR = 8, padT = 18, padB = 26;
  const all = nw.concat(ma);
  let min = Math.min(...all), max = Math.max(...all);
  if (min === max) { min -= 1; max += 1; }
  const range = max - min, pad = range * 0.18;
  min -= pad; max += pad;
  const X = (i: number) => padL + (i / (nw.length - 1)) * (W - padL - padR);
  const Y = (v: number) => padT + (1 - (v - min) / (max - min)) * (H - padT - padB);
  const step = Math.ceil(snaps.length / 5);
  return (
    <svg viewBox={`0 0 ${W} ${H}`} width="100%" height={H} preserveAspectRatio="none" style={{ display: "block" }}>
      <path d={linePath(nw, X, Y)} fill="none" stroke="var(--accent)" strokeWidth="2.4" strokeLinecap="round" strokeLinejoin="round" />
      <path d={linePath(ma, X, Y)} fill="none" stroke="var(--text-3)" strokeWidth="1.6" strokeDasharray="5 4" strokeLinecap="round" />
      {snaps.map((s, i) =>
        i % step === 0 || i === snaps.length - 1 ? (
          <text key={"t" + i} x={X(i).toFixed(1)} y={H - 7} fill="var(--text-3)" fontSize="11" textAnchor={i === 0 ? "start" : i === snaps.length - 1 ? "end" : "middle"}>
            {monthLabel(s.month)}
          </text>
        ) : null
      )}
    </svg>
  );
}

/* -------------------------------- Sparkline -------------------------------- */
export function Sparkline({ vals, color }: { vals: number[]; color: string }) {
  if (vals.length < 2) return null;
  const W = 300, H = 44;
  let min = Math.min(...vals), max = Math.max(...vals);
  if (min === max) { min -= 1; max += 1; }
  const X = (i: number) => (i / (vals.length - 1)) * W;
  const Y = (v: number) => 4 + (1 - (v - min) / (max - min)) * (H - 8);
  return (
    <svg viewBox={`0 0 ${W} ${H}`} width="100%" height={H} preserveAspectRatio="none" style={{ display: "block", marginTop: 14 }}>
      <path d={linePath(vals, X, Y)} fill="none" stroke={color} strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" />
    </svg>
  );
}
