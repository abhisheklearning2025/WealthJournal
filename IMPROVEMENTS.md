# WealthJournal — Improvement Review

End-to-end review of `mobile/` (Flutter) and `web/` (Next.js) against `SPEC.md` (ground truth reverse-engineered from `wealthjournal.html`). `flutter analyze` and `npx tsc --noEmit` both pass clean. Neither platform has any tests.

> Note: `SPEC.md` references `scratchpad/app.css` and `scratchpad/bundle_pretty.js` as byte-level ground truth, but they no longer exist in the repo. Copy/pixel parity below is verified against SPEC.md text only. **Restore or re-extract these files** — several ambiguities flagged below can't be resolved without them.

Priorities: 🔴 High · 🟡 Medium · 🟢 Low

---

## 1. Feature parity gaps (one platform has it, the other doesn't)

- 🔴 **Mobile has no date-range filter on Transactions.** `TxFilter` supports `from`/`to` in `mobile/lib/services/engine.dart:768` but no UI surfaces it; web has both date inputs (`web/components/Transactions.tsx:94-107`). Users can't answer "what did I spend in March?" on mobile. *Fix:* add two date pickers to the filter card, wired to the existing filter fields.
- 🔴 **Mobile can't filter by custom transaction categories.** The category dropdown lists only built-in `TXCAT` keys (`mobile/lib/screens/transactions.dart:367-370`), so transactions logged under a custom category are unfilterable. *Fix:* union the dropdown options with distinct custom slugs found in `state.transactions`.
- 🟡 **Web's "Settle" has a confirm dialog; mobile's doesn't.** Mobile settles a loan in one tap (`mobile/lib/screens/transactions.dart:200-210`), instantly writing a repayment. Spec §7 requires confirm on settle. *Fix:* add a confirm dialog matching web's.
- 🟡 **Mobile loses check-in draft on navigation.** Draft lives in widget `State` (`mobile/lib/screens/checkin.dart:21-37`); tapping any bottom-nav tab silently discards typed values and the note. Spec §5 keeps `checkinDraft` in app-level state. *Fix:* move the draft into a Riverpod provider (or warn before discarding).
- 🟢 **"Export report" is print on web, share-sheet on mobile.** Reasonable platform adaptation (`mobile/lib/screens/trends.dart:178-182`) — just confirm PDF-ish output from Share is acceptable, or render a shareable text/PDF explicitly.
- 🟢 **Web's "Clear all data" never reseeds and quietly preserves the theme.** `wipeAll` writes an empty state back after removing the key (`web/lib/store.ts:75-85`), so demo data can't reappear on reload — diverging from spec boot semantics (`read() || seed()`) and, presumably, from mobile. *Fix:* pick one behavior, apply to both.

---

## 2. Correctness bugs (found during review; several are identical on both platforms)

