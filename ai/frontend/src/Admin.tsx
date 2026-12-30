import { Fragment, useCallback, useEffect, useLayoutEffect, useRef, useState, type FormEvent } from "react";
import { api, ApiError, PAGE_SIZE, type AdminApp, type AdminChatRow, type AdminPlan, type AdminTelegram, type AdminKey, type AdminPlatforms, type AdminSubscription, type AdminGuest, type AdminSession, type AdminSummary, type Campaign, type CampaignDay, type Discount, type DiscountKind, type GuestMessage, type AdminUpload, type AdminUser, type ApiRequest, type AppEvent, type Chat, type EventFilters, type Payment, type PlanId, type RequestFilters, type UsagePeriod, type UsagePeriodKey, type UsageTotals } from "./api";
import { EventList } from "./Events";
import { fmtCompact, fmtCost, fmtDate, fmtDateTime, fmtDay, fmtMonth, fmtNum, fmtRelative, tokenSplit } from "./format";
import { Select } from "./Select";
import { PasswordDialog, type PasswordTarget } from "./PasswordDialog";
import { IconActivity, IconBadgeCheck, IconChart, IconChat, IconClose, IconDownload, IconKey, IconSearch, IconShield, IconSpark, IconUsers } from "./icons";
import { AdminAssistant } from "./AdminAssistant";
import { fmtSize } from "./Attach";
import { Markdown } from "./Markdown";
import { RequestList } from "./Requests";
import { confirmDialog, Subject } from "./Confirm";
import { t } from "./i18n";
import { autoDir } from "./dir";
import { planName, registerPlans } from "./Plans";
import { Checkbox } from "./Checkbox";
import { SearchField } from "./SearchField";
import { Registrations } from "./Registrations";

export type Picked = { id: number; name: string } | null;
type UsageMode = "all" | "chat" | "api";
type ChartMode = "calls" | "tokens";

const USAGE_MODES: { id: UsageMode; label: string }[] = [
  { id: "all", label: t("همه", "All") },
  { id: "chat", label: t("گفت‌وگو", "Chat") },
  { id: "api", label: "API" },
];

const CHART_MODES: { id: ChartMode; label: string }[] = [
  { id: "calls", label: t("فراخوانی‌ها", "Calls") },
  { id: "tokens", label: t("توکن‌ها", "Tokens") },
];

const PERIOD_LABELS: Record<UsagePeriodKey, string> = {
  today: t("امروز", "Today"),
  week: t("این هفته", "This week"),
  month: t("این ماه", "This month"),
  last_month: t("ماه قبل", "Last month"),
  all: t("کل", "All time"),
};

function errText(e: unknown, fallback: string): string {
  return e instanceof ApiError ? e.message : fallback;
}

function exactTitle(n: number): string | undefined {
  return Math.abs(n) >= 10000 ? fmtNum(n) : undefined;
}

export function Tile({ label, value, sub, tone, compact, display }: { label: string; value: number; sub?: string; tone?: "danger"; compact?: boolean; display?: string }) {
  return (
    <div className={`card tile ${tone || ""}`}>
      <span className="tile-label">{label}</span>
      <strong className="tile-value" title={compact ? exactTitle(value) : undefined}>
        {display ?? (compact ? fmtCompact(value) : fmtNum(value))}
      </strong>
      {sub && <span className="tile-sub">{sub}</span>}
    </div>
  );
}

function Segmented<T extends string>({ label, options, value, onChange }: { label: string; options: { id: T; label: string }[]; value: T; onChange: (v: T) => void }) {
  return (
    <div className="tabs seg-tabs" role="group" aria-label={label}>
      {options.map((o) => (
        <button key={o.id} type="button" className={o.id === value ? "active" : ""} aria-pressed={o.id === value} onClick={() => onChange(o.id)}>
          {o.label}
        </button>
      ))}
    </div>
  );
}

function pickUsage(p: UsagePeriod, mode: UsageMode): UsageTotals {
  if (mode === "chat") return p.chat;
  if (mode === "api") return p.api;
  return {
    count: p.chat.count + p.api.count,
    input: p.chat.input + p.api.input,
    output: p.chat.output + p.api.output,
    reasoning: p.chat.reasoning + p.api.reasoning,
    cache_read: p.chat.cache_read + p.api.cache_read,
    cache_write: p.chat.cache_write + p.api.cache_write,
    cost: p.chat.cost + p.api.cost,
    cost_in: p.chat.cost_in + p.api.cost_in,
    cost_out: p.chat.cost_out + p.api.cost_out,
  };
}

function periodSub(p: UsagePeriod): string {
  if (p.key === "month" || p.key === "last_month") return fmtMonth(p.from);
  return "";
}

function CompactCell({ n }: { n: number }) {
  return <td title={exactTitle(n)}>{fmtCompact(n)}</td>;
}

function UsageTiles({ usage }: { usage: UsagePeriod[] }) {
  const find = (key: UsagePeriodKey) => usage.find((p) => p.key === key);
  const today = find("today");
  const month = find("month");
  const all = find("all");
  const tile = (label: string, p: UsagePeriod | undefined) => {
    if (!p) return null;
    const tk = tokenSplit(pickUsage(p, "all"));
    return <Tile key={p.key} label={label} value={tk.total} compact sub={t(`${fmtCompact(tk.input)} ورودی، ${fmtCompact(tk.output)} خروجی`, `${fmtCompact(tk.input)} in, ${fmtCompact(tk.output)} out`)} />;
  };
  const monthTotals = month ? pickUsage(month, "all") : null;
  const monthCost = monthTotals ? monthTotals.cost : 0;
  return (
    <div className="tiles">
      {tile(t("توکن‌های امروز", "Tokens today"), today)}
      {tile(month ? t(`توکن‌های ${fmtMonth(month.from)}`, `Tokens in ${fmtMonth(month.from)}`) : t("توکن‌های این ماه", "Tokens this month"), month)}
      {tile(t("توکن‌های کل", "Tokens all time"), all)}
      {month && monthCost > 0 && <Tile label={t("هزینه‌ی این ماه", "Cost this month")} value={monthCost} display={fmtCost(monthCost)} sub={monthTotals ? t(`${fmtCost(monthTotals.cost_in)} ورودی، ${fmtCost(monthTotals.cost_out)} خروجی`, `${fmtCost(monthTotals.cost_in)} in, ${fmtCost(monthTotals.cost_out)} out`) : fmtMonth(month.from)} />}
    </div>
  );
}

function UsagePanel({ usage }: { usage: UsagePeriod[] }) {
  const [mode, setMode] = useState<UsageMode>("all");
  const rows = usage.map((p) => ({ p, t: pickUsage(p, mode) }));
  const showCost = rows.some((r) => r.t.cost > 0);
  const countLabel = mode === "chat" ? t("پاسخ", "Replies") : mode === "api" ? t("درخواست", "Requests") : t("پاسخ و درخواست", "Replies and requests");
  return (
    <section className="card panel">
      <div className="panel-head">
        <h3>{t("مصرف توکن", "Token usage")}</h3>
        <Segmented label={t("منبع مصرف", "Usage source")} options={USAGE_MODES} value={mode} onChange={setMode} />
      </div>
      <div className="table-wrap">
        <table className="data-table">
          <thead>
            <tr>
              <th scope="col">{t("دوره", "Period")}</th>
              <th scope="col">{countLabel}</th>
              <th scope="col">{t("ورودی", "Input")}</th>
              <th scope="col">{t("خروجی", "Output")}</th>
              <th scope="col">{t("کش", "Cache")}</th>
              <th scope="col">{t("جمع", "Total")}</th>
              {showCost && <th scope="col">{t("هزینه‌ی ورودی", "Input cost")}</th>}
              {showCost && <th scope="col">{t("هزینه‌ی خروجی", "Output cost")}</th>}
              {showCost && <th scope="col">{t("هزینه‌ی کل", "Total cost")}</th>}
            </tr>
          </thead>
          <tbody>
            {rows.map(({ p, t: tot }) => {
              const sp = tokenSplit(tot);
              const sub = periodSub(p);
              return (
                <tr key={p.key}>
                  <td title={p.key === "all" ? undefined : t(`${fmtDateTime(p.from)} تا ${fmtDateTime(p.to)}`, `${fmtDateTime(p.from)} to ${fmtDateTime(p.to)}`)}>
                    <span className="strong">{PERIOD_LABELS[p.key] || p.key}</span>
                    {sub && <span className="cell-sub">{sub}</span>}
                  </td>
                  <td>{fmtNum(tot.count)}</td>
                  <CompactCell n={sp.input} />
                  <CompactCell n={sp.output} />
                  <CompactCell n={sp.cache} />
                  <td className="strong" title={exactTitle(sp.total)}>
                    {fmtCompact(sp.total)}
                  </td>
                  {showCost && <td dir="ltr">{tot.cost_in > 0 ? fmtCost(tot.cost_in) : <span className="muted">-</span>}</td>}
                  {showCost && <td dir="ltr">{tot.cost_out > 0 ? fmtCost(tot.cost_out) : <span className="muted">-</span>}</td>}
                  {showCost && <td dir="ltr" className="strong">{tot.cost > 0 ? fmtCost(tot.cost) : <span className="muted">-</span>}</td>}
                </tr>
              );
            })}
          </tbody>
        </table>
      </div>
      <p className="muted small usage-note">
        {t("ورودی شامل توکن‌های کش هم هست و ستون کش همان بخش را جدا نشان می‌دهد. خروجی شامل توکن‌های استدلال است. هزینه‌ها به دلار است؛ سهم ورودی (با کش) و خروجی از قیمت مدل محاسبه می‌شود و برای ردیف‌های قدیمی تخمینی است. «همه» جمع گفت‌وگوهای سایت و درخواست‌های API است.", "Input includes cached tokens, and the cache column shows that part on its own. Output includes reasoning tokens. Costs are in US dollars; the input (cache included) and output shares come from the model's prices and are estimates for older rows. 'All' is site chats plus API requests.")}
      </p>
    </section>
  );
}

function DailyPanel({ daily }: { daily: AdminSummary["daily"] }) {
  const [mode, setMode] = useState<ChartMode>("calls");
  return (
    <section className="card panel">
      <div className="panel-head">
        <h3>{mode === "tokens" ? t("مصرف توکن در ۱۴ روز گذشته", "Token usage in the last 14 days") : t("فراخوانی‌های MCP و درخواست‌های API در ۱۴ روز گذشته", "MCP calls and API requests in the last 14 days")}</h3>
        <Segmented label={t("داده‌ی نمودار", "Chart data")} options={CHART_MODES} value={mode} onChange={setMode} />
      </div>
      <DailyChart daily={daily} mode={mode} />
    </section>
  );
}

function DailyChart({ daily, mode }: { daily: AdminSummary["daily"]; mode: ChartMode }) {
  const wrap = useRef<HTMLDivElement>(null);
  const [width, setWidth] = useState(640);
  const [hover, setHover] = useState<number | null>(null);

  useLayoutEffect(() => {
    const el = wrap.current;
    if (!el) return;
    const measure = () => setWidth(Math.max(240, Math.floor(el.clientWidth)));
    measure();
    const ro = new ResizeObserver(measure);
    ro.observe(el);
    return () => ro.disconnect();
  }, []);

  const height = 200;
  const top = 12;
  const bottom = 28;
  const axis = 44;
  const plotW = width - axis;
  const plotH = height - top - bottom;
  const tokens = mode === "tokens";
  const va = (d: AdminSummary["daily"][number]) => (tokens ? d.tokens_in || 0 : d.calls);
  const vb = (d: AdminSummary["daily"][number]) => (tokens ? d.tokens_out || 0 : d.api);
  const ca = tokens ? "in" : "mcp";
  const cb = tokens ? "out" : "api";
  const fmtAxis = tokens ? fmtCompact : fmtNum;
  const max = Math.max(1, ...daily.map((d) => Math.max(va(d), vb(d))));
  const nice = (() => {
    const p = 10 ** Math.floor(Math.log10(max));
    for (const m of [1, 2, 2.5, 5, 10]) if (m * p >= max) return m * p;
    return max;
  })();
  const n = Math.max(1, daily.length);
  const slot = plotW / n;
  const gap = 2;
  const groupW = Math.max(8, Math.min(44, slot - 6));
  const barW = (groupW - gap) / 2;
  const gx = (i: number) => plotW - (i + 1) * slot + (slot - groupW) / 2;
  const y = (v: number) => top + plotH - (v / nice) * plotH;
  const ticks = [0, nice / 2, nice];
  const labelEvery = slot < 34 ? 2 : 1;
  const totalA = daily.reduce((s, d) => s + va(d), 0);
  const totalB = daily.reduce((s, d) => s + vb(d), 0);

  const bar = (bx: number, by: number, bw: number, bh: number) => {
    if (bh <= 0) return "";
    const r = Math.min(3, bw / 2, bh);
    return `M${bx},${by + bh}V${by + r}Q${bx},${by} ${bx + r},${by}H${bx + bw - r}Q${bx + bw},${by} ${bx + bw},${by + r}V${by + bh}Z`;
  };

  const hovered = hover !== null ? daily[hover] : null;

  return (
    <div className="chart" ref={wrap}>
      <svg
        width={width}
        height={height}
        role="img"
        aria-label={
          tokens
            ? t(`نمودار ${fmtNum(daily.length)} روز گذشته: روی هم ${fmtNum(totalA)} توکن ورودی و ${fmtNum(totalB)} توکن خروجی`, `Chart of the last ${fmtNum(daily.length)} days: ${fmtNum(totalA)} input tokens and ${fmtNum(totalB)} output tokens in total`)
            : t(`نمودار ${fmtNum(daily.length)} روز گذشته: روی هم ${fmtNum(totalA)} فراخوانی MCP و ${fmtNum(totalB)} درخواست API`, `Chart of the last ${fmtNum(daily.length)} days: ${fmtNum(totalA)} MCP calls and ${fmtNum(totalB)} API requests in total`)
        }
        onMouseLeave={() => setHover(null)}
      >
        {ticks.map((t) => (
          <g key={t}>
            <line className="chart-grid" x1={0} x2={plotW} y1={y(t)} y2={y(t)} />
            <text className="chart-label" x={plotW + 8} y={y(t)} dominantBaseline="middle" textAnchor="start">
              {fmtAxis(t)}
            </text>
          </g>
        ))}
        {daily.map((d, i) => {
          const x0 = gx(i);
          const mcpX = x0 + barW + gap;
          const label = tokens
            ? t(`${fmtDay(d.day)}: ${fmtNum(va(d))} توکن ورودی، ${fmtNum(vb(d))} توکن خروجی`, `${fmtDay(d.day)}: ${fmtNum(va(d))} input tokens, ${fmtNum(vb(d))} output tokens`)
            : t(`${fmtDay(d.day)}: ${fmtNum(d.calls)} فراخوانی MCP، ${fmtNum(d.api)} درخواست API، ${fmtNum(d.users)} کاربر`, `${fmtDay(d.day)}: ${fmtNum(d.calls)} MCP calls, ${fmtNum(d.api)} API requests, ${fmtNum(d.users)} users`);
          return (
            <g key={d.day}>
              <path className={`chart-bar ${ca} ${hover === i ? "active" : ""}`} d={bar(mcpX, y(va(d)), barW, top + plotH - y(va(d)))} />
              <path className={`chart-bar ${cb} ${hover === i ? "active" : ""}`} d={bar(x0, y(vb(d)), barW, top + plotH - y(vb(d)))} />
              <rect
                className="chart-hit"
                x={plotW - (i + 1) * slot}
                y={top}
                width={slot}
                height={plotH}
                tabIndex={0}
                role="img"
                aria-label={label}
                onMouseEnter={() => setHover(i)}
                onFocus={() => setHover(i)}
                onBlur={() => setHover(null)}
              />
              {(daily.length - 1 - i) % labelEvery === 0 && (
                <text className="chart-label" x={x0 + groupW / 2} y={height - 8} textAnchor="middle">
                  {fmtDay(d.day)}
                </text>
              )}
            </g>
          );
        })}
        <line className="chart-axis" x1={0} x2={plotW} y1={top + plotH} y2={top + plotH} />
      </svg>
      {hovered && hover !== null && (
        <div
          className="chart-tip"
          style={{ left: Math.min(width - 90, Math.max(90, gx(hover) + groupW / 2)), top: Math.max(0, y(Math.max(va(hovered), vb(hovered))) - 8) }}
          aria-hidden="true"
        >
          <strong>{fmtDay(hovered.day)}</strong>
          {tokens ? (
            <>
              <span>
                <i className={`swatch ${ca}`} />
                {fmtNum(va(hovered))} {t("توکن ورودی", "input tokens")}
              </span>
              <span>
                <i className={`swatch ${cb}`} />
                {fmtNum(vb(hovered))} {t("توکن خروجی", "output tokens")}
              </span>
              <span>
                {fmtNum(hovered.tokens_cache || 0)} {t("توکن کش (از ورودی)", "cache tokens (part of input)")}
              </span>
            </>
          ) : (
            <>
              <span>
                <i className="swatch mcp" />
                {fmtNum(hovered.calls)} {t("فراخوانی MCP", "MCP calls")}
              </span>
              <span>
                <i className="swatch api" />
                {fmtNum(hovered.api)} {t("درخواست API", "API requests")}
              </span>
              <span>{fmtNum(hovered.users)} {t("کاربر", "users")}</span>
            </>
          )}
        </div>
      )}
      <ul className="chart-legend">
        <li>
          <span className={`swatch ${ca}`} aria-hidden="true" />
          {tokens ? t("توکن‌های ورودی", "Input tokens") : t("فراخوانی‌های MCP", "MCP calls")}
        </li>
        <li>
          <span className={`swatch ${cb}`} aria-hidden="true" />
          {tokens ? t("توکن‌های خروجی", "Output tokens") : t("درخواست‌های API", "API requests")}
        </li>
      </ul>
      <details className="chart-table">
        <summary>{t("نمایش جدول داده‌ها", "Show data table")}</summary>
        <div className="table-wrap">
          <table className="data-table">
            <thead>
              {tokens ? (
                <tr>
                  <th scope="col">{t("روز", "Day")}</th>
                  <th scope="col">{t("توکن ورودی", "Input tokens")}</th>
                  <th scope="col">{t("توکن خروجی", "Output tokens")}</th>
                  <th scope="col">{t("از ورودی: کش", "Of input: cache")}</th>
                  <th scope="col">{t("جمع", "Total")}</th>
                </tr>
              ) : (
                <tr>
                  <th scope="col">{t("روز", "Day")}</th>
                  <th scope="col">{t("فراخوانی MCP", "MCP calls")}</th>
                  <th scope="col">{t("درخواست API", "API requests")}</th>
                  <th scope="col">{t("کاربر", "User")}</th>
                </tr>
              )}
            </thead>
            <tbody>
              {daily.map((d) =>
                tokens ? (
                  <tr key={d.day}>
                    <td>{fmtDay(d.day)}</td>
                    <td>{fmtNum(va(d))}</td>
                    <td>{fmtNum(vb(d))}</td>
                    <td>{fmtNum(d.tokens_cache || 0)}</td>
                    <td>{fmtNum(va(d) + vb(d))}</td>
                  </tr>
                ) : (
                  <tr key={d.day}>
                    <td>{fmtDay(d.day)}</td>
                    <td>{fmtNum(d.calls)}</td>
                    <td>{fmtNum(d.api)}</td>
                    <td>{fmtNum(d.users)}</td>
                  </tr>
                ),
              )}
            </tbody>
          </table>
        </div>
      </details>
    </div>
  );
}

function TopList({ title, items, ltr }: { title: string; items: { name: string; count: number }[]; ltr?: boolean }) {
  const max = Math.max(1, ...items.map((i) => i.count));
  return (
    <section className="card panel">
      <h3>{title}</h3>
      {items.length === 0 ? (
        <p className="empty-list">{t("هنوز داده‌ای نیست.", "No data yet.")}</p>
      ) : (
        <ol className="top-list">
          {items.map((it) => (
            <li key={it.name}>
              <div className="top-row">
                {ltr ? (
                  <code dir="ltr">{it.name}</code>
                ) : (
                  <span>
                    <bdi>{it.name}</bdi>
                  </span>
                )}
                <span className="top-count">{fmtNum(it.count)}</span>
              </div>
              <span className="meter" aria-hidden="true">
                <i style={{ width: `${(it.count / max) * 100}%` }} />
              </span>
            </li>
          ))}
        </ol>
      )}
    </section>
  );
}

