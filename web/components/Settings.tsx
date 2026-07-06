"use client";

import { useRef, useState } from "react";
import { useStore } from "@/lib/store";
import { useAppState, useUI } from "./ctx";
import { ordinal } from "@/lib/format";
import { exportJSON, exportCSV } from "@/lib/io";
import { isValidState } from "@/lib/migrate";
import { Icon, ViewTitle } from "./ui";
import CloudSync from "./CloudSync";

const PRE_IMPORT_BACKUP_KEY = "networth.v1.before-import";

export default function Settings() {
  const state = useAppState();
  const ui = useUI();
  const setSetting = useStore((s) => s.setSetting);
  const replace = useStore((s) => s.replace);
  const wipeAll = useStore((s) => s.wipeAll);
  const fileRef = useRef<HTMLInputElement>(null);
  const [importError, setImportError] = useState<string | null>(null);
  const s = state.settings;

  function onImport(e: React.ChangeEvent<HTMLInputElement>) {
    const file = e.target.files?.[0];
    if (!file) return;
    setImportError(null);
    const reader = new FileReader();
    reader.onload = () => {
      try {
        const data = JSON.parse(String(reader.result));
        if (!isValidState(data)) throw new Error("Shape mismatch");
        if (!window.confirm("Replace all current data with this backup? Your existing data will be overwritten.")) {
          if (fileRef.current) fileRef.current.value = "";
          return;
        }
        try {
          localStorage.setItem(PRE_IMPORT_BACKUP_KEY, JSON.stringify(useStore.getState().state));
        } catch {}
        replace(data);
        document.documentElement.setAttribute("data-theme", useStore.getState().state.settings.theme || "light");
        ui.go("dashboard");
        ui.toast("Backup restored");
      } catch {
        setImportError("Couldn't read that file — it doesn't look like a Net Worth backup.");
      }
      if (fileRef.current) fileRef.current.value = "";
    };
    reader.readAsText(file);
  }

  function clearAll() {
    if (!window.confirm("Clear ALL data from this browser? This removes every account and snapshot and cannot be undone. Make sure you've exported a backup first.")) return;
    if (!window.confirm("Really clear everything? This is your last chance to cancel.")) return;
    wipeAll();
    ui.go("dashboard");
    ui.toast("All data cleared");
  }

  return (
    <>
      <ViewTitle title="Settings" sub="Your preferences and your data — all of it stays on this device." />

      <div className="card">
        <div className="section-h"><h2>Check-in reminder</h2></div>
        <div className="field" style={{ margin: 0 }}>
          <label htmlFor="setRemind">Remind me around day</label>
          <select className="input" id="setRemind" style={{ maxWidth: 200 }} value={s.reminderDay} onChange={(e) => setSetting("reminderDay", parseInt(e.target.value, 10))}>
            {Array.from({ length: 28 }, (_, i) => i + 1).map((d) => (
              <option key={d} value={d}>{d}{ordinal(d)} of the month</option>
            ))}
          </select>
          <div className="hint">A single gentle nudge on the dashboard — no notifications, no streaks.</div>
        </div>
      </div>

      <div className="card section-block">
        <div className="section-h"><h2>Appearance</h2></div>
        <div className="toggle" style={{ borderTop: 0, paddingTop: 0 }}>
          <div className="lbl">Calm dark theme<small>Easy on the eyes for an evening check-in</small></div>
          <label className="switch">
            <input type="checkbox" checked={s.theme === "dark"} onChange={(e) => setSetting("theme", e.target.checked ? "dark" : "light")} />
            <span className="track" /><span className="knob" />
          </label>
        </div>
        <div className="toggle">
          <div className="lbl">Compact numbers<small>Show ₹1.23 Cr / ₹45.6 L on the dashboard</small></div>
          <label className="switch">
            <input type="checkbox" checked={s.compactNumbers} onChange={(e) => setSetting("compactNumbers", e.target.checked)} />
            <span className="track" /><span className="knob" />
          </label>
        </div>
      </div>

      <div className="card section-block">
        <div className="section-h"><h2>Your data</h2></div>
        <p className="help-line" style={{ margin: "-4px 0 16px" }}>All data stays in this browser only. Export regularly to back up.</p>
        <div className="set-group" style={{ display: "grid", gap: 10 }}>
          <button className="btn block" onClick={() => { exportJSON(state); ui.toast("Backup downloaded"); }}>Export JSON · full backup</button>
          <button className="btn block" onClick={() => fileRef.current?.click()}>Import JSON · restore from backup</button>
          <button className="btn block" onClick={() => { exportCSV(state); ui.toast("CSV downloaded"); }}>Export CSV · accounts &amp; snapshots</button>
        </div>
        {importError && <p className="help-line" role="alert" style={{ color: "var(--decline)", marginTop: 10 }}>{importError}</p>}
        <input ref={fileRef} type="file" accept="application/json,.json" style={{ display: "none" }} onChange={onImport} />
      </div>

      <CloudSync />

      <div className="card section-block">
        <div className="section-h"><h2 style={{ color: "var(--decline)" }}>Danger zone</h2></div>
        <p className="help-line" style={{ margin: "-4px 0 16px" }}>This permanently removes every account and snapshot from this browser. Export first.</p>
        <button className="btn danger" onClick={clearAll}><Icon name="trash" /> Clear all data</button>
      </div>

      <p className="help-line" style={{ textAlign: "center", margin: "26px 0 0" }}>Private by design · local-first · cloud sync only if you ask for it · no tracking</p>
    </>
  );
}
