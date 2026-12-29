import { useState, type MouseEvent } from "react";
import { api, ApiError, type AssistantQuery } from "./api";
import { AssistantChart, axisLabel, type ChartKind, type Series } from "./AssistantChart";
import { fmtNum } from "./format";
import { IconDownload, IconEdit, IconRefresh, IconTag } from "./icons";
import { CopyButton } from "./Markdown";
import { t } from "./i18n";

const NUMBER = /^-?\d+(\.\d+)?$/;
const DAY = /^\d{4}-\d{2}-\d{2}$/;

const VIEW_NAMES: Record<string, string> = {
  stat: t("آمار", "Figures"),
  table: t("جدول", "Table"),
  bar: t("ستونی", "Columns"),
  hbar: t("میله‌ای", "Bars"),
  line: t("خطی", "Line"),
  area: t("مساحتی", "Area"),
  donut: t("دایره‌ای", "Donut"),
};

function numeric(cell: string | null): boolean {
  return cell !== null && NUMBER.test(cell) && !/^-?0\d/.test(cell) && cell.length < 16;
}

function shown(cell: string | null): string {
  if (cell === null) return "-";
  if (DAY.test(cell)) return axisLabel(cell);
  return numeric(cell) ? fmtNum(Number(cell)) : cell;
}

function chartData(q: AssistantQuery): { labels: string[]; series: Series[] } | null {
  const columns = q.columns ?? [];
  const rows = q.rows ?? [];
  if (columns.length < 2 || columns.length > 7 || rows.length === 0 || columns[0] === "user_id") return null;
  if (rows.some((r) => r.slice(1).some((c) => c !== null && !NUMBER.test(c)))) return null;
  return {
    labels: rows.map((r) => r[0] ?? "-"),
    series: columns.slice(1).map((name, i) => ({ name, values: rows.map((r) => Number(r[i + 1] ?? 0)) })),
  };
}

function viewsFor(q: AssistantQuery): string[] {
  const out: string[] = [];
  if (q.rows?.length === 1) out.push("stat");
  const data = chartData(q);
  if (data) {
    if (data.labels.length <= 62) out.push("bar", "hbar");
    if (data.labels.length > 1) out.push("line", "area");
    if (data.labels.length <= 6 && data.series.length === 1) out.push("donut");
  }
  out.push("table");
  return out;
}

function downloadCsv(q: AssistantQuery) {
  const cell = (c: string | null) => {
    const v = c ?? "";
    const safe = /^[=+\-@\t\r]/.test(v) && !NUMBER.test(v) ? `'${v}` : v;
    return `"${safe.replace(/"/g, '""')}"`;
  };
  const text = [q.columns ?? [], ...(q.rows ?? [])].map((r) => r.map(cell).join(",")).join("\r\n");
  const url = URL.createObjectURL(new Blob(["\ufeff" + text], { type: "text/csv;charset=utf-8" }));
  const a = document.createElement("a");
  a.href = url;
  a.download = `${q.title || "result"}.csv`;
  a.click();
  setTimeout(() => URL.revokeObjectURL(url), 1000);
}

function compare(a: string | null, b: string | null): number {
  if (a === null || b === null) return a === b ? 0 : a === null ? -1 : 1;
  return numeric(a) && numeric(b) ? Number(a) - Number(b) : a.localeCompare(b);
}

function DataTable({ q, onNavigate }: { q: AssistantQuery; onNavigate: (path: string) => void }) {
  const [sort, setSort] = useState<{ column: number; dir: 1 | -1 } | null>(null);
  const columns = q.columns ?? [];
  const rows = sort ? [...(q.rows ?? [])].sort((a, b) => compare(a[sort.column], b[sort.column]) * sort.dir) : (q.rows ?? []);
  const numbers = columns.map((c, i) => c !== "user_id" && rows.every((r) => r[i] === null || numeric(r[i])));
  const open = (e: MouseEvent, path: string) => {
    if (e.metaKey || e.ctrlKey || e.shiftKey || e.button !== 0) return;
    e.preventDefault();
    onNavigate(path);
  };
  return (
    <div className="table-wrap assist-table">
      <table className="data-table">
        <thead>
          <tr>
            {columns.map((c, i) => (
              <th key={i} scope="col" className={numbers[i] ? "num" : ""} aria-sort={sort?.column === i ? (sort.dir === 1 ? "ascending" : "descending") : "none"}>
                <button type="button" onClick={() => setSort({ column: i, dir: sort?.column === i && sort.dir === -1 ? 1 : -1 })}>
                  <bdi>{c === "user_id" ? t("حساب", "Account") : c}</bdi>
                  {sort?.column === i && <span aria-hidden="true">{sort.dir === 1 ? "↑" : "↓"}</span>}
                </button>
              </th>
            ))}
          </tr>
        </thead>
        <tbody>
          {rows.map((r, i) => (
            <tr key={i}>
              {r.map((c, j) => (
                <td key={j} className={numbers[j] ? "num" : ""}>
                  {columns[j] === "user_id" && c && Number(c) > 0 ? (
                    <a className="link" href={`/admin/users/${c}`} onClick={(e) => open(e, `/admin/users/${c}`)}>
                      #{c}
                    </a>
                  ) : (
                    <bdi>{shown(c)}</bdi>
                  )}
                </td>
              ))}
            </tr>
          ))}
          {rows.length === 0 && (
            <tr>
              <td colSpan={columns.length || 1} className="empty-cell">
                {t("نتیجه‌ای نبود.", "No rows.")}
              </td>
            </tr>
          )}
        </tbody>
      </table>
    </div>
  );
}

