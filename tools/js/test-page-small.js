// Runs one page on the full page runtime and on the small one and compares them
// after every click and key: the markup, the nodes that stay, the focused
// element, what the fields show and the styles the browser computes.
const fs = require("fs");
const path = require("path");
const { chromium } = require("playwright-core");

const [, , full, small] = process.argv;
if (!full || !small) {
  console.error("usage: node test-page-small.js full.html small.html");
  process.exit(2);
}

const browserPath = [
  process.env.CHROME,
  "/usr/bin/google-chrome",
  "/usr/bin/chromium",
  "/usr/bin/chromium-browser",
].find((p) => p && fs.existsSync(p));
if (!browserPath) {
  console.error("no browser found; set CHROME to a Chrome or Chromium binary");
  process.exit(2);
}

let failures = 0;
function check(name, ok, detail) {
  if (!ok) failures++;
  console.log(
    (ok ? "PASS " : "FAIL ") + name + (ok ? "" : " (" + detail + ")"),
  );
}

const classes = (html) =>
  html
    .replace(/ class="[^"]*"/g, " class")
    .replace(/salamWsAt\((\d+),\d+\)/g, "salamWsAt($1)");

async function play(browser, file) {
  const page = await browser.newPage();
  const errors = [];
  page.on("pageerror", (e) => errors.push(e.message));
  page.on("console", (m) => m.type() === "error" && errors.push(m.text()));
  await page.goto("file://" + path.resolve(file));
  await page.mouse.move(700, 590);
  const look = () =>
    page.evaluate(() => {
      const paint = (e) => {
        const s = getComputedStyle(e);
        return [e.nodeName, s.color, s.backgroundColor, s.padding].join(" ");
      };
      const box = document.body.cloneNode(true);
      box.querySelectorAll("script").forEach((s) => {
        s.remove();
      });
      const old = window.seen || new Set();
      const now = [...document.body.querySelectorAll("*")];
      window.seen = new Set(now);
      return {
        html: box.innerHTML.replace(/\s*\n\s*/g, ""),
        kept: now.map((e) => (old.has(e) ? e.nodeName : "+")).join(" "),
        focus: document.activeElement.id,
        fields: [...document.querySelectorAll("input, textarea")]
          .map((e) => [e.id, e.value, e.checked, e.selectionStart].join(" "))
          .join("\n"),
        style: now.map(paint).join("\n"),
      };
    });
  const steps = [await look()];
  const type = async (id, text) => {
    if (await page.$(id)) {
      await page.type(id, text);
      steps.push(await look());
    }
  };
  for (let i = 0; i < 7; i++) {
    await type("#free", "f" + i);
    await type("#note", "n" + i);
    await type("#extra", "e" + i);
    if (i % 3 === 0 && (await page.$("#agree"))) await page.click("#agree");
    await type("#name", "ab");
    const fields = await page.$$eval('input[id^="in"]', (l) =>
      l.map((e) => e.id),
    );
    if (fields.length) await type("#" + fields[i % fields.length], "r" + i);
    const picks = await page.$$('button[id^="pick"]');
    if (picks.length) {
      await picks[i % picks.length].click();
      await page.evaluate(() => new Promise(requestAnimationFrame));
      steps.push(await look());
      if (fields.length) await page.focus("#" + fields[fields.length - 1]);
      await page.evaluate(() => document.getElementById("go").click());
      await page.evaluate(() => new Promise(requestAnimationFrame));
      steps.push(await look());
      continue;
    }
    const inner = i % 2 && (await page.$("#in:not([disabled])"));
    await page.click(inner ? "#in" : "#go");
    await page.evaluate(() => new Promise(requestAnimationFrame));
    steps.push(await look());
  }
  await page.close();
  return { steps, errors };
}

(async () => {
  const browser = await chromium.launch({ executablePath: browserPath });
  try {
    const script = fs.readFileSync(small, "utf8");
    check(
      "the page runs on the small runtime",
      !/__salam_(slots|rows|tabs|hydrating)/.test(script),
      script.length + " bytes",
    );
    const [a, b] = [await play(browser, full), await play(browser, small)];
    check("no errors on the full runtime", !a.errors.length, a.errors.join());
    check("no errors on the small runtime", !b.errors.length, b.errors.join());
    a.steps.forEach((want, i) => {
      const got = b.steps[i];
      for (const part of ["html", "kept", "focus", "fields", "style"]) {
        const same = classes(want[part]) === classes(got[part]);
        check(
          "step " + i + ": same " + part,
          same,
          want[part] + " vs " + got[part],
        );
      }
    });
    check(
      "the clicks change the page",
      new Set(b.steps.map((s) => s.html)).size > 5,
      b.steps[0].html,
    );
  } finally {
    await browser.close();
  }
  process.exit(failures ? 1 : 0);
})();
