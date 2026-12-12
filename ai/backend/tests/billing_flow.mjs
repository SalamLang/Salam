const API = (process.env.API ?? "http://127.0.0.1:18090").replace(/\/$/, "");
const V1 = (process.env.V1 ?? "http://127.0.0.1:18091").replace(/\/$/, "");
const ADMIN = process.env.ADMIN_EMAIL ?? "admin@test.ir";
const HOURLY = Number(process.env.HOURLY ?? 12);
const DAY = 86400;
const RUN = Date.now().toString(36);
const BUYER = `buyer-${RUN}@test.ir`;
const HEAVY = `heavy-${RUN}@test.ir`;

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
  return { res, json };
}

async function account(email, name) {
  const r = await api("POST", "/auth/register", undefined, { name, email, password: "password-123" });
  if (r.res.status === 409) return (await api("POST", "/auth/login", undefined, { email, password: "password-123" })).json.token;
  return r.json.token;
}

const tokenOf = (url) => url.slice(url.lastIndexOf("/") + 1);
const back = (gateway, query) => fetch(`${API}/billing/callback/${gateway}?${query}`, { redirect: "manual" });

console.log("plans");
const plans = await api("GET", "/plans");
const ids = (plans.json?.plans ?? []).map((p) => p.id);
check("the plans are listed", plans.res.status === 200 && ids.join(",") === "free,plus,trial,pro,unlimited", ids);
const priced = Object.fromEntries((plans.json?.plans ?? []).map((p) => [p.id, p.price]));
check("the prices are 0, 3, 6 and 30 million toman, and the free plan runs one request at a time", priced.free === 0 && priced.plus === 3000000 && priced.pro === 6000000 && priced.unlimited === 30000000 && plans.json.plans.find((p) => p.id === "free").parallel === 1, priced);
const unlimited = plans.json.plans.find((p) => p.id === "unlimited");
const tierParallels = (unlimited?.tiers ?? []).map((t) => t.parallel).join(",");
check("the unlimited plan has no daily limit and selectable concurrent sessions", unlimited.api_daily === 0 && unlimited.chat_daily === 0 && unlimited.parallel === 1 && unlimited.days === 30 && tierParallels === "1,2,3,5,10", { unlimited, tierParallels });
check("all gateways are on and CityDesign Pay comes first", (plans.json.gateways ?? []).includes("zarinpal") && plans.json.gateways.includes("zibal") && plans.json.gateways[0] === "citydesign", plans.json.gateways);

console.log("a new account is free");
const admin = await account(ADMIN, "Admin");
const buyer = await account(BUYER, "Buyer");
const first = await api("GET", "/billing/subscription", buyer);
check("a new account is on the free plan", first.json?.subscription?.plan?.id === "free" && first.json.subscription.expires === 0, first.json);
check("the free plan reports its daily room and what is used", typeof first.json.subscription.api_used === "number" && first.json.subscription.plan.api_daily > 0, first.json.subscription);

console.log("checkout refuses what it should");
check("an unknown plan is refused", (await api("POST", "/billing/checkout", buyer, { plan: "gold", gateway: "zarinpal" })).res.status === 400);
check("the free plan cannot be bought", (await api("POST", "/billing/checkout", buyer, { plan: "free", gateway: "zarinpal" })).res.status === 400);
check("an unknown gateway is refused", (await api("POST", "/billing/checkout", buyer, { plan: "plus", gateway: "paypal" })).res.status === 400);
check("checkout needs a signed in account", (await api("POST", "/billing/checkout", undefined, { plan: "plus", gateway: "zarinpal" })).res.status === 401);

