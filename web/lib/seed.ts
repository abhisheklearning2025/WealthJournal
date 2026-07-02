import { CATS } from "./constants";
import { uid, pad2, todayISO, monthKey } from "./format";
import { recomputeLoan } from "./compute";
import type { AppState, Account, Loan, Snapshot, Tx } from "@/types";

export function seed(): AppState {
  const now = new Date();
  const fmtLocal = (dt: Date) => dt.getFullYear() + "-" + pad2(dt.getMonth() + 1) + "-" + pad2(dt.getDate());
  function back(mo: number) {
    return fmtLocal(new Date(now.getFullYear(), now.getMonth() - mo, 12));
  }
  function hist(base: number, growth: number, vol: number) {
    const out: { date: string; value: number }[] = [];
    for (let i = 7; i >= 0; i--) {
      const drift = base * (1 + growth * (7 - i)) + Math.sin(i * 1.7) * vol * base;
      out.push({ date: back(i), value: Math.round(drift) });
    }
    return out;
  }
  function acc(name: string, cat: string, growth: number, vol: number, extra: { base: number; institution?: string; notes?: string }): Account {
    const h = hist(extra.base, growth, vol),
      c = CATS[cat];
    return {
      id: uid(),
      name,
      category: cat,
      type: c.type,
      currentValue: h[h.length - 1].value,
      currency: "INR",
      lastUpdated: h[h.length - 1].date,
      updateCadence: c.cadence,
      isIlliquid: !!c.illiquid,
      excludeFromLiquid: !!c.illiquid,
      institution: extra.institution || "",
      notes: extra.notes || "",
      valueHistory: h,
    };
  }
  const accounts: Account[] = [
    acc("HDFC Savings", "cash", 0.005, 0.03, { base: 420000, institution: "HDFC Bank" }),
    acc("SBI Fixed Deposit", "fd", 0.006, 0.001, { base: 600000, institution: "State Bank of India" }),
    acc("Parag Parikh Flexi Cap", "mf", 0.013, 0.05, { base: 1180000, institution: "PPFAS", notes: "Monthly SIP ₹25,000" }),
    acc("PPF", "ppf", 0.006, 0.0, { base: 740000, institution: "Post Office" }),
    acc("Sovereign Gold Bonds", "gold", 0.009, 0.04, { base: 310000 }),
    acc("HDFC Home Loan", "homeloan", -0.004, 0.0, { base: 3850000, institution: "HDFC", notes: "22 yrs left" }),
    acc("Whitefield Flat", "realestate", 0.003, 0.0, { base: 9200000, notes: "2BHK, self-occupied" }),
  ];
  function d(mo: number, day: number) {
    return fmtLocal(new Date(now.getFullYear(), now.getMonth() - mo, day));
  }
  const loans: Loan[] = [
    recomputeLoan({ id: uid(), date: d(3, 8), direction: "lent", counterparty: "Rohan", amount: 50000, reason: "Medical emergency", repayments: [{ date: d(1, 12), amount: 20000, note: "First instalment" }], notes: "" }),
    recomputeLoan({ id: uid(), date: d(5, 2), direction: "borrowed", counterparty: "Dad", amount: 100000, reason: "Car down payment", repayments: [{ date: d(2, 5), amount: 25000, note: "" }], notes: "" }),
    recomputeLoan({ id: uid(), date: d(4, 18), direction: "lent", counterparty: "Meera", amount: 15000, reason: "Trip booking", repayments: [{ date: d(3, 20), amount: 15000, note: "Settled in full" }], notes: "" }),
  ];
  const loanOutAt = (dir: string, dISO: string) =>
    loans
      .filter((l) => l.direction === dir)
      .reduce((s, l) => s + (l.date > dISO ? 0 : Math.max(0, l.amount - (l.repayments || []).filter((r) => r.date <= dISO).reduce((a, r) => a + r.amount, 0))), 0);
  const snaps: Snapshot[] = [];
  for (let i = 0; i < 8; i++) {
    let A = 0,
      L = 0,
      re = 0;
    const dateForMonth = accounts[0].valueHistory[i].date;
    for (const a of accounts) {
      const v = a.valueHistory[i].value;
      if (a.type === "asset") {
        A += v;
        if (a.category === "realestate") re += v;
      } else L += v;
    }
    A += loanOutAt("lent", dateForMonth);
    L += loanOutAt("borrowed", dateForMonth);
    const nw = A - L,
      prev = snaps[i - 1];
    snaps.push({
      month: monthKey(new Date(dateForMonth)),
      date: dateForMonth,
      totalAssets: A,
      totalLiabilities: L,
      netWorth: nw,
      netWorthExHome: nw - re,
      change: prev ? nw - prev.netWorth : 0,
      changePct: prev && prev.netWorth ? ((nw - prev.netWorth) / Math.abs(prev.netWorth)) * 100 : 0,
      note: i === 5 ? "Bonus credited; topped up SIP" : "",
    });
  }
  const tx: Tx[] = [];
  const T = (date: string, kind: "expense" | "income", amount: number, category: string, description?: string, counterparty?: string) =>
    tx.push({ id: uid(), date, kind, amount, category, description: description || "", counterparty: counterparty || "", account: "", notes: "" });
  for (let mo = 4; mo >= 0; mo--) {
    T(d(mo, 1), "income", 185000, "salary", "Monthly salary", "Acme Corp");
    T(d(mo, 3), "expense", 24500, "rent", "Flat rent", "Landlord");
    T(d(mo, 5), "expense", 2300 + mo * 60, "utilities", "Electricity & water");
    T(d(mo, 7), "expense", 8200 + mo * 120, "groceries", "BigBasket + local kirana");
    T(d(mo, 11), "expense", 3100, "fuel", "Petrol");
    T(d(mo, 14), "expense", 1900 + mo * 90, "dining", "Weekend eating out");
    T(d(mo, 16), "expense", 6000, "emi", "Home loan EMI extra", "HDFC");
    T(d(mo, 19), "expense", 799, "subscriptions", "Streaming + music");
    if (mo % 2 === 0) T(d(mo, 21), "expense", 4200, "shopping", "Clothes & essentials");
    if (mo === 2) T(d(mo, 9), "income", 42000, "freelance", "Design project", "Side client");
    if (mo === 1) T(d(mo, 24), "expense", 12500, "health", "Dental work", "Apollo");
  }

  return {
    accounts,
    snapshots: snaps,
    transactions: tx,
    loans,
    settings: { reminderDay: 1, theme: "light", compactNumbers: false },
    lastCheckIn: snaps[snaps.length - 1].date,
    bannerDismissed: null,
    meta: { created: todayISO(), seeded: true },
  };
}
