const { chromium } = require("playwright-core");
const http = require("http");
const fs = require("fs");
const file = process.argv[2];
if (!file) {
  console.error(
    "usage: CHROME=/path/to/chrome node test-editor-share.js editor/index.html",
  );
  process.exit(2);
}
(async () => {
  const srv = http
    .createServer((q, r) => {
      r.setHeader("content-type", "text/html");
      r.end(fs.readFileSync(file));
    })
    .listen(0);
  const port = srv.address().port,
    base = `http://127.0.0.1:${port}/`;
  const b = await chromium.launch({
    executablePath: process.env.CHROME,
    args: ["--no-sandbox"],
  });
  let fail = 0;
  const ok = (c, m) => {
    console.log(c ? "ok  " : "FAIL", m);
    if (!c) fail++;
  };
  const code = 'func main:\n    println "سلام"\n    ret 0\nend\n';
  async function open(url) {
    const p = await b.newPage();
    await p.goto(url);
    await p.waitForSelector("#code");
    await p.waitForTimeout(500);
    return p;
  }
  const p = await open(base);
  await p.evaluate((c) => {
    const t = document.getElementById("code");
    t.value = c;
    window.__cp = "";
    document.addEventListener(
      "copy",
      () => {
        window.__cp =
          document.getSelection().toString() ||
          document.activeElement.value ||
          "";
      },
      true,
    );
  }, code);
  await p.click("#share-code");
  await p.waitForTimeout(200);
  const link = await p.evaluate(() => window.__cp);
  ok(link.startsWith(base + "#code="), "link copied");
  ok((await p.textContent("#share-code .icon-btn-lbl")) == "Copied", "flash");
  await p.waitForTimeout(1500);
  ok(
    (await p.textContent("#share-code .icon-btn-lbl")) == "Share",
    "label restored",
  );
  const q = await open(link);
  ok((await q.inputValue("#code")) === code, "hydrated code");
  ok((await q.evaluate(() => location.hash)) === "", "hash cleared");
  const big = await open(base + "#code=" + "A".repeat(300000));
  ok(
    (await big.inputValue("#code")).length < 5000 &&
      !(await big.inputValue("#code")).startsWith("\0"),
    "huge hash ignored",
  );
  const junk = await open(base + "#code=%%%%!!!&lang=zz&mode=evil");
  ok(true, "junk ok");
  const hc = await open(base);
  await hc.evaluate(() => {
    location.hash = "#code=YQ&lang=en&mode=app";
  });
  await hc.waitForTimeout(400);
  ok((await hc.inputValue("#code")) === "a", "hashchange hydrates");
  await hc.evaluate(() => {
    document.getElementById("code").value = "x".repeat(40000);
  });
  await hc.click("#share-code");
  await hc.waitForTimeout(100);
  ok(
    (await hc.textContent("#share-code .icon-btn-lbl")) == "Too long to share",
    "too long message",
  );
  await p.click("#lang-seg [data-value=fa]");
  await p.waitForTimeout(200);
  ok(
    (await p.textContent("#share-code .icon-btn-lbl")).replace("\u200c", "") ==
      "اشتراکگذاری",
    "fa label",
  );
  await b.close();
  srv.close();
  process.exit(fail ? 1 : 0);
})();
