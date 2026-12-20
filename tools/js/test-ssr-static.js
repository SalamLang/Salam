const fs = require("fs");
const { chromium } = require("playwright-core");

const origin = (process.argv[2] || "").replace(/\/$/, "");
const lang = process.argv[3] || "en";
if (!origin) {
  console.error("usage: node test-ssr-static.js URL [en|fa]");
  console.error(
    "URL is the generated server of tests/<lang>/ssr/static built with static_pages = true",
  );
  process.exit(2);
}

const words = {
  en: {
    home: "plain home words",
    about: "plain about words & <signs>",
    menu: "plain docs menu words",
    intro: "plain intro words",
    counter: "Counter heading",
    add: "Add ",
    jump: "plain jump words",
    user: "User 7",
    missing: "Missing heading",
    title: { about: "About", intro: "Intro" },
  },
  fa: {
    home: "واژه‌های ساده خانه",
    about: "واژه‌های ساده درباره & <نشانه>",
    menu: "واژه‌های ساده فهرست مستندات",
    intro: "واژه‌های ساده آغاز",
    counter: "سرتیتر شمارنده",
    add: "افزودن ",
    jump: "واژه‌های ساده پرش",
    user: "کاربر 7",
    missing: "سرتیتر گمشده",
    title: { about: "درباره", intro: "آغاز" },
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

(async () => {
  const browser = await chromium.launch({ executablePath: browserPath() });
  const page = await browser.newPage();
  const errors = [];
  const scripts = [];
  page.on("pageerror", (e) => errors.push(e.message));
  page.on("console", (m) => {
    if (m.type() === "error" && !/Failed to load resource/.test(m.text()))
      errors.push(m.text());
  });
  page.on("request", (r) => {
    if (/\.js(\?|$)/.test(r.url())) scripts.push(r.url());
  });
  const body = () => page.evaluate(() => document.body.innerText);
  const where = () =>
    page.evaluate(() => decodeURIComponent(location.pathname));
  const until = async (read, ok) => {
    const stop = Date.now() + 4000;
    for (;;) {
      const v = await read().catch(() => "");
      if (ok(v) || Date.now() > stop) return v;
      await new Promise((r) => setTimeout(r, 20));
    }
  };
  const shows = async (name, want, gone) => {
    const v = await until(
      body,
      (t) => t.includes(want) && (!gone || !t.includes(gone)),
    );
    check(name, v.includes(want) && (!gone || !v.includes(gone)), v);
  };
  const tags = () =>
    page.evaluate(() => document.querySelectorAll("script").length);
  const current = (id) =>
    page.evaluate(
      (i) => document.getElementById(i).getAttribute("aria-current"),
      id,
    );
  const mark = () =>
    page.evaluate(() => {
      window.__stay = 1;
    });
  const kept = () => page.evaluate(() => window.__stay === 1);
  const go = async (id, path) => {
    await Promise.all([
      page.waitForURL((u) => decodeURIComponent(u.pathname) === path),
      page.click("#" + id),
    ]);
  };

  await page.goto(origin + "/");
  await shows("the home page shows its text", words.home);
  check("the home page has no script tag", (await tags()) === 0);
  check(
    "it never asked for a script file",
    scripts.length === 0,
    scripts.join(" "),
  );
  check(
    "its own link is marked as the current page",
    (await current("to-home")) === "page",
  );
  check("another link is not", (await current("to-about")) === null);

  await mark();
  await go("to-about", "/about");
  await shows("a link goes to the next plain page", words.about, words.home);
  check("that was a normal navigation", !(await kept()));
  check("the page has no script tag", (await tags()) === 0);
  check(
    "the title follows the page",
    (await page.title()) === words.title.about,
  );
  check(
    "the new current link is marked",
    (await current("to-about")) === "page",
  );
  check("the old one is not", (await current("to-home")) === null);

  await go("to-intro", "/docs/intro");
  await shows("a page inside a layout works", words.intro, words.about);
  await shows("the layout comes with it", words.menu);
  check("it has no script tag", (await tags()) === 0);
  check(
    "still no script file was fetched",
    scripts.length === 0,
    scripts.join(" "),
  );

  await page.goBack();
  await shows("back works without a script", words.about, words.intro);
  await page.goForward();
  await shows("forward works without a script", words.intro, words.about);

  await go("to-counter", "/counter");
  await shows("a page with state is drawn by the script", words.counter);
  check("it keeps its script tag", (await tags()) > 0);
  check("its script file was fetched", scripts.length > 0);
  await page.click("#add");
  await shows("its handler runs", words.add + "1");
  await mark();
  await page.click("#to-about");
  await shows(
    "the script router reaches a plain page",
    words.about,
    words.counter,
  );
  check("without a reload", await kept());
  check("the address follows", (await where()) === "/about", await where());
  await page.click("#to-intro");
  await shows("and a plain page of a layout", words.intro, words.about);
  await shows("with its layout", words.menu);
  await page.goBack();
  await shows("back works there too", words.about, words.intro);

  await page.goto(origin + "/jump");
  await shows("a page with only a handler is served", words.jump);
  check("it keeps its script tag", (await tags()) > 0);
  await page.click("#go-about");
  await shows("its handler runs", words.about, words.jump);

  await page.goto(origin + "/user/7");
  await shows("a parameter page is served", words.user);
  check("it keeps its script tag", (await tags()) > 0);

  await page.goto(origin + "/nothing-here");
  await shows("an unknown path shows the fallback page", words.missing);
  check("it keeps its script tag", (await tags()) > 0);

  await page.goto(origin + "/docs/intro");
  await shows("a direct visit to a plain page works", words.intro);
  check("with no script tag", (await tags()) === 0);
  await go("to-about", "/about");
  await shows("and a link from it works", words.about, words.intro);

  check("no script errors", errors.length === 0, errors.join(" | "));
  await browser.close();
  process.exit(failures ? 1 : 0);
})();