function Users({ picked, notify, onNavigate }: { picked: Picked; notify: (msg: string, ok?: boolean) => void; onNavigate: (path: string) => void }) {
  const [target, setTarget] = useState<PasswordTarget | null>(null);
  const [saved, setSaved] = useState(0);
  const [q, setQ] = useState("");
  const [query, setQuery] = useState("");
  const [offset, setOffset] = useState(0);
  const [data, setData] = useState<{
    users: AdminUser[];
    total: number;
    plain_ready?: boolean;
    desktop_plain_ready?: boolean;
  } | null>(null);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState("");

  useEffect(() => {
    const t = window.setTimeout(() => {
      setQuery(q.trim());
      setOffset(0);
    }, 350);
    return () => window.clearTimeout(t);
  }, [q]);

  useEffect(() => {
    let live = true;
    setLoading(true);
    setError("");
    api
      .adminUsers(query, offset)
      .then((r) => live && setData(r))
      .catch((e) => live && setError(errText(e, t("بارگذاری کاربران ناموفق بود.", "Could not load users."))))
      .finally(() => live && setLoading(false));
    return () => {
      live = false;
    };
  }, [query, offset, saved]);

  const total = data?.total ?? 0;
  const from = total === 0 ? 0 : offset + 1;
  const to = Math.min(total, offset + (data?.users.length ?? 0));

  return (
    <section className="card panel">
      <div className="panel-head">
        <h3>{t("کاربران", "Users")}</h3>
        <label className="search">
          <IconSearch width={16} height={16} />
          <span className="sr-only">{t("جست‌وجوی کاربر", "Search users")}</span>
          <input type="search" dir={autoDir(q, t("جست‌وجوی نام یا ایمیل", "Search name or email"))} value={q} onChange={(e) => setQ(e.target.value)} placeholder={t("جست‌وجوی نام یا ایمیل", "Search name or email")} />
        </label>
      </div>
      {data && data.plain_ready === false && (
        <p className="policy-warn" role="status">
          {t("موتور پروفایل ساده ندارد (AI_ENGINE_AGENT_RAW)، پس حساب‌های اشتراک پولی هنوز با پروفایل سلام پاسخ می‌گیرند.", "The engine has no plain profile (AI_ENGINE_AGENT_RAW), so paid accounts are still answered by the Salam profile.")}
        </p>
      )}
      {data && data.desktop_plain_ready === false && (
        <p className="policy-warn" role="status">
          {t("برای ایجنت، AI_ENGINE_AGENT_DESKTOP_RAW تنظیم نشده؛ حساب اشتراک پولی در ایجنت یا ابزارهای دسکتاپ را از دست می‌دهد یا همان سیاست سلام را می‌گیرد.", "AI_ENGINE_AGENT_DESKTOP_RAW is not configured; a lifted account in the desktop agent either loses its desktop tools or keeps the Salam policy.")}
        </p>
      )}
      {error && (
        <div className="form-error" role="alert">
          {error}
        </div>
      )}
      <div className={`table-wrap ${loading ? "busy" : ""}`}>
        <table className="data-table">
          <thead>
            <tr>
              <th scope="col">{t("نام", "Name")}</th>
              <th scope="col">{t("ایمیل", "Email")}</th>
              <th scope="col">{t("عضویت", "Joined")}</th>
              <th scope="col">{t("گفت‌وگو", "Chats")}</th>
              <th scope="col">{t("پیام", "Messages")}</th>
              <th scope="col">{t("تصویر", "Images")}</th>
              <th scope="col">{t("نشست", "Sessions")}</th>
              <th scope="col">{t("نسخه‌ی ایجنت", "Agent version")}</th>
              <th scope="col">{t("برنامه", "Apps")}</th>
              <th scope="col">{t("فراخوانی MCP", "MCP calls")}</th>
              <th scope="col">API</th>
              <th scope="col">{t("توکن ورودی", "Input tokens")}</th>
              <th scope="col">{t("توکن خروجی", "Output tokens")}</th>
              <th scope="col">{t("از ورودی: کش", "Of input: cache")}</th>
              <th scope="col">{t("هزینه‌ی ورودی ($)", "Input cost ($)")}</th>
              <th scope="col">{t("هزینه‌ی خروجی ($)", "Output cost ($)")}</th>
              <th scope="col">{t("هزینه‌ی کل ($)", "Total cost ($)")}</th>
              <th scope="col">{t("تلگرام", "Telegram")}</th>
              <th scope="col">{t("آخرین ورود", "Last login")}</th>
              <th scope="col">{t("آخرین چت", "Last chat")}</th>
              <th scope="col">{t("آخرین ایجنت", "Last agent")}</th>
              <th scope="col">{t("آخرین API", "Last API")}</th>
            </tr>
          </thead>
          <tbody>
            {data?.users.map((u) => (
              <tr key={u.id} className={picked?.id === u.id ? "selected" : ""}>
                <td>
                  <span className="cell-user">
                    <a className="link" href={`/admin/users/${u.id}`} onClick={(e) => openLink(e, `/admin/users/${u.id}`, onNavigate)} title={t("پروفایل کامل این کاربر", "Open the full profile of this user")}>
                      <bdi>{u.name}</bdi>
                    </a>
                    <button type="button" className="icon-button" onClick={() => setTarget(u)} title={t("گذرواژه‌ی تازه", "Set a new password")} aria-label={t(`گذرواژه‌ی تازه برای ${u.name}`, `Set a new password for ${u.name}`)}>
                      <IconKey width={15} height={15} />
                    </button>
                  </span>
                </td>
                <td dir="ltr" className="cell-ltr">
                  {u.email}
                </td>
                <td title={fmtDateTime(u.created)}>{fmtDate(u.created)}</td>
                <td>{fmtNum(u.chats)}</td>
                <td>{fmtNum(u.messages)}</td>
                <td title={u.files ? t(`${fmtNum(u.files)} فایل روی هم`, `${fmtNum(u.files)} files in total`) : undefined}>{fmtNum(u.images ?? 0)}</td>
                <td>{fmtNum(u.sessions ?? 0)}</td>
                <td dir="ltr" className="cell-ltr">{u.agent_version || "-"}</td>
                <td>{fmtNum(u.apps)}</td>
                <td>{fmtNum(u.mcp_calls)}</td>
                <td>{fmtNum(u.api_requests)}</td>
                <td title={exactTitle(u.tokens_in || 0)}>{fmtCompact(u.tokens_in || 0)}</td>
                <td title={exactTitle(u.tokens_out || 0)}>{fmtCompact(u.tokens_out || 0)}</td>
                <td title={exactTitle(u.tokens_cache || 0)}>{fmtCompact(u.tokens_cache || 0)}</td>
                <td dir="ltr">{(u.cost_in ?? 0) > 0 ? fmtCost(u.cost_in ?? 0) : <span className="muted">-</span>}</td>
                <td dir="ltr">{(u.cost_out ?? 0) > 0 ? fmtCost(u.cost_out ?? 0) : <span className="muted">-</span>}</td>
                <td dir="ltr" className="strong">{(u.cost_in ?? 0) + (u.cost_out ?? 0) > 0 ? fmtCost((u.cost_in ?? 0) + (u.cost_out ?? 0)) : <span className="muted">-</span>}</td>
                <td>{u.telegram ? fmtNum(u.telegram) : <span className="muted">-</span>}</td>
                <td title={u.last_login ? t(`${fmtDateTime(u.last_login)}، روی هم ${fmtNum(u.logins || 0)} ورود`, `${fmtDateTime(u.last_login)}, ${fmtNum(u.logins || 0)} logins in total`) : undefined}>{fmtRelative(u.last_login || 0)}</td>
                <td title={u.last_active_chat ? fmtDateTime(u.last_active_chat) : undefined}>{fmtRelative(u.last_active_chat)}</td>
                <td title={u.last_active_agent ? fmtDateTime(u.last_active_agent) : undefined}>{fmtRelative(u.last_active_agent)}</td>
                <td title={u.last_active_api ? fmtDateTime(u.last_active_api) : undefined}>{fmtRelative(u.last_active_api)}</td>
              </tr>
            ))}
            {!data && !error && (
              <tr>
                <td colSpan={23} className="empty-cell">
                  <span className="list-loading inline" role="status">
                    <span className="spinner" />
                    <span>{t("در حال بارگذاری کاربران…", "Loading users…")}</span>
                  </span>
                </td>
              </tr>
            )}
            {data && data.users.length === 0 && !loading && (
              <tr>
                <td colSpan={23} className="empty-cell">
                  {t("کاربری پیدا نشد.", "No users found.")}
                </td>
              </tr>
            )}
          </tbody>
        </table>
      </div>
      <div className="pager">
        <span className="muted">
          {data ? t(`${fmtNum(from)} تا ${fmtNum(to)} از ${fmtNum(total)}`, `${fmtNum(from)} to ${fmtNum(to)} of ${fmtNum(total)}`) : t("در حال بارگذاری…", "Loading…")}
        </span>
        <div>
          <button type="button" className="button ghost small" disabled={offset === 0 || loading} onClick={() => setOffset(Math.max(0, offset - PAGE_SIZE))}>
            {t("قبلی", "Previous")}
          </button>
          <button type="button" className="button ghost small" disabled={offset + PAGE_SIZE >= total || loading} onClick={() => setOffset(offset + PAGE_SIZE)}>
            {t("بعدی", "Next")}
          </button>
        </div>
      </div>
      {target && <PasswordDialog user={target} notify={notify} onClose={() => setTarget(null)} onSaved={() => setSaved((n) => n + 1)} />}
    </section>
  );
}

export function Events({ picked, onPick }: { picked: Picked; onPick: (p: Picked) => void }) {
  const [tool, setTool] = useState("");
  const [client, setClient] = useState("");
  const [applied, setApplied] = useState({ tool: "", client: "" });
  const [events, setEvents] = useState<AppEvent[]>([]);
  const [loading, setLoading] = useState(true);
  const [hasMore, setHasMore] = useState(false);
  const [error, setError] = useState("");
  const seq = useRef(0);

  const load = useCallback(
    async (before?: number) => {
      const id = ++seq.current;
      setLoading(true);
      setError("");
      const f: EventFilters = { user: picked?.id, tool: applied.tool || undefined, client: applied.client || undefined, before };
      try {
        const r = await api.adminEvents(f);
        if (id !== seq.current) return;
        setEvents((cur) => (before ? [...cur, ...r.events] : r.events));
        setHasMore(r.events.length >= PAGE_SIZE);
      } catch (e) {
        if (id === seq.current) setError(errText(e, t("بارگذاری رویدادها ناموفق بود.", "Could not load events.")));
      } finally {
        if (id === seq.current) setLoading(false);
      }
    },
    [picked, applied],
  );

  useEffect(() => {
    setEvents([]);
    load();
  }, [load]);

  const submit = (e: FormEvent) => {
    e.preventDefault();
    setApplied({ tool: tool.trim(), client: client.trim() });
  };

  const clear = () => {
    setTool("");
    setClient("");
    setApplied({ tool: "", client: "" });
  };

  return (
    <section className="card panel">
      <div className="panel-head">
        <h3>{t("رویدادها", "Events")}</h3>
      </div>
      <form className="filters" onSubmit={submit}>
        {picked && (
          <span className="chip">
            {t("کاربر:", "User:")} <bdi>{picked.name}</bdi>
            <button type="button" className="icon-button tiny" onClick={() => onPick(null)} aria-label={t("برداشتن فیلتر کاربر", "Remove user filter")}>
              <IconClose width={14} height={14} />
            </button>
          </span>
        )}
        <label className="filter-field">
          <span className="sr-only">{t("نام ابزار", "Tool name")}</span>
          <input dir="ltr" value={tool} onChange={(e) => setTool(e.target.value)} placeholder="tool" />
        </label>
        <label className="filter-field">
          <span className="sr-only">{t("نام برنامه", "App name")}</span>
          <input dir="auto" value={client} onChange={(e) => setClient(e.target.value)} placeholder={t("نام برنامه", "App name")} />
        </label>
        <button type="submit" className="button ghost small">
          {t("اعمال فیلتر", "Apply filter")}
        </button>
        {(applied.tool || applied.client) && (
          <button type="button" className="link" onClick={clear}>
            {t("پاک کردن", "Clear")}
          </button>
        )}
      </form>
      {error && (
        <div className="form-error" role="alert">
          {error}
        </div>
      )}
      <EventList
        events={events}
        loading={loading}
        hasMore={hasMore}
        onMore={() => load(events[events.length - 1]?.id)}
        showUser
        showClient
        onUser={(id, name) => onPick({ id, name })}
        empty={t("رویدادی با این فیلترها پیدا نشد.", "No events match these filters.")}
      />
    </section>
  );
}

export function RequestsFeed({ picked, onPick }: { picked: Picked; onPick: (p: Picked) => void }) {
  const [project, setProject] = useState("");
  const [keyId, setKeyId] = useState("");
  const [applied, setApplied] = useState<{ project: string; key?: number }>({ project: "" });
  const [requests, setRequests] = useState<ApiRequest[]>([]);
  const [loading, setLoading] = useState(true);
  const [hasMore, setHasMore] = useState(false);
  const [error, setError] = useState("");
  const seq = useRef(0);

  const load = useCallback(
    async (before?: number) => {
      const id = ++seq.current;
      setLoading(true);
      setError("");
      const f: RequestFilters = { user: picked?.id, project: applied.project || undefined, key: applied.key, before };
      try {
        const r = await api.adminRequests(f);
        if (id !== seq.current) return;
        setRequests((cur) => (before ? [...cur, ...r.requests] : r.requests));
        setHasMore(r.requests.length >= PAGE_SIZE);
      } catch (e) {
        if (id === seq.current) setError(errText(e, t("بارگذاری درخواست‌ها ناموفق بود.", "Could not load requests.")));
      } finally {
        if (id === seq.current) setLoading(false);
      }
    },
    [picked, applied],
  );

  useEffect(() => {
    setRequests([]);
    load();
  }, [load]);

  const submit = (e: FormEvent) => {
    e.preventDefault();
    const k = Number.parseInt(keyId.trim(), 10);
    setApplied({ project: project.trim(), key: Number.isFinite(k) && k > 0 ? k : undefined });
  };

  const clear = () => {
    setProject("");
    setKeyId("");
    setApplied({ project: "" });
  };

  const byKey = (id: number) => {
    setKeyId(String(id));
    setApplied((a) => ({ ...a, key: id }));
  };

  const byProject = (name: string) => {
    setProject(name);
    setApplied((a) => ({ ...a, project: name }));
  };

  return (
    <section className="card panel">
      <div className="panel-head">
        <h3>{t("درخواست‌های API", "API requests")}</h3>
      </div>
      <form className="filters" onSubmit={submit}>
        {picked && (
          <span className="chip">
            {t("کاربر:", "User:")} <bdi>{picked.name}</bdi>
            <button type="button" className="icon-button tiny" onClick={() => onPick(null)} aria-label={t("برداشتن فیلتر کاربر", "Remove user filter")}>
              <IconClose width={14} height={14} />
            </button>
          </span>
        )}
        <label className="filter-field">
          <span className="sr-only">{t("نام پروژه", "Project name")}</span>
          <input dir="auto" value={project} onChange={(e) => setProject(e.target.value)} placeholder={t("نام پروژه", "Project name")} />
        </label>
        <label className="filter-field">
          <span className="sr-only">{t("شناسه‌ی کلید", "Key ID")}</span>
          <input dir="ltr" inputMode="numeric" value={keyId} onChange={(e) => setKeyId(e.target.value.replace(/[۰-۹]/g, (d) => String("۰۱۲۳۴۵۶۷۸۹".indexOf(d))).replace(/[^0-9]/g, ""))} placeholder={t("شناسه‌ی کلید", "Key ID")} />
        </label>
        <button type="submit" className="button ghost small">
          {t("اعمال فیلتر", "Apply filter")}
        </button>
        {(applied.project || applied.key) && (
          <button type="button" className="link" onClick={clear}>
            {t("پاک کردن", "Clear")}
          </button>
        )}
      </form>
      {error && (
        <div className="form-error" role="alert">
          {error}
        </div>
      )}
      <RequestList
        requests={requests}
        loading={loading}
        hasMore={hasMore}
        onMore={() => load(requests[requests.length - 1]?.id)}
        showUser
        onUser={(id, name) => onPick({ id, name })}
        onKey={byKey}
        onProject={byProject}
        empty={t("درخواستی با این فیلترها پیدا نشد.", "No requests match these filters.")}
      />
    </section>
  );
}

const PLAN_LABELS: { id: PlanId; label: string }[] = [
  { id: "free", label: t("رایگان", "Free") },
  { id: "plus", label: t("پلاس", "Plus") },
  { id: "pro", label: t("حرفه‌ای", "Pro") },
  { id: "unlimited", label: t("نامحدود", "Unlimited") },
];

const PAY_WORDS: Record<Payment["status"], string> = {
  pending: t("در انتظار", "Pending"),
  verifying: t("در حال تایید", "Verifying"),
  paid: t("پرداخت شده", "Paid"),
  failed: t("ناموفق", "Failed"),
  canceled: t("لغو شده", "Canceled"),
  reversed: t("برگشت‌خورده", "Reversed"),
};

const GATEWAY_WORDS: Record<string, string> = { citydesign: t("سیتی‌دیزاین‌پی", "CityDesign Pay"), zarinpal: t("زرین‌پال", "Zarinpal"), zibal: t("زیبال", "Zibal") };

function toman(n: number): string {
  return t(`${fmtNum(n)} تومان`, `${fmtNum(n)} toman`);
}

const PLAN_NUMBERS: { key: "price" | "usd" | "days" | "hours" | "chat_5h" | "chat_daily" | "chat_weekly" | "api_5h" | "api_daily" | "api_weekly" | "parallel" | "sort" | "max_input" | "max_output"; fa: string; en: string }[] = [
  { key: "price", fa: "قیمت (تومان)", en: "Price (toman)" },
  { key: "usd", fa: "قیمت (دلار)", en: "Price (USD)" },
  { key: "days", fa: "مدت (روز، ۰ بدون انقضا)", en: "Days (0 never expires)" },
  { key: "hours", fa: "مدت (ساعت، جایگزین روز)", en: "Hours (replaces days)" },
  { key: "chat_5h", fa: "پیام در ۵ ساعت (۰ نامحدود)", en: "Messages per 5 hours (0 unlimited)" },
  { key: "chat_daily", fa: "پیام در روز (۰ نامحدود)", en: "Messages per day (0 unlimited)" },
  { key: "chat_weekly", fa: "پیام در هفته (۰ نامحدود)", en: "Messages per week (0 unlimited)" },
  { key: "api_5h", fa: "درخواست API در ۵ ساعت (۰ نامحدود)", en: "API requests per 5 hours (0 unlimited)" },
  { key: "api_daily", fa: "درخواست API در روز (۰ نامحدود)", en: "API requests per day (0 unlimited)" },
  { key: "api_weekly", fa: "درخواست API در هفته (۰ نامحدود)", en: "API requests per week (0 unlimited)" },
  { key: "parallel", fa: "درخواست هم‌زمان (۰ نامحدود)", en: "In flight (0 unlimited)" },
  { key: "max_input", fa: "حداکثر حجم پیام ورودی (نویسه، ۰ نامحدود)", en: "Max input size (characters, 0 unlimited)" },
  { key: "max_output", fa: "حداکثر حجم پاسخ خروجی (نویسه، ۰ نامحدود)", en: "Max output size (characters, 0 unlimited)" },
  { key: "sort", fa: "ترتیب نمایش", en: "Sort order" },
];

const TIER_PARALLELS = [1, 2, 3, 5, 10] as const;
type TierDraft = { parallel: number; price: string; usd: string; off: string; chat_5h: string; chat_daily: string; chat_weekly: string; api_5h: string; api_daily: string; api_weekly: string; max_input: string; max_output: string };
type PlanDraft = { id: string; name: string; name_en: string; note: string; note_en: string; enabled: boolean; salam_only: boolean; tiers: TierDraft[] } & Record<(typeof PLAN_NUMBERS)[number]["key"], string>;

