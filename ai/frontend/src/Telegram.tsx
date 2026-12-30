import { useCallback, useEffect, useRef, useState, type FormEvent, type ReactNode } from "react";
import { api, ApiError, rememberOAuth, type Integration, type Integrations, type McpServer, type McpServers, type SignInMethods, type TelegramLinkInfo, type TelegramStatus, type User } from "./api";
import { AuthForm } from "./Auth";
import { Notice, Shell } from "./Connect";
import { AppsPanel } from "./Apps";
import { confirmDialog } from "./Confirm";
import { fmtDate, fmtNum, initial } from "./format";
import { IconFigma, IconGithub, IconGoogle, IconKey, IconPlug, IconTelegram, IconTerminal } from "./icons";
import type { Theme } from "./theme";
import { t } from "./i18n";
import { Select } from "./Select";
import { sharedLoader } from "./shared";
import { isDesktop, useReturnReset } from "./desktop";
import { GoogleButton } from "./GoogleButton";

export const integrationsLoader = sharedLoader(() => api.integrations());
const telegramLoader = sharedLoader(() => api.telegramStatus());

type Props = {
  user: User | null;
  onAuth: (u: User) => void;
  onSwitchAccount: () => void;
  theme: Theme;
  toggleTheme: () => void;
};

type State =
  | { kind: "loading" }
  | { kind: "missing" }
  | { kind: "expired" }
  | { kind: "ready"; info: TelegramLinkInfo }
  | { kind: "done"; info: TelegramLinkInfo }
  | { kind: "failed"; message: string };

function codeParam(): string {
  return new URLSearchParams(location.search).get("code") ?? "";
}

export function TelegramLink({ user, onAuth, onSwitchAccount, theme, toggleTheme }: Props) {
  const [state, setState] = useState<State>(() => (codeParam() ? { kind: "loading" } : { kind: "missing" }));
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");

  const load = useCallback(async () => {
    const code = codeParam();
    if (!code) return;
    setState({ kind: "loading" });
    try {
      setState({ kind: "ready", info: await api.telegramInfo(code) });
    } catch (e) {
      if (e instanceof ApiError && e.status === 404) setState({ kind: "expired" });
      else setState({ kind: "failed", message: e instanceof ApiError ? e.message : t("خطایی پیش آمد.", "Something went wrong.") });
    }
  }, []);

  useEffect(() => {
    load();
  }, [load]);

  const confirm = async (info: TelegramLinkInfo) => {
    setError("");
    setBusy(true);
    try {
      await api.telegramLink(codeParam());
      history.replaceState(null, "", "/telegram");
      setState({ kind: "done", info });
    } catch (e) {
      if (e instanceof ApiError && e.status === 401) return;
      if (e instanceof ApiError && e.status === 404) setState({ kind: "expired" });
      else setError(e instanceof ApiError ? e.message : t("خطایی پیش آمد. دوباره تلاش کنید.", "Something went wrong. Try again."));
    } finally {
      setBusy(false);
    }
  };

  const shell = (children: React.ReactNode) => (
    <Shell theme={theme} toggleTheme={toggleTheme}>
      {children}
    </Shell>
  );

  switch (state.kind) {
    case "loading":
      return shell(
        <div className="loading-chat" role="status">
          <span className="spinner" />
          <span className="sr-only">{t("در حال بارگذاری", "Loading")}</span>
        </div>,
      );
    case "missing":
      return shell(
        <Notice tone="danger" title={t("پیوند اتصال پیدا نشد", "Link not found")}>
          <p className="muted">{t("این نشانی کامل نیست. در ربات تلگرام دستور /login را بفرستید و از دکمه‌ی آن وارد شوید.", "This link is incomplete. Send /login to the Telegram bot and use its button.")}</p>
          <a className="button ghost wide" href="/">
            {t("رفتن به دستیار سلام", "Go to Salam AI")}
          </a>
        </Notice>,
      );
    case "expired":
      return shell(
        <Notice tone="danger" title={t("این پیوند منقضی شده است", "This link has expired")}>
          <p className="muted">{t("پیوندهای ورود فقط ۱۵ دقیقه معتبرند و یک بار مصرف می‌شوند. در ربات تلگرام دوباره /login را بفرستید.", "Sign in links are valid for 15 minutes and work once. Send /login to the Telegram bot again.")}</p>
        </Notice>,
      );
    case "failed":
      return shell(
        <Notice tone="danger" title={t("پیوند بارگذاری نشد", "Could not load the link")}>
          <p className="muted">{state.message}</p>
          <button type="button" className="button primary wide" onClick={load}>
            {t("تلاش دوباره", "Try again")}
          </button>
        </Notice>,
      );
    case "done":
      return shell(
        <Notice title={t("تلگرام وصل شد", "Telegram connected")}>
          <p className="muted">
            {t("تلگرام ", "Telegram ")}
            <bdi className="strong">{state.info.name}</bdi>
            {t(" به حساب شما وصل شد. از این به بعد گفت‌وگوهایتان در تاریخچه‌ی حساب ذخیره می‌شود.", " is now connected to your account. Your chats are saved in your account history from now on.")}
          </p>
          <a className="button primary wide" href={`https://t.me/${state.info.bot}`}>
            {t("بازگشت به تلگرام", "Back to Telegram")}
          </a>
          <a className="button ghost wide" href="/">
            {t("رفتن به دستیار سلام", "Go to Salam AI")}
          </a>
        </Notice>,
      );
  }

  const info = state.info;
  const who = (
    <>
      <bdi className="strong">{info.name}</bdi>
      {info.username && <span dir="ltr"> @{info.username}</span>}
    </>
  );

  if (!user) {
    return shell(
      <>
        <div className="connect-context">
          <span className="client-avatar small" aria-hidden="true">
            <IconTelegram width={18} height={18} />
          </span>
          <p>
            {t("تلگرام ", "Telegram ")}
            {who}
            {t(" می‌خواهد به حساب سلام شما وصل شود. برای ادامه وارد شوید یا ثبت‌نام کنید.", " wants to connect to your Salam account. Sign in or sign up to continue.")}
          </p>
        </div>
        <AuthForm compact onAuth={onAuth} intro={t("با حساب سلام وارد شوید یا یک حساب تازه بسازید.", "Sign in with your Salam account or create a new one.")} />
      </>,
    );
  }

  return shell(
    <section className="auth-card connect-card" aria-labelledby="tg-title">
      <h2 id="tg-title">{t("اتصال تلگرام به حساب سلام", "Connect Telegram to your Salam account")}</h2>
      <p className="muted">
        {t("این تلگرام به حساب شما وصل می‌شود: ", "This Telegram will be connected to your account: ")}
        {who}
      </p>
      <div className="warning" role="note">
        <p>{t("فقط اگر همین الان خودتان در ربات تلگرام /login را فرستاده‌اید ادامه دهید. هر کسی با این تلگرام می‌تواند گفت‌وگوهای حساب شما را ببیند و با آن‌ها ادامه دهد.", "Only continue if you just sent /login to the Telegram bot yourself. Whoever uses this Telegram can see your account's chats and continue them.")}</p>
      </div>
      <div className="account-box">
        <div className="who">
          <strong dir="auto">{user.name}</strong>
          <span dir="ltr">{user.email}</span>
        </div>
        <button type="button" className="link small-link" onClick={onSwitchAccount}>
          {t("شما نیستید؟ تغییر حساب", "Not you? Switch account")}
        </button>
      </div>
      {error && (
        <div className="form-error" role="alert">
          {error}
        </div>
      )}
      <div className="connect-actions">
        <a className="button ghost" href="/">
          {t("لغو", "Cancel")}
        </a>
        <button type="button" className="button primary" disabled={busy} onClick={() => confirm(info)}>
          {busy ? <span className="spinner" /> : t("وصل کن", "Connect")}
        </button>
      </div>
    </section>,
  );
}

