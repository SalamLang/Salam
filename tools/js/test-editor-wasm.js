const fs = require("fs");
const path = require("path");
const vm = require("node:vm");

const dir = path.resolve(process.argv[2] || "editor");
const js = fs.readdirSync(dir).find((f) => /^salam-wa-.*\.js$/.test(f));
if (!js) {
  console.error(
    "no salam-wa-*.js in " + dir + "; build it with tools/bash/build-wasm.sh",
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
      "FAIL " +
        name +
        (detail !== undefined ? " (" + String(detail).slice(0, 300) + ")" : ""),
    );
  }
}

// A generator that is missing there still works, but it makes the first build
// load and run the whole layoutgen package.
function generatorsMissing() {
  const root = path.join(__dirname, "../..");
  const std = path.join(root, "std/layoutgen");
  const table = fs.readFileSync(
    path.join(root, "compiler/sal_layout/layout_gen_direct.salam"),
    "utf8",
  );
  return fs
    .readdirSync(std)
    .filter((f) => f.endsWith(".salam"))
    .flatMap((f) =>
      [
        ...fs
          .readFileSync(path.join(std, f), "utf8")
          .matchAll(/^pub func (\w+)\(n: Node\): Output:/gm),
      ].map((m) => m[1]),
    )
    .filter(
      (name) => name !== "design_page" && !table.includes(`(gen, "${name}")`),
    );
}
const missing = generatorsMissing();
check(
  "every page generator is built into the playground",
  missing.length === 0,
  missing.join(", "),
);

const cases = [
  {
    name: "a console program runs",
    kind: "app",
    lang: "en",
    src: 'func main:\n    name := "Salam"\n    println "Hello,", name\nend\n',
    want: (out) => out.indexOf("Hello, Salam") >= 0,
  },
  {
    name: "a loop runs",
    kind: "app",
    lang: "en",
    src: "func main:\n    mut s := 0\n    repeat 1000 in i:\n        s += i\n    end\n    println s\nend\n",
    want: (out) => out.trim() === "499500",
  },
  {
    name: "a page with colour names builds",
    kind: "layout",
    lang: "en",
    src: 'page:\n    title = "Colours"\n    box:\n        background = "blue"\n        color = "white"\n        paragraph: content = "hi" end\n    end\nend\n',
    want: (out) => /#0000ff/i.test(out) && /#ffffff/i.test(out),
  },
  {
    name: "a Persian page with colour names builds",
    kind: "layout",
    lang: "fa",
    src: 'صفحه:\n    عنوان = "رنگ"\n    جعبه:\n        پس‌زمینه = "آبی"\n        پاراگراف: محتوا = "سلام" پایان\n    پایان\nپایان\n',
    want: (out) => /#0000ff/i.test(out),
  },
  {
    name: "a component with state builds a page that updates",
    kind: "layout",
    lang: "en",
    src: 'component App:\n    count := 0\n    button:\n        content = "Go"\n        click = (): count++ end\n    end\n    paragraph: content = "Clicked " + count + " times" end\nend\npage:\n    App: end\nend\n',
    want: (out) =>
      out.indexOf("<script>") >= 0 && out.indexOf("Clicked ${") >= 0,
  },
  {
    name: "a page with a design builds",
    kind: "layout",
    lang: "en",
    src: 'page:\n    design = "shadcn"\n    button: content = "Say \\"hi\\"" variant = "outline" end\n    switch: end\nend\n',
    want: (out) =>
      out.includes("--ds-ring-soft") && /<button[^>]*>Say .*hi/.test(out),
  },
  {
    name: "a page importing the UI package builds from the shipped std cache",
    kind: "layout",
    lang: "en",
    src: 'import gui.ui\n\nfunc check():\n    println ui.ScopeRuns()\nend\n\npage:\n    button:\n        click = check\n        content = "Check"\n    end\nend\n',
    want: (out) =>
      out.indexOf("function ui_ScopeRuns") >= 0 && _sbrk(0) >>> 0 < 536870912,
    limit: 10000,
  },
  {
    name: "a page run as a program points to layout mode",
    kind: "app",
    lang: "en",
    src: 'page:\n    paragraph: content = "hi" end\nend\n',
    fail: true,
    want: (out) => out.indexOf("switch to Layout mode") >= 0,
  },
  {
    name: "a parse error is reported",
    kind: "app",
    lang: "en",
    src: "func main:\n    println (\nend\n",
    fail: true,
    want: (out) => /error/.test(out),
  },
];