function defaultTiers(): TierDraft[] {
  const base = [30000000, 55000000, 75000000, 110000000, 180000000];
  const usd = [200, 367, 500, 733, 1200];
  return TIER_PARALLELS.map((p, i) => ({ parallel: p, price: String(base[i]), usd: String(usd[i]), off: "0", chat_5h: "0", chat_daily: "0", chat_weekly: "0", api_5h: "0", api_daily: "0", api_weekly: "0", max_input: "0", max_output: "0" }));
}

function draftOf(p: Partial<AdminPlan>): PlanDraft {
  const d = { id: p.id ?? "", name: p.name ?? "", name_en: p.name_en ?? "", note: p.note ?? "", note_en: p.note_en ?? "", enabled: p.enabled ?? false, salam_only: p.salam_only ?? false, tiers: [] as TierDraft[] } as PlanDraft;
  for (const f of PLAN_NUMBERS) d[f.key] = String((p as any)[f.key] ?? 0);
  if (p.tiers && p.tiers.length > 0) {
    d.tiers = TIER_PARALLELS.map((par) => {
      const t = p.tiers!.find((x) => x.parallel === par) ?? { parallel: par, price: 0, usd: 0, off: 0, chat_5h: 0, chat_daily: 0, chat_weekly: 0, api_5h: 0, api_daily: 0, api_weekly: 0, max_input: 0, max_output: 0 } as any;
      return { parallel: par, price: String(t.price ?? 0), usd: String(t.usd ?? 0), off: String(t.off ?? 0), chat_5h: String(t.chat_5h ?? 0), chat_daily: String(t.chat_daily ?? 0), chat_weekly: String(t.chat_weekly ?? 0), api_5h: String(t.api_5h ?? 0), api_daily: String(t.api_daily ?? 0), api_weekly: String(t.api_weekly ?? 0), max_input: String(t.max_input ?? 0), max_output: String(t.max_output ?? 0) };
    });
  }
  return d;
}

const PROTECTED_PLANS = ["free", "plus", "trial", "pro", "unlimited", "unlimited2", "unlimited3"];

function PlanEditor({ plan, onSaved, notify, move }: { plan: AdminPlan | null; onSaved: () => void; notify: (msg: string, ok?: boolean) => void; move?: { up: (() => void) | null; down: (() => void) | null; busy: boolean } }) {
  const [d, setD] = useState<PlanDraft>(() => draftOf(plan ?? {}));
  const [saving, setSaving] = useState(false);
  const fresh = plan === null;
  const free = plan?.id === "free";
  const set = <K extends keyof PlanDraft>(k: K, v: PlanDraft[K]) => setD((old) => ({ ...old, [k]: v }));
  const setTier = (i: number, k: keyof TierDraft, v: string) => setD((old) => {
    const tiers = old.tiers.slice();
    tiers[i] = { ...tiers[i], [k]: v };
    return { ...old, tiers };
  });

  const remove = async (mode: "retire" | "cancel") => {
    if (!plan) return;
    const ok = await confirmDialog({
      title: mode === "cancel" ? t("حذف پلن و لغو مشترک‌ها", "Remove plan and cancel subscribers") : t("حذف پلن از فروش", "Remove plan from sale"),
      subject: plan.name,
      message: mode === "cancel"
        ? t("پلن حذف می‌شود و اشتراک همه‌ی کاربرانی که آن را دارند همین حالا لغو می‌شود.", "The plan is removed and every active subscription on it is canceled right now.")
        : t("پلن حذف و از فروش برداشته می‌شود و کسی نمی‌تواند آن را بخرد یا تمدید کند، ولی مشترک‌های فعلی تا پایان مدت از آن استفاده می‌کنند.", "The plan is removed and no one can buy or extend it, but current subscribers keep using it until it expires."),
      confirmLabel: t("حذف", "Remove"),
      icon: "alert",
    });
    if (!ok) return;
    setSaving(true);
    try {
      await api.adminPlanDelete(plan.id, mode);
      notify(t("پلن حذف شد.", "Plan removed."), true);
      onSaved();
    } catch (e) {
      notify(errText(e, t("حذف پلن ناموفق بود.", "Could not remove the plan.")));
    } finally {
      setSaving(false);
    }
  };

  const submit = async (e: FormEvent) => {
    e.preventDefault();
    setSaving(true);
    try {
      const body: Record<string, unknown> = { name: d.name, name_en: d.name_en, note: d.note, note_en: d.note_en, enabled: d.enabled, salam_only: d.salam_only };
      for (const f of PLAN_NUMBERS) body[f.key] = Number(d[f.key]) || 0;
      if (d.tiers.length > 0) {
        body.tiers = JSON.stringify(d.tiers.map((t) => ({ parallel: t.parallel, price: Number(t.price) || 0, usd: Number(t.usd) || 0, off: Number(t.off) || 0, chat_5h: Number(t.chat_5h) || 0, chat_daily: Number(t.chat_daily) || 0, chat_weekly: Number(t.chat_weekly) || 0, api_5h: Number(t.api_5h) || 0, api_daily: Number(t.api_daily) || 0, api_weekly: Number(t.api_weekly) || 0, max_input: Number(t.max_input) || 0, max_output: Number(t.max_output) || 0 })));
      } else {
        body.tiers = "";
      }
      if (fresh) {
        body.id = d.id;
        await api.adminPlanCreate(body as any);
        setD(draftOf({}));
      } else {
        await api.adminPlanSave(plan!.id, body as any);
      }
      notify(t("پلن ذخیره شد و همین حالا برای همه اعمال می‌شود.", "Plan saved and applied to everyone right now."), true);
      onSaved();
    } catch (err) {
      notify(errText(err, t("ذخیره‌ی پلن ناموفق بود.", "Could not save the plan.")));
    } finally {
      setSaving(false);
    }
  };

  return (
    <form className="card panel plan-editor" onSubmit={submit}>
      <div className="panel-head">
        <h4>
          {fresh ? t("پلن تازه", "New plan") : <bdi>{plan.name}</bdi>}
          {!fresh && <span className="muted small"> {plan.id} · {fmtNum(plan.subscribers)} {t("مشترک فعال", "active subscribers")}</span>}
        </h4>
        {move && (
          <div className="plan-move">
            <button type="button" className="button small" disabled={!move.up || move.busy} onClick={move.up ?? undefined} aria-label={t("بردن به بالا", "Move up")} title={t("بردن به بالا", "Move up")}>
              ↑
            </button>
            <button type="button" className="button small" disabled={!move.down || move.busy} onClick={move.down ?? undefined} aria-label={t("آوردن به پایین", "Move down")} title={t("آوردن به پایین", "Move down")}>
              ↓
            </button>
          </div>
        )}
      </div>
      <div className="grant-grid plan-editor-grid">
        {fresh && (
          <label className="grant-field">
            <span>{t("شناسه (انگلیسی، یکتا)", "Id (latin, unique)")}</span>
            <input dir="ltr" value={d.id} onChange={(e) => set("id", e.target.value)} placeholder="team" required />
          </label>
        )}
        <label className="grant-field">
          <span>{t("نام فارسی", "Persian name")}</span>
          <input dir="auto" value={d.name} onChange={(e) => set("name", e.target.value)} required />
        </label>
        <label className="grant-field">
          <span>{t("نام انگلیسی", "English name")}</span>
          <input dir="auto" value={d.name_en} onChange={(e) => set("name_en", e.target.value)} />
        </label>
        <label className="grant-field">
          <span>{t("توضیح فارسی", "Persian note")}</span>
          <input dir="auto" value={d.note} onChange={(e) => set("note", e.target.value)} />
        </label>
        <label className="grant-field">
          <span>{t("توضیح انگلیسی", "English note")}</span>
          <input dir="auto" value={d.note_en} onChange={(e) => set("note_en", e.target.value)} />
        </label>
        {PLAN_NUMBERS.filter((f) => !(free && (f.key === "price" || f.key === "usd" || f.key === "days" || f.key === "hours"))).map((f) => (
          <label key={f.key} className="grant-field">
            <span>{t(f.fa, f.en)}</span>
            <input type="number" min={0} inputMode="numeric" dir="ltr" value={d[f.key]} onChange={(e) => set(f.key, e.target.value)} />
          </label>
        ))}
      </div>
      <Checkbox checked={d.salam_only} onChange={(v) => set("salam_only", v)} label={t("فقط سلام", "Salam only")} hint={t("روشن: دستیار با این پلن فقط به زبان سلام کد می‌نویسد. خاموش: به هر زبان و فناوری هم کد می‌نویسد. پلن رایگان باید روشن بماند.", "On: the assistant writes code in Salam only on this plan. Off: it writes code in any language too. Keep it on for the free plan.")} />
      {!free && <Checkbox checked={d.enabled} onChange={(v) => set("enabled", v)} label={t("فعال و قابل خرید", "Active and on sale")} hint={t("پلن غیرفعال از صفحه‌ی اشتراک‌ها پنهان می‌شود، ولی مشترک‌های فعلی آن می‌مانند.", "A disabled plan is hidden from the plans page, but current subscribers keep it.")} />}
      <div className="plan-tier-editor">
        <div className="panel-head">
          <h5>{t("گزینه‌های نشست هم‌زمان (پلن ترکیبی)", "Concurrent session options (merged plan)")}</h5>
          {d.tiers.length === 0 ? (
            <button type="button" className="button small" onClick={() => setD((old) => ({ ...old, tiers: defaultTiers() }))}>{t("افزودن گزینه‌ها (۱،۲،۳،۵،۱۰)", "Add options (1,2,3,5,10)")}</button>
          ) : (
            <button type="button" className="button small ghost" onClick={() => setD((old) => ({ ...old, tiers: [] }))}>{t("حذف گزینه‌ها", "Remove options")}</button>
          )}
        </div>
        {d.tiers.length > 0 && (
          <div className="table-wrap">
            <table className="data-table">
              <thead>
                <tr>
                  <th>{t("نشست هم‌زمان", "Concurrent sessions")}</th>
                  <th>{t("قیمت (تومان)", "Price (toman)")}</th>
                  <th>{t("تخفیف/آف (تومان)", "Off discount (toman)")}</th>
                  <th>{t("قیمت دلاری", "USD")}</th>
                  <th>{t("پیام/روز (۰ نامحدود)", "Chat/day (0∞)")}</th>
                  <th>{t("API/روز (۰ نامحدود)", "API/day (0∞)")}</th>
                </tr>
              </thead>
              <tbody>
                {d.tiers.map((trow, i) => (
                  <tr key={trow.parallel}>
                    <td><b>{fmtNum(trow.parallel)}</b></td>
                    <td><input type="number" min={0} dir="ltr" value={trow.price} onChange={(e) => setTier(i, "price", e.target.value)} /></td>
                    <td><input type="number" min={0} dir="ltr" value={trow.off} onChange={(e) => setTier(i, "off", e.target.value)} /></td>
                    <td><input type="number" min={0} dir="ltr" value={trow.usd} onChange={(e) => setTier(i, "usd", e.target.value)} /></td>
                    <td><input type="number" min={0} dir="ltr" value={trow.chat_daily} onChange={(e) => setTier(i, "chat_daily", e.target.value)} /></td>
                    <td><input type="number" min={0} dir="ltr" value={trow.api_daily} onChange={(e) => setTier(i, "api_daily", e.target.value)} /></td>
                  </tr>
                ))}
              </tbody>
            </table>
            <p className="muted small">{t("هر گزینه می‌تواند قیمت، تخفیف (آف) و محدودیت‌های جداگانه داشته باشد. ۰ یعنی نامحدود.", "Each option can have its own price, off discount, and limits. 0 means unlimited.")}</p>
          </div>
        )}
      </div>
      <div className="grant-actions">
        <button type="submit" className="button primary" disabled={saving}>
          {saving ? <span className="spinner" /> : null}
          {fresh ? t("ساخت پلن", "Create plan") : t("ذخیره", "Save")}
        </button>
        {!fresh && !PROTECTED_PLANS.includes(plan.id) && (
          <>
            <button type="button" className="button" disabled={saving} onClick={() => void remove("retire")}>
              {t("حذف از فروش (مشترک‌ها می‌مانند)", "Remove from sale (subscribers keep it)")}
            </button>
            <button type="button" className="button danger" disabled={saving} onClick={() => void remove("cancel")}>
              {t("حذف و لغو همه‌ی مشترک‌ها", "Remove and cancel all subscribers")}
            </button>
          </>
        )}
      </div>
    </form>
  );
}

function PlansAdmin({ notify }: { notify: (msg: string, ok?: boolean) => void }) {
  const [plans, setPlans] = useState<AdminPlan[] | null>(null);
  const [error, setError] = useState("");
  const [adding, setAdding] = useState(false);
  const [moving, setMoving] = useState(false);

  const load = useCallback(() => {
    setError("");
    api
      .adminPlans()
      .then((r) => {
        registerPlans(r.plans);
        setPlans(r.plans);
      })
      .catch((e) => setError(errText(e, t("بارگذاری پلن‌ها ناموفق بود.", "Could not load plans."))));
  }, []);

  useEffect(() => {
    load();
  }, [load]);

  const shift = async (from: number, to: number) => {
    if (!plans || moving) return;
    const order = plans.slice();
    const [item] = order.splice(from, 1);
    order.splice(to, 0, item);
    setMoving(true);
    try {
      await Promise.all(order.map((p, i) => (p.sort === i + 1 ? null : api.adminPlanSave(p.id, { sort: i + 1 }))));
      notify(t("ترتیب پلن‌ها ذخیره شد.", "Plan order saved."));
    } catch (err) {
      notify(errText(err, t("ذخیره‌ی ترتیب ناموفق بود.", "Could not save the order.")), false);
    } finally {
      setMoving(false);
      load();
    }
  };

  return (
    <section className="card panel">
      <div className="panel-head">
        <h3>{t("مدیریت پلن‌ها", "Manage plans")}</h3>
        <button type="button" className="button" onClick={() => setAdding((v) => !v)}>
          {adding ? t("بستن", "Close") : t("پلن تازه", "New plan")}
        </button>
      </div>
      <p className="muted">{t("هر تغییر همین حالا برای همه‌ی کاربران، کلیدهای API، ربات تلگرام و برنامه‌ها اعمال می‌شود. سقف روزانه ساعت ۰۰:۰۰ و سقف هفتگی شنبه ۰۰:۰۰ به وقت تهران صفر می‌شود. صفر یعنی نامحدود.", "Every change applies at once to all users, API keys, the Telegram bot and apps. Daily limits reset at midnight Tehran time and weekly limits on Saturday at midnight. Zero means unlimited.")}</p>
      {error && (
        <div className="form-error" role="alert">
          {error}
        </div>
      )}
      {adding && <PlanEditor plan={null} notify={notify} onSaved={() => { setAdding(false); load(); }} />}
      {plans === null && !error ? (
        <div className="list-loading" role="status">
          <span className="spinner" />
        </div>
      ) : (
        plans?.map((p, i) => (
          <PlanEditor
            key={p.id + JSON.stringify(p)}
            plan={p}
            notify={notify}
            onSaved={load}
            move={{ up: i > 0 ? () => void shift(i, i - 1) : null, down: i < plans.length - 1 ? () => void shift(i, i + 1) : null, busy: moving }}
          />
        ))
      )}
    </section>
  );
}

function epochFromDtLocal(s: string): number {
  if (!s) return 0;
  const d = new Date(s);
  return Number.isNaN(d.getTime()) ? 0 : Math.floor(d.getTime() / 1000);
}

const DISCOUNT_KIND_OPTIONS: { value: DiscountKind; label: string }[] = [
  { value: "percent", label: t("درصدی", "Percent") },
  { value: "amount", label: t("مقدار ثابت", "Fixed amount") },
];

type DiscountDraft = { code: string; kind: DiscountKind; value: string; email: string; maxUsers: string; maxUses: string; expires: string; note: string };

const EMPTY_DISCOUNT_DRAFT: DiscountDraft = { code: "", kind: "percent", value: "", email: "", maxUsers: "", maxUses: "", expires: "", note: "" };

function discountAmount(d: Discount): string {
  return d.kind === "percent" ? t(`${fmtNum(d.value)}٪`, `${fmtNum(d.value)}%`) : toman(d.value);
}

