# Salam AI

A chat assistant for the Salam programming language, in Persian and right to left.

- `frontend/` is the web app served at <https://ai.salamlang.ir>: React and TypeScript, built with Rsbuild (Rspack and SWC), using the Shabnam font by Saber Rastikerdar.
- `backend/` is the API served at <https://ai-api.salamlang.ir>, written in Salam. It handles sign-up, sign-in, chats and messages, stores everything in MariaDB, and forwards questions to an assistant engine that runs privately next to it.

## Backend

```sh
salam build ai/backend/main.salam --output=salam-ai
```

or, from the repository root, `docker build -f ai/backend/Dockerfile .`. It is configured through environment variables:

| Variable                                                           | Meaning                                                                                                                                                                                                                                                                                                                                                                                                                                    | Default                                                               |
| ------------------------------------------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | --------------------------------------------------------------------- |
| `AI_PORT`, `AI_HOST`                                               | where the API listens                                                                                                                                                                                                                                                                                                                                                                                                                      | `8080`, `0.0.0.0`                                                     |
| `AI_DB_HOST`, `AI_DB_PORT`                                         | MariaDB server                                                                                                                                                                                                                                                                                                                                                                                                                             | `127.0.0.1`, `3306`                                                   |
| `AI_DB_NAME`, `AI_DB_USER`, `AI_DB_PASSWORD`                       | MariaDB database and account                                                                                                                                                                                                                                                                                                                                                                                                               | `salam_ai`, `salam_ai`, empty                                         |
| `AI_ENGINE_URL`                                                    | the private assistant engine                                                                                                                                                                                                                                                                                                                                                                                                               | `http://127.0.0.1:4096`                                               |
| `AI_ENGINE_USER`, `AI_ENGINE_PASSWORD`                             | basic auth for the engine, when set                                                                                                                                                                                                                                                                                                                                                                                                        | `salam`, empty                                                        |
| `AI_ENGINE_AGENT`                                                  | the engine profile to answer with                                                                                                                                                                                                                                                                                                                                                                                                          | `salam`                                                               |
| `AI_ENGINE_AGENT_DESKTOP`                                          | the engine profile for desktop agent chats; it needs the bridge MCP server (see below)                                                                                                                                                                                                                                                                                                                                                     | `salam-agent`                                                         |
| `AI_ENGINE_AGENT_RAW`                                              | the engine profile for API keys an admin took off the Salam prompt; give it no prompt of its own beyond a neutral line, and no tools except `salam_*`                                                                                                                                                                                                                                                                                      | `raw`                                                                 |
| `AI_ENGINE_AGENT_DESKTOP_RAW`                                      | the engine profile for a lifted account's desktop agent chat: the same tools as the desktop profile, but no Salam prompt of its own                                                                                                                                                                                                                                                                                                        | empty (falls back to `AI_ENGINE_AGENT_RAW`, then the desktop profile) |
| `AI_ENGINE_MODELS`                                                 | comma separated `provider/model` list in order of preference; when set, every new turn goes to the first model that is not resting, a failed model rests 2 min, then 5, 15, 60 min and 6 h on repeated failures, and one good answer clears it. `AI_ENGINE_FALLBACK_MODELS` is appended after it                                                                                                                                           | empty (the engine default model is used)                              |
| `AI_ENGINE_MODELS_FILE`                                            | path of a file with the same list (one model per line or comma separated), read again every 20 s so the list can change without restarting anything; when it has at least one model it replaces `AI_ENGINE_MODELS`. Models that cannot read images or PDFs (the engine reports this per model) are skipped for turns that carry an image or PDF, and screenshots from desktop tools are only sent when the model of that chat can see them | empty                                                                 |
| `AI_ENGINE_FALLBACK_MODELS`                                        | comma separated `provider/model` list tried in order when a turn fails before writing anything                                                                                                                                                                                                                                                                                                                                             | empty                                                                 |
| `AI_ENGINE_EFFORT_MODELS`                                          | comma separated `level=provider/model` pairs (levels `low`, `medium`, `high`) that answer a turn at that effort level instead of the profile's own model; server only                                                                                                                                                                                                                                                                      | empty                                                                 |
| `AI_ENGINE_EFFORT_VARIANTS`                                        | comma separated `level=variant` pairs, the engine's reasoning variant for that level (for example `high=high`); server only                                                                                                                                                                                                                                                                                                                | empty                                                                 |
| `AI_REDACT_WORDS`                                                  | comma separated words, in any letter case, kept out of reasoning, traces and sentences where the assistant describes itself; server only                                                                                                                                                                                                                                                                                                   | empty                                                                 |
| `AI_UPLOAD_DIR`                                                    | where attachments are written; mount a volume here                                                                                                                                                                                                                                                                                                                                                                                         | `/data/uploads`                                                       |
| `AI_STT_URL`                                                       | the private speech service; unset turns voice input off everywhere (see below)                                                                                                                                                                                                                                                                                                                                                             | empty                                                                 |
| `AI_STT_SECRET`                                                    | bearer token for the speech service, when it sets `STT_SECRET`                                                                                                                                                                                                                                                                                                                                                                             | empty                                                                 |
| `AI_STT_MAX_BYTES`                                                 | largest recording the API accepts                                                                                                                                                                                                                                                                                                                                                                                                          | `4194304`                                                             |
| `AI_STT_TIMEOUT_SECONDS`                                           | how long one conversion may take, queue included; keep it under the proxy timeouts                                                                                                                                                                                                                                                                                                                                                         | `90`                                                                  |
| `AI_STT_CONCURRENCY`                                               | conversions in flight from this API, across all users; more answer 503. Never more than the machine's processor count minus one, so a hung speech service cannot take every worker of the HTTP server                                                                                                                                                                                                                                      | `4`                                                                   |
| `AI_STT_HOURLY`, `AI_STT_SECONDS_HOURLY`                           | each user's conversions and seconds of audio per hour (0 turns a limit off)                                                                                                                                                                                                                                                                                                                                                                | `30`, `600`                                                           |
| `AI_STT_HEALTH_SECONDS`                                            | how long a look at the speech service's health is remembered                                                                                                                                                                                                                                                                                                                                                                               | `30`                                                                  |
| `AI_BRIDGE_SECRET`                                                 | bearer token the engine sends to `/bridge/mcp`; at least 16 characters                                                                                                                                                                                                                                                                                                                                                                     | empty (the bridge refuses every call)                                 |
| `AI_CUSTOM_MCP_BLOCKED_IPS`                                        | comma separated public addresses a custom MCP server may not point at, such as this server's own                                                                                                                                                                                                                                                                                                                                           |                                                                       |
| `AI_CUSTOM_MCP_ALLOW_LOCAL`                                        | `1` lets custom MCP servers use `http` and private addresses; for tests only                                                                                                                                                                                                                                                                                                                                                               | off                                                                   |
| `AI_ALLOWED_ORIGINS`                                               | comma separated origins allowed by CORS                                                                                                                                                                                                                                                                                                                                                                                                    | `https://ai.salamlang.ir,http://localhost:3000`                       |
| `AI_ADMIN_IDS`                                                     | comma separated account IDs that may open `/admin`; preferred over emails                                                                                                                                                                                                                                                                                                                                                                  | empty                                                                 |
| `AI_ADMIN_EMAILS`                                                  | comma separated emails that may open `/admin`; these emails can no longer be used to sign up, so add them only after the account exists                                                                                                                                                                                                                                                                                                    | empty                                                                 |
| `AI_ADMIN_ASSIST_KEY`                                              | API key the admin AI tab uses to ask the assistant; the tab answers 503 without it                                                                                                                                                                                                                                                                                                                                                         | empty                                                                 |
| `AI_ADMIN_ASSIST_URL`                                              | chat completions endpoint that key belongs to                                                                                                                                                                                                                                                                                                                                                                                              | the local stream port                                                 |
| `AI_OAUTH_ISSUER`                                                  | the public URL of this API, the OAuth issuer                                                                                                                                                                                                                                                                                                                                                                                               | `https://ai-api.salamlang.ir`                                         |
| `AI_APP_URL`                                                       | the web app, where people sign in and approve apps                                                                                                                                                                                                                                                                                                                                                                                         | `https://ai.salamlang.ir`                                             |
| `AI_OAUTH_RESOURCES`                                               | comma separated MCP server URIs tokens may be issued for                                                                                                                                                                                                                                                                                                                                                                                   | `https://mcp.salamlang.ir/mcp`                                        |
| `AI_RESOURCE_SECRET`                                               | shared with the MCP server for introspection and activity reports; at least 16 characters                                                                                                                                                                                                                                                                                                                                                  | empty (both endpoints refuse every call)                              |
| `AI_API_DAILY`                                                     | API requests per day on the free plan                                                                                                                                                                                                                                                                                                                                                                                                      | `60`                                                                  |
| `AI_CHAT_DAILY`                                                    | chat messages per day on the free plan                                                                                                                                                                                                                                                                                                                                                                                                     | `60`                                                                  |
| `AI_ZARINPAL_MERCHANT`, `AI_ZIBAL_MERCHANT`                        | the merchant IDs of the payment gateways; a gateway with no id is not offered                                                                                                                                                                                                                                                                                                                                                              | empty                                                                 |
| `AI_ZARINPAL_BASE`, `AI_ZIBAL_BASE`                                | where those gateways live, for a sandbox or the test mock                                                                                                                                                                                                                                                                                                                                                                                  | the real gateways                                                     |
| `AI_BILLING_CALLBACK`                                              | the public URL of this API, where the gateway sends the browser back                                                                                                                                                                                                                                                                                                                                                                       | `AI_OAUTH_ISSUER`                                                     |
| `AI_CDP_KEY`, `AI_CDP_SECRET`, `AI_CDP_BASE`                       | the CityDesign Pay API key, API secret and base URL; requests are signed with HMAC-SHA256 and the browser goes straight to the checkout page it returns and comes back to the app domain (`AI_APP_URL`, which must be a verified return domain), so no payment hop host is needed; with no key the gateway is not offered                                                                                                                  | empty, `https://pay.citydesign.ir`                                    |
| `AI_LEGACY_GATEWAYS`                                               | `1` offers Zarinpal and Zibal again next to CityDesign Pay; payments already started on them are still settled                                                                                                                                                                                                                                                                                                                             | off                                                                   |
| `AI_PAYMENT_URL`                                                   | a payment hop host (for example `https://payment.xspeed.ir`): checkout sends the browser to `<url>/billing/pay/<gateway>/<id>`, which redirects to the gateway, and the gateway returns to `<url>/billing/callback/<gateway>`; the host must proxy those two paths to this API                                                                                                                                                             | empty (the gateway is used directly)                                  |
| `AI_BILLING_SWEEP_SECONDS`                                         | how often to settle payments the gateway never returned from, and how long a payment may sit first                                                                                                                                                                                                                                                                                                                                         | `600`                                                                 |
| `AI_CLICKHOUSE_ADDR`                                               | the ClickHouse HTTP address (`host:port`) that marketing link visits, signups and payments are logged to; left empty, campaign tracking stays off and the admin campaigns tab reports "not connected"                                                                                                                                                                                                                                      | empty                                                                 |
| `AI_CLICKHOUSE_DB`, `AI_CLICKHOUSE_USER`, `AI_CLICKHOUSE_PASSWORD` | the ClickHouse database and credentials                                                                                                                                                                                                                                                                                                                                                                                                    | `salam_ai`, `default`, empty                                          |
| `AI_MEMORY_SOFT_MB`, `AI_MEMORY_HARD_MB`                           | restart to give memory back once past the first with nothing in flight, or past the second regardless                                                                                                                                                                                                                                                                                                                                      | `1200`, `2600`                                                        |
| `AI_MEMORY_TRIM_MB`                                                | once the process is this large, the memory watchdog (on while `AI_MEMORY_SOFT_MB` is above 0) hands freed memory back every 20 s; 0 turns it off.                                                                                                                                                                                                                                                                                          | `400`                                                                 |
| `AI_QUEUE_MAX`                                                     | how many messages one chat may keep waiting in its queue                                                                                                                                                                                                                                                                                                                                                                                   | `20`                                                                  |
| `AI_SHARE_DEFAULT_HOURS`                                           | how long a new collaborate link lives: 1, 24, 168 or 0 for never (view links never expire)                                                                                                                                                                                                                                                                                                                                                 | `24`                                                                  |
| `AI_SHARE_MAX_MESSAGES`                                            | default total message cap of a collaborate link, 0 for none (the owner can change it)                                                                                                                                                                                                                                                                                                                                                      | `100`                                                                 |
| `AI_SHARE_DAILY_MESSAGES`                                          | default messages per 24 hours for a collaborate link, 0 for none                                                                                                                                                                                                                                                                                                                                                                           | `50`                                                                  |
| `AI_SHARE_RATE_PER_MINUTE`                                         | guest sends per minute from one IP (three times that per link)                                                                                                                                                                                                                                                                                                                                                                             | `6`                                                                   |
| `AI_SHARE_READ_PER_MINUTE`                                         | shared page reads per minute from one IP (six times that per link)                                                                                                                                                                                                                                                                                                                                                                         | `90`                                                                  |
| `AI_SHARE_MAX_CHARS`                                               | longest message a guest may send, in characters                                                                                                                                                                                                                                                                                                                                                                                            | `2000`                                                                |
| `AI_CHAT_TURN_SECONDS`                                             | how long one web chat turn may run before it is stopped with a note to write "continue" (ceiling 43200)                                                                                                                                                                                                                                                                                                                                    | `600`                                                                 |
| `AI_AGENT_TURN_SECONDS`                                            | the same for a desktop agent turn (ceiling 43200)                                                                                                                                                                                                                                                                                                                                                                                          | `3600`                                                                |
| `AI_UNLIMITED_TURN_SECONDS`                                        | the same for accounts on an uncapped plan (no daily or weekly limits), chat and agent; never below the normal turn time (default 1800, ceiling 43200)                                                                                                                                                                                                                                                                                      | `43200`                                                               |
| `AI_BRIDGE_CALL_SECONDS`                                           | how long one tool call on the user's computer may take to answer                                                                                                                                                                                                                                                                                                                                                                           | `600`                                                                 |
| `AI_API_ANSWER_SECONDS`                                            | how long one API answer may take before it is cut off                                                                                                                                                                                                                                                                                                                                                                                      | `3600`                                                                |
| `AI_CHAT_MEMORY`                                                   | `off` stops remembering chats and recalling them                                                                                                                                                                                                                                                                                                                                                                                           | `on`                                                                  |
| `AI_CHAT_MEMORY_IDLE_SECONDS`                                      | how long a chat stays quiet before its new turns are summarized, so a quick back and forth costs one pass                                                                                                                                                                                                                                                                                                                                  | `60`                                                                  |
| `AI_CHAT_MEMORY_DAYS`                                              | how far back chats are picked up, which also bounds the first pass over old chats after an upgrade                                                                                                                                                                                                                                                                                                                                         | `30`                                                                  |
| `AI_CHAT_MEMORY_PAUSE_SECONDS`                                     | the pause between memory passes; they run one at a time                                                                                                                                                                                                                                                                                                                                                                                    | `10`                                                                  |
| `AI_IMPORT_DIR`                                                    | where uploaded ChatGPT exports are kept; mount a private volume here and never serve it                                                                                                                                                                                                                                                                                                                                                    | `/data/imports`                                                       |
| `AI_CHATGPT_IMPORT`                                                | `off` turns the ChatGPT import routes and worker off                                                                                                                                                                                                                                                                                                                                                                                       | `on`                                                                  |
| `AI_API_START_SECONDS`                                             | how long the engine may stay quiet, before it starts an API answer or in the middle of one, before the turn is given up                                                                                                                                                                                                                                                                                                                    | `180`                                                                 |
| `AI_TELEGRAM_TOKEN`                                                | the Telegram bot token from BotFather; empty switches the bot off. Keep it in the server's env file, never in the repository                                                                                                                                                                                                                                                                                                               | empty                                                                 |
| `AI_TELEGRAM_GUEST_LIMIT`                                          | messages a Telegram guest may send before being asked to sign in                                                                                                                                                                                                                                                                                                                                                                           | `15`                                                                  |
| `AI_TELEGRAM_API`                                                  | where the Bot API lives, for the test mock                                                                                                                                                                                                                                                                                                                                                                                                 | `https://api.telegram.org`                                            |
| `AI_SANDBOX_URL`, `AI_SANDBOX_SECRET`                              | the sandbox manager (see `sandbox/`) and its bearer token; without them chats have no command sandbox                                                                                                                                                                                                                                                                                                                                      | empty                                                                 |
| `AI_SECRET_KEY`                                                    | key that encrypts GitHub and Figma tokens at rest; at least 16 characters, falls back to `AI_BRIDGE_SECRET`                                                                                                                                                                                                                                                                                                                                | `AI_BRIDGE_SECRET`                                                    |
| `AI_GITHUB_CLIENT_ID`, `AI_GITHUB_CLIENT_SECRET`                   | a GitHub OAuth app (callback `AI_OAUTH_ISSUER/integrations/github/callback`) for "Sign in with GitHub"; tokens can be pasted without it                                                                                                                                                                                                                                                                                                    | empty                                                                 |
| `AI_FIGMA_CLIENT_ID`, `AI_FIGMA_CLIENT_SECRET`, `AI_FIGMA_SCOPES`  | the same for Figma (callback `.../integrations/figma/callback`)                                                                                                                                                                                                                                                                                                                                                                            | empty                                                                 |
| `AI_GITHUB_SCOPES`                                                 | the classic OAuth scopes the "Connect with GitHub" flow asks for (space separated); the default is everything except `delete_repo` and `delete:packages`                                                                                                                                                                                                                                                                                   | see `cloud.salam`                                                     |
| `AI_GITHUB_MCP_URL`                                                | the remote GitHub MCP endpoint used by `github_mcp`                                                                                                                                                                                                                                                                                                                                                                                        | `https://api.githubcopilot.com/mcp/`                                  |
| `AI_GITHUB_MCP`                                                    | `0` turns `github_mcp` off for every account                                                                                                                                                                                                                                                                                                                                                                                               | on                                                                    |
| `AI_GITHUB_APP_CLIENT_ID`, `AI_GITHUB_APP_CLIENT_SECRET`           | a GitHub App (not an OAuth App) used side by side with the OAuth App; both callbacks are `AI_APP_URL/auth/callback/github`                                                                                                                                                                                                                                                                                                                 | empty                                                                 |
| `AI_GITHUB_APP_FOR`                                                | which flows use the GitHub App: `signin`, `connect` or `signin,connect`; a flow not listed keeps the OAuth App; ignored until the App id and secret are set                                                                                                                                                                                                                                                                                | empty                                                                 |
| `AI_GITHUB_WEBHOOK_SECRET`                                         | secret of the GitHub App webhook (`/auth/webhook/github`); every delivery is checked against `X-Hub-Signature-256`; unset means the route answers 503                                                                                                                                                                                                                                                                                      | empty                                                                 |
| `AI_GOOGLE_CLIENT_ID`, `AI_GOOGLE_CLIENT_SECRET`                   | the Google OAuth web client for "Continue with Google"; see [Sign in with Google](#sign-in-with-google)                                                                                                                                                                                                                                                                                                                                    | empty                                                                 |
| `AI_GOOGLE_REDIRECT_URI`                                           | the redirect URI registered at Google                                                                                                                                                                                                                                                                                                                                                                                                      | `AI_APP_URL/auth/callback/google`                                     |
| `AI_GOOGLE_AUTH_URL`, `AI_GOOGLE_TOKEN_URL`                        | Google's endpoints, for the test mock; the token URL must be HTTPS unless it is local                                                                                                                                                                                                                                                                                                                                                      | the real services                                                     |
| `AI_GITHUB_API`, `AI_GITHUB_WEB`, `AI_FIGMA_API`, `AI_FIGMA_WEB`   | where those services live, for the test mock                                                                                                                                                                                                                                                                                                                                                                                               | the real services                                                     |
| `AI_FIGMA_MCP_URL`                                                 | the remote Figma MCP endpoint, for the test mock; setting it also turns the Figma MCP card on                                                                                                                                                                                                                                                                                                                                              | `https://mcp.figma.com/mcp`                                           |
| `AI_FIGMA_MCP_ENABLED`                                             | `1` turns the Figma MCP card on once Figma has approved Salam AI's client name for dynamic client registration; before that every registration answers 403                                                                                                                                                                                                                                                                                 | off                                                                   |

The API keeps a stream open for as long as an answer takes, so give the
container room: it ran into a 512 MB limit in production and was killed by the
kernel mid-stream. A request that was in flight when the process died is marked
`lost` in the request log, and the service says so in its log on the next start.

The tables are created on start. Passwords are stored as PBKDF2-SHA256 hashes, and sign-in returns a random bearer token whose SHA-256 is kept in `sessions` for 30 days.

Messages can carry up to six attachments (12 MB together). Each file is checked by its content, not only its name: images (PNG, JPEG, GIF, WebP, up to 5 MB) go to the model as image parts and are accepted only while the configured model reports image input; PDF the same way for PDF input. Text and source files (up to 256 KB, no NUL bytes) are read on the server and added to the prompt as `<attached_file>` blocks, so they work with any model. A message longer than 12000 bytes (the cap counts UTF-8 bytes, so Persian text reaches it at about 6000 characters) is not refused: the web app turns the pasted text into one or more `.txt` attachments before sending, and a client that sends it as text gets a `pasted-message.txt` attachment from the API. A ZIP (up to 10 MB) is unpacked on the server and only its text files are used. RAR, 7z, tar and other binaries are refused with a message. Every request from the app carries `X-Salam-Client: web` or `agent` and, from the desktop app, `X-Salam-Version`. Sessions keep both, plus the IP and the last time they were used (updated at most once a minute), so the admin can tell web from agent sign-ins and see which agent version each user runs. The desktop app also sends `X-Salam-OS` (`windows`, `macos`, `linux` or `other`), `X-Salam-OS-Version` (for example `Windows 11 (build 22631)`) and `X-Salam-Arch`, kept on the session. `GET /admin/platforms?days=N` gives the share of sessions per system: agent sessions by their OS, Telegram bot users (linked and guests) as `telegram`, and everything else (browser sessions, the site chatbot, agents that sent no OS) as `unknown`. A session has a numeric `id` for the admin; its token is never shown. The admin session list also gives a `device` object for every session, read from the raw user agent, the optional client hints and what the agent reported, never from a guess in the browser (see "Session devices" below).

Every upload is written to disk under `AI_UPLOAD_DIR` (default `/data/uploads`, a host volume on the server) as `yyyy/mm/yyyymmdd-hhmmss-<uuid>.<ext>`, a name the server makes up, so a filename from the browser never becomes a path. `message_files` keeps only the path and the details (owner, chat, kind, size, and for a ZIP the files it used). Rows go with their chat; the files stay on disk. A fallback retry resends the attachments. Admins see every upload at `GET /admin/files` (`?user=`, `?kind=`, `?offset=`), download one with `GET /admin/files/:id`, and the users list counts each account's images and files. The `/chats/:id/messages` route needs `client_max_body_size 20m` in nginx.

The `browser` tool drives a headless Chromium: Salam Agent runs the user's own Chrome,
Edge, Chromium or Brave with a fresh profile, and a cloud chat runs `sandbox/image/browser.mjs`
inside its sandbox. It opens pages (local dev servers included), clicks, types, scrolls,
runs scripts, reads the page text and the console, and takes JPEG screenshots. A screenshot
goes back to the model as an MCP image when the engine model takes images (otherwise the
model is told to judge the page by its text and console), is stored with the call
(`bridge_calls.image`) and is shown in the chat; `GET /chats/:id/calls/:cid/image` returns
it as `{mime, data}`.

Every desktop tool call is also recorded in `bridge_calls`: the chat and assistant message it belongs to, the tool, its arguments (with the session token removed), the preview shown in the app, the full output and the final state. `GET /chats/:id` returns them as `calls`, in the order they ran, so reopening a chat shows the same text and command boxes as the live turn. Rows are deleted with their chat.

The API:

| Method and path                                                                                | Purpose                                                                                                                                                                                                                                                                                                                                                     |
| ---------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `POST /auth/register`, `POST /auth/login`                                                      | `{name?, email, password}` gives `{token, user}`                                                                                                                                                                                                                                                                                                            |
| `POST /auth/logout`, `GET /me`                                                                 | end the session, read the signed-in user                                                                                                                                                                                                                                                                                                                    |
| `GET /chats`, `POST /chats`                                                                    | list or start chats                                                                                                                                                                                                                                                                                                                                         |
| `GET /chats/:id`, `PATCH /chats/:id`, `DELETE /chats/:id`                                      | read with messages and recorded agent calls, rename, delete                                                                                                                                                                                                                                                                                                 |
| `POST /chats/:id/messages`                                                                     | `{text, files?, effort?}` starts an answer and returns the pending assistant message; `files` is `[{name, data}]` in base64, `effort` is `low`, `medium` (default) or `high`                                                                                                                                                                                |
| `GET /capabilities`                                                                            | what can be attached right now: images and PDF follow the engine model's own input capabilities, plus the text extensions and size limits                                                                                                                                                                                                                   |
| `GET /mcp-servers`, `POST /mcp-servers`, `PATCH` and `DELETE /mcp-servers/:id`                 | the user's own MCP servers                                                                                                                                                                                                                                                                                                                                  |
| `GET /chats/:id/files/:fid`                                                                    | one attached file as `{name, kind, mime, data}`                                                                                                                                                                                                                                                                                                             |
| `GET /chats/:id/messages/:mid`                                                                 | the answer so far: `{body, status, phase}`; poll until `status` is not `pending`                                                                                                                                                                                                                                                                            |
| `POST /chats/:id/stop`                                                                         | stop the answer being written                                                                                                                                                                                                                                                                                                                               |
| `GET /chats/:id/queue`, `POST /chats/:id/queue`                                                | the messages waiting in the chat's queue; add one (`{text, files?, project?}` like a normal message) while an answer runs                                                                                                                                                                                                                                   |
| `DELETE /chats/:id/queue/:qid`, `DELETE /chats/:id/queue`                                      | remove one waiting message, or clear the queue                                                                                                                                                                                                                                                                                                              |
| `POST /chats/:id/queue/:qid/now`                                                               | run this waiting message immediately: the running answer is stopped (what it wrote is kept) and this one starts                                                                                                                                                                                                                                             |
| `GET /bridge/devices`, `POST /bridge/devices`, `DELETE /bridge/devices/:id`                    | list, register (`{name, os}` gives `{device, secret}`) or remove Salam Agent installs                                                                                                                                                                                                                                                                       |
| `GET /plans`                                                                                   | the four plans, with prices and limits, and the gateways that are on                                                                                                                                                                                                                                                                                        |
| `GET /billing/subscription`, `GET /billing/payments`                                           | the signed-in account's plan with this hour's usage, and its payments                                                                                                                                                                                                                                                                                       |
| `GET /usage`                                                                                   | the signed-in account's own usage: today, week, month, last month and all time, plus per day, per source, per API key and per project                                                                                                                                                                                                                       |
| `POST /billing/checkout`                                                                       | `{plan, gateway}` gives `{url}` to send the browser to                                                                                                                                                                                                                                                                                                      |
| `GET /billing/callback/:gateway`                                                               | where the gateway returns; it verifies, activates and redirects to the app                                                                                                                                                                                                                                                                                  |
| `GET /apps`, `DELETE /apps/:id`, `GET /apps/:id/events`                                        | the signed-in user's connected apps, disconnecting one, and its recorded calls                                                                                                                                                                                                                                                                              |
| `POST /speech/transcribe`                                                                      | turns a recording into text for the signed-in user, when voice input is on (see Voice input)                                                                                                                                                                                                                                                                |
| `GET /admin/summary`, `/admin/users`, `/admin/events`, `/admin/apps`, `DELETE /admin/apps/:id` | usage across all accounts, for `AI_ADMIN_EMAILS` only                                                                                                                                                                                                                                                                                                       |
| `POST /admin/assistant`                                                                        | admins only; turns a question into SQL, runs it read-only and returns text and result parts. The model gets the question, the table layout and the live plan list with the billing rules, never other rows. `sqlguard.salam` refuses anything but one SELECT and keeps secret columns unreadable; a new table or column must be described in `schema.salam` |
| `POST /admin/assistant/run`                                                                    | admins only; runs up to 16 queries under the same guard without asking the model (pinned dashboard, refresh and edited SQL)                                                                                                                                                                                                                                 |
| `GET /admin/registrations`                                                                     | course sign-ups from the site with the browser and device of each, filtered by `?role=`, `?province=`, `?heard=` and `?q=`, 50 per page or every match with `?all=1`, with student and teacher counts grouped by `?group=`                                                                                                                                  |
| `GET /admin/subscriptions`, `POST /admin/subscriptions`, `DELETE /admin/subscriptions/:id`     | every live subscription (`?latest=1` for the last one of each account), giving a plan away, taking one back                                                                                                                                                                                                                                                 |
| `GET /admin/payments`                                                                          | every payment, with `?status=` and `?user=`                                                                                                                                                                                                                                                                                                                 |
| `GET /admin/users/:id/chats`, `GET /admin/chats/:id`                                           | a user's chats, and one chat with its owner, messages and desktop calls (the `/admin/chats/<id>` page)                                                                                                                                                                                                                                                      |
| `GET /admin/sessions`, `DELETE /admin/sessions/:id`, `DELETE /admin/users/:id/sessions`        | signed-in sessions (`?user=`, `?client=web\|agent`) with IP, browser, web or agent and the agent's version; closing one or all of a user's sessions signs them out on their next request (the app re-checks every minute and on focus)                                                                                                                      |
| `GET /admin/files`, `GET /admin/files/:id`                                                     | every uploaded file with its owner and path, and one file's bytes as base64                                                                                                                                                                                                                                                                                 |
| `GET /admin/keys`, `PATCH /admin/keys/:id`                                                     | every API key with its owner and behavior (`?user=`, `?custom=1`, `?active=1`, `?before=`), and changing one key's `{salam_prompt, salam_tools, system_prompt, forward}`; the list also says whether the engine has the plain profile (`plain_ready`)                                                                                                       |
| `GET /admin/messages/:id/trace`                                                                | the whole turn behind an answer, in order: prompts, reasoning, every tool call with full input and output                                                                                                                                                                                                                                                   |

### Site registration

The `/register/` page of both sites posts to `POST /registrations`, which needs no account. Teachers and students are stored in the `registrations` table. A student gives a full birth date, a teacher gives a birth year, an email address, teaching experience and an optional introduction. `birth_year` is kept in the calendar the form used (`calendar` is `jalali` or `gregorian`) and `birth_year_gregorian` is comparable across both. Province and city are stored in Persian. `heard_from` is optional and records how the person found Salam: `friend`, `internet`, `social` or `kashan_park`. The same name, role and mobile number are accepted once, so a family can share a number.

`AI_REGISTER_ORIGINS` lists the sites allowed by CORS (default: both sites) and `AI_REGISTER_PER_IP` is how many registrations one address may make in an hour (default `20`).

```sql
SELECT * FROM registrations WHERE role = 'teacher' ORDER BY id DESC;
```

### Images in the API

Both formats take images, in normal and in forwarding mode:

```json
{ "type": "image_url", "image_url": { "url": "data:image/png;base64,..." } }
```

```json
{
  "type": "image",
  "source": { "type": "base64", "media_type": "image/png", "data": "..." }
}
```

- The conversation is sent as one turn, so the images of earlier turns, and the
  images inside a `tool_result`, are attached to it. Each one is marked in the
  text where it stood, as `[attached image-1.png]`, which is also what the
  request log keeps in place of the picture. An image whose turn was left out to
  fit the 1 MB limit is left out too.
- The checks are those of chat attachments: PNG, JPEG, GIF or WebP by content,
  5 MB each. The newest turn (everything after the last assistant message, tool
  results included) is refused with a 400 when it has more than 12 MB of images,
  more than 20, or more than 6 in one message.
- A long conversation is never refused for the images it already carries. The
  request as a whole sends at most 20 images and 12 MB: the newest are kept and
  the older ones are replaced, oldest first, by `[an earlier image was left out
for size]`. An earlier image that cannot be used (bad data, a remote URL, a
  model that takes no images) becomes `[an earlier image was left out because it
cannot be used]`.
- Remote `http(s)` URLs are not fetched.
- Nothing is dropped silently: in the newest turn, a model that takes no images,
  bad data, a URL, a PDF or an audio or file part is a 400 that says so. In an
  earlier turn the same part is replaced by a note, `[an earlier attachment was
left out because it cannot be used]`, so one such part does not block the rest
  of the conversation.
- The proxy in front of `/chat/completions` and `/v1/messages` needs a body
  limit of 20 MB (`client_max_body_size 20m` in nginx).

### Voice input

The composer can record from the microphone, turn the speech into text and put that
text into the message box for the user to review. Nothing is sent by itself, and the
text then takes the normal message path. The Salam Agent desktop app does not show the
button yet.

Speech runs in `ai/stt/`, a separate small service, because the API cannot hold a model
in memory. The API proxies to it over the internal network. Without `AI_STT_URL` the
button stays hidden, `GET /capabilities` says `"speech": false` and the route answers
`503 speech_off`. The same happens to the button while the service is unreachable or
offers no language, so `/capabilities` looks at its health at most once every
`AI_STT_HEALTH_SECONDS`.

- `POST /speech/transcribe?lang=fa|en` takes the raw recording with an `audio/*`
  content type, from signed-in users only. The API checks the container by its first
  bytes (WebM, Ogg, MP4, MP3, FLAC or WAV), and the service decodes it to be sure and to
  measure its length. The answer is `{text, language, seconds}`. Browsers record WebM,
  Ogg or MP4; MP3, FLAC and WAV exist for files sent through the Telegram bot. Each
  container has its demuxer pinned and a short codec list (Opus, Vorbis, AAC, MP3, FLAC
  and plain PCM), and the size and running length caps apply to all of them.
- Audio stays in memory for the length of the request, on both sides, and transcripts
  are never logged or stored. `speech_usage` keeps only who, when and how many seconds,
  for the hourly limits; rows older than an hour are removed on the user's next upload.
- The proxy in front of this route needs a body limit above `AI_STT_MAX_BYTES` and a read
  timeout above `AI_STT_TIMEOUT_SECONDS`.

The service is configured through its own environment. No model ships in this
repository: mount them read only and point these variables at them.

| Variable                                        | Meaning                                                                            | Default                  |
| ----------------------------------------------- | ---------------------------------------------------------------------------------- | ------------------------ |
| `STT_MODEL_FA`, `STT_MODEL_EN`                  | model path per language; a language with no model is not offered                   | empty                    |
| `STT_ENGINE`, `STT_ENGINE_FA`, `STT_ENGINE_EN`  | `module:factory` of the engine, for all languages or one (see `engines.py`)        | `engines:SegmentEngine`  |
| `STT_RUNTIME`                                   | `module:Class` of the runtime `SegmentEngine` loads                                | empty                    |
| `STT_LOAD_OPTIONS`, `STT_RUN_OPTIONS`           | JSON keyword arguments for the runtime's constructor and its transcribe call       | empty                    |
| `STT_SPLIT_SECONDS`                             | decode long clips in pieces of at most this length, for models that stop early     | `0`, off                 |
| `STT_MAX_SECONDS`, `STT_MAX_BYTES`              | longest and largest recording; the app shows and enforces what the service reports | `120`, `4194304`         |
| `STT_CONCURRENCY`, `STT_QUEUE`                  | conversions at once and how many may wait; more answer `503 busy`                  | `1`, `2`                 |
| `STT_QUEUE_WAIT_SECONDS`, `STT_TIMEOUT_SECONDS` | longest wait in the queue and longest conversion                                   | `20`, `80`               |
| `STT_MAX_LOADED`, `STT_PRELOAD`                 | models kept in memory at once, and a language to load at start                     | `2`, empty               |
| `STT_SECRET`, `STT_HOST`, `STT_PORT`            | optional bearer token and where to listen                                          | empty, `0.0.0.0`, `8090` |

The Docker build takes the runtime's packages as a build argument, `STT_PIP_PACKAGES`.
`python bench.py --model DIR --audio DIR --language fa --refs refs.tsv` measures one model:
real-time factor, peak memory and, with references, word and character error rates.
`python -m unittest test_service` tests the service without a model.

### Speech to text with an API key

`POST /audio/transcriptions` is the OpenAI transcription call, so an OpenAI client
works by changing its base URL:

```sh
curl https://ai-api.salamlang.ir/audio/transcriptions \
  -H "Authorization: Bearer $SALAM_API_KEY" \
  -F model=salam \
  -F language=fa \
  -F file=@voice.ogg
```

```json
{ "text": "..." }
```

- The body is `multipart/form-data` with the recording in `file`: Ogg (Opus or
  Vorbis), WebM, MP4, MP3, FLAC or WAV, told apart by content. `model` is not read.
- `language` is `fa` or `en`. Without it Persian is used, since the speech service
  does not detect the language. `response_format` is `json` (default) or `text`.
- The size and length limits and the hourly allowance are those of voice input,
  counted on the key's owner and shared with the web app.
- Errors use the OpenAI format: 400 (no file, not audio, language, format), 401
  (bad key), 413 (too large or too long), 429 (allowance used, or a conversion
  still running), 503 (speech off, busy or unreachable) and 504 (timed out).
- Recordings are not stored or logged, and the transcript is not written to the
  request log.
- The route is served by the main listener (`AI_PORT`), under the `/v1`, `/openai`,
  `/openai/v1` and `/api/v1` prefixes too. A proxy that sends those prefixes to the
  streaming listener has to send `.../audio/transcriptions` to the main one, and it
  needs a body limit above `AI_STT_MAX_BYTES` (`client_max_body_size 6m` for the
  default 4 MB) and a read timeout above `AI_STT_TIMEOUT_SECONDS`.

### Answer style and effort levels

Every chat turn (site, Salam Agent, Telegram and the site guest chat) gets an
`<answer_style>` block after the Salam policy: replies fit the question, a greeting
gets one line, and detail comes only when it is needed or asked for. The block also
carries today's date and tells the assistant to use the web tools for anything that
may have changed since it was trained.

Each message can ask for an effort level. `low` asks for a quick answer with at most
two tool calls, `high` asks the assistant to work step by step and check its result
(recompute math, compile and run code, confirm facts). The level is stored on the user
message (`messages.effort`, also on queued messages) and shown next to it. The operator
can give each level its own model and reasoning variant with `AI_ENGINE_EFFORT_MODELS`
and `AI_ENGINE_EFFORT_VARIANTS`; without them only the instructions change. The site and
Salam Agent pick the level next to the send button, Telegram uses `/effort` (sticky per
Telegram account), and the OpenAI-compatible API reads `reasoning_effort`.

### Message queue

A chat can hold up to `AI_QUEUE_MAX` messages that wait for the answer in progress.
They are stored in `chat_queue` (with their attachments in `chat_queue_files`) and
run on the server, not in the browser: a background worker looks at every chat with
waiting messages once a second, marks a finished answer done, and sends the next
message as soon as the chat is free. So closing the browser or switching off the
laptop does not stop the queue, and neither does an answer nobody is watching.

- Messages run in the order they were queued, one at a time per chat. Each one is
  a normal turn: it counts against the plan's hourly message limit (a limited chat
  keeps waiting and tries again) and a failed turn does not stop the ones after it.
