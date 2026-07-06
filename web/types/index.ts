export type Cadence = "monthly" | "quarterly" | "biannual" | "annual";

export interface ValueHistory {
  date: string;
  value: number;
}

export interface Account {
  id: string;
  name: string;
  category: string;
  type: "asset" | "liability";
  currentValue: number;
  currency: string;
  lastUpdated: string;
  updateCadence: Cadence | string;
  isIlliquid: boolean;
  excludeFromLiquid: boolean;
  institution: string;
  notes: string;
  valueHistory: ValueHistory[];
  /** Sync metadata: full ISO timestamp of the last edit (per-record merge). */
  updatedAt?: string;
}

export interface Snapshot {
  month: string;
  date: string;
  totalAssets: number;
  totalLiabilities: number;
  netWorth: number;
  netWorthExHome: number;
  change: number;
  changePct: number;
  note: string;
  updatedAt?: string;
}

export interface Repayment {
  date: string;
  amount: number;
  note: string;
}

export interface Loan {
  id: string;
  date: string;
  direction: "lent" | "borrowed";
  counterparty: string;
  amount: number;
  reason: string;
  repayments: Repayment[];
  notes: string;
  outstandingBalance?: number;
  status?: "outstanding" | "partial" | "settled";
  settledDate?: string | null;
  updatedAt?: string;
}

export interface Tx {
  id: string;
  date: string;
  kind: "expense" | "income";
  amount: number;
  category: string;
  description: string;
  counterparty: string;
  account: string;
  notes: string;
  updatedAt?: string;
}

export interface Settings {
  reminderDay: number;
  theme: "light" | "dark";
  compactNumbers: boolean;
}

export interface AppState {
  accounts: Account[];
  snapshots: Snapshot[];
  transactions: Tx[];
  loans: Loan[];
  settings: Settings;
  lastCheckIn: string | null;
  bannerDismissed: string | null;
  meta: { created: string; seeded?: boolean };
  /** Sync metadata: id -> ISO timestamp of deletion, so removals propagate
   *  across devices instead of being resurrected by a merge. */
  tombstones?: Record<string, string>;
  /** Sync metadata: last-edit timestamp for the singleton group
   *  (settings / lastCheckIn / bannerDismissed), merged last-write-wins. */
  settingsUpdatedAt?: string;
}

export interface TxFilter {
  kind: string;
  cat: string;
  person: string;
  q: string;
  from: string;
  to: string;
}

export interface CatDef {
  label: string;
  type: "asset" | "liability";
  cadence: Cadence;
  color: string;
  illiquid?: boolean;
  exHome?: boolean;
  derived?: boolean;
}
