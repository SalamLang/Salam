import { useEffect, useRef, useState, type FormEvent, type KeyboardEvent } from "react";
import { api, ApiError, type AssistantPart, type AssistantQuery } from "./api";
import { AssistantChart, type ChartKind, type Series } from "./AssistantChart";
import { fmtNum } from "./format";
import { IconDownload, IconSend } from "./icons";
import { CopyButton, Markdown } from "./Markdown";
import { t } from "./i18n";

type Turn = { role: "user"; content: string } | { role: "assistant"; content: string; parts: AssistantPart[] };

const EXAMPLES = [
  t("چند تا کاربر داریم؟", "How many users do we have?"),
  t("چند کاربر در ۲۴ ساعت اخیر پیام داشته‌اند؟", "How many users sent a message in the last 24 hours?"),
  t("مصرف توکن روزانه در ۳۰ روز اخیر را نمودار کن", "Chart daily token usage over the last 30 days"),
  t("آیا کسی از ایجنت سلام در تلگرام استفاده می‌کند؟", "Is anyone using the Salam agent on Telegram?"),
];

const NUMBER = /^-?\d+(\.\d+)?$/;

let kept: Turn[] = [];

function shown(cell: string | null): string {
  if (cell === null) return "-";
  return NUMBER.test(cell) && !/^-?0\d/.test(cell) && cell.length < 16 ? fmtNum(Number(cell)) : cell;
}

function chartOf(q: AssistantQuery): { kind: ChartKind; labels: string[]; series: Series[] } | null {
  const kind = q.view as ChartKind;
  if (!["bar", "hbar", "line", "area", "donut"].includes(kind)) return null;
  const columns = q.columns ?? [];
  const rows = q.rows ?? [];
  if (columns.length < 2 || columns.length > 7 || rows.length === 0) return null;
  if (rows.some((r) => r.slice(1).some((c) => c !== null && !NUMBER.test(c)))) return null;
  if (kind === "donut" && (rows.length > 6 || columns.length !== 2)) return null;
  return {
    kind: kind === "bar" && rows.length > 62 ? "line" : kind,
    labels: rows.map((r) => r[0] ?? "-"),
    series: columns.slice(1).map((name, i) => ({ name, values: rows.map((r) => Number(r[i + 1] ?? 0)) })),
  };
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
  a.download = "result.csv";
  a.click();
  setTimeout(() => URL.revokeObjectURL(url), 1000);
}

function DataTable({ q }: { q: AssistantQuery }) {
  return (
    <div className="table-wrap viz-table">
      <table className="data-table">
        <thead>
          <tr>
            {q.columns?.map((c, i) => (
              <th key={i} scope="col" dir="auto">
                {c}
              </th>
            ))}
          </tr>
        </thead>
        <tbody>
          {q.rows?.map((r, i) => (
            <tr key={i}>
              {r.map((c, j) => (
                <td key={j} dir="auto">
                  {shown(c)}
                </td>
              ))}
            </tr>
          ))}
          {q.rows?.length === 0 && (
            <tr>
              <td colSpan={q.columns?.length || 1} className="empty-cell">
                {t("نتیجه‌ای نبود.", "No rows.")}
              </td>
            </tr>
          )}
        </tbody>
      </table>
    </div>
  );
}

function QueryCard({ q }: { q: AssistantQuery }) {
  const [asTable, setAsTable] = useState(false);
  const chart = q.error ? null : chartOf(q);
  const stat = !q.error && q.view === "stat" && q.rows?.length === 1;
  return (
    <figure className="assist-result">
      <div className="assist-result-head">
        <figcaption dir="auto">{q.title}</figcaption>
        {chart && (
          <button type="button" className="button ghost small" aria-pressed={asTable} onClick={() => setAsTable(!asTable)}>
            {asTable ? t("نمودار", "Chart") : t("جدول", "Table")}
          </button>
        )}
        {!q.error && (q.rows?.length ?? 0) > 0 && (
          <button type="button" className="icon-button small" title={t("دریافت CSV", "Download CSV")} aria-label={t("دریافت CSV", "Download CSV")} onClick={() => downloadCsv(q)}>
            <IconDownload width={16} height={16} />
          </button>
        )}
      </div>
      {q.error ? (
        <p className="assist-error">
          {t("این پرس‌وجو اجرا نشد:", "This query did not run:")} <bdi>{q.error}</bdi>
        </p>
      ) : stat ? (
        <div className="assist-stats">
          {q.columns?.map((c, i) => (
            <div key={i} dir="auto">
              <span>{c}</span>
              <strong>{shown(q.rows![0][i])}</strong>
            </div>
          ))}
        </div>
      ) : chart && !asTable ? (
        <AssistantChart {...chart} />
      ) : (
        <DataTable q={q} />
      )}
      {q.truncated && <p className="muted small">{t(`فقط ${fmtNum(q.rows?.length ?? 0)} ردیف اول نشان داده شده است.`, `Only the first ${fmtNum(q.rows?.length ?? 0)} rows are shown.`)}</p>}
      <details className="assist-sql" open={!!q.error}>
        <summary>
          SQL <span className="muted">{t(`${fmtNum(q.ms)} میلی‌ثانیه`, `${fmtNum(q.ms)} ms`)}</span>
        </summary>
        <pre dir="ltr">
          <code>{q.sql}</code>
        </pre>
        <CopyButton text={q.sql} />
      </details>
    </figure>
  );
}

