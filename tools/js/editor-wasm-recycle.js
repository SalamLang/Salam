(() => {
  // Most of a build is loading the standard library. After a build the library
  // it needed is loaded once more, on its own, and the memory of the compiler
  // is copied. The next build of that kind starts from the copy.
  const LIMIT = 536870912;
  const COPY_LIMIT = 201326592;
  const KINDS = {
    salam_web_build_layout: "page",
    salam_web_run_app: "app",
    salam_web_prepare: "app",
  };
  const wrap = Module.cwrap;
  const copies = {};
  const refused = new Set();
  let fresh = null;
  let last = null;
  let stdin = null;

  function restore(copy) {
    const used = _sbrk(0) >>> 0;
    HEAPU8.set(copy);
    if (used > copy.length) HEAPU8.fill(0, copy.length, used);
    // This buffer was in the memory that is gone now.
    _emscripten_run_script_string.buffer = 0;
  }

  function recycle() {
    if (fresh === null) {
      fresh = HEAPU8.slice(0, _sbrk(0) >>> 0);
    } else if (_sbrk(0) >>> 0 > LIMIT) {
      restore(fresh);
    }
  }

  const text = (name, args) => wrap(name, "string", args);
  const wantsOf = text("salam_web_std_wants", []);
  const notesOf = text("salam_web_notes", []);
  const load = wrap("salam_web_std_load", "number", ["string", "string"]);
  const setStdin = text("salam_web_set_stdin", ["string", "string"]);

  Module.cwrap = (...spec) => {
    const call = wrap(...spec);
    if (spec[0] === "salam_web_last_failed") return call;
    const kind = KINDS[spec[0]];
    return (...args) => {
      recycle();
      if (spec[0] === "salam_web_set_stdin") stdin = args;
      if (!kind) return call(...args);
      if (copies[kind]) {
        restore(copies[kind]);
        if (kind === "app" && stdin) setStdin(...stdin);
      }
      last = null;
      const out = call(...args);
      last = kind;
      return out;
    };
  };

  // Loads what the last build had to load itself. It takes as long as that did,
  // so it is for a moment when nobody waits. It gives true when it did work.
  Module.salamLoadStd = () => {
    const kind = last;
    last = null;
    if (!kind) return false;
    const wants = wantsOf();
    const notes = notesOf();
    if (refused.has(wants) || !(wants || (notes && copies[kind]))) return false;
    for (const base of wants ? [copies[kind], fresh] : [copies[kind]]) {
      if (!base) continue;
      restore(base);
      if (load(wants, notes) !== 1) continue;
      const used = _sbrk(0) >>> 0;
      if (used > COPY_LIMIT) continue;
      copies[kind] = HEAPU8.slice(0, used);
      return true;
    }
    if (wants) refused.add(wants);
    restore(fresh);
    return true;
  };
})();
