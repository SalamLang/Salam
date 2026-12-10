import { useEffect, useRef, useState } from "react";
import { ToolCard, type CallView } from "./Agent";
import { uiText, type ActivityStep, type Message, type ThinkStep, type ToolStep } from "./api";
import type { AgentAnswer } from "./desktop";
import { ActivityPanel, seconds, useElapsed } from "./Activity";
import { MessageFiles } from "./Attach";
import { EffortBadge } from "./effort";
import { CopyButton, Markdown } from "./Markdown";
import { t } from "./i18n";
import { workLabel, type WorkInput, type WorkLabel } from "./workStatus";
import { useWorkLabel } from "./useWorkLabel";

const SLOW_AFTER_MS = 25000;
const VERY_SLOW_AFTER_MS = 90000;

function WaitPhase({ next, created }: { next: WorkLabel; created: number }) {
  const label = useWorkLabel(next);
  const elapsed = useElapsed(true, created);
  const note =
    elapsed > VERY_SLOW_AFTER_MS
      ? t(
          "این پرسش سنگین‌تر از معمول است یا سرویس شلوغ است. هنوز در حال کار است و لازم نیست دوباره بفرستید.",
          "This one is heavier than usual or the service is busy. It is still working, you do not need to send it again.",
        )
      : elapsed > SLOW_AFTER_MS
        ? t("پاسخ‌های طولانی چند لحظه زمان می‌برند. هنوز در حال کار است.", "Longer answers take a moment. It is still working.")
        : "";
  return (
    <div className="phase-wrap">
      <div className="phase" aria-live="polite">
        <span className="dots">
          <i />
          <i />
          <i />
        </span>
        <span className="phase-text">
          {label.text}
          {label.subject && (
            <>
              {": "}
              <bdi dir="auto">{label.subject}</bdi>
            </>
          )}
        </span>
        {elapsed > 3000 && <span className="activity-time">{seconds(elapsed)}</span>}
      </div>
      {note && <div className="phase-note">{note}</div>}
    </div>
  );
}

const FRAME_MS = 33;
const CATCH_UP_MS = 260;

function useSmoothText(target: string, animate: boolean): string {
  const [shown, setShown] = useState(animate ? "" : target);
  const shownRef = useRef(shown);

  useEffect(() => {
    if (!animate) {
      shownRef.current = target;
      setShown(target);
      return;
    }
    let raf = 0;
    let last = 0;
    const tick = (ts: number) => {
      const cur = shownRef.current;
      if (!target.startsWith(cur)) {
        shownRef.current = target;
        setShown(target);
        return;
      }
      const backlog = target.length - cur.length;
      if (backlog <= 0) return;
      if (last && ts - last < FRAME_MS) {
        raf = requestAnimationFrame(tick);
        return;
      }
      const dt = last ? ts - last : FRAME_MS;
      last = ts;
      const step = Math.max(2, Math.ceil(backlog * Math.min(1, dt / CATCH_UP_MS)));
      let end = Math.min(target.length, cur.length + step);
      const code = target.charCodeAt(end - 1);
      if (end < target.length && code >= 0xd800 && code <= 0xdbff) end++;
      const next = target.slice(0, end);
      shownRef.current = next;
      setShown(next);
      if (end < target.length) raf = requestAnimationFrame(tick);
    };
    raf = requestAnimationFrame(tick);
    return () => cancelAnimationFrame(raf);
  }, [target, animate]);

  return shown;
}

type Tools = {
  calls?: CallView[];
  cloud?: boolean;
  onDecide?: (id: string, a: AgentAnswer) => void;
  onStop?: (id: string) => void;
};

type BoxGroup = { kind: "boxes"; items: (ThinkStep | ToolStep)[] };
type TextGroup = { kind: "text"; text: string };
type CallItem = { kind: "call"; call: CallView };
type CallsGroup = { kind: "calls"; calls: CallView[] };
type TimelineItem = BoxGroup | TextGroup | CallItem | CallsGroup;

const DESKTOP_TOOLS = new Set([
  "shell",
  "read_file",
  "write_file",
  "edit_file",
  "list_dir",
  "glob",
  "grep",
  "docker",
  "wsl",
  "run_tests",
]);

function withCalls(m: Message, live: CallView[]): CallView[] {
  const all = new Map<string, CallView>();
  for (const c of m.calls ?? []) all.set(c.call_id, c as CallView);
  for (const c of live) {
    const old = all.get(c.call_id);
    all.set(c.call_id, {
      ...old,
      ...c,
      image: c.image || old?.image,
      image_data: c.image_data || old?.image_data,
      image_mime: c.image_mime || old?.image_mime,
    });
  }
  return [...all.values()];
}

// The message body is the turn's final text, so it belongs after every step
// and tool card. A finished turn often ends with an error body (the engine
// failed after the tools ran) and has no text step; before, that body was
// drawn above the cards, as if it had been added first. When the narration
// steps already say the same thing, only the tail that they do not cover is
// shown, so a final answer is never printed twice.
//
// While the turn streams, a body that is still growing is covered as soon as
// the narration contains it. Once it is final, it only counts as covered when
// it is the last thing the narration says: the same text that appeared before
// a tool card is drawn again under that card, where the turn ends. An error
// body is always drawn there, and a narration step that repeats it is dropped,
// so the error closes the message exactly once.
function tailText(steps: ActivityStep[], body: string, status: Message["status"]): string {
  const rest = body.trim();
  if (!rest) return "";
  if (status === "error") return rest;
  const whole = steps
    .filter((s) => s.kind === "text")
    .map((s) => s.text)
    .join("\n\n")
    .trim();
  if (!whole) return rest;
  if (status === "pending" ? whole.includes(rest) : whole.endsWith(rest)) return "";
  if (rest.startsWith(whole)) return rest.slice(whole.length).trim();
  return rest;
}

