const API = (process.env.API ?? "http://127.0.0.1:18090").replace(/\/$/, "");
const PROVIDERS = (process.env.PROVIDERS ?? "http://127.0.0.1:18095").replace(/\/$/, "");
const APP = (process.env.APP ?? "http://localhost:3000").replace(/\/$/, "");
const ADMIN = process.env.ADMIN_EMAIL ?? "admin@test.ir";

let passed = 0;
const failures = [];
function check(name, cond, detail) {
  if (cond) {
    passed += 1;
    console.log(`  ok   ${name}`);
  } else {
    failures.push(name);
    console.log(`  FAIL ${name}${detail === undefined ? "" : `: ${typeof detail === "string" ? detail : JSON.stringify(detail).slice(0, 400)}`}`);
  }
}

async function api(method, path, token, body) {
  const headers = {};
  if (token) headers.Authorization = `Bearer ${token}`;
  if (body !== undefined) headers["Content-Type"] = "application/json";
  const res = await fetch(API + path, { method, headers, body: body === undefined ? undefined : JSON.stringify(body) });
  let json = null;
  try {
    json = await res.json();
  } catch {}
  return { status: res.status, json: json ?? {} };
}

async function begin(provider = "google", extra = {}) {
  const r = await api("POST", `/auth/provider/${provider}/start`, undefined, { next: "", ...extra });
  return { status: r.status, url: r.json.url ?? "", state: r.json.state ?? "", error: r.json.error ?? "" };
}

function codeFor(url, claims) {
  const q = new URL(url).searchParams;
  const all = {
    iss: "https://accounts.google.com",
    aud: "g-client",
    exp: Math.floor(Date.now() / 1000) + 3600,
    nonce: q.get("nonce"),
    email_verified: true,
    ...claims,
  };
  return Buffer.from(JSON.stringify({ challenge: q.get("code_challenge"), claims: all })).toString("base64url");
}

async function finish(code, state, { token, error = "", bound = true, provider = "google" } = {}) {
  const r = await api("POST", `/auth/provider/${provider}/complete`, token, { code, state, error, bound });
  return { status: r.status, token: r.json.token ?? "", error: r.json.error ?? "", json: r.json };
}

async function signIn(claims) {
  const s = await begin();
  return finish(codeFor(s.url, claims), s.state);
}

const me = async (token) => (await api("GET", "/me", token)).json.user ?? {};

async function register(email, password = "password-123") {
  const r = await api("POST", "/auth/register", undefined, { name: "Google Tester", email, password });
  if (r.json.token) return r.json.token;
  return (await api("POST", "/auth/login", undefined, { email, password })).json.token ?? "";
}

async function viaProvider(provider, code) {
  const s = await begin(provider);
  return finish(code, s.state, { provider });
}

async function disabled() {
  const on = await api("GET", "/auth/providers");
  check("Google is not offered without credentials", on.json.google === false, on.json);
  const s = await begin();
  check("starting a Google sign in is refused cleanly", s.status === 400 && s.error === "unavailable", s);
  const stale = await finish("x", "0".repeat(48));
  check("completing one is refused cleanly", stale.status === 400 && stale.error === "missing", stale.json);
  const token = await register(`off${Date.now()}@dev.test`);
  const link = await api("POST", "/me/identities/google/start", token, { password: "password-123" });
  check("linking is refused cleanly", link.status === 400 && link.json.error === "unavailable", link);
  const list = await api("GET", "/me/identities", token);
  check("settings say Google is off", list.json.google === false && list.json.password === true, list.json);
}

