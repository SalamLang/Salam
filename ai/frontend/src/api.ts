import type { CampaignFields } from "./campaign";
import { type AgentMode, isDesktop, type ProjectContext } from "./desktop";
import { isFa, lang, t } from "./i18n";
export type User = {
  id: number;
  name: string;
  email: string;
  admin?: boolean;
  general?: boolean;
};
export type Chat = {
  id: string;
  title: string;
  updated: number;
  agent?: boolean;
  cloud?: boolean;
  device_id?: number;
  workspace?: string;
  extra_path?: string;
  project_id?: string;
  any_lang?: boolean;
  mine?: boolean;
  shared?: ShareKind[];
  state?: "working" | "queued" | "waiting" | "idle" | "offline";
  phase?: "thinking" | "writing" | "tool";
  queued?: number;
  online?: boolean;
  last_error?: boolean;
  langfuse_url?: string;
};
export type Project = {
  id: string;
  name: string;
  description: string;
  color: string;
  emoji: string;
  pinned?: boolean;
  created: number;
  updated: number;
  chats: number;
  live: number;
  last: number;
  path?: string;
  master_prompt?: string;
  agent_mode?: AgentMode;
  any_lang?: boolean;
  role?: "owner" | "member" | string;
};
export type ProjectMember = {
  id: number;
  name: string;
  email: string;
  joined: number;
};
export type ProjectInput = {
  name: string;
  description?: string;
  master_prompt?: string;
  color?: string;
  emoji?: string;
  path?: string;
  agent_mode?: AgentMode;
  any_lang?: boolean;
  share_with?: string;
};
export type ChatStart = {
  device_id?: string;
  workspace?: string;
  cloud?: boolean;
  project_id?: string;
  extra_path?: string;
  any_lang?: boolean;
};
export type ShareKind = "view" | "collab";
export type ShareState =
  "ok" | "paused" | "limit" | "expired" | "cap" | "daily";
export type Share = {
  kind: ShareKind;
  state: ShareState;
  paused: boolean;
  reason: string;
  expires: number;
  created: number;
  last_used: number;
  views: number;
  max_messages: number;
  max_daily: number;
  label: string;
  messages: number;
  today: number;
  tokens: number;
  can_copy: boolean;
  token?: string;
  url?: string;
  guests: { name: string; count: number; last: number }[];
};
export type ShareList = {
  shares: Share[];
  collab_allowed: boolean;
  collab_refusal: "" | "device" | "cloud";
  hide_tools: boolean;
  default_hours: number;
  default_cap: number;
  default_daily: number;
  ceiling: number;
};
export type SharePatch = {
  paused?: boolean;
  hours?: number;
  max_messages?: number;
  max_daily?: number;
  label?: string;
};
export type PublicShare = {
  share: {
    kind: ShareKind;
    state: ShareState;
    collab: boolean;
    readable: boolean;
    expires: number;
    hide_tools: boolean;
    label: string;
  };
  chat: { title: string };
  messages: Message[];
  phase: Phase;
};
export type FileMeta = {
  id: number;
  name: string;
  kind: "image" | "text" | "pdf" | "archive" | "file";
  mime: string;
  size: number;
  url?: string;
};
export type Integration = {
  provider: "github" | "figma" | "figma-mcp";
  connected: boolean;
  expired?: boolean;
  login: string;
  scope: string;
  created: number;
  oauth: boolean;
  mcp_available?: boolean;
  mcp?: "" | "read" | "write";
};
export type Integrations = {
  sandbox: boolean;
  storage: boolean;
  integrations: Integration[];
};
export type McpServer = {
  id: number;
  name: string;
  url: string;
  has_token: boolean;
  tools: number;
  created: number;
  enabled: boolean;
};
export type McpServers = { servers: McpServer[]; limit: number };
export type TelegramLinkInfo = { name: string; username: string; bot: string };
export type TelegramAccount = {
  id: string;
  name: string;
  username: string;
  created: number;
};
export type TelegramStatus = {
  enabled: boolean;
  bot: string;
  links: TelegramAccount[];
};
export type OutgoingFile = { name: string; data: string };
export type SpeechLang = "fa" | "en";
export type Capabilities = {
  speech?: boolean;
  speech_languages?: SpeechLang[];
  speech_max_seconds?: number;
  speech_max_bytes?: number;
  image: boolean;
  pdf: boolean;
  max_files: number;
  max_total: number;
  max_image: number;
  max_pdf: number;
  max_text: number;
  max_archive: number;
  text: string[];
  text_names: string[];
};
export type AdminUpload = {
  id: number;
  chat_id: string;
  message_id: number;
  name: string;
  kind: FileMeta["kind"];
  mime: string;
  size: number;
  path: string;
  listing: string;
  created: number;
  user: { id: number; name: string; email: string };
  agent: boolean;
};
export type AdminGuest = {
  id: number;
  ip: string;
  lang: string;
  messages: number;
  created: number;
  updated: number;
  first: string;
};
export type Registration = {
  id: number;
  role: "student" | "teacher";
  first_name: string;
  last_name: string;
  heard_from: string;
  province: string;
  city: string;
  mobile: string;
  calendar: "jalali" | "gregorian";
  birth_year: number;
  birth_month: number;
  birth_day: number;
  birth_year_gregorian: number;
  email: string;
  teaching_experience: string;
  coding_experience: string;
  intro: string;
  lang: string;
  ip: string;
  created: number;
  agent: string;
  accept_language: string;
  os_label: string;
  browser_label: string;
  device_kind: string;
  device_model: string;
  engine: string;
  arch: string;
  client: Partial<
    Record<
      | "screen"
      | "viewport"
      | "pixel_ratio"
      | "language"
      | "languages"
      | "timezone"
      | "platform"
      | "cores"
      | "memory"
      | "touch_points"
      | "referrer",
      string
    >
  >;
};
export type RegistrationFilters = {
  role?: string;
  province?: string;
  heard?: string;
  group?: string;
  q?: string;
};
export type RegistrationList = {
  registrations: Registration[];
  total: number;
  stats: { all: number; students: number; teachers: number; week: number };
  provinces: { name: string; count: number }[];
  groups: { key: string; students: number; teachers: number; total: number }[];
};
export type GuestMessage = {
  id: number;
  role: "user" | "assistant";
  body: string;
  status: string;
  created: number;
};
export type SessionDevice = {
  os: string;
  os_ver: string;
  os_label: string;
  distro: string;
  build: string;
  kind: string;
  model: string;
  browser: string;
  browser_ver: string;
  browser_label: string;
  engine: string;
  arch: string;
  tool: boolean;
  webview: boolean;
};
export type AdminSession = {
  id: number;
  created: number;
  last_used: number;
  expires: number;
  ip: string;
  agent: string;
  client: "web" | "agent";
  client_version: string;
  os: string;
  os_version: string;
  arch: string;
  device: SessionDevice;
  current: boolean;
  user: { id: number; name: string; email: string };
};
export type ProviderSet = {
  github: boolean;
  figma: boolean;
  google?: boolean;
};
export type SignInMethods = {
  google: boolean;
  password: boolean;
  identities: { provider: string; login: string; email: string }[];
};
export type PlatformId =
  "windows" | "macos" | "linux" | "other" | "telegram" | "unknown";
