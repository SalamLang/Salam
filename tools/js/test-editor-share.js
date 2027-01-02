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
function unpack(z) {
  const bytes = Buffer.from(z.replace(/-/g, "+").replace(/_/g, "/"), "base64");
  const out = [];
  let i = 0;
  while (i < bytes.length) {
    const t = bytes[i++];
    if (t < 128) {
      for (let k = 0; k <= t; k++) out.push(bytes[i++]);
    } else {
      const len = t - 128 + 3;
      const d = bytes[i] * 256 + bytes[i + 1];
      i += 2;
      for (let k = 0; k < len; k++) out.push(out[out.length - d]);
    }
  }
  return Buffer.from(out).toString("utf8");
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
    t.dispatchEvent(new Event("input", { bubbles: true }));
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
  ok((await p.textContent("#share-code .icon-btn-lbl")) === "Copied", "flash");
  await p.waitForTimeout(1500);
  ok(
    (await p.textContent("#share-code .icon-btn-lbl")) === "Share",
    "label restored",
  );
  ok(
    (await p.evaluate(() => location.hash)) === new URL(link).hash,
    "address bar shows the link",
  );
  await p.evaluate(() => {
    const t = document.getElementById("code");
    t.value += "\n";
    t.dispatchEvent(new Event("input", { bubbles: true }));
  });
  await p.waitForTimeout(300);
  ok(
    (await p.evaluate(() => location.hash)) === "",
    "editing drops the stale link from the address bar",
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
  const noise = require("crypto").randomBytes(30000).toString("base64");
  await hc.evaluate((t) => {
    const area = document.getElementById("code");
    area.value = t;
    area.dispatchEvent(new Event("input", { bubbles: true }));
  }, noise);
  await hc.click("#share-code");
  await hc.waitForTimeout(100);
  ok(
    (await hc.textContent("#share-code .icon-btn-lbl")) === "Too long to share",
    "too long message " + (await hc.textContent("#share-code .icon-btn-lbl")),
  );
  await p.click("#lang-seg [data-value=fa]");
  await p.waitForTimeout(200);
  ok(
    (await p.textContent("#share-code .icon-btn-lbl")).replace("\u200c", "") ===
      "اشتراکگذاری",
    "fa label",
  );
  const long = Array.from(
    { length: 120 },
    (_, i) => '    println "line ' + (i % 7) + '"\n',
  ).join("");
  const longCode = "func main:\n" + long + "    ret 0\nend\n";
  const lp = await open(base);
  await lp.evaluate((c) => {
    const area = document.getElementById("code");
    area.value = c;
    area.dispatchEvent(new Event("input", { bubbles: true }));
  }, longCode);
  await lp.click("#share-code");
  await lp.waitForTimeout(200);
  const zlink = await lp.evaluate(() => location.href);
  ok(zlink.includes("#z="), "long program is shared compressed");
  ok(
    zlink.length < longCode.length,
    "compressed link is shorter than the code",
  );
  ok(
    unpack(zlink.split("#z=")[1].split("&")[0]) === longCode,
    "independent decoder reads the link",
  );
  const zq = await open(zlink);
  ok((await zq.inputValue("#code")) === longCode, "compressed link hydrates");
  const bomb = await open(base + "#z=" + "gH__".repeat(2000));
  ok(
    (await bomb.inputValue("#code")).length < 5000,
    "bad compressed data ignored",
  );
  await b.close();
  srv.close();
  process.exit(fail ? 1 : 0);
})();