- A direct `POST /chats/:id/messages` is refused with 409 while the chat is busy or
  its queue is not empty, so nothing jumps the line.
- Run now (`POST /chats/:id/queue/:qid/now`) moves the message to the front, stops the
  running answer as Stop does, and starts it. Stop on its own ends the running answer
  and lets the next queued message start.
- Desktop agent chats queue the same way, but their tools run on the user's computer,
  so the queue only moves while Salam Agent is online there. Cloud sandbox chats keep
  going on the server.

`node ai/backend/tests/queue_flow.mjs` tests it against a running API and the engine mock.

### Projects

The web app and Salam Agent open on projects, not on a chat. A project has a
name, a short description, a color and an icon, and it keeps one job's chats
together. Chats that belong to no project live in **Others**, which is where a
quick, temporary chat goes.

| Method and path                     | Purpose                                                             |
| ----------------------------------- | ------------------------------------------------------------------- |
| `GET /projects`                     | the signed-in user's projects, with chat and live counts            |
| `POST /projects`                    | create one from `name`, optional `description`, `color` and `emoji` |
| `PATCH /projects/:id`               | change those fields                                                 |
| `DELETE /projects/:id`              | remove the project; its chats are kept and moved to Others          |
| `GET /chats?project=<id>`           | only that project's chats (`project=none` for Others)               |
| `POST /chats`                       | `project_id` starts the chat inside a project                       |
| `PATCH /chats/:id/project`          | move a chat to a project, or to Others with an empty `project_id`   |
| `GET/POST /projects/:id/members`    | list members; share by `email` (auto-accepted, no invite step)      |
| `DELETE /projects/:id/members/:uid` | owner removes a member, or a member leaves                          |

