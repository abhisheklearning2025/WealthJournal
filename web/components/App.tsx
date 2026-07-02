"use client";

import { useCallback, useEffect, useRef, useState } from "react";
import { useStore } from "@/lib/store";
import { VIEWS } from "@/lib/constants";
import { UIContext, useAppState, type ModalState, type UICtx } from "./ctx";
import { Icon } from "./ui";
import Dashboard from "./Dashboard";
import Accounts from "./Accounts";
import Checkin from "./Checkin";
import Transactions from "./Transactions";
import Trends from "./Trends";
import Settings from "./Settings";
import AccountModal from "./AccountModal";
import TxModal from "./TxModal";
import type { TxFilter } from "@/types";

const emptyFilter = (): TxFilter => ({ kind: "all", cat: "all", person: "all", q: "", from: "", to: "" });

const TAB_ICON: Record<string, Parameters<typeof Icon>[0]["name"]> = {
  dashboard: "home",
  accounts: "list",
  txns: "swap",
  checkin: "check",
  trends: "hist",
  settings: "cog",
};

export default function App() {
  const [view, setView] = useState("dashboard");
  const [trendMode, setTrendMode] = useState<"with" | "without">("with");
  const [trendsPeriod, setTrendsPeriod] = useState("monthly");
  const [txSub, setTxSub] = useState("log");
  const [txFilter, setTxFilter] = useState<TxFilter>(emptyFilter());
  const [modal, setModal] = useState<ModalState>({ kind: null });
  const [toastMsg, setToastMsg] = useState<string | null>(null);
  const toastTimer = useRef<ReturnType<typeof setTimeout> | null>(null);

  const state = useAppState();
  const hydrated = useStore((s) => s.hydrated);
  const setSetting = useStore((s) => s.setSetting);

  useEffect(() => {
    if (!useStore.getState().hydrated) useStore.getState().hydrate();
  }, []);

  useEffect(() => {
    if (hydrated) document.documentElement.setAttribute("data-theme", state.settings.theme);
  }, [hydrated, state.settings.theme]);

  const toast = useCallback((msg: string) => {
    setToastMsg(msg);
    if (toastTimer.current) clearTimeout(toastTimer.current);
    toastTimer.current = setTimeout(() => setToastMsg(null), 1900);
  }, []);

  const closeModal = useCallback(() => setModal({ kind: null }), []);

  const go = useCallback((v: string) => {
    setView(v);
    setModal({ kind: null });
    window.scrollTo(0, 0);
  }, []);

  useEffect(() => {
    if (!modal.kind) return;
    const onKey = (e: KeyboardEvent) => {
      if (e.key === "Escape") closeModal();
    };
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  }, [modal.kind, closeModal]);

  if (!hydrated) return null;

  const ui: UICtx = {
    view,
    go,
    trendMode,
    setTrendMode,
    trendsPeriod,
    setTrendsPeriod,
    txSub,
    setTxSub,
    txFilter,
    setTxFilter,
    openAccountModal: (id) => setModal({ kind: "account", editingId: id ?? null }),
    openTxModal: (type, loanId) => setModal({ kind: "tx", txType: type, loanId }),
    closeModal,
    toast,
  };

  const dark = state.settings.theme === "dark";

  let screen: React.ReactNode = null;
  if (view === "dashboard") screen = <Dashboard />;
  else if (view === "accounts") screen = <Accounts />;
  else if (view === "txns") screen = <Transactions />;
  else if (view === "checkin") screen = <Checkin />;
  else if (view === "trends") screen = <Trends />;
  else if (view === "settings") screen = <Settings />;

  return (
    <UIContext.Provider value={ui}>
      <header className="topbar">
        <div className="topbar-inner">
          <div className="brand">
            <span className="mark" />
            <span>Net Worth</span>
          </div>
          <nav className="nav">
            {VIEWS.map((v) => (
              <button key={v.id} className={view === v.id ? "active" : ""} onClick={() => go(v.id)}>
                {v.label}
              </button>
            ))}
          </nav>
          <button
            className="icon-btn"
            title="Toggle theme"
            aria-label="Toggle theme"
            onClick={() => setSetting("theme", dark ? "light" : "dark")}
          >
            <Icon name={dark ? "sun" : "moon"} />
          </button>
        </div>
      </header>

      <main className="app">{screen}</main>

      <nav className="tabbar">
        {VIEWS.map((v) => (
          <button key={v.id} className={view === v.id ? "active" : ""} onClick={() => go(v.id)}>
            <Icon name={TAB_ICON[v.id]} />
            <span>{v.label}</span>
          </button>
        ))}
      </nav>

      {modal.kind && (
        <div
          className="scrim open"
          onMouseDown={(e) => {
            if (e.target === e.currentTarget) closeModal();
          }}
        >
          {modal.kind === "account" ? (
            <AccountModal editingId={modal.editingId ?? null} onClose={closeModal} />
          ) : (
            <TxModal initialType={modal.txType || "expense"} initialLoanId={modal.loanId} onClose={closeModal} />
          )}
        </div>
      )}

      <div className={"toast" + (toastMsg ? " show" : "")}>{toastMsg}</div>
    </UIContext.Provider>
  );
}
