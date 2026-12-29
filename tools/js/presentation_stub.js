class Link extends EventTarget {
  state = "connected";
  send(text) {
    fake.log = fake.log === "" ? text : `${fake.log},${text}`;
  }
  terminate() {
    this.state = "terminated";
    this.dispatchEvent(new Event("terminate"));
  }
}

const screens = Object.assign(new EventTarget(), { value: false });
const remote = Object.assign(new EventTarget(), {
  state: "disconnected",
  watchAvailability(callback) {
    remote.found = callback;
    return Promise.resolve(1);
  },
  prompt() {
    remote.state = "connected";
    return Promise.resolve();
  },
});

const fake = {
  url: "",
  log: "",
  link: null,
  sender() {
    globalThis.PresentationRequest = class {
      constructor(url) {
        fake.url = url;
      }
      getAvailability() {
        return Promise.resolve(screens);
      }
      start() {
        fake.link = new Link();
        return Promise.resolve(fake.link);
      }
    };
  },
  receiver() {
    fake.link = new Link();
    const list = Object.assign(new EventTarget(), {
      connections: [fake.link],
    });
    Object.defineProperty(globalThis.navigator, "presentation", {
      value: { receiver: { connectionList: Promise.resolve(list) } },
      configurable: true,
    });
  },
  video() {
    const found = globalThis.document.querySelector.bind(globalThis.document);
    globalThis.document.querySelector = (sel) =>
      sel === "#clip" ? { remote } : found(sel);
  },
  screen(there) {
    screens.value = there !== 0;
    screens.dispatchEvent(new Event("change"));
  },
  speaker(there) {
    remote.found(there !== 0);
  },
  hear(text) {
    fake.link.dispatchEvent(
      Object.assign(new Event("message"), { data: text }),
    );
  },
};

if (!globalThis.navigator) globalThis.navigator = {};
globalThis.salamFakeCast = fake;
