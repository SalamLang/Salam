import { useLayoutEffect, useRef, useState } from "react";
import { fmtCompact, fmtDay, fmtNum } from "./format";
import { t } from "./i18n";

export type ChartKind = "bar" | "hbar" | "line" | "area" | "donut";
export type Series = { name: string; values: number[] };

const HEIGHT = 260;
const PAD = { top: 12, right: 12, bottom: 28, left: 46 };

export function axisLabel(label: string): string {
  return /^\d{4}-\d{2}-\d{2}$/.test(label) ? fmtDay(label) : label;
}

function color(i: number): string {
  return `var(--viz-${(i % 6) + 1})`;
}

function niceTop(max: number): number {
  if (max <= 0) return 1;
  const step = 10 ** Math.floor(Math.log10(max));
  return ([1, 2, 4, 5, 8, 10].find((m) => m * step >= max) ?? 10) * step;
}

function useWidth() {
  const ref = useRef<HTMLDivElement>(null);
  const [width, setWidth] = useState(640);
  useLayoutEffect(() => {
    const el = ref.current;
    if (!el) return;
    const measure = () => setWidth(Math.max(240, Math.floor(el.clientWidth)));
    measure();
    const watch = new ResizeObserver(measure);
    watch.observe(el);
    return () => watch.disconnect();
  }, []);
  return { ref, width };
}

function Legend({ names }: { names: string[] }) {
  return (
    <ul className="viz-legend">
      {names.map((name, i) => (
        <li key={name + i}>
          <i style={{ background: color(i) }} />
          <span dir="auto">{name}</span>
        </li>
      ))}
    </ul>
  );
}

function Tip({ label, rows }: { label: string; rows: { name: string; value: number; index: number }[] }) {
  return (
    <div className="viz-tip" role="status">
      <strong dir="auto">{label}</strong>
      {rows.map((r) => (
        <span key={r.index}>
          <i style={{ background: color(r.index) }} />
          <span dir="auto">{r.name}</span>
          <b>{fmtNum(r.value)}</b>
        </span>
      ))}
    </div>
  );
}

function Cartesian({ kind, labels, series }: { kind: "bar" | "line" | "area"; labels: string[]; series: Series[] }) {
  const { ref, width } = useWidth();
  const [hover, setHover] = useState<number | null>(null);
  const top = niceTop(Math.max(0, ...series.flatMap((s) => s.values)));
  const low = Math.min(0, ...series.flatMap((s) => s.values));
  const floor = low < 0 ? -niceTop(-low) : 0;
  const plotW = width - PAD.left - PAD.right;
  const plotH = HEIGHT - PAD.top - PAD.bottom;
  const slot = plotW / Math.max(1, labels.length);
  const y = (v: number) => PAD.top + plotH - ((v - floor) / (top - floor)) * plotH;
  const x = (i: number) => PAD.left + slot * (i + 0.5);
  const barW = Math.max(1, Math.min(28, (slot * 0.72) / series.length - 2));
  const every = Math.max(1, Math.ceil(labels.length / Math.max(1, Math.floor(plotW / 84))));
  const ticks = [0, 0.25, 0.5, 0.75, 1].map((f) => floor + (top - floor) * f);
  return (
    <div className="viz-plot" ref={ref} dir="ltr" onPointerLeave={() => setHover(null)}>
      <svg width={width} height={HEIGHT} role="img" aria-label={series.map((s) => s.name).join(", ")}>
        {ticks.map((v) => (
          <g key={v}>
            <line className="viz-grid" x1={PAD.left} x2={width - PAD.right} y1={y(v)} y2={y(v)} />
            <text className="viz-axis" x={PAD.left - 6} y={y(v) + 4} textAnchor="end">
              {fmtCompact(v)}
            </text>
          </g>
        ))}
        {hover !== null && <rect className="viz-band" x={PAD.left + slot * hover} y={PAD.top} width={slot} height={plotH} />}
        {kind === "bar"
          ? series.map((s, si) =>
              s.values.map((v, i) => {
                const h = Math.abs(y(v) - y(0));
                const r = Math.min(4, barW / 2, h);
                const left = x(i) - (series.length * (barW + 2)) / 2 + si * (barW + 2) + 1;
                const sign = v < 0 ? 1 : -1;
                return <path key={`${si}-${i}`} fill={color(si)} d={`M${left} ${y(0)}v${sign * (h - r)}q0 ${sign * r} ${r} ${sign * r}h${barW - 2 * r}q${r} 0 ${r} ${-sign * r}v${-sign * (h - r)}z`} />;
              }),
            )
          : series.map((s, si) => {
              const line = s.values.map((v, i) => `${i ? "L" : "M"}${x(i)} ${y(v)}`).join("");
              return (
                <g key={si}>
                  {kind === "area" && <path fill={color(si)} opacity={0.14} d={`${line}L${x(s.values.length - 1)} ${y(0)}L${x(0)} ${y(0)}z`} />}
                  <path fill="none" stroke={color(si)} strokeWidth={2} strokeLinejoin="round" d={line} />
                  {s.values.map((v, i) => (hover === i || s.values.length === 1 ? <circle key={i} className="viz-dot" cx={x(i)} cy={y(v)} r={4.5} fill={color(si)} /> : null))}
                </g>
              );
            })}
        {labels.map((label, i) =>
          i % every === 0 ? (
            <text key={i} className="viz-axis" x={x(i)} y={HEIGHT - 8} textAnchor="middle">
              {label.length > 12 ? `${label.slice(0, 11)}…` : label}
            </text>
          ) : null,
        )}
        {labels.map((_, i) => (
          <rect key={i} fill="transparent" x={PAD.left + slot * i} y={0} width={slot} height={HEIGHT} onPointerEnter={() => setHover(i)} onPointerDown={() => setHover(i)} />
        ))}
      </svg>
      {hover !== null && hover < labels.length && <Tip label={labels[hover]} rows={series.map((s, index) => ({ name: s.name, value: s.values[hover], index }))} />}
    </div>
  );
}

