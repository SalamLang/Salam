const fs = require("fs");
const path = require("path");
const { JSDOM } = require("jsdom");

const dir = process.argv[2];
if (!dir) {
  console.error("usage: node test-page-aria-current.js BUILD_DIR");
  console.error(
    "BUILD_DIR holds the unminified build of tests/en/page/pages/routes_aria_current/main.salam:",
  );
  console.error(
    "  salam build main.salam --platform=web --inline --no-minify --output=BUILD_DIR/index.html",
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

const html = fs.readFileSync(path.join(dir, "index.html"), "utf8");
const from = html.indexOf("var __salam_rt_hash");
const to = html.indexOf("function __salam_after_flush");
if (from < 0 || to < 0) {
  console.error("the router runtime is not in the build");
  process.exit(2);
}
const runtime = html.slice(from, to);

const dom = new JSDOM(
  '<a id="auto" href="/">auto</a><a id="own" href="/channels" aria-current="page">own</a>' +
    '<a id="ctl" href="/">ctl</a>',
  { url: "http://localhost/", runScripts: "outside-only" },
);
const w = dom.window;
const d = w.document;
w.eval(runtime);
const cur = (id) => d.getElementById(id).getAttribute("aria-current");
const go = (p) => {
  w.history.pushState({}, "", p);
  w.eval("__salam_rt_mark()");
};

w.eval("__salam_rt_mark()");
check("the router marks the links of the current page", cur("auto"), "page");
check("the author value stays where it is", cur("own"), "page");
d.getElementById("auto").setAttribute("aria-current", "step");
go("/channels");
check("a value the author put in its place is kept", cur("auto"), "step");
check("a mark the router set itself is removed", cur("ctl"), null);
check("the author value is kept", cur("own"), "page");
go("/");
check("the author replacement stays on the page it names", cur("auto"), "step");
check("the router marks again where it can", cur("ctl"), "page");
w.close();
process.exit(failures ? 1 : 0);
