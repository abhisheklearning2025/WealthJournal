"use client";

import { useStore } from "@/lib/store";
import { useAppState, useUI } from "./ctx";
import { TXCAT } from "@/lib/constants";
import {
  sumKind,
  peopleLedger,
  derivedReceivable,
  derivedPayable,
  loansBy,
  loanOutstandingAt,
  loanRepaidTotal,
  accName,
  type Person,
} from "@/lib/compute";
import { money, fmt, fmtDate, signFull, dcls, monthLabel, txCatLabel, txCatColor } from "@/lib/format";
import { EmptyState, Icon, ViewTitle } from "./ui";
import type { Tx, TxFilter } from "@/types";

/* ------------------------------- helpers ------------------------------- */
function applyFilter(transactions: Tx[], f: TxFilter): Tx[] {
  const list = transactions.filter((t) => {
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

function TxRow({ t }: { t: Tx }) {
  const deleteTx = useStore((s) => s.deleteTx);
  const ui = useUI();
  const col = txCatColor(t.category);
  const exp = t.kind === "expense";
  const sub = [txCatLabel(t.category), t.counterparty, t.account ? accName(t.account) : ""].filter(Boolean).join(" · ");
  const label = t.description || txCatLabel(t.category);
  const openEdit = () => ui.openEditTxModal(t.id);
  return (
    <div
      className="tx-row"
      role="button"
      tabIndex={0}
      style={{ cursor: "pointer" }}
      onClick={openEdit}
      onKeyDown={(e) => {
        if (e.key === "Enter" || e.key === " ") {
          e.preventDefault();
          openEdit();
        }
      }}
      aria-label={`Edit transaction: ${label}`}
    >
      <span className="acct-dot" style={{ background: col + "1f" }}>
        <i style={{ background: col, width: 9, height: 9, borderRadius: "50%", display: "block" }} />
      </span>
      <div className="acct-main">
        <div className="acct-name">{label}</div>
        <div className="acct-meta"><span>{fmtDate(t.date)} · {sub}</span></div>
      </div>
      <div className="num" style={{ fontWeight: 600, whiteSpace: "nowrap", color: exp ? "var(--text)" : "var(--gain)" }}>
        {exp ? "−" : "+"}{money(t.amount)}
      </div>
      <button
        className="mini-btn"
        title="Delete"
        aria-label="Delete transaction"
        onClick={(e) => {
          e.stopPropagation();
          if (window.confirm("Delete this transaction? This can't be undone.")) {
            deleteTx(t.id);
            ui.toast("Transaction removed");
          }
        }}
      >
        <Icon name="trash" />
      </button>
    </div>
  );
}

function LogView() {
  const state = useAppState();
  const ui = useUI();
  const f = ui.txFilter;
  const setF = ui.setTxFilter;
  const people = [...new Set((state.transactions || []).map((t) => t.counterparty).filter(Boolean))].sort();
  const catOpts: [string, string][] = [["all", "All categories"], ...Object.keys(TXCAT).map((k) => [k, txCatLabel(k)] as [string, string])];
  const hasFilter = !!(f.q || f.kind !== "all" || f.cat !== "all" || f.person !== "all" || f.from || f.to);

  const list = applyFilter(state.transactions || [], f);
  const spent = sumKind(list, "expense");
  const recv = sumKind(list, "income");

  const groups: Record<string, Tx[]> = {};
  for (const t of list) {
    const mk = t.date.slice(0, 7);
    (groups[mk] = groups[mk] || []).push(t);
  }

  const selStyle = { minHeight: 40, padding: "8px 10px", fontSize: 13.5, width: "auto" } as const;

  return (
    <>
      <div className="card tight" style={{ marginBottom: 14 }}>
        <div className="filter-bar">
          <div className="search-wrap">
            <Icon name="search" />
            <input placeholder="Search reason, person, category…" value={f.q} onChange={(e) => setF({ ...f, q: e.target.value })} />
          </div>
          <select className="input" style={selStyle} value={f.kind} onChange={(e) => setF({ ...f, kind: e.target.value })}>
            <option value="all">All types</option>
            <option value="expense">Spent</option>
            <option value="income">Received</option>
          </select>
          <select className="input" style={selStyle} value={f.cat} onChange={(e) => setF({ ...f, cat: e.target.value })}>
            {catOpts.map(([v, l]) => <option key={v} value={v}>{l}</option>)}
          </select>
          <select className="input" style={selStyle} value={f.person} onChange={(e) => setF({ ...f, person: e.target.value })}>
            <option value="all">Anyone</option>
            {people.map((p) => <option key={p} value={p}>{p}</option>)}
          </select>
          <input type="date" className="input" style={selStyle} title="From" value={f.from} onChange={(e) => setF({ ...f, from: e.target.value })} />
          <input type="date" className="input" style={selStyle} title="To" value={f.to} onChange={(e) => setF({ ...f, to: e.target.value })} />
          {hasFilter && (
            <button className="btn ghost" style={{ minHeight: 40, padding: "8px 12px", fontSize: 13 }} onClick={() => setF({ kind: "all", cat: "all", person: "all", q: "", from: "", to: "" })}>Clear</button>
          )}
        </div>
      </div>

      <div>
        <div className="run-totals">
          <div><span className="l">Received</span><span className="v pos">{fmt(recv)}</span></div>
          <div><span className="l">Spent</span><span className="v">{fmt(spent)}</span></div>
          <div><span className="l">Net</span><span className={`v ${dcls(recv - spent)}`}>{signFull(recv - spent)}</span></div>
          <div className="ct"><span className="l">{list.length} {list.length === 1 ? "entry" : "entries"}</span></div>
        </div>
        {list.length === 0 ? (
          <div className="card"><p className="muted" style={{ textAlign: "center", padding: "26px 0" }}>No transactions match these filters.</p></div>
        ) : (
          Object.keys(groups).sort().reverse().map((mk) => {
            const g = groups[mk];
            const mSpent = sumKind(g, "expense");
            const mRecv = sumKind(g, "income");
            return (
              <div key={mk}>
                <div className="cat-head" style={{ color: "var(--text-3)", padding: "18px 4px 8px", display: "flex", justifyContent: "space-between" }}>
                  <span>{monthLabel(mk)}</span>
                  <span style={{ textTransform: "none", letterSpacing: 0, fontWeight: 500 }}>
                    <span className="pos">+{money(mRecv)}</span> · −{money(mSpent)}
                  </span>
                </div>
                <div className="card" style={{ padding: "4px 0" }}>{g.map((t) => <TxRow key={t.id} t={t} />)}</div>
              </div>
            );
          })
        )}
      </div>
    </>
  );
}

function PersonCard({ p }: { p: Person }) {
  const ui = useUI();
  const settle = useStore((s) => s.settleLoanFull);
  const open = p.loans.filter((l) => loanOutstandingAt(l) > 0).sort((a, b) => (a.date < b.date ? 1 : -1));
  const settled = p.loans
    .filter((l) => loanOutstandingAt(l) <= 0)
    .sort((a, b) => ((a.settledDate || "") < (b.settledDate || "") ? 1 : -1));
  let netLabel: string, netCls: string;
  if (Math.abs(p.net) < 1) { netLabel = "Settled up"; netCls = "muted"; }
  else if (p.net > 0) { netLabel = `owes you ${fmt(p.net)}`; netCls = "pos"; }
  else { netLabel = `you owe ${fmt(Math.abs(p.net))}`; netCls = "neg"; }

  return (
    <div className="card" style={{ padding: 0, marginBottom: 12, overflow: "hidden" }}>
      <div className="person-head">
        <div className="person-ava">{(p.name || "?").slice(0, 1).toUpperCase()}</div>
        <div style={{ flex: 1, minWidth: 0 }}>
          <div className="acct-name" style={{ fontSize: 15.5 }}>{p.name}</div>
          <div className="acct-meta"><span className={netCls} style={{ fontWeight: 550 }}>{netLabel}</span></div>
        </div>
      </div>
      {open.length ? (
        open.map((l) => {
          const out = loanOutstandingAt(l);
          const repaid = loanRepaidTotal(l);
          return (
            <div className="loan-item" key={l.id}>
              <div style={{ flex: 1, minWidth: 0 }}>
                <div className="acct-name">
                  {l.direction === "lent" ? "You lent" : "You borrowed"} {money(l.amount)}{l.reason ? ` · ${l.reason}` : ""}
                </div>
                <div className="acct-meta">
                  <span>{fmtDate(l.date)}{repaid > 0 ? ` · ${money(repaid)} repaid${l.status === "partial" ? " (partial)" : ""}` : ""} · {money(out)} open</span>
                </div>
              </div>
              <div className="loan-actions">
                <button className="mini-btn text" onClick={() => ui.openTxModal("repayment", l.id)}>Record repayment</button>
                <button
                  className="mini-btn text"
                  style={{ color: "var(--gain)" }}
                  onClick={() => {
                    if (window.confirm(`Mark this fully settled? Records a ${fmt(out)} repayment on ${l.counterparty}'s ledger.`)) {
                      settle(l.id);
                      ui.toast("Settled up");
                    }
                  }}
                >
                  Settle
                </button>
              </div>
            </div>
          );
        })
      ) : (
        <div className="acct-meta" style={{ padding: "4px 16px 12px" }}>All settled — nothing open.</div>
      )}
      {settled.length > 0 && (
        <div className="acct-meta" style={{ padding: "10px 16px 4px" }}>
          {settled.length} settled {settled.length === 1 ? "item" : "items"}
          {settled[0].settledDate ? ` · last on ${fmtDate(settled[0].settledDate)}` : ""}
        </div>
      )}
    </div>
  );
}

function PeopleView() {
  const ui = useUI();
  useAppState();
  const people = peopleLedger();
  const recv = derivedReceivable();
  const pay = derivedPayable();
  return (
    <>
      <div className="grid2" style={{ marginBottom: 6 }}>
        <div className="card tile">
          <div className="tile-l">Owed to you</div>
          <div className="tile-v pos">{fmt(recv)}</div>
          <div className="tile-s">{loansBy("lent").filter((l) => loanOutstandingAt(l) > 0).length} open · receivable</div>
        </div>
        <div className="card tile">
          <div className="tile-l">You owe</div>
          <div className="tile-v">{fmt(pay)}</div>
          <div className="tile-s">{loansBy("borrowed").filter((l) => loanOutstandingAt(l) > 0).length} open · payable</div>
        </div>
      </div>
      {people.length === 0 ? (
        <EmptyState
          title="No one's in your udhaar book yet"
          body="Record money you've lent or borrowed and it'll appear here, person by person."
          cta="Record a loan"
          onCta={() => ui.openTxModal("lent")}
          icon="people"
        />
      ) : (
        <>
          <div style={{ display: "flex", gap: 10, margin: "16px 0 4px", flexWrap: "wrap" }}>
            <button className="btn" onClick={() => ui.openTxModal("lent")}><Icon name="plus" /> Lent to someone</button>
            <button className="btn" onClick={() => ui.openTxModal("borrowed")}><Icon name="plus" /> Borrowed from someone</button>
          </div>
          {people.map((p) => <PersonCard key={p.name} p={p} />)}
        </>
      )}
    </>
  );
}

export default function Transactions() {
  const state = useAppState();
  const ui = useUI();
  const hasAny = (state.transactions || []).length > 0 || (state.loans || []).length > 0;

  const header = (
    <>
      <ViewTitle title="Transactions" sub="A calm log of money in, money out, and what's lent or borrowed — informational, never a budget." />
      <div style={{ display: "flex", gap: 10, alignItems: "center", flexWrap: "wrap", marginBottom: 16 }}>
        <button className="btn primary" onClick={() => ui.openTxModal("expense")}><Icon name="plus" /> Quick add</button>
        <div className="seg" style={{ marginLeft: "auto" }}>
          <button className={ui.txSub === "log" ? "active" : ""} onClick={() => ui.setTxSub("log")}>Log</button>
          <button className={ui.txSub === "people" ? "active" : ""} onClick={() => ui.setTxSub("people")}>Lent &amp; Borrowed</button>
        </div>
      </div>
    </>
  );

  if (!hasAny) {
    return (
      <>
        {header}
        <EmptyState
          title="Log a transaction to see your spending trends"
          body="Add your first expense, income, or a loan to a friend. It stays a quiet record — no budgets, no limits."
          cta="Quick add"
          onCta={() => ui.openTxModal("expense")}
        />
      </>
    );
  }

  return (
    <>
      {header}
      {ui.txSub === "people" ? <PeopleView /> : <LogView />}
    </>
  );
}