function Horizontal({ labels, series }: { labels: string[]; series: Series[] }) {
  const top = Math.max(1, ...series.flatMap((s) => s.values));
  return (
    <ul className="viz-hbars">
      {labels.map((label, i) => (
        <li key={i}>
          <span className="viz-hbar-label" dir="auto" title={label}>
            {label}
          </span>
          <span className="viz-hbar-stack">
            {series.map((s, si) => (
              <span key={si} className="viz-hbar-row" title={`${label}, ${s.name}: ${fmtNum(s.values[i])}`}>
                <span className="viz-hbar-track">
                  <i style={{ width: `${Math.max(0, (s.values[i] / top) * 100)}%`, background: color(si) }} />
                </span>
                <b>{fmtNum(s.values[i])}</b>
              </span>
            ))}
          </span>
        </li>
      ))}
    </ul>
  );
}

function Donut({ labels, series }: { labels: string[]; series: Series }) {
  const [hover, setHover] = useState<number | null>(null);
  const total = series.values.reduce((a, v) => a + Math.max(0, v), 0);
  let at = 0;
  return (
    <div className="viz-donut">
      <svg width={180} height={180} viewBox="0 0 42 42" role="img" aria-label={series.name}>
        {series.values.map((v, i) => {
          const share = total > 0 ? (Math.max(0, v) / total) * 100 : 0;
          const start = at;
          at += share;
          return <circle key={i} cx={21} cy={21} r={15.915} fill="none" stroke={color(i)} strokeWidth={hover === i ? 8 : 6.5} strokeDasharray={`${Math.max(0, share - 0.6)} ${100 - Math.max(0, share - 0.6)}`} strokeDashoffset={25 - start} onPointerEnter={() => setHover(i)} onPointerLeave={() => setHover(null)} />;
        })}
        <text className="viz-donut-total" x={21} y={22.5} textAnchor="middle">
          {fmtCompact(hover === null ? total : series.values[hover])}
        </text>
      </svg>
      <ul className="viz-legend column">
        {labels.map((label, i) => (
          <li key={i} onPointerEnter={() => setHover(i)} onPointerLeave={() => setHover(null)}>
            <i style={{ background: color(i) }} />
            <span dir="auto">{label}</span>
            <b>
              {fmtNum(series.values[i])} ({fmtNum(total > 0 ? Math.round((series.values[i] / total) * 100) : 0)}
              {t("٪", "%")})
            </b>
          </li>
        ))}
      </ul>
    </div>
  );
}

export function AssistantChart({ kind, labels: raw, series }: { kind: ChartKind; labels: string[]; series: Series[] }) {
  const labels = raw.map(axisLabel);
  if (kind === "donut") return <Donut labels={labels} series={series[0]} />;
  return (
    <>
      {series.length > 1 && <Legend names={series.map((s) => s.name)} />}
      {kind === "hbar" ? <Horizontal labels={labels} series={series} /> : <Cartesian kind={kind} labels={labels} series={series} />}
    </>
  );
}
