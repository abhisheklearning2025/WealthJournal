"use client";

import { ICON } from "@/lib/constants";
import { money } from "@/lib/format";
import { useUI } from "./ctx";

export function Icon({ name, className }: { name: keyof typeof ICON; className?: string }) {
  return <span className={className} style={{ display: "inline-flex" }} dangerouslySetInnerHTML={{ __html: ICON[name] }} />;
}

export function EmptyState({
  title,
  body,
  cta,
  onCta,
  icon = "plus",
}: {
  title: string;
  body: string;
  cta: string;
  onCta: () => void;
  icon?: keyof typeof ICON;
}) {
  return (
    <div className="card empty">
      <div className="e-mark">
        <Icon name={icon} />
      </div>
      <h3>{title}</h3>
      <p>{body}</p>
      <button className="btn primary lg" onClick={onCta}>
        {cta}
      </button>
    </div>
  );
}

/** A horizontal progress bar row (assets vs liabilities, spend categories, …). */
export function BarRow({
  label,
  value,
  max,
  color,
  displayVal,
}: {
  label: string;
  value: number;
  max: number;
  color: string;
  displayVal?: number;
}) {
  const pct = max > 0 ? Math.min(100, (value / max) * 100) : 0;
  const dv = displayVal === undefined ? value : displayVal;
  return (
    <div className="bar-row">
      <div className="top">
        <span className="muted">{label}</span>
        <span className="v num">{money(dv)}</span>
      </div>
      <div className="bar-track">
        <div className="bar-fill" style={{ width: `${pct}%`, background: color }} />
      </div>
    </div>
  );
}

export function SectionH({ title, right }: { title: string; right?: React.ReactNode }) {
  return (
    <div className="section-h">
      <h2>{title}</h2>
      {right}
    </div>
  );
}

/** A colored category dot (tinted square + solid inner circle). */
export function Dot({ color, size = 30, inner = 11, square }: { color: string; size?: number; inner?: number; square?: boolean }) {
  return (
    <span className="acct-dot" style={{ background: color + "1f", width: size, height: size }}>
      <i style={{ background: color, width: inner, height: inner, borderRadius: square ? 2 : "50%", display: "block" }} />
    </span>
  );
}

export function ViewTitle({ title, sub }: { title: string; sub?: string }) {
  return (
    <>
      <h1 className="view-title">{title}</h1>
      {sub && <p className="view-sub">{sub}</p>}
    </>
  );
}

export function NavLink({ to, children, className }: { to: string; children: React.ReactNode; className?: string }) {
  const ui = useUI();
  return (
    <a
      href="#"
      className={className}
      onClick={(e) => {
        e.preventDefault();
        ui.go(to);
      }}
      onKeyDown={(e) => {
        if (e.key === " ") {
          e.preventDefault();
          ui.go(to);
        }
      }}
    >
      {children}
    </a>
  );
}