export type AdminPlatforms = {
  days: number;
  total: number;
  platforms: { id: PlatformId; count: number }[];
  systems: { os: string; version: string; arch: string; count: number }[];
};
export type AdminModel = { model: string; alias: string; count: number };
export type UserProfile = {
  id: number;
  name: string;
  email: string;
  created: number;
  has_password: boolean;
  password_set_at: number;
  password_set_by: number;
  plan: {
    id: string;
    name: string;
    source: string;
    started: number;
    expires: number;
  };
  counts: Record<string, number>;
  identities: {
    provider: string;
    login: string;
    email: string;
    created: number;
  }[];
  integrations: { provider: string; login: string }[];
  telegram: {
    tg_id: string;
    name: string;
    username: string;
    lang: string;
    created: number;
    last_seen: number;
  }[];
};
export type AdminChatOwner = { id: number; name: string; email: string };
export type Device = {
  id: number;
  name: string;
  os: string;
  created: number;
  online: boolean;
};
export type Message = {
  id: number;
  role: "user" | "assistant";
  body: string;
  status: "done" | "pending" | "error";
  created: number;
  phase?: Phase;
  activity?: ActivityStep[];
  calls?: MessageCall[];
  ms?: number;
  files?: FileMeta[];
  effort?: "low" | "medium" | "high";
  guest?: string;
};
export type QueueItem = {
  id: number;
  text: string;
  created: number;
  effort?: "low" | "medium" | "high";
  files: {
    id: number;
    name: string;
    kind: string;
    mime: string;
    size: number;
  }[];
};
export type TraceItem =
  | { kind: "prompt"; text: string; at: number }
  | { kind: "think"; text: string; at: number }
  | { kind: "text"; text: string; synthetic: boolean; at: number }
  | {
      kind: "tool";
      tool: string;
      status: string;
      title: string;
      input: string;
      output: string;
      error: string;
      at: number;
      end: number;
    }
  | { kind: "file"; text: string }
  | { kind: "error"; text: string; at: number };
export type Phase = "thinking" | "searching" | "writing" | "checking" | "done";
export type ThinkStep = { kind: "think"; text: string };
export type ToolStep = {
  kind: "tool";
  tool?: string;
  icon: string;
  title: string;
  title_en?: string;
  detail: string;
  detail_en?: string;
  link: string;
  status: "running" | "done" | "error";
};
const UI_TEXT_EN: Record<string, string> = {
  "گفت‌وگوی تازه": "New chat",
  "دستیار الان نتوانست پاسخ بدهد. چند لحظه بعد دوباره بپرسید.":
    "The assistant could not answer just now. Please ask again in a moment.",
  "این نوبت بیش از حد طول کشید و متوقف شد. بنویسید «ادامه بده» تا از همین‌جا ادامه دهد.":
    'This turn ran too long and was stopped. Say "continue" to pick up where it left off.',
  "دستیار در دسترس نیست. چند لحظه بعد دوباره تلاش کنید.":
    "The assistant is not available. Please try again in a moment.",
};

export function uiText(s: string): string {
  if (isFa) return s;
  return UI_TEXT_EN[s] ?? s;
}

export type TextStep = { kind: "text"; text: string };
export type ActivityStep = ThinkStep | ToolStep | TextStep;
export type CallState = "pending" | "running" | "done" | "error" | "denied";
export type MessageCall = {
  call_id: string;
  chat: string;
  mid: number;
  tool: string;
  kind: "read" | "write" | "exec";
  summary: string;
  detail: string;
  lang: string;
  outside: boolean;
  cwd: string;
  state: CallState;
  output: string;
  image?: boolean;
  image_data?: string;
  image_mime?: string;
};

export type AdminChatRow = Chat & {
  user_id: number;
  user_name: string;
  user_email: string;
  first: string;
  last: string;
  last_role: string;
  messages: number;
};

export type PlanId = string;
export type PlanTier = {
  parallel: number;
  price: number;
  usd: number;
  off: number;
  chat_5h: number;
  chat_daily: number;
  chat_weekly: number;
  api_5h: number;
  api_daily: number;
  api_weekly: number;
  max_input: number;
  max_output: number;
};
export type Plan = {
  id: PlanId;
  name: string;
  note: string;
  name_en: string;
  note_en: string;
  price: number;
  usd: number;
  days: number;
  chat_5h: number;
  api_5h: number;
  chat_daily: number;
  api_daily: number;
  chat_weekly: number;
  api_weekly: number;
  parallel: number;
  enabled: boolean;
  sort: number;
  salam_only: boolean;
  hours: number;
  max_input: number;
  max_output: number;
  tiers?: PlanTier[];
};
export type AdminPlan = Plan & { subscribers: number };
export type Gateway = "citydesign" | "zarinpal" | "zibal";
export type Subscription = {
  plan: Plan;
  status: string;
  source: string;
  started: number;
  expires: number;
  api_used: number;
  chat_used: number;
  api_used_week: number;
  chat_used_week: number;
  api_used_5h: number;
  chat_used_5h: number;
};
export type Payment = {
  id: number;
  user_id: number;
  plan: PlanId;
  plan_name: string;
  gateway: Gateway;
  amount: number;
  status: "pending" | "verifying" | "paid" | "failed" | "canceled" | "reversed";
  token: string;
  ref: string;
  card: string;
  message: string;
  created: number;
  paid: number;
  user?: { id: number; name: string; email: string };
};
export type DiscountKind = "percent" | "amount";
export type Discount = {
  id: number;
  code: string;
  kind: DiscountKind;
  value: number;
  user_id: number;
  max_users: number;
  max_uses: number;
  expires: number;
  active: boolean;
  note: string;
  created: number;
  uses: number;
  users: number;
  user?: { id: number; name: string; email: string };
};
export type Campaign = {
  campaign: string;
  source: string;
  medium: string;
  visits: number;
  uniques: number;
  signups: number;
  payments: number;
  revenue: number;
};
export type CampaignDay = {
  day: string;
  visits: number;
  uniques: number;
  signups: number;
  payments: number;
  revenue: number;
};
export type AdminSubscription = {
  id: number;
  user_id: number;
  plan: PlanId;
  plan_name: string;
  status: string;
  source: string;
  started: number;
  expires: number;
  price: number;
  note: string;
  payment_id: number;
  parallel: number;
  user?: { id: number; name: string; email: string };
};

