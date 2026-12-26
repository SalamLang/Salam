// Usage: node test-page-authsession.js PAGE
// PAGE is the file written by tools/bash/test-page-authsession.sh. The provider
// is https://id.test, answered here without any network.
const crypto = require("crypto");
const fs = require("fs");
const http = require("http");
const { chromium } = require("playwright-core");

const file = process.argv[2];
if (!file) {
  console.error("usage: node test-page-authsession.js PAGE");
  process.exit(2);
}

function browserPath() {
  const list = [
    process.env.CHROME,
    "/usr/bin/google-chrome",
    "/usr/bin/chromium",
    "/usr/bin/chromium-browser",
    "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
  ];
  for (const p of list) {
    if (p && fs.existsSync(p)) return p;
  }
  console.error("no browser found; set CHROME to a Chrome or Chromium binary");
  process.exit(2);
}

let failures = 0;
let total = 0;
function check(name, good, detail) {
  total++;
  if (good) return;
  failures++;
  console.log(
    "FAIL " + name + (detail === undefined ? "" : ": " + String(detail)),
  );
}

function serve() {
  const server = http.createServer((req, res) => {
    res.writeHead(200, { "content-type": "text/html; charset=utf-8" });
    res.end(
      req.url === "/" ? fs.readFileSync(file) : "<!doctype html><p>back</p>",
    );
  });
  return new Promise((done) => {
    server.listen(0, "127.0.0.1", () => {
      done({
        base: "http://127.0.0.1:" + server.address().port,
        close: () => {
          server.closeAllConnections();
          server.close();
        },
      });
    });
  });
}

const cors = { "access-control-allow-origin": "*" };

async function provider(context, idp) {
  await context.route("https://id.test/**", async (route) => {
    const req = route.request();
    const url = new URL(req.url());
    if (url.pathname === "/authorize") {
      idp.asked = url.searchParams;
      return route.fulfill({
        contentType: "text/html",
        body: '<!doctype html><a id="go" href="#">continue</a>',
      });
    }
    if (url.pathname !== "/token") return route.fulfill({ status: 404 });
    if (idp.token === "unreachable") return route.abort();
    const form = new URLSearchParams(req.postData() || "");
    idp.form = form;
    const proof = crypto
      .createHash("sha256")
      .update(form.get("code_verifier") || "")
      .digest("base64url");
    const good =
      idp.token === "ok" &&
      form.get("code") === "abc" &&
      form.get("redirect_uri") === idp.asked.get("redirect_uri") &&
      proof === idp.asked.get("code_challenge");
    return route.fulfill({
      status: good ? 200 : 400,
      headers: cors,
      contentType: "application/json",
      body: good
        ? '{"access_token":"tok-1","token_type":"Bearer"}'
        : '{"error":"invalid_grant"}',
    });
  });
}

const text = (page, id) => page.textContent("#" + id);

async function settle(page, want) {
  await page
    .waitForFunction(
      (w) => document.getElementById("status").textContent === w,
      want,
      { timeout: 5000 },
    )
    .catch(() => {});
  return text(page, "status");
}

async function open(page, idp) {
  idp.asked = null;
  const [popup] = await Promise.all([
    page.waitForEvent("popup", { timeout: 10000 }),
    page.click("#start"),
  ]);
  await popup.waitForSelector("#go");
  return popup;
}

async function leave(popup, address) {
  await popup.evaluate((to) => {
    location.href = to;
  }, address);
}

function answer(idp, base) {
  return base + "/done?code=abc&state=" + idp.asked.get("state");
}

async function run(browser, site) {
  const context = await browser.newContext();
  const idp = { token: "ok", asked: null, form: null };
  await provider(context, idp);
  const page = await context.newPage();
  const errors = [];
  page.on("pageerror", (e) => errors.push(e.message));
  await page.goto(site.base + "/");

  let popup = await open(page, idp);
  check(
    "the provider has no opener",
    await popup.evaluate(() => window.opener === null),
  );
  check(
    "the callback is on the page origin",
    idp.asked.get("redirect_uri") === site.base + "/done",
    idp.asked.get("redirect_uri"),
  );
  await page.waitForTimeout(500);
  check("waiting at the provider", (await text(page, "status")) === "open");
  const back = answer(idp, site.base);
  await leave(popup, back);
  let got = await settle(page, "token tok-1");
  check("the code is exchanged", got === "token tok-1", got);
  check(
    "the whole address is the result",
    (await text(page, "result")) === back,
  );
  check("the window is closed", popup.isClosed());

  popup = await open(page, idp);
  await leave(popup, site.base + "/done/more?code=abc");
  await page.waitForTimeout(700);
  check("a longer path is not taken", (await text(page, "status")) === "open");
  await page.click("#cancel");
  got = await settle(page, "cancelled");
  check("Cancel ends the session", got === "cancelled", got);
  check("Cancel closes the window", popup.isClosed());

  const other = await serve();
  popup = await open(page, idp);
  await leave(popup, answer(idp, other.base));
  await page.waitForTimeout(700);
  check("another port is not taken", (await text(page, "status")) === "open");
  await popup.close();
  got = await settle(page, "cancelled");
  check("closing the window cancels", got === "cancelled", got);
  other.close();

  for (const [mode, want] of [
    ["refuse", "error oauth.token_refused"],
    ["unreachable", "error oauth.token_failed"],
  ]) {
    idp.token = mode;
    popup = await open(page, idp);
    await leave(popup, answer(idp, site.base));
    got = await settle(page, want);
    check("token endpoint " + mode, got === want, got);
  }

  popup = await open(page, idp);
  await leave(popup, site.base + "/done?code=abc&state=forged");
  got = await settle(page, "error oauth.state_mismatch");
  check("a forged state is refused", got === "error oauth.state_mismatch", got);

  check("no page errors", errors.length === 0, errors.join("; "));
  await context.close();
}

(async () => {
  const site = await serve();
  const browser = await chromium.launch({ executablePath: browserPath() });
  try {
    await run(browser, site);
  } finally {
    await browser.close();
    site.close();
  }
  console.log(total - failures + "/" + total + " checks passed");
  process.exit(failures ? 1 : 0);
})().catch((e) => {
  console.error(e);
  process.exit(1);
});
