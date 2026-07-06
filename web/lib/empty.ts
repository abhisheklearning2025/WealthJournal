import { todayISO } from "./format";
import type { AppState } from "@/types";

/** A brand-new, completely empty AppState. New users start here — no sample
 *  data. Charts, totals and every section render their own empty-state
 *  prompts until the user adds their first real entry. Sample/demo data is
 *  opt-in only (see `seed()` + the "Explore with sample data" action). */
export function emptyState(): AppState {
  return {
    accounts: [],
    snapshots: [],
    transactions: [],
    loans: [],
    settings: { reminderDay: 1, theme: "light", compactNumbers: false },
    lastCheckIn: null,
    bannerDismissed: null,
    meta: { created: todayISO(), seeded: false },
  };
}