export function AdminAssistant() {
  const [turns, setTurns] = useState<Turn[]>(kept);
  const [draft, setDraft] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");
  const end = useRef<HTMLDivElement>(null);
  const run = useRef(0);

  useEffect(() => {
    kept = turns;
  }, [turns]);

  useEffect(() => {
    if (turns.length || busy) end.current?.scrollIntoView({ block: "nearest", behavior: "smooth" });
  }, [turns.length, busy]);

  useEffect(() => () => void run.current++, []);

  const ask = async (question: string) => {
    const content = question.trim();
    if (!content || busy) return;
    const next: Turn[] = [...turns, { role: "user", content }];
    const mine = ++run.current;
    setTurns(next);
    setDraft("");
    setError("");
    setBusy(true);
    try {
      const res = await api.adminAssistant(next.map((m) => ({ role: m.role, content: m.content.slice(0, 4000) })));
      kept = [...next, { role: "assistant", content: res.content, parts: res.parts }];
      if (mine === run.current) setTurns(kept);
    } catch (e) {
      kept = turns;
      if (mine !== run.current) return;
      setTurns(turns);
      setDraft(content);
      setError(e instanceof ApiError ? e.message : t("پرسش ناموفق بود.", "The question failed."));
    } finally {
      if (mine === run.current) setBusy(false);
    }
  };

  const submit = (e: FormEvent) => {
    e.preventDefault();
    void ask(draft);
  };

  const onKey = (e: KeyboardEvent<HTMLTextAreaElement>) => {
    if (e.key !== "Enter" || e.shiftKey || e.nativeEvent.isComposing) return;
    e.preventDefault();
    void ask(draft);
  };

  return (
    <div className="assist">
      {turns.length === 0 && (
        <section className="card panel assist-intro">
          <h3>{t("از داده‌های سرویس بپرسید", "Ask about your service data")}</h3>
          <p className="muted">
            {t(
              "دستیار برای پرسش شما کوئری SQL می‌نویسد و کوئری فقط به صورت خواندنی روی پایگاه داده اجرا می‌شود. پرسش و ساختار جدول‌ها برای مدل فرستاده می‌شود، ولی نتیجه‌ها نه.",
              "The assistant writes SQL for your question and it runs read-only on the database. Your question and the table layout go to the model; the results do not.",
            )}
          </p>
          <div className="assist-examples">
            {EXAMPLES.map((x) => (
              <button key={x} type="button" className="button ghost small" onClick={() => void ask(x)}>
                {x}
              </button>
            ))}
          </div>
        </section>
      )}
      <div className="assist-thread" aria-live="polite">
        {turns.map((m, i) =>
          m.role === "user" ? (
            <p key={i} className="assist-question" dir="auto">
              {m.content}
            </p>
          ) : (
            <div key={i} className="card panel assist-answer">
              {m.parts.map((p, j) => (p.type === "text" ? <Markdown key={j} text={p.text} /> : <QueryCard key={j} q={p} />))}
            </div>
          ),
        )}
        {busy && <p className="muted assist-busy">{t("در حال بررسی داده‌ها...", "Looking at the data...")}</p>}
      </div>
      {error && (
        <p className="assist-error" role="alert">
          {error}
        </p>
      )}
      <form className="assist-form card" onSubmit={submit}>
        <textarea dir="auto" rows={2} maxLength={4000} value={draft} placeholder={t("پرسش خود را بنویسید...", "Write your question...")} aria-label={t("پرسش", "Question")} onChange={(e) => setDraft(e.target.value)} onKeyDown={onKey} />
        <button type="submit" className="button primary" disabled={busy || !draft.trim()} aria-label={t("فرستادن", "Send")}>
          <IconSend width={18} height={18} />
        </button>
        {turns.length > 0 && (
          <button type="button" className="button ghost small" disabled={busy} onClick={() => setTurns([])}>
            {t("گفت‌وگوی تازه", "New chat")}
          </button>
        )}
      </form>
      <div ref={end} />
    </div>
  );
}
