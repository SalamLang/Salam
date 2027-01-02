const fs = require("fs");
const http = require("http");
const path = require("path");
const { chromium } = require("playwright-core");

const root = path.resolve(process.argv[2] || "editor");
const shots = process.argv[3] || "";
const wantWasm = process.env.EDITOR_NO_WASM !== "1";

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

const types = {
  ".html": "text/html",
  ".js": "text/javascript",
  ".wasm": "application/wasm",
  ".svg": "image/svg+xml",
  ".woff2": "font/woff2",
  ".json": "application/json",
  ".webmanifest": "application/manifest+json",
};
const server = http.createServer((req, res) => {
  let p = decodeURIComponent(req.url.split("?")[0]);
  if (p.endsWith("/")) p += "index.html";
  const f = path.join(root, path.normalize(p));
  if (
    !f.startsWith(root) ||
    !fs.existsSync(f) ||
    fs.statSync(f).isDirectory()
  ) {
    res.writeHead(404);
    res.end();
    return;
  }
  res.writeHead(200, {
    "Content-Type": types[path.extname(f)] || "application/octet-stream",
  });
  fs.createReadStream(f).pipe(res);
});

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

async function setCode(page, text) {
  await page.evaluate((t) => {
    const c = document.querySelector("#code");
    c.value = t;
    c.dispatchEvent(
      new InputEvent("input", { bubbles: true, inputType: "insertFromPaste" }),
    );
    const view = document.querySelector("#edwrap");
    view.scrollTop = 0;
    view.scrollLeft = 0;
  }, text);
  await page.waitForTimeout(150);
}

