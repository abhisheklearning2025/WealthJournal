import type { CatDef } from "@/types";

/* ----------------------------- Categories ----------------------------- */
export const CATS: Record<string, CatDef> = {
  cash: { label: "Cash & Bank", type: "asset", cadence: "monthly", color: "#3F8E81" },
  fd: { label: "Fixed / Recurring Deposit", type: "asset", cadence: "monthly", color: "#5E84B0" },
  ppf: { label: "PPF", type: "asset", cadence: "annual", color: "#7C84A8" },
  epf: { label: "EPF / EPFO", type: "asset", cadence: "annual", color: "#6E93A6" },
  nps: { label: "NPS", type: "asset", cadence: "quarterly", color: "#5BA0A0" },
  mf: { label: "Mutual Funds / SIPs", type: "asset", cadence: "monthly", color: "#8C7AA8" },
  equity: { label: "Direct Equity", type: "asset", cadence: "monthly", color: "#A86F8E" },
  gold: { label: "Gold (Physical/SGB/Digital)", type: "asset", cadence: "quarterly", color: "#BE954C" },
  realestate: { label: "Real Estate / Property", type: "asset", cadence: "annual", color: "#9A8E6B", illiquid: true, exHome: true },
  vehicle: { label: "Vehicles", type: "asset", cadence: "annual", color: "#8A9270", illiquid: true },
  business: { label: "Business Equity", type: "asset", cadence: "quarterly", color: "#6F9277", illiquid: true },
  other_a: { label: "Other", type: "asset", cadence: "quarterly", color: "#9AA0A6" },
  homeloan: { label: "Home Loan", type: "liability", cadence: "monthly", color: "#B07C6F" },
  personal: { label: "Personal Loan", type: "liability", cadence: "monthly", color: "#A8746F" },
  carloan: { label: "Car Loan", type: "liability", cadence: "monthly", color: "#B0856F" },
  creditcard: { label: "Credit Card", type: "liability", cadence: "monthly", color: "#A86F73" },
  bnpl: { label: "BNPL", type: "liability", cadence: "monthly", color: "#9C7088" },
  education: { label: "Education Loan", type: "liability", cadence: "monthly", color: "#7E7CA0" },
  other_l: { label: "Other", type: "liability", cadence: "monthly", color: "#9AA0A6" },
  receivable: { label: "Money Lent (Receivable)", type: "asset", cadence: "monthly", color: "#5E9CA8", derived: true },
  payable: { label: "Money Borrowed (Payable)", type: "liability", cadence: "monthly", color: "#A88A6F", derived: true },
};

export const ASSET_CATS = Object.keys(CATS).filter((k) => CATS[k].type === "asset" && !CATS[k].derived);
export const LIAB_CATS = Object.keys(CATS).filter((k) => CATS[k].type === "liability" && !CATS[k].derived);
export const CADENCE_DAYS: Record<string, number> = { monthly: 31, quarterly: 92, biannual: 183, annual: 366 };
export const CADENCE_LABEL: Record<string, string> = { monthly: "Monthly", quarterly: "Quarterly", biannual: "Twice a year", annual: "Yearly" };

/* ----------------------------- Transaction categories ----------------------------- */
export const TX_PALETTE = ["#3F8E81", "#5E84B0", "#8C7AA8", "#A86F8E", "#BE954C", "#6F9277", "#5BA0A0", "#9A8E6B", "#A8746F", "#7E7CA0", "#B0856F", "#5E9CA8"];

export const TXCAT: Record<string, { label: string; kind: "expense" | "income" }> = {
  // expense
  groceries: { label: "Groceries", kind: "expense" },
  dining: { label: "Dining / Eating out", kind: "expense" },
  rent: { label: "Rent", kind: "expense" },
  emi: { label: "EMI / Loan payment", kind: "expense" },
  utilities: { label: "Utilities", kind: "expense" },
  fuel: { label: "Fuel / Transport", kind: "expense" },
  shopping: { label: "Shopping", kind: "expense" },
  health: { label: "Health / Medical", kind: "expense" },
  education: { label: "Education", kind: "expense" },
  subscriptions: { label: "Subscriptions", kind: "expense" },
  domestic_help: { label: "Domestic help", kind: "expense" },
  travel: { label: "Travel", kind: "expense" },
  gifts: { label: "Gifts / Donations", kind: "expense" },
  entertainment: { label: "Entertainment", kind: "expense" },
  insurance: { label: "Insurance premium", kind: "expense" },
  misc: { label: "Miscellaneous", kind: "expense" },
  // income
  salary: { label: "Salary", kind: "income" },
  freelance: { label: "Freelance", kind: "income" },
  interest: { label: "Interest / Dividend", kind: "income" },
  rent_received: { label: "Rent received", kind: "income" },
  refund: { label: "Refund", kind: "income" },
  gift_received: { label: "Gift received", kind: "income" },
  other_income: { label: "Other", kind: "income" },
};

