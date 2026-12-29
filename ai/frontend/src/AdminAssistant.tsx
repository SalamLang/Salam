import { useEffect, useRef, useState, type FormEvent, type KeyboardEvent } from "react";
import { api, ApiError, type AssistantPart, type AssistantQuery, type AssistantSql } from "./api";
import { QueryCard } from "./AssistantResult";
import { fmtNum } from "./format";
import { IconClose, IconRefresh, IconSend, IconStop } from "./icons";
import { CopyButton, Markdown } from "./Markdown";
import { t } from "./i18n";

type Turn = { role: "user"; content: string } | { role: "assistant"; content: string; parts: AssistantPart[]; seconds: number };

const PINS_KEY = "salam-ai-admin-pins";
const ASKED_KEY = "salam-ai-admin-asked";
const MAX_PINS = 16;

const TOPICS = [
  {
    title: t("کاربران", "People"),
    questions: [
      t("چند کاربر داریم و روند ثبت‌نام در ۳۰ روز اخیر چطور بوده؟", "How many users do we have, and how did signups go over the last 30 days?"),
      t("کاربران فعال امروز، ۷ روز و ۳۰ روز اخیر چند نفرند؟", "How many active users today, in 7 days and in 30 days?"),
      t("پرمصرف‌ترین کاربران این ماه چه کسانی هستند؟", "Who are the heaviest users this month?"),
    ],
  },
  {
    title: t("مصرف", "Usage"),
    questions: [
      t("مصرف توکن روزانه در ۳۰ روز اخیر را نمودار کن", "Chart daily token usage over the last 30 days"),
      t("هزینه‌ی این هفته در برابر هفته‌ی قبل چقدر است؟", "What did this week cost compared with last week?"),
      t("نرخ خطا و زمان پاسخ درخواست‌ها در ۱۴ روز اخیر", "Error rate and response time over the last 14 days"),
    ],
  },
  {
    title: t("کانال‌ها و فروش", "Channels and sales"),
    questions: [
      t("کاربرها بیشتر از وب استفاده می‌کنند، تلگرام، ایجنت یا API؟", "Do people use the web, Telegram, the agent or the API most?"),
      t("پرداخت‌های موفق ماه به ماه چقدر بوده؟", "Successful payments month by month"),
      t("کدام پلن‌ها بیشترین مشترک فعال را دارند؟", "Which plans have the most active subscribers?"),
    ],
  },
];

function load<T>(key: string): T[] {
  try {
    const value = JSON.parse(localStorage.getItem(key) || "[]");
    return Array.isArray(value) ? value : [];
  } catch {
    return [];
  }
}

function save(key: string, value: unknown) {
  try {
    localStorage.setItem(key, JSON.stringify(value));
  } catch {}
}

function errText(e: unknown, fallback: string): string {
  return e instanceof ApiError ? e.message : fallback;
}

let kept: Turn[] = [];

type CardProps = { pins: AssistantSql[]; onPin: (q: AssistantQuery) => void; onRepin: (sql: string, next: AssistantQuery) => void; onNavigate: (path: string) => void };

function Dashboard({ pins, onPin, onRepin, onNavigate }: CardProps) {
  const [cards, setCards] = useState<AssistantQuery[]>([]);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");
  const [round, setRound] = useState(0);
  const latest = useRef(pins);
  latest.current = pins;
  const queries = pins.map((p) => p.sql).join("\n;\n");

  useEffect(() => {
    let alive = true;
    setBusy(true);
    setError("");
    api
      .adminAssistantRun(latest.current)
      .then((res) => alive && setCards(res.parts))
      .catch((e) => alive && setError(errText(e, t("به‌روزرسانی داشبورد ناموفق بود.", "Could not refresh the dashboard."))))
      .finally(() => alive && setBusy(false));
    return () => {
      alive = false;
    };
  }, [queries, round]);

  return (
    <section className="assist-dashboard" aria-label={t("داشبورد سنجاق‌شده", "Pinned dashboard")}>
      <div className="assist-section-head">
        <h3>{t("داشبورد من", "My dashboard")}</h3>
        <button type="button" className="button ghost small" disabled={busy} onClick={() => setRound(round + 1)}>
          <IconRefresh width={14} height={14} />
          {t("به‌روزرسانی", "Refresh")}
        </button>
      </div>
      {error && <p className="assist-error">{error}</p>}
      <div className="assist-grid">
        {cards
          .filter((c) => pins.some((p) => p.sql === c.sql))
          .map((c) => (
            <QueryCard
              key={c.sql}
              q={c}
              pinned
              onPin={() => onPin(c)}
              onNavigate={onNavigate}
              onChange={(next) => {
                setCards((all) => all.map((x) => (x.sql === c.sql ? next : x)));
                if (!next.error) onRepin(c.sql, next);
              }}
            />
          ))}
        {busy && cards.length === 0 && <div className="card assist-card wide assist-skeleton" />}
      </div>
    </section>
  );
}