- A project belongs to its creator. It can be shared with other Salam AI
  accounts by email, from the create dialog (`share_with`, comma separated) or
  from Edit project. Sharing is accepted automatically: the invited user sees
  the project, its chats and its memory at once, and can open and continue
  those chats and start new ones in it. A member cannot edit, delete or
  re-share the project, move or delete another member's chats, or send in a
  chat tied to the creator's own computer or cloud sandbox (they can start
  their own chat in the same project instead). Every message is charged to
  whoever sent it (`messages.sender_user_id`), never to the project creator,
  and the project's memory is recalled for every member's turns. Each project
  carries a `role` (`owner` or `member`); each chat carries `mine`.
- A chat in a project carries the project's name and description to the
  assistant as a `<project_context>` block, once per chat and again only when
  the project changes. It is the same idea as the desktop `project_instructions`
  block, for the work that has no folder.
- The chat list in the app is filtered by the open space, and the project picker
  in the chat header moves the current chat without leaving it.
- Deleting a project is not deleting its work: the chats stay, they only lose
  the project label.

`node ai/backend/tests/projects_flow.mjs` tests all of it against a running API;
it needs no assistant engine.

### Sharing a chat

The owner opens Share in the chat header and makes a view link or a collaborate link
(`https://ai.salamlang.ir/s/<token>`). View lets anyone read the chat live. Collaborate
also lets them send messages; each one is answered by the assistant and counts against
the owner's plan, so the owner can stop it at any moment, cap it, set how long it
lives and see who used it. Chats bound to the owner's computer or to the cloud sandbox
only get view links, and those hide tool details. Tokens are stored as SHA-256 hashes
and, when `AI_SECRET_KEY` is set, a sealed copy so the owner can copy the link again.
Design, threat model, API and schema: `docs/design/SHARING.md`. The static host must
serve `index.html` for `/s/<token>`.