console.log("paying with zarinpal");
const start = await api("POST", "/billing/checkout", buyer, { plan: "plus", gateway: "zarinpal" });
check("checkout returns the gateway page and the amount", start.res.status === 200 && start.json.url.includes("/pg/StartPay/") && start.json.amount === 3000000, start.json);
const authority = tokenOf(start.json.url);
const pendingList = await api("GET", "/billing/payments", buyer);
check("the payment is written down as pending", pendingList.json.payments[0]?.status === "pending" && pendingList.json.payments[0].gateway === "zarinpal" && pendingList.json.payments[0].amount === 3000000, pendingList.json.payments[0]);
const done = await back("zarinpal", `Authority=${authority}&Status=OK`);
check("the gateway return sends the browser back to the app", done.status === 302 && (done.headers.get("location") ?? "").includes("payment=ok"), done.headers.get("location"));
const afterPay = await api("GET", "/billing/subscription", buyer);
const now = Math.floor(Date.now() / 1000);
check("the plan is active right away", afterPay.json.subscription.plan.id === "plus" && afterPay.json.subscription.source === "payment", afterPay.json.subscription);
check("it runs for thirty days", Math.abs(afterPay.json.subscription.expires - (now + 30 * DAY)) < 120, afterPay.json.subscription.expires - now);
const paidList = await api("GET", "/billing/payments", buyer);
check("the payment is marked paid with its reference and card", paidList.json.payments[0].status === "paid" && paidList.json.payments[0].ref === "987654321" && paidList.json.payments[0].card.endsWith("5995"), paidList.json.payments[0]);
const again = await back("zarinpal", `Authority=${authority}&Status=OK`);
const twice = await api("GET", "/billing/subscription", buyer);
check("coming back twice does not buy twice", again.status === 302 && (again.headers.get("location") ?? "").includes("payment=ok") && twice.json.subscription.expires === afterPay.json.subscription.expires, twice.json.subscription);

console.log("a payment the user walks away from");
const walk = await api("POST", "/billing/checkout", buyer, { plan: "pro", gateway: "zarinpal" });
const walkBack = await back("zarinpal", `Authority=${tokenOf(walk.json.url)}&Status=NOK`);
const stillPlus = await api("GET", "/billing/subscription", buyer);
check("a canceled payment leaves the plan alone", walkBack.status === 302 && (walkBack.headers.get("location") ?? "").includes("payment=canceled") && stillPlus.json.subscription.plan.id === "plus", walkBack.headers.get("location"));
const canceled = (await api("GET", "/billing/payments", buyer)).json.payments.find((p) => p.plan === "pro");
check("the canceled payment is written down as canceled", canceled?.status === "canceled", canceled);
const unknownBack = await back("zarinpal", "Authority=A0000000000000000000000000000000000&Status=OK");
check("a gateway return for an unknown payment fails safely", unknownBack.status === 302 && (unknownBack.headers.get("location") ?? "").includes("payment=failed"), unknownBack.headers.get("location"));

console.log("paying with zibal");
const zi = await api("POST", "/billing/checkout", buyer, { plan: "pro", gateway: "zibal" });
check("zibal checkout returns its start page", zi.res.status === 200 && zi.json.url.includes("/start/"), zi.json);
const ziBack = await back("zibal", `trackId=${tokenOf(zi.json.url)}&success=1&status=2`);
const afterZi = await api("GET", "/billing/subscription", buyer);
check("the zibal payment moves the account to the bigger plan", ziBack.status === 302 && afterZi.json.subscription.plan.id === "pro", afterZi.json.subscription);

