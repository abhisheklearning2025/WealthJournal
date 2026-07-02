# Net Worth — "a quiet check-in" — Product Spec

Reverse-engineered from `wealthjournal.html` (a single-file vanilla-JS app). This spec is the
ground truth for BOTH the Flutter (`mobile/`) and Next.js (`web/`) reimplementations.

- Full extracted CSS: `scratchpad/app.css` (design tokens + every component style).
- Full beautified JS (ground truth for exact copy/formatting/logic): `scratchpad/bundle_pretty.js`.
  When any wording, number formatting, or edge case is unclear, read that file — do not guess.

Product tone: a calm, private, **India-first manual net-worth tracker**. All money in **INR (₹)**,
`en-IN` grouping (lakh/crore). No backend, no accounts, no network — data lives in localStorage
(web) / shared_preferences (Flutter). "A record, not a budget."

---

## 1. Design tokens

### Color themes (CSS custom properties → app theme)

| Token | Light | Dark | Meaning |
|---|---|---|---|
| bg | `#F9FAFB` | `#0F1217` | page background (teal only on the loader, NOT the app) |
| surface | `#FFFFFF` | `#171B21` | card background |
| surface2 | `#F3F4F6` | `#1E232B` | subtle fill (tracks, chips, hover) |
| text | `#111827` | `#E7EAEF` | primary text |
| text2 | `#6B7280` | `#9BA3AF` | secondary text |
| text3 | `#9CA3AF` | `#6B7480` | tertiary/muted text |
| divider | `#E9EBEF` | `#252B33` | hairline borders |
| divider2 | `#E5E7EB` | `#2B323B` | stronger borders (inputs/buttons) |
| accent | `#2E8B7F` | `#4FB3A4` | teal brand / primary |
| accentSoft | `#E7F1EF` | `#16332F` | accent tint bg |
| gain | `#5C9277` | `#74A98C` | positive/up (green) |
| gainSoft | `#EAF1ED` | `#172A22` | positive tint |
| decline | `#BE954C` | `#CDA868` | negative/down (amber, NOT red) |
| declineSoft | `#F5EEDF` | `#2C2615` | negative tint |

Shadows (light): `--shadow: 0 1px 2px rgba(17,24,39,.04), 0 6px 20px rgba(17,24,39,.05)`;
`--shadow-sm: 0 1px 2px rgba(17,24,39,.05)`. Dark: `0 1px 2px rgba(0,0,0,.3), 0 8px 24px rgba(0,0,0,.28)` / `0 1px 2px rgba(0,0,0,.3)`.

Radii: `--radius: 16px` (cards), `--radius-sm: 10px` (rows/tiles). Buttons 11px (lg 13px), inputs 10px, modal 20px, chips/pills 999px.

Layout: max content width `--maxw: 980px`, centered. App padding `0 20px 120px` (mobile `0 16px 96px`).

Font: `system-ui, -apple-system, "Segoe UI", Roboto, Helvetica, Arial, sans-serif`. Base 15px / line-height 1.5.
Numbers use tabular figures (`font-variant-numeric: tabular-nums`) everywhere money appears (class `.num`).

### Category palette (asset/liability categories) — key: {label, type, cadence, color, flags}