function DiscountsAdmin({ notify }: { notify: (msg: string, ok?: boolean) => void }) {
  const [discounts, setDiscounts] = useState<Discount[] | null>(null);
  const [error, setError] = useState("");
  const [adding, setAdding] = useState(false);
  const [draft, setDraft] = useState<DiscountDraft>(EMPTY_DISCOUNT_DRAFT);
  const [saving, setSaving] = useState(false);
  const [busy, setBusy] = useState<number | null>(null);

  const load = useCallback(() => {
    setError("");
    api
      .adminDiscounts()
      .then((r) => setDiscounts(r.discounts))
      .catch((e) => setError(errText(e, t("بارگذاری کدهای تخفیف ناموفق بود.", "Could not load discount codes."))));
  }, []);

  useEffect(() => {
    load();
  }, [load]);

  const set = <K extends keyof DiscountDraft>(k: K, v: DiscountDraft[K]) => setDraft((old) => ({ ...old, [k]: v }));

  const submit = async (e: FormEvent) => {
    e.preventDefault();
    setSaving(true);
    try {
      await api.adminDiscountCreate({
        code: draft.code.trim(),
        kind: draft.kind,
        value: Number(draft.value) || 0,
        email: draft.email.trim() || undefined,
        max_users: draft.maxUsers.trim() ? Number(draft.maxUsers) : undefined,
        max_uses: draft.maxUses.trim() ? Number(draft.maxUses) : undefined,
        expires: epochFromDtLocal(draft.expires) || undefined,
        note: draft.note.trim() || undefined,
      });
      notify(t("کد تخفیف ساخته شد.", "Discount code created."), true);
      setDraft(EMPTY_DISCOUNT_DRAFT);
      setAdding(false);
      load();
    } catch (err) {
      notify(errText(err, t("ساخت کد تخفیف ناموفق بود.", "Could not create the discount code.")));
    } finally {
      setSaving(false);
    }
  };

  const deactivate = async (row: Discount) => {
    const ok = await confirmDialog({
      title: t("غیرفعال‌سازی کد تخفیف", "Deactivate discount code"),
      subject: row.code,
      message: (
        <>
          {t("کد", "The code")} <Subject>{row.code}</Subject> {t("غیرفعال می‌شود و دیگر قابل استفاده نخواهد بود.", "will be deactivated and can no longer be used.")}
        </>
      ),
      confirmLabel: t("غیرفعال‌سازی", "Deactivate"),
      icon: "alert",
    });
    if (!ok) return;
    setBusy(row.id);
    try {
      await api.adminDiscountDelete(row.id);
      notify(t("کد تخفیف غیرفعال شد.", "Discount code deactivated."), true);
      load();
    } catch (e) {
      notify(errText(e, t("غیرفعال‌سازی کد تخفیف ناموفق بود.", "Could not deactivate the discount code.")));
    } finally {
      setBusy(null);
    }
  };

  const reactivate = async (row: Discount) => {
    setBusy(row.id);
    try {
      await api.adminDiscountSave(row.id, { active: true });
      notify(t("کد تخفیف دوباره فعال شد.", "Discount code reactivated."), true);
      load();
    } catch (e) {
      notify(errText(e, t("فعال‌سازی کد تخفیف ناموفق بود.", "Could not reactivate the discount code.")));
    } finally {
      setBusy(null);
    }
  };

  return (
    <section className="card panel">
      <div className="panel-head">
        <h3>{t("کدهای تخفیف", "Discount codes")}</h3>
        <button type="button" className="button" onClick={() => setAdding((v) => !v)}>
          {adding ? t("بستن", "Close") : t("کد تازه", "New code")}
        </button>
      </div>
      {error && (
        <div className="form-error" role="alert">
          {error}
        </div>
      )}
      {adding && (
        <form className="grant" onSubmit={submit}>
          <div className="grant-grid">
            <label className="grant-field">
              <span>{t("کد (انگلیسی، یکتا)", "Code (latin, unique)")}</span>
              <input dir="ltr" value={draft.code} onChange={(e) => set("code", e.target.value.toUpperCase())} placeholder="SUMMER50" required />
            </label>
            <div className="grant-field">
              <span>{t("نوع تخفیف", "Discount type")}</span>
              <Select<DiscountKind> value={draft.kind} options={DISCOUNT_KIND_OPTIONS} ariaLabel={t("نوع تخفیف", "Discount type")} onChange={(v) => set("kind", v)} />
            </div>
            <label className="grant-field">
              <span>{draft.kind === "percent" ? t("درصد تخفیف (۰ تا ۱۰۰)", "Discount percent (0-100)") : t("مقدار تخفیف (تومان)", "Discount amount (toman)")}</span>
              <input type="number" min={0} inputMode="numeric" dir="ltr" value={draft.value} onChange={(e) => set("value", e.target.value)} required />
            </label>
            <label className="grant-field">
              <span>
                {t("فقط برای این کاربر", "Only for this user")} <span className="opt">{t("اختیاری", "optional")}</span>
              </span>
              <input type="email" dir="ltr" value={draft.email} onChange={(e) => set("email", e.target.value)} placeholder="user@example.com" />
            </label>
            <label className="grant-field">
              <span>
                {t("حداکثر تعداد نفرات", "Max number of different people")} <span className="opt">{t("اختیاری", "optional")}</span>
              </span>
              <input type="number" min={0} inputMode="numeric" dir="ltr" value={draft.maxUsers} onChange={(e) => set("maxUsers", e.target.value)} />
              <span className="muted small">{t("تعداد افراد متفاوتی که می‌توانند از این کد استفاده کنند، نه تعداد دفعات.", "How many different people can redeem this code, not how many times.")}</span>
            </label>
            <label className="grant-field">
              <span>
                {t("حداکثر تعداد دفعات استفاده", "Max number of total uses")} <span className="opt">{t("اختیاری", "optional")}</span>
              </span>
              <input type="number" min={0} inputMode="numeric" dir="ltr" value={draft.maxUses} onChange={(e) => set("maxUses", e.target.value)} />
              <span className="muted small">{t("هر استفاده را می‌شمارد، حتی استفاده‌های تکراری یک نفر.", "Counts every use, including repeats by the same person.")}</span>
            </label>
            <label className="grant-field">
              <span>
                {t("تاریخ انقضا", "Expiry date")} <span className="opt">{t("اختیاری", "optional")}</span>
              </span>
              <input type="datetime-local" dir="ltr" value={draft.expires} onChange={(e) => set("expires", e.target.value)} />
            </label>
            <label className="grant-field">
              <span>
                {t("یادداشت", "Note")} <span className="opt">{t("اختیاری", "optional")}</span>
              </span>
              <input type="text" dir="auto" value={draft.note} onChange={(e) => set("note", e.target.value)} />
            </label>
          </div>
          <div className="grant-actions">
            <button type="submit" className="button primary" disabled={saving}>
              {saving ? <span className="spinner" /> : null}
              {t("ساخت کد", "Create code")}
            </button>
          </div>
        </form>
      )}
      {discounts === null && !error ? (
        <div className="list-loading" role="status">
          <span className="spinner" />
          <span className="sr-only">{t("در حال بارگذاری", "Loading")}</span>
        </div>
      ) : (
        <div className="table-wrap">
          <table className="data-table">
            <thead>
              <tr>
                <th scope="col">{t("کد", "Code")}</th>
                <th scope="col">{t("تخفیف", "Discount")}</th>
                <th scope="col">{t("محدودیت", "Restriction")}</th>
                <th scope="col">{t("استفاده", "Usage")}</th>
                <th scope="col">{t("انقضا", "Expiry")}</th>
                <th scope="col">{t("وضعیت", "Status")}</th>
                <th scope="col">
                  <span className="sr-only">{t("کارها", "Actions")}</span>
                </th>
              </tr>
            </thead>
            <tbody>
              {discounts?.map((d) => (
                <tr key={d.id}>
                  <td dir="ltr">{d.code}</td>
                  <td>{discountAmount(d)}</td>
                  <td>{d.user?.email ? <span dir="ltr">{d.user.email}</span> : t("همه", "Everyone")}</td>
                  <td>
                    <div>{t(`${fmtNum(d.uses)} استفاده از ${d.max_uses ? fmtNum(d.max_uses) : "∞"}`, `${fmtNum(d.uses)} of ${d.max_uses ? fmtNum(d.max_uses) : "∞"} uses`)}</div>
                    <div className="cell-sub">{t(`${fmtNum(d.users)} نفر از ${d.max_users ? fmtNum(d.max_users) : "∞"}`, `${fmtNum(d.users)} of ${d.max_users ? fmtNum(d.max_users) : "∞"} people`)}</div>
                  </td>
                  <td>{d.expires === 0 ? t("بدون انقضا", "No expiry") : fmtDate(d.expires)}</td>
                  <td>
                    <span className={`badge ${d.active ? "ok" : ""}`}>{d.active ? t("فعال", "Active") : t("غیرفعال", "Inactive")}</span>
                  </td>
                  <td className="cell-actions">
                    {d.active ? (
                      <button type="button" className="link danger" disabled={busy === d.id} onClick={() => void deactivate(d)}>
                        {t("لغو", "Deactivate")}
                      </button>
                    ) : (
                      <button type="button" className="link" disabled={busy === d.id} onClick={() => void reactivate(d)}>
                        {t("فعال‌سازی دوباره", "Reactivate")}
                      </button>
                    )}
                  </td>
                </tr>
              ))}
              {discounts?.length === 0 && (
                <tr>
                  <td colSpan={7} className="muted">
                    {t("هنوز کد تخفیفی ساخته نشده است.", "No discount codes yet.")}
                  </td>
                </tr>
              )}
            </tbody>
          </table>
        </div>
      )}
    </section>
  );
}

export function Subscriptions({ picked, notify, history, userEmail }: { picked: Picked; notify: (msg: string, ok?: boolean) => void; history?: boolean; userEmail?: string }) {
  const [rows, setRows] = useState<AdminSubscription[] | null>(null);
  const [active, setActive] = useState(0);
  const [income, setIncome] = useState(0);
  const [latest, setLatest] = useState(false);
  const [error, setError] = useState("");
  const [busy, setBusy] = useState<number | null>(null);
  const [email, setEmail] = useState(userEmail ?? "");
  const [plan, setPlan] = useState<PlanId>("pro");
  const [days, setDays] = useState("");
  const [note, setNote] = useState("");
  const [granting, setGranting] = useState(false);
  const [plans, setPlans] = useState<AdminPlan[]>([]);
  const [parallel, setParallel] = useState(0);
  const [hours, setHours] = useState("");

  useEffect(() => {
    api
      .adminPlans()
      .then((r) => {
        registerPlans(r.plans);
        setPlans(r.plans);
      })
      .catch(() => setPlans([]));
  }, []);

  const planOptions = plans.length > 0 ? plans.map((p) => ({ value: p.id, label: planName(p.id, p.name) })) : PLAN_LABELS.map((o) => ({ value: o.id, label: o.label }));
  const tiers = plans.find((p) => p.id === plan)?.tiers ?? [];
  const chosen = tiers.find((x) => x.parallel === parallel)?.parallel ?? tiers[0]?.parallel;

  const load = useCallback(async () => {
    setError("");
    setRows(null);
    try {
      const r = await api.adminSubscriptions(latest, picked?.id, history);
      setRows(r.subscriptions);
      setActive(r.active);
      setIncome(r.income);
    } catch (e) {
      setError(errText(e, t("بارگذاری اشتراک‌ها ناموفق بود.", "Could not load subscriptions.")));
    }
  }, [latest, picked, history]);

  useEffect(() => {
    void load();
  }, [load]);

  const grant = async (e: FormEvent) => {
    e.preventDefault();
    const who = email.trim();
    if (!who) return;
    setGranting(true);
    try {
      await api.adminGrant({ email: who, plan, parallel: chosen, days: days.trim() ? Number(days) : undefined, hours: hours.trim() ? Number(hours) : undefined, note: note.trim() || undefined });
      notify(t("اشتراک داده شد.", "Subscription granted."), true);
      setEmail("");
      setNote("");
      setDays("");
      setHours("");
      await load();
    } catch (err) {
      notify(errText(err, t("دادن اشتراک ناموفق بود.", "Could not grant the subscription.")));
    } finally {
      setGranting(false);
    }
  };

  const cancel = async (row: AdminSubscription) => {
    const ok = await confirmDialog({
      title: t("لغو اشتراک", "Cancel subscription"),
      subject: row.user?.email ?? planName(row.plan, row.plan_name),
      message: (
        <>
          {t("اشتراک", "This user's")} <Subject>{planName(row.plan, row.plan_name)}</Subject> {t("این کاربر لغو می‌شود و به پلن رایگان برمی‌گردد.", "subscription will be canceled and they go back to the free plan.")}
        </>
      ),
      confirmLabel: t("لغو اشتراک", "Cancel subscription"),
      icon: "alert",
    });
    if (!ok) return;
    setBusy(row.id);
    try {
      await api.adminCancelSubscription(row.id);
      notify(t("اشتراک لغو شد.", "Subscription canceled."), true);
      await load();
    } catch (e) {
      notify(errText(e, t("لغو اشتراک ناموفق بود.", "Could not cancel the subscription.")));
    } finally {
      setBusy(null);
    }
  };

  return (
    <section className="card panel">
      <div className="panel-head">
        <div className="panel-title">
          <h3>{t("اشتراک‌ها", "Subscriptions")}{picked ? t(" این کاربر", " for this user") : ""}</h3>
          {!picked && active > 0 && <span className="badge ok">{fmtNum(active)} {t("اشتراک فعال", "active")}</span>}
        </div>
        {!history && (
          <Segmented
            label={t("نما", "View")}
            options={[
              { id: "active", label: t("فعال", "Active") },
              { id: "latest", label: t("آخرین اشتراک هر کاربر", "Latest per user") },
            ]}
            value={latest ? "latest" : "active"}
            onChange={(v) => setLatest(v === "latest")}
          />
        )}
      </div>
      <form className="grant" onSubmit={grant}>
        <div className="grant-head">
          <h4>{t("دادن اشتراک رایگان", "Grant a free subscription")}</h4>
          <p className="muted">{t("اشتراک فعال کاربر جایگزین می‌شود و اگر همین پلن را داشته باشد، به مدت باقی‌مانده‌اش اضافه می‌شود. اگر ساعت بدهید، از همین الان شروع می‌شود و دقیقاً پس از همان مدت تمام می‌شود.", "Replaces the user's active subscription. If they already have this plan, the days are added to what is left. With hours, it starts now and ends exactly after that time.")}</p>
        </div>
        <div className="grant-grid">
          <label className="grant-field">
            <span>{t("ایمیل کاربر", "User email")}</span>
            <input type="email" dir="ltr" value={email} onChange={(e) => setEmail(e.target.value)} placeholder="user@example.com" required />
          </label>
          <div className="grant-field">
            <span>{t("پلن", "Plan")}</span>
            <Select<PlanId>
              value={plan}
              options={planOptions}
              ariaLabel={t("پلن", "Plan")}
              onChange={setPlan}
            />
          </div>
          {tiers.length > 0 && (
            <div className="grant-field">
              <span>{t("کارهای هم‌زمان", "Concurrent tasks")}</span>
              <Select<string>
                value={String(chosen)}
                options={tiers.map((x) => ({ value: String(x.parallel), label: t(`${fmtNum(x.parallel)} کار هم‌زمان`, `${fmtNum(x.parallel)} at once`) }))}
                ariaLabel={t("کارهای هم‌زمان", "Concurrent tasks")}
                onChange={(v) => setParallel(Number(v))}
              />
            </div>
          )}
          <label className="grant-field">
            <span>
              {t("تعداد روز", "Days")} <span className="opt">{t("اختیاری", "optional")}</span>
            </span>
            <input type="number" dir={autoDir(days, t("پیش‌فرض پلن", "Plan default"))} inputMode="numeric" min="1" max="3650" value={days} onChange={(e) => setDays(e.target.value)} placeholder={t("پیش‌فرض پلن", "Plan default")} />
          </label>
          <label className="grant-field">
            <span>
              {t("تعداد ساعت", "Hours")} <span className="opt">{t("اختیاری", "optional")}</span>
            </span>
            <input type="number" dir="ltr" inputMode="numeric" min="1" max="8760" value={hours} onChange={(e) => setHours(e.target.value)} />
          </label>
          <label className="grant-field">
            <span>
              {t("یادداشت", "Note")} <span className="opt">{t("اختیاری", "optional")}</span>
            </span>
            <input type="text" dir={autoDir(note, t("چرا رایگان داده شد", "Why it was given for free"))} value={note} onChange={(e) => setNote(e.target.value)} placeholder={t("چرا رایگان داده شد", "Why it was given for free")} />
          </label>
        </div>
        <div className="grant-actions">
          <button type="submit" className="button primary grant-go" disabled={granting}>
            {granting ? <span className="spinner" /> : <IconBadgeCheck width={18} height={18} />}
            {t("دادن اشتراک", "Grant subscription")}
          </button>
        </div>
      </form>
      {error && (
        <div className="form-error" role="alert">
          {error}
        </div>
      )}
      {rows === null && !error ? (
        <div className="list-loading" role="status">
          <span className="spinner" />
          <span className="sr-only">{t("در حال بارگذاری", "Loading")}</span>
        </div>
      ) : (
        <div className="table-wrap">
          <table className="data-table">
            <thead>
              <tr>
                <th scope="col">{t("کاربر", "User")}</th>
                <th scope="col">{t("پلن", "Plan")}</th>
                <th scope="col">{t("از", "From")}</th>
                <th scope="col">{t("تا", "To")}</th>
                <th scope="col">{t("راه", "Source")}</th>
                <th scope="col">{t("مبلغ", "Amount")}</th>
                <th scope="col">{t("وضعیت", "Status")}</th>
                <th scope="col">{t("یادداشت", "Note")}</th>
                <th scope="col">
                  <span className="sr-only">{t("کارها", "Actions")}</span>
                </th>
              </tr>
            </thead>
            <tbody>
              {rows?.map((r) => (
                <tr key={r.id}>
                  <td>
                    <bdi>{r.user?.name}</bdi>
                    <span className="cell-sub" dir="ltr">
                      {r.user?.email}
                    </span>
                  </td>
                  <td>
                    {planName(r.plan, r.plan_name)}
                    {r.parallel > 0 && <span className="cell-sub">{t(`${fmtNum(r.parallel)} کار هم‌زمان`, `${fmtNum(r.parallel)} at once`)}</span>}
                  </td>
                  <td>{fmtDate(r.started)}</td>
                  <td>{r.expires === 0 ? t("بدون پایان", "No end") : r.expires - r.started < 172800 ? fmtDateTime(r.expires) : fmtDate(r.expires)}</td>
                  <td>{r.source === "admin" ? t("هدیه‌ی مدیر", "Admin gift") : t("پرداخت", "Payment")}</td>
                  <td>{r.price === 0 ? "-" : toman(r.price)}</td>
                  <td>
                    <span className={`badge ${r.status === "active" ? "ok" : ""}`}>{r.status === "active" ? t("فعال", "Active") : r.status === "canceled" ? t("لغو شده", "Canceled") : t("جایگزین شده", "Replaced")}</span>
                  </td>
                  <td>
                    <bdi>{r.note}</bdi>
                  </td>
                  <td className="cell-actions">
                    {r.status === "active" && (
                      <button type="button" className="link danger" disabled={busy === r.id} onClick={() => void cancel(r)}>
                        {t("لغو", "Cancel")}
                      </button>
                    )}
                  </td>
                </tr>
              ))}
              {rows?.length === 0 && (
                <tr>
                  <td colSpan={9} className="muted">
                    {t("هنوز اشتراکی ثبت نشده است.", "No subscriptions yet.")}
                  </td>
                </tr>
              )}
            </tbody>
          </table>
        </div>
      )}
      <div className="panel-foot muted">{t("مجموع پرداخت‌های موفق:", "Total successful payments:")} {toman(income)}</div>
    </section>
  );
}

export function Payments({ picked }: { picked: Picked }) {
  const [rows, setRows] = useState<Payment[] | null>(null);
  const [income, setIncome] = useState(0);
  const [status, setStatus] = useState("");
  const [error, setError] = useState("");

  useEffect(() => {
    let live = true;
    setRows(null);
    setError("");
    api
      .adminPayments({ status: status || undefined, user: picked?.id })
      .then((r) => {
        if (!live) return;
        setRows(r.payments);
        setIncome(r.income);
      })
      .catch((e) => live && setError(errText(e, t("بارگذاری پرداخت‌ها ناموفق بود.", "Could not load payments."))));
    return () => {
      live = false;
    };
  }, [status, picked]);

  return (
    <section className="card panel">
      <div className="panel-head">
        <h3>{t("پرداخت‌ها", "Payments")}{picked ? t(" این کاربر", " for this user") : ""}</h3>
        <Segmented
          label={t("وضعیت", "Status")}
          options={[
            { id: "", label: t("همه", "All") },
            { id: "paid", label: t("پرداخت شده", "Paid") },
            { id: "pending", label: t("در انتظار", "Pending") },
            { id: "failed", label: t("ناموفق", "Failed") },
            { id: "canceled", label: t("لغو شده", "Canceled") },
          ]}
          value={status}
          onChange={setStatus}
        />
      </div>
      {error && (
        <div className="form-error" role="alert">
          {error}
        </div>
      )}
      {rows === null && !error ? (
        <div className="list-loading" role="status">
          <span className="spinner" />
          <span className="sr-only">{t("در حال بارگذاری", "Loading")}</span>
        </div>
      ) : (
        <div className="table-wrap">
          <table className="data-table">
            <thead>
              <tr>
                <th scope="col">{t("کاربر", "User")}</th>
                <th scope="col">{t("پلن", "Plan")}</th>
                <th scope="col">{t("مبلغ", "Amount")}</th>
                <th scope="col">{t("درگاه", "Gateway")}</th>
                <th scope="col">{t("وضعیت", "Status")}</th>
                <th scope="col">{t("کد پیگیری", "Reference")}</th>
                <th scope="col">{t("کارت", "Card")}</th>
                <th scope="col">{t("زمان", "Time")}</th>
              </tr>
            </thead>
            <tbody>
              {rows?.map((r) => (
                <tr key={r.id}>
                  <td>
                    <bdi>{r.user?.name}</bdi>
                    <span className="cell-sub" dir="ltr">
                      {r.user?.email}
                    </span>
                  </td>
                  <td>{planName(r.plan, r.plan_name)}</td>
                  <td>{toman(r.amount)}</td>
                  <td>{GATEWAY_WORDS[r.gateway] ?? r.gateway}</td>
                  <td>
                    <span className={`badge ${r.status === "paid" ? "ok" : r.status === "pending" || r.status === "verifying" ? "pending" : "danger"}`} title={r.message}>
                      {PAY_WORDS[r.status]}
                    </span>
                  </td>
                  <td dir="ltr">{r.ref || "-"}</td>
                  <td dir="ltr">{r.card || "-"}</td>
                  <td>{fmtDateTime(r.paid > 0 ? r.paid : r.created)}</td>
                </tr>
              ))}
              {rows?.length === 0 && (
                <tr>
                  <td colSpan={8} className="muted">
                    {t("پرداختی با این فیلتر نیست.", "No payments match this filter.")}
                  </td>
                </tr>
              )}
            </tbody>
          </table>
        </div>
      )}
      <div className="panel-foot muted">{t("مجموع پرداخت‌های موفق:", "Total successful payments:")} {toman(income)}</div>
    </section>
  );
}

const APP_ORIGIN = "https://ai.salamlang.ir";

function campaignLink(source: string, medium: string, campaign: string, term: string, content: string): string {
  const p = new URLSearchParams();
  if (source) p.set("utm_source", source);
  if (medium) p.set("utm_medium", medium);
  if (campaign) p.set("utm_campaign", campaign);
  if (term) p.set("utm_term", term);
  if (content) p.set("utm_content", content);
  const q = p.toString();
  return q ? `${APP_ORIGIN}/?${q}` : APP_ORIGIN;
}

