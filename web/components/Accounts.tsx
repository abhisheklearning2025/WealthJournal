"use client";

import { useRef, useState } from "react";
import { useStore } from "@/lib/store";
import { useAppState, useUI } from "./ctx";
import { CATS, ASSET_CATS, LIAB_CATS } from "@/lib/constants";
import { derivedReceivable, derivedPayable, loanOutstandingAt } from "@/lib/compute";
import { fmt, relDate, isStale, parseNum } from "@/lib/format";
import { EmptyState, Icon, ViewTitle } from "./ui";
import type { Account } from "@/types";

function AcctRow({ a }: { a: Account }) {
  const ui = useUI();
  const commit = useStore((s) => s.commitInlineValue);
  const markUpdated = useStore((s) => s.markUpdated);
  const [val, setVal] = useState(fmt(a.currentValue));
  const focused = useRef(false);
  const cancelled = useRef(false);
  const stale = isStale(a);
  const c = CATS[a.category];

  return (
    <div className="acct-row">
      <span className="acct-dot" style={{ background: c.color + "1f" }}>
        <i style={{ background: c.color }} />
      </span>
      <div className="acct-main">
        <div className="acct-name">{a.name}</div>
        <div className="acct-meta">
          <span>Updated {relDate(a.lastUpdated)}</span>
          {a.institution && <span>· {a.institution}</span>}
          {stale && <span className="stale">Stale</span>}
        </div>
      </div>
      <div className="acct-val">
        <input
          className="val-input num"
          inputMode="numeric"
          value={val}
          aria-label={`Value of ${a.name}`}
          onFocus={(e) => {
            focused.current = true;
            setVal(String(a.currentValue));
            requestAnimationFrame(() => e.target.select());
          }}
          onChange={(e) => setVal(e.target.value)}
          onKeyDown={(e) => {
            if (e.key === "Enter") (e.target as HTMLInputElement).blur();
            else if (e.key === "Escape") {
              cancelled.current = true;
              setVal(fmt(a.currentValue));
              (e.target as HTMLInputElement).blur();
            }
          }}
          onBlur={() => {
            focused.current = false;
            if (cancelled.current) {
              cancelled.current = false;
              return;
            }
            const nv = parseNum(val);
            if (nv !== a.currentValue) {
              commit(a.id, nv);
              ui.toast("Saved");
            }
            setVal(fmt(nv !== a.currentValue ? nv : a.currentValue));
          }}
        />
      </div>
      <div className="row-actions">
        {stale && (
          <button className="mini-btn text" title="Mark as updated" onClick={() => { markUpdated(a.id); ui.toast("Marked as updated"); }}>
            Mark updated
          </button>
        )}
        <button className="mini-btn" title="Edit" aria-label={`Edit ${a.name}`} onClick={() => ui.openAccountModal(a.id)}>
          <Icon name="edit" />
        </button>
      </div>
    </div>
  );
}

function DerivedRow({ cat, amt }: { cat: string; amt: number }) {
  const ui = useUI();
  const state = useAppState();
  const c = CATS[cat];
  const n = (state.loans || []).filter((l) => (cat === "receivable" ? l.direction === "lent" : l.direction === "borrowed") && loanOutstandingAt(l) > 0).length;
  return (
    <div className="cat-group">
      <div className="acct-row" style={{ background: "var(--surface-2)", borderStyle: "dashed" }}>
        <span className="acct-dot" style={{ background: c.color + "1f" }}>
          <i style={{ background: c.color }} />
        </span>
        <div className="acct-main">
          <div className="acct-name">{c.label}</div>
          <div className="acct-meta"><span>Auto-derived from your ledger · {n} open {n === 1 ? "item" : "items"}</span></div>
        </div>
        <div className="acct-val">
          <span className="num" style={{ fontWeight: 600, padding: "8px 10px", display: "inline-block" }}>{fmt(amt)}</span>
        </div>
        <div className="row-actions">
          <button className="mini-btn text" title="Open ledger" onClick={() => ui.go("txns")}>Ledger →</button>
        </div>
      </div>
    </div>
  );
}

function Group({ type }: { type: "asset" | "liability" }) {
  const state = useAppState();
  const cats = type === "asset" ? ASSET_CATS : LIAB_CATS;
  const present = cats.filter((c) => state.accounts.some((a) => a.category === c));
  const derivedAmt = type === "asset" ? derivedReceivable() : derivedPayable();
  const derivedCat = type === "asset" ? "receivable" : "payable";
  if (!present.length && derivedAmt <= 0) return null;
  return (
    <>
      <div className="cat-head" style={{ paddingTop: 26, color: "var(--text-2)" }}>{type === "asset" ? "Assets" : "Liabilities"}</div>
      {present.map((c) => (
        <div className="cat-group" key={c}>
          <div className="cat-head" style={{ color: "var(--text-3)", padding: "10px 4px 6px" }}>
            <span className="acct-dot" style={{ background: CATS[c].color + "22", width: 18, height: 18, borderRadius: 6 }}>
              <i style={{ background: CATS[c].color, width: 8, height: 8 }} />
            </span>
            {CATS[c].label}
          </div>
          {state.accounts.filter((a) => a.category === c).map((a) => <AcctRow key={a.id + ":" + a.currentValue} a={a} />)}
        </div>
      ))}
      {derivedAmt > 0 && <DerivedRow cat={derivedCat} amt={derivedAmt} />}
    </>
  );
}

export default function Accounts() {
  const state = useAppState();
  const ui = useUI();

  if (state.accounts.length === 0) {
    return (
      <>
        <ViewTitle title="Accounts" sub="What you own and owe — updated by hand, at your pace." />
        <EmptyState
          title="Add your first account"
          body="Start with a savings account or a loan. You can add the rest later."
          cta="Add account"
          onCta={() => ui.openAccountModal()}
        />
      </>
    );
  }

  return (
    <>
      <ViewTitle title="Accounts" sub="What you own and owe — updated by hand, at your pace." />
      <div style={{ display: "flex", gap: 10, marginBottom: 6 }}>
        <button className="btn primary" onClick={() => ui.openAccountModal()}>
          <Icon name="plus" /> Add account
        </button>
      </div>
      <Group type="asset" />
      <Group type="liability" />
    </>
  );
}