```
cash        Cash & Bank                 asset  monthly    #3F8E81
fd          Fixed / Recurring Deposit   asset  monthly    #5E84B0
ppf         PPF                         asset  annual     #7C84A8
epf         EPF / EPFO                  asset  annual     #6E93A6
nps         NPS                         asset  quarterly  #5BA0A0
mf          Mutual Funds / SIPs         asset  monthly    #8C7AA8
equity      Direct Equity              asset  monthly    #A86F8E
gold        Gold (Physical/SGB/Digital) asset  quarterly  #BE954C
realestate  Real Estate / Property     asset  annual     #9A8E6B  illiquid, exHome
vehicle     Vehicles                    asset  annual     #8A9270  illiquid
business    Business Equity            asset  quarterly  #6F9277  illiquid
other_a     Other                       asset  quarterly  #9AA0A6
homeloan    Home Loan                   liability monthly  #B07C6F
personal    Personal Loan               liability monthly  #A8746F
carloan     Car Loan                    liability monthly  #B0856F
creditcard  Credit Card                 liability monthly  #A86F73
bnpl        BNPL                        liability monthly  #9C7088
education   Education Loan              liability monthly  #7E7CA0
other_l     Other                       liability monthly  #9AA0A6
receivable  Money Lent (Receivable)    asset  monthly    #5E9CA8  derived
payable     Money Borrowed (Payable)   liability monthly  #A88A6F  derived
```
- `ASSET_CATS` = asset categories excluding derived. `LIAB_CATS` = liability excluding derived.
- `CADENCE_DAYS = {monthly:31, quarterly:92, biannual:183, annual:366}`.
- `CADENCE_LABEL = {monthly:"Monthly", quarterly:"Quarterly", biannual:"Twice a year", annual:"Yearly"}`.

### Transaction categories (TXCAT) — key: {label, kind}

Expense: groceries "Groceries", dining "Dining / Eating out", rent "Rent", emi "EMI / Loan payment",
utilities "Utilities", fuel "Fuel / Transport", shopping "Shopping", health "Health / Medical",
education "Education", subscriptions "Subscriptions", domestic_help "Domestic help", travel "Travel",
gifts "Gifts / Donations", entertainment "Entertainment", insurance "Insurance premium", misc "Miscellaneous".
Income: salary "Salary", freelance "Freelance", interest "Interest / Dividend", rent_received "Rent received",
refund "Refund", gift_received "Gift received", other_income "Other".

`TX_PALETTE = ["#3F8E81","#5E84B0","#8C7AA8","#A86F8E","#BE954C","#6F9277","#5BA0A0","#9A8E6B","#A8746F","#7E7CA0","#B0856F","#5E9CA8"]`.
`txCatLabel(k)` = TXCAT[k].label or the raw key (custom categories). `txCatColor(k)`: hash the key
string `h=(h*31+charCode)>>>0` and index into TX_PALETTE (deterministic per-category color).

---

## 2. Data model (persisted JSON, localStorage key `networth.v1`)

```
state = {
  accounts: Account[],
  snapshots: Snapshot[],
  transactions: Tx[],
  loans: Loan[],
  settings: { reminderDay:int(1..28), theme:"light"|"dark", compactNumbers:bool },
  lastCheckIn: ISODate|null,
  bannerDismissed: "YYYY-MM"|null,
  meta: { created:ISODate, seeded?:bool }
}

Account = { id, name, category(key), type:"asset"|"liability", currentValue:number, currency:"INR",
  lastUpdated:ISODate, updateCadence(key of CADENCE), isIlliquid:bool, excludeFromLiquid:bool,
  institution:string, notes:string, valueHistory: {date:ISODate, value:number}[] }

Snapshot = { month:"YYYY-MM", date:ISODate, totalAssets, totalLiabilities, netWorth, netWorthExHome,
  change, changePct, note:string }

Tx = { id, date:ISODate, kind:"expense"|"income", amount:number, category(key or custom slug),
  description, counterparty, account(accountId or ""), notes }

Loan = { id, date:ISODate, direction:"lent"|"borrowed", counterparty, amount, reason,
  repayments: {date:ISODate, amount, note}[], notes,
  // derived by recomputeLoan(): outstandingBalance, status:"outstanding"|"partial"|"settled", settledDate }
```

IDs: `"a" + random36(7) + Date.now36 last3`. Dates: local `YYYY-MM-DD`. Month key: `YYYY-MM`.

### Persistence layer
`read()` JSON.parse localStorage or null. `write(state)` sets it. `wipe()` removes.
On boot: `state = migrate(read() || seed()); write(state)`. Then render.