export type ClientKind = "cimd" | "dcr";
export type OAuthClient = {
  id?: string;
  name: string;
  uri?: string;
  logo?: string;
  host: string;
  kind: ClientKind;
};
export type Scope = { name: string; title: string; description: string };
export type ConsentRequest = {
  id: string;
  client: OAuthClient;
  redirect_host: string;
  scopes: Scope[];
  resource: string;
  expires: number;
};
export type ConnectedApp = {
  id: number;
  client: OAuthClient;
  scope: string;
  resource: string;
  created: number;
  last_used: number;
  calls: number;
};
export type PersonRef = { id: number; name: string; email: string };
export type AppEvent = {
  id: number;
  created: number;
  method: string;
  tool: string;
  ok: boolean;
  ms: number;
  args: string;
  ip: string;
  agent: string;
  user?: PersonRef;
  client: { name: string; host: string };
};
export type UsageTotals = {
  count: number;
  input: number;
  output: number;
  reasoning: number;
  cache_read: number;
  cache_write: number;
  cost: number;
  cost_in: number;
  cost_out: number;
  tools?: number;
};
export type UsagePeriodKey = "today" | "week" | "month" | "last_month" | "all";
export type UsagePeriod = {
  key: UsagePeriodKey;
  from: number;
  to: number;
  chat: UsageTotals;
  api: UsageTotals;
};
export type UsageDay = {
  day: string;
  chat_count: number;
  chat_in: number;
  chat_out: number;
  api_count: number;
  api_in: number;
  api_out: number;
};
export type UsageBreakdown = {
  kind?: "chat" | "api";
  name: string;
  count: number;
  input: number;
  output: number;
};
export type UsageReport = {
  now: number;
  plan: {
    id: string;
    name: string;
    expires: number;
    chat_5h: number;
    api_5h: number;
    chat_daily: number;
    api_daily: number;
    chat_weekly: number;
    api_weekly: number;
    parallel: number;
  };
  today: {
    chat_used: number;
    api_used: number;
    chat_used_week: number;
    api_used_week: number;
    chat_used_5h: number;
    api_used_5h: number;
    window_seconds: number;
  };
  periods: UsagePeriod[];
  daily: UsageDay[];
  sources: UsageBreakdown[];
  keys: UsageBreakdown[];
  projects: UsageBreakdown[];
};
export type RequestUsage = {
  input: number;
  output: number;
  reasoning: number;
  cache_read: number;
  cache_write: number;
  cost: number;
  tools: number;
};
export type AssistantQuery = {
  type: "query";
  view: string;
  title: string;
  sql: string;
  ms: number;
  columns?: string[];
  rows?: (string | null)[][];
  truncated?: boolean;
  error?: string;
};

export type AssistantPart =
  | { type: "text"; text: string }
  | { type: "suggest"; items: string[] }
  | AssistantQuery;

export type AssistantSql = { view: string; title: string; sql: string };

export type AdminSummary = {
  users: number;
  users_7d: number;
  chats: number;
  messages: number;
  uploads?: number;
  guests?: number;
  guest_messages?: number;
  guests_at_limit?: number;
  uploads_images?: number;
  uploads_bytes?: number;
  apps: number;
  mcp_calls: number;
  mcp_calls_24h: number;
  mcp_errors_24h: number;
  api_requests: number;
  api_requests_24h: number;
  api_errors_24h: number;
  top_tools: { tool: string; count: number }[];
  top_clients: { name: string; count: number }[];
  top_projects: { name: string; count: number }[];
  daily: {
    day: string;
    calls: number;
    api: number;
    users: number;
    tokens_in: number;
    tokens_out: number;
    tokens_cache?: number;
  }[];
  usage: UsagePeriod[];
  memory?: {
    rss_mb: number;
    restarts_24h: number;
    restarts_logged: number;
    recent: { at: number; rss_mb: number; requests: number; turns: number }[];
  };
};
export type AdminUser = {
  id: number;
  name: string;
  email: string;
  created: number;
  chats: number;
  messages: number;
  apps: number;
  mcp_calls: number;
  api_requests: number;
  tokens_in: number;
  tokens_out: number;
  tokens_cache?: number;
  last_login: number;
  logins: number;
  images?: number;
  files?: number;
  sessions?: number;
  agent_version?: string;
  last_active_chat: number;
  last_active_agent: number;
  last_active_api: number;
  cost_in?: number;
  cost_out?: number;
  policy_system?: string;
  telegram?: number;
};
export type AdminTelegramLink = {
  tg_id: string;
  name: string;
  username: string;
  lang: string;
  created: number;
  last_seen: number;
  user: PersonRef;
  chats: number;
  messages: number;
  answering: boolean;
  chat_id: string;
};
export type AdminTelegramGuest = {
  tg_id: string;
  name: string;
  username: string;
  lang: string;
  created: number;
  last_seen: number;
  guest_id: number;
  messages: number;
  answering: boolean;
};
export type AdminTelegram = {
  links: AdminTelegramLink[];
  guests: AdminTelegramGuest[];
  online_links: number;
  online_guests: number;
  now: number;
};
export type AdminApp = {
  id: number;
  user: PersonRef;
  client: OAuthClient;
  scope: string;
  created: number;
  last_used: number;
  calls: number;
  revoked: boolean;
};
export type EventFilters = {
  user?: number;
  tool?: string;
  client?: string;
  before?: number;
};

export type ApiKey = {
  id: number;
  name: string;
  prefix: string;
  created: number;
  last_used: number;
  requests: number;
  custom?: boolean;
};
export type AdminKey = ApiKey & {
  revoked: boolean;
  salam_prompt: boolean;
  salam_tools: boolean;
  system_prompt: string;
  forward: boolean;
  policy_at: number;
  policy_by: number;
  user: PersonRef;
};
export type MemoryItem = {
  id: number;
  chat: string;
  slug: string;
  title: string;
  description: string;
  created: number;
  updated: number;
  body?: string;
  markdown?: string;
};
export type MemoryChat = {
  id: string;
  title: string;
  summary: string;
  updated: number;
  memories: MemoryItem[];
};
export type MemoryOverview = {
  enabled: boolean;
  service: boolean;
  index: string;
  chats: MemoryChat[];
};
export type ChatgptImportStatus =
  "uploading" | "queued" | "running" | "done" | "failed" | "canceled";
export type ChatgptImport = {
  id: number;
  status: ChatgptImportStatus;
  filename: string;
  parts: number;
  received: number;
  parts_done: number;
  bytes: number;
  raw_bytes: number;
  chats: number;
  messages: number;
  memories: number;
  skipped: number;
  existing: number;
  projects: number;
  instructions: number;
  error: string;
  created: number;
  updated: number;
  finished: number;
  have?: { n: number; sha256: string }[];
};
export type ChatgptPartBody = {
  kind: string;
  name: string;
  size: number;
  sha256: string;
  data: string;
};
export type KeyPolicy = {
  salam_prompt?: boolean;
  salam_tools?: boolean;
  system_prompt?: string;
  forward?: boolean;
};
export type RequestStatus = "pending" | "done" | "error" | "aborted" | "lost";
export type ApiRequest = {
  id: number;
  created: number;
  key: { id: number; name: string };
  project: string;
  end_user: string;
  model: string;
  stream: boolean;
  status: RequestStatus;
  ms: number;
  prompt: string;
  response: string;
  prompt_chars: number;
  completion_chars: number;
  ip: string;
  agent: string;
  user?: PersonRef;
  usage: RequestUsage;
};
export type RequestFilters = {
  user?: number;
  project?: string;
  key?: number;
  before?: number;
};

export const PAGE_SIZE = 50;

const BASE = (
  import.meta.env.PUBLIC_API_URL || "https://ai-api.salamlang.ir"
).replace(/\/$/, "");
const TOKEN_KEY = "salam-ai-token";

