const fs = require("fs");
const http = require("http");
const path = require("path");
const { chromium } = require("playwright-core");

const root = process.argv[2];
const lang = process.argv[3] || "en";
if (!root) {
  console.error("usage: node test-page-head.js PUBLIC_DIR [en|fa]");
  console.error(
    "PUBLIC_DIR is the build of tests/<lang>/ssr/head, or the http URL of its server",
  );
  process.exit(2);
}

const words = {
  en: {
    site: "Site words",
    home: "Home words",
    about: 'About "quoted" & <marked> words',
    article: "Words about ",
    other: "fa",
    siteTitle: "Head site",
    post: 'Hello "post" & <more>',
    summary: "A first post",
    note: "note ",
    noteTitle: "Note ",
    missing: "missing words",
    siteLang: "en",
    siteDir: "ltr",
    otherLang: "fa",
    otherDir: "rtl",
  },
  fa: {
    site: "واژه‌های سایت",
    home: "واژه‌های خانه",
    about: 'واژه‌های "نقل" & <نشان> درباره',
    article: "واژه‌هایی درباره ",
    other: "en",
    siteTitle: "سایت سرصفحه",
    post: 'سلام "نوشته" & <بیشتر>',
    summary: "نخستین نوشته",
    note: "یادداشت ",
    noteTitle: "یادداشت ",
    missing: "واژه‌های گمشده",
    siteLang: "fa",
    siteDir: "rtl",
    otherLang: "en",
    otherDir: "ltr",
  },
}[lang];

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

const types = {
  ".html": "text/html; charset=utf-8",
  ".js": "text/javascript",
  ".css": "text/css",
};

function serve(req, res) {
  const p = decodeURIComponent(req.url.split("?")[0]);
  let file = path.join(root, p);
  if (fs.existsSync(file) && fs.statSync(file).isDirectory()) {
    file = path.join(file, "index.html");
  }
  const found = fs.existsSync(file);
  if (!found) file = path.join(root, "404.html");
  res.writeHead(found ? 200 : 404, {
    "content-type": types[path.extname(file)] || "text/plain",
  });
  res.end(fs.readFileSync(file));
}

let failures = 0;
function check(name, ok, detail) {
  if (ok) {
    console.log("PASS " + name);
  } else {
    failures++;
    console.log(
      "FAIL " + name + (detail !== undefined ? " (" + detail + ")" : ""),
    );
  }
}

const site = {
  description: [words.site],
  "og:image": ["https://example.com/site.png"],
};
const home = {
  description: [words.home],
  "og:title": [lang === "en" ? "Home card" : "کارت خانه"],
  "og:image": ["https://example.com/site.png"],
};
const about = {
  description: [words.about],
  canonical: ["https://example.com/about"],
  robots: ["noindex"],
  "og:image": ["https://example.com/about.png"],
  "og:url": ["https://example.com/about"],
  "og:type": ["article"],
  "twitter:card": ["summary"],
  alternates: [
    words.other + " https://example.com/" + words.other + "/about",
    "x-default https://example.com/about",
  ],
};
const article = (slug) => ({
  description: [words.article + slug],
  canonical: ["https://example.com/article/" + slug],
  "og:image": ["https://example.com/site.png"],
  alternates: [
    words.other + " https://example.com/" + words.other + "/article/" + slug,
  ],
});

const post = {
  description: [words.summary],
  canonical: ["https://example.com/post/hello"],
  "og:image": ["https://example.com/site.png"],
};
const lost = {
  description: [words.site],
  canonical: ["https://example.com/post/lost"],
  "og:image": ["https://example.com/site.png"],
};