const PROVIDERS = {
  github: {
    name: "GitHub",
    icon: <IconGithub width={22} height={22} />,
    about: t("مخازن عمومی و خصوصی را بخواند، کلون کند، شاخه و درخواست ادغام بسازد و push کند.", "Read and clone public and private repositories, create branches and pull requests, and push."),
    help: "https://github.com/settings/tokens/new?scopes=repo,workflow,admin:org,admin:repo_hook,admin:public_key,gist,notifications,user,project,write:discussion,read:packages,write:packages,codespace&description=Salam%20AI",
    helpText: t("ساخت توکن شخصی (دسترسی‌ها از قبل انتخاب شده)", "Create a personal access token (permissions preselected)"),
    placeholder: "ghp_... / github_pat_...",
    paste: true,
    access: t("دسترسی خواسته‌شده: مخزن‌ها (عمومی و خصوصی)، سازمان‌ها (مدیریت کامل، از جمله تیم‌ها و عضویت‌ها)، workflowها، gist، اعلان‌ها، پروژه‌ها و بسته‌ها. حذف مخزن هرگز.", "Access asked for: repositories (public and private), organizations (full management, including teams and memberships), workflows, gists, notifications, projects and packages. Never repository deletion."),
  },
  figma: {
    name: "Figma",
    icon: <IconFigma width={22} height={22} />,
    about: t("فایل‌ها و گره‌های طراحی را بخواند، تصویرها را صادر کند و کامنت بگذارد تا از طراحی کد بسازد.", "Read design files and nodes, export images and leave comments so it can build code from a design."),
    help: "https://www.figma.com/settings",
    helpText: t("ساخت توکن شخصی (Settings، Security)", "Create a personal access token (Settings, Security)"),
    placeholder: "figd_...",
    paste: true,
    access: t("دسترسی پیش‌فرض OAuth: خواندن فایل‌ها، نسخه‌ها، کتابخانه‌ها و پوشه‌ها، کامنت‌ها و منابع توسعه‌دهنده (خواندن و نوشتن) و وب‌هوک‌ها.", "Default OAuth access: files, versions, libraries and folders (read), comments and dev resources (read and write) and webhooks."),
  },
  "figma-mcp": {
    name: "Figma MCP",
    icon: <IconFigma width={22} height={22} />,
    about: t("سرور MCP خود Figma: زمینه‌ی طراحی (get_design_context)، اسکرین‌شات و ساختار گره‌ها را مستقیم به دستیار می‌دهد و در صورت لزوم طراحی را هم تغییر می‌دهد. جدا از اتصال بالای Figma است و فقط وقتی وصلش کنید کار می‌کند.", "Figma's own MCP server: gives the assistant design context (get_design_context), screenshots and node structure straight from Figma, and can change designs when you ask. It is separate from the Figma connection above and only works once you connect it."),
    help: "https://developers.figma.com/docs/figma-mcp-server/",
    helpText: t("درباره‌ی سرور MCP فیگما", "About the Figma MCP server"),
    placeholder: "",
    paste: false,
    access: t("دسترسی خواسته‌شده: mcp:connect، یعنی همان ابزارهای MCP فیگما با دسترسی حساب شما. هر وقت خواستید جدایش کنید.", "Access asked for: mcp:connect, which is Figma's MCP tools with your account's access. Disconnect any time."),
  },
} as const;