`migrate(s)`: ensure arrays exist (transactions, loans); each loan → ensure `repayments[]` + `recomputeLoan`;
sort snapshots by month asc; recompute each snapshot's `change`/`changePct` from previous.

---

## 3. Number / date formatting (match exactly)

- `inrFmt` = Intl.NumberFormat('en-IN', currency INR, maximumFractionDigits:0). `fmt(v)=inrFmt.format(round(v))` → e.g. `₹4,20,000`.
- `trim(n)` = round to 2dp, `toLocaleString('en-IN', maxFrac 2)`.
- `fmtCompact(v)`: abs≥1e7 → `₹{trim(a/1e7)} Cr`; abs≥1e5 → `₹{trim(a/1e5)} L`; else `fmt(v)`. Negative sign is `−` (U+2212).
- `money(v)` = compactNumbers setting ? fmtCompact : fmt. Use `money` on dashboards/most UI; `fmt` (full) in a few analytics places (see bundle).
- `signMoney(v)` = sign(`+`/`−`/``) + money(abs). `signFull(v)` = sign + fmt(abs). `pctStr(p)` = (`+`/`−`)+abs.toFixed(1)+`%`.
- `dcls(v)` → "pos" if >0, "neg" if <0, "" (maps to gain/decline/normal text color).
- `relDate(iso)`: today / yesterday / "N days ago" (<30) / "a month ago" / "N months ago" (<12) / "a year ago" / "N years ago".
- `monthLabel("YYYY-MM")` → e.g. `Oct 2025` (toLocaleDateString en-IN short month + numeric year).
- `fmtDate(iso)` → e.g. `7 Oct` (day numeric + short month).
- `ordinal(d)` → st/nd/rd/th.
- `parseNum(str)`: strip non `[0-9.\-]`, parseFloat, NaN→0.
- `isStale(acc)`: no lastUpdated → true; else days since lastUpdated > CADENCE_DAYS[cadence] (default 31).

Use platform-native locale formatting: Flutter `intl` NumberFormat.currency(locale:'en_IN', symbol:'₹', decimalDigits:0)
and DateFormat; Next.js `Intl.NumberFormat('en-IN',…)` directly.

---

## 4. Core computations (port verbatim — see bundle for exact code)

- `loanRepaidTotal(loan, dateISO?)` = sum repayments (≤ dateISO if given).
- `loanOutstandingAt(loan, dateISO?)` = if dateISO && loan.date>dateISO → 0; else max(0, amount − repaidTotal).
- `recomputeLoan(loan)`: outstandingBalance = max(0, amount−repaidTotal). If ≤0 → status "settled", settledDate = last repayment date or today (if not already set). Else if repaid>0 → "partial", settledDate null. Else "outstanding".
- `derivedReceivable()` = Σ outstanding of lent loans. `derivedPayable()` = Σ outstanding of borrowed. `receivableAt(d)`/`payableAt(d)` = at a date.
- `totals(accounts)` → {totalAssets, totalLiabilities, netWorth, netWorthExHome, liquidNetWorth, realEstate, receivable, payable}:
  - A=Σ asset currentValue; L=Σ liability currentValue; realEstate=Σ realestate; liquidA=Σ assets that are NOT (isIlliquid||excludeFromLiquid).
  - Add derivedReceivable to A, derivedPayable to L.
  - netWorth=A−L; netWorthExHome=nw−realEstate; liquidNetWorth = liquidA − L.
