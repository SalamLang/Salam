const fs = require("fs");
const http = require("http");
const { chromium } = require("playwright-core");

const file = process.argv[2];
if (!file) {
  console.error("usage: node test-editor-page.js editor/index.html");
  process.exit(2);
}
const browserFile = [
  process.env.CHROME,
  "/usr/bin/google-chrome",
  "/usr/bin/chromium",
  "/usr/bin/chromium-browser",
].find((f) => f && fs.existsSync(f));

let failures = 0;
function check(name, ok, detail) {
  if (ok) {
    console.log("PASS " + name);
  } else {
    failures++;
    console.log("FAIL " + name + (detail ? " (" + detail + ")" : ""));
  }
}

async function controls() {
  const d = document;
  const q = (s) => d.querySelector(s);
  const ids = [
    "#menu-toggle",
    "#mode-seg",
    "#lang-seg",
    "#dd-button",
    "#dd-list",
    "#theme",
    "#autorun",
    "#run",
    "#copy-code",
    "#copy-out",
    "#view-seg",
    "#code",
    "#hl",
    "#ln",
    "#output",
    "#preview",
    "#gutter",
    "#ac",
    "#anim-bar",
    "#scrim",
  ];
  for (const s of ids) check("control " + s, q(s) !== null);
  check(
    "mode buttons carry data-value",
    q('#mode-seg [data-value="layout"]') !== null,
  );
  check(
    "the code area is a direct child of the editor wrap",
    q("#code").parentElement === q("#edwrap"),
  );
  check(
    "language buttons carry data-value",
    q('#lang-seg [data-value="fa"]') !== null,
  );

  const tick = () => new Promise((done) => setTimeout(done, 0));

  const code = q("#code");
  let text = "func main:\n";
  for (let i = 0; i < 1500; i++) text += "    println " + i + "\n";
  code.value = text + "end\n";
  code.dispatchEvent(
    new window.InputEvent("input", {
      bubbles: true,
      inputType: "insertFromPaste",
    }),
  );
  await tick();
  check(
    "one line number per line",
    d.querySelectorAll("#ln .ln-row").length === code.value.split("\n").length,
  );
  code.value = "func main:\nend\n";
  code.dispatchEvent(
    new window.InputEvent("input", {
      bubbles: true,
      inputType: "insertFromPaste",
    }),
  );
  await tick();
  check(
    "line numbers shrink with the code",
    d.querySelectorAll("#ln .ln-row").length === 3,
  );

  q('#lang-seg [data-value="fa"]').click();
  await tick();
  check("fa switches dir to rtl", d.documentElement.dir === "rtl");
  check(
    "fa button becomes active",
    q('#lang-seg [data-value="fa"]').classList.contains("active"),
  );
  q('#lang-seg [data-value="en"]').click();
  await tick();
  check("en switches dir to ltr", d.documentElement.dir === "ltr");

  const before = q("#theme .theme-lbl").textContent;
  q("#theme").click();
  await tick();
  check(
    "theme button changes the label",
    q("#theme .theme-lbl").textContent !== before,
  );

  const on = q("#autorun").classList.contains("on");
  q("#autorun").click();
  await tick();
  check(
    "auto-run button toggles",
    q("#autorun").classList.contains("on") !== on,
  );

  q("#dd-button").click();
  await tick();
  check(
    "examples list opens",
    q("#dd-list").hidden === false && q("#dd-list").children.length > 0,
  );

  q("#menu-toggle").click();
  await tick();
  check("menu button opens the menu", d.body.classList.contains("menu-open"));
  q("#scrim").click();
  await tick();
  check("scrim closes the menu", !d.body.classList.contains("menu-open"));

  q('#mode-seg [data-value="layout"]').click();
  await tick();
  check(
    "layout mode becomes active",
    q('#mode-seg [data-value="layout"]').classList.contains("active"),
  );

  const gutter = q("#gutter");
  const split = q("#main-split");
  const PE = window.PointerEvent;
  const ptr = (target, type, x, buttons, pointerId = 1) =>
    target.dispatchEvent(
      new PE(type, {
        bubbles: true,
        cancelable: true,
        pointerId,
        clientX: x,
        clientY: 200,
        buttons,
      }),
    );
  let captured = false;
  gutter.setPointerCapture = () => {
    captured = true;
  };
  for (const [name, value] of [
    ["offsetLeft", 0],
    ["offsetTop", 0],
    ["offsetWidth", 1006],
    ["offsetHeight", 600],
  ])
    Object.defineProperty(split, name, { configurable: true, value });
  Object.defineProperty(gutter, "offsetWidth", {
    configurable: true,
    value: 6,
  });
  Object.defineProperty(gutter, "offsetHeight", {
    configurable: true,
    value: 600,
  });
  const root = d.documentElement;
  const cols = () =>
    root.style.getPropertyValue("--pane-a") +
    " " +
    root.style.getPropertyValue("--pane-b");
  const reset = () => {
    root.style.removeProperty("--pane-a");
    root.style.removeProperty("--pane-b");
  };
  const cleared = () =>
    !gutter.classList.contains("dragging") &&
    !d.body.classList.contains("resizing");
  const drag = async (endWith) => {
    reset();
    ptr(gutter, "pointerdown", 500, 1);
    ptr(gutter, "pointermove", 420, 1);
    const during = cols();
    endWith();
    await tick();
    const ended = cleared();
    const after = cols();
    ptr(d.body, "pointermove", 300, 1);
    return { during, ended, after, later: cols() };
  };
  const ends = [
    ["pointerup", () => ptr(gutter, "pointerup", 420, 0)],
    ["pointercancel", () => ptr(gutter, "pointercancel", 420, 0)],
    ["lostpointercapture", () => ptr(gutter, "lostpointercapture", 420, 0)],
    ["a window pointerup", () => ptr(d.body, "pointerup", 420, 0)],
    ["a window blur", () => window.dispatchEvent(new window.Event("blur"))],
  ];
  for (const [what, end] of ends) {
    const r = await drag(end);
    check(
      "the gutter resizes while dragged (" + what + ")",
      r.during === "417fr 583fr",
      r.during,
    );
    check("the drag classes clear on " + what, r.ended);
    check(
      "the split stays put after " + what,
      r.later === r.after,
      r.after + " then " + r.later,
    );
  }

  reset();
  ptr(gutter, "pointerdown", 500, 1);
  ptr(gutter, "pointermove", 420, 1);
  ptr(d.body, "pointermove", 250, 1, 2);
  check(
    "a second pointer does not move the split",
    cols() === "417fr 583fr",
    cols(),
  );
  ptr(d.body, "pointerup", 250, 0, 2);
  ptr(d.body, "pointercancel", 250, 0, 2);
  await tick();
  check("a second pointer does not end the drag", !cleared());
  ptr(gutter, "pointermove", 400, 1);
  check("the first pointer still drags", cols() === "397fr 603fr", cols());
  ptr(gutter, "pointerup", 400, 0);
  await tick();
  check("the first pointer ends the drag", cleared());
  check("the gutter captures the pointer", captured);
  check(
    "the drag sets no inline grid template",
    split.style.gridTemplateColumns === "" &&
      split.style.gridTemplateRows === "",
    split.getAttribute("style"),
  );
  gutter.dispatchEvent(new window.MouseEvent("dblclick", { bubbles: true }));
  check("a double click resets the split", cols() === " ", cols());
}