(async () => {
  const live = root.startsWith("http://");
  const server = http.createServer(serve);
  await new Promise((r) => server.listen(0, "127.0.0.1", r));
  const origin = live
    ? root.replace(/\/$/, "")
    : "http://127.0.0.1:" + server.address().port;
  const browser = await chromium.launch({ executablePath: browserPath() });
  const page = await browser.newPage();
  const errors = [];
  page.on("pageerror", (e) => errors.push(e.message));
  const read = () =>
    page.evaluate(() => {
      const all = (selector, attr) =>
        Array.from(document.head.querySelectorAll(selector), (e) =>
          e.getAttribute(attr),
        );
      const out = {
        canonical: all('link[rel="canonical"]', "href"),
        robots: all('meta[name="robots"]', "content"),
        description: all('meta[name="description"]', "content"),
        "twitter:card": all('meta[name="twitter:card"]', "content"),
        alternates: Array.from(
          document.head.querySelectorAll('link[rel="alternate"]'),
          (e) => e.getAttribute("hreflang") + " " + e.getAttribute("href"),
        ),
      };
      for (const k of ["og:title", "og:image", "og:url", "og:type"]) {
        out[k] = all('meta[property="' + k + '"]', "content");
      }
      return out;
    });
  const wrong = (got, want) =>
    Object.keys(got)
      .filter((k) => !(k === "og:title" && want[k] === undefined && got[k][0]))
      .filter((k) => JSON.stringify(got[k]) !== JSON.stringify(want[k] || []))
      .map((k) => k + "=" + JSON.stringify(got[k]));
  const has = async (name, want) => {
    const stop = Date.now() + 4000;
    for (;;) {
      const bad = wrong(await read(), want);
      if (!bad.length || Date.now() > stop) {
        check(name, !bad.length, bad.join(" "));
        return;
      }
      await new Promise((r) => setTimeout(r, 20));
    }
  };

  const dirs = async (name, lang, dir) => {
    const want = lang + " " + dir;
    const stop = Date.now() + 4000;
    for (;;) {
      const got = await page.evaluate(
        () =>
          document.documentElement.getAttribute("lang") +
          " " +
          document.documentElement.getAttribute("dir"),
      );
      if (got === want || Date.now() > stop) {
        check(name, got === want, got);
        return;
      }
      await new Promise((r) => setTimeout(r, 20));
    }
  };

  await page.goto(origin + "/");
  await has("the home page has its settings", home);
  await dirs(
    "the home page has the site language",
    words.siteLang,
    words.siteDir,
  );
  await page.evaluate(() => {
    window.__lang = 1;
  });
  await page.click("#to-dutch");
  await dirs("navigation to a nl route sets lang and dir", "nl", "ltr");
  await page.click("#to-other-lang");
  await dirs(
    "navigation to a second language sets lang and dir",
    words.otherLang,
    words.otherDir,
  );
  await page.goBack();
  await dirs("back restores the nl lang and dir", "nl", "ltr");
  await page.goBack();
  await dirs(
    "back restores the site lang and dir",
    words.siteLang,
    words.siteDir,
  );
  await page.click("#to-other-lang");
  await page.click("#to-home");
  await dirs(
    "home gets the site lang and dir again",
    words.siteLang,
    words.siteDir,
  );
  check(
    "language navigation never reloaded the document",
    await page.evaluate(() => window.__lang === 1),
  );
  await page.goto(origin + "/" + (lang === "fa" ? "english" : "persian") + "/");
  await dirs(
    "a direct visit has its own lang and dir",
    words.otherLang,
    words.otherDir,
  );
  await page.goto(origin + "/");
  await has("the home page has its settings", home);
  await page.evaluate(() => {
    window.__stay = 1;
  });
  await page.click("#to-about");
  await has("navigation writes the settings of the page", about);
  await page.click("#to-plain");
  await has("a page without settings gets those of the site", site);
  await page.click("#to-article");
  await has("settings can use a path parameter", article("one"));
  await page.goBack();
  await has("back restores the site settings", site);
  await page.goBack();
  await has("back restores the page settings", about);
  await page.click("#to-home");
  await has("home gets its settings again", home);
  check(
    "navigation never reloaded the document",
    await page.evaluate(() => window.__stay === 1),
  );
  await page.goto(origin + "/about/");
  await has("a direct visit has each tag once", about);
  await page.goto(origin + "/article/nine");
  await has(
    "the fallback file gets the settings in the browser",
    article("nine"),
  );
  if (live) {
    const titled = async (name, want) => {
      const stop = Date.now() + 4000;
      for (;;) {
        const v = await page.title();
        if (v === want || Date.now() > stop) {
          check(name, v === want, v);
          return;
        }
        await new Promise((r) => setTimeout(r, 20));
      }
    };
    await page.goto(origin + "/");
    await page.evaluate(() => {
      window.__stay = 1;
    });
    await page.click("#to-post");
    await has("settings use what a server func returned", post);
    await titled("the title uses it too", words.post);
    await page.click("#to-lost");
    await has("an empty value gives the site setting back", lost);
    await titled("an empty title gives the site title back", words.siteTitle);
    await page.goBack();
    await titled("back restores the title from the server func", words.post);
    await page.click("#to-plain");
    await titled("leaving it restores the site title", words.siteTitle);
    const heading = async (name, want) => {
      const stop = Date.now() + 4000;
      for (;;) {
        const v = await page.textContent("h1").catch(() => "");
        if (v === want || Date.now() > stop) {
          check(name, v === want, v);
          return;
        }
        await new Promise((r) => setTimeout(r, 20));
      }
    };
    await page.goto(origin + "/note/first");
    await heading("a guarded page stays after hydration", words.note + "first");
    await titled(
      "its title comes from a server func",
      words.noteTitle + "first",
    );
    await page.click("#to-next-note");
    await heading("the guard passes another parameter", words.note + "other");
    await titled("the title follows the parameter", words.noteTitle + "other");
    await page.click("#to-no-note");
    await heading("a refused parameter shows the fallback page", words.missing);
    await page.click("#to-note");
    await heading("and an accepted one comes back", words.note + "first");
    await page.goto(origin + "/post/hello");
    await has("a direct visit has the server settings once", post);
    await page.click("#to-home");
    await has("leaving a served page restores the settings", home);
    await titled("and the title", words.siteTitle);
    check(
      "no reload after the direct visit",
      (await page.evaluate(() => location.pathname)) === "/",
    );
  }
  check("no script errors", errors.length === 0, errors.join(" | "));

  await browser.close();
  server.close();
  process.exit(failures ? 1 : 0);
})();