function ConnCard({ id, icon, title, on, label, highlight, pending, onRetry, children }: { id: string; icon: ReactNode; title: string; on: boolean; label: string; highlight?: boolean; pending?: "loading" | "error"; onRetry?: () => void; children?: ReactNode }) {
  const ref = useRef<HTMLElement>(null);
  useEffect(() => {
    if (highlight) ref.current?.scrollIntoView({ block: "center" });
  }, [highlight]);
  return (
    <section ref={ref} id={id} className={`conn-card ${highlight ? "highlight" : ""}`}>
      <header className="conn-head">
        <span className={`conn-icon ${on ? "on" : ""}`} aria-hidden="true">
          {icon}
        </span>
        <h3>{title}</h3>
        {pending === "loading" ? <span className="conn-skel-badge" aria-hidden="true" /> : pending === "error" ? null : <span className={`badge ${on ? "ok" : ""}`}>{label}</span>}
      </header>
      {pending === "loading" ? (
        <div className="conn-body conn-skel" role="status">
          <span className="sr-only">{t("در حال بارگذاری", "Loading")}</span>
          <i className="w90" />
          <i className="w75" />
          <i className="w60" />
          <i className="btn" />
        </div>
      ) : pending === "error" ? (
        <div className="conn-body conn-skel-error">
          <p className="muted small">{t("بارگذاری وضعیت ناموفق بود.", "Could not load the status.")}</p>
          <button type="button" className="button ghost small" onClick={onRetry}>
            {t("تلاش دوباره", "Try again")}
          </button>
        </div>
      ) : (
        <div className="conn-body">{children}</div>
      )}
    </section>
  );
}

function Account({ name, handle, note, since, busy, onRemove }: { name: string; handle?: string; note?: string; since?: number; busy: boolean; onRemove: () => void }) {
  return (
    <li className="conn-account">
      <span className="conn-avatar" aria-hidden="true">
        {initial(name || handle || "?")}
      </span>
      <div className="conn-account-main">
        <strong>
          <bdi>{name || handle}</bdi>
        </strong>
        <span className="conn-account-sub">
          {handle && (
            <span dir="ltr" className="conn-handle">
              {handle}
            </span>
          )}
          {note && <span>{note}</span>}
          {since ? <span>{t(`متصل از ${fmtDate(since)}`, `Connected since ${fmtDate(since)}`)}</span> : null}
        </span>
      </div>
      <button type="button" className="button danger small" disabled={busy} onClick={onRemove}>
        {busy ? <span className="spinner" /> : t("جدا کردن", "Disconnect")}
      </button>
    </li>
  );
}

