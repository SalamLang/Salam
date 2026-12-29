const fs = require("fs");
const http = require("http");
const path = require("path");
const { chromium } = require("playwright-core");

const options = process.argv.slice(2).filter((a) => a.startsWith("--"));
const args = process.argv.slice(2).filter((a) => !a.startsWith("--"));
const option = (key, value) => {
  const found = options.find((a) => a.startsWith("--" + key + "="));
  return found ? found.slice(key.length + 3) : value;
};
const pageWord = option("page", "Page");
const countWord = option("count", "count");
const dir = args[0];
if (!dir) {
  console.error(
    "usage: node test-page-split.js [--page=word] [--count=word] builddir [route ...]",
  );
  console.error(
    "builddir holds index.html, index.js and index.rK.<hash>.js from salam build --platform=web --minify of a many route app",
  );
  console.error(
    "each page shows a heading 'Page <name>' and a button '#add' that raises '.count'; the first route is the home page",
  );
  console.error(
    "when the shell has '#total', '#visits' and a button '#shell', and the page has '#seen' and '.visit', the shared state is checked too",
  );
  process.exit(2);
}
const routes = args.slice(1).length
  ? args.slice(1)
  : ["/", "/p1", "/p2", "/p3"];
const policy = "script-src 'self' 'unsafe-inline'; object-src 'none'";

function browserPath() {
  const list = [
    process.env.CHROME,
    "/usr/bin/google-chrome",
    "/usr/bin/chromium",
    "/usr/bin/chromium-browser",
  ];
  for (const p of list) {
    if (p && fs.existsSync(p)) return p;
  }
  console.error("no browser found; set CHROME to a Chrome or Chromium binary");
  process.exit(2);
}

const root = path.resolve(dir);
const types = {
  ".html": "text/html",
  ".js": "text/javascript",
  ".css": "text/css",
};
let rewrite = null;
const server = http.createServer((req, res) => {
  const p = decodeURIComponent(req.url.split("?")[0]);
  let f = path.join(root, p);
  if (!f.startsWith(root) || !fs.existsSync(f) || fs.statSync(f).isDirectory())
    f = path.join(root, "index.html");
  res.writeHead(200, {
    "content-type": types[path.extname(f)] || "text/html",
    "content-security-policy": policy,
  });
  const body = fs.readFileSync(f);
  res.end(rewrite ? rewrite(path.basename(f), body.toString()) : body);
});

let failures = 0;
function check(name, ok, detail) {
  if (ok) console.log("PASS " + name);
  else {
    failures++;
    console.log(
      "FAIL " + name + (detail !== undefined ? " (" + detail + ")" : ""),
    );
  }
}

const name = (r) => (r === "/" ? "index" : r.slice(1));

