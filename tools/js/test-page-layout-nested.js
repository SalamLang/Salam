const fs = require("fs");
const path = require("path");
const { JSDOM } = require("jsdom");

const dir = process.argv[2];
if (!dir) {
  console.error("usage: node test-page-layout-nested.js BUILD_DIR");
  console.error(
    "BUILD_DIR holds the build of tests/en/page/pages/routes_layout_nested/main.salam:",
  );
  console.error("  salam build main.salam --platform=web --output=BUILD_DIR/index.html");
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
  const go = async (id) => {
    q("#" + id).dispatchEvent(
      new w.MouseEvent("click", { bubbles: true, cancelable: true, button: 0 }),
    );
    await sleep(80);
  };
  await sleep(100);
  await go("to-a");
  check("the nested page shows", text("h2"), "Page a");
  w.eval(q("#taps").getAttribute("onclick"));
  await sleep(40);
  w.eval(q("#taps").getAttribute("onclick"));
  await sleep(40);
  check("the nested layout counts", text("#taps"), "taps 2");
  const node = q("#taps");
  await go("to-b");
  check("the sibling page shows", text("h2"), "Page b");
  check("a stateful layout under a stateless one keeps its state", text("#taps"), "taps 2");
  check("it keeps its element", q("#taps") === node, true);
  await go("to-home");
  check("leaving the nested layout drops it", q("#taps"), null);
  await go("to-a");
  check("coming back starts it fresh", text("#taps"), "taps 0");
  w.close();
  process.exit(failures ? 1 : 0);
})();