for (const ex of [
  "01-hello.salam",
  "12-layout.salam",
  "26-bank_account.salam",
]) {
  const src = fs.readFileSync(
    path.join(__dirname, "../../tests/en/editor-selected", ex),
    "utf8",
  );
  const layout = /^page:/m.test(src);
  cases.push({
    name: "example " + ex + " runs",
    kind: layout ? "layout" : "app",
    lang: "en",
    src,
    want: () => true,
  });
}

global.require = require;
global.__dirname = dir;
global.__filename = path.join(dir, js);
global.Module = {
  thisProgram: "./this.program",
  locateFile: (f) => path.join(dir, f),
  print: () => {},
  printErr: () => {},
  onAbort: (e) => {
    console.log("FAIL the module aborted (" + e + ")");
    process.exit(1);
  },
};
global.Module.onRuntimeInitialized = () => {
  setTimeout(() => {
    const run = Module.cwrap("salam_web_run_app", "string", [
      "string",
      "string",
    ]);
    const lay = Module.cwrap("salam_web_build_layout", "string", [
      "string",
      "string",
    ]);
    const fmt = Module.cwrap("salam_web_format", "string", [
      "string",
      "string",
    ]);
    check(
      "format indents an English program",
      fmt("func main:\nprintln 1\nend\n", "en") ===
        "func main:\n    println 1\nend\n",
      fmt("func main:\nprintln 1\nend\n", "en"),
    );
    check(
      "format indents a Persian program",
      fmt("تابع نمایش:\nسرچاپ 1\nپایان\n", "fa") ===
        "تابع نمایش:\n    سرچاپ 1\nپایان\n",
      fmt("تابع نمایش:\nسرچاپ 1\nپایان\n", "fa"),
    );
    check("format rejects an unclosed string", fmt('x := "a', "en") === "");
    const before = Date.now();
    run(
      "func main:\n    mut s := 0\n    repeat 200000 in i:\n        s += i\n    end\n    println s\nend\n",
      "en",
    );
    const wall = Date.now() - before;
    const exec = Module._salam_web_exec_micros();
    check(
      "a run reports parse and execution time",
      Module._salam_web_parse_micros() >= 0 &&
        exec > 0 &&
        exec <= (wall + 5) * 1000,
      exec + " us of " + wall + " ms",
    );
    lay('page:\n    title = "t"\nend\n', "en");
    check(
      "a page build reports parse time and no execution time",
      Module._salam_web_parse_micros() >= 0 &&
        Module._salam_web_exec_micros() === -1,
    );
    const times = [];
    for (const c of cases) {
      const t0 = Date.now();
      const out = c.kind === "layout" ? lay(c.src, c.lang) : run(c.src, c.lang);
      const ms = Date.now() - t0;
      times.push(ms);
      const failed = Module._salam_web_last_failed() === 1;
      check(
        c.name + " in " + ms + " ms",
        failed === !!c.fail && c.want(out) && !(c.limit && ms > c.limit),
        out,
      );
    }
    const ui = cases.find((c) => c.name.indexOf("shipped std cache") >= 0).src;
    // The heap grows in steps of some MB and where a step falls depends on the
    // layout of the program, so a leak is measured in the bytes in use.
    const bytesInUse = () => {
      const info = _malloc(64);
      _mallinfo(info);
      const used = new DataView(HEAPU8.buffer).getUint32(info + 28, true);
      _free(info);
      return used;
    };
    const heap = [];
    const live = [];
    let rebuilt = true;
    for (let i = 0; i < 40; i++) {
      const line = "    println ui.ScopeRuns()\n";
      lay(ui.replace(line, line.repeat(i + 1)), "en");
      rebuilt = rebuilt && Module._salam_web_last_failed() === 0;
      heap.push(_sbrk(0) >>> 0);
      live.push(bytesInUse());
    }
    const grown = live[39] - live[9];
    const peak = Math.max(...heap);
    console.log("heap in MB: " + heap.map((n) => n >> 20).join(" "));
    console.log("in use in KB: " + live.map((n) => n >> 10).join(" "));
    check(
      "rebuilding a UI page does not keep more and more memory",
      rebuilt && live[9] > 1048576 && grown < 2097152 && peak < 536870912,
      grown + " more bytes in use after 30 builds, peak " + peak,
    );
    const stdin = Module.cwrap("salam_web_set_stdin", "string", [
      "string",
      "string",
    ]);
    const counter = (step) =>
      'component App:\n    count := 0\n    button:\n        content = "Go"\n        click = (): count += ' +
      step +
      ' end\n    end\n    paragraph: content = "Clicked " + count + " times" end\nend\npage:\n    App: end\nend\n';
    const plain = 'page:\n    paragraph: content = "hi" end\nend\n';
    const echo =
      'import io\n\nfunc main:\n    println "got", io.Input()\nend\n';
    const bad = "func main:\n    println missing\nend\n";
    const runs = [
      [lay, counter(1), "a page with state"],
      [lay, counter(2), "the same page after an edit"],
      [lay, plain, "a plain page"],
      [run, echo, "a program that reads input"],
      [run, bad, "a program with an error"],
    ];
    stdin("first", "\n");
    const alone = runs.map(([call, src]) => [
      call(src, "en"),
      Module._salam_web_last_failed(),
    ]);
    lay(counter(1), "en");
    check("std is loaded ahead after a page", Module.salamLoadStd() === true);
    run(echo, "en");
    check("std is loaded ahead after a run", Module.salamLoadStd() === true);
    for (let round = 1; round <= 2; round++) {
      runs.forEach(([call, src, name], i) => {
        const out = call(src, "en");
        check(
          name + " gives the same with std loaded ahead, round " + round,
          out === alone[i][0] &&
            Module._salam_web_last_failed() === alone[i][1],
          out,
        );
        Module.salamLoadStd();
      });
    }
    lay(counter(1), "en");
    check(
      "nothing is loaded again when a build found all of it",
      Module.salamLoadStd() === false,
    );
    stdin("second", "\n");
    check(
      "new input reaches a program with std loaded ahead",
      run(echo, "en").trim() === "got second",
    );
    let typed = [];
    let asked = 0;
    globalThis.salamReadLine = () => {
      asked++;
      return typed.length ? "+" + typed.shift() : "";
    };
    stdin("", "\n");
    const talk =
      'func main:\n    a := input ""\n    b := input ""\n    println a + "," + b\nend\n';
    for (const pair of [
      ["Sara", "7"],
      ["علی", "40"],
      ["Mina", "a line that is longer than every line before it"],
    ]) {
      typed = [...pair];
      const out = run(talk, "en");
      check("typed lines reach each run", out.includes(pair.join(",")), out);
      Module.salamLoadStd();
    }
    asked = 0;
    const prepare = Module.cwrap("salam_web_prepare", "number", [
      "string",
      "string",
    ]);
    check(
      "getting ready checks a program and does not run it",
      prepare(talk, "en") === 1 && asked === 0,
      asked,
    );
    const where =
      '@caller_line "line"\n@caller_file "file"\nfunc where(line: int = 0, file: str = ""):\n    println line, "[" + file + "]"\nend\n\nfunc main:\n    where()\nend\n';
    const place = run(where, "en");
    Module.salamLoadStd();
    check(
      "the place of a call is the same with std loaded ahead",
      place.trim() === "8 []" && run(where, "en") === place,
      place,
    );
    const cards =
      'page:\n    title = "Cards"\n    design = "shadcn"\n    card:\n        card header:\n            card title: content = "Title" end\n        end\n    end\nend\n';
    const first = lay(cards, "en");
    let same = Module._salam_web_last_failed() === 0;
    for (let i = 0; same && i < 80; i++) {
      same = lay(cards, "en") === first;
    }
    check("many compiles stay within the memory limit", same, first);
    times.sort((a, b) => a - b);
    console.log(
      "median call " +
        times[Math.floor(times.length / 2)] +
        " ms, slowest " +
        times[times.length - 1] +
        " ms",
    );
    console.log(
      failures === 0 ? "editor wasm ok" : failures + " check(s) failed",
    );
    process.exit(failures === 0 ? 0 : 1);
  }, 0);
};
vm.runInThisContext(fs.readFileSync(path.join(dir, js), "utf8"), {
  filename: js,
});