function Thinking() {
  const [seconds, setSeconds] = useState(0);
  useEffect(() => {
    const timer = window.setInterval(() => setSeconds((s) => s + 1), 1000);
    return () => window.clearInterval(timer);
  }, []);
  return (
    <div className="assist-thinking" role="status">
      <span className="spinner" />
      <span>{seconds < 8 ? t("در حال نوشتن پرس‌وجو...", "Writing the queries...") : t("هنوز در حال کار است...", "Still working on it...")}</span>
      <span className="muted">{t(`${fmtNum(seconds)} ثانیه`, `${fmtNum(seconds)}s`)}</span>
      <div className="card assist-card assist-skeleton" />
    </div>
  );
}

export function AdminAssistant({ onNavigate }: { onNavigate: (path: string) => void }) {
  const [turns, setTurns] = useState<Turn[]>(kept);
  const [draft, setDraft] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");
  const [pins, setPins] = useState<AssistantSql[]>(() => load<AssistantSql>(PINS_KEY));
  const [asked, setAsked] = useState<string[]>(() => load<string>(ASKED_KEY));
  const last = useRef<HTMLParagraphElement>(null);
  const input = useRef<HTMLTextAreaElement>(null);
  const run = useRef(0);

  useEffect(() => {
    kept = turns;
  }, [turns]);

  useEffect(() => {
    if (turns.length) last.current?.scrollIntoView({ block: "start", behavior: "smooth" });
  }, [turns.length]);

  useEffect(() => () => void run.current++, []);

  useEffect(() => {
    const el = input.current;
    if (!el) return;
    el.style.height = "auto";
    el.style.height = `${Math.min(el.scrollHeight, 160)}px`;
  }, [draft]);

  const pinned = (sql: string) => pins.some((p) => p.sql === sql);

  const onPin = (q: AssistantQuery) => {
    setPins((all) => {
      const entry = { view: q.view, title: q.title, sql: q.sql };
      const at = all.findIndex((p) => p.sql === q.sql);
      const next = at < 0 ? [...all, entry].slice(-MAX_PINS) : all.filter((_, i) => i !== at);
      save(PINS_KEY, next);
      return next;
    });
  };

  const onRepin = (sql: string, q: AssistantQuery) => {
    setPins((all) => {
      if (!all.some((p) => p.sql === sql)) return all;
      const next = all.map((p) => (p.sql === sql ? { view: q.view, title: q.title, sql: q.sql } : p));
      save(PINS_KEY, next);
      return next;
    });
  };

  const ask = async (question: string, history: Turn[] = turns) => {
    const content = question.trim();
    if (!content || busy) return;
    const next: Turn[] = [...history, { role: "user", content }];
    const mine = ++run.current;
    const started = Date.now();
    setTurns(next);
    setDraft("");
    setError("");
    setBusy(true);
    setAsked((all) => {
      const list = [content, ...all.filter((x) => x !== content)].slice(0, 6);
      save(ASKED_KEY, list);
      return list;
    });
    try {
      const res = await api.adminAssistant(next.map((m) => ({ role: m.role, content: m.content.slice(0, 4000) })));
      if (mine !== run.current) return;
      setTurns([...next, { role: "assistant", content: res.content, parts: res.parts, seconds: Math.round((Date.now() - started) / 1000) }]);
    } catch (e) {
      if (mine !== run.current) return;
      setTurns(history);
      setDraft(content);
      setError(errText(e, t("پرسش ناموفق بود.", "The question failed.")));
    } finally {
      if (mine === run.current) setBusy(false);
    }
  };

  const stop = () => {
    run.current++;
    const question = turns[turns.length - 1];
    setTurns(turns.slice(0, -1));
    if (question?.role === "user") setDraft(question.content);
    setBusy(false);
  };

  const change = (turn: number, part: number, sql: string, next: AssistantQuery) => {
    if (!next.error) onRepin(sql, next);
    setTurns((all) => all.map((m, i) => (i === turn && m.role === "assistant" ? { ...m, parts: m.parts.map((p, j) => (j === part ? next : p)) } : m)));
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

  const chips = (list: string[]) =>
    list.map((x) => (
      <button key={x} type="button" className="assist-chip" dir="auto" disabled={busy} onClick={() => void ask(x)}>
        {x}
      </button>
    ));

  return (
    <div className="assist">
      {pins.length > 0 && <Dashboard pins={pins} onPin={onPin} onRepin={onRepin} onNavigate={onNavigate} />}
      {turns.length === 0 && (
        <section className="assist-intro">
          <h3>{t("از داده‌های سرویس بپرسید", "Ask about your service data")}</h3>
          <p className="muted">{t("پرسش و ساختار جدول‌ها برای مدل فرستاده می‌شود، نتیجه‌ها نه. هر نتیجه را می‌توانید سنجاق کنید تا در داشبورد بماند.", "Your question and the table layout go to the model, the results do not. Pin any result to keep it on your dashboard.")}</p>
          <div className="assist-topics">
            {TOPICS.map((topic) => (
              <div key={topic.title} className="card assist-topic">
                <h4>{topic.title}</h4>
                {chips(topic.questions)}
              </div>
            ))}
          </div>
          {asked.length > 0 && (
            <div className="assist-recent">
              <span className="muted">{t("پرسش‌های اخیر", "Recent questions")}</span>
              {chips(asked)}
              <button
                type="button"
                className="assist-tool"
                title={t("پاک کردن", "Clear")}
                aria-label={t("پاک کردن", "Clear")}
                onClick={() => {
                  setAsked([]);
                  save(ASKED_KEY, []);
                }}
              >
                <IconClose width={14} height={14} />
              </button>
            </div>
          )}
        </section>
      )}
      <div className="assist-thread" aria-live="polite">
        {turns.map((m, i) =>
          m.role === "user" ? (
            <p key={i} ref={i >= turns.length - 2 ? last : undefined} className="assist-question" dir="auto">
              {m.content}
            </p>
          ) : (
            <div key={i} className="assist-answer">
              <div className="assist-grid">
                {m.parts.map((p, j) =>
                  p.type === "query" ? (
                    <QueryCard key={j} q={p} pinned={pinned(p.sql)} onPin={() => onPin(p)} onChange={(next) => change(i, j, p.sql, next)} onNavigate={onNavigate} />
                  ) : p.type === "text" ? (
                    <div key={j} className="assist-text" dir="auto">
                      <Markdown text={p.text} />
                    </div>
                  ) : null,
                )}
              </div>
              <div className="assist-foot">
                <CopyButton text={m.content} />
                {i === turns.length - 1 && (
                  <button type="button" className="icon-button small" disabled={busy} onClick={() => void ask(turns[i - 1].content, turns.slice(0, i - 1))}>
                    <IconRefresh width={16} height={16} />
                    <span>{t("پرسیدن دوباره", "Ask again")}</span>
                  </button>
                )}
                <span className="muted small">{t(`${fmtNum(m.seconds)} ثانیه`, `${fmtNum(m.seconds)}s`)}</span>
              </div>
              {i === turns.length - 1 && <div className="assist-follow">{m.parts.map((p) => (p.type === "suggest" ? chips(p.items) : null))}</div>}
            </div>
          ),
        )}
        {busy && <Thinking />}
      </div>
      {error && (
        <p className="assist-error" role="alert">
          {error}
        </p>
      )}
      <form className="assist-form card" onSubmit={submit}>
        <textarea ref={input} dir="auto" rows={1} maxLength={4000} value={draft} placeholder={t("پرسش خود را بنویسید...", "Ask a question about users, usage, sales...")} aria-label={t("پرسش", "Question")} onChange={(e) => setDraft(e.target.value)} onKeyDown={onKey} />
        {turns.length > 0 && (
          <button type="button" className="button ghost small" disabled={busy} onClick={() => setTurns([])}>
            {t("گفت‌وگوی تازه", "New chat")}
          </button>
        )}
        {busy ? (
          <button type="button" className="button primary" aria-label={t("توقف", "Stop")} onClick={stop}>
            <IconStop width={18} height={18} />
          </button>
        ) : (
          <button type="submit" className="button primary" disabled={!draft.trim()} aria-label={t("فرستادن", "Send")}>
            <IconSend width={18} height={18} />
          </button>
        )}
      </form>
    </div>
  );
}
