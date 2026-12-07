const fs = require("fs");
const { JSDOM, VirtualConsole } = require("jsdom");

const file = process.argv[2];
if (!file) {
  console.error("usage: node test-editor-page.js editor/index.html");
  process.exit(2);
}

let failures = 0;
function check(name, ok, detail) {
  if (ok) {
    console.log("PASS " + name);
  } else {
    failures++;
    console.log("FAIL " + name + (detail ? " (" + detail + ")" : ""));
  }
}

const errors = [];
const vc = new VirtualConsole();
vc.on("jsdomError", (e) => {
  const m = String(e.message);
  if (m.indexOf("Could not parse CSS stylesheet") === 0) return;
  errors.push(m.slice(0, 200));
});

const html = fs.readFileSync(file, "utf8");
function makeDom(url) {
  return new JSDOM(html, {
    runScripts: "dangerously",
    pretendToBeVisual: true,
    virtualConsole: vc,
    url,
    beforeParse(w) {
      w.TextEncoder = TextEncoder;
      w.TextDecoder = TextDecoder;
      w.matchMedia = (q) => ({
        matches: false,
        media: q,
        addEventListener() {},
        removeEventListener() {},
        addListener() {},
        removeListener() {},
      });
    },
  });
}
const dom = makeDom("http://localhost/");
const d = dom.window.document;
const q = (s) => d.querySelector(s);

const controls = [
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
for (const s of controls) check("control " + s, q(s) !== null);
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

setTimeout(() => {
  check("no script errors on load", errors.length === 0, errors.join(" | "));

  const code = q("#code");
  let text = "func main:\n";
  for (let i = 0; i < 1500; i++) text += "    println " + i + "\n";
  code.value = text + "end\n";
  code.dispatchEvent(
    new dom.window.InputEvent("input", { inputType: "insertFromPaste" }),
  );
  check(
    "one line number per line",
    d.querySelectorAll("#ln-inner .ln-row").length ===
      code.value.split("\n").length,
  );
  check(
    "the line number column widens for four digits",
    /4ch/.test(q("#ln").style.width),
    q("#ln").style.width,
  );
  code.value = "func main:\nend\n";
  code.dispatchEvent(
    new dom.window.InputEvent("input", { inputType: "insertFromPaste" }),
  );
  check(
    "line numbers shrink with the code",
    d.querySelectorAll("#ln-inner .ln-row").length === 3,
  );

  q('#lang-seg [data-value="fa"]').click();
  check("fa switches dir to rtl", d.documentElement.dir === "rtl");
  check(
    "fa button becomes active",
    q('#lang-seg [data-value="fa"]').classList.contains("active"),
  );
  q('#lang-seg [data-value="en"]').click();
  check("en switches dir to ltr", d.documentElement.dir === "ltr");

  const before = q("#theme .theme-lbl").textContent;
  q("#theme").click();
  check(
    "theme button changes the label",
    q("#theme .theme-lbl").textContent !== before,
  );

  const on = q("#autorun").classList.contains("on");
  q("#autorun").click();
  check(
    "auto-run button toggles",
    q("#autorun").classList.contains("on") !== on,
  );

  q("#dd-button").click();
  check(
    "examples list opens",
    q("#dd-list").hidden === false && q("#dd-list").children.length > 0,
  );

  q("#menu-toggle").click();
  check("menu button opens the menu", d.body.classList.contains("menu-open"));
  q("#scrim").click();
  check("scrim closes the menu", !d.body.classList.contains("menu-open"));

  q('#mode-seg [data-value="layout"]').click();
  check(
    "layout mode becomes active",
    q('#mode-seg [data-value="layout"]').classList.contains("active"),
  );

  const gutter = q("#gutter");
  const split = q("#main-split");
  const PE = dom.window.PointerEvent || dom.window.MouseEvent;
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
  const cols = () =>
    split.style.getPropertyValue("--pane-a") +
    " " +
    split.style.getPropertyValue("--pane-b");
  const reset = () => {
    split.style.removeProperty("--pane-a");
    split.style.removeProperty("--pane-b");
  };
  const cleared = () =>
    !gutter.classList.contains("dragging") &&
    !split.classList.contains("resizing");
  const drag = (endWith) => {
    reset();
    ptr(gutter, "pointerdown", 500, 1);
    ptr(gutter, "pointermove", 420, 1);
    const during = cols();
    endWith();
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
    [
      "a window blur",
      () => dom.window.dispatchEvent(new dom.window.Event("blur")),
    ],
    ["a move with no button held", () => ptr(d.body, "pointermove", 360, 0)],
  ];
  for (const [what, end] of ends) {
    const r = drag(end);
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
  check("a second pointer does not end the drag", !cleared());
  ptr(gutter, "pointermove", 400, 1);
  check("the first pointer still drags", cols() === "397fr 603fr", cols());
  ptr(gutter, "pointerup", 400, 0);
  check("the first pointer ends the drag", cleared());
  check("the gutter captures the pointer", captured);
  check(
    "the drag sets no inline grid template",
    split.style.gridTemplateColumns === "" &&
      split.style.gridTemplateRows === "",
    split.getAttribute("style"),
  );
  gutter.dispatchEvent(
    new dom.window.MouseEvent("dblclick", { bubbles: true }),
  );
  check("a double click resets the split", cols() === " ", cols());

  check(
    "no script errors after clicks",
    errors.length === 0,
    errors.join(" | "),
  );
  const shared = 'func main:\n    println "سلام"\nend\n';
  const encoded = Buffer.from(shared, "utf8").toString("base64url");
  const link = makeDom(
    "http://localhost/#code=" + encoded + "&lang=fa&mode=layout",
  );
  const plain = makeDom("http://localhost/#lang=ar");
  setTimeout(() => {
    const ld = link.window.document;
    check(
      "a shared link loads its code",
      ld.querySelector("#code").value === shared,
      ld.querySelector("#code").value,
    );
    check(
      "a shared link sets the language",
      ld.documentElement.lang === "fa" &&
        ld
          .querySelector('#lang-seg [data-value="fa"]')
          .classList.contains("active"),
    );
    check(
      "a shared link sets the mode",
      ld
        .querySelector('#mode-seg [data-value="layout"]')
        .classList.contains("active"),
    );
    check(
      "a shared link clears the address",
      link.window.location.hash === "",
      link.window.location.hash,
    );
    check(
      "a shared link ends in an editable custom example",
      link.window.localStorage.getItem("salam_example") === "custom" &&
        link.window.localStorage.getItem("salam_code") === shared,
    );
    check(
      "a link with only a language keeps the example code",
      plain.window.document.documentElement.lang === "ar" &&
        plain.window.document.querySelector("#code").value.length > 0,
    );
    const next = "func main:\n    println 2\nend\n";
    link.window.location.hash =
      "#code=" + Buffer.from(next, "utf8").toString("base64url") + "&lang=en";
    setTimeout(() => {
      check(
        "a link opened in a running editor replaces the code",
        ld.querySelector("#code").value === next,
        ld.querySelector("#code").value,
      );
      check(
        "a link opened in a running editor sets the language",
        ld.documentElement.lang === "en",
      );
      console.log(
        failures === 0 ? "editor page ok" : failures + " check(s) failed",
      );
      process.exit(failures === 0 ? 0 : 1);
    }, 300);
  }, 500);
}, 1500);
