// Usage: node test-page-scan.js DIR
// DIR holds the index.html written by tools/bash/test-page-scan.sh. The camera
// is the fake device of Chromium, fed with a QR code and a barcode in turn.
const fs = require("node:fs");
const http = require("node:http");
const path = require("node:path");
const { chromium } = require("playwright-core");

const root = process.argv[2];
if (!root) {
  console.error("usage: node test-page-scan.js DIR");
  process.exit(2);
}

const width = 640;
const height = 480;
const QR_TEXT = "salam-web";
const QR = [
  "#######.#.#...#######",
  "#.....#...#...#.....#",
  "#.###.#..#..#.#.###.#",
  "#.###.#...##..#.###.#",
  "#.###.#.##.##.#.###.#",
  "#.....#.##.#..#.....#",
  "#######.#.#.#.#######",
  ".........##.#........",
  ".#######..###..##...#",
  "###..#.#...#.#.##.#.#",
  ".#..###...##.#...###.",
  ".....#.###...#..#####",
  "..###.#.......#......",
  "........#..#....##.##",
  "#######.#.###.#...##.",
  "#.....#.##.##....###.",
  "#.###.#.#.#.#...#...#",
  "#.###.#.#..######.#..",
  "#.###.#.##..#.##.##..",
  "#.....#.#.#####..##..",
  "#######..#..#...#..#.",
];
const BAR_TEXT = "5901234123457";
const BAR =
  "#.#...#.##.#..###.##..##..#..##.####.#..###.#.#.#.##..##.##.##..#....#.#.###..#..###.#...#..#.#";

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

function picture(rows, across, down) {
  const luma = Buffer.alloc(width * height, 220);
  const left = (width - rows[0].length * across) / 2;
  const top = (height - rows.length * down) / 2;
  for (let y = 0; y < rows.length * down; y++) {
    const row = rows[Math.floor(y / down)];
    for (let x = 0; x < row.length * across; x++) {
      if (row[Math.floor(x / across)] === "#")
        luma[Math.floor(top + y) * width + Math.floor(left + x)] = 20;
    }
  }
  const chroma = Buffer.alloc((width * height) / 2, 128);
  return Buffer.concat([Buffer.from("FRAME\n"), luma, chroma]);
}

function writeVideo(file) {
  const qr = picture(QR, 10, 10);
  const bar = picture([BAR], 5, 160);
  fs.writeFileSync(
    file,
    Buffer.concat([
      Buffer.from(`YUV4MPEG2 W${width} H${height} F10:1 Ip A1:1 C420mpeg2\n`),
      ...Array(15).fill(qr),
      ...Array(15).fill(bar),
    ]),
  );
}

const green = (p) => p[0] < 60 && p[1] > 180 && p[2] < 120 && p[3] === 255;

// Stands in for BarcodeDetector, which desktop Linux browsers do not have.
const detector = (mode) => {
  window.asks = [];
  window.busy = 0;
  window.most = 0;
  if (mode === "absent") {
    delete window.BarcodeDetector;
    return;
  }
  window.BarcodeDetector = class {
    static async getSupportedFormats() {
      return ["qr_code", "code_128", "code_39", "ean_13", "ean_8", "upc_e"];
    }
    constructor({ formats }) {
      this.formats = formats;
    }
    async detect(image) {
      window.asks.push([image.width, image.height, this.formats.length]);
      window.most = Math.max(window.most, ++window.busy);
      await new Promise((r) => setTimeout(r, 40));
      window.busy--;
      if (mode === "failing") throw new Error("no detector today");
      return this.formats.includes("qr_code")
        ? [{ format: "qr_code", rawValue: "from the platform" }]
        : [{ format: "ean_13", rawValue: "0036000291452" }];
    }
  };
};

const watch = () => {
  window.streams = [];
  const media = navigator.mediaDevices;
  if (!media) return;
  const ask = media.getUserMedia.bind(media);
  media.getUserMedia = async (wanted) => {
    const stream = await ask(wanted);
    window.streams.push(stream);
    return stream;
  };
};

// One code that stays in view, and a clock that makes each search look like it
// took more than a second.
const slowAndStill = (rows) => {
  const now = performance.now.bind(performance);
  window.asked = 0;
  performance.now = () => now() + 1100 * window.asked++;
  navigator.mediaDevices.getUserMedia = async () => {
    const canvas = document.createElement("canvas");
    canvas.width = 640;
    canvas.height = 480;
    const ctx = canvas.getContext("2d");
    const draw = () => {
      ctx.fillStyle = "#ddd";
      ctx.fillRect(0, 0, 640, 480);
      ctx.fillStyle = "#111";
      rows.forEach((row, y) => {
        [...row].forEach((dot, x) => {
          if (dot === "#") ctx.fillRect(215 + x * 10, 135 + y * 10, 10, 10);
        });
      });
    };
    draw();
    setInterval(draw, 50);
    return canvas.captureStream(20);
  };
};

