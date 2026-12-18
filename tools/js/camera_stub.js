const { document } = require("./dom_stub.js");

const WIDTH = 4;
const HEIGHT = 2;

const fake = {
  mode: "ok",
  torch: true,
  live: 0,
  pending: 0,
  most: 0,
  asked: "",
};

class Track extends EventTarget {
  constructor() {
    super();
    this.readyState = "live";
    fake.live++;
    fake.track = this;
  }
  stop() {
    if (this.readyState === "ended") return;
    this.readyState = "ended";
    fake.live--;
  }
  getCapabilities() {
    return { torch: fake.torch };
  }
  applyConstraints(wanted) {
    fake.light = JSON.stringify(wanted);
    return Promise.resolve();
  }
}

class Stream {
  constructor() {
    this.tracks = [new Track()];
  }
  getTracks() {
    return this.tracks;
  }
  getVideoTracks() {
    return this.tracks;
  }
}

const refused = (name) => Object.assign(new Error(name), { name });

const media = Object.assign(new EventTarget(), {
  getUserMedia(wanted) {
    fake.asked = JSON.stringify(wanted.video);
    if (fake.mode === "refused")
      return Promise.reject(refused("NotAllowedError"));
    if (fake.mode === "none") return Promise.reject(refused("NotFoundError"));
    return Promise.resolve(new Stream());
  },
  enumerateDevices() {
    return Promise.resolve([
      { kind: "audioinput", deviceId: "mic" },
      {
        kind: "videoinput",
        deviceId: "cam-1",
        getCapabilities: () => ({
          width: { min: 1, max: 1920 },
          height: { min: 1, max: 1080 },
          frameRate: { min: 0, max: 29.97 },
          facingMode: ["user"],
        }),
      },
      { kind: "videoinput", deviceId: "cam-2" },
    ]);
  },
});

if (!globalThis.navigator) globalThis.navigator = {};

Object.defineProperty(globalThis.navigator, "mediaDevices", {
  configurable: true,
  get: () => (fake.mode === "insecure" ? undefined : media),
});

fake.unplug = () => fake.track.dispatchEvent(new Event("ended"));

let frame = 0;

function asVideo(el) {
  el.videoWidth = WIDTH;
  el.videoHeight = HEIGHT;
  el.srcObject = null;
  el.play = () => Promise.resolve();
  el.requestVideoFrameCallback = (run) => {
    fake.pending++;
    fake.most = Math.max(fake.most, fake.pending);
    setTimeout(() => {
      fake.pending--;
      if (!el.srcObject) return;
      frame++;
      run(frame * 10, {});
    }, 1);
  };
  return el;
}

function asCanvas(el) {
  const pen = {
    drawImage() {},
    getImageData(_x, _y, width, height) {
      const data = new Uint8ClampedArray(width * height * 4);
      for (let i = 0; i < width * height; i++)
        data.set(
          i % width < width / 2 ? [255, 0, 0, 255] : [0, 0, 255, 255],
          i * 4,
        );
      return { data };
    },
  };
  const plain = el.getContext.bind(el);
  el.getContext = (kind, how) => (how?.willReadFrequently ? pen : plain(kind));
  return el;
}

const create = document.createElement.bind(document);
document.createElement = (tag) => {
  const el = create(tag);
  if (tag === "video") return asVideo(el);
  return tag === "canvas" ? asCanvas(el) : el;
};

globalThis.salamFakeCamera = fake;
