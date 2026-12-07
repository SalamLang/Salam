const fs = require("fs");
const path = require("path");
const { chromium } = require("playwright-core");

const file = process.argv[2];
if (!file) {
  console.error("usage: node test-page-recursion.js page.html");
  console.error(
    "page.html is tests/{en,fa}/page/components/component_recursion_state.salam built with salam build --platform=web",
  );
  console.error(
    "the browser is $CHROME, or Google Chrome or Chromium from the usual places",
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
  let hooks = [];
  page.on("pageerror", (e) => errors.push(e.message));
  page.on("console", (m) => {
    if (m.type() === "error") errors.push(m.text());
    if (/^(un)?mount \d+$/.test(m.text())) hooks.push(m.text());
  });
  await page.goto("file://" + path.resolve(file));
  await page.waitForTimeout(100);

  const text = (sel) => page.$eval(sel, (e) => e.textContent).catch(() => null);
  const click = async (sel) => {
    await page.click(sel, { timeout: 2000 });
    await page.waitForTimeout(50);
  };
  const clicks = async (id) => {
    const t = await text("#count-" + id);
    return t === null ? null : Number(t.split(" ").pop());
  };
  const last = async (sel) => {
    const t = await text(sel);
    return t === null ? null : Number(t.split(" ").pop());
  };
  const ran = () => {
    const out = hooks.slice().sort().join(", ");
    hooks = [];
    return out;
  };
  const kids = (id) =>
    page.$$eval("#kids-" + id + " > div", (l) =>
      l.map((e) => e.id.slice(5)).join(","),
    );

  check("no script errors on load", errors.length === 0, errors.join(" | "));

  await click("#add-0");
  await click("#add-0");
  await click("#add-1");
  await click("#add-3");
  check("the tree follows the data", (await kids(0)) === "1,2", await kids(0));
  check("a child of a child", (await kids(1)) === "3", await kids(1));
  check("three levels down", (await kids(3)) === "4", await kids(3));
  const mounted = ran();
  check(
    "each node mounts once",
    mounted === "mount 0, mount 1, mount 2, mount 3, mount 4",
    mounted,
  );

  await click("#count-3");
  await click("#count-3");
  await click("#count-1");
  await click("#count-2");
  await click("#count-2");
  await click("#count-2");
  check("each node counts alone", (await clicks(3)) === 2, await clicks(3));
  check("the parent counts alone", (await clicks(1)) === 1, await clicks(1));
  check("the sibling counts alone", (await clicks(2)) === 3, await clicks(2));
  check("the root is untouched", (await clicks(0)) === 0, await clicks(0));

  await click("#toggle-1");
  check("a node closes itself", (await kids(1)) === "", await kids(1));
  check("its sibling stays", (await kids(0)) === "1,2", await kids(0));
  const gone = ran();
  check("the nodes below unmount", gone === "unmount 3, unmount 4", gone);
  await click("#toggle-1");
  check("and opens again", (await kids(1)) === "3", await kids(1));
  const back = ran();
  check("and mount again", back === "mount 3, mount 4", back);

  await click("#toggle-3");
  await click("#add-0");
  check("new data shows up", (await kids(0)) === "1,2,5", await kids(0));
  check("a closed node stays closed", (await kids(3)) === "", await kids(3));
  check("counts survive new data", (await clicks(2)) === 3, await clicks(2));

  await click("#rotate");
  check("rows move with their key", (await kids(0)) === "5,1,2", await kids(0));
  check("state moves with the row", (await clicks(2)) === 3, await clicks(2));
  check("a new row starts clean", (await clicks(5)) === 0, await clicks(5));
  check(
    "and the parent keeps its own",
    (await clicks(1)) === 1,
    await clicks(1),
  );

  await click("#pick-2");
  check("a callback passed down works", (await last("#chosen")) === 2);
  await click("#pick-0");
  check("and at the root", (await last("#chosen")) === 0);

  await click("#odd-3");
  await click("#even-2");
  await click("#even-2");
  await click("#even-4");
  check("mutual recursion draws", (await text("#even-4")) !== null);
  check("odd keeps its state", (await last("#odd-3")) === 1);
  check("even keeps its state", (await last("#even-2")) === 2);
  check("the deepest keeps its state", (await last("#even-4")) === 1);
  check("others are untouched", (await last("#odd-1")) === 0);

  check("no script errors", errors.length === 0, errors.join(" | "));

  await click("#spin");
  const spun = await page.$$eval(".spin", (l) => l.length);
  check("endless recursion stops", spun === 128, spun);
  check(
    "and says why",
    errors.some((e) => e.startsWith("salam: ")),
    errors.join(" | "),
  );
  await click("#count-0");
  check("the page still works", (await clicks(0)) === 1, await clicks(0));

  await browser.close();
  process.exit(failures === 0 ? 0 : 1);
})().catch((e) => {
  console.error(e);
  process.exit(1);
});