export class ApiError extends Error {
  status: number;
  code: string;
  detail: string;
  handoff: boolean;
  constructor(
    status: number,
    code: string,
    message: string,
    detail = "",
    handoff = false,
  ) {
    super(message);
    this.status = status;
    this.code = code;
    this.detail = detail;
    this.handoff = handoff;
  }
}

const STATE_KEY = "salam-oauth-state";

export type PendingOAuth = {
  provider: string;
  state: string;
  purpose: "login" | "connect" | "link";
  next: string;
};

export function rememberOAuth(p: PendingOAuth) {
  try {
    localStorage.setItem(STATE_KEY, JSON.stringify(p));
  } catch {}
}

export function takeOAuth(): PendingOAuth | null {
  try {
    const raw = localStorage.getItem(STATE_KEY);
    localStorage.removeItem(STATE_KEY);
    return raw ? (JSON.parse(raw) as PendingOAuth) : null;
  } catch {
    return null;
  }
}

export function newPollSecret(): string {
  const bytes = new Uint8Array(24);
  crypto.getRandomValues(bytes);
  return Array.from(bytes, (b) => b.toString(16).padStart(2, "0")).join("");
}

export async function awaitProviderLogin(
  poll: string,
  alive: () => boolean,
): Promise<{ token: string; next: string }> {
  const until = Date.now() + 16 * 60 * 1000;
  while (Date.now() < until) {
    await pause(2000);
    if (!alive()) throw new ApiError(0, "canceled", "");
    let r: Awaited<ReturnType<typeof api.pollProvider>>;
    try {
      r = await api.pollProvider(poll);
    } catch (e) {
      if (e instanceof ApiError && e.status === 0) continue;
      throw e;
    }
    if (r.status === "done" && r.token)
      return { token: r.token, next: r.next ?? "" };
    if (r.status === "failed") throw new ApiError(400, r.error || "failed", "");
    if (r.status !== "pending")
      throw new ApiError(
        400,
        r.status === "expired" ? "expired" : "missing",
        "",
      );
  }
  throw new ApiError(400, "expired", "");
}

export function getToken(): string {
  try {
    return localStorage.getItem(TOKEN_KEY) || "";
  } catch {
    return "";
  }
}

export function setToken(token: string) {
  try {
    if (token) localStorage.setItem(TOKEN_KEY, token);
    else localStorage.removeItem(TOKEN_KEY);
  } catch {}
}

function query(params: Record<string, string | number | undefined>): string {
  const q = new URLSearchParams();
  for (const [k, v] of Object.entries(params)) {
    if (v !== undefined && v !== "") q.set(k, String(v));
  }
  const text = q.toString();
  return text ? `?${text}` : "";
}

let onUnauthorized: () => void = () => {};
let clientVersion = "";
export function setClientVersion(v: string) {
  clientVersion = /^[0-9A-Za-z.+-]{1,32}$/.test(v) ? v : "";
}

let clientPlatform = { os: "", version: "", arch: "", id: "", build: "" };
export function setClientPlatform(
  os: string,
  version: string,
  arch: string,
  id = "",
  build = "",
) {
  const plain = (v: string, max: number) =>
    /^[0-9A-Za-z.+_() -]+$/.test(v) && v.length <= max ? v : "";
  clientPlatform = {
    os: ["windows", "macos", "linux", "other"].includes(os) ? os : "",
    version: plain(version, 64),
    arch: plain(arch, 16),
    id: plain(id, 24),
    build: plain(build, 12),
  };
}

type UserAgentData = {
  platform?: string;
  mobile?: boolean;
  brands?: { brand: string; version: string }[];
  getHighEntropyValues?: (hints: string[]) => Promise<Record<string, unknown>>;
};

const hintValue = (v: unknown, max: number) =>
  String(v ?? "")
    .replace(/[^\x20-\x7e]/g, "")
    .trim()
    .slice(0, max);