function LinkBuilder() {
  const [source, setSource] = useState("");
  const [medium, setMedium] = useState("");
  const [campaign, setCampaign] = useState("");
  const [term, setTerm] = useState("");
  const [content, setContent] = useState("");
  const [copied, setCopied] = useState(false);
  const url = campaignLink(source, medium, campaign, term, content);

  const copy = async () => {
    try {
      await navigator.clipboard.writeText(url);
      setCopied(true);
      setTimeout(() => setCopied(false), 1500);
    } catch {}
  };

  return (
    <details className="card panel chart-table">
      <summary>{t("ساخت لینک ردیابی تازه", "Build a new tracking link")}</summary>
      <div className="campaign-builder-grid">
        <label>
          {t("منبع (utm_source)", "Source (utm_source)")}
          <input value={source} onChange={(e) => setSource(e.target.value)} placeholder={t("مثلا اینستاگرام", "e.g. instagram")} />
        </label>
        <label>
          {t("رسانه (utm_medium)", "Medium (utm_medium)")}
          <input value={medium} onChange={(e) => setMedium(e.target.value)} placeholder={t("مثلا استوری", "e.g. story")} />
        </label>
        <label>
          {t("نام کمپین (utm_campaign)", "Campaign name (utm_campaign)")}
          <input value={campaign} onChange={(e) => setCampaign(e.target.value)} placeholder={t("مثلا تخفیف-بهمن", "e.g. winter-sale")} />
        </label>
        <label>
          {t("عبارت (utm_term)", "Term (utm_term)")}
          <input value={term} onChange={(e) => setTerm(e.target.value)} />
        </label>
        <label>
          {t("محتوا (utm_content)", "Content (utm_content)")}
          <input value={content} onChange={(e) => setContent(e.target.value)} />
        </label>
      </div>
      <div className="campaign-builder-url">
        <code dir="ltr">{url}</code>
        <button type="button" className="button ghost" onClick={copy} disabled={!campaign && !source}>
          {copied ? t("کپی شد", "Copied") : t("کپی", "Copy")}
        </button>
      </div>
    </details>
  );
}

function CampaignChart({ days }: { days: CampaignDay[] }) {
  const max = Math.max(1, ...days.flatMap((d) => [d.visits, d.signups, d.payments]));
  const W = 920;
  const H = 230;
  const PAD = 34;
  const BOTTOM = 26;
  const height = H - PAD - BOTTOM;
  const step = (W - PAD * 2) / Math.max(1, days.length - 1 || 1);
  const pointsFor = (pick: (d: CampaignDay) => number) =>
    days.map((d, i) => `${PAD + i * step},${H - BOTTOM - Math.round((pick(d) / max) * height)}`).join(" ");
  const labelEvery = Math.max(1, Math.ceil(days.length / 7));
  return (
    <div className="usage-chart">
      <svg viewBox={`0 0 ${W} ${H}`} role="img" style={{ direction: "ltr" }} aria-label={t("روند روزانه کمپین", "Daily campaign trend")}>
        {[0, 0.25, 0.5, 0.75, 1].map((r) => {
          const y = H - BOTTOM - height * r;
          return (
            <g key={r}>
              <line className="chart-grid" x1={PAD} x2={W - PAD} y1={y} y2={y} />
              <text className="chart-label" x={4} y={y + 4}>
                {fmtCompact(Math.round(max * r))}
              </text>
            </g>
          );
        })}
        <polyline fill="none" stroke="var(--brand)" strokeWidth={2} points={pointsFor((d) => d.visits)} />
        <polyline fill="none" stroke="var(--tk-f)" strokeWidth={2} points={pointsFor((d) => d.signups)} />
        <polyline fill="none" stroke="var(--danger)" strokeWidth={2} points={pointsFor((d) => d.payments)} />
        {days.map((d, i) =>
          i % labelEvery === 0 ? (
            <text key={d.day} className="chart-label" x={PAD + i * step} y={H - 6} textAnchor="middle">
              {fmtDay(d.day)}
            </text>
          ) : null,
        )}
        <line className="chart-axis" x1={PAD} x2={W - PAD} y1={H - BOTTOM} y2={H - BOTTOM} />
      </svg>
      <div className="usage-legend">
        <span>
          <i className="swatch" style={{ background: "var(--brand)" }} /> {t("بازدید", "Visits")}
        </span>
        <span>
          <i className="swatch" style={{ background: "var(--tk-f)" }} /> {t("ثبت‌نام", "Signups")}
        </span>
        <span>
          <i className="swatch" style={{ background: "var(--danger)" }} /> {t("پرداخت", "Payments")}
        </span>
      </div>
    </div>
  );
}

function CampaignDetail({ campaign, days }: { campaign: string; days: number }) {
  const [series, setSeries] = useState<CampaignDay[] | null>(null);
  const [error, setError] = useState("");

  useEffect(() => {
    let live = true;
    setSeries(null);
    setError("");
    api
      .adminCampaignSeries(campaign, days)
      .then((r) => live && setSeries(r.days))
      .catch((e) => live && setError(errText(e, t("بارگذاری روند کمپین ناموفق بود.", "Could not load the campaign trend."))));
    return () => {
      live = false;
    };
  }, [campaign, days]);

  return (
    <section className="card panel">
      <div className="panel-head">
        <h3>
          <bdi>{campaign}</bdi>
        </h3>
      </div>
      {error && (
        <div className="form-error" role="alert">
          {error}
        </div>
      )}
      {series === null && !error && (
        <div className="list-loading" role="status">
          <span className="spinner" />
          <span className="sr-only">{t("در حال بارگذاری", "Loading")}</span>
        </div>
      )}
      {series && series.length === 0 && <p className="muted">{t("برای این کمپین هنوز داده‌ای نیست.", "No data yet for this campaign.")}</p>}
      {series && series.length > 0 && <CampaignChart days={series} />}
    </section>
  );
}

function Campaigns() {
  const [rows, setRows] = useState<Campaign[] | null>(null);
  const [ready, setReady] = useState(true);
  const [error, setError] = useState("");
  const [days, setDays] = useState("30");
  const [selected, setSelected] = useState<string | null>(null);

  useEffect(() => {
    let live = true;
    setRows(null);
    setError("");
    api
      .adminCampaigns(Number(days))
      .then((r) => {
        if (!live) return;
        setRows(r.campaigns);
        setReady(r.ready);
      })
      .catch((e) => live && setError(errText(e, t("بارگذاری کمپین‌ها ناموفق بود.", "Could not load campaigns."))));
    return () => {
      live = false;
    };
  }, [days]);

  return (
    <>
      <LinkBuilder />
      <section className="card panel">
        <div className="panel-head">
          <h3>{t("کمپین‌های بازاریابی", "Marketing campaigns")}</h3>
          <Segmented
            label={t("بازه", "Range")}
            options={[
              { id: "7", label: t("۷ روز", "7 days") },
              { id: "30", label: t("۳۰ روز", "30 days") },
              { id: "90", label: t("۹۰ روز", "90 days") },
            ]}
            value={days}
            onChange={setDays}
          />
        </div>
        {!ready && <p className="muted">{t("پایگاه داده‌ی ClickHouse برای کمپین‌ها هنوز وصل نشده است.", "The ClickHouse database for campaigns is not connected yet.")}</p>}
        {error && (
          <div className="form-error" role="alert">
            {error}
          </div>
        )}
        {rows === null && !error ? (
          <div className="list-loading" role="status">
            <span className="spinner" />
            <span className="sr-only">{t("در حال بارگذاری", "Loading")}</span>
          </div>
        ) : (
          <div className="table-wrap">
            <table className="data-table">
              <thead>
                <tr>
                  <th scope="col">{t("کمپین", "Campaign")}</th>
                  <th scope="col">{t("منبع / رسانه", "Source / medium")}</th>
                  <th scope="col">{t("بازدید", "Visits")}</th>
                  <th scope="col">{t("بازدیدکننده یکتا", "Unique visitors")}</th>
                  <th scope="col">{t("ثبت‌نام", "Signups")}</th>
                  <th scope="col">{t("پرداخت", "Payments")}</th>
                  <th scope="col">{t("درآمد", "Revenue")}</th>
                </tr>
              </thead>
              <tbody>
                {rows?.map((r) => (
                  <tr key={`${r.campaign}:${r.source}:${r.medium}`} className="row-click" onClick={() => setSelected(r.campaign)}>
                    <td>
                      <bdi>{r.campaign || t("(بدون نام)", "(none)")}</bdi>
                    </td>
                    <td className="cell-sub" dir="ltr">
                      {r.source}
                      {r.medium ? ` / ${r.medium}` : ""}
                    </td>
                    <td>{fmtNum(r.visits)}</td>
                    <td>{fmtNum(r.uniques)}</td>
                    <td>{fmtNum(r.signups)}</td>
                    <td>{fmtNum(r.payments)}</td>
                    <td>{toman(r.revenue)}</td>
                  </tr>
                ))}
                {rows?.length === 0 && (
                  <tr>
                    <td colSpan={7} className="muted">
                      {t("هنوز بازدیدی از لینک‌های ردیابی ثبت نشده.", "No visits from tracking links yet.")}
                    </td>
                  </tr>
                )}
              </tbody>
            </table>
          </div>
        )}
      </section>
      {selected !== null && <CampaignDetail campaign={selected} days={Number(days)} />}
    </>
  );
}

function LatestChats() {
  const [rows, setRows] = useState<AdminChatRow[] | null>(null);
  const [more, setMore] = useState(false);
  const [error, setError] = useState("");
  const [loading, setLoading] = useState(false);
  const [query, setQuery] = useState("");
  const [applied, setApplied] = useState("");

  const seq = useRef(0);

  const load = useCallback((offset: number, q: string) => {
    const mine = ++seq.current;
    setLoading(true);
    setError("");
    api
      .adminLatestChats(offset, q)
      .then((r) => {
        if (mine !== seq.current) return;
        setRows((old) => (offset === 0 || !old ? r.chats : [...old, ...r.chats]));
        setMore(r.more);
      })
      .catch((e) => mine === seq.current && setError(errText(e, t("بارگذاری گفت‌وگوها ناموفق بود.", "Could not load chats."))))
      .finally(() => mine === seq.current && setLoading(false));
  }, []);

  useEffect(() => {
    setRows(null);
    load(0, applied);
  }, [load, applied]);

  return (
    <section className="card panel">
      <div className="panel-head">
        <h3>{t("آخرین گفت‌وگوها", "Latest chats")}</h3>
        <form
          className="panel-tools"
          onSubmit={(e) => {
            e.preventDefault();
            setApplied(query.trim());
          }}
        >
          <SearchField value={query} onChange={setQuery} onSubmit={setApplied} placeholder={t("جست‌وجوی کاربر یا عنوان", "Search user or title")} ariaLabel={t("جست‌وجوی گفت‌وگوها", "Search chats")} />
        </form>
      </div>
      {error && (
        <div className="form-error" role="alert">
          {error}
        </div>
      )}
      {rows === null ? (
        error ? null : (
        <div className="list-loading" role="status">
          <span className="spinner" />
          <span className="sr-only">{t("در حال بارگذاری", "Loading")}</span>
        </div>
        )
      ) : (
        <div className="latest-chats">
          {rows.map((c) => (
            <a key={c.id} className="latest-chat" href={`/admin/chats/${c.id}`} target="_blank" rel="noopener noreferrer" title={t("باز کردن کامل این گفت‌وگو در زبانه‌ی تازه", "Open the full chat in a new tab")}>
              <span className="latest-chat-head">
                <strong dir="auto">{c.user_name}</strong>
                <span className="muted" dir="ltr">{c.user_email}</span>
                <span className="latest-chat-time muted" title={fmtDateTime(c.updated)}>
                  {c.agent ? `${t("ایجنت", "Agent")} · ` : ""}
                  {fmtNum(c.messages)} {t("پیام", "messages")} · {fmtRelative(c.updated)}
                </span>
              </span>
              <span className="latest-chat-title" dir="auto">{c.title}</span>
              <span className="latest-chat-line">
                <b>{t("اولین پیام", "First")}</b>
                <span dir="auto">{c.first || "-"}</span>
              </span>
              <span className="latest-chat-line">
                <b>{c.last_role === "assistant" ? t("آخرین پاسخ", "Last reply") : t("آخرین پیام", "Last")}</b>
                <span dir="auto">{c.last || "-"}</span>
              </span>
            </a>
          ))}
          {rows.length === 0 && <p className="muted">{t("گفت‌وگویی نیست.", "No chats.")}</p>}
          {more && (
            <button type="button" className="button" disabled={loading} onClick={() => load(rows.length, applied)}>
              {loading ? t("در حال بارگذاری...", "Loading...") : t("بیشتر", "Load more")}
            </button>
          )}
        </div>
      )}
    </section>
  );
}

export function Conversations({ picked }: { picked: Picked }) {
  const [chats, setChats] = useState<Chat[] | null>(null);
  const [error, setError] = useState("");

  useEffect(() => {
    setChats(null);
    setError("");
    if (!picked) return;
    let live = true;
    api
      .adminUserChats(picked.id)
      .then((r) => live && setChats(r.chats))
      .catch((e) => live && setError(errText(e, t("بارگذاری گفت‌وگوها ناموفق بود.", "Could not load chats."))));
    return () => {
      live = false;
    };
  }, [picked]);

  return (
    <section className="card panel">
      <div className="panel-head">
        <h3>{t("گفت‌وگوها", "Chats")}{picked ? t(" این کاربر", " for this user") : ""}</h3>
      </div>
      {!picked ? (
        <p className="muted">{t("برای دیدن گفت‌وگوها یک کاربر را از جدول کاربران انتخاب کنید.", "Pick a user from the users table to see their chats.")}</p>
      ) : error ? (
        <div className="form-error" role="alert">
          {error}
        </div>
      ) : chats === null ? (
        <div className="list-loading" role="status">
          <span className="spinner" />
          <span className="sr-only">{t("در حال بارگذاری", "Loading")}</span>
        </div>
      ) : (
        <div className="table-wrap">
          <table className="data-table">
            <thead>
              <tr>
                <th scope="col">{t("عنوان", "Title")}</th>
                <th scope="col">{t("نوع", "Type")}</th>
                <th scope="col">{t("آخرین بروزرسانی", "Last updated")}</th>
              </tr>
            </thead>
            <tbody>
              {chats.map((c) => (
                <tr key={c.id}>
                  <td className="cell-clip">
                    <a className="link" href={`/admin/chats/${c.id}`} target="_blank" rel="noopener" title={t("باز کردن کامل این گفت‌وگو در زبانه‌ی تازه", "Open the full chat in a new tab")}>
                      <bdi>{c.title}</bdi>
                    </a>
                  </td>
                  <td>{c.agent ? t("ایجنت", "Agent") : t("وب", "Web")}</td>
                  <td title={fmtDateTime(c.updated)}>{fmtRelative(c.updated)}</td>
                </tr>
              ))}
              {chats.length === 0 && (
                <tr>
                  <td colSpan={3} className="empty-cell">
                    {t("گفت‌وگویی نیست.", "No chats.")}
                  </td>
                </tr>
              )}
            </tbody>
          </table>
        </div>
      )}
    </section>
  );
}

function policyBadges(k: AdminKey) {
  if (k.forward) {
    return (
      <span className="badge-row">
        <span className="badge danger">{t("ارسال مستقیم", "Forwarding")}</span>
      </span>
    );
  }
  return (
    <span className="badge-row">
      {k.salam_prompt ? <span className="badge ok">{t("فقط سلام", "Salam only")}</span> : <span className="badge danger">{t("پرامپت سفارشی", "Custom prompt")}</span>}
      {!k.salam_tools && <span className="badge">{t("بدون MCP", "No MCP")}</span>}
      {k.salam_prompt && k.system_prompt && <span className="badge">{t("دستور اپراتور", "Operator note")}</span>}
    </span>
  );
}

function KeyPolicyEditor({ k, onSaved, onClose, notify }: { k: AdminKey; onSaved: (k: AdminKey) => void; onClose: () => void; notify: (msg: string, ok?: boolean) => void }) {
  const [salam, setSalam] = useState(k.salam_prompt);
  const [tools, setTools] = useState(k.salam_tools);
  const [prompt, setPrompt] = useState(k.system_prompt);
  const [forward, setForward] = useState(k.forward);
  const [saving, setSaving] = useState(false);

  const save = async (e: FormEvent) => {
    e.preventDefault();
    setSaving(true);
    try {
      const r = await api.adminUpdateKey(k.id, { salam_prompt: salam, salam_tools: tools, system_prompt: prompt, forward });
      onSaved(r.key);
      notify(t("تنظیم کلید ذخیره شد.", "Key settings saved."), true);
    } catch (err) {
      notify(errText(err, t("ذخیره‌ی تنظیم کلید ناموفق بود.", "Could not save the key settings.")));
    } finally {
      setSaving(false);
    }
  };

  return (
    <form className="grant key-policy" onSubmit={save}>
      <div className="grant-head">
        <h4>
          {t("تنظیم کلید", "Settings for key")} <bdi className="strong">{k.name}</bdi>
        </h4>
        <p className="muted">{t("پیش‌فرض هر کلید: دستیار فقط با سلام کار می‌کند و ابزارهای MCP سلام روشن است. این تنظیم فقط با این کلید عوض می‌شود.", "By default a key answers in Salam only, with the Salam MCP tools on. These switches only change this key.")}</p>
      </div>
      <Checkbox
        checked={forward}
        onChange={setForward}
        label={t("ارسال مستقیم به مدل (بدون هیچ لایه‌ای)", "Forward straight to the model (no layers)")}
        hint={t("روشن: پیام‌ها و پرامپت سیستمی خود برنامه همان‌طور که هست فرستاده می‌شود. نه سیاست سلام، نه بررسی تزریق پرامپت، نه ابزارهای MCP، نه پالایش پاسخ و نه افزودن هم‌نویسنده به کامیت. محدودیت مصرف و ثبت درخواست‌ها می‌ماند. مدل ممکن است نام خودش را بگوید.", "On: the messages and the application's own system prompt are sent as they are. No Salam policy, no prompt injection check, no MCP tools, no filtering of the answer and no commit co-author. Limits and request logging stay. The model may name itself.")}
      />
      <Checkbox
        checked={salam}
        disabled={forward}
        onChange={setSalam}
        label={t("پرامپت سیستمی سلام", "Salam system prompt")}
        hint={t("خاموش: پرامپت و سیاست سلام برداشته می‌شود و فقط پرامپت زیر به کار می‌رود، با پروفایل ساده‌ی موتور.", "Off: the Salam prompt and policy are removed and only the prompt below is used, on the engine's plain profile.")}
      />
      <Checkbox
        checked={tools}
        disabled={forward}
        onChange={setTools}
        label={t("ابزارهای MCP", "MCP tools")}
        hint={t("خاموش: دستیار هیچ ابزاری صدا نمی‌زند (نه salam_check و نه جست‌وجو).", "Off: the assistant calls no tools at all (no salam_check, no search).")}
      />
      <label className="grant-field">
        <span>
          {salam ? t("دستور اپراتور", "Operator instructions") : t("پرامپت سیستمی کامل", "Full system prompt")} <span className="opt">{t("اختیاری", "optional")}</span>
        </span>
        <textarea dir="auto" rows={6} disabled={forward} value={prompt} onChange={(e) => setPrompt(e.target.value)} placeholder={salam ? t("بعد از سیاست سلام اضافه می‌شود و نمی‌تواند آن را بردارد.", "Added after the Salam policy; it cannot lift it.") : t("همه‌ی پرامپت سیستمی این کلید.", "The whole system prompt for this key.")} />
      </label>
      <div className="grant-actions key-policy-actions">
        <button type="submit" className="button primary" disabled={saving}>
          {saving ? <span className="spinner" /> : null}
          {t("ذخیره", "Save")}
        </button>
        <button type="button" className="button ghost" onClick={onClose}>
          {t("بستن", "Close")}
        </button>
      </div>
    </form>
  );
}