console.log("paying with CityDesign Pay");
const GW = process.env.GATEWAY ?? "http://127.0.0.1:18098";
const cd = await api("POST", "/billing/checkout", buyer, { plan: "plus", gateway: "citydesign" });
check("checkout returns the CityDesign Pay page", cd.res.status === 200 && cd.json.url.includes("/pay/") && cd.json.amount === 3000000, cd.json);
const cdToken = tokenOf(cd.json.url);
const cdPending = (await api("GET", "/billing/payments", buyer)).json.payments.find((p) => p.id === cd.json.payment_id);
check("the CityDesign payment is written down as pending", cdPending?.status === "pending" && cdPending.gateway === "citydesign", cdPending);
const cdEarly = await back("citydesign/" + cd.json.payment_id, "cdp_status=paid");
check("a browser claiming success without a paid status does not pay", cdEarly.status === 302 && (cdEarly.headers.get("location") ?? "").includes("payment=pending"), cdEarly.headers.get("location"));
const cdStill = (await api("GET", "/billing/payments", buyer)).json.payments.find((p) => p.id === cd.json.payment_id);
check("the payment waits for the gateway", cdStill?.status === "pending", cdStill);
await fetch(`${GW}/mock/cdp/pay`, { method: "POST", body: JSON.stringify({ id: cdToken, status: "paid" }) });
const cdBack = await back("citydesign/" + cd.json.payment_id, "cdp_status=paid");
check("a paid inquiry settles the payment", cdBack.status === 302 && (cdBack.headers.get("location") ?? "").includes("payment=ok"), cdBack.headers.get("location"));
const cdPaid = (await api("GET", "/billing/payments", buyer)).json.payments.find((p) => p.id === cd.json.payment_id);
check("the bank reference and card are kept", cdPaid?.status === "paid" && cdPaid.ref === "778899" && cdPaid.card.endsWith("4321"), cdPaid);
const cdBad = await back("citydesign/999999999", "");
check("an unknown order fails safely", cdBad.status === 302 && (cdBad.headers.get("location") ?? "").includes("payment=failed"), cdBad.headers.get("location"));
const cdFail = await api("POST", "/billing/checkout", buyer, { plan: "plus", gateway: "citydesign" });
await fetch(`${GW}/mock/cdp/pay`, { method: "POST", body: JSON.stringify({ id: tokenOf(cdFail.json.url), status: "failed" }) });
const cdFailBack = await back("citydesign/" + cdFail.json.payment_id, "");
check("a failed inquiry marks the payment failed", (cdFailBack.headers.get("location") ?? "").includes("payment=failed") && (await api("GET", "/billing/payments", buyer)).json.payments.find((p) => p.id === cdFail.json.payment_id)?.status === "failed");

console.log("the hop page");
const hop = await api("POST", "/billing/checkout", buyer, { plan: "plus", gateway: "zibal" });
const hopGo = await fetch(`${API}/billing/pay/zibal/${tokenOf(hop.json.url)}`, { redirect: "manual" });
check("a pending payment hops on to the gateway start page", hopGo.status === 302 && (hopGo.headers.get("location") ?? "").includes("/start/" + tokenOf(hop.json.url)), hopGo.headers.get("location"));
const hopBad = await fetch(`${API}/billing/pay/zibal/999999999`, { redirect: "manual" });
check("an unknown payment does not hop anywhere", hopBad.status === 302 && (hopBad.headers.get("location") ?? "").includes("payment=failed"), hopBad.headers.get("location"));
await back("zibal", `trackId=${tokenOf(hop.json.url)}&success=0&status=3`);
const hopDone = await fetch(`${API}/billing/pay/zibal/${tokenOf(hop.json.url)}`, { redirect: "manual" });
check("a finished payment does not hop to the gateway again", hopDone.status === 302 && (hopDone.headers.get("location") ?? "").includes("payment=failed"), hopDone.headers.get("location"));

console.log("a payment whose callback never arrives");
const SWEEP = Number(process.env.SWEEP_SECONDS ?? 0);
if (SWEEP > 0) {
  const lost = await api("POST", "/billing/checkout", buyer, { plan: "plus", gateway: "zarinpal" });
  check("a checkout that is never returned from starts out pending", lost.res.status === 200 && (await api("GET", "/billing/payments", buyer)).json.payments[0].status === "pending", lost.json);
  let settled = null;
  for (let i = 0; i < Math.ceil((SWEEP * 3 + 10) / 2); i += 1) {
    await new Promise((r) => setTimeout(r, 2000));
    settled = (await api("GET", "/billing/payments", buyer)).json.payments.find((p) => p.id === lost.json.payment_id);
    if (settled && settled.status !== "pending") break;
  }
  check("the sweep settles it with the gateway without the user coming back", settled?.status === "paid" && settled.ref === "987654321", settled);
  const recovered = await api("GET", "/billing/subscription", buyer);
  check("the plan the user paid for is activated by the sweep", recovered.json.subscription.plan.id === "plus", recovered.json.subscription);
}