(async () => {
  const chunks = fs
    .readdirSync(root)
    .filter((f) => /\.r\d+\.[0-9a-f]{8}\.js$/.test(f));
  check("chunk files were emitted", chunks.length >= 3, chunks.length);
  const source = (f) => fs.readFileSync(path.join(root, f), "utf8");
  check(
    "chunk names carry the hash their script registers, with a digit",
    chunks.every((f) => {
      const h = f.split(".")[2];
      return (
        /\d/.test(h) &&
        source(f).startsWith(
          "__salam_chunk(" + f.split(".")[1].slice(1) + ',"' + h + '",',
        )
      );
    }) && !/\.js\?h=/.test(source("index.js")),
    chunks.join(" "),
  );
  const scripts = chunks.concat("index.js").map(source);
  check(
    "no script uses eval or the Function constructor",
    !scripts.some((t) => /\beval\s*\(|\bnew Function\b/.test(t)),
  );
  check(
    "each chunk registers one function",
    chunks.every((f) =>
      /^__salam_chunk\(\d+,"[0-9a-f]{8}",function\([^)]*\)\{"use strict";/.test(
        source(f),
      ),
    ),
  );
  check(
    "a client only build ships no code for server rendered markup",
    !/hydration mismatch|embedded page state/.test(source("index.js")),
  );
  await new Promise((r) => server.listen(0, "127.0.0.1", r));
  const base = "http://127.0.0.1:" + server.address().port;
  const browser = await chromium.launch({ executablePath: browserPath() });
  try {
    const page = await browser.newPage();
    await page.addInitScript(() => {
      window.__policy = [];
      document.addEventListener("securitypolicyviolation", (e) =>
        window.__policy.push(e.violatedDirective + " " + e.blockedURI),
      );
    });
    const errors = [];
    const loaded = [];
    page.on("pageerror", (e) => errors.push(e.message));
    page.on("console", (m) => {
      if (m.type() === "error") errors.push(m.text());
    });
    page.on("request", (r) => {
      if (/\.r\d+\.[0-9a-f]{8}\.js/.test(r.url()))
        loaded.push(r.url().replace(/.*\//, "").replace(/\?.*/, ""));
    });
    const heading = () =>
      page.$eval("h1", (e) => e.textContent).catch(() => null);
    const count = () =>
      page.$eval(".count", (e) => e.textContent).catch(() => null);
    const settle = () => page.waitForTimeout(250);

    await page.goto(base + routes[0]);
    await settle();
    check(
      "home renders",
      (await heading()) === pageWord + " " + name(routes[0]),
      await heading(),
    );
    for (const r of routes) {
      await page.evaluate((u) => {
        const a = document.querySelector('a[href="' + u + '"]');
        if (a) a.click();
        else {
          history.pushState({}, "", u);
          dispatchEvent(new PopStateEvent("popstate"));
        }
      }, r);
      await settle();
      check(
        "navigate " + r,
        (await heading()) === pageWord + " " + name(r),
        await heading(),
      );
    }
    check(
      "chunks were fetched lazily",
      loaded.length >= routes.length - 1 && loaded.length < chunks.length + 1,
      loaded.join(","),
    );

    const r1 = routes[1];
    await page.goto(base + r1);
    await settle();
    check(
      "direct load of " + r1,
      (await heading()) === pageWord + " " + name(r1),
      await heading(),
    );
    const text = (sel) =>
      page.$eval(sel, (e) => e.textContent).catch(() => null);
    const number = async (sel) => {
      const found = /\d+/.exec((await text(sel)) || "");
      return found ? Number(found[0]) : null;
    };
    const visits = async () => (await page.$$(".visit")).length;
    const go = async (u) => {
      await page.evaluate((to) => {
        document.querySelector('a[href="' + to + '"]').click();
      }, u);
      await settle();
    };
    await page.click((await page.$("#add")) ? "#add" : "button");
    await settle();
    check(
      "chunk handler updates state",
      (await count()) === countWord + " 1",
      await count(),
    );
    if (await page.$("#total")) {
      check(
        "a split page writes state that the shell shows",
        (await number("#total")) === 1 && (await number("#visits")) === 1,
        (await text("#total")) + ", " + (await text("#visits")),
      );
      await page.click("#shell");
      await settle();
      check(
        "the shell writes state that a split page shows",
        (await number("#seen")) === 11 && (await number("#total")) === 11,
        await text("#seen"),
      );
      await page.click("#add");
      await settle();
      check(
        "a list and a condition of a split page follow the state",
        (await visits()) === 2 && (await page.$("#many")) !== null,
        await visits(),
      );
      await go(routes[2]);
      check(
        "a page loaded later reads the current state",
        (await number("#seen")) === 12 &&
          (await visits()) === 2 &&
          (await count()) === countWord + " 0",
        (await text("#seen")) + ", " + (await count()),
      );
      await page.click("#add");
      await settle();
      await go(r1);
      check(
        "a page shown again reads what another page wrote",
        (await number("#seen")) === 13 && (await visits()) === 3,
        await text("#seen"),
      );
    }
    await go(routes[2]);
    await page.goBack();
    await settle();
    check(
      "back returns to " + r1,
      (await heading()) === pageWord + " " + name(r1),
      await heading(),
    );
    await page.goForward();
    await settle();
    check(
      "forward goes to " + routes[2],
      (await heading()) === pageWord + " " + name(routes[2]),
      await heading(),
    );

    const broken = await page.evaluate(() => window.__policy.join(" | "));
    check("the policy without unsafe-eval was kept", broken === "", broken);

    const bad = routes[routes.length - 1];
    const damaged = {
      "a chunk that does not parse": (t) => t.replace("return function", "("),
      "a chunk of another build": (t) =>
        t.replace(/,"[0-9a-f]{8}",/, ',"00000000",'),
      "a chunk that throws": (t) =>
        t.replace('"use strict";', '"use strict";null.x;'),
      "a chunk without code": () => "",
    };
    for (const [what, change] of Object.entries(damaged)) {
      const pg = await browser.newPage();
      const reports = [];
      let loads = 0;
      pg.on("console", (m) => {
        if (/cannot load the code/.test(m.text())) reports.push(m.text());
      });
      pg.on("request", (q) => {
        if (/index\.js/.test(q.url())) loads++;
      });
      rewrite = (f, t) => (/\.r\d+\.[0-9a-f]{8}\.js$/.test(f) ? change(t) : t);
      await pg.goto(base + bad);
      for (let k = 0; k < 50 && !reports.length; k++)
        await pg.waitForTimeout(100);
      await pg.waitForTimeout(400);
      check(
        what + " reloads once and then reports",
        reports.length >= 1 && loads === 2,
        "errors=" + reports.length + " loads=" + loads,
      );
      rewrite = null;
      await pg.reload();
      const back = await pg
        .waitForSelector("h1", { timeout: 5000 })
        .then((h) => h.textContent())
        .catch(() => null);
      check(
        what + " recovers when the file is right again",
        back === pageWord + " " + name(bad),
        back,
      );
      await pg.close();
    }

    const pg2 = await browser.newPage();
    const errs2 = [];
    let hits = 0;
    pg2.on("console", (m) => {
      if (m.type() === "error" && /cannot load the code/.test(m.text()))
        errs2.push(m.text());
    });
    await pg2.route(/\.r\d+\.[0-9a-f]{8}\.js/, (route) => {
      hits++;
      route.abort();
    });
    await pg2.goto(base + bad);
    await pg2.waitForTimeout(1500);
    check(
      "failed chunk reloads once and then reports",
      errs2.length >= 1 && errs2.length <= 2 && hits >= 2 && hits <= 4,
      "errors=" + errs2.length + " requests=" + hits,
    );
    check(
      "failed chunk leaves the shell usable",
      (await pg2.$$("nav a")).length > 0,
    );
    check(
      "no uncaught errors on good loads",
      errors.length === 0,
      errors.join(" | "),
    );
  } finally {
    await browser.close();
    server.close();
  }
  process.exit(failures ? 1 : 0);
})();