### Shared — same bug ported twice
- 🔴 **Re-running a check-in in the same month computes `change` against itself.** Both platforms grab the previous snapshot *before* replacing the same-month one (`web/lib/store.ts:162-164`, `mobile/lib/state/providers.dart:166-170`), so the dashboard chip and snapshot `change` show ~0 vs the month's own earlier value — then silently change after restart when `migrate()` recomputes. *Fix:* compute `prev` as the last snapshot whose month ≠ current month.
- 🔴 **Corrupt persisted state destroys or crashes the app.** Mobile: a JSON parse failure returns null and boot immediately seeds demo data *and overwrites the stored blob* — permanent, silent data loss (`mobile/lib/services/storage.dart:19-23` + `main.dart:19-20`). Web: `migrate` passes malformed-but-valid JSON straight through and the first render crashes (`web/lib/migrate.ts:6`, `web/components/Dashboard.tsx:26`). *Fix:* validate shape in migrate (ensure arrays exist per spec); on unparseable data, preserve the raw blob under a `networth.v1.corrupt` key before reseeding, and tell the user.
- 🔴 **"Past year" insight is wrong with <13 snapshots.** Both use `snaps[max(0, len-13)]`, which is `snaps[0]` for young histories, so "up ₹X over the past year" actually reports change since the first-ever snapshot (`web/components/Dashboard.tsx:47-48`, `mobile/lib/screens/dashboard.dart:50-51`). *Fix:* use `snapAtOrBefore(−12 months)` and omit the sentence when there's no 12-month-old base.
- 🟡 **`isStale` breaks on full-ISO `lastUpdated`.** Both append `T00:00:00` unconditionally; an imported backup with a timestamped date makes mobile *crash* the Accounts screen (`mobile/lib/services/engine.dart:180`) and makes web never flag staleness (`web/lib/format.ts:63`). *Fix:* normalize dates to `YYYY-MM-DD` at import/migrate time.
- 🟡 **"Last settled" date is arbitrary.** Both read the first element of an *unsorted* settled-loans list (`web/components/Transactions.tsx:200-204`, `mobile/lib/screens/transactions.dart:229`). *Fix:* sort by `settledDate` desc before picking.
- 🟡 **Cash-flow tile disappears for loans-only users.** Spec renders the dashboard tile pair when the user has transactions *or* loans; both platforms gate the cash-flow tile on transactions only (`web/components/Dashboard.tsx:121`, `mobile/lib/screens/dashboard.dart:192-281`), leaving a lone/missing tile. *Fix:* render both tiles whenever either exists.

### Web-only
- 🔴 **Check-in rewrites `lastUpdated` and `currentValue` for every account, touched or not** (`web/lib/store.ts:157-158` — assignments sit outside the `if (nv !== a.currentValue)` guard). Every check-in wipes all Stale pills, defeating the update-cadence feature. *Fix:* move both assignments inside the guard (spec: only "if new value differs").
- 🟡 **Inline account value goes stale after modal edit.** `useState(fmt(a.currentValue))` never re-syncs with props (`web/components/Accounts.tsx:16`); editing via the Edit modal leaves the row showing the old number until remount. *Fix:* key the row input on `a.currentValue` or sync in an effect.
- 🟡 **TxModal: switching the repayment loan keeps the old amount**, silently clamped against the new loan on save; the validation banner also only clears on type switch (`web/components/TxModal.tsx:44-57,109`). *Fix:* reset amount on loan change; clear errors on input.
- 🟢 **`compute.ts filteredTx` reads `RT.txFilter`, which nothing writes** (`web/lib/compute.ts:199-216`) — a dead duplicate of `Transactions.tsx`'s live `applyFilter`. Delete one.

### Mobile-only
- 🔴 **Toast crashes on rapid double-fire.** A second toast within 1.9s removes the first entry, then the first's delayed future calls `entry.remove()` again → assertion failure (`mobile/lib/widgets/toast.dart:46-53`). Two quick "Saved" taps on Accounts trigger it. *Fix:* guard with a `mounted`/removed flag on the entry.
- 🟡 **`relDate` prints "0 years ago"** for 360–364-day gaps (`mobile/lib/services/formatters.dart:74-79`). *Fix:* clamp to "a year ago".
- 🟡 **YTD growth cell lies for young histories** — falls back to `snaps.first`, presenting all-time change as YTD (`mobile/lib/services/engine.dart:448-450`); spec returns `ok:false` when the base is missing. *Fix:* return the "not yet" cell.
- 🟢 **Repayment modal with zero open loans still has an active Add button** that silently pops with no feedback (`mobile/lib/widgets/modals.dart:604-609`). *Fix:* disable the button in the empty state.

---

## 3. Missing functionality (neither platform)