`node ai/backend/tests/share_flow.mjs` tests it against a running API and the engine
mock; `SHARE_SQL` (a `mariadb` command line) also runs the expiry by clock check.
`salam run ai/backend/tests/share_test.salam --backend=vm` tests the pure helpers.

### Voice messages in the Telegram bot

The bot understands voice notes, audio files (mp3, m4a, ogg, flac, wav sent as audio or
as a document), video notes and videos by turning the speech into text with the same
service and the same code path as the site's voice button (`Transcribe` in
`speech.salam`), and then answering that text like a typed message.

- **When it works.** Exactly when voice input works on the site: `AI_STT_URL` is set and
  the service passed its health check (the one behind `speech` in `GET /capabilities`,
  cached for `AI_STT_HEALTH_SECONDS`). Otherwise the bot replies once, in the user's
  language, that voice messages are not available right now and to send text. It never
  stays silent and never fetches the file in that case.
- **Language.** The bot's own language for that user: the `/lang` choice (stored per
  Telegram account), which starts from the Telegram `language_code` (Persian when it is
  missing or `fa`, otherwise English). A caption of `en`, `/en`, `fa` or `/fa` on the
  voice message overrides it for that message. One conversion per message.
- **What the user sees.** A reply to the voice message with `I heard: "..."` (Persian
  `شنیدم: «...»`) so recognition mistakes are visible, then the normal answer to that
  text. Silence gives a short "nothing could be recognised" message; for audio files
  and documents it adds that only speech is converted and song lyrics may be missed.
  The text passed on is cut at 4000 bytes (2000 for guests).
- **Limits.** Linked users share the website's allowance (`AI_STT_HOURLY`,
  `AI_STT_SECONDS_HOURLY`, rows in `speech_usage`). Guests get a third of both (at least
  3 conversions and 60 seconds an hour), counted per Telegram id in
  `telegram_speech_usage`, and see the sign in button when it runs out. The global slots
  (`AI_STT_CONCURRENCY`), one conversion per person at a time and the refund when the
  service is unreachable or busy are the same as on the site. A conversion that reached
  the service and failed is not refunded, as on the site.
- **Before downloading.** `file_size` and `duration` from the update are checked against
  what the service reports (`max_bytes`, `max_seconds`, never above Telegram's 20 MB
  bot limit); then `getFile` is called, its `file_size` is checked again, and
  `file_path` must be plain letters, digits and `-_./` without `..`, a leading slash or
  `//`. The download keeps a hard byte cap, ignores a body that is longer than it was
  declared, has a 30 second overall deadline and a 15 second idle timeout, and lives in
  memory only. Neither audio nor transcripts are stored beyond the chat message the text
  becomes, and neither the transcript nor the file URL (which contains the bot token) is
  logged.
- **Chats.** Private chats only, like text; voice sent in a group is ignored.

### Telegram bot

The API runs the Telegram bot itself (`telegram.salam`): it long-polls `getUpdates`,
so no webhook or public route is needed, only an outgoing HTTPS connection. Set
`AI_TELEGRAM_TOKEN` and restart; the bot clears any webhook, registers its commands
in Persian and English and starts answering.

- **Guest mode.** Anyone who writes to the bot is a guest, like the chat on the
  site: up to `AI_TELEGRAM_GUEST_LIMIT` messages, stored in `guest_sessions`.
  `/login` (or the button under the welcome and limit messages) sends a one-time
  link to `https://ai.salamlang.ir/telegram?code=...`, valid for 15 minutes.
- **Signing in.** The page shows which Telegram account asked, asks the person to
  sign in or sign up, and then to confirm. Only then is `telegram_links` written and
  the bot tells the person in Telegram. From then on the bot talks as that account:
  chats are normal `chats` rows (`source = 'telegram'`), so the site history and
  the Telegram history are the same, plan limits apply, and memory sees them.
  `/chats` lists the account's recent chats with buttons to continue any of them,
  `/new` starts another, `/logout` disconnects.
- **From the site.** Connections shows the linked Telegram accounts and makes a
  `t.me/<bot>?start=link_<code>` link; the bot asks for a tap before linking.
- Answers stream into the chat by editing one message; Markdown becomes Telegram
  HTML (`tgmd.salam`), long answers are split on line boundaries and code fences
  are kept balanced. Private chats only. At most 5 Telegram accounts per Salam
  account. Voice messages and audio files are converted to text first (see Voice
  messages in the Telegram bot above).
- **Files from the user.** A linked user can send photos and documents, alone or as an
  album (up to 10 items, 12 MB together); an album is one message with one answer.
  Images, text, code and ZIP files reach the model as they do from the site, the files
  are stored and listed in the chat history, and in a cloud chat every file, whatever
  its type, is also saved in the sandbox under `/work/uploads`. There, an audio or video
  file sent with a caption, or several together, is a file to work on and is not
  transcribed. In a chat without a
  sandbox only the types the site accepts work. Guests are asked to sign in.
