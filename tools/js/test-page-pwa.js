// Usage: node test-page-pwa.js DIR
// DIR holds the folders one, two, off, plain and split written by
// tools/bash/test-page-pwa.sh.
const fs = require("fs");
const http = require("http");
const path = require("path");
const { chromium } = require("playwright-core");

const root = process.argv[2];
if (!root) {
  console.error("usage: node test-page-pwa.js DIR");
  process.exit(2);
}
const home = process.env.SALAM_TEST_LANG === "fa" ? "خانه" : "Home";
const about = process.env.SALAM_TEST_LANG === "fa" ? "درباره" : "About";
const FILE = "salamfs:f:/salamfs/documents/notes.txt";
const KEY = FILE.slice(8);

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

const types = {
  ".html": "text/html; charset=utf-8",
  ".js": "text/javascript",
  ".css": "text/css",
  ".png": "image/png",
  ".webmanifest": "application/manifest+json",
};

function serve() {
  const site = { dir: "one", asked: [] };
  const server = http.createServer((req, res) => {
    const name = decodeURIComponent(req.url.split("?")[0]);
    site.asked.push(name);
    const dir = path.join(root, site.dir);
    let file = path.join(dir, name);
    if (fs.existsSync(file) && fs.statSync(file).isDirectory())
      file = path.join(file, "index.html");
    let status = 200;
    if (!fs.existsSync(file)) {
      status = 404;
      file = path.join(dir, "404.html");
      if (!fs.existsSync(file) && !path.extname(name)) {
        status = 200;
        file = path.join(dir, "index.html");
      }
      if (!fs.existsSync(file)) return res.writeHead(404).end();
    }
    res.writeHead(status, {
      "content-type": types[path.extname(file)] || "application/octet-stream",
      "cache-control": "no-cache",
    });
    res.end(fs.readFileSync(file));
  });
  return new Promise((done) => {
    server.listen(0, "127.0.0.1", () => {
      site.base = "http://127.0.0.1:" + server.address().port;
      site.close = () => {
        server.closeAllConnections();
        server.close();
      };
      done(site);
    });
  });
}

const text = (page, id) => page.textContent("#" + id).catch(() => null);
async function until(page, id, want) {
  try {
    await page.waitForFunction(
      ([i, w]) => {
        const el = document.getElementById(i);
        return el && el.textContent === w;
      },
      [id, want],
      { timeout: 15000 },
    );
    return true;
  } catch (e) {
    return false;
  }
}
const workers = (page) =>
  page.evaluate(() =>
    navigator.serviceWorker
      .getRegistrations()
      .then((all) => all.length + " " + (all[0] && all[0].waiting ? 1 : 0)),
  );
const caches = (page) =>
  page.evaluate(() => window.caches.keys().then((all) => all.join("|")));

function built() {
  const read = (dir, name) => {
    const file = path.join(root, dir, name);
    return fs.existsSync(file) ? fs.readFileSync(file, "utf8") : "";
  };
  const plain = read("plain", "index.html");
  check(
    "a build without the keys has no worker and no manifest",
    !fs.existsSync(path.join(root, "plain", "sw.js")) &&
      !fs.existsSync(path.join(root, "plain", "manifest.webmanifest")) &&
      plain.length > 0 &&
      !/rel="manifest"|serviceWorker|window\.__salam_store/.test(plain),
  );
  const manifest = JSON.parse(read("one", "manifest.webmanifest"));
  check(
    "the manifest has what an install needs",
    manifest.name &&
      manifest.start_url === "./" &&
      manifest.scope === "./" &&
      manifest.display === "standalone" &&
      manifest.icons[0].sizes === "512x512" &&
      manifest.shortcuts[0].url === "./about",
    JSON.stringify(manifest),
  );
  const again = read("one", "sw.js");
  check(
    "another theme color makes another worker",
    again && again !== read("two", "sw.js"),
  );
  check(
    "pwa = false leaves a worker without a fetch handler",
    read("off", "sw.js") && !read("off", "sw.js").includes('"fetch"'),
  );
}