const shared = 'func main:\n    println "سلام"\nend\n';
const next = "func main:\n    println 2\nend\n";
const encode = (text) => Buffer.from(text, "utf8").toString("base64url");

const state = () => ({
  code: document.querySelector("#code").value,
  lang: document.documentElement.lang,
  langs: [...document.querySelectorAll("#lang-seg .active")].map(
    (e) => e.dataset.value,
  ),
  modes: [...document.querySelectorAll("#mode-seg .active")].map(
    (e) => e.dataset.value,
  ),
  hash: location.hash,
  example: localStorage.getItem("salam_example"),
  saved: localStorage.getItem("salam_code"),
});

(async () => {
  const server = http.createServer((request, response) => {
    const found = request.url.split("?")[0] === "/";
    response.writeHead(found ? 200 : 404, { "content-type": "text/html" });
    response.end(found ? fs.readFileSync(file) : "");
  });
  await new Promise((done) => server.listen(0, "127.0.0.1", done));
  const url = "http://127.0.0.1:" + server.address().port + "/";
  const browser = await chromium.launch({ executablePath: browserFile });
  const errors = [];
  const open = async (hash) => {
    const context = await browser.newContext();
    const page = await context.newPage();
    page.on("pageerror", (e) => errors.push(e.message));
    await page.exposeFunction("check", check);
    await page.goto(url + hash);
    await page.waitForSelector("#ln .ln-row");
    await page.waitForTimeout(100);
    return page;
  };

  const plain = await open("");
  check("no script errors on load", errors.length === 0, errors.join(" | "));
  await plain.evaluate(controls);
  check(
    "no script errors after clicks",
    errors.length === 0,
    errors.join(" | "),
  );

  const link = await open("#code=" + encode(shared) + "&lang=fa&mode=layout");
  let got = await link.evaluate(state);
  check("a shared link loads its code", got.code === shared, got.code);
  check(
    "a shared link sets the language",
    got.lang === "fa" && got.langs.join() === "fa",
  );
  check("a shared link sets the mode", got.modes.join() === "layout");
  check("a shared link clears the address", got.hash === "", got.hash);
  check(
    "a shared link ends in an editable custom example",
    got.example === "custom" && got.saved === shared,
  );
  const arabic = await (await open("#lang=ar")).evaluate(state);
  check(
    "a link with only a language keeps the example code",
    arabic.lang === "ar" && arabic.code.length > 0,
  );
  await link.evaluate(
    (hash) => {
      location.hash = hash;
    },
    "#code=" + encode(next) + "&lang=en",
  );
  await link.waitForTimeout(300);
  got = await link.evaluate(state);
  check(
    "a link opened in a running editor replaces the code",
    got.code === next,
    got.code,
  );
  check(
    "a link opened in a running editor sets the language",
    got.lang === "en",
  );
  const blank = "\n\nfunc main:\nend\n";
  got = await (await open("#code=" + encode(blank) + "&lang=en")).evaluate(
    state,
  );
  check(
    "empty lines at the start are kept",
    got.code === blank,
    JSON.stringify(got.code),
  );

  await browser.close();
  server.close();
  console.log(
    failures === 0 ? "editor page ok" : failures + " check(s) failed",
  );
  process.exit(failures === 0 ? 0 : 1);
})();