- `assetAllocation(accounts)`: map asset category→Σ currentValue (>0); add receivable if >0; array of {key,label,color,value} sorted desc; if >7, keep top 6 + "_other" (color `#9AA0A6`) aggregate.
- `accountValueAt(a, dateISO)` = last valueHistory entry with date ≤ dateISO (else null).
- `reconstructAt(dateISO)` → {assets, liab, netWorth, liquid, illiquid, realEstate, gold, cats{}} rebuilding from valueHistory + receivable/payableAt. receivable adds to assets+illiquid+cats.receivable.
- `snapDate(s)` = s.date || s.month+"-15".
- `shiftMonth(mk, delta)`, `monthsBetween(a,b)`, `snapAtOrBefore(snaps, targetMonth)`, `movingAvg(arr,w)`, `linePath(vals,X,Y)`.
- Ledger: `txForMonth(mk)`, `sumKind(list,kind)`, `spendByCat(list)` (expense only), `txBetween`, `topCatLabel(map)`, `topPeople(list,kind,n=3)`, `peopleLedger()` (group loans by counterparty → {name,lent,borrowed,loans,net,hasOpen}), `openLoans()`, `filteredTx()` (apply txFilter: kind/cat/person/from/to/q search across desc+counterparty+catLabel; sort date desc then id desc).
- Report engine: `buildReport(period)`, `growthCells()`, `spendWindowCells()`, `milestoneHits()`, `periodLabel`. `MILESTONES = [1e6,2.5e6,5e6,1e7,2e7,5e7,1e8,2e8,5e8]`, `PERIODS = {monthly:{label,months:1},quarterly:{…3},yearly:{…12}}`. buildReport is large — port field-for-field from bundle lines ~3802-4052; it produces headline, narr (sentences s1..s8), observations[], comparison[], movers[], spend/income stats, etc.

---

## 5. App-level state (in-memory, not persisted)

`view` (default "dashboard"), `trendMode` ("with"|"without"), `trendsPeriod` ("monthly"|"quarterly"|"yearly"),
`checkinDraft` ({values:{accId:val}, note} or null), `txSub` ("log"|"people"), `txFilter`
({kind,cat,person,q,from,to} defaults all/all/all/""/""/""), `txModalType`, `editingId`.

Navigation VIEWS (order + labels + icons): dashboard "Dashboard" home, accounts "Accounts" list,
txns "Transactions" swap, checkin "Check-in" check, trends "Trends" hist, settings "Settings" cog.
Top nav (pill buttons, active = surface2 bg) on desktop; bottom tab bar (icon+label, active=accent) under 640px.
Brand: teal 22px rounded square "mark" with a ring dot + "Net Worth" wordmark. Theme toggle icon button (moon/sun) top-right.

---

## 6. Screens (each is a full render; see bundle view* functions for exact markup)

### Dashboard (`viewDashboard`, bundle ~2208)
Empty state if no accounts. Otherwise:
1. Optional check-in **banner** (accent-soft) if `dueForCheckin()` && bannerDismissed≠thisMonth: "It's been a month — ready for your 5-minute check-in?" + Start (→checkin) + dismiss X.
2. **Hero card**: label "Net worth"(+ " · without home" when trendMode without), big number `money(nwShown)` (clamp 40–68px), a **chip** (up ▲ / down ▼ with money(abs change) + pct, or "No change yet" flat) + "Data as of {monthLabel}" + "· You've logged N of the last 12 months". Below: **insight line** (one calm sentence built from change/driver/spend) + "Read full report →" (→trends). nwShown = trendMode==="without" ? netWorthExHome : netWorth.
3. **Tiles** (grid2, only if has tx or loans): "This month · cash flow" tile (net cf big, received/spent mini bars gain/decline) + "Lent & borrowed" tile (owed to you / you owe).
4. **Trend card**: header "Trend" + segmented [With home | Without home] → sets trendMode; `trendChart(snaps, mode)` SVG area+line with hover tooltip.
5. **grid2**: "Assets vs Liabilities" card (two barRows accent/decline + net worth footer) and "Asset allocation" card (`donut`).
6. **Liquid vs total** card: two barRows (gain/accent) + helper line.

