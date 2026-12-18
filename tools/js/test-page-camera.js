// Usage: node test-page-camera.js DIR
// DIR holds the index.html written by tools/bash/test-page-camera.sh. The camera
// is the fake device of Chromium, fed with a picture that is red on the left and
// blue on the right.
const fs = require("node:fs");
const http = require("node:http");
const path = require("node:path");
const { chromium } = require("playwright-core");

const root = process.argv[2];
if (!root) {
  console.error("usage: node test-page-camera.js DIR");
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

function writeVideo(file) {
  const width = 640;
  const height = 480;
  const plane = (w, h, left, right) => {
    const row = Buffer.alloc(w, right);
    row.fill(left, 0, w / 2);
    return Buffer.concat(Array(h).fill(row));
  };
  const frame = Buffer.concat([
    Buffer.from("FRAME\n"),
    plane(width, height, 81, 41),
    plane(width / 2, height / 2, 90, 240),
    plane(width / 2, height / 2, 240, 110),
  ]);
  fs.writeFileSync(
    file,
    Buffer.concat([
      Buffer.from(`YUV4MPEG2 W${width} H${height} F30:1 Ip A1:1 C420mpeg2\n`),
      frame,
      frame,
    ]),
  );
}

const red = (p) => p[0] > 180 && p[1] < 70 && p[2] < 70 && p[3] === 255;
const blue = (p) => p[2] > 180 && p[0] < 70 && p[1] < 70 && p[3] === 255;

const watch = () => {
  window.streams = [];
  window.refuse = "";
  const media = navigator.mediaDevices;
  if (!media) return;
  const ask = media.getUserMedia.bind(media);
  media.getUserMedia = async (wanted) => {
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
  const port = server.address().port;
  const home = `http://127.0.0.1:${port}`;
  const video = path.join(root, "camera.y4m");
  writeVideo(video);
  const browser = await chromium.launch({
    executablePath: browserPath(),
    args: [
      "--use-fake-device-for-media-stream",
      `--use-file-for-fake-video-capture=${video}`,
      "--host-resolver-rules=MAP camera.test 127.0.0.1",
    ],
  });
  const errors = [];
  const visit = async (url, allowed, extra) => {
    const context = await browser.newContext();
    if (allowed) await context.grantPermissions(["camera"], { origin: home });
    const page = await context.newPage();
    page.setDefaultTimeout(15000);
    page.on("pageerror", (e) => errors.push(e.message));
    await page.addInitScript(watch);
    if (extra) await page.addInitScript(extra);
    await page.goto(url);
    return page;
  };
  const text = (page, id) => page.locator(`#${id}`).textContent();
  const until = (page, id, want) =>
    page
      .waitForFunction(
        ([i, w]) => document.getElementById(i).textContent === w,
        [id, want],
      )
      .then(
        () => true,
        () => false,
      );
  const enough = (page, n) =>
    page
      .waitForFunction(
        (k) => Number(document.getElementById("frames").textContent) >= k,
        n,
      )
      .then(
        () => true,
        () => false,
      );
  const pixel = (page, id, x, y) =>
    page.evaluate(
      ([i, fx, fy]) => {
        const c = document.getElementById(i);
        const at = [Math.floor(c.width * fx), Math.floor(c.height * fy), 1, 1];
        return Array.from(c.getContext("2d").getImageData(...at).data);
      },
      [id, x, y],
    );
  const box = (page, id) =>
    page.evaluate((i) => {
      const r = document.getElementById(i).getBoundingClientRect();
      return [Math.round(r.width), Math.round(r.height)];
    }, id);
  const tracks = (page) =>
    page.evaluate(() =>
      window.streams.flatMap((s) => s.getTracks().map((t) => t.readyState)),
    );

  try {
    let page = await visit(home, true);
    check("starts idle", (await text(page, "state")) === "idle");
    await page.click("#back");
    check(
      "runs",
      await until(page, "state", "running"),
      await text(page, "state"),
    );
    check("frames arrive", await enough(page, 5), await text(page, "frames"));
    check(
      "frame size",
      (await text(page, "size")) === "640x480",
      await text(page, "size"),
    );
    check(
      "left is red",
      red(await pixel(page, "preview", 0.25, 0.5)),
      await pixel(page, "preview", 0.25, 0.5),
    );
    check(
      "right is blue",
      blue(await pixel(page, "preview", 0.75, 0.5)),
      await pixel(page, "preview", 0.75, 0.5),
    );
    check(
      "turned top is red",
      red(await pixel(page, "turned", 0.5, 0.25)),
      await pixel(page, "turned", 0.5, 0.25),
    );
    check(
      "turned bottom is blue",
      blue(await pixel(page, "turned", 0.5, 0.75)),
      await pixel(page, "turned", 0.5, 0.75),
    );
    const after = [await box(page, "preview"), await box(page, "turned")];
    check(
      "the picture stays inside its element",
      await page.evaluate(
        () =>
          getComputedStyle(document.getElementById("preview")).overflowX ===
          "clip",
      ),
    );
    check(
      "elements have the size the page gives",
      String(after) === "1280,200,60,80",
      after,
    );
    await page.click("#torch");
    check("no torch", await until(page, "light", "no torch"));
    await page.click("#stop");
    check("stops", await until(page, "state", "idle"));
    check(
      "track ended",
      String(await tracks(page)) === "ended",
      await tracks(page),
    );
    const last = await text(page, "frames");
    await page.waitForTimeout(300);
    check("no frames after stop", (await text(page, "frames")) === last);
    check(
      "last picture stays",
      red(await pixel(page, "preview", 0.25, 0.5)),
      await pixel(page, "preview", 0.25, 0.5),
    );
    await page.click("#clear");
    check("clears", (await pixel(page, "preview", 0.25, 0.5))[3] === 0);
    check(
      "gives the picture memory back",
      (await page.evaluate(() => document.getElementById("preview").width)) <
        640,
    );
    check(
      "keeps its size when cleared",
      String(await box(page, "preview")) === "1280,200",
      await box(page, "preview"),
    );

    await page.click("#front");
    check("opens again", await enough(page, 2), await text(page, "state"));
    check(
      "front is mirrored",
      blue(await pixel(page, "preview", 0.25, 0.5)),
      await pixel(page, "preview", 0.25, 0.5),
    );
    await page.evaluate(() =>
      window.streams
        .at(-1)
        .getVideoTracks()[0]
        .dispatchEvent(new Event("ended")),
    );
    check(
      "unplugged",
      await until(page, "state", "failed"),
      await text(page, "state"),
    );
    check(
      "all ended",
      (await tracks(page)).every((t) => t === "ended"),
      await tracks(page),
    );
    await page.evaluate(() => (window.refuse = "NotFoundError"));
    await page.click("#back");
    check("no camera", await until(page, "state", "failed"));
    await page.evaluate(() => (window.refuse = ""));

    await page.click("#slow");
    await page.click("#back");
    check("slow page runs", await enough(page, 2), await text(page, "state"));
    const from = Number(await text(page, "frames"));
    await page.waitForTimeout(2000);
    const got = Number(await text(page, "frames")) - from;
    check("slow page skips frames", got >= 2 && got <= 11, got);
    await page.click("#stop");
    const end = await text(page, "frames");
    await page.waitForTimeout(500);
    check("nothing was queued", (await text(page, "frames")) === end);
    await page.context().close();

    page = await visit(home, true, () => {
      delete HTMLVideoElement.prototype.requestVideoFrameCallback;
    });
    await page.click("#back");
    check(
      "runs without frame callbacks",
      await enough(page, 3),
      await text(page, "state"),
    );
    await page.context().close();

    page = await visit(home, false);
    await page.click("#back");
    check(
      "refused",
      await until(page, "state", "denied"),
      await text(page, "state"),
    );
    await page.context().grantPermissions(["camera"], { origin: home });
    await page.click("#back");
    check(
      "asked again after a refusal",
      await until(page, "state", "running"),
      await text(page, "state"),
    );
    await page.context().close();

    page = await visit(`http://camera.test:${port}/`, false);
    check(
      "no HTTPS",
      (await text(page, "state")) === "unsupported",
      await text(page, "state"),
    );
    await page.click("#back");
    check("still unsupported", (await text(page, "state")) === "unsupported");
    await page.context().close();
  } finally {
    await browser.close();
    server.close();
  }
  check("no page errors", errors.length === 0, errors);
  console.log(`${total - failures} of ${total} camera checks passed`);
  process.exit(failures ? 1 : 0);
})().catch((e) => {
  console.error(`FAIL ${e.stack}`);
  process.exit(1);
});