async function installable(browser, site) {
  site.dir = "one";
  const context = await browser.newContext();
  const page = await context.newPage();
  const errors = [];
  page.on("pageerror", (e) => errors.push(e.message));
  await page.goto(site.base + "/");
  check("the worker gets ready", await until(page, "seen", "ready"));
  check("one worker", (await workers(page)) === "1 0", await workers(page));

  await context.setOffline(true);
  await page.reload();
  check("the home page opens offline", (await text(page, "where")) === home);
  await page.goto(site.base + "/about");
  check("a route opens offline", (await text(page, "where")) === about);
  await page.goto(site.base + "/nowhere/at/all");
  check(
    "an unknown address still shows the app offline",
    (await text(page, "line")) !== null,
  );
  await context.setOffline(false);

  await page.goto(site.base + "/");
  check("the app still says ready", await until(page, "seen", "ready"));
  site.dir = "two";
  await page.reload();
  check(
    "a new version is offered",
    await until(page, "seen", "ready update"),
    await text(page, "seen"),
  );
  check("it waits", (await workers(page)) === "1 1", await workers(page));
  const before = await caches(page);
  check("two versions are saved", before.split("|").length === 2, before);
  await Promise.all([page.waitForNavigation(), page.click("#update")]);
  check("the update is applied", await until(page, "seen", "ready"));
  const after = await caches(page);
  check(
    "the old files are gone",
    after.split("|").length === 1 && before.includes(after),
    after,
  );

  site.dir = "off";
  await page.reload();
  await page.evaluate(() =>
    navigator.serviceWorker
      .getRegistrations()
      .then((all) =>
        Promise.all(all.map((one) => one.update().catch(() => {}))),
      ),
  );
  let left = "";
  for (let i = 0; i < 50; i++) {
    left = (await workers(page)) + " " + (await caches(page));
    if (left === "0 0 ") break;
    await page.waitForTimeout(100);
  }
  check("pwa = false removes the worker and its files", left === "0 0 ", left);
  await page.reload();
  check("the page works without it", (await text(page, "where")) === home);
  check("nothing comes back", (await workers(page)) === "0 0");

  site.dir = "one";
  await page.goto(site.base + "/");
  await until(page, "seen", "ready");
  await page.click("#remove");
  for (let i = 0; i < 50; i++) {
    left = (await workers(page)) + " " + (await caches(page));
    if (left === "0 0 ") break;
    await page.waitForTimeout(100);
  }
  check("Remove takes the offline copy away", left === "0 0 ", left);
  check("no page errors", errors.length === 0, errors.join(" | "));
  await context.close();
}

async function offlineOnly(browser, site) {
  site.dir = "plain";
  const context = await browser.newContext();
  const page = await context.newPage();
  await page.goto(site.base + "/");
  await page.waitForTimeout(300);
  check(
    "a plain build registers nothing",
    (await workers(page)) === "0 0" && (await caches(page)) === "",
  );
  await context.close();
}

const local = (page, name) =>
  page.evaluate((n) => localStorage.getItem(n), name);
const record = (page) =>
  page.evaluate(
    (key) =>
      new Promise((done) => {
        const open = indexedDB.open("salam-fs", 1);
        open.onupgradeneeded = () => open.result.createObjectStore("files");
        open.onsuccess = () => {
          const get = open.result
            .transaction("files")
            .objectStore("files")
            .get(key);
          get.onsuccess = () => {
            open.result.close();
            done(get.result ? get.result.v.length : -1);
          };
        };
      }),
    KEY,
  );

function fill() {
  let size = 1000000;
  let n = Date.now();
  while (size > 0) {
    try {
      localStorage.setItem("filler" + n++, "y".repeat(size));
    } catch (e) {
      size = Math.floor(size / 2);
    }
  }
}