async function enabled() {
  const tag = Date.now();
  const admin = await register(ADMIN);
  const on = await api("GET", "/auth/providers");
  check("Google is offered", on.json.google === true, on.json);

  const s = await begin();
  const q = new URL(s.url || "http://x").searchParams;
  check(
    "the authorization link carries the OpenID Connect parameters",
    s.url.startsWith(PROVIDERS) && q.get("client_id") === "g-client" && q.get("redirect_uri") === `${APP}/auth/callback/google` && q.get("response_type") === "code" && q.get("scope") === "openid email profile" && q.get("state") === s.state && (q.get("nonce") ?? "").length === 64 && q.get("code_challenge_method") === "S256" && (q.get("code_challenge") ?? "").length === 43,
    s.url,
  );

  const email = `new${tag}@gmail.com`;
  const who = { sub: `1${tag}`, email, name: "New Person" };
  const first = await signIn(who);
  check("a new Google user gets a session", first.token.length >= 32, first.json);
  const account = await me(first.token);
  check("the account is made from the Google profile", account.email === email && account.name === "New Person", account);
  check("signing in again reaches the same account", (await me((await signIn(who)).token)).id === account.id);
  const changed = await signIn({ ...who, email: `changed${tag}@gmail.com` });
  check("the account follows the Google subject, not the email", (await me(changed.token)).id === account.id, changed.json);
  const guess = await api("POST", "/auth/login", undefined, { email, password: "password-123" });
  check("a Google account has no guessable password", guess.status === 401);

  const once = await begin();
  const code = codeFor(once.url, who);
  await finish(code, once.state);
  const replay = await finish(code, once.state);
  check("a state used twice is refused", replay.error === "used" && !replay.token, replay.json);
  const elsewhere = await begin();
  const unbound = await finish(codeFor(elsewhere.url, who), elsewhere.state, { bound: false });
  check("a sign in finished in another browser is refused", unbound.error === "unbound" && !unbound.token, unbound.json);
  const wrongState = await finish(code, "f".repeat(48));
  check("an unknown state is refused", wrongState.error === "missing", wrongState.json);
  const figma = await begin("figma");
  const crossed = await finish(code, figma.state);
  check("a state made for another provider is refused", crossed.error === "missing", crossed.json);
  const refused = await begin();
  const denied = await finish("", refused.state, { error: "access_denied" });
  check("a refusal at Google is explained", denied.error === "denied", denied.json);
  const one = await begin();
  const two = await begin();
  const swapped = await finish(codeFor(two.url, who), one.state);
  check("a code from another attempt fails PKCE", swapped.error === "failed" && !swapped.token, swapped.json);

  const bad = [
    ["a wrong nonce", { nonce: "0".repeat(64) }],
    ["a wrong audience", { aud: "someone-else" }],
    ["a wrong authorized party", { azp: "someone-else" }],
    ["a wrong issuer", { iss: "https://evil.example" }],
    ["an expired token", { exp: 1 }],
    ["a missing subject", { sub: "" }],
  ];
  for (const [name, claims] of bad) {
    const r = await signIn({ sub: `2${tag}`, email: `bad${tag}@gmail.com`, ...claims });
    check(`an ID token with ${name} is refused`, r.error === "failed" && !r.token, r.json);
  }
  const unverified = await signIn({ sub: `3${tag}`, email: `unverified${tag}@gmail.com`, email_verified: false });
  check("an unverified email makes no account", unverified.error === "no_email" && !unverified.token, unverified.json);

  const mine = `pw${tag}@gmail.com`;
  const owner = await register(mine);
  const taken = await signIn({ sub: `4${tag}`, email: mine });
  check("Google never joins a password account by email", taken.error === "email_exists" && !taken.token, taken.json);
  const takeover = await signIn({ sub: `5${tag}`, email: ADMIN });
  check("an admin account is never joined by email", takeover.error === "email_exists" && !takeover.token, takeover.json);

  const gh = `gh${tag}@gmail.com`;
  const hub = await viaProvider("github", `gh|${tag}|hub${tag}|${gh}|1`);
  const joined = await signIn({ sub: `6${tag}`, email: gh });
  check("a Gmail address joins the passwordless account GitHub verified", joined.token && (await me(joined.token)).id === (await me(hub.token)).id, joined.json);
  const other = await signIn({ sub: `7${tag}`, email: gh });
  check("a second Google account does not join it", other.error === "email_exists", other.json);
  const corp = `corp${tag}@corp.test`;
  const corpHub = await viaProvider("github", `gh|${tag + 1}|corp${tag}|${corp}|1`);
  const loose = await signIn({ sub: `8${tag}`, email: corp });
  check("an address Google does not host never joins", loose.error === "email_exists", loose.json);
  const hosted = await signIn({ sub: `8${tag}`, email: corp, hd: "corp.test" });
  check("a Workspace address joins", hosted.token && (await me(hosted.token)).id === (await me(corpHub.token)).id, hosted.json);
  const fig = `fig${tag}@gmail.com`;
  await viaProvider("figma", `fg|fig${tag}|designer${tag}|${fig}`);
  const viaFigma = await signIn({ sub: `9${tag}`, email: fig });
  check("an account with an unverified Figma email is not joined", viaFigma.error === "email_exists", viaFigma.json);

  const noPassword = await api("POST", "/me/identities/google/start", owner, {});
  check("linking asks for the current password", noPassword.status === 403 && noPassword.json.error === "password", noPassword);
  const anonymous = await api("POST", "/me/identities/google/start", undefined, {});
  check("linking needs a session", anonymous.status === 401, anonymous);
  const linkStart = async (token) => (await api("POST", "/me/identities/google/start", token, { password: "password-123" })).json;
  const sub = `10${tag}`;
  const l = await linkStart(owner);
  const lcode = codeFor(l.url, { sub, email: `other${tag}@gmail.com` });
  const bare = await finish(lcode, l.state);
  check("a link cannot be finished without a session", bare.error === "unbound", bare.json);
  const stranger = await register(`stranger${tag}@dev.test`);
  const hijack = await finish(lcode, l.state, { token: stranger });
  check("a link cannot be finished by another account", hijack.error === "unbound", hijack.json);
  const linked = await finish(lcode, l.state, { token: owner });
  check("the owner links Google", linked.json.purpose === "link" && linked.json.ok === true && !linked.token, linked.json);
  check("and then signs in with it", (await me((await signIn({ sub, email: `other${tag}@gmail.com` })).token)).id === (await me(owner)).id);
  const list = await api("GET", "/me/identities", owner);
  check("settings list the linked account", list.json.password === true && list.json.identities.some((i) => i.provider === "google" && i.email === `other${tag}@gmail.com`), list.json);

  const l2 = await linkStart(stranger);
  const stolen = await finish(codeFor(l2.url, { sub, email: `other${tag}@gmail.com` }), l2.state, { token: stranger });
  check("one Google account cannot serve two accounts", stolen.json.ok === false && stolen.json.reason === "taken", stolen.json);
  const l3 = await linkStart(owner);
  const second = await finish(codeFor(l3.url, { sub: `11${tag}`, email: `x${tag}@gmail.com` }), l3.state, { token: owner });
  check("an account has one Google identity", second.json.ok === false && second.json.reason === "already", second.json);

  const unlinked = await api("DELETE", "/me/identities/google", owner);
  check("a password account can unlink Google", unlinked.status === 200, unlinked);
  const after = await signIn({ sub, email: `other${tag}@gmail.com` });
  check("the unlinked Google account no longer reaches it", after.token && (await me(after.token)).id !== (await me(owner)).id, after.json);
  const only = await api("DELETE", "/me/identities/google", after.token);
  check("the only sign in method cannot be unlinked", only.status === 409 && only.json.error === "last_method", only);

  const uid = (await me(first.token)).id;
  const set = await api("PUT", `/admin/users/${uid}/password`, admin, { password: "set-by-admin-123" });
  check("an admin can set a password on a Google account", set.status === 200, set);
  const withPassword = await api("POST", "/auth/login", undefined, { email, password: "set-by-admin-123" });
  check("which then signs in", withPassword.status === 200, withPassword);
  const still = await signIn(who);
  check("and Google still works", (await me(still.token)).id === uid, still.json);
  const now = await api("DELETE", "/me/identities/google", still.token);
  check("so Google can now be unlinked", now.status === 200, now);

  const secret = [...crypto.getRandomValues(new Uint8Array(24))].map((b) => b.toString(16).padStart(2, "0")).join("");
  const desk = await begin("google", { poll: secret });
  const handed = await finish(codeFor(desk.url, { sub: `12${tag}`, email: `desk${tag}@gmail.com` }), desk.state, { bound: false });
  check("the system browser hands a Google sign in to the app", handed.json.purpose === "handoff" && !handed.token, handed.json);
  const got = await api("POST", "/auth/provider-poll", undefined, { poll: secret });
  check("the app receives the session", got.json.status === "done" && got.json.token.length >= 32, got.json);
}

(process.env.GOOGLE_OFF_ONLY ? disabled() : enabled())
  .then(() => {
    console.log(`\n${passed} passed, ${failures.length} failed`);
    if (failures.length) {
      console.log(failures.join("\n"));
      process.exit(1);
    }
  })
  .catch((e) => {
    console.error(e);
    process.exit(1);
  });