const quoted = (v: unknown, max: number) => {
  const text = hintValue(v, max).replace(/["\\]/g, "");
  return text ? `"${text}"` : "";
};

function brandList(list: unknown): string {
  if (!Array.isArray(list)) return "";
  return list
    .map(
      (b) =>
        `"${hintValue(b?.brand, 40).replace(/["\\]/g, "")}";v="${hintValue(b?.version, 24).replace(/["\\]/g, "")}"`,
    )
    .join(", ")
    .slice(0, 400);
}

let deviceHints: Record<string, string> = {};

function collectDeviceHints(): Promise<void> {
  const nav = navigator as Navigator & { userAgentData?: UserAgentData };
  const data = nav.userAgentData;
  const hints: Record<string, string> = {};
  if (/Macintosh/.test(nav.userAgent) && nav.maxTouchPoints > 1)
    hints["X-Salam-CH-Touch"] = "1";
  if (!data) {
    deviceHints = hints;
    return Promise.resolve();
  }
  if (data.platform) hints["X-Salam-CH-Platform"] = quoted(data.platform, 30);
  hints["X-Salam-CH-Mobile"] = data.mobile ? "?1" : "?0";
  const brands = brandList(data.brands);
  if (brands) hints["X-Salam-CH-Brands"] = brands;
  deviceHints = { ...hints };
  if (!data.getHighEntropyValues) return Promise.resolve();
  return data
    .getHighEntropyValues([
      "platformVersion",
      "model",
      "architecture",
      "bitness",
      "fullVersionList",
    ])
    .then((v) => {
      const next = { ...hints };
      const set = (key: string, value: string) => {
        if (value) next[key] = value;
      };
      set("X-Salam-CH-Platform-Version", quoted(v.platformVersion, 24));
      set("X-Salam-CH-Model", quoted(v.model, 40));
      set("X-Salam-CH-Arch", quoted(v.architecture, 8));
      set("X-Salam-CH-Bitness", quoted(v.bitness, 4));
      set("X-Salam-CH-Brands", brandList(v.fullVersionList) || brands);
      deviceHints = next;
    })
    .catch(() => {});
}

const hintsReady = collectDeviceHints();

export function handleUnauthorized(fn: () => void) {
  onUnauthorized = fn;
}

function carriesHints(path: string): boolean {
  return path === "/me" || path.startsWith("/auth/");
}

function clientHeaders(
  anonymous = false,
  hints = false,
): Record<string, string> {
  const headers: Record<string, string> = {
    "X-Salam-Client": isDesktop ? "agent" : "web",
    "X-Salam-Lang": lang,
  };
  if (clientVersion) headers["X-Salam-Version"] = clientVersion;
  if (clientPlatform.os) headers["X-Salam-OS"] = clientPlatform.os;
  if (clientPlatform.version)
    headers["X-Salam-OS-Version"] = clientPlatform.version;
  if (clientPlatform.arch) headers["X-Salam-Arch"] = clientPlatform.arch;
  if (clientPlatform.id) headers["X-Salam-OS-Id"] = clientPlatform.id;
  if (clientPlatform.build) headers["X-Salam-OS-Build"] = clientPlatform.build;
  if (hints) Object.assign(headers, deviceHints);
  const token = anonymous ? "" : getToken();
  if (token) headers.Authorization = `Bearer ${token}`;
  return headers;
}

const RETRY_WINDOW_MS = 75000;

function pause(ms: number): Promise<void> {
  return new Promise((resolve) => window.setTimeout(resolve, ms));
}

async function call<T>(
  method: string,
  path: string,
  body?: unknown,
  anonymous = false,
): Promise<T> {
  const started = Date.now();
  let wait = 1000;
  const again = () => Date.now() - started + wait < RETRY_WINDOW_MS;
  const hints = carriesHints(path);
  if (hints) await hintsReady;
  for (;;) {
    const headers = clientHeaders(anonymous, hints);
    if (body !== undefined) headers["Content-Type"] = "application/json";
    let res: Response;
    try {
      res = await fetch(BASE + path, {
        method,
        headers,
        body: body === undefined ? undefined : JSON.stringify(body),
      });
    } catch {
      if (method === "GET" && again()) {
        await pause(wait);
        wait = Math.min(wait * 2, 8000);
        continue;
      }
      throw new ApiError(
        0,
        "network",
        t(
          "ارتباط با سرور برقرار نشد. اتصال اینترنت را بررسی کنید.",
          "Could not reach the server. Check your internet connection.",
        ),
      );
    }
    let data: {
      error?: string;
      message?: string;
      detail?: string;
      handoff?: boolean;
    } | null = null;
    try {
      data = await res.json();
    } catch {}
    const restarting =
      (res.status === 503 && data?.error === "down") ||
      (method === "GET" && (res.status === 502 || res.status === 504));
    if (restarting && again()) {
      await pause(wait);
      wait = Math.min(wait * 2, 8000);
      continue;
    }
    if (!res.ok) {
      if (res.status === 401 && path !== "/auth/login" && !anonymous)
        onUnauthorized();
      throw new ApiError(
        res.status,
        data?.error || "server",
        data?.message ||
          t(
            "خطایی پیش آمد. دوباره تلاش کنید.",
            "Something went wrong. Please try again.",
          ),
        data?.detail || "",
        data?.handoff === true,
      );
    }
    return data as unknown as T;
  }
}

export type SpokenText = {
  text: string;
  language: SpeechLang;
  seconds: number;
};

export async function transcribe(
  audio: Blob,
  language: SpeechLang,
  signal: AbortSignal,
): Promise<SpokenText> {
  const headers = clientHeaders();
  headers["Content-Type"] = audio.type || "audio/webm";
  let res: Response;
  try {
    res = await fetch(`${BASE}/speech/transcribe?lang=${language}`, {
      method: "POST",
      headers,
      body: audio,
      signal,
    });
  } catch (error) {
    if (signal.aborted) throw error;
    throw new ApiError(
      0,
      "network",
      t(
        "ارتباط با سرور برقرار نشد. اتصال اینترنت را بررسی کنید.",
        "Could not reach the server. Check your internet connection.",
      ),
    );
  }
  let data: (SpokenText & { error?: string; message?: string }) | null = null;
  try {
    data = await res.json();
  } catch {}
  if (!res.ok || !data) {
    if (res.status === 401) onUnauthorized();
    throw new ApiError(
      res.status,
      data?.error || "server",
      data?.message ||
        t(
          "تبدیل گفتار الان در دسترس نیست. کمی بعد دوباره تلاش کنید.",
          "Voice input is not available right now. Please try again later.",
        ),
    );
  }
  return data;
}

export type StreamHandlers = {
  delta: (text: string) => void;
  reset: (text: string) => void;
  phase: (phase: Phase) => void;
  activity: (steps: ActivityStep[]) => void;
  done: (
    body: string,
    status: Message["status"],
    activity?: ActivityStep[],
    ms?: number,
  ) => void;
};

export async function streamMessage(
  chatId: string,
  mid: number,
  on: StreamHandlers,
  signal: AbortSignal,
): Promise<boolean> {
  const headers: Record<string, string> = {
    Accept: "text/event-stream",
    "X-Salam-Lang": lang,
  };
  const token = getToken();
  if (token) headers.Authorization = `Bearer ${token}`;
  const res = await fetch(`${BASE}/chats/${chatId}/messages/${mid}/stream`, {
    headers,
    signal,
    cache: "no-store",
  });
  if (res.status === 401) {
    onUnauthorized();
    return false;
  }
  if (!res.ok || !res.body) return false;
  const reader = res.body.pipeThrough(new TextDecoderStream()).getReader();
  let buf = "";
  for (;;) {
    const { value, done } = await reader.read();
    if (done) return false;
    buf += value.replace(/\r\n/g, "\n");
    let cut = buf.indexOf("\n\n");
    while (cut >= 0) {
      const block = buf.slice(0, cut);
      buf = buf.slice(cut + 2);
      cut = buf.indexOf("\n\n");
      let event = "message";
      const data: string[] = [];
      for (const line of block.split("\n")) {
        if (line.startsWith("event:")) event = line.slice(6).trim();
        else if (line.startsWith("data:")) data.push(line.slice(5).trimStart());
      }
      if (data.length === 0) continue;
      let payload: {
        t?: string;
        phase?: Phase;
        body?: string;
        status?: Message["status"];
        steps?: ActivityStep[];
        activity?: ActivityStep[];
        ms?: number;
      };
      try {
        payload = JSON.parse(data.join("\n"));
      } catch {
        continue;
      }
      if (event === "delta") on.delta(payload.t ?? "");
      else if (event === "reset") on.reset(payload.t ?? "");
      else if (event === "phase" && payload.phase) on.phase(payload.phase);
      else if (event === "activity" && Array.isArray(payload.steps))
        on.activity(payload.steps);
      else if (event === "done") {
        on.done(
          payload.body ?? "",
          payload.status ?? "done",
          Array.isArray(payload.activity) ? payload.activity : undefined,
          payload.ms,
        );
        reader.cancel().catch(() => {});
        return true;
      }
    }
  }
}

export const api = {
  register: (
    name: string,
    email: string,
    password: string,
    campaign?: CampaignFields,
  ) =>
    call<{ token: string; user: User }>("POST", "/auth/register", {
      name,
      email,
      password,
      ...campaign,
    }),
  recordVisit: (fields: CampaignFields & { path: string; referrer: string }) =>
    call<void>("POST", "/campaign/visit", fields, true),
  login: (email: string, password: string) =>
    call<{ token: string; user: User }>("POST", "/auth/login", {
      email,
      password,
    }),
  logout: () => call<{ ok: boolean }>("POST", "/auth/logout"),
  me: () => call<{ user: User }>("GET", "/me"),
  chats: () => call<{ chats: Chat[] }>("GET", "/chats"),
  masterPrompt: () =>
    call<{ master_prompt: string; max: number; project_max: number }>(
      "GET",
      "/me/master",
    ),
  setMasterPrompt: (master_prompt: string) =>
    call<{ master_prompt: string }>("PUT", "/me/master", { master_prompt }),
  projects: () => call<{ projects: Project[] }>("GET", "/projects"),
  createProject: (body: ProjectInput) =>
    call<{ project: Project }>("POST", "/projects", body),
  updateProject: (id: string, body: ProjectInput) =>
    call<{ project: Project }>("PATCH", `/projects/${id}`, body),
  projectDefaults: (
    id: string,
    body: { agent_mode?: AgentMode; any_lang?: boolean },
  ) => call<{ ok: boolean }>("PATCH", `/projects/${id}/defaults`, body),
  deleteProject: (id: string) =>
    call<{ ok: boolean }>("DELETE", `/projects/${id}`),
  projectMembers: (id: string) =>
    call<{ members: ProjectMember[]; role: string }>(
      "GET",
      `/projects/${id}/members`,
    ),
  addProjectMember: (id: string, email: string) =>
    call<{ ok: boolean; member: ProjectMember }>(
      "POST",
      `/projects/${id}/members`,
      { email },
    ),
  removeProjectMember: (id: string, uid: number) =>
    call<{ ok: boolean }>("DELETE", `/projects/${id}/members/${uid}`),
  moveChat: (id: string, projectId: string) =>
    call<{ ok: boolean; project_id: string }>("PATCH", `/chats/${id}/project`, {
      project_id: projectId,
    }),
  createChat: (options?: ChatStart) =>
    call<{ chat: Chat }>("POST", "/chats", options),
  authProviders: async () => {
    const early = (
      window as unknown as {
        __salamProviders?: Promise<ProviderSet | null>;
      }
    ).__salamProviders;
    if (early) {
      (window as unknown as { __salamProviders?: unknown }).__salamProviders =
        undefined;
      const r = await early;
      if (r) return r;
    }
    return call<ProviderSet>("GET", "/auth/providers");
  },
  startProvider: (provider: string, next: string, poll = "") =>
    call<{ url: string; state: string }>(
      "POST",
      `/auth/provider/${provider}/start`,
      poll ? { next, poll } : { next },
    ),
  completeProvider: (
    provider: string,
    code: string,
    state: string,
    error: string,
    description: string,
    bound: boolean,
  ) =>
    call<{
      purpose: "login" | "connect" | "link" | "handoff";
      token?: string;
      next?: string;
      ok?: boolean;
      reason?: string;
    }>("POST", `/auth/provider/${provider}/complete`, {
      code,
      state,
      error,
      error_description: description,
      bound,
    }),
  pollProvider: (poll: string) =>
    call<{ status: string; token?: string; next?: string; error?: string }>(
      "POST",
      "/auth/provider-poll",
      { poll },
    ),
  signInMethods: () => call<SignInMethods>("GET", "/me/identities"),
  linkGoogle: (password: string) =>
    call<{ url: string; state: string }>(
      "POST",
      "/me/identities/google/start",
      {
        password,
      },
    ),
  unlinkGoogle: () => call<{ ok: boolean }>("DELETE", "/me/identities/google"),
  integrations: () => call<Integrations>("GET", "/integrations"),
  saveIntegration: (provider: string, token: string) =>
    call<Integration>("POST", `/integrations/${provider}/token`, { token }),
  setMcp: (provider: string, level: "off" | "read" | "write") =>
    call<Integration>("POST", `/integrations/${provider}/mcp`, { level }),
  removeIntegration: (provider: string) =>
    call<{ ok: boolean }>("DELETE", `/integrations/${provider}`),
  integrationOauth: (provider: string) =>
    call<{ url: string; state: string }>(
      "POST",
      `/integrations/${provider}/oauth`,
    ),
  mcpServers: () => call<McpServers>("GET", "/mcp-servers"),
  addMcpServer: (name: string, url: string, token: string) =>
    call<McpServer>("POST", "/mcp-servers", { name, url, token }),
  updateMcpServer: (
    id: number,
    body: { name?: string; url?: string; token?: string; enabled?: boolean },
  ) => call<McpServer>("PATCH", `/mcp-servers/${id}`, body),
  removeMcpServer: (id: number) =>
    call<{ ok: boolean }>("DELETE", `/mcp-servers/${id}`),
  devices: () => call<{ devices: Device[] }>("GET", "/bridge/devices"),
  chat: (id: string) =>
    call<{
      chat: Chat;
      messages: Message[];
      calls?: MessageCall[];
      queue?: QueueItem[];
    }>("GET", `/chats/${id}`),
  shares: (id: string) => call<ShareList>("GET", `/chats/${id}/shares`),
  createShare: (id: string, kind: ShareKind, hours?: number) =>
    call<ShareList>(
      "POST",
      `/chats/${id}/shares`,
      hours === undefined ? { kind } : { kind, hours },
    ),
  patchShare: (id: string, kind: ShareKind, patch: SharePatch) =>
    call<ShareList>("PATCH", `/chats/${id}/shares/${kind}`, patch),
  regenerateShare: (id: string, kind: ShareKind) =>
    call<ShareList>("POST", `/chats/${id}/shares/${kind}/regenerate`),
  deleteShare: (id: string, kind: ShareKind) =>
    call<ShareList>("DELETE", `/chats/${id}/shares/${kind}`),
  sharedChat: (token: string, after: number) =>
    call<PublicShare>(
      "GET",
      `/shares/${token}${after > 0 ? `?after=${after}` : ""}`,
      undefined,
      true,
    ),
  sharedSend: (token: string, text: string, name: string) =>
    call<{ user: Message; assistant: Message; title: string }>(
      "POST",
      `/shares/${token}/messages`,
      { text, name },
      true,
    ),
  setChatExtra: (id: string, extraPath: string) =>
    call<{ ok: boolean; extra_path: string }>("PATCH", `/chats/${id}`, {
      extra_path: extraPath,
    }),
  setChatLang: (id: string, any_lang: boolean) =>
    call<{ ok: boolean; any_lang: boolean }>("PATCH", `/chats/${id}`, {
      any_lang,
    }),
  renameChat: (id: string, title: string) =>
    call<{ title: string }>("PATCH", `/chats/${id}`, { title }),
  deleteChat: (id: string) => call<{ ok: boolean }>("DELETE", `/chats/${id}`),
  send: (
    id: string,
    text: string,
    files?: OutgoingFile[],
    project?: ProjectContext,
    effort?: string,
  ) =>
    call<{ user: Message; assistant: Message; title: string }>(
      "POST",
      `/chats/${id}/messages`,
      {
        text,
        ...(files && files.length > 0 ? { files } : {}),
        ...(project ? { project } : {}),
        ...(effort ? { effort } : {}),
      },
    ),
  capabilities: () => call<Capabilities>("GET", "/capabilities"),
  chatgptImports: () =>
    call<{ imports: ChatgptImport[] }>("GET", "/imports/chatgpt"),
  chatgptImport: (id: number) =>
    call<{ import: ChatgptImport }>("GET", `/imports/chatgpt/${id}`),
  chatgptImportCreate: (body: {
    fingerprint: string;
    filename: string;
    parts: number;
    raw_bytes: number;
  }) => call<{ import: ChatgptImport }>("POST", "/imports/chatgpt", body),
  chatgptImportPart: (id: number, n: number, body: ChatgptPartBody) =>
    call<{ import: ChatgptImport }>(
      "PUT",
      `/imports/chatgpt/${id}/parts/${n}`,
      body,
    ),
  chatgptImportRun: (id: number) =>
    call<{ import: ChatgptImport }>("POST", `/imports/chatgpt/${id}/start`),
  chatgptImportDelete: (id: number, chats: boolean) =>
    call<{ ok?: boolean; chats_removed?: number; import?: ChatgptImport }>(
      "DELETE",
      `/imports/chatgpt/${id}${chats ? "?chats=1" : ""}`,
    ),
  memory: () => call<MemoryOverview>("GET", "/memory"),
  setMemory: (enabled: boolean) =>
    call<{ enabled: boolean }>("PATCH", "/memory", { enabled }),
  clearMemory: () => call<{ ok: boolean }>("DELETE", "/memory"),
  memoryItem: (id: number) =>
    call<{ memory: MemoryItem }>("GET", `/memory/${id}`),
  forgetMemory: (id: number) =>
    call<{ ok: boolean }>("DELETE", `/memory/${id}`),
  chatMemory: (id: string) =>
    call<{
      title: string;
      summary: string;
      index: string;
      memories: MemoryItem[];
    }>("GET", `/chats/${id}/memory`),
  adminFiles: (q: { user?: number; kind?: string; offset?: number }) =>
    call<{ files: AdminUpload[]; total: number }>(
      "GET",
      `/admin/files?${new URLSearchParams({ ...(q.user ? { user: String(q.user) } : {}), ...(q.kind ? { kind: q.kind } : {}), offset: String(q.offset ?? 0) })}`,
    ),
  adminSessions: (q: { user?: number; client?: string; offset?: number }) =>
    call<{ sessions: AdminSession[]; total: number }>(
      "GET",
      `/admin/sessions?${new URLSearchParams({ ...(q.user ? { user: String(q.user) } : {}), ...(q.client ? { client: q.client } : {}), offset: String(q.offset ?? 0) })}`,
    ),
  adminPlatforms: (days: number) =>
    call<AdminPlatforms>("GET", `/admin/platforms?days=${days}`),
  adminModels: () => call<{ models: AdminModel[] }>("GET", "/admin/models"),
  adminRegistrations: (f: RegistrationFilters, offset: number, all = false) =>
    call<RegistrationList>(
      "GET",
      `/admin/registrations?${new URLSearchParams({ ...(f.role ? { role: f.role } : {}), ...(f.province ? { province: f.province } : {}), ...(f.q ? { q: f.q } : {}), ...(f.heard ? { heard: f.heard } : {}), ...(f.group ? { group: f.group } : {}), ...(all ? { all: "1" } : {}), offset: String(offset) })}`,
    ),
  adminGuests: (offset: number) =>
    call<{ guests: AdminGuest[]; total: number }>(
      "GET",
      `/admin/guests?offset=${offset}`,
    ),
  adminGuest: (id: number) =>
    call<{ messages: GuestMessage[] }>("GET", `/admin/guests/${id}`),
  revokeSession: (id: number) =>
    call<{ ok: boolean }>("DELETE", `/admin/sessions/${id}`),
  revokeUserSessions: (id: number) =>
    call<{ revoked: number }>("DELETE", `/admin/users/${id}/sessions`),
  adminFile: (id: number) =>
    call<{ name: string; kind: string; mime: string; data: string }>(
      "GET",
      `/admin/files/${id}`,
    ),
  callImage: (id: string, cid: string) =>
    call<{ mime: string; data: string }>(
      "GET",
      `/chats/${id}/calls/${cid}/image`,
    ),
  chatFile: (id: string, fid: number) =>
    call<{ name: string; kind: string; mime: string; data: string }>(
      "GET",
      `/chats/${id}/files/${fid}`,
    ),
  adminChatFile: (id: string, fid: number) =>
    call<{ name: string; kind: string; mime: string; data: string }>(
      "GET",
      `/admin/chats/${id}/files/${fid}`,
    ),
  poll: (id: string, mid: number) =>
    call<{
      id: number;
      body: string;
      status: Message["status"];
      phase: Phase;
      activity?: ActivityStep[];
    }>("GET", `/chats/${id}/messages/${mid}`),
  stop: (id: string) => call<{ body: string }>("POST", `/chats/${id}/stop`),
  queue: (id: string) =>
    call<{ queue: QueueItem[] }>("GET", `/chats/${id}/queue`),
  enqueue: (
    id: string,
    text: string,
    files?: OutgoingFile[],
    project?: ProjectContext,
    effort?: string,
  ) =>
    call<{ queue: QueueItem[] }>("POST", `/chats/${id}/queue`, {
      text,
      ...(files && files.length > 0 ? { files } : {}),
      ...(project ? { project } : {}),
      ...(effort ? { effort } : {}),
    }),
  unqueue: (id: string, qid: number) =>
    call<{ queue: QueueItem[] }>("DELETE", `/chats/${id}/queue/${qid}`),
  clearQueue: (id: string) =>
    call<{ queue: QueueItem[] }>("DELETE", `/chats/${id}/queue`),
  runQueued: (id: string, qid: number) =>
    call<{ queue?: QueueItem[]; user?: Message; assistant?: Message }>(
      "POST",
      `/chats/${id}/queue/${qid}/now`,
    ),
  consentRequest: (id: string) =>
    call<{ request: ConsentRequest }>(
      "GET",
      `/oauth/requests/${encodeURIComponent(id)}`,
    ),
  approveRequest: (id: string) =>
    call<{ redirect: string }>(
      "POST",
      `/oauth/requests/${encodeURIComponent(id)}/approve`,
    ),
  denyRequest: (id: string) =>
    call<{ redirect: string }>(
      "POST",
      `/oauth/requests/${encodeURIComponent(id)}/deny`,
    ),
  telegramInfo: (code: string) =>
    call<TelegramLinkInfo>("GET", `/telegram/link/${encodeURIComponent(code)}`),
  telegramLink: (code: string) =>
    call<TelegramLinkInfo & { ok: boolean }>("POST", "/telegram/link", {
      code,
    }),
  telegramStatus: () => call<TelegramStatus>("GET", "/telegram"),
  telegramCode: () =>
    call<{ url: string; bot: string }>("POST", "/telegram/code"),
  telegramUnlink: (id: string) =>
    call<{ ok: boolean }>("DELETE", `/telegram/${encodeURIComponent(id)}`),
  apps: () => call<{ apps: ConnectedApp[] }>("GET", "/apps"),
  revokeApp: (id: number) => call<{ ok: boolean }>("DELETE", `/apps/${id}`),
  appEvents: (id: number, before?: number) =>
    call<{ events: AppEvent[] }>(
      "GET",
      `/apps/${id}/events${query({ before })}`,
    ),
  adminAssistant: (messages: { role: string; content: string }[]) =>
    call<{ content: string; parts: AssistantPart[] }>(
      "POST",
      "/admin/assistant",
      { messages },
    ),
  adminAssistantRun: (queries: AssistantSql[]) =>
    call<{ parts: AssistantQuery[] }>("POST", "/admin/assistant/run", {
      queries,
    }),
  adminSummary: () => call<AdminSummary>("GET", "/admin/summary"),
  adminUsers: (q: string, offset: number) =>
    call<{
      users: AdminUser[];
      total: number;
      plain_ready?: boolean;
      desktop_plain_ready?: boolean;
    }>("GET", `/admin/users${query({ q, offset: offset || undefined })}`),
  adminTelegram: () => call<AdminTelegram>("GET", "/admin/telegram"),
  adminUserPolicy: (id: number, body: { policy_system?: string }) =>
    call<{ user: { id: number; policy_system: string } }>(
      "PATCH",
      `/admin/users/${id}/policy`,
      body,
    ),
  adminEvents: (f: EventFilters) =>
    call<{ events: AppEvent[] }>(
      "GET",
      `/admin/events${query({
        user: f.user,
        tool: f.tool,
        client: f.client,
        before: f.before,
      })}`,
    ),
  adminApps: (user?: number, before?: number) =>
    call<{ apps: AdminApp[] }>("GET", `/admin/apps${query({ user, before })}`),
  adminRevokeApp: (id: number) =>
    call<{ ok: boolean }>("DELETE", `/admin/apps/${id}`),
  adminKeys: (q: { user?: number; before?: number; custom?: boolean }) =>
    call<{ keys: AdminKey[]; plain_ready: boolean }>(
      "GET",
      `/admin/keys${query({ user: q.user, before: q.before, custom: q.custom ? 1 : undefined })}`,
    ),
  adminUpdateKey: (id: number, policy: KeyPolicy) =>
    call<{ key: AdminKey }>("PATCH", `/admin/keys/${id}`, policy),
  adminSetPassword: (id: number, password: string, keepSessions: boolean) =>
    call<{ ok: boolean; revoked: number }>(
      "PUT",
      `/admin/users/${id}/password`,
      {
        password,
        keep_sessions: keepSessions,
      },
    ),
  adminUserProfile: (id: number) =>
    call<UserProfile>("GET", `/admin/users/${id}/profile`),
  adminUserChats: (id: number) =>
    call<{ chats: Chat[] }>("GET", `/admin/users/${id}/chats`),
  adminLatestChats: (offset: number, q: string) =>
    call<{ chats: AdminChatRow[]; more: boolean }>(
      "GET",
      `/admin/chats?offset=${offset}${q ? `&q=${encodeURIComponent(q)}` : ""}`,
    ),
  adminChat: (id: string) =>
    call<{
      chat: Chat;
      user?: AdminChatOwner;
      messages: Message[];
      calls?: MessageCall[];
    }>("GET", `/admin/chats/${id}`),
  adminTrace: (id: number) =>
    call<{ trace: TraceItem[]; saved: boolean }>(
      "GET",
      `/admin/messages/${id}/trace`,
    ),
  plans: () => call<{ plans: Plan[]; gateways: Gateway[] }>("GET", "/plans"),
  subscription: () =>
    call<{ subscription: Subscription }>("GET", "/billing/subscription"),
  checkout: (
    plan: PlanId,
    gateway: Gateway,
    code?: string,
    campaign?: CampaignFields,
    parallel?: number,
  ) =>
    call<{ payment_id: number; gateway: Gateway; amount: number; url: string }>(
      "POST",
      "/billing/checkout",
      {
        plan,
        gateway,
        code: code || undefined,
        parallel: parallel || undefined,
        ...campaign,
      },
    ),
  previewDiscount: (plan: PlanId, code: string, parallel?: number) =>
    call<{ code: string; price: number; charge: number; discount: number }>(
      "POST",
      "/billing/discount/preview",
      { plan, code, parallel: parallel || undefined },
    ),
  payments: () => call<{ payments: Payment[] }>("GET", "/billing/payments"),
  usage: () => call<UsageReport>("GET", "/usage"),
  adminSubscriptions: (latest?: boolean, user?: number, all?: boolean) =>
    call<{
      subscriptions: AdminSubscription[];
      active: number;
      income: number;
    }>(
      "GET",
      `/admin/subscriptions${query({ latest: latest ? 1 : undefined, user, all: all ? 1 : undefined })}`,
    ),
  adminPlans: () => call<{ plans: AdminPlan[] }>("GET", "/admin/plans"),
  adminPlanSave: (id: string, body: Partial<Plan>) =>
    call<{ plan: Plan }>("PUT", `/admin/plans/${encodeURIComponent(id)}`, body),
  adminPlanDelete: (id: string, mode: "retire" | "cancel") =>
    call<{ ok: boolean }>(
      "DELETE",
      `/admin/plans/${encodeURIComponent(id)}?mode=${mode}`,
    ),
  adminPlanCreate: (body: Partial<Plan>) =>
    call<{ plan: Plan }>("POST", "/admin/plans", body),
  adminGrant: (body: {
    email?: string;
    user_id?: number;
    plan: PlanId;
    days?: number;
    note?: string;
    parallel?: number;
    hours?: number;
  }) =>
    call<{ subscription_id: number; plan: PlanId }>(
      "POST",
      "/admin/subscriptions",
      body,
    ),
  adminCancelSubscription: (id: number) =>
    call<{ ok: boolean }>("DELETE", `/admin/subscriptions/${id}`),
  adminPayments: (f: { status?: string; user?: number; before?: number }) =>
    call<{ payments: Payment[]; income: number }>(
      "GET",
      `/admin/payments${query({ status: f.status, user: f.user, before: f.before })}`,
    ),
  adminReversePayment: (id: number) =>
    call<{ ok: boolean }>("POST", `/admin/payments/${id}/reverse`),
  adminCampaigns: (days: number) =>
    call<{ campaigns: Campaign[]; ready: boolean }>(
      "GET",
      `/admin/campaigns${query({ days })}`,
    ),
  adminCampaignSeries: (campaign: string, days: number) =>
    call<{ campaign: string; days: CampaignDay[]; ready: boolean }>(
      "GET",
      `/admin/campaigns/${encodeURIComponent(campaign)}/series${query({ days })}`,
    ),
  adminDiscounts: () =>
    call<{ discounts: Discount[] }>("GET", "/admin/discounts"),
  adminDiscountCreate: (body: {
    code: string;
    kind: DiscountKind;
    value: number;
    email?: string;
    max_users?: number;
    max_uses?: number;
    expires?: number;
    note?: string;
  }) => call<{ discount: Discount }>("POST", "/admin/discounts", body),
  adminDiscountSave: (
    id: number,
    body: Partial<{
      kind: DiscountKind;
      value: number;
      email: string;
      max_users: number;
      max_uses: number;
      expires: number;
      note: string;
      active: boolean;
    }>,
  ) => call<{ discount: Discount }>("PUT", `/admin/discounts/${id}`, body),
  adminDiscountDelete: (id: number) =>
    call<{ ok: boolean }>("DELETE", `/admin/discounts/${id}`),
  keys: () => call<{ keys: ApiKey[] }>("GET", "/keys"),
  createKey: (name: string) =>
    call<{ key: ApiKey; secret: string }>("POST", "/keys", { name }),
  revokeKey: (id: number) => call<{ ok: boolean }>("DELETE", `/keys/${id}`),
  myRequests: (before?: number) =>
    call<{ requests: ApiRequest[] }>(
      "GET",
      `/keys/requests${query({ before })}`,
    ),
  adminRequests: (f: RequestFilters) =>
    call<{ requests: ApiRequest[] }>(
      "GET",
      `/admin/requests${query({
        user: f.user,
        project: f.project,
        key: f.key,
        before: f.before,
      })}`,
    ),
};
