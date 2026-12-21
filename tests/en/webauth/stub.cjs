globalThis.window = {
  location: { origin: "https://app.example" },
  test_mode: "",
  open(url, name, features) {
    const mode = this.test_mode;
    if (mode === "blocked") return null;
    let at = "about:blank";
    let cut = false;
    const parent = this;
    const popup = {
      closed: false,
      get opener() {
        return cut ? null : parent;
      },
      set opener(value) {
        if (value === null) cut = true;
      },
      close() {
        this.closed = true;
        console.log("popup closed by app", mode);
      },
      location: {
        replace(u) {
          console.log("popup", mode, "opener cut", cut, u);
          at = "provider";
          if (mode === "redirect") setTimeout(() => (at = "https://app.example/done?code=abc&state=s1"), 450);
          if (mode === "close") setTimeout(() => (popup.closed = true), 450);
          if (mode === "elsewhere") setTimeout(() => (at = "https://app.example/other?code=no"), 100);
        },
        get href() {
          if (at === "provider") throw new Error("SecurityError: cross-origin");
          return at;
        },
      },
    };
    return popup;
  },
};
process.on("unhandledRejection", (e) => {
  console.log("unhandled", e.message);
  process.exit(3);
});