function IntegrationCard({ item, storage, highlight, notify, onChange }: { item: Integration; storage: boolean; highlight: boolean; notify: (msg: string, ok?: boolean) => void; onChange: () => void }) {
  const info = PROVIDERS[item.provider];
  const [token, setToken] = useState("");
  const [busy, setBusy] = useState("");
  const [replacing, setReplacing] = useState(false);

  const save = async (e: FormEvent) => {
    e.preventDefault();
    setBusy("save");
    try {
      const r = await api.saveIntegration(item.provider, token.trim());
      setToken("");
      setReplacing(false);
      notify(t(`${info.name} وصل شد: ${r.login}`, `${info.name} connected: ${r.login}`), true);
      onChange();
    } catch (err) {
      notify(err instanceof ApiError ? err.message : t("وصل کردن ناموفق بود.", "Could not connect."));
    } finally {
      setBusy("");
    }
  };

  const resetOauth = useCallback(() => setBusy((b) => (b === "oauth" ? "" : b)), []);
  useReturnReset(busy === "oauth", resetOauth);

  const oauth = async () => {
    setBusy("oauth");
    try {
      const r = await api.integrationOauth(item.provider);
      rememberOAuth({ provider: item.provider, state: r.state, purpose: "connect", next: "" });
      location.assign(r.url);
    } catch (err) {
      notify(err instanceof ApiError ? err.message : t("وصل کردن ناموفق بود.", "Could not connect."));
      setBusy("");
    }
  };

  const setMcp = async (level: "off" | "read" | "write") => {
    setBusy("mcp");
    try {
      await api.setMcp(item.provider, level);
      onChange();
    } catch (err) {
      notify(err instanceof ApiError ? err.message : t("ذخیره‌ی تنظیم ناموفق بود.", "Could not save the setting."));
    } finally {
      setBusy("");
    }
  };

  const remove = async () => {
    const ok = await confirmDialog({
      title: t(`جدا کردن ${info.name}`, `Disconnect ${info.name}`),
      subject: item.login,
      message: t("دستیار دیگر به این حساب دسترسی ندارد. توکن از سرور سلام پاک می‌شود.", "The assistant will no longer have access to this account. The token is deleted from the Salam server."),
      confirmLabel: t("جدا کردن", "Disconnect"),
      icon: "alert",
    });
    if (!ok) return;
    setBusy("remove");
    try {
      await api.removeIntegration(item.provider);
      notify(t(`${info.name} جدا شد.`, `${info.name} disconnected.`), true);
      onChange();
    } catch (err) {
      notify(err instanceof ApiError ? err.message : t("جدا کردن ناموفق بود.", "Could not disconnect."));
    } finally {
      setBusy("");
    }
  };

  const connectForm = (
    <>
      {item.oauth && (
        <button type="button" className="button primary conn-wide" disabled={busy !== ""} onClick={oauth}>
          {busy === "oauth" ? <span className="spinner" /> : info.paste ? t(`اتصال با ${info.name}`, `Connect with ${info.name}`) : t(`اتصال ${info.name}`, `Connect ${info.name}`)}
        </button>
      )}
      {item.oauth && <p className="conn-note">{info.access}</p>}
      {info.paste && (
        <form className="conn-form" onSubmit={save}>
          <label className="field">
            <span>{item.oauth ? t("یا با توکن شخصی", "Or with a personal access token") : t("توکن شخصی", "Personal access token")}</span>
            <input type="password" value={token} onChange={(e) => setToken(e.target.value)} dir="ltr" placeholder={info.placeholder} autoComplete="off" spellCheck={false} />
          </label>
          <button type="submit" className="button primary" disabled={busy !== "" || token.trim().length < 20}>
            {busy === "save" ? <span className="spinner" /> : <IconKey width={18} height={18} />}
            {t("وصل کن", "Connect")}
          </button>
        </form>
      )}
      <a className="conn-help" href={info.help} target="_blank" rel="noreferrer">
        {info.helpText}
      </a>
    </>
  );

  return (
    <ConnCard id={`connect-${item.provider}`} icon={info.icon} title={info.name} on={item.connected} label={item.connected ? t("وصل است", "Connected") : t("وصل نیست", "Not connected")} highlight={highlight}>
      <p className="conn-about">{info.about}</p>
      {item.connected && item.expired && (
        <p className="policy-warn">{t(`${info.name} این اتصال را رد می‌کند، یعنی توکن لغو یا منقضی شده است. دوباره وصلش کنید تا دستیار به حساب شما دسترسی داشته باشد.`, `${info.name} rejects this connection: the token was revoked or has expired. Connect it again so the assistant can use your account.`)}</p>
      )}
      {item.connected && (
        <ul className="conn-accounts">
          <Account name={item.login} note={item.scope && item.scope !== "token" ? item.scope : undefined} since={item.created} busy={busy === "remove"} onRemove={remove} />
        </ul>
      )}
      {item.connected && !item.expired && item.mcp_available && (
        <div className="field conn-mcp">
          <span>{t("استفاده از سرور MCP گیت‌هاب", "Let the assistant use the GitHub MCP server")}</span>
          <Select<"off" | "read" | "write">
            value={(item.mcp || "off") as "off" | "read" | "write"}
            disabled={busy !== ""}
            ariaLabel={t("استفاده از سرور MCP گیت‌هاب", "Let the assistant use the GitHub MCP server")}
            onChange={setMcp}
            options={[
              { value: "off", label: t("خاموش", "Off") },
              { value: "read", label: t("فقط خواندن", "Read only"), hint: t("مخزن‌ها، ایشوها، پول‌ریکوئست‌ها، جست‌وجوی کد", "Repositories, issues, pull requests, code search") },
              { value: "write", label: t("خواندن و نوشتن", "Read and write"), hint: t("با تأیید شما: ایشو، نظر، پول‌ریکوئست، شاخه", "With your yes: issues, comments, pull requests, branches") },
            ]}
          />
          <small className="muted">{t("ادغام و حذف هرگز به دستیار داده نمی‌شود. با توکن شخصی (ghp_ یا github_pat_) بهتر کار می‌کند.", "Merging and deleting are never offered. Works best with a personal access token (ghp_ or github_pat_).")}</small>
        </div>
      )}
      {item.connected && !replacing && storage && (
        <button type="button" className="link small-link conn-link" onClick={() => setReplacing(true)}>
          {info.paste ? t("استفاده از حساب یا توکن دیگر", "Use a different account or token") : t("وصل کردن دوباره", "Connect again")}
        </button>
      )}
      {(!item.connected || replacing) && (storage ? connectForm : <p className="muted small">{t("ذخیره‌ی امن توکن‌ها روی این سرور فعال نیست.", "Secure token storage is not available on this server.")}</p>)}
    </ConnCard>
  );
}