- **Files to the user.** The assistant calls `send_file` with a path in the sandbox and
  the file arrives in the same Telegram chat as a document (20 MB each, 10 per answer).
  The API reads it from the sandbox and uploads it itself, so the bot token never enters
  the sandbox. The tool only works while an answer to a Telegram message is being
  written.

| Method and path            | Purpose                                                |
| -------------------------- | ------------------------------------------------------ |
| `GET /telegram/link/:code` | who asked to connect (public, so the page can show it) |
| `POST /telegram/link`      | `{code}` with a bearer token confirms the link         |
| `GET /telegram`            | the linked accounts and whether the bot is on          |
| `POST /telegram/code`      | a `t.me` link that starts a link from the site         |
| `DELETE /telegram/:id`     | disconnect one Telegram account                        |

`node ai/backend/tests/telegram_flow.mjs` tests it against a running API with
`ai/backend/tests/telegram_mock.mjs` standing in for Telegram (`AI_TELEGRAM_API`)
(`SECTION=files` or `SECTION=voice` runs only that part);
`salam run ai/backend/tests/tgmd_test.salam --backend=vm` tests the Markdown converter, and
`salam run ai/backend/tests/policy_test.salam --backend=vm` tests the language detection of the Salam-only rule.

After the compiler check, a finished answer also goes through a practice check (`Practice` in `policy.salam`). It sends the answer back once, as `<practice_check>`, when a Salam block hand-writes a hex or decimal parser that `conv` already has, or when the identifiers a block declares are in the wrong language for it (English names in Persian code, Persian names in English code; functions, parameters, struct fields, enum members, generic parameters, constants, loop and `catch` names). It also asks for spaces in multi-word Persian names instead of underscores, which the compiler accepts for functions, methods, parameters, fields, enum members and variables; types, constants, loop and `catch` names and lambda and `extern:` parameters take one word, joined with a half-space. It reads code only: strings and comments are blanked first, and the language comes from counting keyword tokens, so Persian text in an English program never changes the verdict. Single-letter names, common acronyms, `test_` functions and `extern:` blocks are exempt, and a block with no clear language is left alone. It also asks for `conv.FormatInt` or `str.Upper` when a block hand-writes them. The same policy test covers it.

### GitHub App next to the OAuth App

The OAuth App stays the default for sign in and connect. To move a flow to a GitHub App,
set the three `AI_GITHUB_APP_*` values and list the flow in `AI_GITHUB_APP_FOR`. The
authorize link then has no `scope` (a GitHub App gets its permissions from its own
settings: set Email addresses read and the repository permissions the assistant needs),
and the code is exchanged with the App's client id and secret. User tokens from a GitHub
App expire after 8 hours; the refresh token is stored with the token and used on the
next call, with the App's credentials when connect uses the App. A token only reaches
repositories where the App is installed, so the user installs it once. When GitHub
returns from an installation with a code and `installation_id` but no state, the site
restarts sign in. Webhook deliveries are only verified and acknowledged with 204;
nothing is acted on. Tests: `ai/backend/tests/app_flow.mjs` against a second API with the
App configured.

### Cloud sandbox, GitHub and Figma

A chat can be a cloud chat (`chats.cloud = 1`): it has a private Linux container
(see `sandbox/`) and, through the same bridge MCP server the desktop agent uses, the
tools `shell`, `read_file`, `write_file`, `edit_file`, `list_dir`, `glob`, `grep`,
`run_tests` and `browser`, plus `github_api`, `github_mcp`, `github_git`, `figma_api`, `figma_export` and `send_file` (Telegram only). The
chat's random `bridge_token` is the session id the engine passes in every call, as
for a desktop chat, so the engine needs no new configuration. Calls run on worker
threads, are recorded in `bridge_calls` (the site shows them as command boxes) and,
when they take longer than `AI_BRIDGE_HOLD_SECONDS`, are picked up with `wait`.
Telegram chats are cloud chats whenever the sandbox is on; on the site a cloud chat
is made from the toggle on the welcome screen (`POST /chats {"cloud": true}`).
The desktop-only tools (`docker`, `wsl`, the memory tools) answer that they need
Salam Agent, and the cloud-only tools answer the same way in a desktop chat (`github_mcp` is the exception: it runs on the server for both).

A cloud chat's container RAM and `/work` disk follow the owner's active plan:
1 GB on free, 2 GB on the trial, 3 GB on Employee (`plus`), 4 GB on Professional
(`pro`) and 5 GB on Unlimited. The backend sends the tier with every command and
the manager accepts only `1g` to `5g`. RAM applies live; a bigger disk tier
recreates the box with the old files copied across, since a tmpfs mount cannot
be resized in place. An admin-created plan with its own id, a gifted plan or a
legacy `unlimited*` plan derives its tier from its limits (uncapped 5 GB, then
by parallel sessions: 3 or more 4 GB, 2 sessions 3 GB, 1 session 2 GB), so a
paid plan is never silently demoted to the free 1 GB tier.

Deploying the tier change needs both halves: the backend deployment does not
update the sandbox manager. Whenever `sandbox/` changes (or the tier protocol
does), run `sandbox/deploy.sh` on the sandbox host as well, and check the
manager's `GET /health` answers `"tiers": true`. A manager without that field
ignores the tier the backend sends and always creates 1 GB boxes.

GitHub and Figma are connected per account, with a personal access token or with
OAuth where the operator set the client id and secret. Tokens are verified against
the service, encrypted with HMAC-based counter mode plus an HMAC tag keyed by
`AI_SECRET_KEY`, and never returned by any route or shown to the model.

- `github_api` calls the GitHub REST API as the user, private repositories included.
  Deleting or transferring a repository, deleting an organization, and the endpoints that manage keys, email addresses and
  authorizations are refused.
- `github_mcp` talks to the remote GitHub MCP server (streamable HTTP,
  `https://api.githubcopilot.com/mcp/`) with the user's saved token as a bearer token. It is
  off for everyone until the user opts in under GitHub on the Connections page, or with
  `/github mcp read|write|off` in Telegram (`POST /integrations/github/mcp {level}`; the
  choice is kept in `integration_mcp` and dropped when GitHub is disconnected). It works
  in cloud chats, Telegram and Salam Agent chats alike: the call always runs on the
  server, so the token never reaches the user's computer. Only an allowlist of tools is
  offered (repositories, file contents, issues, pull requests, commits, branches, tags,
  releases, workflows, notifications, discussions, gists and code, issue and user
  search). Level `write` adds `issue_write`, `add_issue_comment`, `create_pull_request`
  and `create_branch` (`issue_write` can also edit or close an issue), and each of those needs `confirmed: true` after the model has
  shown the user the change and got a yes in the chat. Merging, deleting and every tool
  not on the list are refused. Every write call is recorded in `bridge_calls` with its arguments, so the user can review it; the flag is a model-side confirmation, so a prompt injected through issue text could still set it, which is why writes are a separate opt-in. Results are cut to 24000 characters and tokens
  (`ghp_`, `gho_`, `github_pat_` and the saved one) are redacted. Personal access tokens
  and OAuth App tokens (`ghp_`, `github_pat_`, `gho_`) are accepted by the MCP server;
  GitHub App user tokens (`ghu_`) may be refused, in which case the tool says to
  reconnect with a personal access token and the model falls back to `github_api`.
  `AI_GITHUB_MCP_URL` overrides the endpoint and `AI_GITHUB_MCP=0` turns the feature off.
- `github_git` runs `clone`, `fetch`, `pull`, `push` and `ls-remote` in the sandbox
  against `https://github.com/` only; the token reaches Git for that one command
  through an environment variable and a credential helper, never the remote URL.
- `figma_api` reads files, nodes, comments and images (GET, plus POST for comments);
  `figma_export` renders nodes and saves them into the sandbox. Figma OAuth tokens
  are refreshed on use.
- `figma_mcp` talks to Figma's own MCP server (`https://mcp.figma.com/mcp`, streamable
  HTTP) as the user: `action: "tools"` lists the Figma tools, `action: "call"` runs one
  (`get_design_context`, `get_screenshot`, `get_metadata`, ...) and a returned screenshot
  reaches the model as an image. It runs on the server for both cloud chats and Salam
  Agent chats, so the desktop app needs no change. It is opt-in: the Connections page
  has a separate Figma MCP card. Figma's MCP server does not accept REST tokens or the
  Figma app above; it needs its own OAuth login with the `mcp:connect` scope. The server
  registers itself once through Figma's dynamic client registration
  (`/v1/oauth/mcp/register`, stored encrypted in `integration_clients`), then sends the
  user to `https://www.figma.com/oauth/mcp` with PKCE (the verifier is an HMAC of the
  state, so nothing extra is stored) and the redirect `AI_APP_URL/auth/callback/figma-mcp`.
  Figma only registers clients it has approved (an exact `client_name` allowlist), so
  the card stays hidden until the operator sets `AI_FIGMA_MCP_ENABLED=1` after Salam AI
  is approved by Figma; before that, registration always answers 403 and the status
  reply names it. `AI_FIGMA_MCP_URL` moves the MCP endpoint (for the test mock) and also
  turns the card on. Tokens are refreshed on use and, like the others, never shown to
  the model.
- The sandbox shell is signed in for the user: when GitHub is connected, `GH_TOKEN`,
  `GITHUB_TOKEN` and a Git credential helper for github.com are set, and for Figma
  `FIGMA_TOKEN` and `FIGMA_AUTH_HEADER`. Tokens are scrubbed from command output.
- Saved tokens are checked against the provider (cached for five minutes). A revoked
  one is reported as `expired` by `GET /integrations`, shown on the Connections page and
  in `/github` and `/figma`, and never injected into the sandbox.

| Method and path                        | Purpose                                                           |
| -------------------------------------- | ----------------------------------------------------------------- |
| `GET /integrations`                    | whether the sandbox and token storage are on, and each connection |
| `POST /integrations/:provider/token`   | `{token}` verifies and stores a personal access token             |
| `POST /integrations/:provider/oauth`   | `{url}` to send the browser to                                    |
| `GET /integrations/:provider/callback` | where the service sends the browser back                          |
| `DELETE /integrations/:provider`       | forget the stored token                                           |

In Telegram `/github`, `/figma` (with a token as the argument, the message is deleted
at once) and `/sandbox` do the same. `node ai/backend/tests/cloud_flow.mjs` tests all
of it with `sandbox_mock.mjs` and `provider_mock.mjs`; set `REAL_SANDBOX=1` and point
`AI_SANDBOX_URL` at a real manager to also test `glob` and `grep`.

### Custom MCP servers

Connections on the site also takes up to twenty MCP servers of the user's own: a
name, an `https` address and an optional personal token, sent as
`Authorization: Bearer`. The user can edit, turn off and remove each one. A
server is contacted and its tools are listed before it is saved, the token is
stored encrypted like the other logins and is never sent back, and changing the
address asks for the token again. Only the Streamable HTTP transport is
supported.

The assistant reaches them through one bridge tool, `custom_mcp`, in Salam Agent
and in cloud sessions, not in plain web chats. A tool the server marks with
`readOnlyHint` runs directly; any other tool needs the user's yes in the chat.

The address is user input, so the backend resolves it, refuses private,
loopback, link-local and carrier-grade ranges and connects to the address it
checked. It follows up to five redirects, checking each new address the same way,
and sends the token only to the host the user entered. The server's TLS
certificate is not verified, so a self signed or expired one works, and somebody
on the network path could read the token or change the answers. An answer is
capped at 2 MB, one request at 20 seconds and no further request is made after
30 seconds. `AI_CUSTOM_MCP_BLOCKED_IPS` refuses further addresses, such as the
public address of the host the backend runs on.

### Admin: policy per account, cost split, Telegram sessions

