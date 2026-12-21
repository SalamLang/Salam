const { chromium } = require("playwright-core");
const http = require("http");
const fs = require("fs");
const path = require("path");
const dir = process.argv[2];
if (!dir) {
  console.error("usage: CHROME=/path/to/chrome node test-editor-run.js editor");
  process.exit(2);
}
const types = {
  ".js": "text/javascript",
  ".html": "text/html",
  ".wasm": "application/wasm",
};
(async () => {
  const srv = http
    .createServer((q, r) => {
      const name =
        decodeURIComponent(q.url.split("?")[0]).replace(/^\/+/, "") ||
        "index.html";
      const file = path.join(path.resolve(dir), name);
      if (!file.startsWith(path.resolve(dir)) || !fs.existsSync(file)) {
        r.statusCode = 404;
        r.end("");
        return;
      }
      r.setHeader(
        "content-type",
        types[path.extname(file)] || "application/octet-stream",
      );
      r.end(fs.readFileSync(file));
    })
    .listen(0);
  const base = `http://127.0.0.1:${srv.address().port}/`;
  const b = await chromium.launch({
    executablePath: process.env.CHROME,
    args: ["--no-sandbox"],
  });
  let fail = 0;
  const ok = (c, m) => {
    console.log(c ? "ok  " : "FAIL", m);
    if (!c) fail++;
  };
  const open = async (url) => {
    const p = await b.newPage();
    await p.goto(url);
    await p.waitForSelector("#code");
    await p.waitForFunction(
      () => !document.getElementById("run").disabled,
      null,
      { timeout: 60000 },
    );
    await p.waitForTimeout(800);
    return p;
  };
  const out = (p) =>
    p.evaluate(() => document.getElementById("output").innerText);
  const settle = async (p, want, ms = 15000) => {
    const t0 = Date.now();
    while (Date.now() - t0 < ms) {
      const o = await out(p);
      if (want(o)) return o;
      await p.waitForTimeout(150);
    }
    return await out(p);
  };
  const setCode = async (p, text) => {
    await p.evaluate((t) => {
      const c = document.getElementById("code");
      c.value = t;
      c.dispatchEvent(new Event("input", { bubbles: true }));
    }, text);
  };
  const p = await open(base + "index.html");
  await p.evaluate(() => localStorage.clear());
  await p.reload();
  await p.waitForSelector("#code");
  await p.waitForFunction(
    () => !document.getElementById("run").disabled,
    null,
    { timeout: 60000 },
  );

  const typo = 'func main:\n    name := "Salam"\n    println nme\nend\n';
  await setCode(p, typo);
  let o = await settle(p, (t) => /nme/.test(t));
  ok(/nme/.test(o), "typo is reported");
  ok(!(await p.$eval("#errfix", (e) => e.hidden)), "fix button shown");
  const label = await p.textContent("#errfix");
  ok(
    /Apply fix: Change to 'name'/.test(label),
    "fix button names the repair: " + label,
  );
  await p.click("#errfix");
  o = await settle(p, (t) => t.trim() === "Salam");
  ok(o.trim() === "Salam", "one click repairs and runs: " + o.slice(0, 60));
  ok((await p.inputValue("#code")).includes("println name"), "code was edited");
  ok(await p.$eval("#errfix", (e) => e.hidden), "fix button gone");

  await setCode(p, "func main:\n    var z = 1\n    println z\nend\n");
  o = await settle(p, (t) => /var|mut/.test(t));
  if (!(await p.$eval("#errfix", (e) => e.hidden))) {
    await p.click("#errfix");
    await p.waitForTimeout(500);
    ok(
      (await p.inputValue("#code")).includes("mut z := 1"),
      "both edits applied",
    );
  } else {
    ok(false, "no fix offered for var");
  }
  await p.keyboard.press("Control+z");
  await p.waitForTimeout(300);
  ok(
    (await p.inputValue("#code")).includes("var z"),
    "undo restores the code before the fix",
  );

  const ask =
    'func main:\n    a := input ""\n    b := input ""\n    println a + "-" + b\nend\n';
  await setCode(p, ask);
  ok(
    !(await p.$eval("#stdinbox", (e) => e.hidden)),
    "input box visible in app mode",
  );
  await p.fill("#stdin", "x\ny");
  o = await settle(p, (t) => t.trim() === "x-y");
  ok(o.trim() === "x-y", "input lines answer input: " + o.slice(0, 60));
  await p.fill("#stdin", "p\nq");
  o = await settle(p, (t) => t.trim() === "p-q");
  ok(o.trim() === "p-q", "changing the box reruns");
  await p.fill("#stdin", "");
  o = await settle(p, (t) => t.trim() === "-");
  ok(o.trim() === "-", "empty input gives empty lines, no hang");
  await p.fill("#stdin", "k\nm");
  await p.reload();
  await p.waitForSelector("#code");
  await p.waitForTimeout(500);
  ok((await p.inputValue("#stdin")) === "k\nm", "input text is kept");
  await p.click("#lang-seg [data-value=fa]");
  await p.waitForTimeout(300);
  ok(
    (await p.textContent("#stdin-label")).trim().length > 0 &&
      /[\u0600-\u06ff]/.test(await p.textContent("#stdin-label")),
    "label in Persian",
  );
  await p.click("#mode-seg [data-value=layout]");
  await p.waitForTimeout(300);
  ok(
    await p.$eval("#stdinbox", (e) => e.hidden),
    "input box hidden in layout mode",
  );

  await b.close();
  srv.close();
  process.exit(fail ? 1 : 0);
})();
