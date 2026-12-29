const path = require("node:path");
const stub = require(path.join(__dirname, "dom_stub.js"));
require(path.join(__dirname, "camera_stub.js"));
require(path.join(__dirname, "system_stub.js"));
require(path.join(__dirname, "presentation_stub.js"));

delete globalThis.EventSource;
globalThis.WebSocket = class extends EventTarget {
  constructor() {
    super();
    this.readyState = 0;
    setTimeout(() => {
      this.readyState = 3;
      this.dispatchEvent(new Event("error"));
      this.dispatchEvent(
        Object.assign(new Event("close"), { code: 1006, reason: "" }),
      );
    }, 1);
  }
  close() {}
};

const bundlePath = process.argv[2];
if (!bundlePath) {
  console.error("usage: node run_bundle.js <bundle.js>");
  process.exit(2);
}

process.on("uncaughtException", (e) => {
  console.error(e && e.message !== undefined ? e.message : String(e));
  process.exit(1);
});

require(path.resolve(bundlePath));
stub.fireAutoEvents();