function McpCard({ notify }: { notify: (msg: string, ok?: boolean) => void }) {
  const [data, setData] = useState<McpServers | null>(null);
  const [failed, setFailed] = useState(false);
  const [name, setName] = useState("");
  const [url, setUrl] = useState("");
  const [token, setToken] = useState("");
  const [busy, setBusy] = useState("");
  const [error, setError] = useState("");
  const [editing, setEditing] = useState<number | null>(null);

  const clear = () => {
    setEditing(null);
    setName("");
    setUrl("");
    setToken("");
    setError("");
  };

  const edit = (server: McpServer) => {
    setEditing(server.id);
    setName(server.name);
    setUrl(server.url);
    setToken("");
    setError("");
  };

  const load = useCallback(async () => {
    try {
      setData(await api.mcpServers());
      setFailed(false);
    } catch {
      setFailed(true);
    }
  }, []);

  useEffect(() => {
    load();
  }, [load]);

  const submit = async (e: FormEvent) => {
    e.preventDefault();
    setBusy("save");
    setError("");
    try {
      const r = editing === null ? await api.addMcpServer(name.trim(), url.trim(), token.trim()) : await api.updateMcpServer(editing, { name: name.trim(), url: url.trim(), token: token.trim() });
      clear();
      notify(t(`${r.name} ذخیره شد. ابزارها: ${fmtNum(r.tools)}`, `${r.name} saved. Tools: ${fmtNum(r.tools)}`), true);
      await load();
    } catch (err) {
      setError(err instanceof ApiError ? err.message : t("وصل کردن ناموفق بود.", "Could not connect."));
    } finally {
      setBusy("");
    }
  };

  const toggle = async (server: McpServer) => {
    setBusy(String(server.id));
    try {
      await api.updateMcpServer(server.id, { enabled: !server.enabled });
      await load();
    } catch (err) {
      notify(err instanceof ApiError ? err.message : t("ذخیره‌ی تنظیم ناموفق بود.", "Could not save the setting."));
    } finally {
      setBusy("");
    }
  };

  const remove = async (id: number, server: string) => {
    const ok = await confirmDialog({
      title: t("حذف سرور MCP", "Remove MCP server"),
      subject: server,
      message: t("دستیار دیگر از ابزارهای این سرور استفاده نمی‌کند. توکن از سرور سلام پاک می‌شود.", "The assistant will no longer use this server's tools. The token is deleted from the Salam server."),
      confirmLabel: t("حذف", "Remove"),
      icon: "alert",
    });
    if (!ok) return;
    setBusy(String(id));
    try {
      await api.removeMcpServer(id);
      if (editing === id) clear();
      await load();
    } catch (err) {
      notify(err instanceof ApiError ? err.message : t("جدا کردن ناموفق بود.", "Could not disconnect."));
    } finally {
      setBusy("");
    }
  };

  const servers = data?.servers ?? [];

  return (
    <ConnCard id="connect-mcp" icon={<IconPlug width={22} height={22} />} title={t("سرور MCP سفارشی", "Custom MCP server")} on={servers.length > 0} label={servers.length > 0 ? t(`${fmtNum(servers.length)} سرور وصل است`, `${fmtNum(servers.length)} connected`) : t("وصل نیست", "Not connected")} pending={data ? undefined : failed ? "error" : "loading"} onRetry={load}>
      <p className="conn-about">
        {t(
          "سرور MCP خودتان را با نشانی و توکن شخصی وصل کنید تا دستیار در Salam Agent و گفت‌وگوهای ابری از ابزارهایش استفاده کند. ابزارهایی که فقط خواندنی نیستند پیش از اجرا از شما تأیید می‌گیرند.",
          "Connect your own MCP server with its address and a personal token, and the assistant can use its tools in Salam Agent and in cloud chats. Tools that are not read only ask for your yes first.",
        )}
      </p>
      {servers.length > 0 && (
        <ul className="conn-accounts">
          {servers.map((s) => (
            <li key={s.id} className="conn-account">
              <span className="conn-avatar" aria-hidden="true">
                {initial(s.name)}
              </span>
              <div className="conn-account-main">
                <strong>
                  <bdi>{s.name}</bdi>
                </strong>
                <span className="conn-account-sub">
                  <span dir="ltr" className="conn-handle">
                    {s.url}
                  </span>
                  <span>{t(`ابزارها: ${fmtNum(s.tools)}`, `Tools: ${fmtNum(s.tools)}`)}</span>
                  {!s.enabled && <span>{t("خاموش", "Off")}</span>}
                </span>
              </div>
              <button type="button" className="button ghost small" disabled={busy !== ""} onClick={() => edit(s)}>
                {t("ویرایش", "Edit")}
              </button>
              <button type="button" className="button ghost small" disabled={busy !== ""} onClick={() => toggle(s)}>
                {s.enabled ? t("خاموش کن", "Turn off") : t("روشن کن", "Turn on")}
              </button>
              <button type="button" className="button danger small" disabled={busy !== ""} onClick={() => remove(s.id, s.name)}>
                {busy === String(s.id) ? <span className="spinner" /> : t("حذف", "Remove")}
              </button>
            </li>
          ))}
        </ul>
      )}
      {data && (editing !== null || servers.length < data.limit) && (
        <form onSubmit={submit}>
          <label className="field">
            <span>{t("نام", "Name")}</span>
            <input value={name} onChange={(e) => setName(e.target.value)} dir="auto" maxLength={40} autoComplete="off" />
          </label>
          <label className="field">
            <span>{t("نشانی سرور", "Server address")}</span>
            <input type="url" value={url} onChange={(e) => setUrl(e.target.value)} dir="ltr" placeholder="https://example.com/mcp" autoComplete="off" spellCheck={false} />
          </label>
          <label className="field">
            <span>{t("توکن شخصی (اختیاری)", "Personal token (optional)")}</span>
            <input type="password" value={token} onChange={(e) => setToken(e.target.value)} dir="ltr" placeholder={editing === null ? "" : t("خالی یعنی همان توکن قبلی", "Empty keeps the current token")} autoComplete="off" spellCheck={false} />
          </label>
          {error && (
            <div className="form-error" role="alert">
              {error}
            </div>
          )}
          <button type="submit" className="button primary conn-wide" disabled={busy !== "" || !name.trim() || !url.trim()}>
            {busy === "save" ? <span className="spinner" /> : editing === null ? t("وصل کن", "Connect") : t("ذخیره‌ی تغییرات", "Save changes")}
          </button>
          {editing !== null && (
            <button type="button" className="button ghost conn-wide" onClick={clear}>
              {t("انصراف", "Cancel")}
            </button>
          )}
        </form>
      )}
    </ConnCard>
  );
}

