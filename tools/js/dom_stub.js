const allElements = [];

function normClass(el) {
  const c = el.attributes.get("class");
  return c ? c.split(/\s+/).filter(Boolean) : [];
}

function syncClassAttr(el, list) {
  if (list.length) el.attributes.set("class", list.join(" "));
  else el.attributes.delete("class");
}

class ClassList {
  constructor(el) {
    this.el = el;
  }
  add(name) {
    const l = normClass(this.el);
    if (!l.includes(name)) l.push(name);
    syncClassAttr(this.el, l);
  }
  remove(name) {
    syncClassAttr(
      this.el,
      normClass(this.el).filter((c) => c !== name),
    );
  }
  toggle(name) {
    const l = normClass(this.el);
    const i = l.indexOf(name);
    if (i >= 0) l.splice(i, 1);
    else l.push(name);
    syncClassAttr(this.el, l);
  }
  contains(name) {
    return normClass(this.el).includes(name);
  }
}

class StyleBag {
  constructor() {
    this.props = new Map();
  }
  setProperty(name, value) {
    this.props.set(name, String(value));
  }
  getPropertyValue(name) {
    return this.props.get(name) || "";
  }
}

const CONTEXT_METHODS = [
  "fillRect",
  "strokeRect",
  "clearRect",
  "roundRect",
  "rect",
  "beginPath",
  "closePath",
  "moveTo",
  "lineTo",
  "arc",
  "fill",
  "stroke",
  "fillText",
  "save",
  "restore",
  "translate",
  "rotate",
  "scale",
  "drawImage",
];

class Context2D {
  constructor(el) {
    this.canvas = {
      width: Number(el.getAttribute("width") || 300),
      height: Number(el.getAttribute("height") || 150),
    };
    this.calls = {};
    this.fillStyle = "#000000";
    this.strokeStyle = "#000000";
    this.lineWidth = 1;
    this.font = "10px sans-serif";
    this.textAlign = "start";
    this.globalAlpha = 1;
    for (const name of CONTEXT_METHODS) {
      this[name] = () => {
        this.calls[name] = (this.calls[name] || 0) + 1;
      };
    }
  }
}

class Element {
  constructor(tag) {
    this.tagName = String(tag || "").toUpperCase();
    this.attributes = new Map();
    this.classList = new ClassList(this);
    this.style = new StyleBag();
    this.children = [];
    this.parentNode = null;
    this._text = "";
    this._html = "";
    this.value = "";
    this.listeners = new Map();
    allElements.push(this);
  }
  get textContent() {
    return this._text;
  }
  set textContent(v) {
    this._text = String(v);
  }
  get innerHTML() {
    return this._html;
  }
  set innerHTML(v) {
    this._html = String(v);
  }
  setAttribute(name, value) {
    this.attributes.set(name, String(value));
  }
  getAttribute(name) {
    return this.attributes.has(name) ? this.attributes.get(name) : null;
  }
  appendChild(child) {
    child.parentNode = this;
    this.children.push(child);
    return child;
  }
  remove() {
    if (this.parentNode) {
      const i = this.parentNode.children.indexOf(this);
      if (i >= 0) this.parentNode.children.splice(i, 1);
      this.parentNode = null;
    }
  }
  addEventListener(type, handler) {
    if (!this.listeners.has(type)) this.listeners.set(type, []);
    this.listeners.get(type).push(handler);
  }
  removeEventListener(type, handler) {
    const l = this.listeners.get(type);
    if (!l) return;
    const i = l.indexOf(handler);
    if (i >= 0) l.splice(i, 1);
  }
  select() {}
  dispatchEvent(ev) {
    const l = this.listeners.get(ev.type);
    if (l) for (const h of l.slice()) h(ev);
  }
  getContext(_kind) {
    if (!this._ctx) this._ctx = new Context2D(this);
    return this._ctx;
  }
  _walk(cb) {
    cb(this);
    for (const c of this.children) c._walk(cb);
  }
}