console.log("the admin side");
const forbidden = await api("GET", "/admin/subscriptions", buyer);
check("a normal account cannot see the subscriptions", forbidden.res.status === 403);
const grant = await api("POST", "/admin/subscriptions", admin, { email: BUYER, plan: "unlimited", note: "تست مدیر" });
check("an admin can give a paid plan away", grant.res.status === 201 && grant.json.plan === "unlimited", grant.json);
const granted = await api("GET", "/billing/subscription", buyer);
check("the gift is unlimited and lasts the plan days", granted.json.subscription.plan.id === "unlimited" && Math.abs(granted.json.subscription.expires - (now + 30 * DAY)) < 300 && granted.json.subscription.source === "admin", granted.json.subscription);
check("an account on a gifted plan can still buy or renew any plan", (await api("POST", "/billing/checkout", buyer, { plan: "unlimited", gateway: "zarinpal", parallel: 2 })).res.status === 200);
const active = await api("GET", "/admin/subscriptions", admin);
const mine = active.json.subscriptions.find((s) => s.user?.email === BUYER);
check("active subscriptions carry the user and the plan", mine?.plan === "unlimited" && mine.status === "active" && mine.note === "تست مدیر", mine);
check("every account appears once in the active list", active.json.subscriptions.filter((s) => s.user?.email === BUYER).length === 1, active.json.subscriptions.length);
const latest = await api("GET", "/admin/subscriptions?latest=1", admin);
check("the last subscription of each account can be listed", latest.json.subscriptions.some((s) => s.user?.email === BUYER), latest.json.subscriptions.length);
const payments = await api("GET", "/admin/payments", admin);
check("payments are listed with the account that paid", payments.res.status === 200 && payments.json.payments.some((p) => p.user?.email === BUYER && p.status === "paid"), payments.json.payments?.[0]);
check("the income adds up what was really paid", payments.json.income >= 3000000, payments.json.income);
const onlyPaid = await api("GET", "/admin/payments?status=canceled", admin);
check("payments can be filtered by state", onlyPaid.json.payments.every((p) => p.status === "canceled") && onlyPaid.json.payments.length > 0, onlyPaid.json.payments.length);
const drop = await api("DELETE", `/admin/subscriptions/${mine.id}`, admin);
const dropped = await api("GET", "/billing/subscription", buyer);
check("an admin can take a subscription back", drop.res.status === 200 && dropped.json.subscription.plan.id === "free", dropped.json.subscription);
const wrongTier = await api("POST", "/admin/subscriptions", admin, { email: BUYER, plan: "unlimited", parallel: 4 });
check("a gift cannot use a number of sessions the plan does not offer", wrongTier.res.status === 400 && wrongTier.json.error === "parallel", wrongTier.json);
await api("POST", "/admin/subscriptions", admin, { email: BUYER, plan: "unlimited", parallel: 5 });
const five = await api("GET", "/billing/subscription", buyer);
check("a gift keeps the chosen number of concurrent sessions", five.json.subscription.plan.parallel === 5, five.json.subscription.plan);
const listed5 = (await api("GET", "/admin/subscriptions", admin)).json.subscriptions.find((s) => s.user?.email === BUYER);
check("the admin list shows the number of sessions", listed5?.parallel === 5, listed5);
const short = await api("POST", "/admin/subscriptions", admin, { email: BUYER, plan: "unlimited", parallel: 5, hours: 2 });
const brief = await api("GET", "/billing/subscription", buyer);
check("a gift in hours starts now and ends after that many hours", short.res.status === 201 && Math.abs(brief.json.subscription.expires - (Math.floor(Date.now() / 1000) + 7200)) < 300, brief.json.subscription);
await api("DELETE", `/admin/subscriptions/${short.json.subscription_id}`, admin);