function SignInCard({ notify }: { notify: (msg: string, ok?: boolean) => void }) {
  const [methods, setMethods] = useState<SignInMethods | null>(null);
  const [failed, setFailed] = useState(false);
  const [password, setPassword] = useState("");
  const [busy, setBusy] = useState(false);

  const load = useCallback(async () => {
    try {
      setMethods(await api.signInMethods());
      setFailed(false);
    } catch {
      setFailed(true);
    }
  }, []);

  useEffect(() => {
    load();
    const p = new URLSearchParams(location.search);
    const result = p.get("linked");
    if (result) {
      const text: Record<string, string> = {
        ok: t("حساب Google وصل شد.", "Google account linked."),
        taken: t("این حساب Google به حساب سلام دیگری وصل است.", "This Google account is linked to another Salam account."),
        already: t("یک حساب Google دیگر از قبل وصل است.", "A different Google account is already linked."),
      };
      notify(text[result] ?? t("وصل کردن Google انجام نشد. دوباره تلاش کنید.", "Google could not be linked. Try again."), result === "ok");
      history.replaceState(null, "", "/connections");
    }
  }, [load, notify]);

  const google = methods?.identities.find((i) => i.provider === "google");
  if (methods && !methods.google && !google) return null;

  const link = async (e: FormEvent) => {
    e.preventDefault();
    setBusy(true);
    try {
      const r = await api.linkGoogle(password);
      rememberOAuth({ provider: "google", state: r.state, purpose: "link", next: "" });
      location.assign(r.url);
    } catch (err) {
      setBusy(false);
      notify(err instanceof ApiError ? err.message : t("وصل کردن ناموفق بود.", "Could not link."));
    }
  };

  const unlink = async () => {
    const ok = await confirmDialog({
      title: t("جدا کردن Google", "Unlink Google"),
      subject: google?.email ?? "",
      message: t("دیگر نمی‌توانید با این حساب Google وارد شوید.", "You will no longer be able to sign in with this Google account."),
      confirmLabel: t("جدا کردن", "Unlink"),
      icon: "alert",
    });
    if (!ok) return;
    setBusy(true);
    try {
      await api.unlinkGoogle();
      notify(t("حساب Google جدا شد.", "Google account unlinked."), true);
      await load();
    } catch (err) {
      notify(err instanceof ApiError ? err.message : t("جدا کردن ناموفق بود.", "Could not disconnect."));
    } finally {
      setBusy(false);
    }
  };

  return (
    <ConnCard id="sign-in-methods" icon={<IconGoogle width={22} height={22} />} title={t("ورود با Google", "Sign in with Google")} on={Boolean(google)} label={google ? t("وصل است", "Connected") : t("وصل نیست", "Not connected")} pending={methods ? undefined : failed ? "error" : "loading"} onRetry={load}>
      {google ? (
        <>
          <p className="conn-about" dir="ltr">{google.email}</p>
          <div className="conn-actions">
            <button type="button" className="button ghost" disabled={busy} onClick={unlink}>
              {t("جدا کردن", "Unlink")}
            </button>
          </div>
        </>
      ) : (
        <>
          <p className="conn-about">{t("حساب Google خود را وصل کنید تا با یک کلیک وارد شوید.", "Link your Google account to sign in with one click.")}</p>
          {isDesktop ? (
            <p className="muted small">{t("برای وصل کردن، این صفحه را در مرورگر باز کنید.", "To link it, open this page in your browser.")}</p>
          ) : (
            <form className="integration-form" onSubmit={link}>
              {methods?.password && (
                <label className="field">
                  <span>{t("گذرواژه‌ی فعلی", "Current password")}</span>
                  <input type="password" dir="ltr" autoComplete="current-password" value={password} onChange={(e) => setPassword(e.target.value)} />
                </label>
              )}
              <GoogleButton busy={busy} disabled={busy || Boolean(methods?.password && !password)} submit />
            </form>
          )}
        </>
      )}
    </ConnCard>
  );
}