function matches(el, sel) {
  sel = sel.trim();
  const m = /^([a-zA-Z][a-zA-Z0-9]*)?(?:#([\w-]+))?(?:\.([\w-]+))?$/.exec(sel);
  if (!m) return false;
  const [, tag, id, cls] = m;
  if (tag && el.tagName !== tag.toUpperCase()) return false;
  if (id && el.getAttribute("id") !== id) return false;
  if (cls && !el.classList.contains(cls)) return false;
  return true;
}

const documentElement = new Element("html");
documentElement.clientWidth = 1024;
documentElement.clientHeight = 768;
documentElement.scrollWidth = 1024;
documentElement.scrollHeight = 768;
const body = new Element("body");
documentElement.appendChild(body);

const document = {
  readyState: "complete",
  title: "",
  body,
  documentElement,
  listeners: new Map(),
  createElement(tag) {
    return new Element(tag);
  },
  execCommand(_command) {
    return false;
  },
  getElementById(id) {
    let found = null;
    documentElement._walk((el) => {
      if (!found && el.getAttribute("id") === id) found = el;
    });
    return found;
  },
  querySelector(sel) {
    let found = null;
    documentElement._walk((el) => {
      if (!found && matches(el, sel)) found = el;
    });
    return found;
  },
  querySelectorAll(sel) {
    const out = [];
    documentElement._walk((el) => {
      if (matches(el, sel)) out.push(el);
    });
    return out;
  },
  addEventListener(type, handler) {
    if (!this.listeners.has(type)) this.listeners.set(type, []);
    this.listeners.get(type).push(handler);
  },
};

const window = {
  innerWidth: 1280,
  innerHeight: 800,
  scrollX: 0,
  scrollY: 0,
  listeners: new Map(),
  addEventListener(type, handler) {
    if (!this.listeners.has(type)) this.listeners.set(type, []);
    this.listeners.get(type).push(handler);
  },
  removeEventListener(type, handler) {
    const l = this.listeners.get(type);
    if (!l) return;
    const i = l.indexOf(handler);
    if (i >= 0) l.splice(i, 1);
  },
  alert(msg) {
    console.log(`[alert] ${String(msg)}`);
  },
  confirm(_msg) {
    return true;
  },
  prompt(_msg) {
    return "stub-answer";
  },
};

const localStorage = (() => {
  const m = new Map();
  return {
    getItem: (k) => (m.has(k) ? m.get(k) : null),
    setItem: (k, v) => m.set(k, String(v)),
    removeItem: (k) => m.delete(k),
  };
})();

const performance = { now: () => 123 };

const frameQueue = [];

function requestAnimationFrame(fn) {
  frameQueue.push(fn);
  return frameQueue.length;
}

global.document = document;
global.window = window;
global.localStorage = localStorage;
global.performance = performance;
global.requestAnimationFrame = requestAnimationFrame;
global.getComputedStyle = (el) => ({
  getPropertyValue: (name) => el.style.getPropertyValue(name),
});
global.Image = class {};

const callSeen = {};
const callCache = {};
{
  let h = 2166136261;
  for (const b of Buffer.from('{"a":41,"b":2}')) {
    h ^= b;
    h = Math.imul(h, 16777619) >>> 0;
  }
  callCache["Add:" + ("00000000" + h.toString(16)).slice(-8) + ":0"] = 4242;
}
global.__salam_call_key = (name, args) => {
  let h = 2166136261;
  for (const b of Buffer.from(String(args))) {
    h ^= b;
    h = Math.imul(h, 16777619) >>> 0;
  }
  const base = name + ":" + ("00000000" + h.toString(16)).slice(-8);
  const n = callSeen[base] || 0;
  callSeen[base] = n + 1;
  return base + ":" + n;
};
global.__salam_call_cache_get = (key) =>
  Object.hasOwn(callCache, key) ? callCache[key] : undefined;
global.__salam_call_cache_text = (key) =>
  Object.hasOwn(callCache, key) ? JSON.stringify(callCache[key]) : undefined;
global.__upload_input = { files: [{ name: "a.xlsx" }, { name: "b.png" }] };
global.__upload_form = { action: "/api/form", entries: [["title", "hi"]] };
global.FormData = class {
  constructor(form) {
    this.entries = form && form.entries ? form.entries.slice() : [];
  }
  append(name, value) {
    this.entries.push([name, value]);
  }
};
global.XMLHttpRequest = class {
  open(method, url, isAsync) {
    this.method = method;
    this.url = url;
    this.isAsync = isAsync;
    this.headers = {};
    this.status = 0;
    this.responseText = "";
    this.upload = {};
    this.withCredentials = false;
    this.timeout = 0;
  }
  getAllResponseHeaders() {
    return "Location: /done\r\nX-Count: 2\r\n";
  }
  upload_reply() {
    const names = this.sent.entries.map(
      (e) => e[0] + "=" + (e[1] && e[1].name ? e[1].name : e[1]),
    );
    this.status = 201;
    this.responseText =
      this.method +
      " " +
      this.url +
      " " +
      names.join(",") +
      " auth=" +
      (this.headers.Authorization || "none") +
      " type=" +
      (this.headers["Content-Type"] || "none") +
      " cred=" +
      this.withCredentials;
    setTimeout(() => {
      if (this.upload.onprogress)
        this.upload.onprogress({
          lengthComputable: true,
          loaded: 5,
          total: 12,
        });
      this.onload();
    }, 0);
  }
  setRequestHeader(name, value) {
    this.headers[name] = value;
  }
  reply(status, body) {
    this.status = status;
    this.responseText = JSON.stringify(body);
  }
  send(body) {
    if (body instanceof global.FormData) {
      this.sent = body;
      this.upload_reply();
      return;
    }
    const path = this.url.replace(/^https?:\/\/[^/]+/, "");
    if (path === "/_salam/session") {
      this.reply(200, { token: "stub-token" });
      return;
    }
    const m = path.match(/^\/_salam\/fn\/(.+)$/);
    if (!m || this.method !== "POST") {
      this.reply(404, { ok: false, error: "not found" });
      return;
    }
    if (this.headers["X-Salam-Token"] !== "stub-token") {
      this.reply(403, { ok: false, error: "forbidden" });
      return;
    }
    const args = JSON.parse(body).args;
    if (m[1] === "Add") this.reply(200, { ok: true, value: args.a + args.b });
    else if (m[1] === "Greet")
      this.reply(200, { ok: true, value: "hello " + args.name });
    else if (m[1] === "Fetch")
      this.reply(200, {
        ok: true,
        value: { id: args.id, name: "item" + args.id, tags: ["x", "y"] },
      });
    else this.reply(200, { ok: false, error: "no stock" });
  }
};

function fireAutoEvents() {
  for (const el of allElements) {
    const type = el.getAttribute("data-autofire");
    if (!type) continue;
    const ev = {
      type,
      target: el,
      key: el.getAttribute("data-autofire-key") || "",
      clientX: Number(el.getAttribute("data-autofire-x") || 0),
      clientY: Number(el.getAttribute("data-autofire-y") || 0),
      defaultPrevented: false,
      preventDefault() {
        this.defaultPrevented = true;
      },
      stopPropagation() {},
    };
    el.dispatchEvent(ev);
  }
  for (const h of (document.listeners.get("DOMContentLoaded") || []).slice()) {
    h({ type: "DOMContentLoaded" });
  }
  for (const fn of frameQueue.splice(0)) fn(16);
  if (window.listeners.has("resize")) {
    const ev = { type: "resize" };
    for (const h of window.listeners.get("resize").slice()) h(ev);
  }
}

module.exports = { fireAutoEvents, document, window };
