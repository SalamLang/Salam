// Usage: node test-serve-isolated.js URL_ISOLATED URL_PLAIN
const fs = require("fs");
const { chromium } = require("playwright-core");

const list = [
  process.env.CHROME,
  "/usr/bin/google-chrome",
  "/usr/bin/chromium",
  "/usr/bin/chromium-browser",
];
const exe = list.find((p) => p && fs.existsSync(p));
if (!exe) {
  console.error("no browser found; set CHROME");
  process.exit(2);
}

let failures = 0;
function check(name, good, detail) {
  console.log((good ? "ok   " : "FAIL ") + name + (good ? "" : ": " + detail));
  if (!good) failures++;
}

async function probe(browser, url) {
  const page = await browser.newPage();
  await page.goto(url);
  const out = await page.evaluate(
    () =>
      new Promise((resolve) => {
        const info = {
          isolated: self.crossOriginIsolated,
          sab: typeof SharedArrayBuffer,
        };
        const w = new Worker("worker.js");
        w.onmessage = (e) => resolve({ ...info, worker: e.data });
        w.onerror = (e) => resolve({ ...info, worker: "error " + e.message });
        const sab = info.sab === "function" ? new SharedArrayBuffer(8) : null;
        w.postMessage(sab);
      }),
  );
  await page.close();
  return out;
}

(async () => {
  const browser = await chromium.launch({
    executablePath: exe,
    args: ["--no-sandbox"],
  });
  const on = await probe(browser, process.argv[2]);
  check(
    "isolated page is crossOriginIsolated",
    on.isolated === true,
    JSON.stringify(on),
  );
  check(
    "isolated page has SharedArrayBuffer",
    on.sab === "function",
    JSON.stringify(on),
  );
  check(
    "worker shares memory with the page (Atomics)",
    on.worker === "shared:42",
    JSON.stringify(on),
  );
  const off = await probe(browser, process.argv[3]);
  check(
    "plain page is not isolated",
    off.isolated === false,
    JSON.stringify(off),
  );
  check(
    "plain page has no SharedArrayBuffer",
    off.sab === "undefined",
    JSON.stringify(off),
  );
  await browser.close();
  process.exit(failures ? 1 : 0);
})();