`dueForCheckin()`: last check-in null → true; days≥30 → true; if today's day ≥ reminderDay and last month ≠ this month → true.
`monthsLogged()`: count of last 12 months present in snapshots.

### Accounts (`viewAccounts`, ~2604)
Title "Accounts" + sub "What you own and owe — updated by hand, at your pace." + "Add account" primary button.
Then asset group then liability group (`renderAccountGroups`): a section header ("Assets"/"Liabilities"), then
per present category a sub-header (colored dot + label) and its `acctRow`s; plus a **derivedRow** (dashed,
surface2) for receivable/payable if amount>0 with "Auto-derived from your ledger · N open items" + "Ledger →".
`acctRow(a)`: colored dot (category color tint bg + solid inner), name, meta ("Updated {relDate}" · institution · "Stale" pill if isStale), an inline **editable value input** (right-aligned, shows fmt value; on focus shows raw currentValue + selects; Enter blurs; blur commits via `commitInlineValue`), and row actions (edit ✎; "Mark updated" text btn if stale).

### Check-in (`viewCheckin`, ~2737)
Empty state if no accounts. Title "Monthly check-in" + sub. Card of `ci-row`s (assets then liabilities,
each with dot, name, category label, "was {money(currentValue)}", an input prefilled with currentValue, and a
live delta line `+/−` colored). Then optional note field ("What changed this month?"). Then a **sticky footer**
(`ci-footer`): "Projected net worth" live total + a live change chip + "Save check-in" primary lg button.
Live updates: on input, update checkinDraft.values, `updateCheckinDelta`, `updateCheckinFooter`
(projected nw = sum of draft values ± derived; change vs current totals().netWorth). Enter advances to next input.
`saveCheckin()`: for each account, if new value differs push valueHistory {date:today,value} and set currentValue+lastUpdated=today; compute totals; build snapshot for monthKey() (replace existing same-month or push); sort; set lastCheckIn=today; clear draft; toast "Check-in saved · snapshot added"; go dashboard.

### Transactions (`viewTransactions`, ~2956)
Title "Transactions" + sub. "Quick add" primary (opens tx modal, type expense) + segmented [Log | Lent & Borrowed] (`txSub`).
Empty state if no tx and no loans.
- **Log view** (`logView`): filter card (search input; type select all/expense "Spent"/income "Received"; category select; person select; from/to date inputs; Clear button when any filter active) + `#txList`. `renderTxList` shows run-totals header (Received/Spent/Net/N entries) then, grouped by month (desc), a month header (label + `+money(recv) · −money(spent)`) and a card of `txRow`s. `txRow`: category-color dot, description (or cat label), meta "{fmtDate} · {catLabel · counterparty · linkedAccountName}", amount (`−`/`+` money, expense text color / income gain color), delete trash btn (hover-reveal). Filtering re-renders only #txList (live search on input, selects on change).
- **People/udhaar view** (`peopleView`): grid2 tiles "Owed to you" (pos) / "You owe" with open counts. If no people → empty state "No one's in your udhaar book yet". Else buttons "Lent to someone" / "Borrowed from someone" + a `personCard` per person: avatar (initial), name, net label ("owes you X" pos / "you owe X" neg / "Settled up"), open loan items (You lent/borrowed {amount} · reason, meta with date/repaid/open, "Record repayment" + "Settle" actions), and a settled summary line.

