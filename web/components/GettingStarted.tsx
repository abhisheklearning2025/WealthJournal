"use client";

import { useAppState, useUI } from "./ctx";
import { Icon } from "./ui";

/* First-run guide shown on the dashboard while the app is still empty. Since
   the app starts with no data, this orients the user across the sections and
   tells them exactly how to add their first entries. Each step reflects real
   progress (ticks once that data exists) and jumps straight to the action. */

export default function GettingStarted() {
  const state = useAppState();
  const ui = useUI();

  const hasAccounts = state.accounts.length > 0;
  const hasTx = (state.transactions || []).length > 0;
  const hasSnap = state.snapshots.length > 0;

  const steps = [
    {
      done: hasAccounts,
      title: "Add your accounts",
      body: "Everything you own and owe — bank balances, funds, gold, property, loans. WealthJournal totals it into your net worth.",
      action: "Add an account",
      onAction: () => ui.openAccountModal(),
    },
    {
      done: hasTx,
      title: "Log money in & out",
      body: "Optional, but it shows where your money actually goes each month. Add income and expenses as they happen.",
      action: "Add a transaction",
      onAction: () => ui.openTxModal("expense"),
    },
    {
      done: hasSnap,
      title: "Save a monthly check-in",
      body: "Take a snapshot of your values. Do this each month and your trend line and reports come to life.",
      action: "Start a check-in",
      onAction: () => ui.go("checkin"),
    },
  ];

  return (
    <div style={{ marginTop: 22 }}>
      <div className="card empty" style={{ paddingBottom: 30 }}>
        <div className="e-mark"><Icon name="spark" /></div>
        <h3>Let&apos;s set up your net worth</h3>
        <p>You&apos;re starting with a clean slate — nothing is filled in yet. Three quick steps and your dashboard comes alive.</p>
        <button className="btn primary lg" onClick={() => ui.openAccountModal()}>Add your first account</button>
      </div>

      <ol className="gs-steps">
        {steps.map((s, i) => (
          <li key={i} className={"gs-step" + (s.done ? " done" : "")}>
            <span className="gs-num">{s.done ? <Icon name="check" /> : i + 1}</span>
            <div className="gs-body">
              <div className="gs-title">{s.title}</div>
              <p>{s.body}</p>
              {!s.done && (
                <button className="btn" onClick={s.onAction}>{s.action}</button>
              )}
            </div>
          </li>
        ))}
      </ol>
    </div>
  );
}