- 🔴 **No confirmation or undo on transaction delete.** One tap on a small trash icon permanently destroys a record on both platforms (`web/components/Transactions.tsx:58`, `mobile/lib/screens/transactions.dart:551-558`); spec §7 lists delete among confirmed actions. *Fix:* confirm dialog, or better, an undo toast (keep the deleted tx for ~5s).
- 🔴 **Import can't fail safely.** Both validate only `accounts is List` (`web/components/Settings.tsx:27`, `mobile/lib/services/export_import.dart:111`); a structurally wrong file can half-import or throw deep in deserialization, and there's **no backup of existing data before an import replaces it**. *Fix:* validate the full shape (snapshots/transactions/loans/settings), and auto-export the current state before overwriting.
- 🟡 **No per-account value history view.** `valueHistory` is diligently recorded but there's no UI to inspect or correct it — a mistyped check-in value is permanent (it's baked into that month's snapshot too). *Fix:* history list (+ edit/delete of an entry) in the account edit modal; recompute affected snapshots.
- 🟡 **No way to edit or delete a snapshot.** A bad month in the snapshot table can only be fixed by re-running a check-in for the current month. *Fix:* row actions on the snapshot table (edit note/values, delete month).
- 🟡 **Reminder day has no actual reminder.** The setting only drives the in-app banner; a "monthly check-in" app that you must remember to open defeats itself, especially on mobile. *Fix:* mobile — local notifications (`flutter_local_notifications`) on the chosen day; web — at minimum document the limitation, optionally Notification API.
- 🟡 **No transaction editing.** Transactions can be created and deleted but not edited (both platforms; the original appears the same — `editingId` exists in spec state for accounts only). A typo means delete + retype. *Fix:* tap-to-edit opening the tx modal prefilled.
- 🟡 **Storage failure is silent.** Web quota-exceeded only `console.warn`s (`web/lib/store.ts:22-23`); mobile export/share calls are un-try/caught (`mobile/lib/screens/settings.dart:87-104`). Users can lose edits without knowing. *Fix:* surface a persistent error banner when writes fail.
- 🟢 **Data is stranded per platform.** "No backend" is by design, but a user running both apps has two divergent datasets with only manual JSON export/import as a bridge. *Fix (cheap):* prominent "Import from the other app" guidance; *fix (bigger):* optional file-based sync or QR/deep-link transfer.
- 🟢 **No app lock.** A privacy-positioned finance app ("Private by design") with no PIN/biometric gate on mobile. *Fix:* optional `local_auth` gate.
- 🟢 **Currency is INR-only by design** — fine per spec, but there's no guard against pasting non-numeric junk becoming ₹0 (see UX below), and the `currency` field on Account is dead weight. Either drop it or validate it on import.

---

## 4. UX / UI issues

### Both platforms
- 🔴 **Accessibility is near-zero.** Mobile: no `Semantics` anywhere; charts are raw `CustomPaint` with no fallback; icon-only buttons (theme toggle, dismiss, delete, edit) lack labels/tooltips. Web: no focus trap in modals (Tab escapes into the page behind the scrim), no `aria-labelledby` on dialogs, toast lacks `aria-live`, nav/link anchors have no `href`/keyboard handling (`web/components/ui.tsx:82-95`), chart tooltips are mouse-only. *Fix:* label all interactive elements; focus-trap + restore-focus in web modals; give charts text alternatives (e.g. visually hidden summary).
- 🟡 **Chart tooltips are single-modality.** Web hover-only (`web/components/charts.tsx:52-53`, dead on touch laptops/tablets); mobile shows on tapDown and **never dismisses**, and its x-position isn't clamped so it clips at the edges (`mobile/lib/widgets/charts.dart:55-96`). *Fix:* web — add touch/focus handlers; mobile — dismiss on second tap/tap-outside, clamp position.
- 🟡 **Generic empty states.** Both reuse a single plus-icon empty state everywhere — even Trends' "Not enough history yet" gets a plus mark (`web/components/ui.tsx:14-16`, `mobile/lib/widgets/common.dart:388-394`). *Fix:* per-context icon + one actionable line.
- 🟡 **Month-header totals are wrong at the edges, in opposite ways.** Web always prints `−₹0` for income-only months (`web/components/Transactions.tsx:133`); mobile drops the `+received ·` part entirely when 0 (`mobile/lib/screens/transactions.dart:428-432`). *Fix:* match the original: always print both parts (verify against bundle).

