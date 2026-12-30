const { chromium } = require("playwright-core");
const http = require("http");
const fs = require("fs");
const path = require("path");
const chrome = [
  process.env.CHROME,
  "/usr/bin/google-chrome",
  "/usr/bin/chromium",
  "/usr/bin/chromium-browser",
  "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
].find((f) => f && fs.existsSync(f));
const dir = process.argv[2];
if (!dir) {
  console.error(
    "usage: CHROME=/path/to/chrome node test-editor-files.js editor",
  );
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
    executablePath: chrome,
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
  const mainSrc =
    'include util "util.salam"\n\nfunc main:\n    println util.Twice(21)\n    ret 0\nend\n';
  const utilSrc = "pub func Twice(n: int): int: ret n * 2 end\n";

  const p = await open(base + "index.html");
  await p.evaluate(() => localStorage.clear());
  await p.reload();
  await p.waitForSelector("#code");
  await p.waitForFunction(
    () => !document.getElementById("run").disabled,
    null,
    { timeout: 60000 },
  );
  await setCode(p, mainSrc);
  await p.waitForTimeout(500);
  let o = await settle(p, (t) => /not found/.test(t));
  ok(
    /included file not found/.test(o),
    "include without the file fails: " + o.split("\n")[0],
  );

  await p.click("#tab-add");
  await p.fill("#newfile", "util");
  await p.press("#newfile", "Enter");
  await p.waitForTimeout(300);
  ok(
    (
      await p.$$eval("#tabs .tab", (e) => e.map((x) => x.textContent))
    ).join() === "main.salam,util.salam",
    "tab added",
  );
  await setCode(p, utilSrc);
  await p.waitForTimeout(300);
  await p.click("#tabs .tab[data-tab='-1']");
  await p.waitForTimeout(300);
  ok((await p.inputValue("#code")) === mainSrc, "switching back shows main");
  o = await settle(p, (t) => t.trim() === "42");
  ok(
    o.trim() === "42",
    "program using the second file runs: " + o.slice(0, 80),
  );

  await p.click("#tabs .tab[data-tab='0']");
  await setCode(p, "pub func Twice(n: int): int: ret n * 3 end\n");
  o = await settle(p, (t) => t.trim() === "63");
  ok(o.trim() === "63", "editing the second file reruns: " + o.slice(0, 80));

  await p.click("#tabs .tab[data-tab='0']");
  await setCode(p, "pub func Twice(n: int): int: ret n * undefined_name end\n");
  o = await settle(p, (t) => /util\.salam/.test(t));
  ok(/util\.salam/.test(o), "error names the second file");
  ok(
    /util\.salam/.test(await p.textContent("#errbar")),
    "error bar names the file",
  );
  await p.click("#tabs .tab[data-tab='-1']");
  await p.waitForTimeout(200);
  await p.click("#errbar");
  await p.waitForTimeout(300);
  ok(
    (await p.inputValue("#code")).startsWith("pub func Twice"),
    "clicking the error opens the file",
  );

  await p.reload();
  await p.waitForSelector("#code");
  await p.waitForTimeout(800);
  ok(
    (await p.$$eval("#tabs .tab", (e) => e.length)) === 2,
    "files survive a reload",
  );

  await p.click("#tabs .tab[data-tab='0']");
  await setCode(p, utilSrc);
  await p.waitForTimeout(300);
  await p.click("#share-code");
  await p.waitForTimeout(300);
  const link = await p.evaluate(() => location.href);
  ok(link.includes("#w="), "share link carries the workspace");
  const q = await open(link);
  ok(
    (
      await q.$$eval("#tabs .tab", (e) => e.map((x) => x.textContent))
    ).join() === "main.salam,util.salam",
    "link restores both files",
  );
  o = await settle(q, (t) => t.trim() === "42");
  ok(o.trim() === "42", "shared workspace runs");

  await p.click("#tabs .tab-ren");
  ok(
    (await p.inputValue("#newfile")) === "util.salam",
    "rename starts with the old name",
  );
  await p.fill("#newfile", "main");
  await p.press("#newfile", "Enter");
  ok(
    (
      await p.$$eval("#tabs .tab", (e) => e.map((x) => x.textContent))
    ).join() === "main.salam,util.salam",
    "rename to a taken name refused",
  );
  await p.fill("#newfile", "maths");
  await p.press("#newfile", "Enter");
  await p.waitForTimeout(300);
  ok(
    (
      await p.$$eval("#tabs .tab", (e) => e.map((x) => x.textContent))
    ).join() === "main.salam,maths.salam",
    "file renamed",
  );
  o = await settle(p, (t) => /not found/.test(t));
  ok(/included file not found/.test(o), "old name is gone from the compiler");
  await p.click("#tabs .tab[data-tab='-1']");
  await setCode(p, mainSrc.replace('"util.salam"', '"maths.salam"'));
  o = await settle(p, (t) => t.trim() === "42");
  ok(o.trim() === "42", "program includes the renamed file: " + o.slice(0, 80));
  await p.reload();
  await p.waitForSelector("#code");
  await p.waitForTimeout(800);
  ok(
    (
      await p.$$eval("#tabs .tab", (e) => e.map((x) => x.textContent))
    ).join() === "main.salam,maths.salam",
    "new name survives a reload",
  );

  await p.click("#tabs .tab-x");
  await p.waitForTimeout(300);
  ok((await p.$$eval("#tabs .tab", (e) => e.length)) === 1, "file deleted");
  o = await settle(p, (t) => /util|unknown|not found|error/i.test(t));
  ok(
    !/^42$/.test(o.trim()),
    "deleted file is gone from the compiler: " + o.split("\n")[0],
  );

  await p.click("#tab-add");
  await p.fill("#newfile", "../evil");
  await p.press("#newfile", "Enter");
  ok((await p.$$eval("#tabs .tab", (e) => e.length)) === 1, "bad name refused");

  await b.close();
  srv.close();
  process.exit(fail ? 1 : 0);
})();
