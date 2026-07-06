"use client";

import { useMemo, useState } from "react";
import { useStore } from "@/lib/store";
import { useSession } from "@/lib/session";
import { CATS, ASSET_CATS, LIAB_CATS } from "@/lib/constants";
import { totals } from "@/lib/compute";
import { uid, todayISO, parseNum, money } from "@/lib/format";
import { Icon } from "./ui";
import type { Account, Cadence } from "@/types";

/* First-launch guided setup. Local-first: onboarding IS the first data entry —
   the user picks the accounts they have, enters balances (net worth totals up
   live), and lands on a populated dashboard. Cloud sync is offered afterwards,
   once there's data worth syncing — never a prerequisite. The session store's
   `onboarded` flag is set on completion so this runs only once. */

type Step = "welcome" | "pick" | "balances" | "reveal" | "sync";
const STEPS: Step[] = ["welcome", "pick", "balances", "reveal", "sync"];

// Sensible starting selection so the flow feels alive, not blank.
const DEFAULT_PICKS = ["cash", "mf", "epf", "gold", "homeloan"];

function buildAccount(cat: string, value: number): Account {
  const c = CATS[cat];
  return {
    id: uid(),
    name: c.label,
    category: cat,
    type: c.type,
    currentValue: value,
    currency: "INR",
    lastUpdated: todayISO(),
    updateCadence: c.cadence as Cadence,
    isIlliquid: !!c.illiquid,
    excludeFromLiquid: !!c.illiquid,
    institution: "",
    notes: "",
    valueHistory: [{ date: todayISO(), value }],
  };
}

export default function Onboarding() {
  const completeSetup = useStore((s) => s.completeSetup);
  const loadSample = useStore((s) => s.loadSample);
  const completeOnboarding = useSession((s) => s.completeOnboarding);
  const user = useSession((s) => s.user);
  const signIn = useSession((s) => s.signIn);
  const signInWithProvider = useSession((s) => s.signInWithProvider);
  const setSyncEnabled = useSession((s) => s.setSyncEnabled);
  const backendIsMock = useSession((s) => s.backendIsMock);

  const [step, setStep] = useState<Step>("welcome");
  const [picked, setPicked] = useState<Record<string, boolean>>(() =>
    Object.fromEntries(DEFAULT_PICKS.map((k) => [k, true]))
  );
  const [values, setValues] = useState<Record<string, string>>({});

  // Sync step
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [busy, setBusy] = useState(false);
  const [authErr, setAuthErr] = useState<string | null>(null);

  const stepIdx = STEPS.indexOf(step);
  const selectedCats = useMemo(() => Object.keys(picked).filter((k) => picked[k]), [picked]);

  const accounts = useMemo(
    () => selectedCats.map((c) => buildAccount(c, parseNum(values[c] ?? ""))),
    [selectedCats, values]
  );
  const t = useMemo(() => totals(accounts), [accounts]);

  function toggle(cat: string) {
    setPicked((p) => ({ ...p, [cat]: !p[cat] }));
  }

  function goto(s: Step) {
    setStep(s);
    // Reset any transient auth error when navigating.
    setAuthErr(null);
  }

  /** Write the collected accounts + opening snapshot, then leave onboarding.
      If the user signed in during the sync step, turn sync on so the fresh data
      is pushed up. */
  function finish() {
    if (accounts.length) completeSetup(accounts);
    if (user) setSyncEnabled(true).catch(() => {});
    completeOnboarding();
  }

  function exploreSample() {
    loadSample();
    completeOnboarding();
  }

  async function runAuth(fn: () => Promise<void>) {
    setBusy(true);
    setAuthErr(null);
    try {
      await fn();
    } catch (e) {
      setAuthErr(e instanceof Error ? e.message : "Something went wrong.");
    } finally {
      setBusy(false);
    }
  }

  return (
    <div className="onboard">
      <div className="ob-card">
        <div className="ob-top">
          <div className="brand">
            <span className="mark" />
            <span>WealthJournal</span>
          </div>
          {step !== "welcome" && (
            <div className="ob-dots" aria-hidden="true">
              {STEPS.slice(1).map((s, i) => (
                <span key={s} className={"ob-dot" + (i <= stepIdx - 1 ? " on" : "")} />
              ))}
            </div>
          )}
        </div>

        <div className="ob-body" key={step}>
          {step === "welcome" && (
            <Welcome onStart={() => goto("pick")} onSample={exploreSample} />
          )}

          {step === "pick" && (
            <Pick picked={picked} onToggle={toggle} count={selectedCats.length} />
          )}

          {step === "balances" && (
            <Balances
              cats={selectedCats}
              values={values}
              onChange={(cat, v) => setValues((prev) => ({ ...prev, [cat]: v }))}
              net={t.netWorth}
            />
          )}

          {step === "reveal" && <Reveal totals={t} />}

          {step === "sync" && (
            <Sync
              user={user}
              email={email}
              password={password}
              busy={busy}
              error={authErr}
              backendIsMock={backendIsMock}
              onEmail={setEmail}
              onPassword={setPassword}
              onSignIn={() =>
                runAuth(async () => {
                  await signIn(email, password);
                  setPassword("");
                })
              }
              onProvider={(p) => runAuth(() => signInWithProvider(p))}
            />
          )}
        </div>

        <div className="ob-foot">{footer()}</div>
      </div>
    </div>
  );

  function footer() {
    if (step === "welcome") return null;

    const back = (
      <button className="btn ghost" onClick={() => goto(STEPS[stepIdx - 1])}>
        Back
      </button>
    );

    if (step === "pick")
      return (
        <>
          {back}
          <button className="btn primary" disabled={selectedCats.length === 0} onClick={() => goto("balances")}>
            Continue
          </button>
        </>
      );

    if (step === "balances")
      return (
        <>
          {back}
          <button className="btn primary" onClick={() => goto("reveal")}>
            See my net worth
          </button>
        </>
      );

    if (step === "reveal")
      return (
        <>
          {back}
          <button className="btn primary" onClick={() => goto("sync")}>
            Continue
          </button>
        </>
      );

    // sync
    return (
      <>
        <button className="btn ghost" onClick={finish}>
          {user ? "Done" : "Skip for now"}
        </button>
        <button className="btn primary" onClick={finish}>
          {user ? "Go to dashboard" : "Enter WealthJournal"}
        </button>
      </>
    );
  }
}