server.listen(0, "127.0.0.1", async () => {
  const url = "http://127.0.0.1:" + server.address().port + "/";
  const browser = await chromium.launch({ executablePath: browserPath() });
  const page = await browser.newPage({
    viewport: { width: 1280, height: 800 },
  });
  const errors = [];
  page.on("pageerror", (e) => errors.push(e.message));
  await page.goto(url, { waitUntil: "load" });
  const shot = async (n) => {
    if (shots) await page.screenshot({ path: path.join(shots, n + ".png") });
  };

  if (wantWasm) {
    const ready = await page
      .waitForFunction(
        () =>
          document.querySelector("#run") &&
          !document.querySelector("#run").disabled &&
          /ok|err/.test(document.querySelector("#status").className),
        null,
        { timeout: 120000 },
      )
      .then(
        () => true,
        () => false,
      );
    check("the compiler loads", ready, await page.textContent("#status"));
    check(
      "the first example runs",
      (await page.textContent("#output")).indexOf("Hello, Salam") >= 0,
      await page.textContent("#output"),
    );
  }
  if (await page.$eval("#autorun", (e) => e.classList.contains("on")))
    await page.click("#autorun");

  const box = await page.$eval("#edwrap", (e) => {
    const r = e.getBoundingClientRect();
    return { x: r.x, y: r.y, w: r.width, h: r.height };
  });
  const code = await page.$eval("#code", (c) => ({
    h: c.getBoundingClientRect().height,
    parent: c.parentElement.id,
  }));
  check(
    "the code area fills the editor",
    Math.abs(code.h - box.h) < 2,
    code.h + " vs " + box.h,
  );
  check(
    "the code area sits in the editor wrap",
    code.parent === "edwrap",
    code.parent,
  );

  const rowBox = (n) =>
    page.evaluate((k) => {
      const r = document
        .querySelectorAll(".ln-row")
        [k - 1].getBoundingClientRect();
      return { y: r.y, h: r.height };
    }, n);
  const clickLine = async (n, dx) => {
    const r = await rowBox(n);
    const x = await page.$eval("#edwrap", (e) => e.getBoundingClientRect().x);
    await page.mouse.click(x + dx, r.y + r.h / 2);
  };
  const caretLine = () =>
    page.evaluate(() => {
      const c = document.querySelector("#code");
      return c.value.slice(0, c.selectionStart).split("\n").length;
    });

  await setCode(
    page,
    'func main:\n    println "one"\n    println "two"\n    println "three"\nend\n',
  );
  await clickLine(3, 300);
  check(
    "a click on line 3 puts the caret on line 3",
    (await caretLine()) === 3,
    await caretLine(),
  );
  await page.keyboard.type("Q");
  check(
    "typing goes where the click was",
    (await page.$eval("#code", (c) => c.value.split("\n")[2])).indexOf("Q") >=
      0,
  );
  await page.evaluate(() => document.activeElement.blur());
  await page.mouse.click(box.x + box.w / 2, box.y + box.h - 30);
  check(
    "a click below the code focuses the editor",
    (await page.evaluate(() => document.activeElement.id)) === "code",
  );

  let long = "func main:\n";
  for (let i = 1; i <= 1200; i++) {
    long +=
      i % 7 === 0
        ? "    // a comment long enough to run past the right edge of the editor and scroll it sideways " +
          i +
          "\n"
        : "    x" + i + " := " + i + "\n";
  }
  long += "end\n";
  await setCode(page, long);
  const rows = await page.$$eval(".ln-row", (l) => l.length);
  const lines = await page.$eval("#code", (c) => c.value.split("\n").length);
  check("one line number per line", rows === lines, rows + " vs " + lines);
  const fit = await page.evaluate(() => {
    const r = Array.from(document.querySelectorAll(".ln-row")).pop();
    return r.scrollWidth <= r.clientWidth;
  });
  check("four digit line numbers fit their column", fit);

  await page.mouse.move(box.x + box.w / 2, box.y + box.h / 2);
  for (let i = 0; i < 30; i++) await page.mouse.wheel(0, 2000);
  await page.waitForTimeout(200);
  const places = () =>
    page.evaluate(() => {
      const view = document.querySelector("#edwrap");
      const box = (e) => e.getBoundingClientRect();
      const code = box(document.querySelector("#code"));
      const colours = box(document.querySelector("#hl"));
      const numbers = box(document.querySelector("#ln"));
      return {
        top: view.scrollTop,
        left: view.scrollLeft,
        code: [code.x, code.y],
        colours: [colours.x, colours.y],
        row: box(document.querySelectorAll(".ln-row")[0]).y,
        line: box(document.querySelector("#hl .cl")).y,
        numbers: numbers.x - box(view).x,
      };
    });
  const same = (a, b) => a.every((v, i) => Math.abs(v - b[i]) < 1);
  const down = await places();
  check("the wheel scrolls the code", down.top > 1000, down.top);
  check(
    "the colours lie on the text after a scroll",
    same(down.code, down.colours),
    JSON.stringify(down),
  );
  check(
    "the line numbers stay beside their lines after a scroll",
    Math.abs(down.row - down.line) < 1,
    JSON.stringify(down),
  );
  const near = rows - 5;
  await clickLine(near, 300);
  check(
    "a click after scrolling lands on its line",
    (await caretLine()) === near,
    (await caretLine()) + " vs " + near,
  );
  await shot("scrolled");
  await page.mouse.move(box.x + box.w / 2, box.y + box.h / 2);
  for (let i = 0; i < 10; i++) await page.mouse.wheel(3000, 0);
  await page.waitForTimeout(200);
  const aside = await places();
  check(
    "the colours lie on the text after a sideways scroll",
    aside.left > 0 && same(aside.code, aside.colours),
    JSON.stringify(aside),
  );
  check(
    "the line numbers stay at the side during a sideways scroll",
    Math.abs(aside.numbers) < 1,
    JSON.stringify(aside),
  );

  await page.click('#lang-seg [data-value="fa"]');
  await setCode(page, 'تابع ریشه:\n    سرچاپ "یک"\n    سرچاپ "دو"\nپایان\n');
  await clickLine(3, 300);
  check(
    "right to left: a click on line 3 puts the caret on line 3",
    (await caretLine()) === 3,
    await caretLine(),
  );
  await shot("persian");
  await page.click('#lang-seg [data-value="en"]');

  if (wantWasm) {
    await setCode(
      page,
      'func main:\n    repeat 3 in i:\n        println "line", i\n    end\nend\n',
    );
    await page.click("#run");
    await page.waitForFunction(
      () => /ok|err/.test(document.querySelector("#status").className),
      null,
      { timeout: 120000 },
    );
    check(
      "Run prints the output",
      (await page.textContent("#output")).indexOf("line 2") >= 0,
      await page.textContent("#output"),
    );
    const metrics = await page.textContent("#metrics");
    check(
      "a run shows parse time, execution time and Wasm memory",
      /Parse .+ · Execution .+ · Wasm memory \d+ MB/.test(metrics),
      metrics,
    );
    await page.click('#mode-seg [data-value="layout"]');
    await page.waitForFunction(
      () => /ok|err/.test(document.querySelector("#status").className),
      null,
      { timeout: 120000 },
    );
    await setCode(
      page,
      'page:\n    title = "Test"\n    box:\n        background = "blue"\n        color = "white"\n        paragraph: content = "Hello page" end\n    end\nend\n',
    );
    await page.click("#run");
    await page.waitForFunction(
      () => /ok|err/.test(document.querySelector("#status").className),
      null,
      { timeout: 120000 },
    );
    const doc = await page.$eval("#preview", (f) => f.srcdoc || "");
    check(
      "Layout mode builds a page with colour names",
      doc.indexOf("Hello page") >= 0 && /#0000ff/i.test(doc),
      doc.slice(0, 300),
    );
    await shot("layout");

    const settled = () =>
      page.waitForFunction(
        () => /ok|err/.test(document.querySelector("#status").className),
        null,
        { timeout: 120000 },
      );
    const previewShot = async () => {
      const shown = await page
        .frameLocator("#preview")
        .locator("text=Hello page")
        .waitFor({ timeout: 10000 })
        .then(
          () => true,
          () => false,
        );
      await page.waitForTimeout(300);
      return { shown, png: await page.locator("#preview").screenshot() };
    };
    const first = await previewShot();
    for (const tab of ["html", "css"]) {
      await page.click('#view-seg [data-value="' + tab + '"]');
      await settled();
      await page.click('#view-seg [data-value="run"]');
      await settled();
      const again = await previewShot();
      check(
        "the preview shows the page again after the " +
          tab.toUpperCase() +
          " tab",
        first.shown && again.shown,
      );
      check(
        "the preview paints the same after the " + tab.toUpperCase() + " tab",
        Buffer.compare(first.png, again.png) === 0,
      );
    }
    await shot("layout-again");

    const pages = {
      en: 'page:\n    title = "Tabs"\n    style: media = "screen" content = "p { margin: 0 }" end\n    style: content = ".x { color: red }" end\n    script: content = "window.tabs = 1" end\n    paragraph: content = "Hello tabs" end\nend\n',
      fa: 'صفحه:\n    عنوان = "زبانه"\n    پاراگراف: محتوا = "سلام دنیا" پایان\nپایان\n',
    };
    for (const [lang, src] of Object.entries(pages)) {
      await page.click('#lang-seg [data-value="' + lang + '"]');
      await setCode(page, src);
      await page.click("#run");
      await settled();
      for (const tab of ["html", "css", "js", "run"]) {
        const got = await page.evaluate(async (t) => {
          document.querySelector('#view-seg [data-value="' + t + '"]').click();
          await new Promise((done) => setTimeout(done, 0));
          return {
            status: document.querySelector("#status").className,
            text: document.querySelector("#output").textContent,
          };
        }, tab);
        check(
          "the " + lang + " " + tab + " tab is ready after one run",
          /ok/.test(got.status),
          got.status,
        );
        if (tab === "run") continue;
        const want = await page.evaluate(
          ([s, l, t]) =>
            window.Module.cwrap("salam_web_emit", "string", [
              "string",
              "string",
              "string",
            ])(s, l, t),
          [src, lang, tab],
        );
        check(
          "the " + lang + " " + tab + " tab matches the compiler",
          got.text === want,
          got.text.length + " vs " + want.length + ": " + got.text,
        );
      }
    }
    await page.click('#lang-seg [data-value="en"]');
    await setCode(page, pages.en);
    await page.click("#run");
    await settled();
    await page.click('#view-seg [data-value="run"]');

    check(
      "programs are compiled in a worker",
      page.workers().length === 1,
      page.workers().length,
    );
    await page.click('#mode-seg [data-value="app"]');
    await settled();
    await page.click("#autorun");
    const printed = (text) =>
      page
        .waitForFunction(
          (t) => document.querySelector("#output").textContent.includes(t),
          text,
          { timeout: 30000 },
        )
        .then(
          () => true,
          () => false,
        );
    for (const word of ["first", "second", "third"]) {
      await setCode(page, 'func main:\n    println "' + word + '"\n end\n');
    }
    check(
      "typing ends on the output of the last edit",
      await printed("third"),
      await page.textContent("#output"),
    );
    await setCode(
      page,
      "func main:\n    mut n := 0\n    repeat 30000000 in i:\n        n = (n + i) % 1000003\n    end\n    println n\nend\n",
    );
    await page.waitForFunction(
      () => /busy/.test(document.querySelector("#status").className),
      null,
      { timeout: 30000 },
    );
    const started = Date.now();
    await page.evaluate(() => document.querySelector("#code").focus());
    check(
      "the page answers while a program is running",
      Date.now() - started < 1000,
      Date.now() - started,
    );
    await setCode(page, 'func main:\n    println "after the loop"\nend\n');
    check(
      "an edit made during a run is compiled afterwards",
      await printed("after the loop"),
      await page.textContent("#output"),
    );
    await page.click("#autorun");
    await page.click('#mode-seg [data-value="layout"]');
    await page.click('#view-seg [data-value="run"]');

    const g = await page.$eval("#gutter", (e) => {
      const r = e.getBoundingClientRect();
      return { x: r.x + r.width / 2, y: r.y + r.height / 2 };
    });
    const pv = await page.$eval("#preview", (e) => {
      const r = e.getBoundingClientRect();
      return { x: r.x + r.width / 2, y: r.y + r.height / 2 };
    });
    const cols = () =>
      page.$eval("html", (e) => e.style.getPropertyValue("--pane-a"));
    const dragClasses = () =>
      page.evaluate(
        () =>
          document.querySelector("#gutter").classList.contains("dragging") ||
          document.body.classList.contains("resizing"),
      );
    const before = await cols();
    await page.mouse.move(g.x, g.y);
    await page.mouse.down();
    await page.mouse.move(g.x - 80, g.y, { steps: 4 });
    const during = await cols();
    await page.mouse.move(pv.x, pv.y, { steps: 4 });
    await page.mouse.up();
    check(
      "the drag classes clear on a release over the preview",
      !(await dragClasses()),
    );
    const released = await cols();
    await page.mouse.move(box.x + 100, box.y + 100, { steps: 4 });
    const later = await cols();
    check(
      "the gutter resizes while dragged",
      during !== "" && during !== before,
      before + " then " + during,
    );
    check(
      "the gutter stops on a release over the preview",
      later === released,
      released + " then " + later,
    );
    const unfilled = () =>
      page.evaluate(() => {
        const box = (s) => document.querySelector(s).getBoundingClientRect();
        const split = box("#main-split");
        const a = box(".editor-pane");
        const b = box(".result-pane");
        const near = (x, y) => Math.abs(x - y) <= 1;
        const stacked = near(a.left, b.left);
        const filled = stacked
          ? near(a.top, split.top) && near(b.bottom, split.bottom)
          : near(a.height, split.height) && near(b.height, split.height);
        const d = document.documentElement;
        const ok =
          filled &&
          near(split.bottom, innerHeight) &&
          d.scrollWidth <= innerWidth &&
          d.scrollHeight <= innerHeight;
        return ok
          ? ""
          : JSON.stringify({ split, a, b, w: innerWidth, h: innerHeight });
      });
    for (const [width, height] of [
      [775, 392],
      [500, 300],
      [390, 844],
      [1920, 1080],
    ]) {
      await page.setViewportSize({ width, height });
      await page.waitForTimeout(200);
      const bad = await unfilled();
      check(
        "a dragged split still fills " + width + "x" + height,
        bad === "",
        bad,
      );
    }
    await page.setViewportSize({ width: 1280, height: 800 });
    await page.dblclick("#gutter");
    check(
      "a double click resets the split",
      (await cols()) === "",
      await cols(),
    );
  }

  if (wantWasm) {
    await page.setViewportSize({ width: 1280, height: 800 });
    await page.click('#mode-seg [data-value="app"]');
    await page.click('#view-seg [data-value="run"]');
    await setCode(page, "func main:\n    x := 1\n    println y\nend\n");
    await page.click("#run");
    await page
      .waitForFunction(
        () => /error/.test(document.querySelector("#status").textContent),
        null,
        { timeout: 30000 },
      )
      .catch(() => {});
    const bar = () =>
      page.evaluate(() => {
        const b = document.querySelector("#errbar");
        const c = document.querySelector("#code");
        const rows = document.querySelectorAll(".ln-row");
        return {
          hidden: b.hidden,
          text: b.textContent,
          row3: rows[2] ? rows[2].className : "",
          row2: rows[1] ? rows[1].className : "",
          sel: c.value.slice(c.selectionStart, c.selectionEnd),
          status: document.querySelector("#status").textContent,
        };
      });
    let b = await bar();
    check(
      "an error shows the error bar",
      b.hidden === false,
      JSON.stringify(b),
    );
    check(
      "the error bar names the line and column",
      b.text.indexOf("Line 3, column 13") === 0,
      b.text,
    );
    check(
      "the error bar carries the compiler's fix text",
      b.text.indexOf("Fix: Change to 'x'") > 0,
      b.text,
    );
    check(
      "the error line is marked in the gutter",
      /err/.test(b.row3) && !/err/.test(b.row2),
      b.row3,
    );
    check(
      "the status line shows the run time",
      /error · \d+ ms$/.test(b.status),
      b.status,
    );
    await page.click("#errbar");
    b = await bar();
    check(
      "clicking the error bar selects the failing name",
      b.sel === "y",
      b.sel,
    );
    await page.click('#lang-seg [data-value="fa"]');
    await page.click("#run");
    await page
      .waitForFunction(
        () =>
          /ms$|میلی‌ثانیه$/.test(document.querySelector("#status").textContent),
        null,
        { timeout: 30000 },
      )
      .catch(() => {});
    await page.waitForTimeout(400);
    b = await bar();
    check(
      "the error bar is in Persian when the editor is",
      b.hidden === false && b.text.indexOf("خط ") === 0,
      b.text,
    );
    check(
      "the Persian status line shows the run time",
      /میلی‌ثانیه$/.test(b.status),
      b.status,
    );
    await page.click('#lang-seg [data-value="en"]');
    await setCode(page, 'func main:\n    println "ok"\nend\n');
    await page.click("#run");
    await page
      .waitForFunction(
        () => /done/.test(document.querySelector("#status").textContent),
        null,
        { timeout: 30000 },
      )
      .catch(() => {});
    b = await bar();
    check("a program that runs hides the error bar", b.hidden === true, b.text);
    check(
      "a program that runs clears the gutter mark",
      !/err/.test(b.row3),
      b.row3,
    );
    check(
      "a program that runs shows the run time",
      /done · \d+ ms$/.test(b.status),
      b.status,
    );
  }

  for (const lang of ["en", "fa"]) {
    const prefs = await browser.newPage({
      viewport: { width: 1280, height: 800 },
    });
    await prefs.addInitScript((l) => {
      try {
        localStorage.setItem("salam_lang", l);
        localStorage.setItem("salam_runs", "100,400,200");
        localStorage.setItem("salam_autorun", "0");
      } catch (error) {}
    }, lang);
    await prefs.goto(url, { waitUntil: "load" });
    if (wantWasm)
      await prefs.waitForSelector("#run:not([disabled])", { timeout: 120000 });
    await prefs.waitForSelector("#settings-btn[aria-expanded]");
    const tools = await prefs.$$eval(
      "#theme, #autorun, #settings-btn",
      (list) =>
        list.map((e) => ({
          id: e.id,
          width: Math.round(e.getBoundingClientRect().width),
          label: e.querySelector(".tool-lbl").getBoundingClientRect().width,
          title: e.title,
          name: e.getAttribute("aria-label") || e.textContent.trim(),
        })),
    );
    check(
      lang + ": the toolbar buttons are icons with a name and a tooltip",
      tools.length === 3 &&
        tools.every((t) => t.width <= 40 && t.label <= 1 && t.title && t.name),
      JSON.stringify(tools),
    );
    const offTitle = await prefs.getAttribute("#autorun", "title");
    await prefs.click("#autorun");
    const onTitle = await prefs.getAttribute("#autorun", "title");
    await prefs.click("#autorun");
    check(
      lang + ": the auto-run tooltip tells if it is on",
      offTitle !== onTitle &&
        offTitle === (await prefs.getAttribute("#autorun", "title")),
      offTitle + " / " + onTitle,
    );
    await prefs.setViewportSize({ width: 700, height: 800 });
    check(
      lang + ": the menu on small screens keeps the labels",
      await prefs.$$eval(".controls .tool-lbl", (list) =>
        list.every((e) => e.getBoundingClientRect().width > 20),
      ),
      "",
    );
    await prefs.setViewportSize({ width: 1280, height: 800 });
    check(
      lang + ": recent runs are hidden by default",
      await prefs.isHidden("#runsbox"),
      "",
    );
    await prefs.click("#settings-btn");
    await prefs.click("#show-runs");
    check(
      lang + ": the setting shows recent runs",
      await prefs.isVisible("#runsbox"),
      "",
    );
    await prefs.click("#show-runs");
    check(
      lang + ": the setting hides recent runs again",
      await prefs.isHidden("#runsbox"),
      "",
    );
    await prefs.keyboard.press("Escape");
    check(
      lang + ": Escape closes the settings",
      await prefs.isHidden("#settings-panel"),
      "",
    );
    if (wantWasm) {
      const wrong =
        lang === "fa"
          ? "تابع اصلی:\n    چاپ_خط(الف)\n    چاپ_خط(ب)\nپایان\n"
          : "func main:\n    println aa\n    println bb\nend\n";
      const places = () =>
        prefs.$eval("#output", (e) => e.textContent.split(" --> ").length - 1);
      await setCode(prefs, wrong);
      await prefs.click("#run");
      await prefs
        .waitForFunction(
          () => document.querySelector("#output").textContent.includes(" --> "),
          null,
          { timeout: 30000 },
        )
        .catch(() => {});
      const only = await prefs.textContent("#output");
      const barText = await prefs.textContent("#errbar");
      check(
        lang + ": the error bar says what is wrong",
        !barText.includes("-->") &&
          barText.includes(lang === "fa" ? "'الف'" : "'aa'"),
        barText,
      );
      await prefs.click("#errbar");
      const marked = await prefs.$eval("#code", (c) =>
        c.value.slice(c.selectionStart, c.selectionEnd),
      );
      check(
        lang + ": the error bar selects the word with the error",
        marked === (lang === "fa" ? "الف" : "aa"),
        marked,
      );
      check(
        lang + ": only the first error is shown",
        (await places()) === 1,
        only,
      );
      check(
        lang + ": the first error says that more follow",
        /\d/.test(only.trim().split("\n").pop()),
        only,
      );
      await prefs.click("#settings-btn");
      await prefs.click("#all-errors");
      check(
        lang + ": the setting shows all errors",
        (await places()) > 1,
        await prefs.textContent("#output"),
      );
      await prefs.click("#all-errors");
      check(
        lang + ": the setting hides the later errors again",
        (await places()) === 1,
        await prefs.textContent("#output"),
      );
      await prefs.keyboard.press("Escape");
    }
    await prefs.close();

    const chart = await browser.newPage({
      viewport: { width: 1280, height: 800 },
    });
    await chart.addInitScript((l) => {
      try {
        localStorage.setItem("salam_lang", l);
        localStorage.setItem("salam_runs", "100,400x,200");
        localStorage.setItem("salam_show_runs", "1");
        localStorage.setItem("salam_autorun", "0");
      } catch (error) {}
    }, lang);
    await chart.goto(url, { waitUntil: "load" });
    if (wantWasm)
      await chart.waitForSelector("#run:not([disabled])", { timeout: 120000 });
    await chart.waitForSelector("#runs-bars .rbar");
    const bars = await chart.$$eval("#runs-bars .rbar", (list) =>
      list.map((e) => e.getBoundingClientRect().toJSON()),
    );
    const first = bars.slice(0, 3);
    check(
      lang + ": the run time bars share a baseline",
      first.every((b) => Math.abs(b.bottom - first[0].bottom) < 1),
      JSON.stringify(first),
    );
    check(
      lang + ": the run time bars follow the reading direction",
      lang === "fa"
        ? first[0].x > first[1].x && first[1].x > first[2].x
        : first[0].x < first[1].x && first[1].x < first[2].x,
      JSON.stringify(first.map((b) => b.x)),
    );
    check(
      lang + ": a longer run draws a taller bar",
      first[1].height > first[2].height && first[2].height > first[0].height,
      JSON.stringify(first.map((b) => b.height)),
    );
    const sides = await chart.$$eval("#runs-readout, .rstat", (list) =>
      list.map(
        (e) =>
          e.querySelector(".rk").getBoundingClientRect().x -
          e.querySelector("bdi").getBoundingClientRect().x,
      ),
    );
    check(
      lang + ": each label comes before its value",
      sides.length === 4 && sides.every((d) => (lang === "fa" ? d > 0 : d < 0)),
      JSON.stringify(sides),
    );
    await chart.hover('#runs-bars .rcol[data-i="1"]');
    const readout = await chart.textContent("#runs-readout");
    check(
      lang + ": pointing at a bar shows its time",
      readout.includes("400"),
      readout,
    );
    await chart.focus('#runs-bars .rcol[data-i="1"]');
    await chart.keyboard.press(lang === "fa" ? "ArrowRight" : "ArrowLeft");
    const older = await chart.textContent("#runs-readout");
    check(
      lang + ": the arrow keys walk through the runs",
      older.includes("100"),
      older,
    );
    await chart.close();
  }

  for (const [stored, asked, mode] of [
    ["en", "fa", "layout"],
    ["fa", "en", "code"],
    ["en", "en", "app"],
  ]) {
    const context = await browser.newContext();
    const linked = await context.newPage();
    await linked.goto(url, { waitUntil: "load" });
    await linked.evaluate((l) => localStorage.setItem("salam_lang", l), stored);
    await linked.goto(url + "?lang=" + asked + "&mode=" + mode, {
      waitUntil: "load",
    });
    await linked.waitForSelector("#settings-btn[aria-expanded]", {
      state: "attached",
    });
    const state = () =>
      linked.evaluate(() => ({
        lang: document.documentElement.lang,
        mode: localStorage.getItem("salam_mode"),
        query: location.search,
        hash: location.hash,
      }));
    let got = await state();
    check(
      "a link with ?lang=" + asked + "&mode=" + mode + " opens that way",
      got.lang === asked &&
        got.mode === (mode === "layout" ? "layout" : "app") &&
        got.query.endsWith("mode=" + (mode === "layout" ? "layout" : "code")) &&
        got.hash === "",
      JSON.stringify(got),
    );
    const other = mode === "layout" ? "app" : "layout";
    await linked.click('#lang-seg .seg-btn[data-value="' + stored + '"]');
    await linked.click('#mode-seg .seg-btn[data-value="' + other + '"]');
    got = await state();
    check(
      "switching the language and mode updates the address",
      got.query ===
        "?lang=" + stored + "&mode=" + (other === "layout" ? "layout" : "code"),
      JSON.stringify(got),
    );
    await context.close();
  }

  {
    const context = await browser.newContext({
      viewport: { width: 1280, height: 800 },
    });
    const fa = await context.newPage();
    await fa.goto(url + "?lang=fa&mode=code", { waitUntil: "load" });
    await fa.waitForFunction(() =>
      /\S/.test(document.querySelector("#output").textContent),
    );
    await fa.fill("#code", "تابع اصلی:\n    سرچاپ نام\nپایان\n");
    await fa.waitForSelector("#output.error");
    const seen = await fa.evaluate(() => {
      const style = (query) => getComputedStyle(document.querySelector(query));
      const left = (node, from, to) => {
        const range = document.createRange();
        range.setStart(node, from);
        range.setEnd(node, to);
        return range.getBoundingClientRect();
      };
      const walk = document.createTreeWalker(
        document.querySelector("#output"),
        NodeFilter.SHOW_TEXT,
      );
      const first = left(walk.nextNode(), 0, 4);
      const pane = document.querySelector("#output").getBoundingClientRect();
      return {
        font: style("body").fontFamily,
        color: style("#controls").color === style("body").color,
        code: style("#code").unicodeBidi,
        line: style("#hl .cl").unicodeBidi,
        gap: pane.right - first.right,
      };
    });
    check(
      "the page keeps its font and text colour",
      seen.font.includes("Vazirmatn") && seen.color,
      JSON.stringify(seen),
    );
    check(
      "a Persian line keeps its indent and its colon in place",
      seen.code === "isolate" && seen.line === "isolate",
      JSON.stringify(seen),
    );
    check(
      "a Persian error starts at the right edge",
      seen.gap < 40,
      JSON.stringify(seen),
    );
    await context.close();
  }

  await page.setViewportSize({ width: 390, height: 844 });
  await page.waitForTimeout(200);
  await setCode(
    page,
    "func main:\n    println 1\n    println 2\n    println 3\nend\n",
  );
  await clickLine(4, 150);
  check(
    "phone width: a click on line 4 puts the caret on line 4",
    (await caretLine()) === 4,
    await caretLine(),
  );
  await shot("phone");

  check("no script errors", errors.length === 0, errors.join(" | "));
  await browser.close();
  server.close();
  console.log(
    failures === 0 ? "editor in the browser ok" : failures + " check(s) failed",
  );
  process.exit(failures === 0 ? 0 : 1);
});
