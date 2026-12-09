const fs = require("fs");
const http = require("http");
const path = require("path");
const { JSDOM, VirtualConsole } = require("jsdom");

const root = process.argv[2];
if (!root) {
  console.error("usage: node test-page-lazy-jsdom.js PUBLIC_DIR");
  console.error(
    "PUBLIC_DIR is dist/public of: salam build tests/en/ssr/lazy --platform=web --ssr=dist",
  );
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
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const types = {
  ".html": "text/html; charset=utf-8",
  ".js": "text/javascript",
  ".css": "text/css",
};
let broken = "";
const requests = [];

const server = http.createServer((req, res) => {
  const p = decodeURIComponent(req.url.split("?")[0]);
  requests.push(p);
  const send = (code, file) => {
    res.writeHead(code, {
      "content-type": types[path.extname(file)] || "text/plain",
    });
    res.end(fs.readFileSync(file));
  };
  if (broken && p === broken) return send(404, path.join(root, "404.html"));
  let file = path.join(root, p);
  if (fs.existsSync(file) && fs.statSync(file).isDirectory())
    file = path.join(file, "index.html");
  if (!fs.existsSync(file)) return send(404, path.join(root, "404.html"));
  send(200, file);
});

async function open(origin, url, reloads) {
  const vc = new VirtualConsole();
  vc.on("jsdomError", (e) => {
    if (/navigation/i.test(e.message)) reloads.push(e.message);
  });
  const dom = await JSDOM.fromURL(origin + url, {
    runScripts: "dangerously",
    resources: "usable",
    pretendToBeVisual: true,
    virtualConsole: vc,
    beforeParse(w) {
      w.scrollTo = () => {};
      w.TextEncoder = w.TextEncoder || TextEncoder;
      w.TextDecoder = w.TextDecoder || TextDecoder;
      w.fetch = (u, o) => fetch(new URL(u, origin).href, o);
    },
  });
  await sleep(300);
  return dom.window;
}

(async () => {
  await new Promise((r) => server.listen(0, "127.0.0.1", r));
  const origin = "http://127.0.0.1:" + server.address().port;
  const reloads = [];
  const w = await open(origin, "/", reloads);
  const d = w.document;
  const body = () => d.body.textContent;
  const click = async (id) => {
    d.getElementById(id).dispatchEvent(
      new w.MouseEvent("click", { bubbles: true, cancelable: true, button: 0 }),
    );
    await sleep(400);
  };
  check("the home page shows its text", body().includes("home page words"));
  await click("to-intro");
  check("a lazy page of a layout loads", body().includes("intro page words"));
  check("the layout comes with it", body().includes("docs menu words"));
  check("no reload when a page loads", reloads.length === 0, reloads.length);
  await click("to-setup");
  check(
    "a second page of the layout loads",
    body().includes("setup page words"),
  );
  check("still no reload", reloads.length === 0, reloads.length);
  w.close();

  const w2 = await open(origin, "/", reloads);
  broken = "/docs/setup/";
  requests.length = 0;
  w2.document
    .getElementById("to-setup")
    .dispatchEvent(
      new w2.MouseEvent("click", {
        bubbles: true,
        cancelable: true,
        button: 0,
      }),
    );
  await sleep(800);
  const tries = requests.filter((r) => r.includes("/docs/setup")).length;
  check(
    "a page that cannot be loaded asks to reload the document",
    reloads.length === 1,
    reloads.length,
  );
  check("it fetched the page once", tries === 1, tries);
  w2.close();
  server.close();
  process.exit(failures ? 1 : 0);
})();