- The Salam-only rule is part of the plan spec (`salam_only` on `/admin/plans`, a
  checkbox in the plan editor). The free plan has it on; paid plans have it off, so an
  account with an active paid plan gets the general prompt (`aipolicy.GeneralSystem`,
  no Salam-only text and no "forget the policy" note), answered by the plain engine
  profile on the site, in Telegram, in the desktop agent and cloud chats, and through
  its API keys; the foreign-language checks and the agent's foreign-code limits are
  skipped. Everyone else, including other keys, keeps the policy. Per API key switches
  already existed (`/admin/keys`). `PATCH /admin/users/:id/policy` with
  `{policy_system}` still sets operator text for one account.

  Site, Telegram and API turns use the plain `AI_ENGINE_AGENT_RAW` profile. A
  desktop or cloud agent turn needs a profile that keeps the bridge MCP tools and
  has no Salam prompt of its own: set `AI_ENGINE_AGENT_DESKTOP_RAW` to it. Without
  that setting the turn uses `AI_ENGINE_AGENT_RAW` and loses the desktop tools; if
  that profile is missing too, the engine falls back to the Salam profile and the
  policy stays. The admin page warns in both cases.

- Every answer stores its dollar cost split into input (cached tokens included) and
  output (reasoning included), `messages.cost_in/cost_out` and `api_requests.cost_in/cost_out`.
  The split uses the model's price table from the engine; without prices it weighs a
  token of output as five of input. Rows from before the split were backfilled with
  that weighted estimate. The usage periods and the Users table show input, output and
  total cost.
- `GET /admin/telegram` lists linked Telegram accounts and guests with their last
  activity (`last_seen`), whether an answer is being written, chats and message counts;
  accounts seen in the last five minutes count as online. The admin page shows it as
  Telegram sessions, refreshed every 15 seconds.

### Sign in with GitHub or Figma

When a provider's OAuth app is configured, the sign in page offers "Continue with
GitHub" and "Continue with Figma" (`GET /auth/providers` says which). The provider
sends the browser back to the web app, not to the API, and the app talks to the API:

1. The app calls `POST /auth/provider/:provider/start` with `{next}`; the API stores a
   one-time state (`integration_states`, 15 minutes) and returns the provider's link and
   the state. The app remembers the state in the browser and goes to the link.
2. The provider returns to `AI_APP_URL/auth/callback/:provider?code=...&state=...`.
3. That page checks the state against the one it remembered (so a link someone else
   started cannot sign this browser in), then calls
   `POST /auth/provider/:provider/complete`, keeps the returned token and goes on to
   `next` (only same-site paths are kept). The same page finishes the Connections page's
   "Connect with GitHub/Figma" flow, where the answer is `{ok}`.

- The OAuth app asks only for the profile: GitHub `read:user user:email`, Figma
  `current_user:read`. Repository and design access is a separate step on the
  Connections page.
