onmessage = (e) => {
  if (!e.data) return postMessage("none");
  const a = new Int32Array(e.data);
  Atomics.store(a, 0, 42);
  postMessage("shared:" + Atomics.load(a, 0));
};
