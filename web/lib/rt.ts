import type { AppState, TxFilter } from "@/types";

export interface Draft {
  values: Record<string, string | number>;
  note: string;
}

export function emptyState(): AppState {
  return {
    accounts: [],
    snapshots: [],
    transactions: [],
    loans: [],
    settings: { reminderDay: 1, theme: "light", compactNumbers: false },
    lastCheckIn: null,
    bannerDismissed: null,
    meta: { created: "" },
  };
}

/* In-memory, mutable runtime holder — mirrors the original app's globals.
   All render/compute functions read from RT; the store keeps RT.state canonical. */
export const RT: {
  state: AppState;
  view: string;
  trendMode: "with" | "without";
  trendsPeriod: string;
  checkinDraft: Draft | null;
  txSub: string;
  txFilter: TxFilter;
  txModalType: string;
  editingId: string | null;
} = {
  state: emptyState(),
  view: "dashboard",
  trendMode: "with",
  trendsPeriod: "monthly",
  checkinDraft: null,
  txSub: "log",
  txFilter: { kind: "all", cat: "all", person: "all", q: "", from: "", to: "" },
  txModalType: "expense",
  editingId: null,
};
