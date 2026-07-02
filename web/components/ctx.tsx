"use client";

import { createContext, useContext } from "react";
import { useStore } from "@/lib/store";
import { RT } from "@/lib/rt";
import type { AppState, TxFilter } from "@/types";

export interface ModalState {
  kind: "account" | "tx" | null;
  editingId?: string | null;
  txType?: string;
  loanId?: string;
  editingTxId?: string | null;
}

export interface UICtx {
  view: string;
  go: (v: string) => void;
  trendMode: "with" | "without";
  setTrendMode: (m: "with" | "without") => void;
  trendsPeriod: string;
  setTrendsPeriod: (p: string) => void;
  txSub: string;
  setTxSub: (s: string) => void;
  txFilter: TxFilter;
  setTxFilter: (f: TxFilter) => void;
  openAccountModal: (id?: string | null) => void;
  openTxModal: (type: string, loanId?: string) => void;
  openEditTxModal: (id: string) => void;
  closeModal: () => void;
  toast: (msg: string) => void;
}

export const UIContext = createContext<UICtx | null>(null);

export function useUI(): UICtx {
  const ctx = useContext(UIContext);
  if (!ctx) throw new Error("useUI must be used within <App>");
  return ctx;
}

/** Subscribe to store revisions and return the canonical, in-place state. */
export function useAppState(): AppState {
  useStore((s) => s.rev);
  return RT.state;
}