/* ── Steps ──────────────────────────────────────────────────────────────── */

function Welcome({ onStart, onSample }: { onStart: () => void; onSample: () => void }) {
  return (
    <div className="ob-welcome">
      <div className="ob-hero-art">
        <span className="ob-ring r1" />
        <span className="ob-ring r2" />
        <div className="ob-hero-mark">
          <Icon name="spark" />
        </div>
      </div>
      <h1>Your net worth, in one honest number.</h1>
      <p>Track everything you own and owe, watch the trend, and keep it entirely on your device. Setup takes a minute.</p>
      <div className="ob-cta">
        <button className="btn primary lg block" onClick={onStart}>
          Set up my net worth
        </button>
        <button className="btn lg block" onClick={onSample}>
          Explore with sample data
        </button>
      </div>
      <div className="ob-reassure">
        <Icon name="lock" /> Private by default — no account needed to start
      </div>
    </div>
  );
}

function Pick({
  picked,
  onToggle,
  count,
}: {
  picked: Record<string, boolean>;
  onToggle: (cat: string) => void;
  count: number;
}) {
  const chip = (cat: string) => {
    const c = CATS[cat];
    const on = !!picked[cat];
    return (
      <button
        key={cat}
        type="button"
        className={"ob-chip" + (on ? " on" : "")}
        aria-pressed={on}
        onClick={() => onToggle(cat)}
      >
        <span className="ob-chip-dot" style={{ background: c.color }} />
        {c.label}
        <span className="ob-chip-tick">
          <Icon name="check" />
        </span>
      </button>
    );
  };

  return (
    <div className="ob-step">
      <h2 className="ob-title">What do you have?</h2>
      <p className="ob-sub">Tap everything that applies. You can add, edit or remove anytime later.</p>

      <div className="ob-group-label">Things you own</div>
      <div className="ob-chips">{ASSET_CATS.map(chip)}</div>

      <div className="ob-group-label">Things you owe</div>
      <div className="ob-chips">{LIAB_CATS.map(chip)}</div>

      <p className="ob-hint">
        {count > 0 ? (
          <>
            Selected <b>{count}</b> — we&apos;ll ask for a balance next.
          </>
        ) : (
          "Pick at least one to continue."
        )}
      </p>
    </div>
  );
}

function Balances({
  cats,
  values,
  onChange,
  net,
}: {
  cats: string[];
  values: Record<string, string>;
  onChange: (cat: string, v: string) => void;
  net: number;
}) {
  const assets = cats.filter((c) => CATS[c].type === "asset");
  const liabs = cats.filter((c) => CATS[c].type === "liability");

  const row = (cat: string) => {
    const c = CATS[cat];
    return (
      <div className={"ob-brow" + (c.type === "liability" ? " liab" : "")} key={cat}>
        <span className="ob-chip-dot" style={{ background: c.color }} />
        <label className="ob-brow-name" htmlFor={"bal-" + cat}>
          {c.label}
        </label>
        <span className="ob-amt">
          <span>₹</span>
          <input
            id={"bal-" + cat}
            inputMode="numeric"
            placeholder="0"
            value={values[cat] ?? ""}
            onChange={(e) => onChange(cat, e.target.value)}
          />
        </span>
      </div>
    );
  };

  return (
    <div className="ob-step">
      <h2 className="ob-title">Add a balance for each</h2>
      <p className="ob-sub">Rough figures are fine — you can refine them at your monthly check-in.</p>

      {assets.length > 0 && (
        <>
          <div className="ob-group-label">Assets</div>
          {assets.map(row)}
        </>
      )}
      {liabs.length > 0 && (
        <>
          <div className="ob-group-label">Liabilities</div>
          {liabs.map(row)}
        </>
      )}

      <div className="ob-run">
        <div className="ob-run-card">
          <span className="ob-run-k">Net worth so far</span>
          <span className="ob-run-v num">{money(net)}</span>
        </div>
      </div>
    </div>
  );
}

