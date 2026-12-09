const fs = require("fs");
const path = require("path");
const { JSDOM } = require("jsdom");

const dir = process.argv[2];
if (!dir) {
  console.error("usage: node test-page-layout-state.js BUILD_DIR");
  console.error(
    "BUILD_DIR holds the build of tests/en/page/pages/routes_layout_state/main.salam:",
  );
  console.error(
    "  salam build main.salam --platform=web --output=BUILD_DIR/index.html",
  );
  process.exit(2);
}

let failures = 0;
function check(name, got, want) {
  if (got === want) {
    console.log("PASS " + name);
  } else {
    failures++;
    console.log("FAIL " + name + " (" + got + ", want " + want + ")");
  }
}

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

(async () => {
  const html = fs.readFileSync(path.join(dir, "index.html"), "utf8");
  const dom = new JSDOM(html, {
    url: "http://localhost/",
    runScripts: "dangerously",
    pretendToBeVisual: true,
    beforeParse(w) {
      w.scrollTo = () => {};
      w.TextEncoder = w.TextEncoder || TextEncoder;
      w.TextDecoder = w.TextDecoder || TextDecoder;
    },
  });
  const w = dom.window;
  const d = w.document;
  const q = (s) => d.querySelector(s);
  const text = (s) => (q(s) ? q(s).textContent : null);
  const press = async (s) => {
    w.eval(q(s).getAttribute("onclick"));
    await sleep(40);
  };
  const go = async (label) => {
    const a = [...d.querySelectorAll("a")].find((x) => x.textContent === label);
    a.dispatchEvent(
      new w.MouseEvent("click", { bubbles: true, cancelable: true, button: 0 }),
    );
    await sleep(60);
  };
  await sleep(80);
  const node = q("#count");
  await press("#count");
  await press("#count");
  check("the layout counts", text("#count"), "count 2");
  await go("about");
  check("the page changed", text("h1"), "About");
  check("the layout keeps its state", text("#count"), "count 2");
  check("the layout keeps its element", q("#count") === node, true);
  await go("cart");
  await press("#taps");
  check("the nested layout counts", text("#taps"), "taps 1");
  await go("about");
  check("leaving the nested layout drops it", q("#taps"), null);
  check("the outer layout still keeps its state", text("#count"), "count 2");
  await go("cart");
  check("a new nested layout starts fresh", text("#taps"), "taps 0");
  await go("home");
  check("home inside the layout", text("h1"), "Home");
  check("the layout state survives", text("#count"), "count 2");
  w.close();
  process.exit(failures ? 1 : 0);
})();
