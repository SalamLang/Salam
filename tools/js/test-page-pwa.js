// Usage: node test-page-pwa.js DIR
// DIR holds the folders one, two, off, plain, split, share, shareget,
// sharegethash and sharehash written by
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
    site.asked.push(req.method === "GET" ? name : req.method + " " + name);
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
      manifest.icons
        .filter((i) => !i.purpose)
        .map((i) => i.sizes)
        .join() ===
        "48x48,72x72,96x96,128x128,144x144,152x152,192x192,256x256,384x384,512x512" &&
      manifest.icons
        .filter((i) => i.purpose === "maskable")
        .map((i) => i.sizes)
        .join() === "192x192,512x512" &&
      manifest.shortcuts[0].url === "./about",
    JSON.stringify(manifest),
  );
  const sizeOf = (dir, name) => {
    const file = path.join(root, dir, name);
    const head = fs.existsSync(file) ? fs.readFileSync(file) : Buffer.alloc(0);
    return head.length > 24 && head.readUInt32BE(1) === 0x504e470d
      ? head.readUInt32BE(16) + "x" + head.readUInt32BE(20)
      : "";
  };
  check(
    "every icon of the manifest is a PNG of the size it names",
    manifest.icons.every((i) => sizeOf("one", i.src) === i.sizes),
    JSON.stringify(manifest.icons),
  );
  check(
    "the worker keeps every icon for offline",
    manifest.icons.every((i) =>
      read("one", "sw.js").includes('"' + i.src + '"'),
    ),
  );
  const given = JSON.parse(read("icons", "manifest.webmanifest")).icons;
  check(
    "icons = [...] lists the given files and makes none of its own",
    given.map((i) => i.sizes + (i.purpose || "")).join() ===
      "96x96,512x512,192x192maskable,512x512maskable" &&
      given.every((i) => sizeOf("icons", i.src) === i.sizes),
    JSON.stringify(given),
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
  const cdp = await context.newCDPSession(page);
  const found = await cdp.send("Page.getInstallabilityErrors");
  check(
    "Chromium finds no installability error (a test context is always incognito)",
    found.installabilityErrors.filter((e) => e.errorId !== "in-incognito")
      .length === 0,
    JSON.stringify(found.installabilityErrors),
  );
  const app = await cdp.send("Page.getAppManifest");
  check(
    "Chromium reads the manifest without a parse error",
    app.errors.length === 0 && JSON.parse(app.data).icons.length === 12,
    JSON.stringify(app.errors),
  );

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

async function push(browser, site) {
  site.dir = "one";
  const context = await browser.newContext();
  await context.grantPermissions(["notifications"], { origin: site.base });
  const page = await context.newPage();
  const cdp = await context.newCDPSession(page);
  let registration = "";
  cdp.on("ServiceWorker.workerRegistrationUpdated", (e) => {
    for (const one of e.registrations)
      if (!one.isDeleted) registration = one.registrationId;
  });
  await cdp.send("ServiceWorker.enable");
  await page.goto(site.base + "/");
  await until(page, "seen", "ready");
  for (let i = 0; i < 50 && !registration; i++) await page.waitForTimeout(100);
  const deliver = async (data) => {
    await cdp.send("ServiceWorker.deliverPushMessage", {
      origin: site.base,
      registrationId: registration,
      data,
    });
  };
  const notices = () =>
    page.evaluate(async () => {
      const made = await (
        await navigator.serviceWorker.ready
      ).getNotifications();
      return made
        .map((n) => [n.title, n.body, n.tag, n.data.url].join(","))
        .sort();
    });
  let seen = [];
  const shown = async (count) => {
    for (let i = 0; i < 50 && seen.length < count; i++) {
      await page.waitForTimeout(100);
      seen = await notices();
    }
  };
  await deliver(
    JSON.stringify({ title: "New", body: "Order", tag: "a", url: "./about" }),
  );
  await shown(1);
  await deliver("plain words");
  await shown(2);
  const app = seen.find((n) => n.includes("plain words")) || "";
  check(
    "a push message is shown",
    seen.includes("New,Order,a,./about"),
    seen.join(" | "),
  );
  check(
    "a push of plain text takes the app name",
    app.endsWith(",plain words,,") && app.length > 14,
    seen.join(" | "),
  );
  const gone = await page.evaluate(
    () => new Promise((done) => window.__salam_pwa.unsubscribe(done)),
  );
  check("nothing to unsubscribe", gone === false, gone);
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
    .filter((f) => /^index\.r\d+\.[0-9a-f]{8}\.js$/.test(f));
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
    ).filter((src) => /index\.r\d+\.[0-9a-f]{8}\.js/.test(src || "")),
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

const fresh = process.env.SALAM_TEST_LANG === "fa" ? "تازه" : "New";
const manifestOf = (dir) =>
  JSON.parse(
    fs.readFileSync(path.join(root, dir, "manifest.webmanifest"), "utf8"),
  );

async function sharePage(browser, site, dir) {
  site.dir = dir;
  const context = await browser.newContext();
  await context.addInitScript(() => {
    window.badges = [];
    const set = (n) => {
      window.badges.push(n);
      return n === 3 ? Promise.reject(new Error("no")) : Promise.resolve();
    };
    Navigator.prototype.setAppBadge = set;
  });
  const page = await context.newPage();
  page.errors = [];
  page.on("pageerror", (e) => page.errors.push(e.message));
  await page.goto(site.base + "/");
  await page.evaluate(() =>
    navigator.serviceWorker.ready
      .then(
        () =>
          navigator.serviceWorker.controller ||
          new Promise((done) =>
            navigator.serviceWorker.addEventListener("controllerchange", done),
          ),
      )
      .then(() => true),
  );
  return page;
}

// what a browser does when the user picks the app in its share sheet
async function send(page, words, files) {
  await Promise.all([
    page.waitForNavigation(),
    page.evaluate(
      ([fields, list]) => {
        const form = document.createElement("form");
        form.method = "post";
        form.enctype = "multipart/form-data";
        form.action = new URL(
          "./salam-share",
          new URL("/", location.href),
        ).href;
        for (const [name, value] of Object.entries(fields)) {
          const box = document.createElement("textarea");
          box.name = name;
          box.value = value;
          form.append(box);
        }
        const all = new DataTransfer();
        for (const [name, type, body] of list)
          all.items.add(
            new File(
              [typeof body === "number" ? new Uint8Array(body) : body],
              name,
              { type },
            ),
          );
        const input = document.createElement("input");
        input.type = "file";
        input.multiple = true;
        input.name = "files";
        input.files = all.files;
        form.append(input);
        document.body.append(form);
        form.submit();
      },
      [words, files],
    ),
  ]);
}

const shareCaches = (page) =>
  page.evaluate(async () => {
    let n = 0;
    for (const name of await window.caches.keys())
      if (name.startsWith("salam-share "))
        n += (await (await window.caches.open(name)).keys()).length;
    return n;
  });

async function shared(browser, site) {
  const manifest = manifestOf("share");
  check(
    "the manifest asks for files",
    manifest.share_target.method === "POST" &&
      manifest.share_target.params.files[0].accept.join() ===
        "image/*,text/html,.txt",
    JSON.stringify(manifest.share_target),
  );
  check(
    "only shortcuts inside the app are in the manifest",
    manifest.shortcuts.map((s) => s.url).join() ===
      "./new?salam-shortcut=0,./?salam-shortcut=1",
    JSON.stringify(manifest.shortcuts),
  );
  const page = await sharePage(browser, site, "share");
  check(
    "the page knows what it was built with",
    await until(page, "can", "receives shortcuts"),
    await text(page, "can"),
  );
  check("nothing came yet", (await text(page, "came")) === "0");

  await send(
    page,
    { title: "A\ntitle", text: "some text", url: "javascript:alert(1)" },
    [
      ["../../p.png", "image/png", "abc"],
      ["x.html", "text/html", "<script>parent.hacked = 1</script>"],
      ["note.TXT", "", "words"],
      ["run.exe", "application/x-msdownload", "MZ"],
    ],
  );
  check("a share arrives", await until(page, "came", "1"));
  check(
    "on the page that receives shares",
    (await text(page, "where")) === fresh && page.url() === site.base + "/new",
    page.url(),
  );
  check(
    "with its title and text",
    /^A\s+title$/.test(await text(page, "title")) &&
      (await text(page, "text")) === "some text",
    await text(page, "title"),
  );
  check(
    "a script address is no link",
    (await text(page, "link")) === "",
    await text(page, "link"),
  );
  check(
    "the files it asked for, with safe names",
    (await text(page, "names")) ===
      "p.png image/png 3;x.html text/html 34;note.TXT application/octet-stream 5;",
    await text(page, "names"),
  );
  check("the other one is counted", (await text(page, "skipped")) === "1");
  const places = await page.$$eval(".place", (all) =>
    all.map((one) => one.textContent),
  );
  const read = (list) =>
    page.evaluate(
      (urls) =>
        Promise.all(
          urls.map((url) =>
            fetch(url)
              .then((res) => res.blob())
              .then(async (b) => b.type + " " + (await b.text()).slice(0, 8))
              .catch(() => "gone"),
          ),
        ).then((all) => all.join("|")),
      list,
    );
  const bodies = await read(places);
  check(
    "the files can be read, and html is not html any more",
    bodies ===
      "image/png abc|application/octet-stream <script>|application/octet-stream words",
    bodies,
  );
  check(
    "nothing of it went to the server",
    !site.asked.some((name) => name.startsWith("POST")),
  );
  check("nothing is left in the browser", (await shareCaches(page)) === 0);
  await page.click("#clear");
  check("ClearShare forgets it", await until(page, "names", ""));
  const after = await read(places);
  check("and frees the files", after === "gone|gone|gone", after);
  await page.reload();
  await page.waitForTimeout(300);
  check("a reload brings nothing back", (await text(page, "came")) === "0");

  await send(
    page,
    { title: "", text: "Look https://example.com/a.", url: "" },
    Array.from({ length: 22 }, (_, i) => ["n" + i + ".png", "image/png", "x"]),
  );
  await until(page, "came", "1");
  check(
    "a link in the text is found",
    (await text(page, "link")) === "https://example.com/a",
    await text(page, "link"),
  );
  check(
    "at most 20 files",
    (await page.$$(".place")).length === 20 &&
      (await text(page, "skipped")) === "2",
    await text(page, "skipped"),
  );
  await send(page, { title: "big" }, [
    ["big.png", "image/png", 101 * 1024 * 1024],
  ]);
  check("a share that is too large arrives", await until(page, "came", "1"));
  check(
    "without its file",
    (await text(page, "names")) === "" &&
      (await text(page, "skipped")) === "1" &&
      (await shareCaches(page)) === 0,
    await text(page, "names"),
  );

  for (const [query, opened, came] of [
    ["salam-shortcut=0", "/new", "0"],
    ["salam-shortcut=2", "none", "0"],
    ["salam-shortcut=3", "none", "0"],
    ["salam-shortcut=4", "none", "0"],
    ["salam-shortcut=99", "none", "0"],
    ["salam-shortcut=length", "none", "0"],
    ["salam-share=abc", "none", "0"],
  ]) {
    await page.goto(site.base + "/new?" + query + "&keep=a%20b");
    await page.waitForTimeout(200);
    check(
      "the address " + query,
      (await text(page, "opened")) === opened &&
        (await text(page, "came")) === came &&
        (await text(page, "where")) === fresh &&
        !page.url().includes("salam-") &&
        page.url().includes("keep="),
      (await text(page, "opened")) + " " + page.url(),
    );
  }
  await page.goto(site.base + "/new?keep=a%20b");
  check(
    "an address without a mark stays as it is",
    page.url() === site.base + "/new?keep=a%20b",
    page.url(),
  );

  await page.click("#three");
  check("the badge is set", await until(page, "badge", "set"));
  await page.click("#zero");
  check("the badge is cleared", await until(page, "badge", "cleared"));
  const badges = await page.evaluate(() => window.badges.join());
  check("the browser got both", badges === "3,0", badges);

  const scope = await page.evaluate(async () => {
    const reg = await navigator.serviceWorker.ready;
    const box = await window.caches.open("salam-share " + reg.scope);
    await box.put(reg.scope + "salam-share/a", new Response("{}"));
    window.__salam_pwa.remove();
    return reg.scope;
  });
  let left = "";
  for (let i = 0; i < 50; i++) {
    left = (await workers(page)) + " " + (await caches(page));
    if (left === "0 0 ") break;
    await page.waitForTimeout(100);
  }
  check("removing the app removes shares of " + scope, left === "0 0 ", left);
  check("no page errors", page.errors.length === 0, page.errors.join(" | "));
  await page.context().close();
}

async function sharedText(browser, site) {
  const target = manifestOf("shareget").share_target;
  check(
    "without share_files a share is a plain address",
    target.method === "GET" && target.action === "./new",
    JSON.stringify(target),
  );
  const page = await sharePage(browser, site, "shareget");
  await page.goto(
    site.base +
      "/new?title=Hi&text=see+https%3A%2F%2Fexample.com%2Fx%21&url=&keep=1",
  );
  check("its text arrives", await until(page, "title", "Hi"));
  check(
    "its link too, and the address is clean",
    (await text(page, "link")) === "https://example.com/x" &&
      (await text(page, "came")) === "1" &&
      page.url() === site.base + "/new?keep=1",
    page.url(),
  );
  await page.goto(site.base + "/?title=Hi");
  await page.waitForTimeout(200);
  check(
    "another page leaves its own address alone",
    (await text(page, "came")) === "0" && page.url().endsWith("/?title=Hi"),
    page.url(),
  );
  check("no page errors here", page.errors.length === 0, page.errors.join());
  await page.context().close();
}

async function sharedTextHash(browser, site) {
  const page = await sharePage(browser, site, "sharegethash");
  await page.goto(site.base + "/?title=Draft#/");
  await page.waitForTimeout(200);
  check(
    "another hash route leaves its own address alone",
    (await text(page, "came")) === "0" &&
      page.url() === site.base + "/?title=Draft#/",
    page.url(),
  );
  await page.goto(site.base + "/?title=Hi#/new");
  check(
    "a plain share reaches its hash route",
    (await until(page, "title", "Hi")) &&
      (await text(page, "where")) === fresh &&
      page.url() === site.base + "/#/new",
    page.url(),
  );
  check("and no errors there", page.errors.length === 0, page.errors.join());
  await page.context().close();
}

async function sharedHash(browser, site) {
  const manifest = manifestOf("sharehash");
  check(
    "with the hash router the mark comes before the hash",
    manifest.shortcuts[0].url === "./?salam-shortcut=0#/new",
    JSON.stringify(manifest.shortcuts),
  );
  const page = await sharePage(browser, site, "sharehash");
  await page.goto(site.base + "/?salam-shortcut=0#/new");
  check(
    "a shortcut opens its page",
    (await until(page, "opened", "/new")) &&
      (await text(page, "where")) === fresh &&
      page.url() === site.base + "/#/new",
    page.url(),
  );
  await send(page, { title: "Hash" }, [["a.bin", "", "1"]]);
  check(
    "a share opens its page",
    (await until(page, "title", "Hash")) &&
      (await text(page, "where")) === fresh &&
      page.url() === site.base + "/#/new" &&
      (await text(page, "names")) === "a.bin application/octet-stream 1;",
    page.url() + " " + (await text(page, "names")),
  );
  check("and no errors", page.errors.length === 0, page.errors.join(" | "));
  await page.context().close();
}

(async () => {
  const site = await serve();
  const browser = await chromium.launch({ executablePath: browserPath() });
  try {
    built();
    await offlineOnly(browser, site);
    await installable(browser, site);
    await push(browser, site);
    await storage(browser, site);
    await split(browser, site);
    await shared(browser, site);
    await sharedText(browser, site);
    await sharedTextHash(browser, site);
    await sharedHash(browser, site);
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
