import { spawn } from "node:child_process";
import { once } from "node:events";

const BIN = process.env.AI_BIN;
const API = `http://127.0.0.1:${process.env.AI_PORT}`;
const ENV = { ...process.env, AI_ENGINE_FALLBACK_MODELS: "mock/backup-one,mock/backup-two" };

let passed = 0;
const failures = [];
function check(name, cond, detail) {
  if (cond) {
    passed += 1;
    console.log(`ok   ${name}`);
  } else {
    failures.push(name);
    console.log(`FAIL ${name}`, detail === undefined ? "" : JSON.stringify(detail).slice(0, 400));
  }
}

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

async function until(what, fn, seconds = 30) {
  const end = Date.now() + seconds * 1000;
  while (Date.now() < end) {
    const v = await fn();
    if (v) return v;
    await sleep(200);
  }
  console.log(`timed out waiting for ${what}`);
  return null;
}

let server = null;
let log = "";

async function start() {
  log = "";
  server = spawn(BIN, [], { env: ENV, stdio: ["ignore", "pipe", "pipe"] });
  server.stdout.on("data", (d) => (log += d));
  server.stderr.on("data", (d) => (log += d));
  const up = await until("the API", async () => (await fetch(`${API}/health`).catch(() => null))?.ok);
  if (!up || server.exitCode !== null) throw new Error(`the API did not start:\n${log}`);
}

async function stop() {
  if (server.exitCode !== null || server.signalCode !== null) return;
  const gone = once(server, "exit");
  server.kill("SIGKILL");
  await gone;
}

async function api(method, path, token, body) {
  const res = await fetch(`${API}${path}`, {
    method,
    headers: { "Content-Type": "application/json", ...(token ? { Authorization: `Bearer ${token}` } : {}) },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  return res.json().catch(() => null);
}

async function send(token, text) {
  const chat = (await api("POST", "/chats", token)).chat.id;
  const sent = await api("POST", `/chats/${chat}/messages`, token, { text });
  return `/chats/${chat}/messages/${sent.assistant.id}`;
}

const finished = (token, path) =>
  until(path, async () => {
    const got = await api("GET", path, token);
    return got?.status && got.status !== "pending" ? got : null;
  });

try {
  await start();
  const reg = await api("POST", "/auth/register", undefined, { name: "Restart", email: `restart-${Date.now()}@test.ir`, password: "password-123" });
  const token = reg.token;

  const unretried = await send(token, "rate limited restart");
  await stop();
  await start();
  const first = await finished(token, unretried);
  check("a turn not yet retried before a restart still gets the first fallback", first?.status === "done" && first.body.startsWith("Echo: rate limited restart via fallback one"), first);

  log = "";
  const retried = await send(token, "always limited restart");
  const before = await until("the first retry", async () => {
    await api("GET", retried, token);
    return log.includes("retrying with fallback 1 of 2");
  });
  check("the failed turn is retried before the restart", before, log.slice(-300));
  await stop();
  await start();
  const next = await until("the next retry", async () => {
    await api("GET", retried, token);
    return /retrying with fallback (\d+) of 2/.exec(log);
  });
  check("after a restart the retries go on from the saved count", next?.[1] === "2", log.slice(-300));

  const slow = await send(token, "plain restart slow: 6");
  await stop();
  await start();
  const plain = await finished(token, slow);
  check("a running turn finishes after a restart", plain?.status === "done" && plain.body.startsWith("Echo: plain restart"), plain);
} finally {
  if (server) await stop();
}

console.log(`${passed} passed, ${failures.length} failed`);
process.exit(failures.length ? 1 : 0);
