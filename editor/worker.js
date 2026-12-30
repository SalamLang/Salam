(() => {
  const version = new URL(self.location.href).searchParams.get("v");
  const compile = {};
  let written = [];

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
        compile.stdin = Module.cwrap("salam_web_set_stdin", "string", args);
        self.postMessage({ type: "ready" });
      }, 0);
    },
    onAbort: () => self.postMessage({ type: "crash" }),
  };

  self.addEventListener("message", (event) => {
    const { id, src, lang, mode, stdin, files } = event.data;
    try {
      if (mode === "app") {
        compile.stdin(stdin || "", "\n");
        sync(files);
      }
      const out = compile[mode](src, lang);
      const failed = Module._salam_web_last_failed() === 1;
      const parse = Module._salam_web_parse_micros();
      const exec = Module._salam_web_exec_micros();
      const heap = Math.round((Module._sbrk(0) >>> 0) / 1024);
      self.postMessage({ type: "done", id, out, failed, parse, exec, heap });
    } catch (error) {
      self.postMessage({ type: "crash", id, out: String(error) });
    }
  });

  importScripts(`salam-wa-${version}.js`);
})();
