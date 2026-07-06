"use client";

import { useState } from "react";
import { useSession } from "@/lib/session";
import { relDate } from "@/lib/format";
import { Icon } from "./ui";

/* Optional cloud sync. Local-first: this whole panel does nothing to your
   data until you sign in AND flip the toggle on. The default backend is a
   built-in demo (see lib/sync.ts) — the UI is identical once a real provider
   is wired in. */

function statusLabel(status: string, lastSyncedAt: string | null): string {
  if (status === "syncing") return "Syncing…";
  if (status === "error") return "Sync error";
  if (status === "ok" || lastSyncedAt) return "Synced " + relDate(lastSyncedAt);
  return "Not synced yet";
}

export default function CloudSync() {
  const user = useSession((s) => s.user);
  const syncEnabled = useSession((s) => s.syncEnabled);
  const syncStatus = useSession((s) => s.syncStatus);
  const syncError = useSession((s) => s.syncError);
  const lastSyncedAt = useSession((s) => s.lastSyncedAt);
  const backendLabel = useSession((s) => s.backendLabel);
  const backendIsMock = useSession((s) => s.backendIsMock);
  const signIn = useSession((s) => s.signIn);
  const signInWithProvider = useSession((s) => s.signInWithProvider);
  const signOut = useSession((s) => s.signOut);
  const setSyncEnabled = useSession((s) => s.setSyncEnabled);
  const syncNow = useSession((s) => s.syncNow);

  const [showForm, setShowForm] = useState(false);
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  async function run(fn: () => Promise<void>) {
    setBusy(true);
    setError(null);
    try {
      await fn();
    } catch (e) {
      setError(e instanceof Error ? e.message : "Something went wrong.");
    } finally {
      setBusy(false);
    }
  }

  async function onSignIn(e: React.FormEvent) {
    e.preventDefault();
    await run(async () => {
      await signIn(email, password);
      await setSyncEnabled(true);
      setShowForm(false);
      setPassword("");
    });
  }

  // ── Signed out ──────────────────────────────────────────────────────────
  if (!user) {
    return (
      <div className="card section-block">
        <div className="section-h"><h2>Cloud sync <span className="pill-soft">Optional</span></h2></div>
        <p className="help-line" style={{ margin: "-4px 0 16px" }}>
          WealthJournal works fully offline — your data lives on this device. Sign in to also keep an
          encrypted-in-transit copy in the cloud and use it on another device. Nothing syncs until you turn it on.
        </p>

        {!showForm ? (
          <button className="btn block" onClick={() => setShowForm(true)}>
            <Icon name="cloud" /> Sign in to enable sync
          </button>
        ) : (
          <form onSubmit={onSignIn} className="set-group" style={{ display: "grid", gap: 10 }}>
            <div className="field" style={{ margin: 0 }}>
              <label htmlFor="syncEmail">Email</label>
              <input id="syncEmail" className="input" type="email" autoComplete="email" placeholder="you@example.com"
                value={email} onChange={(e) => setEmail(e.target.value)} required />
            </div>
            <div className="field" style={{ margin: 0 }}>
              <label htmlFor="syncPass">Password</label>
              <input id="syncPass" className="input" type="password" autoComplete="current-password" placeholder="At least 6 characters"
                value={password} onChange={(e) => setPassword(e.target.value)} required />
            </div>
            {error && <p className="help-line" role="alert" style={{ color: "var(--decline)", margin: 0 }}>{error}</p>}
            <button className="btn primary block" type="submit" disabled={busy}>{busy ? "Signing in…" : "Sign in & turn on sync"}</button>
            <div className="or-row"><span>or</span></div>
            <button className="btn block" type="button" disabled={busy} onClick={() => run(async () => { await signInWithProvider("google"); await setSyncEnabled(true); setShowForm(false); })}>Continue with Google</button>
            <button className="btn block" type="button" disabled={busy} onClick={() => run(async () => { await signInWithProvider("apple"); await setSyncEnabled(true); setShowForm(false); })}>Continue with Apple</button>
            <button className="linkish" type="button" onClick={() => { setShowForm(false); setError(null); }}>Cancel</button>
          </form>
        )}
        {backendIsMock && (
          <p className="help-line" style={{ marginTop: 12, color: "var(--text-3)", fontSize: 12 }}>
            Demo backend — sign-in is simulated on this device (no real server yet). The full flow is wired; a real
            provider drops in without UI changes.
          </p>
        )}
      </div>
    );
  }

  // ── Signed in ───────────────────────────────────────────────────────────
  return (
    <div className="card section-block">
      <div className="section-h"><h2>Cloud sync</h2></div>

      <div className="sync-acct">
        <div className="sync-avatar">{(user.name || user.email).slice(0, 1).toUpperCase()}</div>
        <div style={{ minWidth: 0 }}>
          <div className="sync-email" title={user.email}>{user.email}</div>
          <div className="help-line" style={{ margin: 0 }}>Signed in via {backendLabel}</div>
        </div>
      </div>

      <div className="toggle">
        <div className="lbl">Sync to cloud<small>Keep this device&apos;s data backed up and available elsewhere</small></div>
        <label className="switch">
          <input type="checkbox" checked={syncEnabled} disabled={busy}
            onChange={(e) => run(() => setSyncEnabled(e.target.checked))} />
          <span className="track" /><span className="knob" />
        </label>
      </div>

      {syncEnabled && (
        <div className="sync-status">
          <span className={"sync-dot " + syncStatus} />
          <span>{statusLabel(syncStatus, lastSyncedAt)}</span>
          <button className="btn ghost" style={{ marginLeft: "auto", padding: "6px 12px" }} disabled={busy || syncStatus === "syncing"}
            onClick={() => run(() => syncNow())}>Sync now</button>
        </div>
      )}
      {syncStatus === "error" && syncError && (
        <p className="help-line" role="alert" style={{ color: "var(--decline)", marginTop: 8 }}>{syncError}</p>
      )}

      <button className="btn block" style={{ marginTop: 14 }} disabled={busy} onClick={() => run(() => signOut())}>Sign out</button>
      {error && <p className="help-line" role="alert" style={{ color: "var(--decline)", marginTop: 8 }}>{error}</p>}
    </div>
  );
}
