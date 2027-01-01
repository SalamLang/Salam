// Cache for the Salam playground's compiler bundle.
//
// The bundle filenames carry the Salam version, so a release never reads what
// an older release cached: a new version asks for filenames that no cache has,
// and this worker then stores them under a new cache name. The old cache is
// dropped when this worker activates.
//
// Everything except those three files is left to the network, so the page and
// its assets always reflect the deployed release.
//
// It also answers __stdin__: the compiler worker asks for the next input line
// with a synchronous request, which stays open until the page posts the line.

const SW_VERSION = "0.7.8-02e404f542";
const CACHE_PREFIX = "salam-editor-";
const CACHE = `${CACHE_PREFIX}${SW_VERSION}`;

const ASSETS = [
  `./salam-wa-${SW_VERSION}.js`,
  `./salam-wa-${SW_VERSION}.wasm`,
  `./salam-wa-${SW_VERSION}.data`,
].map((asset) => new URL(asset, self.registration.scope).pathname);

const STDIN_PATH = new URL("./__stdin__", self.registration.scope).pathname;
const STDIN_WAIT_MS = 20000;
const lines = new Map();
const readers = new Map();

self.addEventListener("message", (event) => {
  const data = event.data;
  if (!data || data.type !== "salam-stdin") {
    return;
  }
  const answer = readers.get(data.key);
  if (answer) {
    answer(data.line);
  } else {
    lines.set(data.key, data.line);
  }
});

function nextLine(key) {
  return new Promise((resolve) => {
    const done = (line) => {
      clearTimeout(timer);
      readers.delete(key);
      lines.delete(key);
      resolve(
        line === null
          ? new Response(null, { status: 204 })
          : new Response(line, {
              headers: {
                "content-type": "text/plain; charset=utf-8",
                "cache-control": "no-store",
                "x-salam-stdin": "1",
              },
            }),
      );
    };
    const timer = setTimeout(() => done(null), STDIN_WAIT_MS);
    if (lines.has(key)) {
      done(lines.get(key));
    } else {
      readers.set(key, done);
    }
  });
}

self.addEventListener("install", (event) => {
  event.waitUntil(
    caches
      .open(CACHE)
      // One file at a time: a missing optional file must not leave the
      // worker uninstalled and the editor without a cache.
      .then((cache) =>
        Promise.allSettled(
          ASSETS.map((path) =>
            cache.add(new Request(path, { cache: "reload" })),
          ),
        ),
      )
      .then(() => self.skipWaiting()),
  );
});

self.addEventListener("activate", (event) => {
  event.waitUntil(
    caches
      .keys()
      .then((keys) =>
        Promise.all(
          keys
            .filter((key) => key.startsWith(CACHE_PREFIX) && key !== CACHE)
            .map((key) => caches.delete(key)),
        ),
      )
      .then(() => self.clients.claim()),
  );
});

self.addEventListener("fetch", (event) => {
  const request = event.request;
  if (request.method !== "GET") {
    return;
  }
  const url = new URL(request.url);
  if (url.origin === self.location.origin && url.pathname === STDIN_PATH) {
    event.respondWith(nextLine(url.searchParams.get("key")));
    return;
  }
  if (url.origin !== self.location.origin || !ASSETS.includes(url.pathname)) {
    return;
  }
  const path = url.pathname;
  event.respondWith(
    caches.open(CACHE).then((cache) =>
      cache.match(path).then((hit) => {
        if (hit) {
          return hit;
        }
        return fetch(request).then((response) => {
          if (response && (response.ok || response.type === "opaque")) {
            cache.put(path, response.clone());
          }
          return response;
        });
      }),
    ),
  );
});