export const EXPENSE_CATS = Object.keys(TXCAT).filter((k) => TXCAT[k].kind === "expense");
export const INCOME_CATS = Object.keys(TXCAT).filter((k) => TXCAT[k].kind === "income");

export const PERIODS: Record<string, { label: string; months: number }> = {
  monthly: { label: "Monthly", months: 1 },
  quarterly: { label: "Quarterly", months: 3 },
  yearly: { label: "Yearly", months: 12 },
};

export const MILESTONES = [1000000, 2500000, 5000000, 10000000, 20000000, 50000000, 100000000, 200000000, 500000000];

/* ----------------------------- Icons ----------------------------- */
export const ICON = {
  moon: '<svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8"><path d="M20 14.5A8 8 0 1 1 9.5 4 6.5 6.5 0 0 0 20 14.5Z" stroke-linejoin="round"/></svg>',
  sun: '<svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8"><circle cx="12" cy="12" r="4"/><path d="M12 2v2M12 20v2M4 12H2M22 12h-2M5 5l1.5 1.5M17.5 17.5 19 19M19 5l-1.5 1.5M6.5 17.5 5 19" stroke-linecap="round"/></svg>',
  plus: '<svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M12 5v14M5 12h14" stroke-linecap="round"/></svg>',
  edit: '<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8"><path d="M4 20h4L18.5 9.5a2 2 0 0 0-3-3L5 17v3Z" stroke-linejoin="round"/></svg>',
  trash: '<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8"><path d="M4 7h16M9 7V5h6v2M6 7l1 13h10l1-13" stroke-linecap="round" stroke-linejoin="round"/></svg>',
  x: '<svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8"><path d="M6 6l12 12M18 6 6 18" stroke-linecap="round"/></svg>',
  home: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7"><path d="M4 11 12 4l8 7M6 10v9h12v-9" stroke-linecap="round" stroke-linejoin="round"/></svg>',
  list: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7"><path d="M8 6h12M8 12h12M8 18h12M4 6h.01M4 12h.01M4 18h.01" stroke-linecap="round"/></svg>',
  check: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7"><path d="M4 12.5 9 17.5 20 6.5" stroke-linecap="round" stroke-linejoin="round"/></svg>',
  hist: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7"><path d="M4 12a8 8 0 1 0 2.5-5.8M4 4v3h3M12 8v4l3 2" stroke-linecap="round" stroke-linejoin="round"/></svg>',
  cog: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6"><circle cx="12" cy="12" r="3"/><path d="M12 2.5l1.3 2.4 2.7-.4.4 2.7 2.4 1.3-1.1 2.5 1.1 2.5-2.4 1.3-.4 2.7-2.7-.4L12 21.5l-1.3-2.4-2.7.4-.4-2.7L5.2 15l1.1-2.5L5.2 10l2.4-1.3.4-2.7 2.7.4Z" stroke-linejoin="round"/></svg>',
  swap: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7"><path d="M7 7h12l-3-3M17 17H5l3 3" stroke-linecap="round" stroke-linejoin="round"/></svg>',
  people: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6"><circle cx="9" cy="8" r="3"/><path d="M3.5 19a5.5 5.5 0 0 1 11 0M16 6.5a3 3 0 0 1 0 5.8M17 19a5.5 5.5 0 0 0-2.5-4.3" stroke-linecap="round"/></svg>',
  search: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8"><circle cx="11" cy="11" r="7"/><path d="m20 20-3.5-3.5" stroke-linecap="round"/></svg>',
  cloud: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7"><path d="M7 18a4 4 0 0 1-.5-7.97A5.5 5.5 0 0 1 17.5 9 4.5 4.5 0 0 1 17 18H7Z" stroke-linejoin="round"/></svg>',
  lock: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7"><rect x="5" y="11" width="14" height="9" rx="2"/><path d="M8 11V8a4 4 0 0 1 8 0v3" stroke-linecap="round"/></svg>',
  spark: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6"><path d="M12 3l1.8 5.2L19 10l-5.2 1.8L12 17l-1.8-5.2L5 10l5.2-1.8L12 3Z" stroke-linejoin="round"/></svg>',
  chart: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7"><path d="M4 20V4M4 20h16M8 16l3.5-4 3 2.5L20 8" stroke-linecap="round" stroke-linejoin="round"/></svg>',
};

export const VIEWS = [
  { id: "dashboard", label: "Dashboard", icon: ICON.home },
  { id: "accounts", label: "Accounts", icon: ICON.list },
  { id: "txns", label: "Transactions", icon: ICON.swap },
  { id: "checkin", label: "Check-in", icon: ICON.check },
  { id: "trends", label: "Trends", icon: ICON.hist },
  { id: "settings", label: "Settings", icon: ICON.cog },
];