export function KeyPolicies({ picked, notify }: { picked: Picked; notify: (msg: string, ok?: boolean) => void }) {
  const [keys, setKeys] = useState<AdminKey[] | null>(null);
  const [ready, setReady] = useState(true);
  const [error, setError] = useState("");
  const [custom, setCustom] = useState(false);
  const [open, setOpen] = useState<number | null>(null);
  const [more, setMore] = useState(false);
  const [loadingMore, setLoadingMore] = useState(false);

  useEffect(() => {
    let live = true;
    setKeys(null);
    setError("");
    setMore(false);
    api
      .adminKeys({ user: picked?.id, custom })
      .then((r) => {
        if (!live) return;
        setKeys(r.keys);
        setReady(r.plain_ready);
        setMore(r.keys.length >= 50);
      })
      .catch((e) => live && setError(errText(e, t("بارگذاری کلیدها ناموفق بود.", "Could not load keys."))));
    return () => {
      live = false;
    };
  }, [picked, custom]);

  const loadMore = async () => {
    if (!keys || keys.length === 0) return;
    setLoadingMore(true);
    try {
      const r = await api.adminKeys({ user: picked?.id, custom, before: keys[keys.length - 1].id });
      setKeys((cur) => [...(cur ?? []), ...r.keys]);
      setMore(r.keys.length >= 50);
    } catch (e) {
      notify(errText(e, t("بارگذاری کلیدها ناموفق بود.", "Could not load keys.")));
    } finally {
      setLoadingMore(false);
    }
  };

  return (
    <section className="card panel">
      <div className="panel-head">
        <h3>{t("کلیدهای API", "API keys")}{picked ? t(" این کاربر", " for this user") : ""}</h3>
        <Segmented
          label={t("نما", "View")}
          options={[
            { id: "all", label: t("همه", "All") },
            { id: "custom", label: t("تنظیم‌شده", "Customized") },
          ]}
          value={custom ? "custom" : "all"}
          onChange={(v) => setCustom(v === "custom")}
        />
      </div>
      {!ready && (
        <p className="policy-warn" role="status">
          {t("موتور پروفایل ساده ندارد (AI_ENGINE_AGENT_RAW)، پس کلیدهایی که پرامپت سلامشان خاموش است هنوز با پروفایل سلام پاسخ می‌گیرند و کلیدهای ارسال مستقیم پاسخی نمی‌گیرند.", "The engine has no plain profile (AI_ENGINE_AGENT_RAW), so keys with the Salam prompt off are still answered by the Salam profile and forwarding keys get no answer.")}
        </p>
      )}
      {error && (
        <div className="form-error" role="alert">
          {error}
        </div>
      )}
      {keys === null && !error ? (
        <div className="list-loading" role="status">
          <span className="spinner" />
          <span className="sr-only">{t("در حال بارگذاری", "Loading")}</span>
        </div>
      ) : (
        <div className="table-wrap">
          <table className="data-table">
            <thead>
              <tr>
                <th scope="col">{t("کاربر", "User")}</th>
                <th scope="col">{t("کلید", "Key")}</th>
                <th scope="col">{t("آخرین استفاده", "Last used")}</th>
                <th scope="col">{t("درخواست", "Requests")}</th>
                <th scope="col">{t("رفتار", "Behavior")}</th>
                <th scope="col">
                  <span className="sr-only">{t("کارها", "Actions")}</span>
                </th>
              </tr>
            </thead>
            <tbody>
              {keys?.map((k) => (
                <Fragment key={k.id}>
                  <tr className={k.revoked ? "revoked" : ""}>
                    <td>
                      <bdi>{k.user.name}</bdi>
                      <span className="cell-sub" dir="ltr">
                        {k.user.email}
                      </span>
                    </td>
                    <td>
                      <bdi>{k.name}</bdi>
                      <span className="cell-sub cell-mono" dir="ltr">
                        {k.prefix}…{k.revoked ? ` ${t("(باطل)", "(revoked)")}` : ""}
                      </span>
                    </td>
                    <td title={k.last_used ? fmtDateTime(k.last_used) : undefined}>{fmtRelative(k.last_used)}</td>
                    <td>{fmtNum(k.requests)}</td>
                    <td title={k.policy_at ? fmtDateTime(k.policy_at) : undefined}>{policyBadges(k)}</td>
                    <td>
                      <button type="button" className="button ghost small" aria-expanded={open === k.id} onClick={() => setOpen(open === k.id ? null : k.id)} aria-label={t(`تنظیم کلید ${k.name}`, `Settings for key ${k.name}`)}>
                        {t("تنظیم", "Settings")}
                      </button>
                    </td>
                  </tr>
                  {open === k.id && (
                    <tr className="key-policy-row">
                      <td colSpan={6}>
                        <KeyPolicyEditor
                          k={k}
                          notify={notify}
                          onClose={() => setOpen(null)}
                          onSaved={(saved) => setKeys((cur) => (cur ? cur.map((x) => (x.id === saved.id ? saved : x)) : cur))}
                        />
                      </td>
                    </tr>
                  )}
                </Fragment>
              ))}
              {keys && keys.length === 0 && (
                <tr>
                  <td colSpan={6} className="empty-cell">
                    {custom ? t("کلید تنظیم‌شده‌ای نیست.", "No customized keys.") : t("کلیدی ساخته نشده است.", "No keys yet.")}
                  </td>
                </tr>
              )}
            </tbody>
          </table>
        </div>
      )}
      {loadingMore && (
        <div className="list-loading" role="status">
          <span className="spinner" />
          <span className="sr-only">{t("در حال بارگذاری", "Loading")}</span>
        </div>
      )}
      {more && !loadingMore && (
        <button type="button" className="button ghost more" onClick={loadMore}>
          {t("نمایش موارد بیشتر", "Show more")}
        </button>
      )}
    </section>
  );
}

export function AppsTable({ picked, notify }: { picked: Picked; notify: (msg: string, ok?: boolean) => void }) {
  const [apps, setApps] = useState<AdminApp[] | null>(null);
  const [error, setError] = useState("");
  const [busy, setBusy] = useState<number | null>(null);
  const [more, setMore] = useState(false);
  const [loadingMore, setLoadingMore] = useState(false);

  useEffect(() => {
    let live = true;
    setApps(null);
    setError("");
    setMore(false);
    api
      .adminApps(picked?.id)
      .then((r) => {
        if (!live) return;
        setApps(r.apps);
        setMore(r.apps.length >= 50);
      })
      .catch((e) => live && setError(errText(e, t("بارگذاری برنامه‌ها ناموفق بود.", "Could not load apps."))));
    return () => {
      live = false;
    };
  }, [picked]);

  const loadMore = async () => {
    if (!apps || apps.length === 0) return;
    setLoadingMore(true);
    try {
      const r = await api.adminApps(picked?.id, apps[apps.length - 1].id);
      setApps((cur) => [...(cur ?? []), ...r.apps]);
      setMore(r.apps.length >= 50);
    } catch (e) {
      notify(errText(e, t("بارگذاری برنامه‌ها ناموفق بود.", "Could not load apps.")));
    } finally {
      setLoadingMore(false);
    }
  };

  const revoke = async (a: AdminApp) => {
    const ok = await confirmDialog({
      title: t("قطع اتصال برنامه", "Disconnect app"),
      subject: a.client.name,
      message: (
        <>
          {t("اتصال این برنامه برای", "This app will be disconnected for")} <Subject>{a.user.name}</Subject>{t(" قطع می‌شود.", ".")}
        </>
      ),
      confirmLabel: t("قطع اتصال", "Disconnect"),
      icon: "alert",
    });
    if (!ok) return;
    setBusy(a.id);
    try {
      await api.adminRevokeApp(a.id);
      setApps((cur) => (cur ? cur.map((x) => (x.id === a.id ? { ...x, revoked: true } : x)) : cur));
      notify(t("اتصال قطع شد.", "App disconnected."), true);
    } catch (e) {
      notify(errText(e, t("قطع اتصال ناموفق بود.", "Could not disconnect the app.")));
    } finally {
      setBusy(null);
    }
  };

  return (
    <section className="card panel">
      <div className="panel-head">
        <h3>{t("برنامه‌های متصل", "Connected apps")}{picked ? t(" این کاربر", " for this user") : ""}</h3>
      </div>
      {error && (
        <div className="form-error" role="alert">
          {error}
        </div>
      )}
      {apps === null && !error ? (
        <div className="list-loading" role="status">
          <span className="spinner" />
          <span className="sr-only">{t("در حال بارگذاری", "Loading")}</span>
        </div>
      ) : (
        <div className="table-wrap">
          <table className="data-table">
            <thead>
              <tr>
                <th scope="col">{t("کاربر", "User")}</th>
                <th scope="col">{t("برنامه", "App")}</th>
                <th scope="col">{t("میزبان", "Host")}</th>
                <th scope="col">{t("دسترسی", "Access")}</th>
                <th scope="col">{t("اتصال", "Connected")}</th>
                <th scope="col">{t("آخرین استفاده", "Last used")}</th>
                <th scope="col">{t("فراخوانی", "Calls")}</th>
                <th scope="col">{t("وضعیت", "Status")}</th>
                <th scope="col">
                  <span className="sr-only">{t("کارها", "Actions")}</span>
                </th>
              </tr>
            </thead>
            <tbody>
              {apps?.map((a) => (
                <tr key={a.id} className={a.revoked ? "revoked" : ""}>
                  <td>
                    <bdi>{a.user.name}</bdi>
                    <span className="cell-sub" dir="ltr">
                      {a.user.email}
                    </span>
                  </td>
                  <td>
                    <bdi>{a.client.name}</bdi>
                    <span className="cell-sub">{a.client.kind === "cimd" ? t("تأییدشده", "Verified") : t("تأییدنشده", "Unverified")}</span>
                  </td>
                  <td dir="ltr" className="cell-ltr">
                    {a.client.host}
                  </td>
                  <td dir="ltr" className="cell-ltr">
                    {a.scope}
                  </td>
                  <td title={fmtDateTime(a.created)}>{fmtDate(a.created)}</td>
                  <td title={a.last_used ? fmtDateTime(a.last_used) : undefined}>{fmtRelative(a.last_used)}</td>
                  <td>{fmtNum(a.calls)}</td>
                  <td>{a.revoked ? <span className="badge">{t("قطع‌شده", "Disconnected")}</span> : <span className="badge ok">{t("فعال", "Active")}</span>}</td>
                  <td>
                    {!a.revoked && (
                      <button type="button" className="button danger small" disabled={busy === a.id} onClick={() => revoke(a)} aria-label={t(`قطع اتصال ${a.client.name} برای ${a.user.name}`, `Disconnect ${a.client.name} for ${a.user.name}`)}>
                        {busy === a.id ? <span className="spinner" /> : t("قطع اتصال", "Disconnect")}
                      </button>
                    )}
                  </td>
                </tr>
              ))}
              {apps && apps.length === 0 && (
                <tr>
                  <td colSpan={9} className="empty-cell">
                    {t("برنامه‌ی متصلی نیست.", "No connected apps.")}
                  </td>
                </tr>
              )}
            </tbody>
          </table>
        </div>
      )}
      {loadingMore && (
        <div className="list-loading" role="status">
          <span className="spinner" />
          <span className="sr-only">{t("در حال بارگذاری", "Loading")}</span>
        </div>
      )}
      {more && !loadingMore && (
        <button type="button" className="button ghost more" onClick={loadMore}>
          {t("نمایش موارد بیشتر", "Show more")}
        </button>
      )}
    </section>
  );
}

export function TelegramSessions({ picked, onPick }: { picked: Picked; onPick: (p: Picked) => void }) {
  const [data, setData] = useState<AdminTelegram | null>(null);
  const [error, setError] = useState("");

  useEffect(() => {
    let live = true;
    const load = () =>
      api
        .adminTelegram()
        .then((r) => live && (setData(r), setError("")))
        .catch((e) => live && setError(errText(e, t("بارگذاری نشست‌های تلگرام ناموفق بود.", "Could not load Telegram sessions."))));
    load();
    const timer = window.setInterval(load, 15000);
    return () => {
      live = false;
      window.clearInterval(timer);
    };
  }, []);

  const online = (seen: number) => !!data && seen > data.now - 300;
  const links = (data?.links ?? []).filter((l) => !picked || l.user.id === picked.id);
  const guests = picked ? [] : data?.guests ?? [];
  const who = (name: string, username: string) => (
    <>
      <bdi>{name || "-"}</bdi>
      {username && (
        <span className="cell-sub" dir="ltr">
          @{username}
        </span>
      )}
    </>
  );
  const state = (seen: number, answering: boolean) => (
    <>
      {answering ? <span className="badge ok">{t("در حال پاسخ", "Answering")}</span> : online(seen) ? <span className="badge ok">{t("آنلاین", "Online")}</span> : <span className="muted">{seen ? fmtRelative(seen) : "-"}</span>}
    </>
  );

  return (
    <section className="card panel">
      <div className="panel-head">
        <h3>{t("نشست‌های تلگرام", "Telegram sessions")}</h3>
        {data && <span className="muted">{t(`${fmtNum(data.online_links)} کاربر و ${fmtNum(data.online_guests)} مهمان آنلاین (۵ دقیقه‌ی اخیر)`, `${fmtNum(data.online_links)} users and ${fmtNum(data.online_guests)} guests online (last 5 minutes)`)}</span>}
      </div>
      {error && (
        <div className="form-error" role="alert">
          {error}
        </div>
      )}
      <div className="table-wrap">
        <table className="data-table">
          <thead>
            <tr>
              <th scope="col">{t("تلگرام", "Telegram")}</th>
              <th scope="col">{t("حساب سلام", "Salam account")}</th>
              <th scope="col">{t("وضعیت", "Status")}</th>
              <th scope="col">{t("گفت‌وگو", "Chats")}</th>
              <th scope="col">{t("پیام", "Messages")}</th>
              <th scope="col">{t("زبان", "Language")}</th>
              <th scope="col">{t("اتصال", "Connected")}</th>
            </tr>
          </thead>
          <tbody>
            {links.map((l) => (
              <tr key={`l${l.tg_id}`}>
                <td>{who(l.name, l.username)}</td>
                <td>
                  <button type="button" className="link" onClick={() => onPick(picked?.id === l.user.id ? null : { id: l.user.id, name: l.user.name })} title={t("نمایش فعالیت این کاربر", "Show this user's activity")}>
                    <bdi>{l.user.name}</bdi>
                  </button>
                  <span className="cell-sub" dir="ltr">
                    {l.user.email}
                  </span>
                </td>
                <td>{state(l.last_seen, l.answering)}</td>
                <td>{fmtNum(l.chats)}</td>
                <td>{fmtNum(l.messages)}</td>
                <td>{l.lang === "en" ? "English" : "فارسی"}</td>
                <td title={fmtDateTime(l.created)}>{fmtDate(l.created)}</td>
              </tr>
            ))}
            {guests.map((g) => (
              <tr key={`g${g.tg_id}`}>
                <td>{who(g.name, g.username)}</td>
                <td className="muted">{t("مهمان", "Guest")}</td>
                <td>{state(g.last_seen, g.answering)}</td>
                <td>-</td>
                <td>{fmtNum(g.messages)}</td>
                <td>{g.lang === "en" ? "English" : "فارسی"}</td>
                <td title={fmtDateTime(g.created)}>{fmtDate(g.created)}</td>
              </tr>
            ))}
            {data && links.length === 0 && guests.length === 0 && (
              <tr>
                <td colSpan={7} className="empty-cell">
                  {t("هنوز کسی از تلگرام استفاده نکرده است.", "Nobody has used Telegram yet.")}
                </td>
              </tr>
            )}
            {!data && !error && (
              <tr>
                <td colSpan={7} className="empty-cell">
                  <span className="list-loading inline" role="status">
                    <span className="spinner" />
                  </span>
                </td>
              </tr>
            )}
          </tbody>
        </table>
      </div>
    </section>
  );
}

const OS_BADGE: Record<string, string> = {
  Windows: "Win",
  macOS: "mac",
  Linux: "Lin",
  Android: "And",
  iOS: "iOS",
  iPadOS: "iPad",
  ChromeOS: "Chr",
  Tizen: "TV",
  webOS: "TV",
};

function kindName(kind: string): string {
  switch (kind) {
    case "desktop":
      return t("رایانه", "Desktop");
    case "mobile":
      return t("موبایل", "Mobile");
    case "tablet":
      return t("تبلت", "Tablet");
    case "tv":
      return t("تلویزیون", "TV");
    case "bot":
      return t("ربات", "Bot");
    case "cli":
      return t("ابزار خط فرمان", "Command-line tool");
    default:
      return t("نامشخص", "Unknown");
  }
}

function deviceKey(s: AdminSession): string {
  const d = s.device;
  if (!d || (!d.os && !d.browser)) return "";
  return [s.user.id, s.client, d.os_label, d.model, d.browser, d.arch, s.ip].join("|");
}

function osTitle(s: AdminSession): string {
  const d = s.device;
  const parts = [s.os_version, d?.build ? `build ${d.build}` : "", d?.arch || s.arch].filter(Boolean);
  return Array.from(new Set(parts)).join(", ");
}

function shortAgent(ua: string): string {
  const browser = /Edg\/[\d.]+|OPR\/[\d.]+|Firefox\/[\d.]+|Chrome\/[\d.]+|Version\/[\d.]+ Safari|Safari\/[\d.]+/.exec(ua)?.[0] ?? "";
  const os = /Windows NT [\d.]+|Mac OS X [\d_]+|Android [\d.]+|iPhone OS [\d_]+|Linux/.exec(ua)?.[0]?.replace(/_/g, ".") ?? "";
  return [browser.replace("Version/", "Safari ").replace(" Safari", ""), os].filter(Boolean).join(t("، ", ", ")) || ua.slice(0, 60);
}

function GuestThread({ id }: { id: number }) {
  const [msgs, setMsgs] = useState<GuestMessage[] | null>(null);
  const [error, setError] = useState("");
  useEffect(() => {
    let live = true;
    api
      .adminGuest(id)
      .then((r) => live && setMsgs(r.messages))
      .catch((e) => live && setError(errText(e, t("بارگذاری گفت‌وگو ناموفق بود.", "Loading the chat failed."))));
    return () => {
      live = false;
    };
  }, [id]);
  if (error)
    return (
      <div className="form-error" role="alert">
        {error}
      </div>
    );
  if (!msgs)
    return (
      <div className="list-loading" role="status">
        <span className="spinner" />
      </div>
    );
  return (
    <div className="guest-thread">
      {msgs.map((m) => (
        <div key={m.id} className={`guest-msg ${m.role}`}>
          <span className="guest-who">
            {m.role === "user" ? t("مهمان", "Guest") : t("سِلامِت", "Salamat")} · <span title={fmtDateTime(m.created)}>{fmtRelative(m.created)}</span>
            {m.status !== "done" && <span className="muted"> ({m.status})</span>}
          </span>
          <div dir="auto">{m.role === "user" ? <p className="guest-text">{m.body}</p> : <Markdown text={m.body} />}</div>
        </div>
      ))}
      {msgs.length === 0 && <p className="muted">{t("پیامی نیست.", "No messages.")}</p>}
    </div>
  );
}

