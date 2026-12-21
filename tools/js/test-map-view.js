const fs = require("fs");
const http = require("http");
const path = require("path");
const zlib = require("zlib");
const { chromium } = require("playwright-core");

const file = process.argv[2];
if (!file) {
  console.error("usage: node test-map-view.js page.html");
  console.error(
    "page.html is tests/en/page/elements/map_shapes.salam built with salam build --platform=web --inline",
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

function crc(buf) {
  let c = ~0;
  for (const b of buf) {
    c ^= b;
    for (let k = 0; k < 8; k++) c = (c >>> 1) ^ (0xedb88320 & -(c & 1));
  }
  return ~c >>> 0;
}

function chunk(type, data) {
  const head = Buffer.alloc(8);
  head.writeUInt32BE(data.length, 0);
  head.write(type, 4, "latin1");
  const tail = Buffer.alloc(4);
  tail.writeUInt32BE(crc(Buffer.concat([head.subarray(4), data])), 0);
  return Buffer.concat([head, data, tail]);
}

function png() {
  const head = Buffer.alloc(13);
  head.writeUInt32BE(256, 0);
  head.writeUInt32BE(256, 4);
  head[8] = 8;
  head[9] = 0;
  const raw = Buffer.alloc(257 * 256, 200);
  for (let y = 0; y < 256; y++) raw[y * 257] = 0;
  return Buffer.concat([
    Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]),
    chunk("IHDR", head),
    chunk("IDAT", zlib.deflateSync(raw)),
    chunk("IEND", Buffer.alloc(0)),
  ]);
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

function listen(handler) {
  return new Promise((resolve) => {
    const s = http.createServer(handler);
    s.listen(0, "127.0.0.1", () => resolve(s));
  });
}

(async () => {
  const tile = png();
  let served = 0;
  let down = false;
  const tiles = await listen((req, res) => {
    if (down) {
      res.writeHead(503);
      res.end();
      return;
    }
    served++;
    res.writeHead(200, {
      "content-type": "image/png",
      "access-control-allow-origin": "*",
    });
    res.end(tile);
  });
  const tileBase = "http://127.0.0.1:" + tiles.address().port;
  const html = fs
    .readFileSync(path.resolve(file), "utf8")
    .split("https://tiles.example.org")
    .join(tileBase);
  const site = await listen((req, res) => {
    res.writeHead(200, { "content-type": "text/html; charset=utf-8" });
    res.end(html);
  });
  const url = "http://localhost:" + site.address().port + "/";

  const browser = await chromium.launch({ executablePath: browserPath() });
  const context = await browser.newContext({
    permissions: ["geolocation"],
    geolocation: { latitude: 35.7, longitude: 51.4, accuracy: 500 },
    viewport: { width: 800, height: 600 },
  });
  const page = await context.newPage();
  const errors = [];
  page.on("pageerror", (e) => errors.push(e.message));
  page.on("console", (m) => {
    if (m.type() === "error" && !/503/.test(m.text())) errors.push(m.text());
  });

  await page.goto(url);
  await page.waitForSelector('[data-slot="map-tiles"] img');
  await page.waitForFunction(
    () =>
      document.querySelectorAll('[data-slot="map-tiles"] img[data-from]')
        .length > 0 &&
      [...document.querySelectorAll('[data-slot="map-tiles"] img')].every(
        (i) => i.complete && i.naturalWidth === 256,
      ),
  );
  check("tiles fetched from the network", served > 0, "served " + served);
  check(
    "tiles are marked network",
    await page.$$eval('[data-slot="map-tiles"] img', (l) =>
      l.every((i) => i.getAttribute("data-from") === "network"),
    ),
  );

  const shapes = () =>
    page.$$eval('[data-slot="map-shapes"] path', (l) =>
      l.map((p) => ({
        d: p.getAttribute("d"),
        fill: p.getAttribute("fill"),
        stroke: p.getAttribute("stroke"),
        width: p.getAttribute("stroke-width"),
      })),
    );
  const box = await page.$eval('[data-slot="map-view"]', (e) => ({
    cx: e.clientWidth / 2,
    cy: e.clientHeight / 2,
  }));
  const at = (dx, dy) =>
    "M" + (box.cx + dx).toFixed(1) + " " + (box.cy + dy).toFixed(1);
  const before = await shapes();
  check("a line and a polygon are drawn", before.length === 2, before.length);
  check(
    "the line has its colour and width",
    before[0] && before[0].stroke === "#e11d48" && before[0].width === "6",
  );
  check(
    "the line starts at the centre",
    before[0] && before[0].d.startsWith(at(0, 0)),
    before[0] && before[0].d,
  );
  check(
    "the polygon is closed and filled",
    before[1] &&
      before[1].d.endsWith("Z") &&
      before[1].fill === "rgba(0,128,0,.3)",
  );

  await page.waitForSelector('[data-slot="map-me"]');
  const dot = await page.$eval('[data-slot="map-me"]', (e) => ({
    x: parseInt(e.style.left, 10),
    y: parseInt(e.style.top, 10),
  }));
  check(
    "the location dot is at the centre",
    dot.x === box.cx && dot.y === box.cy,
  );
  check(
    "the accuracy circle is drawn",
    await page.$eval(
      '[data-slot="map-me-range"]',
      (e) => parseInt(e.style.width, 10) > 10,
    ),
  );
  await context.setGeolocation({ latitude: 35.75, longitude: 51.45 });
  await page.waitForFunction(
    (x) =>
      parseInt(
        document.querySelector('[data-slot="map-me"]').style.left,
        10,
      ) !== x,
    box.cx,
  );
  check(
    "the dot follows the position",
    await page.$eval(
      '[data-slot="map-me"]',
      (e, c) =>
        parseInt(e.style.left, 10) > c.cx && parseInt(e.style.top, 10) < c.cy,
      box,
    ),
  );

  await page.mouse.move(box.cx, box.cy);
  await page.mouse.down();
  await page.mouse.move(box.cx - 60, box.cy - 30, { steps: 4 });
  await page.mouse.up();
  const after = await shapes();
  check(
    "dragging the map moves the line",
    after[0] && after[0].d.startsWith(at(-60, -30)),
    after[0] && after[0].d,
  );

  const cached = await page.evaluate(async () => {
    const name = document
      .querySelector('[data-slot="map-view"]')
      .getAttribute("data-cache");
    const c = await caches.open("salam-map-" + name);
    return (await c.keys()).length;
  });
  check("tiles are in the cache", cached > 0, cached);

  down = true;
  const before2 = served;
  await page.reload();
  await page.waitForFunction(
    () =>
      [...document.querySelectorAll('[data-slot="map-tiles"] img')].length >
        0 &&
      [...document.querySelectorAll('[data-slot="map-tiles"] img')].every(
        (i) => i.complete && i.naturalWidth === 256,
      ),
  );
  check(
    "tiles load offline from the cache",
    await page.$$eval('[data-slot="map-tiles"] img', (l) =>
      l.every((i) => i.getAttribute("data-from") === "cache"),
    ),
  );
  check("no tile was served while offline", served === before2);
  check("no page errors", errors.length === 0, errors.join(" | "));

  await browser.close();
  tiles.close();
  site.close();
  process.exit(failures ? 1 : 0);
})();
