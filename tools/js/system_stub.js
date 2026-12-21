const { window } = require("./dom_stub.js");

class Battery extends EventTarget {
  charging = false;
  level = 0.5;
}

const battery = new Battery();
const screen = { width: 1280, height: 800, orientation: new EventTarget() };

const fake = {
  observers: 0,
  level(value) {
    battery.level = value;
    battery.dispatchEvent(new Event("levelchange"));
  },
  plug(value) {
    battery.charging = value !== 0;
    battery.dispatchEvent(new Event("chargingchange"));
  },
  heat(step) {
    const state = ["nominal", "fair", "serious", "critical"][step];
    fake.observer?.callback([{ state: "nominal" }, { state }]);
  },
  turn() {
    [screen.width, screen.height] = [screen.height, screen.width];
    screen.orientation.dispatchEvent(new Event("change"));
  },
  resize() {
    for (const h of (window.listeners.get("resize") ?? []).slice()) h();
  },
};

class PressureObserver {
  constructor(callback) {
    this.callback = callback;
  }
  observe() {
    fake.observers++;
    fake.observer = this;
    return Promise.resolve();
  }
  disconnect() {
    fake.observers--;
    fake.observer = null;
  }
}

if (!globalThis.navigator) globalThis.navigator = {};
Object.defineProperty(globalThis.navigator, "getBattery", {
  value: () => Promise.resolve(battery),
  configurable: true,
});
globalThis.PressureObserver = PressureObserver;
globalThis.screen = screen;
globalThis.salamFakeSystem = fake;