function Guests() {
  const [rows, setRows] = useState<AdminGuest[] | null>(null);
  const [total, setTotal] = useState(0);
  const [offset, setOffset] = useState(0);
  const [open, setOpen] = useState<number | null>(null);
  const [error, setError] = useState("");
  useEffect(() => {
    let live = true;
    api
      .adminGuests(offset)
      .then((r) => {
        if (!live) return;
        setRows(r.guests);
        setTotal(r.total);
      })
      .catch((e) => live && setError(errText(e, t("بارگذاری مهمان‌ها ناموفق بود.", "Loading guests failed."))));
    return () => {
      live = false;
    };
  }, [offset]);
  return (
    <section className="card panel">
      <div className="panel-head">
        <h3>{t("گفت‌وگوهای مهمان سایت", "Website guest chats")}</h3>
      </div>
      {error ? (
        <div className="form-error" role="alert">
          {error}
        </div>
      ) : rows === null ? (
        <div className="list-loading" role="status">
          <span className="spinner" />
        </div>
      ) : (
        <>
          <div className="table-wrap">
            <table className="data-table">
              <thead>
                <tr>
                  <th scope="col">{t("اولین پرسش", "First question")}</th>
                  <th scope="col">{t("پیام", "Messages")}</th>
                  <th scope="col">{t("زبان", "Language")}</th>
                  <th scope="col">IP</th>
                  <th scope="col">{t("شروع", "Started")}</th>
                  <th scope="col">{t("آخرین پیام", "Last message")}</th>
                </tr>
              </thead>
              <tbody>
                {rows.map((g) => (
                  <Fragment key={g.id}>
                    <tr className={open === g.id ? "selected" : ""}>
                      <td className="cell-clip">
                        <button type="button" className="link" onClick={() => setOpen((o) => (o === g.id ? null : g.id))} aria-expanded={open === g.id} title={g.first}>
                          <bdi>{g.first || t("(بدون پیام)", "(no message)")}</bdi>
                        </button>
                      </td>
                      <td>{fmtNum(g.messages)}</td>
                      <td>{g.lang === "en" ? "English" : "فارسی"}</td>
                      <td dir="ltr" className="cell-ltr">
                        {g.ip || "-"}
                      </td>
                      <td title={fmtDateTime(g.created)}>{fmtRelative(g.created)}</td>
                      <td title={fmtDateTime(g.updated)}>{fmtRelative(g.updated)}</td>
                    </tr>
                    {open === g.id && (
                      <tr>
                        <td colSpan={6}>
                          <GuestThread id={g.id} />
                        </td>
                      </tr>
                    )}
                  </Fragment>
                ))}
                {rows.length === 0 && (
                  <tr>
                    <td colSpan={6} className="empty-cell">
                      {t("هنوز مهمانی از سایت نپرسیده است.", "No website guest has asked anything yet.")}
                    </td>
                  </tr>
                )}
              </tbody>
            </table>
          </div>
          <div className="pager">
            <span className="muted">
              {fmtNum(total === 0 ? 0 : offset + 1)} {t("تا", "to")} {fmtNum(Math.min(total, offset + rows.length))} {t("از", "of")} {fmtNum(total)}
            </span>
            <div>
              <button type="button" className="button ghost small" disabled={offset === 0} onClick={() => setOffset(Math.max(0, offset - PAGE_SIZE))}>
                {t("قبلی", "Previous")}
              </button>
              <button type="button" className="button ghost small" disabled={offset + PAGE_SIZE >= total} onClick={() => setOffset(offset + PAGE_SIZE)}>
                {t("بعدی", "Next")}
              </button>
            </div>
          </div>
        </>
      )}
    </section>
  );
}

const PLATFORM_DAYS = [
  { id: "7", label: t("۷ روز", "7 days") },
  { id: "30", label: t("۳۰ روز", "30 days") },
  { id: "0", label: t("همه", "All") },
];

function platformName(id: string): string {
  switch (id) {
    case "windows":
      return "Windows";
    case "macos":
      return "macOS";
    case "linux":
      return "Linux";
    case "other":
      return t("سایر سیستم‌ها", "Other systems");
    case "telegram":
      return t("ربات تلگرام", "Telegram bot");
    default:
      return t("نامشخص (وب و چت‌بات سایت)", "Unknown (website and chatbot)");
  }
}