function timeline(steps: ActivityStep[], body: string, calls: CallView[], status: Message["status"]): TimelineItem[] {
  const items: TimelineItem[] = [];
  const used = new Set<string>();
  const closing = status === "error" ? body.trim() : "";
  let boxes: (ThinkStep | ToolStep)[] = [];
  const flush = () => {
    if (boxes.length > 0) {
      items.push({ kind: "boxes", items: boxes });
      boxes = [];
    }
  };
  for (const s of steps) {
    if (s.kind === "text") {
      // An error body is drawn once, at the end. When a narration step already
      // repeats it, that step would show the same sentence above the cards.
      if (closing && s.text.trim() === closing) continue;
      flush();
      items.push({ kind: "text", text: s.text });
      continue;
    }
    if (s.kind === "tool" && s.tool && DESKTOP_TOOLS.has(s.tool)) {
      const call = calls.find((c) => !used.has(c.call_id) && c.tool === s.tool);
      if (call) {
        used.add(call.call_id);
        flush();
        items.push({ kind: "call", call });
        continue;
      }
    }
    boxes.push(s);
  }
  flush();
  const rest = calls.filter((c) => !used.has(c.call_id));
  if (rest.length > 0) items.push({ kind: "calls", calls: rest });
  const tail = tailText(steps, body, status);
  if (tail) items.push({ kind: "text", text: tail });
  return items;
}

function TextGroupView({ text, live }: { text: string; live: boolean }) {
  const shown = useSmoothText(text, live);
  const typing = live && shown.length < text.length;
  const visible = typing ? shown.replace(/(?:^|\n)[ \t]*`{1,3}[^\n`]*$/, "") : shown;
  if (!visible) return null;
  return (
    <div className={typing ? "streaming msg-answer" : "msg-answer"}>
      <Markdown text={visible} partial={live} />
    </div>
  );
}

function currentWork(calls: CallView[], steps: ActivityStep[]): WorkInput {
  const live = [...calls].reverse().find((c) => c.state === "running" || c.state === "pending") || calls[calls.length - 1];
  if (live) return { tool: live.tool, kind: live.kind, summary: live.summary, detail: live.detail };
  for (let i = steps.length - 1; i >= 0; i--) {
    const s = steps[i];
    if (s.kind === "tool" && s.tool) return { tool: s.tool, detail: s.detail };
  }
  return {};
}

function AssistantMessage({ m, calls = [], cloud = false, onDecide = () => {}, onStop = () => {} }: { m: Message } & Tools) {
  const pending = m.status === "pending";
  const phase = m.phase || "thinking";
  const all = withCalls(m, calls);
  const waiting = all.some((c) => c.state === "pending" || c.state === "running");
  const steps = m.activity ?? [];
  const items = timeline(steps, uiText(m.body), all, m.status);
  const next = workLabel({ ...currentWork(all, steps), phase, cloud });
  const showPhase = pending && !waiting && m.body.length === 0 && (all.length > 0 || items.length === 0);
  return (
    <div className={`msg assistant ${m.status}`}>
      <img src="/logo.svg" alt="" className="msg-avatar" width={28} height={28} />
      <div className="msg-body">
        {items.map((g, i) => {
          const isLast = i === items.length - 1;
          if (g.kind === "text") return <TextGroupView key={i} text={g.text} live={pending && isLast} />;
          if (g.kind === "call")
            return (
              <div key={i} className="tool-list">
                <ToolCard c={g.call} onDecide={onDecide} onStop={onStop} />
              </div>
            );
          if (g.kind === "calls")
            return (
              <div key={i} className="tool-list">
                {g.calls.map((c) => (
                  <ToolCard key={c.call_id} c={c} onDecide={onDecide} onStop={onStop} />
                ))}
              </div>
            );
          return <ActivityPanel key={i} steps={g.items} pending={pending && isLast} ms={isLast ? m.ms : undefined} created={m.created} />;
        })}
        {showPhase && <WaitPhase next={next} created={m.created} />}
        {!pending && m.body && (
          <div className="msg-tools">
            <CopyButton text={uiText(m.body)} label={t("رونوشت پاسخ", "Copy answer")} />
          </div>
        )}
      </div>
    </div>
  );
}

export function MessageView({ m, name, loadFile, ...tools }: { m: Message; name: string; loadFile?: (id: number) => Promise<string> } & Tools) {
  if (m.role === "user") {
    return (
      <div className="msg user">
        <div className="msg-user-stack">
          {m.files && m.files.length > 0 && <MessageFiles files={m.files} load={loadFile ?? (() => Promise.reject(new Error("no loader")))} />}
          {m.body && (
            <div className="bubble" dir="auto">
              {m.body}
            </div>
          )}
          <EffortBadge effort={m.effort} />
        </div>
        <span className="sr-only">{name}</span>
      </div>
    );
  }
  return <AssistantMessage m={m} {...tools} />;
}
