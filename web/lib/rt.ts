import type { AppState } from "@/types";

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
   All render/compute functions read from RT; the store keeps RT.state canonical.
   (Live UI state — view/trendMode/txFilter/checkinDraft/etc. — lives in App.tsx's own
   React state, not here; keep this holder limited to the persisted app state.) */
export const RT: {
  state: AppState;
} = {
  state: emptyState(),
};