async function storage(browser, site) {
  site.dir = "one";
  const context = await browser.newContext({ serviceWorkers: "block" });
  let page = await context.newPage();
  await page.goto(site.base + "/icon-that-is-not-there.png");
  await page.evaluate((n) => localStorage.setItem(n, "x".repeat(300000)), FILE);
  await page.goto(site.base + "/");
  check(
    "a file an older build saved is still there",
    await until(page, "line", "300000"),
    await text(page, "line"),
  );
  check(
    "reading does not move it",
    (await local(page, FILE)) !== null && (await record(page)) === -1,
  );
  await page.click("#big");
  check("a big file is accepted", await until(page, "line", "600000 saved"));
  await page.click("#flush");
  check("it gets written", await until(page, "kept", "kept"));
  check(
    "the new file replaced the old one",
    (await local(page, FILE)) === null && (await record(page)) === 600000,
    await record(page),
  );
  await page.reload();
  check("it is there after a reload", await until(page, "line", "600000"));

  const other = await context.newPage();
  await other.goto(site.base + "/");
  await until(other, "line", "600000");
  await page.click("#small");
  check("a small file replaces it", await until(page, "line", "5 saved"));
  await page.click("#flush");
  await until(page, "kept", "kept");
  check(
    "the big one is gone",
    (await local(page, FILE)) === "aaaaa" && (await record(page)) === -1,
  );
  check(
    "another tab reads the new file",
    (await other.evaluate((n) => window.__salam_store.getItem(n), FILE)) ===
      "aaaaa",
  );
  await page.click("#big");
  await page.click("#flush");
  await until(page, "kept", "kept");
  await other.waitForTimeout(200);
  check(
    "and the next big one",
    ((await other.evaluate((n) => window.__salam_store.getItem(n), FILE)) || "")
      .length === 600000,
  );
  await other.close();

  const unfinished = await page.evaluate(
    ([name, key]) => {
      const store = window.__salam_store;
      localStorage.setItem("salamfs-idb:" + key, "a token of a lost write");
      localStorage.setItem(name, "older");
      return store.pending();
    },
    [FILE, KEY],
  );
  check("nothing is waiting", unfinished === 0, unfinished);
  await page.reload();
  check(
    "a write that never finished leaves the older file",
    await until(page, "line", "5"),
    await text(page, "line"),
  );

  await page.click("#big");
  await page.click("#flush");
  await until(page, "kept", "kept");
  await context.addInitScript(() => {
    if (location.hash === "#broken")
      Object.defineProperty(window, "indexedDB", { value: undefined });
  });
  page = await context.newPage();
  await page.goto(site.base + "/#broken");
  await until(page, "line", "none");
  await page.click("#small");
  check(
    "a file that cannot be read is not written over",
    await until(page, "line", "none refused"),
    await text(page, "line"),
  );
  page = await context.newPage();
  await page.goto(site.base + "/");
  check("and it is back later", await until(page, "line", "600000"));
  const gone = await page.evaluate((name) => {
    const store = window.__salam_store;
    store.removeItem(name);
    return new Promise((done) =>
      store.flush((good) => done(good + " " + store.getItem(name))),
    );
  }, FILE);
  check("a removed file is gone", gone === "true null", gone);
  await page.reload();
  check("also after a reload", await until(page, "line", "none"));

  await page.goto(site.base + "/icon-that-is-not-there.png");
  await page.evaluate(fill);
  await page.goto(site.base + "/");
  await page.click("#small");
  check(
    "a full localStorage is no limit",
    await until(page, "line", "5 saved"),
  );
  await page.click("#flush");
  await until(page, "kept", "kept");
  await page.reload();
  check("the file survives", await until(page, "line", "5"));

  await page.evaluate(
    (name) =>
      new Promise((done) => {
        window.__salam_store.removeItem(name);
        window.__salam_store.flush(done);
      }),
    FILE,
  );
  await page.goto(site.base + "/icon-that-is-not-there.png");
  await page.evaluate((name) => {
    const first = Object.keys(localStorage).find((k) => k.startsWith("filler"));
    localStorage.removeItem(first);
    localStorage.setItem(name, "older");
  }, FILE);
  await page.evaluate(fill);
  await page.goto(site.base + "/");
  check("the older small file is there", await until(page, "line", "5"));
  await page.click("#big");
  await page.click("#flush");
  await until(page, "kept", "kept");
  await page.reload();
  check(
    "a big file replaces it in a full localStorage",
    await until(page, "line", "600000"),
    await text(page, "line"),
  );
  await context.close();
}

async function split(browser, site) {
  site.dir = "split";
  const parts = fs
    .readdirSync(path.join(root, "split"))
    .filter((f) => /^index\.r\d+\.js$/.test(f));
  const worker = fs.readFileSync(path.join(root, "split", "sw.js"), "utf8");
  check("the page has route scripts", parts.length >= 3, parts.length);
  check(
    "the worker saves every route script",
    parts.every((f) => worker.includes(JSON.stringify(f))),
  );
  const script = fs.readFileSync(path.join(root, "split", "index.js"), "utf8");
  check(
    "the page waits for its files",
    script.includes("window.__salam_store.open("),
  );
  const context = await browser.newContext();
  const page = await context.newPage();
  const shows = (name) =>
    page
      .waitForFunction(
        (n) =>
          document.getElementById("add") &&
          document.querySelector("h1").textContent.endsWith(" " + n),
        name,
        { timeout: 15000 },
      )
      .then(
        () => true,
        () => false,
      );
  await page.goto(site.base + "/p2");
  check("a route with its own script opens", await shows("p2"));
  const from = await page.evaluate(() =>
    Array.from(document.querySelectorAll("script"), (s) =>
      s.getAttribute("src"),
    ).filter((src) => /index\.r\d+\.js/.test(src || "")),
  );
  check(
    "route scripts load from the folder of the main script",
    from.length > 0 && from.every((src) => src.startsWith(site.base + "/")),
    from.join(" "),
  );
  await page.evaluate(() => navigator.serviceWorker.ready.then(() => true));
  await context.setOffline(true);
  await page.goto(site.base + "/p3");
  check("a route not visited before opens offline", await shows("p3"));
  await context.close();
}

(async () => {
  const site = await serve();
  const browser = await chromium.launch({ executablePath: browserPath() });
  try {
    built();
    await offlineOnly(browser, site);
    await installable(browser, site);
    await storage(browser, site);
    await split(browser, site);
  } finally {
    await browser.close();
    site.close();
  }
  console.log(
    failures
      ? failures + " of " + total + " checks failed"
      : total + " checks passed",
  );
  process.exit(failures ? 1 : 0);
})().catch((e) => {
  console.error(e);
  process.exit(1);
});