### Mobile
- 🔴 **Amount fields accept arbitrary text.** Tx and account modals have no `inputFormatters`/numeric keyboard (`mobile/lib/widgets/modals.dart:749-752, 847-850, 409-413`); "abc" parses to ₹0 and passes validation. *Fix:* numeric keyboard + digit/decimal formatter, and reject non-parse instead of coercing to 0 (check-in and repayment already do this right).
- 🟡 **Hero number can overflow.** Fixed 52px with no `FittedBox` (`mobile/lib/screens/dashboard.dart:140-146`); a full crore value wraps on narrow phones. Spec clamps 40–68px. *Fix:* `FittedBox(fit: scaleDown)`.
- 🟡 **Sub-44px touch targets** on tx-delete and account-edit icons (16px icons, compact density) with delete adjacent to every row and no undo. *Fix:* 44px min hit area (`materialTapTargetSize`), plus the undo from §3.
- 🟡 **Inline account value isn't discoverably editable** — borderless TextField when unfocused (`mobile/lib/screens/accounts.dart:283-290`). *Fix:* subtle underline/affordance or an edit glyph on the value.
- 🟡 **Check-in colors a liability increase green** (`mobile/lib/screens/checkin.dart:249-256`) — owing more reads as a gain. *Fix:* invert delta color for liability rows.
- 🟢 **Snapshot table sized to screen width, not content** (`mobile/lib/screens/trends.dart:1131-1135`); note column hard-truncates at 120px. Run-totals row renders a stray empty "N ENTRIES" cell (`transactions.dart:479-480`).

### Web
- 🟡 **Blank white flash before hydration** — `return null` until hydrated (`web/components/App.tsx:74`). *Fix:* render the topbar/skeleton (or the loader ring from the original) instead of nothing.
- 🟡 **Inline value edit has no cancel** — commits on blur, Esc doesn't revert (`web/components/Accounts.tsx:47-55`). *Fix:* Esc restores the previous value and blurs.
- 🟢 **Modal open animation never plays** — scrim mounts with `open` already applied (`web/components/App.tsx:142`), so the CSS transition has no from-state; sheets pop instead of sliding. *Fix:* apply `open` on the next frame.
- 🟢 **Import errors surface as a raw `alert(err.message)`** (`web/components/Settings.tsx:37`). *Fix:* friendly in-UI message.
- 🟢 **Repayment/loan-picker fields lack autofocus** unlike the other tx types (`web/components/TxModal.tsx:177-195`).

---

## 5. Design consistency (divergence from the HTML reference / SPEC)

Token fidelity is good on both: light/dark palettes, category colors, and TX_PALETTE match SPEC §1 exactly. Divergences:

- 🟡 **Mobile shadows are wrong in both themes.** Single flat `0 6px 20px rgba(0,0,0,.04)` everywhere (`mobile/lib/widgets/common.dart:30-36`); spec light is a two-layer shadow and dark is much heavier — dark-mode cards currently look flat. *Fix:* per-theme two-layer shadows from SPEC §1.
- 🟡 **Mobile applies full `fmt()` where spec says `money()`** — people tiles, lend/borrow, liquidity, debt cards, derived rows (`transactions.dart:81-84`, `trends.dart:694,732,1012-1015`, `accounts.dart:152`) ignore the Compact-numbers setting. *Fix:* audit against the bundle's `money` vs `fmt` call sites.
- 🟡 **Negative-number glyph mismatch.** Mobile `fmt()` renders `−₹X` (U+2212); the original Intl output is `-₹X`, with U+2212 reserved for `fmtCompact`/sign helpers (`mobile/lib/services/formatters.dart:15-16`). Every full-format negative differs from web. *Fix:* match Intl output for `fmt`.
- 🟢 **Mobile: derived receivable/payable row border is solid, spec says dashed** (`mobile/lib/screens/accounts.dart:134`).
- 🟢 **Mobile: modal scrim is flat black, spec has blur** (`mobile/lib/widgets/modals.dart:18,33`) — `BackdropFilter`.
- 🟢 **Mobile: hero not responsive** (fixed 52px vs clamp 40–68px, also a UX bug above); nav icons are Material approximations of the original glyphs.
- 🟢 **Web: "months logged" line hidden when 0** (`web/components/Dashboard.tsx:108`); spec copy is unconditional.
- 🟢 **Web: lend/borrow card titled "Outstanding" but its empty state says "Receivables & payables"** (`web/components/Trends.tsx:405-408`) — one of them is off-spec.
- 🟢 **Web: hero chip percent is hand-built instead of `pctStr`** (`web/components/Dashboard.tsx:103`) — same output today, drift risk. CSV loans section header also differs cosmetically (`web/lib/io.ts:54`).