### Trends (`viewTrends`, ~4183)
Title "Trends" + sub. Empty state if snapshots<2. Period segmented [Monthly|Quarterly|Yearly] (`trendsPeriod`).
Then `reportCard(rep)` (eyebrow "Report · {pLabel}", headline, narrative paragraph, 6 kstats grid, comparison table
this-period vs previous, observation items tone good/note/calm, actions "Export report" (print) + "Copy as text").
Then section "Where these numbers come from": an-grid of `growthCard` (1M/3M/6M/YTD/1Y/All cells + CAGR) +
`bestWorstCard`; `analyticsTrendCard` (net worth + 3-mo avg line chart + rolling 12mo); an-grid
`allocationDriftCard` + `concentrationCard`; an-grid `liquidityCard` + `debtCard`; an-grid `leaderboardCard` +
`milestonesCard`. If tx/loans exist: section "Spending & cash flow" → `spendOverviewCard` + an-grid
`spendCategoryCard` + `cashflowCard`; section "Lent & borrowed" → an-grid `lendBorrowCard` + `settleCard`.
Finally `snapshotTable` card (history table + "Export CSV"). Port each card from the bundle.

### Settings (`viewSettings`, ~5028)
Title + sub. Cards: **Check-in reminder** (select day 1–28 "{d}{ordinal} of the month"); **Appearance**
(toggle "Calm dark theme" → theme, toggle "Compact numbers" → compactNumbers, re-render on change);
**Your data** (Export JSON full backup, Import JSON restore, Export CSV) + hidden file input; **Danger zone**
(Clear all data, danger button, double confirm). Footer line "Private by design · no accounts · no servers · no tracking".

### Modals (bottom-sheet on mobile, centered dialog ≥560px; scrim blur; Esc / backdrop click / Cancel closes)
- **Add/Edit account** (`openAccountModal`, ~5282): Name, Kind (asset/liability) → repopulates Category select,
  Category (syncs cadence + illiquid/exclude defaults from CATS when adding), Current value, Institution,
  Update cadence, Notes, Illiquid toggle, Exclude-from-liquid toggle. Validation: name required, value ≥0
  (inline `.invalid` error). Edit mode shows Delete (confirm). On value change in edit, push valueHistory.
- **Quick add transaction** (`openTxModal`, ~3314): type toggle [Spent|Received|Lent|Borrowed|Repayment].
  - expense/income: amount, category (+ "Custom category…" reveals custom input), description, date, counterparty,
    linked account, notes. Helper "Informational only…". Validate amount>0.
  - lent/borrowed: person, amount, reason, date, notes. Adds a Loan; toast.
  - repayment: pick open loan, amount (clamped to outstanding, placeholder = outstanding), date, note. Reduces loan.
  - Empty-state message if repayment chosen with no open loans.

### Toast: pill at bottom-center, shows 1.9s.

---

## 7. Interactions / actions (event map, bundle ~5632)
Data-driven click delegation. Actions: openAdd, editAccount, saveAccount, deleteAccount, closeModal, markUpdated,
saveCheckin, goCheckin, openTx(type), openTxExpense, openTxLent, txType, saveTx, txSub, txFilterReset, deleteTx,
repayLoan(→openRepaymentFor), settleLoan, trend(mode), trendsPeriod(period), printReport(window.print),
copyReport(clipboard), dismissBanner, exportJSON, exportCSV, importJSON, clearAll. Nav via data-nav.
Theme toggle button flips theme. Escape closes modal. Confirm dialogs on settle/delete/clear/import.

Export: JSON = `networth-backup-{today}.json` pretty state. CSV = sections ACCOUNTS/SNAPSHOTS/TRANSACTIONS/LOANS
(see `exportCSV`). Import replaces state via `normalizeImport` + `migrate` (confirm first).

---

## 8. Seed data (first run, `seed()` ~1926)
7 accounts (HDFC Savings cash, SBI FD, Parag Parikh Flexi Cap mf, PPF, Sovereign Gold Bonds gold, HDFC Home Loan
homeloan liability, Whitefield Flat realestate) each with 8 months of synthesized valueHistory (helper `hist(base,
growth,vol)` using a sine wobble). 3 loans (Rohan lent 50k partial, Dad borrowed 100k partial, Meera lent 15k
settled). 8 monthly snapshots reconstructed from history. ~50 transactions across last 5 months (salary, rent,
utilities, groceries, fuel, dining, emi, subscriptions, occasional shopping/freelance/health). settings default
{reminderDay:1, theme:"light", compactNumbers:false}. Port `seed()` closely so first-run looks identical.
NOTE: seed uses `new Date()` (today-relative). In Flutter/JS use the real current date the same way.