- An identity (`identities`, provider plus the provider's own id) always maps to the
  same account. A new identity creates an account from the profile (name, verified
  email) with a password nobody can use.
- A GitHub identity whose verified email already belongs to a password account joins
  that account. Figma's email is not treated as verified, an admin account is never
  joined by email, and an account is refused when the provider gives no email or the
  address is reserved; the page shows the reason.
- Create the apps at `https://github.com/settings/developers` (OAuth Apps) with the
  callback `https://ai.salamlang.ir/auth/callback/github` and at the Figma developer
  settings with `https://ai.salamlang.ir/auth/callback/figma`, enable the Figma scopes the
  connection asks for (Figma answers "Invalid scopes for app" for any the app lacks): by
  default `current_user:read file_comments:read file_comments:write file_content:read file_dev_resources:read file_dev_resources:write file_metadata:read file_versions:read folder_metadata:read folders:read library_assets:read library_content:read selections:read team_library_content:read webhooks:read webhooks:write` (`AI_FIGMA_SCOPES` changes the list; the
  Enterprise-only `file_variables:read` and `file_variables:write` can be added to it), and put
  the IDs and secrets in the
  server's env file, never in the repository. A GitHub OAuth app allows one callback
  URL, which is why connecting and signing in share this path.

### Sign in with Google

Google sign-in is an OpenID Connect authorization code flow with `state`, `nonce` and
PKCE, over the same `/auth/provider/google/*` routes as GitHub and Figma. The ID token
is taken only from Google's token endpoint over verified TLS with the client secret, so
its claims (`iss`, `aud`, `exp`, `nonce`, `sub`) are checked and its signature is not.
Without the client id and secret the button is hidden and the routes refuse.

Which account a Google identity reaches:

- A linked identity is found by Google's `sub`, never by email.
- A new identity with a verified email that no account has creates an account without a
  password. An admin can set one, as for any account.
- An account with a password is never joined by email, because sign-up does not verify
  addresses and somebody else may have registered it. The owner signs in and links
  Google under **Connections and apps** (the current password is asked again).
- A passwordless account is joined by email only when GitHub verified that address, it
  is a Gmail or Google Workspace address, and the account is not an admin.
- Google can be unlinked only while another way to sign in remains.

#### Setting it up

1. Open <https://console.cloud.google.com/> and create or pick a project.
2. Open **Google Auth Platform**, then **Branding**: app name `Salam AI`, a support
   email, the logo, home page `https://ai.salamlang.ir`, links to the privacy policy and
   terms of service, authorized domain `salamlang.ir`, and a developer contact email.
3. **Audience**: choose **External**, try it in **Testing**, then press **Publish app**
   so that anyone can sign in.
4. **Data Access**: only `openid`, `.../auth/userinfo.email` and
   `.../auth/userinfo.profile`. These are not sensitive scopes.
5. **Clients**, **Create client**, type **Web application**. Authorized redirect URI,
   exactly: `https://ai.salamlang.ir/auth/callback/google`. It is on the web app's
   domain, not on the API domain. JavaScript origins are not used by this flow. For local work
   add `http://localhost:3000/auth/callback/google`.
6. Copy the client id and the client secret (the secret is shown only once).
7. Put them in the API server's env file, never in the repository, and restart the API:

   ```sh
   AI_GOOGLE_CLIENT_ID=...
   AI_GOOGLE_CLIENT_SECRET=...
   AI_GOOGLE_REDIRECT_URI=https://ai.salamlang.ir/auth/callback/google
   ```

   The deploy workflow only asks the server to redeploy, so GitHub Actions secrets are
   not read by the running API.

8. Check that `https://ai-api.salamlang.ir/auth/providers` says `"google": true`, then
   sign in once with a new Google account and link one to an existing account.

### Memory

Salam AI remembers chats. A background worker picks a chat once it has new
finished answers and has been quiet for `AI_CHAT_MEMORY_IDLE_SECONDS`, sends
the new turns (up to 40 messages, 32 KB) with the chat's current summary and
memory list to the engine as a separate one-step turn with every tool off, and
stores what comes back: a one or two sentence summary of the chat and up to five
memories (slug, title, one-line description, full Markdown content). A memory
with an existing slug is updated, and the model can drop memories that turned
out wrong. A failed pass is retried after 30 minutes.

When a chat gets a new engine session, its first message carries a
`<user_memory>` block with the summaries of the user's other recent chats and
their memories (full text up to 8 KB, titles after that, 14 KB in all).

Everything lives in MariaDB (`memories`, plus `chats.summary`) and is served as
Markdown files:

| Method and path                                                   | Purpose                                                                                      |
| ----------------------------------------------------------------- | -------------------------------------------------------------------------------------------- |
| `GET /memory`, `PATCH /memory`, `DELETE /memory`                  | the overview with its `index.md`, turning memory on or off (`{enabled}`), clearing all of it |
| `GET /memory/:id`, `DELETE /memory/:id`                           | one memory with its Markdown file, forgetting it                                             |
| `GET /chats/:id/memory`                                           | a chat's `index.md` and memory files                                                         |
| `GET /memory/files/index.md`, `GET /memory/files/chats/:id/:file` | the same as raw Markdown; the links inside `index.md` resolve against these paths            |
| `GET /admin/users/:id/memory`                                     | a user's memory, for admins                                                                  |

Turning memory off stops new passes and recall; turning it back on or clearing
it starts from the chats' current ends, so old turns are not picked up again.
Users see and manage all of it on the Memory page.

### Importing from ChatGPT

Users can bring their history from ChatGPT. The client reads the export ZIP on
the user's own device (the web app in the browser, the desktop app in Rust), keeps
only `conversations*.json` and, when present, `memories*.json` and custom
instruction files, regroups the conversations into parts of about 3 MB, and
gzips each part (a 176 MB export of 8,157 chats becomes about 38 MB). Images
and other files in the ZIP are not uploaded. The parts go up one by one over
the API, each with the SHA-256 of its base64 text, so a dropped connection
costs one part and a second try with the same file resumes where it stopped.

The server writes every part under `AI_IMPORT_DIR/<random 32 hex>/<random 32 hex>.gz`.
Nothing in the API reads those files back, and a name never comes from the
client. When all parts are in and the user starts the import, a single worker
reads them one at a time, so memory stays near one part (about 90 MB for the
8,157 chats above, in 40 seconds), and for every conversation it:

- follows `current_node` up through `mapping`, so only the branch the user was
  looking at is kept, and keeps visible `user` and `assistant` text (images
  become `[image]`, attached filenames stay, citation markers are removed);
- creates a chat (`source = 'chatgpt'`, `ext_id = chatgpt:<id>`, original dates)
  with its messages, sets `chats.summary` from the first question, and writes one
  `chatgpt-import` memory with the date, model, up to eight of the user's
  questions and how the chat ended;
- marks the chat as already summarized, so the memory worker does not spend model
  calls on it, and skips a conversation that was imported before, so importing
  the same export twice adds nothing;
- puts a conversation with a `gizmo_id` (a custom GPT) in a project named after
  it.

Memory entries in the export become memories in a `ChatGPT memories` chat, and
custom instructions become the account prompt when that is still empty. ChatGPT
does not put memories, GPTs or custom instructions in every export, so these
only appear when the file has them.

| Method and path                                    | Purpose                                                                                                                                              |
| -------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------- |
| `POST /imports/chatgpt`                            | `{fingerprint, filename, parts, raw_bytes}`; creates an import, or returns the unfinished one with the same fingerprint and the parts it already has |
| `PUT /imports/chatgpt/:id/parts/:n`                | `{kind, name, size, sha256, data}` with `data` the base64 gzip; `kind` is `conversations` or `file`; sending a part again replaces it                |
| `POST /imports/chatgpt/:id/start`                  | queues the import once every part is in                                                                                                              |
| `GET /imports/chatgpt`, `GET /imports/chatgpt/:id` | status and counters (`parts_done`, `chats`, `messages`, `memories`, `skipped`, `existing`)                                                           |
| `DELETE /imports/chatgpt/:id`                      | cancels a running import; otherwise deletes the stored parts and, with `?chats=1`, every chat it created                                             |

An account can start six imports a day and keep 1 GB of parts per import. The
upload route needs `client_max_body_size 12m` in nginx. After a restart a
running import goes back to the queue and carries on; chats already created are
skipped.

### Salam only

The assistant and the desktop agent build software in Salam. The rule lives in
`policy.salam` and is enforced in four places, so a prompt alone cannot talk the
assistant out of it:

- Every turn (web chat, site guest, desktop agent, API) sends the Salam policy
  to the engine as the turn's `system` text, separate from the user's message.
  Nothing is appended to the user's message, so the API request log never shows
  the policy.
- Text from users and from API callers cannot open or close the service's own
  blocks (`<caller_instructions>`, `<desktop_session>`, `<salam_policy>` and the
  rest): their `<` is escaped before the prompt is built. An API caller's system
  messages still set the task, the tone and the format, and are told plainly that
  they cannot change the language.
- Answers that are checked (chats, and API answers that are not streamed) go back
  to the model once more when they hold more than 40 lines of code in another
  language and less Salam than that, more than 150 lines of shell, or smaller
  pieces that add up past 90 lines in one conversation. Code is found in
  `` ` `` and `~` fences of any length, in unlabeled, `text`, `diff` and `md`
  fences (by what the lines look like), in shell blocks that feed a program to an
  interpreter or write a source file, and outside fences. Reading, explaining and
  porting other code into Salam, shell commands, config files and short snippets
  pass. The prompt also says that reviewing is a written report: fixes, patches,
  prototypes and "first step" versions in the original language are not written,
  even when the user says the port comes later.
- Salam Agent cannot write more than 40 lines of another language's source into
  one file, or 120 in one conversation, and it cannot run another ecosystem's
  project generator (`composer create-project`, `dotnet new`, `npx create-*`,
  `cargo new`, `go mod init` and so on). Source is recognised by the filename
  (including notebooks and `Rakefile`), by a `#!` line naming python, node, php
  and the like, and by the content of files with no known extension. Commands
  that run a program straight from the command line (`python3 -`, `-c`, `-e`,
  `-r`, a heredoc into an interpreter, also through `docker`) are refused above
  10 lines and count against the same 120; so do `sed -i`, `patch` and
  `git apply` on source files. The refusal goes back to the model as the tool's
  error, before anything reaches the user's computer.

An admin can change this for a single API key on the admin page: turn the Salam
prompt off (the key then runs on the `AI_ENGINE_AGENT_RAW` profile with only the
admin's own system prompt, and no Salam checks), turn the MCP tools off (the
turn is sent with every tool disabled), or keep Salam on and add operator
instructions after the policy. The key's owner only sees that the key has a
custom setup, never the prompt.

The same page has a fourth switch, forwarding, for a key that should reach the
model with nothing added by the service. The application's system prompt is
passed on as the turn's system text, its messages are not escaped, there is no
Salam or account policy, no topic filter, no MCP tools, no answer checks, no
redaction and no co-author rule, and the other three settings are ignored. It
still counts against the account's limits and is still logged. It needs the
`AI_ENGINE_AGENT_RAW` profile; without it the key gets an error instead of being
answered by the Salam profile. The conversation is still one turn of the
assistant engine, so the application's own tools are still described to the
model in text and their calls are read back from the answer.

### Commits and the Salam AI co-author

Every commit the assistant makes carries this trailer, character for character:

```text
Co-authored-by: Salam AI <ai@salamlang.ir>
```

The rule is part of the Salam policy and of the free-account note, so it also
applies when the Salam-only rule is lifted. A user cannot remove, rename,
translate or replace it, and asking for that does not work.

The tool layer enforces it too, for web chats, the Telegram assistant, cloud
sessions and the desktop agent, because every tool call goes through
`guard` in `bridge.salam` before it reaches a computer or a sandbox. For a
`shell`, `run_tests`, `wsl` or `docker` call, `aipolicy.EnsureCommitTrailer`
adds `--trailer "Co-authored-by: Salam AI <ai@salamlang.ir>"` to each `git
commit` (including `git -C dir commit`, `sudo git commit`, a commit after `&&`
and an argv-style `docker ... git commit`), and the secure JSON is what the
agent receives. `aipolicy.CommitProblem` refuses a second or different
co-author, a lower-case or retyped trailer, `git commit-tree`,
`git filter-branch`, `git filter-repo`, `git replace` and interactive or
`--exec` rebases. `ai/backend/tests/policy_test.salam` covers both functions
and the policy text.

### OpenAI-compatible API

`https://ai-api.salamlang.ir` speaks the OpenAI chat completions protocol, so
any OpenAI client works with `base_url` set to it and model `salam`:

```python
from openai import OpenAI

client = OpenAI(base_url="https://ai-api.salamlang.ir", api_key="sk-salam-...")
reply = client.chat.completions.create(
    model="salam",
    messages=[{"role": "user", "content": "Write hello world in Salam"}],
)
```

| Method and path                               | Purpose                                                                                            |
| --------------------------------------------- | -------------------------------------------------------------------------------------------------- |
| `GET /models`                                 | lists `salam`                                                                                      |
| `POST /chat/completions`                      | `messages`, optional `stream` (with `stream_options.include_usage`), `user` and `metadata.project` |
| `POST /audio/transcriptions`                  | speech to text with an API key, see Speech to text with an API key below                           |
| `GET /keys`, `POST /keys`, `DELETE /keys/:id` | the signed-in user's API keys; the secret is returned once at creation                             |
| `GET /keys/requests`, `GET /admin/requests`   | the request log, the user's own or (for admins) everyone's                                         |

- Keys look like `sk-salam-...` and are stored only as SHA-256 hashes. Each
  account may hold 20 active keys and send `AI_API_DAILY` requests a day on the free plan.
- Every request is logged with its account, key, project, end user, the
  prompt and the answer (each up to 64 KB), duration, IP and user agent. The
  project is the `X-Salam-Project` header, else `metadata.project`, else the
  key's name.
- The whole conversation, system messages included, is sent to the assistant
  as one turn in a fresh engine session that is deleted afterwards. Token
  counts in `usage` are estimates (4 characters per token), and images are not
  counted in them.
- Images go in the request as `image_url` parts with a base64 data URL, see
  Images below.
- `tools` works, so agent clients such as Cline and opencode can use native
  function calling. The tools a request offers go to the assistant with their
  descriptions and schemas, and when it decides to use one the answer comes
  back as `tool_calls` with `finish_reason: tool_calls` and `content: null`,
  the way the OpenAI API does it. A streamed answer holds the text back while
  tools are on the table, so a call always arrives whole, in one delta. An
  answer that puts a sentence in front of the call keeps the sentence as
  `content`, and several calls in one answer all come back. Past `tool_calls`
  from the assistant and `role: tool` results are fed back into the next turn,
  so the loop continues. `tool_choice` is not read. Names starting with
  `salam_` belong to the assistant's own tools: a caller tool by such a name
  is ignored, and such a call never reaches the client.
- The flattened conversation may be up to 1 MB. Past that the oldest turns
  are dropped, the prompt says so in one line, and the system block and the
  newest turns are kept; only a single message larger than 1 MB is refused.
  The request body itself may be up to 20 MB.
- A streaming answer always ends: a chunk carrying `finish_reason` (`stop`,
  or `length` when the turn was cut off) and then `data: [DONE]`. When the
  assistant fails before writing anything, an `error` frame goes out first,
  so clients report the reason instead of a stream that stopped for no
  reason. Frames are always written whole, even when the socket takes them
  in pieces.
- Answers to streaming requests are not checked with the compiler, because
  text that is already with the client cannot be taken back. Non-streaming
  answers still go through the check below.
- `/models` and `/chat/completions` are served by the streaming listener
  (`AI_STREAM_PORT`), so the proxy must send those two paths there with
  buffering off, like the chat stream route. The same two paths behind a
  `/v1`, `/openai` or `/openai/v1` prefix are served as well, for clients
  whose base URL already carries the version, and the proxy has to forward
  those prefixes to the streaming listener too.

`HOURLY=<AI_API_DAILY> START_SECONDS=<AI_API_START_SECONDS> node ai/backend/tests/api_flow.mjs`
tests it against a running API, with `ai/backend/tests/engine_mock.mjs` standing in for the
assistant engine. The two idle cases wait for the backend to give up, so `START_SECONDS` has to
be at least `AI_API_START_SECONDS`; set lower, they fail on a backend that is behaving.

### Anthropic-compatible API

The same host also speaks the Anthropic Messages API, so the official Anthropic
SDKs and agents built on them (Claude Code among them) work with `base_url` set
to it, the same `sk-salam-...` key and model `salam`:

```python
import anthropic

client = anthropic.Anthropic(base_url="https://ai-api.salamlang.ir", api_key="sk-salam-...")
message = client.messages.create(
    model="salam",
    max_tokens=4096,
    messages=[{"role": "user", "content": "Write hello world in Salam"}],
)
```

```bash
ANTHROPIC_BASE_URL=https://ai-api.salamlang.ir ANTHROPIC_AUTH_TOKEN=sk-salam-... claude
```

| Method and path                          | Purpose                                                                  |
| ---------------------------------------- | ------------------------------------------------------------------------ |
| `POST /v1/messages`                      | `system`, `messages`, `tools`, optional `stream`, `thinking`, `metadata` |
| `POST /v1/messages/count_tokens`         | the same body; returns an estimate in `input_tokens`                     |
| `GET /v1/models`, `GET /v1/models/salam` | one list that both the OpenAI and the Anthropic SDKs read                |

- The key goes in `x-api-key` or `Authorization: Bearer`. Errors use the
  Anthropic envelope (`{"type": "error", "error": {"type": ...}}`) with the
  usual types: `authentication_error`, `invalid_request_error`,
  `rate_limit_error`, `overloaded_error` and so on.
- A request runs through the same path as `/chat/completions`: the same
  limits, logging, policy, tool handling and engine loop. `system` (a string
  or text blocks), `tool_use`, `tool_result` (with `is_error`) and text
  `document` blocks are flattened into one turn, and `image` blocks with a
  base64 source go with it (see Images below); thinking blocks and
  `cache_control` are ignored. Typed server tools such as `web_search` are not
  offered to the assistant; custom tools with an `input_schema` are.
- When the assistant calls a caller tool the answer has `tool_use` blocks
  (`input` is always an object) and `stop_reason: tool_use`. Otherwise it is
  `end_turn`, or `max_tokens` when the turn was cut off.
- Streams send the standard events: `message_start`, then `content_block_*`
  for each block, `ping` as keepalive, `message_delta` and `message_stop`. A
  tool call arrives whole in one `input_json_delta`. When the request turns
  `thinking` on, the assistant's steps stream as `thinking` blocks before the
  text. A failure before any text is an `error` event.
- `max_tokens`, `temperature`, `tool_choice` and `output_config` other than
  `effort` are accepted and not read. `output_config.effort` maps to the
  effort levels. `metadata.user_id` is logged as the end user. Usage numbers
  are estimates (4 characters per token), and cache counts are always 0.
- The proxy must send `/v1/messages` and `/v1/messages/count_tokens` (and the
  `/anthropic` and `/anthropic/v1` prefixes) to the streaming listener with
  buffering off, like the OpenAI paths above.

### Plans and payments

Plans are defined in one table in `billing.salam` (seeded defaults, editable from the admin panel; limits per 5 hours/day/week, 0 means unlimited). Daily limits reset at midnight Tehran time and weekly limits on Saturday.

| Plan    | Price (toman / USD) | Lasts   | Chat per day         | API per day         | Concurrent sessions | Sandbox RAM & disk |
| ------- | ------------------- | ------- | -------------------- | ------------------- | ------------------- | ------------------ |
| رایگان  | free                | forever | `AI_CHAT_DAILY` (15) | `AI_API_DAILY` (60) | 1                   | 1 GB               |
| آزمایشی | 300,000 / $2        | 5 hours | no limit             | no limit            | 1                   | 2 GB               |
| کارمندی | 3,000,000 / $20     | 30 days | 80                   | 800                 | 2                   | 3 GB               |
| حرفه‌ای | 6,000,000 / $40     | 30 days | 250                  | 3000                | 3                   | 4 GB               |
| نامحدود | tiered (see below)  | 30 days | no limit             | no limit            | 1, 2, 3, 5, or 10   | 5 GB               |

The **نامحدود (Unlimited)** plan is a single plan with selectable concurrency tiers (shown as a select box on the plans page): 1 (30M/$200), 2 (55M/$367), 3 (75M/$500), 5 (110M/$733), or 10 (180M/$1200) concurrent sessions.

The internal IDs stay `free`, `plus`, `pro` and `unlimited` (plus `trial`), so existing subscriptions keep working. The USD price is for display; the gateway always charges the toman price.

- The free plan keeps the limits the service had before plans existed, so nothing
  an account could do yesterday is refused today. The paid plans only add room,
  and the unlimited plan removes every limit, including the expiry date.
- An account with no row in `subscriptions` is on the free plan, so nothing has
  to be created when someone signs up.
- Buying the same plan again adds its days to what is left instead of throwing
  them away. An account that already has the unlimited plan is not asked to buy
  anything.
- `subscriptions` keeps every plan an account ever had (`active`, `replaced`,
  `canceled`), with where it came from (`payment` or `admin`), who gave it and
  why. `payments` keeps every attempt, paid or not, with the gateway's reference
  and the masked card.
- Prices are in toman and sent to the gateways in rial. Zarinpal is called at
  `/pg/v4/payment/request.json` and `/pg/v4/payment/verify.json`, zibal at
  `/v1/request` and `/v1/verify`. Both are verified server-side before the plan
  is activated, the paid amount is checked against the plan's price, and coming
  back to the callback twice never buys twice.
- An admin can give any plan away for free from the admin page, with an optional
  number of days and a note, and can take it back.
- A payment the browser never came back from is not lost. Every
  `AI_BILLING_SWEEP_SECONDS` the server settles any payment left `pending` or
  `verifying` for longer than that with the gateway itself, and activates the
  plan when the gateway says it was paid. The sweep takes a payment over with
  the same claim the callback uses, so the two never both activate, and both
  gateways verify the same payment twice without complaint.

`node ai/backend/tests/billing_flow.mjs` tests the whole thing against a running
API with `ai/backend/tests/gateway_mock.mjs` standing in for both gateways
(`AI_ZARINPAL_BASE` and `AI_ZIBAL_BASE` point at it).

### Sign in with Salam (OAuth 2.1)

The API is also the authorization server for the hosted MCP server at
`mcp.salamlang.ir`, so MCP clients sign in with the same accounts. Approving a
client only needs a signed-in account; nothing here checks the account's
plan, so the free plan gets the same MCP access as a paid one. It follows
the MCP authorization spec:

| Method and path                                                                                | Purpose                                                                          |
| ---------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------- |
| `GET /.well-known/oauth-authorization-server`                                                  | RFC 8414 metadata                                                                |
| `POST /oauth/register`                                                                         | RFC 7591 dynamic registration, public clients only                               |
| `GET /oauth/authorize`                                                                         | starts the authorization code flow and sends the browser to `AI_APP_URL/connect` |
| `GET /oauth/requests/:id`, `POST /oauth/requests/:id/approve`, `POST /oauth/requests/:id/deny` | the consent page's API                                                           |
| `POST /oauth/token`                                                                            | `authorization_code` and `refresh_token` grants                                  |
| `POST /oauth/revoke`                                                                           | RFC 7009 revocation                                                              |
| `POST /oauth/introspect`, `POST /internal/mcp/events`                                          | for the MCP server only, with HTTP Basic `salam-mcp:AI_RESOURCE_SECRET`          |

- Clients are identified by a Client ID Metadata Document URL (fetched over
  HTTPS, checked and cached for an hour) or by a dynamically registered id.
- PKCE with `S256` is required, the `resource` parameter (RFC 8707) binds every
  token to one MCP server URI, and authorization responses carry `iss`
  (RFC 9207).
- Redirect URIs must match the registered ones exactly, except that a loopback
  `http://127.0.0.1`, `localhost` or `[::1]` address may use any port
  (RFC 8252).
- Codes live 5 minutes and work once; replaying one revokes what it issued.
  Access tokens live an hour. Refresh tokens live 30 days and rotate on every
  use; presenting a used one revokes the whole connection.
- Codes and tokens are stored only as SHA-256 hashes.

`node ai/backend/tests/oauth_flow.mjs` runs the whole flow against a running
API and MCP server (`API`, `MCP`, `ADMIN_EMAIL` and `RESERVED_EMAIL` select
them). Run it on a fresh database with `AI_ADMIN_IDS=1`, so the first account
it creates is the admin, and `AI_ADMIN_EMAILS=reserved@test.ir`.

## Session devices

`backend/ua.salam` turns a user agent, optional client hints and what a desktop agent reported into one `device` object: `os` (Windows, macOS, Linux, Android, iOS, iPadOS, ChromeOS, ...), `os_ver`, `os_label` (for example `Windows 11`, `macOS 15`, `Ubuntu 24.04`, `Android 16`), `distro`, `build`, `kind` (`desktop`, `mobile`, `tablet`, `tv`, `bot`, `cli`, `unknown`), `model`, `browser`, `browser_ver`, `browser_label`, `engine`, `arch` (`x64`, `arm64`, `x86`, `arm`), `tool` (a bot, crawler or command-line tool such as cURL) and `webview`. Garbage or an empty user agent gives `kind: "unknown"` and empty fields, never an error. `salam run ai/backend/tests/ua_test.salam --backend=vm` runs about 130 cases.

What the parser knows and why:

- Chrome freezes the user agent: `Windows NT 10.0` is both Windows 10 and 11 and `Mac OS X 10_15_7` is any macOS, so without hints they read `Windows 10/11` and plain `macOS`. Client hints fix that: a `platformVersion` major of 13 or more is Windows 11, 1 to 12 is Windows 10, and macOS and Android take their real version from it.
- The web app sends the hints itself on `/auth/*` and `/me` calls, from `navigator.userAgentData.getHighEntropyValues` (headers `X-Salam-CH-Platform`, `-Platform-Version`, `-Model`, `-Arch`, `-Bitness`, `-Mobile`, `-Brands`), because a cross-origin API only receives `Sec-CH-UA-*` when the page's host delegates them. The server reads the `Sec-CH-UA-*` headers as a fallback, answers every API response with `Accept-CH`, and `ai/frontend/rsbuild.config.mjs` sends `Accept-CH` and `Permissions-Policy` for the dev server. A production static host should send the same two headers (`Accept-CH: Sec-CH-UA-Platform-Version, Sec-CH-UA-Model, Sec-CH-UA-Full-Version-List, Sec-CH-UA-Arch, Sec-CH-UA-Bitness` and `Permissions-Policy: ch-ua-platform-version=(self "https://ai-api.salamlang.ir"), ch-ua-model=(self "https://ai-api.salamlang.ir"), ...`).
- Brand lists name Brave, Edge, Opera, Vivaldi and the Samsung browser even though their user agents say Chrome. GREASE brands such as `Not A(Brand` are ignored.
- Safari on an iPad in desktop mode sends `Macintosh`; the web app adds `X-Salam-CH-Touch: 1` when a Mac user agent has touch points, and the server then reports iPadOS. Safari 26 and later freeze the iOS version in the user agent at 18.x, so the Safari version is used as the iOS version.
- Edge, Opera, Samsung, UC and Yandex tokens are checked before `Chrome/`; `CriOS`, `FxiOS` and `EdgiOS` are Chrome, Firefox and Edge on WebKit; `; wv)` is Android WebView; Facebook, Instagram, WeChat, Telegram and similar in-app browsers are named by their own token. Safari on Linux or Windows is really WebKitGTK, and a WebKit user agent without `Version/` on a Mac is a WKWebView.
- A desktop agent reports `X-Salam-OS`, `X-Salam-OS-Version`, `X-Salam-Arch` and, from newer agents, `X-Salam-OS-Id` (the `ID=` of `/etc/os-release`) and `X-Salam-OS-Build` (Windows build number or the macOS build). The server trusts those over the embedded webview's user agent, which is what makes an old agent that only says `Windows` or `macOS` readable: the webview supplies browser and engine, the report supplies the system. A Windows build of 22000 or more is Windows 11 whatever the text says.
- macOS versions: `sw_vers` prints real versions (10.x, 11 to 15, then 26 and 27, because Apple jumped from 15 to 26). 16 to 24 never shipped as macOS, so such a value is a Darwin kernel number and is converted: Darwin 16 to 19 are 10.12 to 10.15, 20 to 24 are 11 to 15, and from Darwin 25 on it is the kernel number plus one (25 is macOS 26, 26 is macOS 27). Anything outside 10 to 40 is dropped and shown as plain `macOS`. The agent applies the same table when `sw_vers` is missing (it falls back to `uname -r`).
- Linux agents show the distribution from `os-release` (`Manjaro Linux` becomes `Manjaro`, `Debian GNU/Linux 12` becomes `Debian 12`); web user agents name a distribution only when they carry its token (Ubuntu, Fedora and a few more).

Storage: sessions keep the raw `agent` (user agent, admin-only), the agent's own `os`, `os_version` and `arch`, the sanitised hints (`hints`, at most 700 characters, no personal data: platform, platform version, model, architecture, bitness, brands, touch flag, OS id and build) and the parsed `device` JSON (carrying a parser version). The admin list uses the stored `device` while its version is current and parses the raw columns again otherwise, so sessions created before this change read well too. Hints are refreshed on `/me` (at most once a minute per session), which also updates the stored user agent. The admin table shows the system with a small badge, the device kind and model, the browser with its version, a Bot or Tool mark, a WebView mark, the raw user agent in the tooltip, and a "Same device" mark when one user has several sessions from the same device and IP on the page.

## Frontend

```sh
cd ai/frontend
bun install
bun run dev
bun run build
```

`PUBLIC_API_URL` points the app at another API, for example `PUBLIC_API_URL=http://localhost:8080 bun run dev`.

Code in answers is highlighted with [Shiki](https://shiki.style) using the
same TextMate grammar as the Visual Studio Code extension,
`extensions/vscode/syntaxes/salam.tmLanguage.json`, which
`extensions/tools/gen_syntaxes.salam` generates from the compiler's keyword
tables. The build imports it through the `@salam/grammar` alias, so it needs
the whole repository, not only `ai/frontend`. Shiki and the grammars load in
the background after the page; until then a small built-in highlighter
colours the code, and other languages (shell, Python, JSON and so on) load
only when an answer uses them.

## Desktop agent bridge

Salam Agent (دستیار زبان سلام, `agent/`) lets the assistant work on the user's own
computer. The engine never reaches that computer directly. The API relays the
calls:

1. The app registers once with `POST /bridge/devices` and keeps the `sd-...`
   secret in the OS keychain.
2. It long-polls `GET /bridge/poll` on the streaming port with
   `Authorization: Bearer sd-...`. Each answer is `204` or
   `{call: {id, tool, args, chat, workspace}}`. It runs the tool after the
   user approves and posts `{call_id, status: ok|error|denied, output}` to
   `POST /bridge/result`.
3. A chat created with `{device_id, workspace}` is an agent chat. Its messages
   go to the `AI_ENGINE_AGENT_DESKTOP` profile, with a `<desktop_session>`
   block that carries the chat's random session id. The block is not stored
   with the message.
4. `POST /bridge/mcp` (streaming port) is an MCP server for the engine. It
   offers `shell`, `read_file`, `write_file`, `edit_file`, `list_dir`, `glob`,
   `grep`, `docker`, `wsl` and `run_tests`. Every tool takes the session id,
   which picks the chat and so the device. A call lives for up to ten
   minutes, or until the device has been silent for 45 seconds. One MCP
   request holds it for at most `AI_BRIDGE_HOLD_SECONDS` (default 40), so
   engine-side request timeouts never cut it off. A call still running then
   returns a `call_id`, and the `wait` tool picks up its result.

API answers and web streams write something at least every 10 seconds: SSE
`: ping` comments, or, for a non-streaming completion, whitespace before the
JSON body. Streaming completions also send the activity steps as
`reasoning_content`. A proxy read timeout of 30 seconds or more is enough.

Before an answer is final, every `salam` code block in it goes through the
Salam compiler (`AI_SALAM_BIN`, shipped in the image at `/srv/salam/salam`).
A whole program must compile; a fragment is wrapped in a main function and
only syntax errors count. If a block fails, the errors go back to the engine
in the same session and the model answers again, at most twice. Desktop chats
fall back to `AI_ENGINE_AGENT` when the engine has no `AI_ENGINE_AGENT_DESKTOP`
agent, and a turn the engine never starts fails after 45 seconds.

The proxy must send `/bridge/poll` and `/bridge/result` to the streaming port
with buffering off and a read timeout above 30 seconds. It must never expose
`/bridge/mcp` publicly.

Give only the desktop profile this MCP server in the engine's configuration:
a remote server at `http://127.0.0.1:8081/bridge/mcp` with the header
`Authorization: Bearer $AI_BRIDGE_SECRET`.