---

## 6. Code quality / architecture (brief)

- 🔴 **No tests on either platform**, despite both keeping the port-sensitive logic (report engine, totals, loan math, formatters) in pure, trivially testable modules (`web/lib/*`, `mobile/lib/services/*`). This is the single best guard for a spec-parity project. *Fix:* golden unit tests for formatters + `totals`/`recomputeLoan`/`buildReport`, shared fixture JSON usable by both platforms.
- 🟡 **Both platforms use the same mutable-singleton + revision-counter anti-pattern.** Web: mutable `RT.state` with a `rev` bump, bypassing Zustand's selector model (`web/lib/rt.ts:23-43`, `store.ts:50`) — object identity never changes, so future `memo`/`useMemo` will show stale data. Mobile: `StateNotifier<int>` bumping a revision over mutable `AppState` (`mobile/lib/state/providers.dart:25-37`) — every mutation rebuilds every screen. Works today; will bite the first optimization attempt. *Fix:* immutable state updates (web: real Zustand store; mobile: copy-with on AppState).
- 🟡 **Impure formatting:** `money()` reads global compact-numbers state on both platforms (`web/lib/format.ts:26-28`; mobile mutates static `Fmt.compact` during build, `mobile/lib/main.dart:39`). Makes money rendering untestable and order-dependent.
- 🟡 **Dead code on web:** `rt.ts` UI fields (`view/trendMode/txFilter/...`) and `compute.ts filteredTx` are unused duplicates of live React state — divergence traps. Delete them.
- 🟢 **God files:** `mobile/lib/screens/trends.dart` (1211 lines, 16 cards), `mobile/lib/widgets/modals.dart` (931), `web/components/Trends.tsx` (521, 14 cards). Split per card.
- 🟢 **Duplication:** snapshot change/changePct computed 3× on web (`migrate.ts`, `store.ts`, `seed.ts`); mobile repeats bar-track and chart x-label code across 3–4 sites. Modal widgets holding a parent `WidgetRef` (`mobile/lib/widgets/modals.dart:252,546`) should be `ConsumerStatefulWidget`s.

---

## Quick wins (do these first)

1. **Fix the same-month check-in `change` bug on both platforms** (§2) — one-line-ish fix each, and it's the number users trust most (the dashboard chip).
2. **Make persistence corruption-safe** (§2) — validate state shape in `migrate`, and back up the raw blob before any reseed/import overwrite. Cheap insurance against the only *permanent-data-loss* path in the app.
3. **Guard web check-in from stamping every account `lastUpdated`** (`web/lib/store.ts:157-158`) — move two lines inside the existing `if`; restores the whole staleness feature.
4. **Add undo/confirm to transaction delete + mobile settle confirm** (§3) — small, removes the two easiest ways to destroy data by accident.
5. **Surface the date-range filter on mobile** (§1) — the engine already supports it; it's UI-only and closes the most visible parity gap.
