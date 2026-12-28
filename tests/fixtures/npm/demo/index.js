exports.add = (a, b) => a + b;
exports.greet = (n) => "سلام " + n;
exports.map = (xs, f) => xs.map((x) => f(x));
exports.later = (v) => new Promise((r) => setTimeout(() => r(v), 10));
exports.fail = () => {
  throw new Error("boom");
};
exports.Box = class {
  constructor(v) {
    this.v = v;
  }
  get() {
    return this.v;
  }
};
exports.noisy = () => {
  console.log("from js");
  process.stdout.write("part ");
};
exports.adder = (a) => (b) => a + b;
exports.tag = "</script>";
exports.apply = (f, ...rest) => f(...rest);
exports.negativeZero = () => -0;
exports.reciprocal = (x) => 1 / x;
exports.boxed = () => ({ pending: Promise.resolve(1), kind: "data" });
exports.List = class {
  constructor(items) {
    this.size = items.length;
  }
};
