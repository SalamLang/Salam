const { chromium } = require("playwright-core");
const http = require("http");
const fs = require("fs");
const path = require("path");
const chrome = [
  process.env.CHROME,
  "/usr/bin/google-chrome",
  "/usr/bin/chromium",
  "/usr/bin/chromium-browser",
  "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
].find((f) => f && fs.existsSync(f));
const dir = process.argv[2];
if (!dir) {
  console.error(
    "usage: CHROME=/path/to/chrome node test-editor-files.js editor",
  );
  process.exit(2);
}
const types = {
  ".js": "text/javascript",
  ".html": "text/html",
  ".wasm": "application/wasm",
};
(async () => {
  const srv = http
    .createServer((q, r) => {
      const name =
        decodeURIComponent(q.url.split("?")[0]).replace(/^\/+/, "") ||
        "index.html";
      const file = path.join(path.resolve(dir), name);
      if (!file.startsWith(path.resolve(dir)) || !fs.existsSync(file)) {
        r.statusCode = 404;
        r.end("");
        return;
      }
      r.setHeader(
        "content-type",
        types[path.extname(file)] || "application/octet-stream",
      );
      r.end(fs.readFileSync(file));
    })
    .listen(0);
  const base = `http://127.0.0.1:${srv.address().port}/`;
  const b = await chromium.launch({
    executablePath: chrome,
    args: ["--no-sandbox"],
  });
  let fail = 0;
  const ok = (c, m) => {
    console.log(c ? "ok  " : "FAIL", m);
    if (!c) fail++;
  };
  const open = async (url) => {
    const p = await b.newPage();
    p.on("dialog", (d) => d.accept());
    await p.goto(url);
    await p.waitForSelector("#code");
    await p.waitForFunction(
      () => !document.getElementById("run").disabled,
      null,
      { timeout: 60000 },
    );
    await p.waitForTimeout(800);
    return p;
  };
  const out = (p) =>
    p.evaluate(() => document.getElementById("output").innerText);
  const settle = async (p, want, ms = 15000) => {
    const t0 = Date.now();
    while (Date.now() - t0 < ms) {
      const o = await out(p);
      if (want(o)) return o;
      await p.waitForTimeout(150);
    }
    return await out(p);
  };
  const setCode = async (p, text) => {
    await p.evaluate((t) => {
      const c = document.getElementById("code");
      c.value = t;
      c.dispatchEvent(new Event("input", { bubbles: true }));
    }, text);
  };
  const mainSrc =
    'include util "util.salam"\n\nfunc main:\n    println util.Twice(21)\n    ret 0\nend\n';
  const utilSrc = "pub func Twice(n: int): int: ret n * 2 end\n";

  const p = await open(base + "index.html");
  await p.evaluate(() => localStorage.clear());
  await p.reload();
  await p.waitForSelector("#code");
  await p.waitForFunction(
    () => !document.getElementById("run").disabled,
    null,
    { timeout: 60000 },
  );
  await setCode(p, mainSrc);
  await p.waitForTimeout(500);
  let o = await settle(p, (t) => /not found/.test(t));
  ok(
    /included file not found/.test(o),
    "include without the file fails: " + o.split("\n")[0],
  );

  await p.click("#tab-add");
  await p.fill("#newfile", "util");
  await p.press("#newfile", "Enter");
  await p.waitForTimeout(300);
  ok(
    (
      await p.$$eval("#tabs .tab", (e) => e.map((x) => x.textContent))
    ).join() === "main.salam,util.salam",
    "tab added",
  );
  await setCode(p, utilSrc);
  await p.waitForTimeout(300);
  await p.click("#tabs .tab[data-tab='-1']");
  await p.waitForTimeout(300);
  ok((await p.inputValue("#code")) === mainSrc, "switching back shows main");
  o = await settle(p, (t) => t.trim() === "42");
  ok(
    o.trim() === "42",
    "program using the second file runs: " + o.slice(0, 80),
  );

  await p.click("#tabs .tab[data-tab='0']");
  await setCode(p, "pub func Twice(n: int): int: ret n * 3 end\n");
  o = await settle(p, (t) => t.trim() === "63");
  ok(o.trim() === "63", "editing the second file reruns: " + o.slice(0, 80));

  await p.click("#tabs .tab[data-tab='0']");
  await setCode(p, "pub func Twice(n: int): int: ret n * undefined_name end\n");
  o = await settle(p, (t) => /util\.salam/.test(t));
  ok(/util\.salam/.test(o), "error names the second file");
  ok(
    /util\.salam/.test(await p.textContent("#errbar")),
    "error bar names the file",
  );
  await p.click("#tabs .tab[data-tab='-1']");
  await p.waitForTimeout(200);
  await p.click("#errbar");
  await p.waitForTimeout(300);
  ok(
    (await p.inputValue("#code")).startsWith("pub func Twice"),
    "clicking the error opens the file",
  );

  await p.reload();
  await p.waitForSelector("#code");
  await p.waitForTimeout(800);
  ok(
    (await p.$$eval("#tabs .tab", (e) => e.length)) === 2,
    "files survive a reload",
  );

  await p.click("#tabs .tab[data-tab='0']");
  await setCode(p, utilSrc);
  await p.waitForTimeout(300);
  await p.click("#share-code");
  await p.waitForTimeout(300);
  const link = await p.evaluate(() => location.href);
  ok(link.includes("#w="), "share link carries the workspace");
  const q = await open(link);
  ok(
    (
      await q.$$eval("#tabs .tab", (e) => e.map((x) => x.textContent))
    ).join() === "main.salam,util.salam",
    "link restores both files",
  );
  o = await settle(q, (t) => t.trim() === "42");
  ok(o.trim() === "42", "shared workspace runs");

  await p.click("#tabs .tab-ren");
  ok(
    (await p.inputValue("#newfile")) === "util.salam",
    "rename starts with the old name",
  );
  await p.fill("#newfile", "main");
  await p.press("#newfile", "Enter");
  ok(
    (
      await p.$$eval("#tabs .tab", (e) => e.map((x) => x.textContent))
    ).join() === "main.salam,util.salam",
    "rename to a taken name refused",
  );
  await p.fill("#newfile", "maths");
  await p.press("#newfile", "Enter");
  await p.waitForTimeout(300);
  ok(
    (
      await p.$$eval("#tabs .tab", (e) => e.map((x) => x.textContent))
    ).join() === "main.salam,maths.salam",
    "file renamed",
  );
  o = await settle(p, (t) => /not found/.test(t));
  ok(/included file not found/.test(o), "old name is gone from the compiler");
  await p.click("#tabs .tab[data-tab='-1']");
  await setCode(p, mainSrc.replace('"util.salam"', '"maths.salam"'));
  o = await settle(p, (t) => t.trim() === "42");
  ok(o.trim() === "42", "program includes the renamed file: " + o.slice(0, 80));
  await p.reload();
  await p.waitForSelector("#code");
  await p.waitForTimeout(800);
  ok(
    (
      await p.$$eval("#tabs .tab", (e) => e.map((x) => x.textContent))
    ).join() === "main.salam,maths.salam",
    "new name survives a reload",
  );

  await p.click("#tabs .tab-x");
  await p.waitForTimeout(300);
  ok((await p.$$eval("#tabs .tab", (e) => e.length)) === 1, "file deleted");
  o = await settle(p, (t) => /util|unknown|not found|error/i.test(t));
  ok(
    !/^42$/.test(o.trim()),
    "deleted file is gone from the compiler: " + o.split("\n")[0],
  );

  await p.click("#tab-add");
  await p.fill("#newfile", "../evil");
  await p.press("#newfile", "Enter");
  ok((await p.$$eval("#tabs .tab", (e) => e.length)) === 1, "bad name refused");
  ok(
    /a-z/.test(await p.textContent("#tabmsg")),
    "bad name explains the allowed characters",
  );
  await p.press("#newfile", "Escape");
  ok((await p.$("#newfile")) === null, "Escape closes the name box");
  ok((await p.textContent("#tabmsg")) === "", "Escape clears the message");
  const active = () => p.evaluate(() => document.activeElement.id);
  ok((await active()) === "tab-add", "Escape returns to the + button");

  const names = () =>
    p.$$eval("#tabs .tab", (e) => e.map((x) => x.textContent).join());
  await p.focus("#tab-add");
  await p.keyboard.press("Enter");
  ok(
    (await p.inputValue("#newfile")) === "file.salam",
    "+ suggests a free name",
  );
  ok(
    (await p.$eval("#newfile", (e) =>
      e.value.slice(e.selectionStart, e.selectionEnd),
    )) === "file",
    "the base name is selected",
  );
  await p.click("#code");
  ok(
    (await names()) === "main.salam",
    "leaving an untouched name adds nothing",
  );

  await p.click("#tab-add");
  await p.keyboard.type("one");
  await p.keyboard.press("Enter");
  ok((await names()) === "main.salam,one.salam", "typing replaces the base");
  ok((await active()) === "code", "Enter moves to the code");
  const oneLine = await p.$eval("#tabs .tab-wrap", (w) => {
    const mid = (e) => {
      const r = e.getBoundingClientRect();
      return r.top + r.height / 2;
    };
    return Math.abs(
      mid(w.querySelector(".tab")) - mid(w.querySelector(".tab-x")),
    );
  });
  ok(oneLine < 3, "the close button sits on the tab's line");
  await p.keyboard.type("first");
  const mainBefore = await p.evaluate(async () => {
    document.querySelector("#tabs .tab[data-tab='-1']").click();
    await new Promise((done) => setTimeout(done, 0));
    return document.getElementById("code").value;
  });
  await p.click("#tabs .tab[data-tab='0']");
  await p.click("#tab-add");
  await p.keyboard.type("two");
  await p.click("#tabs .tab[data-tab='-1']");
  ok(
    (await names()) === "main.salam,one.salam,two.salam",
    "leaving a typed name keeps it",
  );
  ok(
    (await p.getAttribute("#tabs .tab[data-tab='-1']", "aria-current")) ===
      "true",
    "the clicked tab opens",
  );
  ok(
    (await p.inputValue("#code")) === mainBefore,
    "adding a file from another file keeps main.salam",
  );

  await p.click("#tab-add");
  await p.keyboard.type("one");
  ok(
    /already exists/.test(await p.textContent("#tabmsg")),
    "a taken name is reported while typing",
  );
  await p.click("#tabs .tab[data-tab='0']");
  ok(
    (await names()) === "main.salam,one.salam,two.salam",
    "leaving a taken name drops it",
  );
  ok((await p.inputValue("#code")) === "first", "file text is kept");

  await p.click("#tab-add");
  await p.keyboard.type("held");
  await p.$eval("#newfile", (e) => e.dispatchEvent(new FocusEvent("blur")));
  ok(
    (await p.inputValue("#newfile")) === "held.salam" &&
      (await names()) === "main.salam,one.salam,two.salam",
    "a blur while the box still has focus keeps it open",
  );
  await p.fill("#newfile", "نام_بسیار_بلند_برای_یک_فایل_که_جا_نمی_شود");
  ok(
    /a-z/.test(await p.textContent("#tabmsg")),
    "a long name in other letters is told about the letters",
  );
  await p.press("#newfile", "Escape");

  const long = "a_really_long_file_name_for_tests";
  await p.click("#tab-add");
  await p.fill("#newfile", long);
  await p.press("#newfile", "Enter");
  const box = await p.$eval("#tabs .tab-wrap.on", (w) => {
    const r = w.getBoundingClientRect();
    const x = w.querySelector(".tab-x").getBoundingClientRect();
    const t = w.querySelector(".tab");
    return {
      height: r.height,
      inside: x.left >= r.left && x.right <= r.right,
      cut: t.scrollWidth > t.clientWidth,
      display: getComputedStyle(t).display,
    };
  });
  ok(
    box.height < 46 && box.inside && box.cut && box.display === "block",
    "a long name is cut short on one line: " + JSON.stringify(box),
  );
  await p.click("#tabs .tab-wrap.on .tab-ren");
  ok(
    (await p.$eval("#newfile", (e) => e.getBoundingClientRect().width)) > 200,
    "renaming a long name has room",
  );
  await p.press("#newfile", "Escape");
  for (const n of ["three", "four", "five", "six"]) {
    await p.click("#tab-add");
    await p.fill("#newfile", n);
    await p.press("#newfile", "Enter");
  }
  ok(
    (await p.isDisabled("#tab-add")) &&
      (await p.getAttribute("#tab-add", "title")) === "At most 8 files",
    "+ is off at eight files",
  );
  await p.setViewportSize({ width: 420, height: 700 });
  await p.click("#tabs .tab[data-tab='-1']");
  await p.click("#tabs .tab[data-tab='6']");
  await p.waitForTimeout(200);
  ok(
    await p.$eval(
      "#tabs .tab-wrap.on .tab-x",
      (x) =>
        x.getBoundingClientRect().right <=
        document.getElementById("tab-add").getBoundingClientRect().left + 1,
    ),
    "the last tab's buttons are not under +",
  );
  const clickPartTab = async (key, hidden) => {
    await p.evaluate(() => {
      document.getElementById("tab--1").scrollIntoView();
      document.getElementById("tab--1").click();
    });
    await p.waitForTimeout(150);
    const at = await p.evaluate(
      ([key, hidden]) => {
        const tabs = document.getElementById("tabs");
        const name = document.getElementById("tab-" + key);
        const add = document.getElementById("tab-add");
        const rtl = getComputedStyle(tabs).direction === "rtl";
        const a = add.getBoundingClientRect();
        const n = name.getBoundingClientRect();
        tabs.scrollLeft += rtl
          ? n.left + hidden - a.right
          : n.right - hidden - a.left;
        const b = name.getBoundingClientRect();
        return {
          x: rtl ? b.right - 6 : b.left + 6,
          y: (b.top + b.bottom) / 2,
        };
      },
      [key, hidden],
    );
    await p.waitForTimeout(100);
    await p.mouse.click(at.x, at.y);
    await p.waitForTimeout(300);
    return p.evaluate((key) => {
      const x = document.querySelector("#tabs .tab-wrap.on .tab-x");
      if (!x || x.dataset.del !== String(key)) return "not chosen";
      const b = x.getBoundingClientRect();
      const top = document.elementFromPoint(
        (b.left + b.right) / 2,
        (b.top + b.bottom) / 2,
      );
      return x.contains(top) ? "" : "covered by " + (top && top.id);
    }, key);
  };
  for (const lang of ["en", "fa"]) {
    if (lang === "fa") {
      await p.goto(base + "index.html?lang=fa");
      await p.waitForSelector("#tab-6");
    }
    const bad = [];
    for (const key of [3, 6]) {
      for (const hidden of [0, 20, -20, -40]) {
        const why = await clickPartTab(key, hidden);
        if (why) bad.push(`tab ${key}, ${hidden} px hidden: ${why}`);
      }
    }
    ok(
      bad.length === 0,
      `${lang}: a click on a tab at the edge shows its buttons ${bad.join("; ")}`,
    );
  }
  await p.goto(base + "index.html?lang=en");
  await p.waitForFunction(
    () => !document.getElementById("run").disabled,
    null,
    { timeout: 60000 },
  );
  await p.waitForTimeout(800);
  await p.setViewportSize({ width: 1280, height: 720 });

  await p.click("#share-code");
  await p.waitForTimeout(300);
  await p.click("#tabs .tab[data-tab='1']");
  await p.click("#tabs .tab-ren[data-ren='1']");
  await p.fill("#newfile", "renamed");
  await p.press("#newfile", "Enter");
  ok(
    !(await p.evaluate(() => location.href)).includes("#w="),
    "a rename drops the old share link",
  );

  p.removeAllListeners("dialog");
  p.once("dialog", (d) => d.dismiss());
  const kept = await names();
  await p.click("#tabs .tab[data-tab='0']");
  await p.click("#tabs .tab-x[data-del='0']");
  ok((await names()) === kept, "a refused confirmation keeps the file");

  await b.close();
  srv.close();
  process.exit(fail ? 1 : 0);
})();