function Peak({ labels, series }: { labels: string[]; series: Series }) {
  const top = series.values.indexOf(Math.max(...series.values));
  const last = series.values.length - 1;
  return (
    <p className="assist-note">
      <span>
        {t("بیشترین", "Peak")}: <b>{fmtNum(series.values[top])}</b> <bdi>{axisLabel(labels[top])}</bdi>
      </span>
      <span>
        {t("آخرین", "Latest")}: <b>{fmtNum(series.values[last])}</b> <bdi>{axisLabel(labels[last])}</bdi>
      </span>
    </p>
  );
}

export function QueryCard({ q, pinned, onPin, onChange, onNavigate }: { q: AssistantQuery; pinned: boolean; onPin: () => void; onChange: (next: AssistantQuery) => void; onNavigate: (path: string) => void }) {
  const [editing, setEditing] = useState(false);
  const [sql, setSql] = useState(q.sql);
  const [busy, setBusy] = useState(false);
  const [failed, setFailed] = useState("");
  const views = q.error ? [] : viewsFor(q);
  const view = views.includes(q.view) ? q.view : "table";
  const data = q.error || view === "stat" || view === "table" ? null : chartData(q);
  const wide = view === "table" || (view === "stat" ? (q.columns?.length ?? 0) > 2 : view !== "donut");

  const run = async (text: string) => {
    setBusy(true);
    setFailed("");
    try {
      const res = await api.adminAssistantRun([{ view: q.view, title: q.title, sql: text }]);
      setSql(res.parts[0].sql);
      onChange(res.parts[0]);
    } catch (e) {
      setFailed(e instanceof ApiError ? e.message : t("اجرا ناموفق بود.", "Could not run it."));
    } finally {
      setBusy(false);
    }
  };

  const tool = (label: string, icon: React.ReactNode, onClick: () => void, pressed?: boolean, disabled?: boolean) => (
    <button type="button" className={`assist-tool${pressed ? " active" : ""}`} title={label} aria-label={label} aria-pressed={pressed} disabled={disabled} onClick={onClick}>
      {icon}
    </button>
  );

  return (
    <figure className={`card assist-card${wide ? " wide" : ""}${busy ? " busy" : ""}`} aria-busy={busy}>
      <div className="assist-card-head">
        <figcaption>
          <bdi>{q.title || t("نتیجه", "Result")}</bdi>
        </figcaption>
        {views.length > 1 && (
          <select className="assist-view" aria-label={t("نوع نمایش", "View as")} value={view} onChange={(e) => onChange({ ...q, view: e.target.value })}>
            {views.map((v) => (
              <option key={v} value={v}>
                {VIEW_NAMES[v]}
              </option>
            ))}
          </select>
        )}
        {!q.error && tool(pinned ? t("برداشتن سنجاق", "Unpin") : t("سنجاق به داشبورد", "Pin to dashboard"), <IconTag width={15} height={15} />, onPin, pinned)}
        {tool(t("اجرای دوباره", "Run again"), <IconRefresh width={15} height={15} />, () => void run(q.sql), undefined, busy)}
        {!q.error && (q.rows?.length ?? 0) > 0 && tool(t("دریافت CSV", "Download CSV"), <IconDownload width={15} height={15} />, () => downloadCsv(q))}
        {tool(t("دیدن و ویرایش SQL", "View and edit SQL"), <IconEdit width={15} height={15} />, () => setEditing(!editing), editing)}
      </div>
      {q.error ? (
        <p className="assist-error">
          {t("این پرس‌وجو اجرا نشد:", "This query did not run:")} <bdi>{q.error}</bdi>
        </p>
      ) : view === "stat" ? (
        <div className="assist-stats">
          {q.columns?.map((c, i) => (
            <div key={i}>
              <span>
                <bdi>{c}</bdi>
              </span>
              <strong>
                <bdi>{shown(q.rows![0][i])}</bdi>
              </strong>
            </div>
          ))}
        </div>
      ) : data ? (
        <>
          <AssistantChart kind={view as ChartKind} {...data} />
          {data.series.length === 1 && data.labels.length > 2 && data.labels.every((x) => DAY.test(x)) && <Peak labels={data.labels} series={data.series[0]} />}
        </>
      ) : (
        <DataTable q={q} onNavigate={onNavigate} />
      )}
      {q.truncated && <p className="assist-note">{t(`فقط ${fmtNum(q.rows?.length ?? 0)} ردیف اول نشان داده شده است.`, `Only the first ${fmtNum(q.rows?.length ?? 0)} rows are shown.`)}</p>}
      {failed && (
        <p className="assist-error" role="alert">
          {failed}
        </p>
      )}
      {editing && (
        <div className="assist-sql">
          <textarea dir="ltr" spellCheck={false} rows={Math.min(14, Math.max(3, Math.ceil(sql.length / 70)))} value={sql} aria-label="SQL" onChange={(e) => setSql(e.target.value)} />
          <div>
            <button type="button" className="button primary small" disabled={busy || !sql.trim()} onClick={() => void run(sql)}>
              {t("اجرا", "Run")}
            </button>
            <CopyButton text={sql} />
            <span className="muted small">{t(`${fmtNum(q.ms)} میلی‌ثانیه`, `${fmtNum(q.ms)} ms`)}</span>
          </div>
        </div>
      )}
    </figure>
  );
}
