"use client";

import { useState } from "react";
import { useStore } from "@/lib/store";
import { useUI } from "./ctx";
import { CATS, ASSET_CATS, LIAB_CATS, CADENCE_LABEL } from "@/lib/constants";
import { findAcc } from "@/lib/compute";
import { uid, todayISO, parseNum } from "@/lib/format";
import type { Cadence } from "@/types";

export default function AccountModal({ editingId, onClose }: { editingId: string | null; onClose: () => void }) {
  const ui = useUI();
  const addAccount = useStore((s) => s.addAccount);
  const updateAccount = useStore((s) => s.updateAccount);
  const deleteAccount = useStore((s) => s.deleteAccount);
  const a = editingId ? findAcc(editingId) : null;

  const [name, setName] = useState(a?.name ?? "");
  const [type, setType] = useState<"asset" | "liability">(a?.type ?? "asset");
  const [category, setCategory] = useState(a?.category ?? "cash");
  const [value, setValue] = useState(a ? String(a.currentValue) : "");
  const [institution, setInstitution] = useState(a?.institution ?? "");
  const [cadence, setCadence] = useState<string>(a?.updateCadence ?? CATS[a?.category ?? "cash"].cadence);
  const [notes, setNotes] = useState(a?.notes ?? "");
  const [illiquid, setIlliquid] = useState(a ? a.isIlliquid : !!CATS.cash.illiquid);
  const [exclude, setExclude] = useState(a ? a.excludeFromLiquid : !!CATS.cash.illiquid);
  const [nameErr, setNameErr] = useState(false);
  const [valErr, setValErr] = useState(false);

  const cats = type === "asset" ? ASSET_CATS : LIAB_CATS;

  function onTypeChange(newType: "asset" | "liability") {
    setType(newType);
    const list = newType === "asset" ? ASSET_CATS : LIAB_CATS;
    const c = list[0];
    setCategory(c);
    syncFromCat(c);
  }
  function syncFromCat(catKey: string) {
    const c = CATS[catKey];
    if (!c) return;
    setCadence(c.cadence);
    if (!a) { setIlliquid(!!c.illiquid); setExclude(!!c.illiquid); }
  }

  function save() {
    const nm = name.trim();
    const okName = !!nm;
    const okVal = !(value.trim() === "" || isNaN(parseNum(value)) || parseNum(value) < 0);
    setNameErr(!okName);
    setValErr(!okVal);
    if (!okName || !okVal) return;
    const v = parseNum(value);
    if (editingId && a) {
      updateAccount(
        editingId,
        {
          name: nm,
          type,
          category,
          currentValue: v,
          institution: institution.trim(),
          notes: notes.trim(),
          updateCadence: cadence,
          isIlliquid: illiquid,
          excludeFromLiquid: exclude,
        },
        v
      );
      ui.toast("Account updated");
    } else {
      addAccount({
        id: uid(),
        name: nm,
        category,
        type,
        currentValue: v,
        currency: "INR",
        lastUpdated: todayISO(),
        updateCadence: cadence as Cadence,
        isIlliquid: illiquid,
        excludeFromLiquid: exclude,
        institution: institution.trim(),
        notes: notes.trim(),
        valueHistory: [{ date: todayISO(), value: v }],
      });
      ui.toast("Account added");
    }
    onClose();
  }

  return (
    <div className="modal" role="dialog" aria-modal="true" aria-labelledby="account-modal-title">
      <h3 id="account-modal-title">{a ? "Edit account" : "Add account"}</h3>
      <div className={"field" + (nameErr ? " invalid" : "")}>
        <label htmlFor="m-name">Name</label>
        <input className="input" id="m-name" value={name} autoComplete="off" onChange={(e) => setName(e.target.value)} autoFocus />
        <div className="err">Give the account a name.</div>
      </div>
      <div className="field">
        <label htmlFor="m-type">Kind</label>
        <select className="input" id="m-type" value={type} onChange={(e) => onTypeChange(e.target.value as "asset" | "liability")}>
          <option value="asset">Asset — something you own</option>
          <option value="liability">Liability — something you owe</option>
        </select>
      </div>
      <div className="field">
        <label htmlFor="m-cat">Category</label>
        <select className="input" id="m-cat" value={category} onChange={(e) => { setCategory(e.target.value); syncFromCat(e.target.value); }}>
          {cats.map((c) => <option key={c} value={c}>{CATS[c].label}</option>)}
        </select>
      </div>
      <div className={"field" + (valErr ? " invalid" : "")}>
        <label htmlFor="m-val">Current value (₹)</label>
        <input className="input num" id="m-val" inputMode="numeric" value={value} placeholder="0" onChange={(e) => setValue(e.target.value)} />
        <div className="err">Enter a value of zero or more.</div>
      </div>
      <div className="row2">
        <div className="field">
          <label htmlFor="m-inst">Institution <span className="muted-2" style={{ fontWeight: 400 }}>(optional)</span></label>
          <input className="input" id="m-inst" value={institution} autoComplete="off" onChange={(e) => setInstitution(e.target.value)} />
        </div>
        <div className="field">
          <label htmlFor="m-cad">Update cadence</label>
          <select className="input" id="m-cad" value={cadence} onChange={(e) => setCadence(e.target.value)}>
            {Object.keys(CADENCE_LABEL).map((c) => <option key={c} value={c}>{CADENCE_LABEL[c]}</option>)}
          </select>
        </div>
      </div>
      <div className="field">
        <label htmlFor="m-notes">Notes <span className="muted-2" style={{ fontWeight: 400 }}>(optional)</span></label>
        <textarea className="input" id="m-notes" maxLength={200} value={notes} onChange={(e) => setNotes(e.target.value)} />
      </div>
      <div className="toggle">
        <div className="lbl">Illiquid<small>Not easily converted to cash (property, vehicles)</small></div>
        <label className="switch">
          <input type="checkbox" checked={illiquid} onChange={(e) => setIlliquid(e.target.checked)} />
          <span className="track" /><span className="knob" />
        </label>
      </div>
      <div className="toggle">
        <div className="lbl">Exclude from liquid net worth<small>Leave out of the &quot;liquid&quot; view</small></div>
        <label className="switch">
          <input type="checkbox" checked={exclude} onChange={(e) => setExclude(e.target.checked)} />
          <span className="track" /><span className="knob" />
        </label>
      </div>
      <div className="modal-actions">
        {a ? (
          <button
            className="btn danger"
            onClick={() => {
              if (window.confirm(`Delete "${a.name}"? This removes it and its history. (Snapshots already saved stay put.)`)) {
                deleteAccount(a.id);
                ui.toast("Account deleted");
                onClose();
              }
            }}
          >
            Delete
          </button>
        ) : (
          <button className="btn" onClick={onClose}>Cancel</button>
        )}
        <button className="btn primary" onClick={save}>{a ? "Save changes" : "Add account"}</button>
      </div>
    </div>
  );
}