function Reveal({ totals: t }: { totals: ReturnType<typeof totals> }) {
  const maxAL = Math.max(t.totalAssets, t.totalLiabilities, 1);
  return (
    <div className="ob-step ob-reveal">
      <div className="ob-nw-card">
        <div className="ob-confetti" aria-hidden="true">
          {Array.from({ length: 12 }).map((_, i) => (
            <span
              key={i}
              style={{
                left: 8 + i * 7.5 + "%",
                background: ["var(--accent)", "var(--gain)", "var(--decline)"][i % 3],
                animationDelay: i * 60 + "ms",
              }}
            />
          ))}
        </div>
        <div className="ob-nw-k">Your net worth</div>
        <div className="ob-nw-v num">{money(t.netWorth)}</div>
        <div className="ob-pill">
          <Icon name="spark" /> Baseline set — your trend line starts here
        </div>
      </div>

      <div className="ob-split">
        <div className="ob-tile">
          <div className="ob-tile-k">Assets</div>
          <div className="ob-tile-v gain num">{money(t.totalAssets)}</div>
          <div className="ob-tile-bar">
            <span style={{ width: "100%", background: "var(--gain)" }} />
          </div>
        </div>
        <div className="ob-tile">
          <div className="ob-tile-k">Liabilities</div>
          <div className="ob-tile-v dec num">{money(t.totalLiabilities)}</div>
          <div className="ob-tile-bar">
            <span style={{ width: Math.round((t.totalLiabilities / maxAL) * 100) + "%", background: "var(--decline)" }} />
          </div>
        </div>
      </div>

      <div className="ob-insight">
        <Icon name="spark" />
        <div>Nice start. Log a monthly check-in and this becomes a trend you can watch climb — we&apos;ll remind you, no pressure.</div>
      </div>
    </div>
  );
}

function Sync({
  user,
  email,
  password,
  busy,
  error,
  backendIsMock,
  onEmail,
  onPassword,
  onSignIn,
  onProvider,
}: {
  user: { email: string; name: string } | null;
  email: string;
  password: string;
  busy: boolean;
  error: string | null;
  backendIsMock: boolean;
  onEmail: (v: string) => void;
  onPassword: (v: string) => void;
  onSignIn: () => void;
  onProvider: (p: "google" | "apple") => void;
}) {
  if (user) {
    return (
      <div className="ob-step ob-sync-done">
        <div className="ob-sync-illo ok">
          <Icon name="check" />
        </div>
        <h2 className="ob-title">You&apos;re signed in.</h2>
        <p className="ob-sub">
          Signed in as <b>{user.email}</b>. Your net worth will sync across your devices — turn it off anytime in Settings.
        </p>
      </div>
    );
  }

  return (
    <div className="ob-step">
      <div className="ob-sync-illo">
        <Icon name="cloud" />
      </div>
      <h2 className="ob-title">Use it on your phone too?</h2>
      <p className="ob-sub">
        Optional. Sign in to sync this device with the WealthJournal app and keep a backup. Skip it and everything keeps
        working offline — your data stays on your device.
      </p>

      <form
        className="ob-form"
        onSubmit={(e) => {
          e.preventDefault();
          onSignIn();
        }}
      >
        <div className="field">
          <label htmlFor="ob-email">Email</label>
          <input
            id="ob-email"
            className="input"
            type="email"
            autoComplete="email"
            placeholder="you@example.com"
            value={email}
            onChange={(e) => onEmail(e.target.value)}
            required
          />
        </div>
        <div className="field">
          <label htmlFor="ob-pass">Password</label>
          <input
            id="ob-pass"
            className="input"
            type="password"
            autoComplete="new-password"
            placeholder="At least 6 characters"
            value={password}
            onChange={(e) => onPassword(e.target.value)}
            required
          />
        </div>
        {error && (
          <p className="help-line" role="alert" style={{ color: "var(--decline)", margin: "0 0 6px" }}>
            {error}
          </p>
        )}
        <button className="btn primary block" type="submit" disabled={busy}>
          {busy ? "Signing in…" : "Sign in & turn on sync"}
        </button>
      </form>

      <div className="or-row">
        <span>or</span>
      </div>
      <div className="ob-oauth">
        <button className="btn" type="button" disabled={busy} onClick={() => onProvider("google")}>
          Continue with Google
        </button>
        <button className="btn" type="button" disabled={busy} onClick={() => onProvider("apple")}>
          Continue with Apple
        </button>
      </div>

      {backendIsMock && (
        <p className="ob-note">
          Demo backend — sign-in is simulated on this device for now. The full flow is wired; a real provider drops in
          without any UI changes.
        </p>
      )}
    </div>
  );
}
