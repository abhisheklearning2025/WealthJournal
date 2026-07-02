"use client";

import { useMemo, useRef, useState } from "react";
import { useStore } from "@/lib/store";
import { useAppState, useUI } from "./ctx";
import { CATS } from "@/lib/constants";
import { totals, derivedReceivable, derivedPayable } from "@/lib/compute";
import { money, parseNum } from "@/lib/format";
import { EmptyState, Icon, ViewTitle } from "./ui";

export default function Checkin() {
  const state = useAppState();
  const ui = useUI();
  const saveCheckin = useStore((s) => s.saveCheckinSnapshot);

  const ordered = useMemo(
    () => [...state.accounts].sort((a, b) => (a.type === b.type ? 0 : a.type === "asset" ? -1 : 1)),
    [state.accounts]
  );

  const [values, setValues] = useState<Record<string, string>>(() => {
    const v: Record<string, string> = {};
    for (const a of state.accounts) v[a.id] = String(a.currentValue);
    return v;
  });
  const [note, setNote] = useState("");
  const inputs = useRef<(HTMLInputElement | null)[]>([]);

  if (state.accounts.length === 0) {
    return (
      <>
        <ViewTitle title="Monthly check-in" />
        <EmptyState
          title="Nothing to check in yet"
          body="Add a few accounts first, then come back for your 5-minute monthly update."
          cta="Add account"
          onCta={() => ui.openAccountModal()}
        />
      </>
    );
  }

  let A = 0, L = 0;
  for (const a of state.accounts) {
    const v = parseNum(values[a.id]);
    if (a.type === "asset") A += v; else L += v;
  }
  A += derivedReceivable();
  L += derivedPayable();
  const projected = A - L;
  const prevNW = totals(state.accounts).netWorth;
  const ch = projected - prevNW;

  let curType: string | null = null;
  const rows: React.ReactNode[] = [];
  let idx = 0;
  for (const a of ordered) {
    if (a.type !== curType) {
      curType = a.type;
      rows.push(
        <div className="cat-head" style={{ padding: "16px 16px 6px", color: "var(--text-2)" }} key={"h" + a.type}>
          {a.type === "asset" ? "Assets" : "Liabilities"}
        </div>
      );
    }
    const c = CATS[a.category];
    const d = parseNum(values[a.id]) - a.currentValue;
    const myIdx = idx++;
    rows.push(
      <div className="ci-row" key={a.id}>
        <span className="acct-dot" style={{ background: c.color + "1f" }}>
          <i style={{ background: c.color, width: 9, height: 9, borderRadius: "50%", display: "block" }} />
        </span>
        <div style={{ flex: 1, minWidth: 0 }}>
          <div className="acct-name">{a.name}</div>
          <div className="acct-meta">{c.label}</div>
        </div>
        <div className="ci-prev">was<br />{money(a.currentValue)}</div>
        <div>
          <input
            ref={(el) => { inputs.current[myIdx] = el; }}
            className="ci-input num"
            inputMode="numeric"
            value={values[a.id]}
            aria-label={`New value for ${a.name}`}
            onFocus={(e) => e.target.select()}
            onChange={(e) => setValues((v) => ({ ...v, [a.id]: e.target.value }))}
            onKeyDown={(e) => {
              if (e.key === "Enter") {
                e.preventDefault();
                const n = inputs.current[myIdx + 1];
                if (n) n.focus(); else (e.target as HTMLInputElement).blur();
              }
            }}
          />
          <div className={"ci-delta" + (Math.abs(d) < 1 ? "" : d > 0 ? " up" : " down")}>
            {Math.abs(d) < 1 ? "" : (d > 0 ? "+" : "−") + money(Math.abs(d))}
          </div>
        </div>
      </div>
    );
  }

  return (
    <>
      <ViewTitle title="Monthly check-in" sub="Update each balance — tab through, press Enter to advance. Takes about five minutes." />
      <div className="card" style={{ padding: "6px 0" }}>{rows}</div>
      <div className="field" style={{ marginTop: 18 }}>
        <label htmlFor="ciNote">What changed this month? <span className="muted-2" style={{ fontWeight: 400 }}>(optional)</span></label>
        <input className="input" id="ciNote" maxLength={140} placeholder="e.g. Diwali bonus, paid extra on the home loan…" value={note} onChange={(e) => setNote(e.target.value)} />
      </div>
      <div className="ci-footer">
        <div className="ci-foot-grid">
          <div className="ci-total">
            <div className="l">Projected net worth</div>
            <div className="v num">{money(projected)}</div>
          </div>
          <div>
            {Math.abs(ch) < 1 ? (
              <span className="chip flat">No change</span>
            ) : (
              <span className={`chip ${ch > 0 ? "up" : "down"}`}>{ch > 0 ? "▲" : "▼"} {money(Math.abs(ch))}</span>
            )}
          </div>
          <button
            className="btn primary lg"
            onClick={() => {
              saveCheckin(values, note);
              ui.toast("Check-in saved · snapshot added");
              ui.go("dashboard");
            }}
          >
            <Icon name="check" /> Save check-in
          </button>
        </div>
      </div>
    </>
  );
}