export function Connections({ notify }: { notify: (msg: string, ok?: boolean) => void }) {
  const [integrations, setIntegrations] = useState<Integrations | null>(() => integrationsLoader.peek());
  const [status, setStatus] = useState<TelegramStatus | null>(() => telegramLoader.peek());
  const [error, setError] = useState("");
  const [integError, setIntegError] = useState(false);
  const [busy, setBusy] = useState("");
  const [waiting, setWaiting] = useState<{ have: number; until: number } | null>(null);
  const focus = new URLSearchParams(location.search).get("connect") ?? "";

  const loadIntegrations = useCallback(async () => {
    try {
      setIntegrations(await integrationsLoader.load());
      setIntegError(false);
    } catch {
      if (!integrationsLoader.peek()) setIntegError(true);
    }
  }, []);

  const load = useCallback(async () => {
    try {
      const r = await telegramLoader.load();
      setStatus(r);
      setError("");
      return r;
    } catch (e) {
      if (!telegramLoader.peek()) setError(e instanceof ApiError ? e.message : t("بارگذاری ناموفق بود.", "Could not load."));
      return null;
    }
  }, []);

  useEffect(() => {
    loadIntegrations();
    load();
    const p = new URLSearchParams(location.search);
    if (p.get("connected")) {
      notify(p.get("result") === "ok" ? t("اتصال انجام شد.", "Connected.") : t("اتصال انجام نشد. دوباره تلاش کنید.", "The connection did not complete. Try again.") + (p.get("reason") ? ` (${p.get("reason")})` : ""), p.get("result") === "ok");
      history.replaceState(null, "", "/connections");
    }
    const refresh = () => {
      load();
      loadIntegrations();
    };
    window.addEventListener("focus", refresh);
    document.addEventListener("visibilitychange", refresh);
    return () => {
      window.removeEventListener("focus", refresh);
      document.removeEventListener("visibilitychange", refresh);
    };
  }, [load, loadIntegrations, notify]);

  useEffect(() => {
    if (!waiting) return;
    const timer = window.setInterval(async () => {
      const r = await load();
      if ((r && r.links.length > waiting.have) || Date.now() > waiting.until) {
        setWaiting(null);
      }
    }, 3000);
    return () => window.clearInterval(timer);
  }, [waiting, load]);

  const connect = async () => {
    setBusy("connect");
    try {
      const r = await api.telegramCode();
      window.open(r.url, "_blank", "noopener");
      setWaiting({ have: status?.links.length ?? 0, until: Date.now() + 180000 });
    } catch (e) {
      notify(e instanceof ApiError ? e.message : t("ساخت پیوند ناموفق بود.", "Could not create the link."));
    } finally {
      setBusy("");
    }
  };

  const remove = async (id: string, name: string) => {
    const ok = await confirmDialog({
      title: t("جدا کردن تلگرام", "Disconnect Telegram"),
      subject: name,
      message: t("این تلگرام دیگر به حساب شما وصل نیست و به‌عنوان مهمان ادامه می‌دهد. گفت‌وگوهای قبلی در حساب شما می‌مانند.", "This Telegram will no longer be connected to your account and becomes a guest. Your earlier chats stay in your account."),
      confirmLabel: t("جدا کردن", "Disconnect"),
      icon: "alert",
    });
    if (!ok) return;
    setBusy(id);
    try {
      await api.telegramUnlink(id);
      setStatus((cur) => {
        if (!cur) return cur;
        const next = { ...cur, links: cur.links.filter((l) => l.id !== id) };
        telegramLoader.set(next);
        return next;
      });
      notify(t("تلگرام جدا شد.", "Telegram disconnected."), true);
    } catch (e) {
      notify(e instanceof ApiError ? e.message : t("جدا کردن ناموفق بود.", "Could not disconnect."));
    } finally {
      setBusy("");
    }
  };

  const links = status?.links ?? [];

  return (
    <div className="page">
      <header className="page-head">
        <h2>{t("اتصال‌ها و برنامه‌ها", "Connections and apps")}</h2>
        <p className="muted">{t("تلگرام، GitHub، Figma و برنامه‌هایی مانند Claude Code که به حساب سلام شما وصل‌اند.", "Telegram, GitHub, Figma and apps such as Claude Code connected to your Salam account.")}</p>
      </header>
      <div className="conn-grid">
        <ConnCard id="connect-telegram" icon={<IconTelegram width={22} height={22} />} title={t("ربات تلگرام", "Telegram bot")} on={links.length > 0} label={links.length > 0 ? t(`${fmtNum(links.length)} حساب وصل است`, `${fmtNum(links.length)} connected`) : t("وصل نیست", "Not connected")} highlight={focus === "telegram"} pending={status ? undefined : error ? "error" : "loading"} onRetry={load}>
          <p className="conn-about">
            {t(
              "با ربات تلگرام هر جا که هستید با دستیار سلام گفت‌وگو کنید. گفت‌وگوهای تلگرام و سایت یکی هستند: چیزی که در تلگرام می‌پرسید در تاریخچه‌ی سایت هم دیده می‌شود. می‌توانید چند حساب تلگرام را هم‌زمان وصل کنید.",
              "Chat with Salam AI from anywhere through the Telegram bot. Telegram and the website share one history: what you ask in Telegram shows up here too. You can connect several Telegram accounts at once.",
            )}
          </p>
          {status && !status.enabled && <p className="muted small">{t("ربات تلگرام فعلا غیرفعال است.", "The Telegram bot is switched off right now.")}</p>}
          {links.length > 0 && (
            <ul className="conn-accounts">
              {links.map((l) => (
                <Account key={l.id} name={l.name || l.id} handle={l.username ? `@${l.username}` : undefined} since={l.created} busy={busy === l.id} onRemove={() => remove(l.id, l.name || l.id)} />
              ))}
            </ul>
          )}
          {status?.enabled && (
            <div className="conn-actions">
              <button type="button" className="button primary" disabled={busy === "connect"} onClick={connect}>
                {busy === "connect" ? <span className="spinner" /> : links.length > 0 ? t("وصل کردن تلگرام دیگر", "Connect another Telegram") : t("وصل کردن تلگرام", "Connect Telegram")}
              </button>
              <a className="button ghost" href={`https://t.me/${status.bot}`} target="_blank" rel="noreferrer">
                <span dir="ltr">@{status.bot}</span>
              </a>
            </div>
          )}
          {waiting && (
            <p className="conn-waiting" role="status">
              <span className="spinner" /> {t("منتظر تأیید در تلگرام... پس از زدن «بله، وصل کن» در ربات، این صفحه خودش به‌روز می‌شود.", "Waiting for you in Telegram... after you tap Yes in the bot, this page updates by itself.")}
            </p>
          )}
        </ConnCard>
        {integrations
          ? integrations.integrations.map((item) => <IntegrationCard key={item.provider} item={item} storage={integrations.storage} highlight={focus === item.provider} notify={notify} onChange={loadIntegrations} />)
          : (["github", "figma"] as const).map((id) => (
              <ConnCard key={id} id={`connect-${id}`} icon={PROVIDERS[id].icon} title={PROVIDERS[id].name} on={false} label="" highlight={focus === id} pending={integError ? "error" : "loading"} onRetry={loadIntegrations} />
            ))}
        <McpCard notify={notify} />
        <SignInCard notify={notify} />
        {integrations?.sandbox && (
          <ConnCard id="sandbox" icon={<IconTerminal width={22} height={22} />} title={t("محیط اجرای ابری", "Cloud sandbox")} on label={t("فعال", "On")}>
            <p className="conn-about">{t("هر گفت‌وگو یک محیط لینوکسی خصوصی دارد که دستورها در آن اجرا می‌شوند. در تلگرام همه‌ی گفت‌وگوها و در سایت گفت‌وگوهایی که گزینه‌اش را روشن کنید از آن استفاده می‌کنند.", "Every chat has its own private Linux sandbox where commands run. In Telegram every chat uses it; on the site, chats where you turn the option on do.")}</p>
          </ConnCard>
        )}
      </div>
      <AppsPanel notify={notify} />
    </div>
  );
}