---

## 9. Charts (SVG in original — reimplement natively)
- **trendChart**: area (gradient accent 0.16→0) + 2.4px accent line, dots (r3.2, hover r4.6 + tooltip showing month + full value), 5-ish x labels. viewBox 900×200. Web: inline SVG. Flutter: CustomPainter.
- **donut**: R58 stroke18 ring, one arc per allocation slice (category color), center text "Net worth" + fmtCompact. Legend list (dot, name, pct).
- **cashflowCard chart**: net income−spend line with zero baseline, dots colored gain/decline.
- **analyticsTrendCard**: net worth accent line + dashed text-3 3-mo moving average.
- **sparkline**: tiny 2px line (debt card uses liabilities series, decline color).
- **bar rows / tracks**: 10px rounded track (surface2) + colored fill, width = pct. Used widely.

---

## 10. Platform conventions

### Flutter (`mobile/`)
Riverpod (`flutter_riverpod`) for state; Material 3; `shared_preferences` for persistence (single JSON string under
`networth.v1`); `intl` for formatting. Structure: `lib/models/` (Account, Snapshot, Tx, Loan, AppState, enums +
CATS/TXCAT constant maps), `lib/services/` (StorageService, seed, formatters, computations, report engine),
`lib/state/` (Riverpod notifiers: appStateProvider + derived providers, ui state providers for view/filters/drafts),
`lib/theme/` (AppColors light/dark, AppTheme ThemeData, Spacing/Radii constants), `lib/screens/` (Dashboard, Accounts,
Checkin, Transactions, Trends, Settings + shell scaffold with top bar & bottom nav), `lib/widgets/` (AppCard, Chip,
BarRow, Donut painter, TrendChart painter, AcctRow, TxRow, PersonCard, modals as showModalBottomSheet/dialog, Toast
via ScaffoldMessenger/SnackBar or overlay). Recreate widget trees natively — no WebView. Responsive: bottom nav
always fine on mobile; center content max-width 980 on wide. `flutter analyze` must pass.

### Next.js (`web/`)
App Router + TypeScript. Tailwind **v4** (CSS-first): put design tokens as `@theme` custom properties in
`app/globals.css` (light + `html[data-theme="dark"]` overrides) — this is the idiomatic v4 replacement for
tailwind.config tokens; expose them as Tailwind color utilities (e.g. `--color-accent`) AND raw CSS vars for
dynamic inline styles. State: **Zustand** store (`lib/store.ts`) holding the full app state + actions + persistence
(hydrate from localStorage on mount, write on change) — this is cross-component and non-trivial so Zustand is
warranted. Keep formatting/computation/report logic in `lib/` pure TS modules mirroring the spec. `types/` for the
data model. Components in `components/` (client components where interactive: nearly all are, since it's an
interactive SPA — a single client root under a server layout is fine). `app/page.tsx` renders the app shell.
Persist under localStorage key `networth.v1`. Make it responsive (the original already has breakpoints at 640/720/560).
Because installed `next` is stale (9.3.3) but the scaffold targets App Router + React 19 + eslint-config-next 16,
upgrade `next` to a modern App-Router version (match eslint-config-next major, i.e. next@^16) and reinstall before building.
`npm run build` must pass. Handle SSR/hydration: gate localStorage reads to client (useEffect / "use client"),
render seed/empty consistently to avoid hydration mismatch (e.g. render nothing until hydrated, or use a mounted flag).

Visual parity with `wealthjournal.html` is the top priority on both platforms. Reimplement idiomatically, but match
layout, spacing, colors, typography, copy, and behavior. When unsure, open `scratchpad/bundle_pretty.js`.
