// Usage: node test-page-sound.js DIR
// DIR holds the index.html written by tools/bash/test-page-sound.sh. The
// microphone is the fake device of Chromium, which plays a beep.
const fs = require("node:fs");
const http = require("node:http");
const path = require("node:path");
const { chromium } = require("playwright-core");

const root = process.argv[2];
if (!root) {
  console.error("usage: node test-page-sound.js DIR");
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
let total = 0;
function check(name, good, detail) {
  total++;
  if (good) return;
  failures++;
  console.log(
    `FAIL ${name}${detail === undefined ? "" : `: ${JSON.stringify(detail)}`}`,
  );
}

const watch = () => {
  window.streams = [];
  window.refuse = "";
  const media = navigator.mediaDevices;
  if (!media) return;
  const ask = media.getUserMedia.bind(media);
  media.getUserMedia = async (wanted) => {
    window.asked = JSON.stringify(wanted);
    if (window.refuse) throw new DOMException("no", window.refuse);
    const stream = await ask(wanted);
    window.streams.push(stream);
    return stream;
  };
};

(async () => {
  const server = http.createServer((_req, res) => {
    res.writeHead(200, { "content-type": "text/html; charset=utf-8" });
    res.end(fs.readFileSync(path.join(root, "index.html")));
  });
  await new Promise((r) => server.listen(0, "127.0.0.1", r));
  const home = `http://127.0.0.1:${server.address().port}`;
  const browser = await chromium.launch({
    executablePath: browserPath(),
    args: [
      "--use-fake-device-for-media-stream",
      "--autoplay-policy=no-user-gesture-required",
    ],
  });
  const errors = [];
  const context = await browser.newContext();
  await context.grantPermissions(["microphone"], { origin: home });
  const page = await context.newPage();
  page.setDefaultTimeout(15000);
  page.on("pageerror", (e) => errors.push(e.message));
  await page.addInitScript(watch);
  await page.goto(home);
  const text = (id) => page.locator(`#${id}`).textContent();
  const until = (id, want) =>
    page
      .waitForFunction(
        ([i, w]) => document.getElementById(i).textContent === w,
        [id, want],
      )
      .then(
        () => true,
        () => false,
      );
  const enough = (n) =>
    page
      .waitForFunction(
        (k) => Number(document.getElementById("heard").textContent) >= k,
        n,
      )
      .then(
        () => true,
        () => false,
      );
  const tracks = () =>
    page.evaluate(() =>
      window.streams.flatMap((s) => s.getTracks().map((t) => t.readyState)),
    );
  const rate = async (perSecond) => {
    const a = Number(await text("heard"));
    const t = Date.now();
    await page.waitForTimeout(2000);
    const b = Number(await text("heard"));
    const got = ((b - a) * 1000) / (Date.now() - t);
    return [got > perSecond * 0.85 && got < perSecond * 1.15, Math.round(got)];
  };

  try {
    await page.click("#begin");
    check("supported", (await text("supported")) === "supported");
    check("starts idle", (await text("capture")) === "idle");

    await page.click("#mono");
    check("records", await until("capture", "ready"), await text("capture"));
    check("samples arrive", await enough(3200), await text("heard"));
    check("beep is heard", await until("level", "loud"), await text("level"));
    const mono = await rate(16000);
    check("16 kHz mono rate", mono[0], mono[1]);
    check(
      "no voice processing by default",
      await page.evaluate(() =>
        window.asked.includes('"echoCancellation":false'),
      ),
    );

    await page.click("#stereo");
    check("records again", await until("capture", "ready"));
    check("stereo samples arrive", await enough(8820), await text("heard"));
    const stereo = await rate(88200);
    check("44.1 kHz stereo rate", stereo[0], stereo[1]);

    await page.click("#stop");
    check("stops", await until("capture", "idle"), await text("capture"));
    check(
      "microphone released",
      (await tracks()).every((s) => s === "ended"),
      await tracks(),
    );
    const stopped = await text("heard");
    await page.waitForTimeout(300);
    check("nothing after stop", (await text("heard")) === stopped);

    await page.evaluate(() => (window.refuse = "NotAllowedError"));
    await page.click("#mono");
    check("denied", await until("capture", "denied"), await text("capture"));
    await page.evaluate(() => (window.refuse = "NotReadableError"));
    await page.click("#mono");
    check("busy", await until("capture", "failed"), await text("capture"));
    await page.evaluate(() => (window.refuse = ""));

    await page.click("#play");
    const played = (await text("played")).split(" ");
    check("playback starts", played[0] === "yes", played);
    check("takes all samples", played[1] === "8000", played);
    check(
      "buffers them",
      Number(played[2]) > 4000 && Number(played[2]) <= 8500,
      played,
    );
    await page.click("#check");
    check("playing", await until("played", "ready"), await text("played"));
    await page.waitForTimeout(800);
    await page.click("#check");
    check("buffer drains", await until("left", "0"), await text("left"));
    await page.click("#quiet");
    await page.click("#check");
    check(
      "playback stops",
      await until("played", "idle"),
      await text("played"),
    );
    check("no page errors", errors.length === 0, errors);
  } finally {
    await browser.close();
    server.close();
  }
  console.log(
    failures === 0
      ? `all ${total} sound checks passed`
      : `${failures} of ${total} sound checks failed`,
  );
  process.exit(failures === 0 ? 0 : 1);
})();
