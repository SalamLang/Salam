const API = (process.env.API ?? "http://127.0.0.1:18090").replace(/\/$/, "");
const ADMIN = process.env.ADMIN_EMAIL ?? "admin@test.ir";

let passed = 0;
const failures = [];
function check(name, cond, detail) {
  if (cond) {
    passed += 1;
    console.log(`  ok   ${name}`);
  } else {
    failures.push(name);
    console.log(`  FAIL ${name}${detail === undefined ? "" : `: ${typeof detail === "string" ? detail : JSON.stringify(detail).slice(0, 500)}`}`);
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
  return { res, json };
}

async function account(email, name) {
  const r = await api("POST", "/auth/register", undefined, { name, email, password: "password-123" });
  if (r.res.status === 409) return (await api("POST", "/auth/login", undefined, { email, password: "password-123" })).json.token;
  return r.json.token;
}

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
async function ask(token, text, anyLang = false) {
  const chat = (await api("POST", "/chats", token, anyLang ? { any_lang: true } : {})).json.chat.id;
  return ask_in(token, chat, text);
}

async function ask_in(token, chat, text) {
  const sent = await api("POST", `/chats/${chat}/messages`, token, { text });
  const mid = sent.json?.assistant?.id;
  for (let i = 0; i < 150; i += 1) {
    const r = await api("GET", `/chats/${chat}/messages/${mid}`, token);
    if (r.json?.status && r.json.status !== "pending") return r.json.body;
    await sleep(300);
  }
  return "";
}

const admin = await account(ADMIN, "Admin");
const email = `policy-${Date.now()}@test.ir`;
const user = await account(email, "Policy User");
const me = (await api("GET", "/me", user)).json.user;

check("a user starts under the Salam-only policy", /agent=salam system=salam .*reminder=false/.test(await ask(user, "show policy")));

const denied = await api("PATCH", `/admin/users/${me.id}/policy`, user, { policy_system: "Answer plainly." });
check("a normal user cannot set operator text", denied.res.status === 403);
const text = await api("PATCH", `/admin/users/${me.id}/policy`, admin, { policy_system: "Answer plainly." });
check("an admin sets operator text for one user", text.res.status === 200 && text.json.user.policy_system === "Answer plainly.", text.json);
const gift = await api("POST", "/admin/subscriptions", admin, { email, plan: "plus", note: "policy test" });
check("a paid plan is given", gift.res.status === 201, gift.json);

check("a lifted account's chat stays under the Salam-only policy until it opts in", /agent=salam system=salam .*reminder=false/.test(await ask(user, "show policy")));
const free = await ask(user, "show policy", true);
check("the user is answered by the plain profile", /agent=raw/.test(free), free);
check("without the Salam policy text", !/system=salam/.test(free) && /reminder=false/.test(free), free);

const freeDevice = await api("POST", "/bridge/devices", user, { name: "Policy desktop", os: "macos" });
const freeAgentChat = await api("POST", "/chats", user, { device_id: freeDevice.json?.device.id, workspace: "/tmp/ws", any_lang: true });
const freeAgent = await ask_in(user, freeAgentChat.json?.chat.id, "show policy");
check("a lifted account's desktop chat uses the desktop plain profile", /agent=salam-agent-raw/.test(freeAgent), freeAgent);
check("without the Salam policy text in the desktop chat", !/system=salam/.test(freeAgent), freeAgent);

const other = await account(`policy-other-${Date.now()}@test.ir`, "Other User");
check("other users keep the limit", /agent=salam system=salam .*reminder=false/.test(await ask(other, "show policy")));

const otherDevice = await api("POST", "/bridge/devices", other, { name: "Policy desktop", os: "linux" });
const otherAgentChat = await api("POST", "/chats", other, { device_id: otherDevice.json?.device.id, workspace: "/tmp/ws" });
check("other users keep the limit in the desktop agent too", /agent=salam-agent system=salam/.test(await ask_in(other, otherAgentChat.json?.chat.id, "show policy")));

const listed = await api("GET", `/admin/users?q=${encodeURIComponent(email)}`, admin);
const row = listed.json?.users?.[0];
check("the admin list splits the dollar cost", row?.cost_in > 0 && row?.cost_out > 0 && Math.abs(row.cost_in + row.cost_out - 0.0048) < 0.0001, row);

const summary = await api("GET", "/admin/summary", admin);
const all = summary.json?.usage?.find((p) => p.key === "all");
check("the usage table splits cost into input and output", all?.chat?.cost > 0 && all.chat.cost_in > 0 && all.chat.cost_out > 0 && Math.abs(all.chat.cost_in + all.chat.cost_out - all.chat.cost) < 0.0001, all?.chat);

const specOff = await api("PUT", "/admin/plans/plus", admin, { salam_only: true });
check("the admin makes the paid plan Salam-only", specOff.res.status === 200, specOff.json);
check("and the plan spec applies at once", /agent=salam system=salam .*reminder=false/.test(await ask(user, "show policy")));
const specOn = await api("PUT", "/admin/plans/plus", admin, { salam_only: false });
check("the admin opens the plan again", specOn.res.status === 200, specOn.json);
const cancel = await api("DELETE", `/admin/subscriptions/${gift.json.subscription_id}`, admin);
check("the plan is canceled", cancel.res.status === 200 || cancel.res.status === 204, cancel.res.status);
check("a free account is under the Salam-only policy again", /agent=salam system=salam .*reminder=false/.test(await ask(user, "show policy")));

const fresh = await account(`policy-fresh-${Date.now()}@test.ir`, "Fresh User");
check("python in an unlabeled fence is sent back to be written in Salam", (await ask(fresh, "review then fix please")).startsWith("Rewritten in Salam"));
const spread = (await api("POST", "/chats", fresh, {})).json.chat.id;
const askMore = async (text) => {
  const sent = await api("POST", `/chats/${spread}/messages`, fresh, { text });
  for (let i = 0; i < 150; i += 1) {
    const r = await api("GET", `/chats/${spread}/messages/${sent.json.assistant.id}`, fresh);
    if (r.json?.status && r.json.status !== "pending") return r.json.body;
    await sleep(300);
  }
  return "";
};
const pieces = [await askMore("spread python please"), await askMore("spread python please"), await askMore("spread python please")];
check("small pieces of python stay alone at first", pieces[0].startsWith("One more part") && pieces[1].startsWith("One more part"), pieces);
check("but not once they add up across the conversation", pieces[2].startsWith("Rewritten in Salam"), pieces[2]);

const guestPost = (body) => fetch(`${API}/guest/messages`, { method: "POST", headers: { "Content-Type": "application/json", Origin: "https://www.salamlang.ir" }, body: JSON.stringify(body) });
const stuck = await guestPost({ text: "never start the answer" });
const stuckBody = await stuck.json();
check("a guest message the assistant never answers stays pending", stuck.status === 201 && typeof stuckBody.guest === "string", stuckBody);
const early = await guestPost({ guest: stuckBody.guest, text: "asking again" });
check("while it is running a second guest message is refused", early.status === 409 && (await early.json()).error === "busy");
await sleep(60000);
const later = await guestPost({ guest: stuckBody.guest, text: "guest hello again" });
const laterBody = await later.json();
check("an abandoned guest message no longer blocks the chat", later.status === 201 && laterBody.used === 2, laterBody);

const tg = await api("GET", "/admin/telegram", admin);
check("the admin sees Telegram sessions", tg.res.status === 200 && Array.isArray(tg.json.links) && Array.isArray(tg.json.guests) && typeof tg.json.online_links === "number", tg.json);
const tgDenied = await api("GET", "/admin/telegram", user);
check("only admins see Telegram sessions", tgDenied.res.status === 403);

const person = `Reg${Date.now()}`;
const agent = "Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Mobile Safari/537.36";
const signed = await fetch(`${API}/registrations`, {
  method: "POST",
  headers: { "Content-Type": "application/json", "User-Agent": agent, "Accept-Language": "fa-IR,fa;q=0.9", "X-Real-IP": "10.77.0.9" },
  body: JSON.stringify({
    role: "teacher", first_name: person, last_name: "100%_x", province: "تهران", city: "تهران", mobile: "09120000001",
    calendar: "jalali", birth_year: "1370", email: "reg@example.com", teaching_experience: "1to3", coding_experience: "3to5",
    lang: "fa", client_info: JSON.stringify({ screen: "412x915", timezone: "Asia/Tehran", extra: "dropped" }),
  }),
});
check("a registration is stored for the admin list", signed.status === 201, signed.status);
const regs = await api("GET", `/admin/registrations?q=${person}`, admin);
const reg = regs.json.registrations?.[0];
check("the admin finds a registration by name", regs.res.status === 200 && regs.json.total === 1 && reg?.first_name === person && reg?.mobile === "09120000001", regs.json);
check("the admin sees the device of a registration", reg?.agent === agent && reg?.os_label.includes("Android") && reg?.browser_label.includes("Chrome") && reg?.accept_language.startsWith("fa-IR"), reg);
check("only known client details are kept", reg?.client.screen === "412x915" && reg?.client.timezone === "Asia/Tehran" && reg?.client.extra === undefined, reg?.client);
check("the admin list counts registrations", regs.json.stats.teachers >= 1 && regs.json.stats.all >= 1 && regs.json.stats.week >= 1 && regs.json.provinces.some((p) => p.name === "تهران"), regs.json.stats);
const literal = await api("GET", `/admin/registrations?q=${encodeURIComponent("100%_x")}&role=teacher&province=${encodeURIComponent("تهران")}&all=1`, admin);
check("search treats percent and underscore as text", literal.json.total >= 1 && literal.json.registrations.every((r) => r.last_name === "100%_x"), literal.json.total);
const none = await api("GET", `/admin/registrations?q=${person}&role=student`, admin);
check("the role filter applies", none.json.total === 0, none.json);
const quoted = await api("GET", `/admin/registrations?q=${encodeURIComponent("' OR 1=1 --")}`, admin);
check("search text cannot change the query", quoted.res.status === 200 && quoted.json.total === 0, quoted.json);
const regDenied = await api("GET", "/admin/registrations", user);
check("only admins see registrations", regDenied.res.status === 403, regDenied.res.status);
const regAnon = await api("GET", "/admin/registrations");
check("registrations need a sign in", regAnon.res.status === 401, regAnon.res.status);

const pwEmail = `password-${Date.now()}@test.ir`;
const pwToken = await account(pwEmail, "Password User");
const pwId = (await api("GET", "/me", pwToken)).json.user.id;
const pwPath = `/admin/users/${pwId}/password`;
const signIn = (password) => api("POST", "/auth/login", undefined, { email: pwEmail, password });
const pwDenied = await api("PUT", pwPath, user, { password: "stolen-password" });
check("a normal user cannot set a password", pwDenied.res.status === 403, pwDenied.res.status);
const pwAnon = await api("PUT", pwPath, undefined, { password: "stolen-password" });
check("setting a password needs a sign in", pwAnon.res.status === 401, pwAnon.res.status);
const pwShort = await api("PUT", pwPath, admin, { password: "short" });
check("a short password is refused", pwShort.res.status === 400, pwShort.json);
const pwMissing = await api("PUT", "/admin/users/999999999/password", admin, { password: "brand-new-password" });
check("an unknown user is not found", pwMissing.res.status === 404, pwMissing.json);
const kept = await api("PUT", pwPath, admin, { password: "kept-session-password", keep_sessions: true });
check("an admin sets a password and keeps sessions", kept.res.status === 200 && kept.json.revoked === 0, kept.json);
check("the kept session still works", (await api("GET", "/me", pwToken)).res.status === 200);
const changed = await api("PUT", pwPath, admin, { password: "brand-new-password" });
check("setting a password signs the user out", changed.res.status === 200 && changed.json.revoked >= 1, changed.json);
check("the old session is gone", (await api("GET", "/me", pwToken)).res.status === 401);
check("the old password is refused", (await signIn("password-123")).res.status === 401);
check("the new password signs in", (await signIn("brand-new-password")).res.status === 200);
const pwProfile = await api("GET", `/admin/users/${pwId}/profile`, admin);
check("the profile records who set the password", pwProfile.json.has_password === true && pwProfile.json.password_set_by > 0 && pwProfile.json.password_set_at > 0, pwProfile.json);
const adminId = (await api("GET", "/me", admin)).json.user.id;
const padded = await api("PUT", `/admin/users/0${pwId}/password`, admin, { password: "padded-id-password" });
check("a padded id still reaches the same account", padded.res.status === 200 && (await signIn("padded-id-password")).res.status === 200, padded.json);
const own = await api("PUT", `/admin/users/${adminId}/password`, admin, { password: "password-123" });
check("an admin changes their own password and stays signed in", own.res.status === 200 && (await api("GET", "/me", admin)).res.status === 200, own.json);

console.log(`\n${passed} passed, ${failures.length} failed`);
if (failures.length) {
  console.log(failures.join("\n"));
  process.exit(1);
}