console.log("the plan decides the limits");
const heavy = await account(HEAVY, "Heavy");
const key = (await api("POST", "/keys", heavy, { name: "heavy" })).json.secret;
const ask = () => fetch(`${V1}/chat/completions`, { method: "POST", headers: { "Content-Type": "application/json", Authorization: `Bearer ${key}` }, body: JSON.stringify({ model: "salam", messages: [{ role: "user", content: "hi" }] }) });
let limited = 0;
for (let i = 0; i < HOURLY + 2; i += 1) {
  const r = await ask();
  if (r.status === 429) limited += 1;
  await r.text();
}
check("the free plan stops at its daily limit", limited > 0, limited);
await api("POST", "/admin/subscriptions", admin, { email: HEAVY, plan: "unlimited" });
const afterGift = await ask();
const giftBody = await afterGift.text();
check("the unlimited plan lifts the limit at once", afterGift.status === 200, `${afterGift.status} ${giftBody.slice(0, 120)}`);

const adminPlans = await api("GET", "/admin/plans", admin);
check("an admin lists every plan with its subscribers", adminPlans.res.status === 200 && adminPlans.json.plans.length >= 4 && typeof adminPlans.json.plans[0].subscribers === "number", adminPlans.json);
const nonAdminPlans = await api("PUT", "/admin/plans/free", heavy, { chat_daily: 999 });
check("a normal user cannot edit plans", nonAdminPlans.res.status === 403, nonAdminPlans.res.status);
const edited = await api("PUT", "/admin/plans/plus", admin, { chat_weekly: 123, api_5h: 7, price: 3100000, name_en: "Staff" });
check("an admin edits a plan", edited.res.status === 200 && edited.json.plan.chat_weekly === 123 && edited.json.plan.api_5h === 7, edited.json);
const listed = await api("GET", "/plans", null);
const plus = listed.json.plans.find((p) => p.id === "plus");
check("the public list shows the edit at once", plus.chat_weekly === 123 && plus.price === 3100000 && plus.name_en === "Staff", plus);
const created = await api("POST", "/admin/plans", admin, { id: "team", name: "تیم", price: 9000000, days: 30, chat_daily: 900, enabled: true });
check("an admin creates a plan", created.res.status === 201 && created.json.plan.id === "team", created.json);
check("a plan id cannot repeat", (await api("POST", "/admin/plans", admin, { id: "team", name: "x" })).res.status === 409);
await api("PUT", "/admin/plans/team", admin, { enabled: false });
const hidden = await api("GET", "/plans", null);
check("a disabled plan leaves the public list", !hidden.json.plans.some((p) => p.id === "team"));
const gift = await api("POST", "/admin/plans", admin, { id: "gone", name: "حذف", price: 1000, days: 30, chat_daily: 5, enabled: true });
await api("POST", "/admin/subscriptions", admin, { email: HEAVY, plan: "gone" });
check("a main plan cannot be removed", (await api("DELETE", "/admin/plans/plus?mode=retire", admin)).res.status === 400);
check("a plan needs a removal mode", (await api("DELETE", "/admin/plans/gone", admin)).res.status === 400);
check("a normal user cannot remove a plan", (await api("DELETE", "/admin/plans/gone?mode=retire", heavy)).res.status === 403);
const retired = await api("DELETE", "/admin/plans/gone?mode=retire", admin);
check("a plan can be removed from sale", retired.res.status === 200, retired.json);
check("a removed plan leaves the public and admin lists", !(await api("GET", "/plans", null)).json.plans.some((p) => p.id === "gone") && !(await api("GET", "/admin/plans", admin)).json.plans.some((p) => p.id === "gone"));
check("a removed plan cannot be bought", (await api("POST", "/billing/checkout", buyer, { plan: "gone", gateway: "citydesign" })).res.status === 400);
check("its subscribers keep it until it expires", (await api("GET", "/billing/subscription", heavy)).json.subscription.plan.id === "gone");
await api("DELETE", "/admin/plans/gone?mode=cancel", admin);
check("removing with cancel ends its subscriptions", (await api("GET", "/billing/subscription", heavy)).json.subscription.plan.id === "free");
const freeEdit = await api("PUT", "/admin/plans/free", admin, { price: 5, enabled: false });
check("the free plan stays free and on", freeEdit.json.plan.price === 0 && freeEdit.json.plan.enabled === true, freeEdit.json);
console.log(`\n${passed} passed, ${failures.length} failed`);
if (failures.length) process.exit(1);
