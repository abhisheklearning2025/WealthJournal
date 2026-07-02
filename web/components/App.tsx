"use client";

import { useCallback, useEffect, useRef, useState } from "react";
import { useStore } from "@/lib/store";
import { VIEWS } from "@/lib/constants";
import { useFocusTrap } from "@/lib/useFocusTrap";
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
  const [scrimOpen, setScrimOpen] = useState(false);
  const [toastMsg, setToastMsg] = useState<string | null>(null);
  const toastTimer = useRef<ReturnType<typeof setTimeout> | null>(null);

  const state = useAppState();
  const hydrated = useStore((s) => s.hydrated);
  const corrupted = useStore((s) => s.corrupted);
  const saveError = useStore((s) => s.saveError);
  const setSetting = useStore((s) => s.setSetting);

  const trapRef = useFocusTrap<HTMLDivElement>(!!modal.kind);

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

  useEffect(() => {
    if (!hydrated || !corrupted) return;
    const id = setTimeout(() => {
      toast("Your saved data looked corrupted, so we started fresh from demo data. The old file was kept as a backup.");
    }, 0);
    return () => clearTimeout(id);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [hydrated, corrupted]);

  const closeModal = useCallback(() => setModal({ kind: null }), []);

  const go = useCallback((v: string) => {
    setView(v);
    setModal({ kind: null });
    window.scrollTo(0, 0);
  }, []);

  useEffect(() => {
    if (!modal.kind) {
      const id = setTimeout(() => setScrimOpen(false), 0);
      return () => clearTimeout(id);
    }
    const id = requestAnimationFrame(() => setScrimOpen(true));
    return () => cancelAnimationFrame(id);
  }, [modal.kind]);

  useEffect(() => {
    if (!modal.kind) return;
    const onKey = (e: KeyboardEvent) => {
      if (e.key === "Escape") closeModal();
    };
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  }, [modal.kind, closeModal]);

  if (!hydrated) {
    return (
      <header className="topbar">
        <div className="topbar-inner">
          <div className="brand">
            <span className="mark" />
            <span>Net Worth</span>
          </div>
        </div>
      </header>
    );
  }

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
    openEditTxModal: (id) => setModal({ kind: "tx", editingTxId: id }),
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

      {saveError && (
        <div style={{ maxWidth: "var(--maxw)", margin: "0 auto", padding: "14px 20px 0" }}>
          <div className="banner" role="alert" style={{ background: "var(--decline-soft)", borderColor: "color-mix(in srgb, var(--decline) 30%, transparent)", marginTop: 0 }}>
            <div className="bd">
              <b style={{ color: "var(--decline)" }}>Your last change couldn&apos;t be saved.</b>
              <p>Local storage may be full or unavailable — export a backup from Settings and free up space.</p>
            </div>
          </div>
        </div>
      )}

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
          className={"scrim" + (scrimOpen ? " open" : "")}
          ref={trapRef}
          onMouseDown={(e) => {
            if (e.target === e.currentTarget) closeModal();
          }}
        >
          {modal.kind === "account" ? (
            <AccountModal editingId={modal.editingId ?? null} onClose={closeModal} />
          ) : (
            <TxModal
              initialType={modal.txType || "expense"}
              initialLoanId={modal.loanId}
              editingTxId={modal.editingTxId ?? null}
              onClose={closeModal}
            />
          )}
        </div>
      )}

      <div className={"toast" + (toastMsg ? " show" : "")} role="status" aria-live="polite">{toastMsg}</div>
    </UIContext.Provider>
  );
}
