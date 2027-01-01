(() => {
  const version = new URL(self.location.href).searchParams.get("v");
  const IDLE_MS = 50;
  const compile = {};
  let written = [];
  let live = false;
  let job = 0;
  let asked = 0;
  let idle = 0;
  const tag = `${Date.now()}-${Math.random().toString(36).slice(2)}`;

  self.salamReadLine = () => {
    if (!live) return "";
    const key = `${live}-${tag}-${job}-${++asked}`;
    const out = Module.UTF8ToString(Module._salam_web_shown());
    self.postMessage({ type: "input", id: job, key, out });
    for (;;) {
      const request = new XMLHttpRequest();
      try {
        request.open("GET", `__stdin__?key=${encodeURIComponent(key)}`, false);
        request.send();
      } catch (error) {
        break;
      }
      if (request.status === 200 && request.getResponseHeader("x-salam-stdin"))
        return "+" + request.responseText;
      if (request.status !== 204) break;
    }
    live = false;
    self.postMessage({ type: "input-lost", id: job });
    return "";
  };

  function sync(files) {
    const FS = Module.FS;
    for (const name of written) {
      try {
        FS.unlink("/" + name);
      } catch (error) {}
    }
    written = [];
    for (const name of Object.keys(files || {})) {
      FS.writeFile("/" + name, files[name]);
      written.push(name);
    }
  }

  self.Module = {
    onRuntimeInitialized: () => {
      setTimeout(() => {
        const args = ["string", "string"];
        compile.app = Module.cwrap("salam_web_run_app", "string", args);
        compile.layout = Module.cwrap("salam_web_build_layout", "string", args);
        compile.prepare = Module.cwrap("salam_web_prepare", "number", args);
        compile.stdin = Module.cwrap("salam_web_set_stdin", "string", args);
        self.postMessage({ type: "ready" });
      }, 0);
    },
    onAbort: () => self.postMessage({ type: "crash" }),
  };

  function build({ src, lang, mode, stdin, files, prime }) {
    if (mode === "app") {
      compile.stdin(stdin || "", "\n");
      sync(files);
    }
    return compile[mode === "app" && prime ? "prepare" : mode](src, lang);
  }

  function loadStd() {
    try {
      Module.salamLoadStd();
    } catch (error) {
      self.postMessage({ type: "crash", out: String(error) });
    }
  }

  self.addEventListener("message", (event) => {
    const { id, prime } = event.data;
    clearTimeout(idle);
    job = id;
    live = event.data.live;
    try {
      const out = build(event.data);
      if (!prime) {
        const failed = Module._salam_web_last_failed() === 1;
        const parse = Module._salam_web_parse_micros();
        const exec = Module._salam_web_exec_micros();
        const heap = Math.round((Module._sbrk(0) >>> 0) / 1024);
        self.postMessage({ type: "done", id, out, failed, parse, exec, heap });
      }
      idle = setTimeout(loadStd, prime ? 0 : IDLE_MS);
    } catch (error) {
      self.postMessage({ type: "crash", id, out: String(error) });
    }
  });

  importScripts(`salam-wa-${version}.js`);
})();
