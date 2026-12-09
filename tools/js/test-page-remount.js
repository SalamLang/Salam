const fs = require("fs");
const { chromium } = require("playwright-core");

const start = process.argv[2];
if (!start) {
  console.error("usage: node test-page-remount.js URL");
  console.error(
    "URL is the served web build of tests/en/page/pages/routes_remount/main.salam",
  );
  process.exit(2);
}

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

(async () => {
  const browser = await chromium.launch({ executablePath: browserPath() });
  const page = await browser.newPage();
  const errors = [];
  page.on("pageerror", (e) => errors.push(e.message));
  page.on("console", (m) => {
    if (m.type() === "error" && !/Failed to load resource/.test(m.text()))
      errors.push(m.text());
  });
  const text = (sel) => page.$eval(sel, (e) => e.textContent).catch(() => null);
  const expect = async (name, sel, want) => {
    const stop = Date.now() + 3000;
    let got = await text(sel);
    while (got !== want && Date.now() < stop) {
      await new Promise((r) => setTimeout(r, 20));
      got = await text(sel);
    }
    if (got === want) {
      console.log("PASS " + name);
    } else {
      failures++;
      console.log("FAIL " + name + " (" + got + ")");
    }
  };

  await page.goto(start);
  await page.click("#one");
  await page.click("#tap");
  await page.click("#hit");
  await page.click("#hit");
  await page.click("#child");
  await expect("the page keeps its state", "#hit", "item 1 clicks 2");
  await page.click("#query");
  await expect("a query change keeps the page", "#hit", "item 1 clicks 2");
  await expect("a query change keeps a child", "#child", "child 1");
  await page.click("#two");
  await expect("a new parameter starts fresh", "#hit", "item 2 clicks 0");
  await expect("a child starts fresh", "#child", "child 0");
  await expect("the layout keeps its state", "#tap", "layout 1");
  await page.click("#hit");
  await expect("the fresh page reacts", "#hit", "item 2 clicks 1");
  await page.goBack();
  await expect("back starts fresh too", "#hit", "item 1 clicks 0");
  await page.click("#first");
  await page.click("#tap");
  await page.click("#child");
  await expect("a page without variables", "#child", "child 1");
  await page.click("#second");
  await expect("its heading follows", "h1", "Note b");
  await expect("its child starts fresh", "#child", "child 0");
  await expect("the layout still keeps its state", "#tap", "layout 2");
  if (errors.length) {
    failures++;
    console.log("FAIL no script errors (" + errors.join(" | ") + ")");
  }
  await browser.close();
  process.exit(failures ? 1 : 0);
})();