function PlatformsPanel() {
  const [days, setDays] = useState("30");
  const [data, setData] = useState<AdminPlatforms | null>(null);
  const [error, setError] = useState("");

  useEffect(() => {
    let live = true;
    setError("");
    api
      .adminPlatforms(Number(days))
      .then((r) => live && setData(r))
      .catch((e) => live && setError(errText(e, t("بارگذاری آمار سیستم‌عامل‌ها ناموفق بود.", "Could not load the platform breakdown."))));
    return () => {
      live = false;
    };
  }, [days]);

  const total = data?.total ?? 0;
  const pct = (n: number) => (total === 0 ? "0" : fmtNum(Math.round((n / total) * 1000) / 10));
  return (
    <section className="card panel">
      <div className="panel-head">
        <h3>{t("سیستم‌عامل نشست‌ها", "Session platforms")}</h3>
        <Segmented label={t("بازه", "Period")} options={PLATFORM_DAYS} value={days} onChange={setDays} />
      </div>
      {error ? (
        <div className="form-error" role="alert">
          {error}
        </div>
      ) : data === null ? (
        <div className="list-loading" role="status">
          <span className="spinner" />
          <span className="sr-only">{t("در حال بارگذاری", "Loading")}</span>
        </div>
      ) : total === 0 ? (
        <p className="empty-list">{t("هنوز نشستی نیست.", "No sessions yet.")}</p>
      ) : (
        <>
          <ol className="top-list">
            {data.platforms.map((p) => (
              <li key={p.id}>
                <div className="top-row">
                  <span>{platformName(p.id)}</span>
                  <span className="top-count">
                    {fmtNum(p.count)} ({pct(p.count)}٪)
                  </span>
                </div>
                <span className="meter" aria-hidden="true">
                  <i style={{ width: `${(p.count / total) * 100}%` }} />
                </span>
              </li>
            ))}
          </ol>
          {data.systems.length > 0 && (
            <div className="table-wrap">
              <table className="data-table">
                <thead>
                  <tr>
                    <th scope="col">{t("سیستم‌عامل", "System")}</th>
                    <th scope="col">{t("معماری", "Architecture")}</th>
                    <th scope="col">{t("نشست", "Sessions")}</th>
                  </tr>
                </thead>
                <tbody>
                  {data.systems.map((x) => (
                    <tr key={`${x.os}|${x.version}|${x.arch}`}>
                      <td dir="ltr" className="cell-ltr">
                        {x.version || platformName(x.os)}
                      </td>
                      <td dir="ltr" className="cell-ltr">
                        {x.arch || "-"}
                      </td>
                      <td>{fmtNum(x.count)}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}
        </>
      )}
    </section>
  );
}

export function Sessions({ picked, notify }: { picked: Picked; notify: (msg: string, ok?: boolean) => void }) {
  const [rows, setRows] = useState<AdminSession[] | null>(null);
  const [total, setTotal] = useState(0);
  const [client, setClient] = useState("");
  const [offset, setOffset] = useState(0);
  const [error, setError] = useState("");
  const [busy, setBusy] = useState<number | null>(null);
  const [reload, setReload] = useState(0);

  useEffect(() => {
    setOffset(0);
  }, [client, picked]);

  useEffect(() => {
    let live = true;
    setError("");
    api
      .adminSessions({ user: picked?.id, client: client || undefined, offset })
      .then((r) => {
        if (!live) return;
        setRows(r.sessions);
        setTotal(r.total);
      })
      .catch((e) => live && setError(errText(e, t("بارگذاری نشست‌ها ناموفق بود.", "Could not load sessions."))));
    return () => {
      live = false;
    };
  }, [client, picked, offset, reload]);

  const revoke = async (s: AdminSession) => {
    const ok = await confirmDialog({
      title: t("بستن نشست", "End session"),
      subject: s.user.email,
      message: (
        <>
          {t("نشست", "This user's")} <Subject>{s.client === "agent" ? t("ایجنت", "Agent") : t("وب", "Web")}</Subject> {t("این کاربر بسته می‌شود و در اولین درخواست بعدی، حداکثر تا یک دقیقه، از حساب خارج می‌شود.", "session will be ended. They are signed out on their next request, within a minute at most.")}
        </>
      ),
      confirmLabel: t("بستن نشست", "End session"),
      icon: "alert",
    });
    if (!ok) return;
    setBusy(s.id);
    try {
      await api.revokeSession(s.id);
      notify(t("نشست بسته شد.", "Session ended."), true);
      setReload((n) => n + 1);
    } catch (e) {
      notify(errText(e, t("بستن نشست ناموفق بود.", "Could not end the session.")));
    } finally {
      setBusy(null);
    }
  };

  const revokeAll = async () => {
    if (!picked) return;
    const ok = await confirmDialog({
      title: t("خروج از همه‌ی نشست‌ها", "Sign out everywhere"),
      subject: picked.name,
      message: <>{t("همه‌ی نشست‌های وب و ایجنت این کاربر بسته می‌شود. او باید دوباره وارد شود.", "All of this user's web and agent sessions will be ended. They will have to sign in again.")}</>,
      confirmLabel: t("بستن همه", "End all"),
      icon: "alert",
    });
    if (!ok) return;
    try {
      const r = await api.revokeUserSessions(picked.id);
      notify(t(`${fmtNum(r.revoked)} نشست بسته شد.`, `${fmtNum(r.revoked)} sessions ended.`), true);
      setReload((n) => n + 1);
    } catch (e) {
      notify(errText(e, t("بستن نشست‌ها ناموفق بود.", "Could not end the sessions.")));
    }
  };

  const sameCount = new Map<string, number>();
  for (const s of rows ?? []) {
    const key = deviceKey(s);
    if (key) sameCount.set(key, (sameCount.get(key) ?? 0) + 1);
  }
  return (
    <>
    {!picked && <PlatformsPanel />}
    <section className="card panel">
      <div className="panel-head">
        <h3>{t("نشست‌ها", "Sessions")}{picked ? t(" این کاربر", " for this user") : ""}</h3>
        <div className="row-actions">
          <Segmented
            label={t("نوع", "Type")}
            options={[
              { id: "", label: t("همه", "All") },
              { id: "web", label: t("وب", "Web") },
              { id: "agent", label: t("ایجنت", "Agent") },
            ]}
            value={client}
            onChange={setClient}
          />
          {picked && (
            <button type="button" className="button ghost small danger" onClick={revokeAll}>
              {t("خروج از همه‌ی نشست‌ها", "Sign out everywhere")}
            </button>
          )}
        </div>
      </div>
      {error ? (
        <div className="form-error" role="alert">
          {error}
        </div>
      ) : rows === null ? (
        <div className="list-loading" role="status">
          <span className="spinner" />
          <span className="sr-only">{t("در حال بارگذاری", "Loading")}</span>
        </div>
      ) : (
        <>
          <div className="table-wrap">
            <table className="data-table">
              <thead>
                <tr>
                  <th scope="col">{t("کاربر", "User")}</th>
                  <th scope="col">{t("از", "Client")}</th>
                  <th scope="col">{t("نسخه", "Version")}</th>
                  <th scope="col">{t("سیستم‌عامل", "System")}</th>
                  <th scope="col">{t("مرورگر یا ابزار", "Browser or tool")}</th>
                  <th scope="col">IP</th>
                  <th scope="col">{t("ورود", "Signed in")}</th>
                  <th scope="col">{t("آخرین استفاده", "Last used")}</th>
                  <th scope="col">
                    <span className="sr-only">{t("کارها", "Actions")}</span>
                  </th>
                </tr>
              </thead>
              <tbody>
                {rows.map((s) => (
                  <tr key={s.id}>
                    <td title={s.user.email} data-label={t("کاربر", "User")}>
                      <bdi>{s.user.name}</bdi>
                      {(sameCount.get(deviceKey(s)) ?? 0) > 1 && (
                        <span className="sess-tag" title={t("این کاربر با همین دستگاه و IP چند نشست دارد.", "This user has several sessions from the same device and IP.")}>
                          {t("همان دستگاه", "Same device")} {fmtNum(sameCount.get(deviceKey(s)) ?? 0)}
                        </span>
                      )}
                    </td>
                    <td data-label={t("از", "Client")}>{s.client === "agent" ? t("ایجنت", "Agent") : t("وب", "Web")}</td>
                    <td dir="ltr" className="cell-ltr" data-label={t("نسخه", "Version")}>
                      {s.client_version || "-"}
                    </td>
                    <td dir="ltr" className="cell-ltr" data-label={t("سیستم‌عامل", "System")} title={osTitle(s)}>
                      <span className="cell-stack">
                      {s.device?.os_label ? (
                        <>
                          <span className="os-line">
                            <span className="os-badge" data-os={s.device.os} aria-hidden="true">
                              {OS_BADGE[s.device.os] ?? "OS"}
                            </span>
                            <span>{s.device.os_label}</span>
                          </span>
                          <span className="cell-sub" dir="auto">
                            {[kindName(s.device.kind), s.device.model, s.device.arch].filter(Boolean).join(" · ")}
                          </span>
                        </>
                      ) : s.device && s.device.kind !== "unknown" ? (
                        <span className="cell-sub" dir="auto">
                          {kindName(s.device.kind)}
                        </span>
                      ) : (
                        "-"
                      )}
                      </span>
                    </td>
                    <td dir="ltr" className="cell-ltr cell-clip" data-label={t("مرورگر یا ابزار", "Browser or tool")} title={s.agent || t("بدون user agent", "No user agent")}>
                      <span className="cell-stack">
                        <span>
                          {s.device?.browser_label || (s.agent ? shortAgent(s.agent) : "-")}
                          {s.device?.tool && <span className="sess-tag warn">{s.device.kind === "bot" ? t("ربات", "Bot") : t("ابزار", "Tool")}</span>}
                          {s.device?.webview && <span className="sess-tag">{t("وب‌ویو", "WebView")}</span>}
                        </span>
                        {s.device?.engine && !s.device.tool && <span className="cell-sub">{s.device.engine}</span>}
                      </span>
                    </td>
                    <td dir="ltr" className="cell-ltr" data-label="IP">
                      {s.ip || "-"}
                    </td>
                    <td title={fmtDateTime(s.created)} data-label={t("ورود", "Signed in")}>
                      {fmtRelative(s.created)}
                    </td>
                    <td title={s.last_used ? fmtDateTime(s.last_used) : undefined} data-label={t("آخرین استفاده", "Last used")}>
                      {s.last_used ? fmtRelative(s.last_used) : "-"}
                    </td>
                    <td className="cell-actions">
                      {s.current ? (
                        <span className="muted">{t("نشست فعلی شما", "Your current session")}</span>
                      ) : (
                        <button type="button" className="button ghost small danger" disabled={busy === s.id} onClick={() => revoke(s)}>
                          {t("بستن نشست", "End session")}
                        </button>
                      )}
                    </td>
                  </tr>
                ))}
                {rows.length === 0 && (
                  <tr>
                    <td colSpan={9} className="empty-cell">
                      {t("نشست فعالی نیست.", "No active sessions.")}
                    </td>
                  </tr>
                )}
              </tbody>
            </table>
          </div>
          <div className="pager">
            <span className="muted">
              {fmtNum(total === 0 ? 0 : offset + 1)} {t("تا", "to")} {fmtNum(Math.min(total, offset + rows.length))} {t("از", "of")} {fmtNum(total)}
            </span>
            <div>
              <button type="button" className="button ghost small" disabled={offset === 0} onClick={() => setOffset(Math.max(0, offset - PAGE_SIZE))}>
                {t("قبلی", "Previous")}
              </button>
              <button type="button" className="button ghost small" disabled={offset + PAGE_SIZE >= total} onClick={() => setOffset(offset + PAGE_SIZE)}>
                {t("بعدی", "Next")}
              </button>
            </div>
          </div>
        </>
      )}
    </section>
    </>
  );
}

const KIND_LABEL: Record<string, string> = { image: t("تصویر", "Image"), text: t("متن یا کد", "Text or code"), archive: "ZIP", pdf: "PDF" };

async function saveUpload(f: AdminUpload, notify: (msg: string, ok?: boolean) => void) {
  try {
    const r = await api.adminFile(f.id);
    const bytes = Uint8Array.from(atob(r.data), (c) => c.charCodeAt(0));
    const url = URL.createObjectURL(new Blob([bytes], { type: r.mime }));
    const a = document.createElement("a");
    a.href = url;
    a.download = r.name;
    a.click();
    window.setTimeout(() => URL.revokeObjectURL(url), 10000);
  } catch (e) {
    notify(errText(e, t("دریافت فایل ناموفق بود.", "Could not download the file.")));
  }
}

function UploadPreview({ f }: { f: AdminUpload }) {
  const [src, setSrc] = useState("");
  useEffect(() => {
    let live = true;
    api
      .adminFile(f.id)
      .then((r) => live && setSrc(`data:${r.mime};base64,${r.data}`))
      .catch(() => {});
    return () => {
      live = false;
    };
  }, [f.id]);
  return src ? <img src={src} alt={f.name} className="upload-preview" /> : <span className="spinner tiny" />;
}

export function Uploads({ picked, notify }: { picked: Picked; notify?: (msg: string, ok?: boolean) => void }) {
  const [rows, setRows] = useState<AdminUpload[] | null>(null);
  const [total, setTotal] = useState(0);
  const [kind, setKind] = useState("");
  const [offset, setOffset] = useState(0);
  const [error, setError] = useState("");
  const [open, setOpen] = useState<number | null>(null);
  const tell = notify ?? (() => {});

  useEffect(() => {
    setOffset(0);
  }, [kind, picked]);

  useEffect(() => {
    let live = true;
    setRows(null);
    setError("");
    api
      .adminFiles({ user: picked?.id, kind: kind || undefined, offset })
      .then((r) => {
        if (!live) return;
        setRows(r.files);
        setTotal(r.total);
      })
      .catch((e) => live && setError(errText(e, t("بارگذاری فایل‌ها ناموفق بود.", "Could not load files."))));
    return () => {
      live = false;
    };
  }, [kind, picked, offset]);

  return (
    <section className="card panel">
      <div className="panel-head">
        <h3>{t("فایل‌های بارگذاری‌شده", "Uploaded files")}{picked ? t(" این کاربر", " for this user") : ""}</h3>
        <Segmented
          label={t("نوع", "Type")}
          options={[
            { id: "", label: t("همه", "All") },
            { id: "image", label: t("تصویر", "Image") },
            { id: "text", label: t("متن و کد", "Text and code") },
            { id: "archive", label: "ZIP" },
            { id: "file", label: t("سایر", "Other") },
          ]}
          value={kind}
          onChange={setKind}
        />
      </div>
      {error ? (
        <div className="form-error" role="alert">
          {error}
        </div>
      ) : rows === null ? (
        <div className="list-loading" role="status">
          <span className="spinner" />
          <span className="sr-only">{t("در حال بارگذاری", "Loading")}</span>
        </div>
      ) : (
        <>
          <div className="table-wrap">
            <table className="data-table">
              <thead>
                <tr>
                  <th scope="col">{t("فایل", "File")}</th>
                  <th scope="col">{t("نوع", "Type")}</th>
                  <th scope="col">{t("حجم", "Size")}</th>
                  <th scope="col">{t("کاربر", "User")}</th>
                  <th scope="col">{t("از", "Client")}</th>
                  <th scope="col">{t("زمان", "Time")}</th>
                  <th scope="col">{t("مسیر روی سرور", "Server path")}</th>
                  <th scope="col">
                    <span className="sr-only">{t("کارها", "Actions")}</span>
                  </th>
                </tr>
              </thead>
              <tbody>
                {rows.map((f) => (
                  <Fragment key={f.id}>
                    <tr className={open === f.id ? "selected" : ""}>
                      <td className="cell-clip">
                        <button type="button" className="link" onClick={() => setOpen((o) => (o === f.id ? null : f.id))} aria-expanded={open === f.id} title={f.name}>
                          <bdi>{f.name}</bdi>
                        </button>
                      </td>
                      <td>{KIND_LABEL[f.kind] ?? f.kind}</td>
                      <td>{fmtSize(f.size)}</td>
                      <td title={f.user.email}>
                        <bdi>{f.user.name}</bdi>
                      </td>
                      <td>{f.agent ? t("ایجنت", "Agent") : t("وب", "Web")}</td>
                      <td title={fmtDateTime(f.created)}>{fmtRelative(f.created)}</td>
                      <td dir="ltr" className="cell-ltr cell-clip" title={f.path}>
                        {f.path}
                      </td>
                      <td className="cell-actions">
                        <div className="row-actions">
                          <button type="button" className="button ghost small icon-only" onClick={() => saveUpload(f, tell)} title={t("دریافت", "Download")} aria-label={t("دریافت", "Download")}>
                            <IconDownload width={16} height={16} />
                          </button>
                          <a className="button ghost small icon-only" href={`/admin/chats/${f.chat_id}`} target="_blank" rel="noopener" title={t("گفت‌وگو", "Chat")} aria-label={t("گفت‌وگو", "Chat")}>
                            <IconChat width={16} height={16} />
                          </a>
                        </div>
                      </td>
                    </tr>
                    {open === f.id && (
                      <tr>
                        <td colSpan={8}>
                          {f.kind === "image" ? (
                            <UploadPreview f={f} />
                          ) : f.kind === "archive" ? (
                            <pre dir="ltr" className="upload-listing">
                              {f.listing || t("(بدون فایل متنی)", "(no text files)")}
                            </pre>
                          ) : (
                            <p className="muted">{t("برای دیدن محتوا فایل را دریافت کنید.", "Download the file to see its contents.")}</p>
                          )}
                        </td>
                      </tr>
                    )}
                  </Fragment>
                ))}
                {rows.length === 0 && (
                  <tr>
                    <td colSpan={8} className="empty-cell">
                      {t("فایلی بارگذاری نشده است.", "No files uploaded yet.")}
                    </td>
                  </tr>
                )}
              </tbody>
            </table>
          </div>
          <div className="pager">
            <span className="muted">
              {fmtNum(total === 0 ? 0 : offset + 1)} {t("تا", "to")} {fmtNum(Math.min(total, offset + rows.length))} {t("از", "of")} {fmtNum(total)}
            </span>
            <div>
              <button type="button" className="button ghost small" disabled={offset === 0} onClick={() => setOffset(Math.max(0, offset - PAGE_SIZE))}>
                {t("قبلی", "Previous")}
              </button>
              <button type="button" className="button ghost small" disabled={offset + PAGE_SIZE >= total} onClick={() => setOffset(offset + PAGE_SIZE)}>
                {t("بعدی", "Next")}
              </button>
            </div>
          </div>
        </>
      )}
    </section>
  );
}

export function NoAccess() {
  return (
    <div className="page">
      <section className="card empty-card">
        <div className="notice-icon info">
          <IconShield />
        </div>
        <h3>{t("دسترسی به این بخش ندارید", "You do not have access to this section")}</h3>
        <p className="muted">{t("این صفحه فقط برای مدیران دستیار سلام است. اگر فکر می‌کنید باید دسترسی داشته باشید، با مدیر سایت تماس بگیرید.", "This page is only for Salam AI Assistant admins. If you think you should have access, contact the site admin.")}</p>
        <a className="button ghost" href="/">
          {t("بازگشت به گفت‌وگوها", "Back to chats")}
        </a>
      </section>
    </div>
  );
}

type Section = "overview" | "ai" | "users" | "chats" | "billing" | "api" | "events";

type Sub = { id: string; label: () => string; hint: () => string };

const SECTIONS: { id: Section; icon: typeof IconActivity; label: () => string; hint: () => string; subs: Sub[] }[] = [
  { id: "overview", icon: IconChart, label: () => t("نمای کلی", "Overview"), hint: () => t("آمار، مصرف و روند", "Stats, usage and trends"), subs: [] },
  { id: "ai", icon: IconSpark, label: () => t("هوش مصنوعی", "AI"), hint: () => t("پرسش از داده‌های سرویس", "Ask about the service data"), subs: [] },
  {
    id: "users",
    icon: IconUsers,
    label: () => t("کاربران", "People"),
    hint: () => t("حساب‌ها، تلگرام و نشست‌ها", "Accounts, Telegram and sessions"),
    subs: [
      { id: "accounts", label: () => t("حساب‌ها", "Accounts"), hint: () => t("همه‌ی کاربران ثبت‌نام‌شده", "Every registered user") },
      { id: "registrations", label: () => t("ثبت‌نام آموزش", "Course sign-ups"), hint: () => t("ثبت‌نام دانش‌آموزان و مدرس‌ها از سایت", "Student and teacher sign-ups from the website") },
      { id: "telegram", label: () => t("تلگرام", "Telegram"), hint: () => t("کاربران و مهمان‌های ربات تلگرام", "Telegram bot users and guests") },
      { id: "sessions", label: () => t("نشست‌ها", "Sessions"), hint: () => t("نشست‌های ورود و سیستم‌عامل‌ها", "Sign-in sessions and platforms") },
    ],
  },
  {
    id: "chats",
    icon: IconChat,
    label: () => t("گفت‌وگوها", "Chats"),
    hint: () => t("گفت‌وگوها، مهمان‌ها و فایل‌ها", "Chats, guests and files"),
    subs: [
      { id: "latest", label: () => t("گفت‌وگوها", "Chats"), hint: () => t("آخرین گفت‌وگوها", "Latest chats") },
      { id: "guests", label: () => t("مهمان‌های سایت", "Website guests"), hint: () => t("گفت‌وگوهای مهمان‌ها روی سایت", "Guest chats on the website") },
      { id: "files", label: () => t("فایل‌ها", "Files"), hint: () => t("فایل‌های بارگذاری‌شده", "Uploaded files") },
    ],
  },
  {
    id: "billing",
    icon: IconBadgeCheck,
    label: () => t("فروش", "Billing"),
    hint: () => t("پلن‌ها، اشتراک‌ها و پرداخت‌ها", "Plans, subscriptions and payments"),
    subs: [
      { id: "plans", label: () => t("پلن‌ها", "Plans"), hint: () => t("ساخت و ویرایش پلن‌ها", "Create and edit plans") },
      { id: "subscriptions", label: () => t("اشتراک‌ها", "Subscriptions"), hint: () => t("اشتراک‌های فعال و اعطای پلن", "Active subscriptions and grants") },
      { id: "payments", label: () => t("پرداخت‌ها", "Payments"), hint: () => t("تراکنش‌های پرداخت", "Payment transactions") },
      { id: "discounts", label: () => t("کدهای تخفیف", "Discount codes"), hint: () => t("ساخت و مدیریت کدهای تخفیف", "Create and manage discount codes") },
      { id: "campaigns", label: () => t("کمپین‌ها", "Campaigns"), hint: () => t("بازدید، ثبت‌نام و پرداخت لینک‌های ردیابی", "Visits, signups and payments from tracking links") },
    ],
  },
  {
    id: "api",
    icon: IconKey,
    label: () => t("API", "API"),
    hint: () => t("درخواست‌ها، کلیدها و برنامه‌های متصل", "Requests, keys and connected apps"),
    subs: [
      { id: "requests", label: () => t("درخواست‌ها", "Requests"), hint: () => t("درخواست‌های API", "API requests") },
      { id: "keys", label: () => t("کلیدها", "Keys"), hint: () => t("سیاست و محدودیت کلیدها", "Key policies and limits") },
      { id: "apps", label: () => t("برنامه‌های متصل", "Connected apps"), hint: () => t("برنامه‌های OAuth و MCP", "OAuth and MCP apps") },
    ],
  },
  { id: "events", icon: IconActivity, label: () => t("رویدادها", "Events"), hint: () => t("گزارش رویدادهای سرویس", "Service event log"), subs: [] },
];

function placeFromPath(): { section: (typeof SECTIONS)[number]; sub: Sub | null } {
  const parts = location.pathname.replace(/\/+$/, "").split("/");
  const section = SECTIONS.find((x) => x.id === parts[2]) ?? SECTIONS[0];
  const sub = section.subs.find((x) => x.id === parts[3]) ?? section.subs[0] ?? null;
  return { section, sub };
}

function adminPath(section: Section, sub?: string): string {
  if (section === "overview") return "/admin";
  return sub ? `/admin/${section}/${sub}` : `/admin/${section}`;
}

function arrowMove(e: React.KeyboardEvent, i: number, count: number, go: (next: number) => void) {
  const step = e.key === "ArrowRight" ? 1 : e.key === "ArrowLeft" ? -1 : 0;
  if (step === 0) return;
  const rtl = getComputedStyle(e.currentTarget).direction === "rtl";
  e.preventDefault();
  go((i + (rtl ? -step : step) + count) % count);
}

export function openLink(e: React.MouseEvent, path: string, go: (path: string) => void) {
  if (e.metaKey || e.ctrlKey || e.shiftKey || e.button !== 0) return;
  e.preventDefault();
  go(path);
}

function useShowActive(key: string) {
  useEffect(() => {
    document.querySelector<HTMLElement>(".admin-tab.active, .admin-subtab.active")?.scrollIntoView({ block: "nearest", inline: "center" });
  }, [key]);
}

function TabBar({ active, onNavigate }: { active: Section; onNavigate: (path: string) => void }) {
  useShowActive(active);
  return (
    <nav className="admin-tabs" role="tablist" aria-label={t("بخش‌های مدیریت", "Admin sections")}>
      {SECTIONS.map((x, i) => {
        const Icon = x.icon;
        const on = x.id === active;
        return (
          <a
            key={x.id}
            id={`admin-tab-${x.id}`}
            role="tab"
            aria-selected={on}
            aria-controls="admin-panel"
            tabIndex={on ? 0 : -1}
            href={adminPath(x.id)}
            className={`admin-tab${on ? " active" : ""}`}
            title={x.hint()}
            onKeyDown={(e) =>
              arrowMove(e, i, SECTIONS.length, (n) => {
                onNavigate(adminPath(SECTIONS[n].id));
                requestAnimationFrame(() => document.getElementById(`admin-tab-${SECTIONS[n].id}`)?.focus());
              })
            }
            onClick={(e) => openLink(e, adminPath(x.id), onNavigate)}
          >
            <Icon width={16} height={16} />
            <span>{x.label()}</span>
          </a>
        );
      })}
    </nav>
  );
}

function SubBar({ section, active, onNavigate }: { section: Section; active: string; onNavigate: (path: string) => void }) {
  const subs = SECTIONS.find((x) => x.id === section)?.subs ?? [];
  if (subs.length === 0) return null;
  return (
    <nav className="admin-subtabs" role="tablist" aria-label={t("صفحه‌های این بخش", "Pages in this section")}>
      {subs.map((x, i) => {
        const on = x.id === active;
        return (
          <a
            key={x.id}
            id={`admin-sub-${x.id}`}
            role="tab"
            aria-selected={on}
            tabIndex={on ? 0 : -1}
            href={adminPath(section, x.id)}
            className={`admin-subtab${on ? " active" : ""}`}
            title={x.hint()}
            onKeyDown={(e) =>
              arrowMove(e, i, subs.length, (n) => {
                onNavigate(adminPath(section, subs[n].id));
                requestAnimationFrame(() => document.getElementById(`admin-sub-${subs[n].id}`)?.focus());
              })
            }
            onClick={(e) => openLink(e, adminPath(section, x.id), onNavigate)}
          >
            {x.label()}
          </a>
        );
      })}
    </nav>
  );
}

function Overview({ s }: { s: AdminSummary }) {
  const errRate = s.mcp_calls_24h > 0 ? Math.round((s.mcp_errors_24h / s.mcp_calls_24h) * 1000) / 10 : 0;
  const apiErrRate = s.api_requests_24h > 0 ? Math.round((s.api_errors_24h / s.api_requests_24h) * 1000) / 10 : 0;
  return (
    <>
      <section className="admin-group" aria-label={t("کاربران و محتوا", "People and content")}>
        <h3 className="admin-group-title">{t("کاربران و محتوا", "People and content")}</h3>
        <div className="tiles tiles-4">
          <Tile label={t("کاربران", "Users")} value={s.users} sub={t(`${fmtNum(s.users_7d)} در ۷ روز اخیر`, `${fmtNum(s.users_7d)} in the last 7 days`)} />
          <Tile label={t("گفت‌وگوها", "Chats")} value={s.chats} sub={t(`${fmtNum(s.messages)} پیام`, `${fmtNum(s.messages)} messages`)} />
          <Tile label={t("مهمان‌های سایت", "Website guests")} value={s.guests ?? 0} sub={t(`${fmtNum(s.guest_messages ?? 0)} پیام، ${fmtNum(s.guests_at_limit ?? 0)} به سقف رسیدند`, `${fmtNum(s.guest_messages ?? 0)} messages, ${fmtNum(s.guests_at_limit ?? 0)} hit the limit`)} />
          <Tile label={t("فایل‌های بارگذاری‌شده", "Uploaded files")} value={s.uploads ?? 0} sub={t(`${fmtNum(s.uploads_images ?? 0)} تصویر، ${fmtSize(s.uploads_bytes ?? 0)}`, `${fmtNum(s.uploads_images ?? 0)} images, ${fmtSize(s.uploads_bytes ?? 0)}`)} />
        </div>
      </section>
      <section className="admin-group" aria-label={t("API و MCP", "API and MCP")}>
        <h3 className="admin-group-title">{t("API و MCP", "API and MCP")}</h3>
        <div className="tiles tiles-3">
          <Tile label={t("برنامه‌های متصل", "Connected apps")} value={s.apps} />
          <Tile label={t("فراخوانی‌های MCP", "MCP calls")} value={s.mcp_calls} sub={t(`${fmtNum(s.mcp_calls_24h)} در ۲۴ ساعت اخیر`, `${fmtNum(s.mcp_calls_24h)} in the last 24 hours`)} />
          <Tile label={t("خطاهای MCP در ۲۴ ساعت", "MCP errors in 24 hours")} value={s.mcp_errors_24h} sub={t(`${fmtNum(errRate)}٪ از فراخوانی‌ها`, `${fmtNum(errRate)}% of calls`)} tone={s.mcp_errors_24h > 0 ? "danger" : undefined} />
          <Tile label={t("درخواست‌های API", "API requests")} value={s.api_requests} />
          <Tile label={t("درخواست‌های API در ۲۴ ساعت", "API requests in 24 hours")} value={s.api_requests_24h} />
          <Tile label={t("خطاهای API در ۲۴ ساعت", "API errors in 24 hours")} value={s.api_errors_24h} sub={t(`${fmtNum(apiErrRate)}٪ از درخواست‌ها`, `${fmtNum(apiErrRate)}% of requests`)} tone={s.api_errors_24h > 0 ? "danger" : undefined} />
        </div>
      </section>
      {s.memory && (
        <section className="admin-group" aria-label={t("حافظه سرویس", "Service memory")}>
          <h3 className="admin-group-title">{t("حافظه سرویس", "Service memory")}</h3>
          <div className="tiles tiles-3">
            <Tile label={t("حافظه فعلی (مگابایت)", "Memory now (MB)")} value={s.memory.rss_mb} />
            <Tile label={t("راه‌اندازی دوباره در ۲۴ ساعت", "Restarts in 24 hours")} value={s.memory.restarts_24h} tone={s.memory.restarts_24h > 0 ? "danger" : undefined} />
            <Tile
              label={t("حافظه در آخرین راه‌اندازی دوباره (مگابایت)", "Memory at the last restart (MB)")}
              value={s.memory.recent.length > 0 ? s.memory.recent[s.memory.recent.length - 1].rss_mb : 0}
              sub={t(`${fmtNum(s.memory.restarts_logged)} راه‌اندازی دوباره ثبت شده`, `${fmtNum(s.memory.restarts_logged)} restarts logged`)}
            />
          </div>
        </section>
      )}
      {s.usage && s.usage.length > 0 && (
        <section className="admin-group" aria-label={t("مصرف", "Usage")}>
          <h3 className="admin-group-title">{t("مصرف", "Usage")}</h3>
          <UsageTiles usage={s.usage} />
          <UsagePanel usage={s.usage} />
        </section>
      )}
      <section className="admin-group" aria-label={t("روند و پرکاربردها", "Trends and top lists")}>
        <h3 className="admin-group-title">{t("روند و پرکاربردها", "Trends and top lists")}</h3>
        <DailyPanel daily={s.daily} />
        <div className="split three">
          <TopList title={t("ابزارهای پرکاربرد", "Top tools")} items={s.top_tools.map((x) => ({ name: x.tool, count: x.count }))} ltr />
          <TopList title={t("برنامه‌های پرکاربرد", "Top apps")} items={s.top_clients} />
          <TopList title={t("پروژه‌های پرکاربرد API", "Top API projects")} items={s.top_projects} />
        </div>
      </section>
    </>
  );
}

export function Admin({ notify, onNavigate }: { notify: (msg: string, ok?: boolean) => void; onNavigate: (path: string) => void }) {
  const [summary, setSummary] = useState<AdminSummary | null>(null);
  const [error, setError] = useState("");
  const [forbidden, setForbidden] = useState(false);
  const [picked, setPicked] = useState<Picked>(null);
  const { section: current, sub } = placeFromPath();
  const section = current.id;

  const load = useCallback(() => {
    setError("");
    api
      .adminSummary()
      .then(setSummary)
      .catch((e) => {
        if (e instanceof ApiError && e.status === 403) setForbidden(true);
        else setError(errText(e, t("بارگذاری آمار ناموفق بود.", "Could not load stats.")));
      });
  }, []);

  useEffect(() => {
    load();
  }, [load]);

  if (forbidden) return <NoAccess />;

  return (
    <div className="page admin-page">
      <header className="page-head">
        <h2>{t("مدیریت", "Admin")}</h2>
        <p className="muted">{sub ? sub.hint() : current.hint()}</p>
      </header>
      <TabBar active={section} onNavigate={onNavigate} />
      {sub && <SubBar section={section} active={sub.id} onNavigate={onNavigate} />}
      {picked && section !== "overview" && section !== "ai" && (
        <div className="picked-bar" role="status">
          {t("نمایش داده‌های", "Showing data for")} <bdi className="strong">{picked.name}</bdi>
          <button type="button" className="link" onClick={() => setPicked(null)}>
            {t("نمایش همه", "Show all")}
          </button>
        </div>
      )}
      <div id="admin-panel" className="admin-panel" role="tabpanel" aria-labelledby={`admin-tab-${section}`}>
        {section === "overview" && (
          <>
            {error && (
              <div className="form-error" role="alert">
                {error}{" "}
                <button type="button" className="link" onClick={load}>
                  {t("تلاش دوباره", "Try again")}
                </button>
              </div>
            )}
            {!summary && !error && (
              <div className="loading-chat" role="status">
                <span className="spinner" />
                <span className="sr-only">{t("در حال بارگذاری", "Loading")}</span>
              </div>
            )}
            {summary && <Overview s={summary} />}
          </>
        )}
        {section === "users" && sub?.id === "accounts" && <Users picked={picked} notify={notify} onNavigate={onNavigate} />}
        {section === "users" && sub?.id === "registrations" && <Registrations notify={notify} />}
        {section === "users" && sub?.id === "telegram" && <TelegramSessions picked={picked} onPick={setPicked} />}
        {section === "users" && sub?.id === "sessions" && <Sessions picked={picked} notify={notify} />}
        {section === "chats" && sub?.id === "latest" && (picked ? <Conversations picked={picked} /> : <LatestChats />)}
        {section === "chats" && sub?.id === "guests" && (
          picked ? (
            <section className="card panel">
              <p className="muted">{t("گفت‌وگوهای مهمان به حساب کاربری وصل نیستند. برای دیدنشان فیلتر کاربر را بردارید.", "Guest chats are not tied to accounts. Clear the user filter to see them.")}</p>
              <button type="button" className="button ghost" onClick={() => setPicked(null)}>
                {t("نمایش همه", "Show all")}
              </button>
            </section>
          ) : (
            <Guests />
          )
        )}
        {section === "chats" && sub?.id === "files" && <Uploads picked={picked} notify={notify} />}
        {section === "billing" && sub?.id === "plans" && <PlansAdmin notify={notify} />}
        {section === "billing" && sub?.id === "subscriptions" && <Subscriptions picked={picked} notify={notify} />}
        {section === "billing" && sub?.id === "payments" && <Payments picked={picked} />}
        {section === "billing" && sub?.id === "discounts" && <DiscountsAdmin notify={notify} />}
        {section === "billing" && sub?.id === "campaigns" && <Campaigns />}
        {section === "api" && sub?.id === "requests" && <RequestsFeed picked={picked} onPick={setPicked} />}
        {section === "api" && sub?.id === "keys" && <KeyPolicies picked={picked} notify={notify} />}
        {section === "api" && sub?.id === "apps" && <AppsTable picked={picked} notify={notify} />}
        {section === "events" && <Events picked={picked} onPick={setPicked} />}
        {section === "ai" && <AdminAssistant onNavigate={onNavigate} />}
      </div>
    </div>
  );
}
