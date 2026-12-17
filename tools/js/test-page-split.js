const fs = require("fs");
const http = require("http");
const path = require("path");
const { chromium } = require("playwright-core");

const dir = process.argv[2];
if (!dir) {
  console.error("usage: node test-page-split.js builddir [route ...]");
  console.error(
    "builddir holds index.html, index.js and index.rK.js from salam build --platform=web --minify of a many route app",
  );
  console.error(
    "each page shows a heading 'Page <name>' and a button that raises '.count'; the first route is the home page",
  );
  process.exit(2);
}
const routes = process.argv.slice(3).length
  ? process.argv.slice(3)
  : ["/", "/p1", "/p2", "/p3"];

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
const server = http.createServer((req, res) => {
  const p = decodeURIComponent(req.url.split("?")[0]);
  let f = path.join(root, p);
  if (!f.startsWith(root) || !fs.existsSync(f) || fs.statSync(f).isDirectory())
    f = path.join(root, "index.html");
  res.writeHead(200, { "content-type": types[path.extname(f)] || "text/html" });
  res.end(fs.readFileSync(f));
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
  const chunks = fs.readdirSync(root).filter((f) => /\.r\d+\.js$/.test(f));
  check("chunk files were emitted", chunks.length >= 3, chunks.length);
  await new Promise((r) => server.listen(0, "127.0.0.1", r));
  const base = "http://127.0.0.1:" + server.address().port;
  const browser = await chromium.launch({ executablePath: browserPath() });
  try {
    const page = await browser.newPage();
    const errors = [];
    const loaded = [];
    page.on("pageerror", (e) => errors.push(e.message));
    page.on("console", (m) => {
      if (m.type() === "error") errors.push(m.text());
    });
    page.on("request", (r) => {
      if (/\.r\d+\.js/.test(r.url()))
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
      (await heading()) === "Page " + name(routes[0]),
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
        (await heading()) === "Page " + name(r),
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
      (await heading()) === "Page " + name(r1),
      await heading(),
    );
    await page.click("button");
    await settle();
    check(
      "chunk handler updates state",
      (await count()) === "count 1",
      await count(),
    );
    await page.evaluate((u) => {
      const a = document.querySelector('a[href="' + u + '"]');
      a.click();
    }, routes[2]);
    await settle();
    await page.goBack();
    await settle();
    check(
      "back returns to " + r1,
      (await heading()) === "Page " + name(r1),
      await heading(),
    );
    await page.goForward();
    await settle();
    check(
      "forward goes to " + routes[2],
      (await heading()) === "Page " + name(routes[2]),
      await heading(),
    );

    const bad = routes[routes.length - 1];
    const pg2 = await browser.newPage();
    const errs2 = [];
    let hits = 0;
    pg2.on("console", (m) => {
      if (m.type() === "error" && /cannot load the code/.test(m.text()))
        errs2.push(m.text());
    });
    await pg2.route(/\.r\d+\.js/, (route) => {
      hits++;
      route.abort();
    });
    await pg2.goto(base + bad);
    await pg2.waitForTimeout(1500);
    check(
      "failed chunk reloads once and then reports",
      errs2.length === 1 && hits >= 2 && hits <= 4,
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