(async () => {
  const server = http.createServer((_req, res) => {
    res.writeHead(200, { "content-type": "text/html; charset=utf-8" });
    res.end(fs.readFileSync(path.join(root, "index.html")));
  });
  await new Promise((r) => server.listen(0, "127.0.0.1", r));
  const home = `http://127.0.0.1:${server.address().port}`;
  const video = path.join(root, "codes.y4m");
  writeVideo(video);
  const browser = await chromium.launch({
    executablePath: browserPath(),
    args: [
      "--use-fake-device-for-media-stream",
      `--use-file-for-fake-video-capture=${video}`,
    ],
  });
  const errors = [];
  const visit = async (allowed, still, platform) => {
    const context = await browser.newContext();
    if (allowed) await context.grantPermissions(["camera"], { origin: home });
    const page = await context.newPage();
    page.setDefaultTimeout(15000);
    page.on("pageerror", (e) => errors.push(e.message));
    await page.addInitScript(watch);
    if (still) await page.addInitScript(slowAndStill, QR);
    if (platform) await page.addInitScript(detector, platform);
    await page.goto(home);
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
  const corner = (page) =>
    page.evaluate(() => {
      const c = document.getElementById("preview");
      const side = Math.floor((Math.min(c.width, c.height) * 5) / 8);
      const x = Math.floor((c.width - side) / 2) + 2;
      const y = Math.floor((c.height - side) / 2) + 2;
      return Array.from(c.getContext("2d").getImageData(x, y, 1, 1).data);
    });
  const ended = (page) =>
    page.evaluate(() =>
      window.streams.every((s) =>
        s.getTracks().every((t) => t.readyState === "ended"),
      ),
    );

  try {
    let page = await visit(true);
    check("starts idle", (await text(page, "state")) === "idle");
    await page.click("#once");
    check("finds a code", await until(page, "count", "1"));
    const first = [await text(page, "kind"), await text(page, "text")].join(
      " ",
    );
    check(
      "reads it",
      [`qr ${QR_TEXT}`, `bar ${BAR_TEXT}`].includes(first),
      first,
    );
    check("then closes", await until(page, "state", "done"));
    check("track ended", await ended(page));
    check("corners turn green", green(await corner(page)), await corner(page));

    await page.click("#keep");
    check("keeps reading", await until(page, "count", "3"));
    check("stays open", (await text(page, "state")) === "running");
    const seen = await page
      .waitForFunction(() => {
        window.read ??= new Set();
        window.read.add(document.getElementById("text").textContent);
        return window.read.size > 1 && [...window.read].sort();
      })
      .then(
        (all) => all.jsonValue(),
        () => [],
      );
    check(
      "reads both codes",
      String(seen) === String([BAR_TEXT, QR_TEXT]),
      seen,
    );
    await page.click("#stop");
    check("stops", await until(page, "state", "done"));
    check("stopped track ended", await ended(page));
    check("clears the picture", (await corner(page))[3] === 0);

    await page.click("#bars");
    check("only barcodes", await until(page, "text", BAR_TEXT));
    await page.click("#codes");
    check("only QR codes", await until(page, "text", QR_TEXT));
    check(
      "no corners",
      (await corner(page))[0] < 250 && !green(await corner(page)),
      await corner(page),
    );
    await page.click("#bars");
    check(
      "corners are white",
      await page
        .waitForFunction(() => {
          const c = document.getElementById("preview");
          const side = Math.floor((Math.min(c.width, c.height) * 5) / 8);
          const x = Math.floor((c.width - side) / 2) + 2;
          const y = Math.floor((c.height - side) / 2) + 2;
          const p = c.getContext("2d").getImageData(x, y, 1, 1).data;
          return p[0] > 250 && p[1] > 250 && p[2] > 250;
        })
        .then(
          () => true,
          () => false,
        ),
    );
    await page.context().close();

    page = await visit(true, true);
    await page.click("#keep");
    check("finds the code in view", await until(page, "count", "1"));
    const asked = await page.evaluate(() => window.asked);
    check(
      "goes on searching",
      await page
        .waitForFunction((n) => window.asked >= n, asked + 6)
        .then(
          () => true,
          () => false,
        ),
    );
    check(
      "reports a code in view once",
      (await text(page, "count")) === "1",
      await text(page, "count"),
    );
    await page.context().close();

    page = await visit(true, false, "working");
    await page.click("#once");
    check(
      "asks the platform reader",
      await until(page, "text", "from the platform"),
      await text(page, "text"),
    );
    check(
      "names the platform reader",
      (await text(page, "platform")) === "platform",
    );
    check("then closes too", await until(page, "state", "done"));
    const ask = await page.evaluate(() => window.asks[0]);
    check(
      "hands it the frame",
      String(ask) === String([width, height, 6]),
      ask,
    );
    await page.click("#bars");
    check(
      "reads UPC-A as the own reader does",
      await until(page, "text", "036000291452"),
      await text(page, "text"),
    );
    await page.click("#keep");
    check("finds it once", await until(page, "count", "1"));
    await page.waitForFunction(() => window.asks.length > 4);
    check(
      "one question at a time",
      (await page.evaluate(() => window.most)) === 1,
    );
    await page.click("#stop");
    await page.click("#keep");
    await page.click("#stop");
    await page.waitForTimeout(200);
    check("drops late answers", (await text(page, "count")) === "0");
    await page.context().close();

    for (const mode of ["absent", "failing"]) {
      page = await visit(true, false, mode);
      await page.click("#once");
      check(`reads by itself when ${mode}`, await until(page, "count", "1"));
      const read = await text(page, "text");
      check(
        `its own reading, ${mode}`,
        [QR_TEXT, BAR_TEXT].includes(read),
        read,
      );
      check(
        `says it has no reader, ${mode}`,
        (await text(page, "platform")) === "own",
        await text(page, "platform"),
      );
      await page.context().close();
    }

    page = await visit(false);
    await page.click("#once");
    check(
      "refused",
      await until(page, "state", "denied"),
      await text(page, "state"),
    );
    await page.context().close();
  } finally {
    await browser.close();
    server.close();
  }
  check("no page errors", errors.length === 0, errors);
  console.log(`${total - failures} of ${total} scanner checks passed`);
  process.exit(failures ? 1 : 0);
})().catch((e) => {
  console.error(`FAIL ${e.stack}`);
  process.exit(1);
});
