"use client";

import { useState } from "react";
import { useStore } from "@/lib/store";
import { useAppState, useUI } from "./ctx";
import { EXPENSE_CATS, INCOME_CATS } from "@/lib/constants";
import { openLoans, loanOutstandingAt, findLoan } from "@/lib/compute";
import { recomputeLoan } from "@/lib/compute";
import { uid, todayISO, parseNum, txCatLabel, fmt, money } from "@/lib/format";

const TX_TYPES: [string, string][] = [
  ["expense", "Spent"],
  ["income", "Received"],
  ["lent", "Lent"],
  ["borrowed", "Borrowed"],
  ["repayment", "Repayment"],
];

export default function TxModal({ initialType, initialLoanId, onClose }: { initialType: string; initialLoanId?: string; onClose: () => void }) {
  const ui = useUI();
  const state = useAppState();
  const addTx = useStore((s) => s.addTx);
  const addLoan = useStore((s) => s.addLoan);
  const addRepayment = useStore((s) => s.addRepayment);

  const [type, setType] = useState(initialType);
  const [amount, setAmount] = useState("");
  const [category, setCategory] = useState(EXPENSE_CATS[0]);
  const [custom, setCustom] = useState("");
  const [description, setDescription] = useState("");
  const [date, setDate] = useState(todayISO());
  const [party, setParty] = useState("");
  const [account, setAccount] = useState("");
  const [reason, setReason] = useState("");
  const [notes, setNotes] = useState("");
  const [loanId, setLoanId] = useState(initialLoanId || "");
  const [note, setNote] = useState("");
  const [err, setErr] = useState("");

  const open = openLoans();
  const catList = type === "expense" ? EXPENSE_CATS : INCOME_CATS;

  function switchType(t: string) {
    setType(t);
    setErr("");
    setCategory((t === "expense" ? EXPENSE_CATS : INCOME_CATS)[0]);
  }

  function save() {
    if (type === "repayment") {
      const loan = findLoan(loanId);
      if (!loan) return setErr("Pick a loan.");
      let amt = parseNum(amount);
      const out = loanOutstandingAt(loan);
      if (!(amt > 0)) return setErr("Enter an amount greater than zero.");
      if (amt > out) amt = out;
      addRepayment(loan.id, { date: date || todayISO(), amount: amt, note: note.trim() });
      ui.toast(amt >= out ? "Loan settled" : "Repayment recorded");
      return onClose();
    }
    if (type === "lent" || type === "borrowed") {
      const nm = party.trim();
      const amt = parseNum(amount);
      if (!nm) return setErr("Please enter a name.");
      if (!(amt > 0)) return setErr("Enter an amount greater than zero.");
      const loan = recomputeLoan({
        id: uid(),
        date: date || todayISO(),
        direction: type,
        counterparty: nm,
        amount: amt,
        reason: reason.trim(),
        repayments: [],
        notes: notes.trim(),
      });
      addLoan(loan);
      ui.toast(type === "lent" ? "Loan recorded" : "Borrowing recorded");
      return onClose();
    }
    // expense / income
    const amt = parseNum(amount);
    if (!(amt > 0)) return setErr("Enter an amount greater than zero.");
    let cat = category;
    if (cat === "__custom") cat = custom.trim().toLowerCase().replace(/\s+/g, "_") || "misc";
    addTx({
      id: uid(),
      date: date || todayISO(),
      kind: type as "expense" | "income",
      amount: amt,
      category: cat,
      description: description.trim(),
      counterparty: party.trim(),
      account,
      notes: notes.trim(),
    });
    ui.toast(type === "expense" ? "Expense logged" : "Income logged");
    onClose();
  }

  return (
    <div className="modal" role="dialog" aria-modal="true">
      <h3>Quick add</h3>
      <div className="type-toggle">
        {TX_TYPES.map(([v, l]) => (
          <button key={v} className={type === v ? "active" : ""} onClick={() => switchType(v)}>{l}</button>
        ))}
      </div>

      <div className={"err-top" + (err ? " show" : "")}>{err}</div>

      {(type === "expense" || type === "income") && (
        <>
          <Field label={type === "expense" ? "Amount spent (₹)" : "Amount received (₹)"}>
            <input className="input num" inputMode="numeric" placeholder="0" autoComplete="off" value={amount} onChange={(e) => setAmount(e.target.value)} autoFocus />
          </Field>
          <Field label="Category">
            <select className="input" value={category} onChange={(e) => setCategory(e.target.value)}>
              {catList.map((c) => <option key={c} value={c}>{txCatLabel(c)}</option>)}
              <option value="__custom">+ Custom category…</option>
            </select>
          </Field>
          {category === "__custom" && (
            <Field label="Custom category">
              <input className="input" placeholder="e.g. Festival, Pet care" autoComplete="off" value={custom} onChange={(e) => setCustom(e.target.value)} />
            </Field>
          )}
          <Field label={type === "expense" ? "What was it for?" : "Source / reason"}>
            <input className="input" placeholder={type === "expense" ? "e.g. Monthly groceries" : "e.g. October salary"} autoComplete="off" value={description} onChange={(e) => setDescription(e.target.value)} />
          </Field>
          <Field label="Date">
            <input className="input" type="date" value={date} onChange={(e) => setDate(e.target.value)} />
          </Field>
          <div className="row2">
            <Field label="Counterparty (optional)">
              <input className="input" placeholder="Who / where" autoComplete="off" value={party} onChange={(e) => setParty(e.target.value)} />
            </Field>
            <Field label="Linked account (optional)">
              <select className="input" value={account} onChange={(e) => setAccount(e.target.value)}>
                <option value="">— none —</option>
                {state.accounts.map((a) => <option key={a.id} value={a.id}>{a.name}</option>)}
              </select>
            </Field>
          </div>
          <Field label="Notes (optional)">
            <textarea className="input" maxLength={200} value={notes} onChange={(e) => setNotes(e.target.value)} />
          </Field>
          <p className="help-line">Informational only — this log doesn&apos;t change your account balances or net worth.</p>
        </>
      )}

      {(type === "lent" || type === "borrowed") && (
        <>
          <Field label={type === "lent" ? "Person you lent to" : "Person you borrowed from"}>
            <input className="input" placeholder="Name" autoComplete="off" value={party} onChange={(e) => setParty(e.target.value)} autoFocus />
          </Field>
          <Field label="Amount (₹)">
            <input className="input num" inputMode="numeric" placeholder="0" autoComplete="off" value={amount} onChange={(e) => setAmount(e.target.value)} />
          </Field>
          <Field label="Reason (optional)">
            <input className="input" placeholder={type === "lent" ? "e.g. Emergency help" : "e.g. Car down payment"} autoComplete="off" value={reason} onChange={(e) => setReason(e.target.value)} />
          </Field>
          <Field label="Date">
            <input className="input" type="date" value={date} onChange={(e) => setDate(e.target.value)} />
          </Field>
          <Field label="Notes (optional)">
            <textarea className="input" maxLength={200} value={notes} onChange={(e) => setNotes(e.target.value)} />
          </Field>
          <p className="help-line">This {type === "lent" ? "adds to “Money Lent (Receivable)”" : "adds to “Money Borrowed (Payable)”"} inside your net worth, updated automatically.</p>
        </>
      )}

      {type === "repayment" && (
        open.length === 0 ? (
          <p className="muted" style={{ padding: "14px 0" }}>No open loans to record a repayment against. Lend or borrow something first.</p>
        ) : (
          <>
            <Field label="Which loan?">
              <select className="input" value={loanId} onChange={(e) => setLoanId(e.target.value)}>
                <option value="">— select —</option>
                {open.map((l) => (
                  <option key={l.id} value={l.id}>
                    {l.direction === "lent" ? "From" : "To"} {l.counterparty} · {money(loanOutstandingAt(l))} open
                  </option>
                ))}
              </select>
            </Field>
            <Field label="Repayment amount (₹)">
              <input className="input num" inputMode="numeric" placeholder={loanId ? fmt(loanOutstandingAt(findLoan(loanId)!)) : "0"} autoComplete="off" value={amount} onChange={(e) => setAmount(e.target.value)} />
            </Field>
            <Field label="Date">
              <input className="input" type="date" value={date} onChange={(e) => setDate(e.target.value)} />
            </Field>
            <Field label="Note (optional)">
              <input className="input" placeholder="e.g. Second instalment" autoComplete="off" value={note} onChange={(e) => setNote(e.target.value)} />
            </Field>
            <p className="help-line">Reduces the outstanding balance; the derived account updates on its own.</p>
          </>
        )
      )}

      <div className="modal-actions">
        <button className="btn" onClick={onClose}>Cancel</button>
        <button className="btn primary" onClick={save}>Add</button>
      </div>
    </div>
  );
}

function Field({ label, children }: { label: string; children: React.ReactNode }) {
  return (
    <div className="field">
      <label>{label}</label>
      {children}
    </div>
  );
}
