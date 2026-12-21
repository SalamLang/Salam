module.exports = async (t) => {
  const logs = [];
  t.page.on("console", (m) => logs.push(m.text()));
  const num = async (sel) =>
    Number(((await t.text(sel)) || "").match(/\d+$/)?.[0]);

  await t.goto("/");
  await t.click("#count");
  await t.click("#count");
  await t.click("#child");
  t.check("counts before the flip", (await num("#count")) === 2);

  await t.click("#flip");
  t.check("the other Outlet shows", (await t.count("#wide #count")) === 1);
  t.check(
    "page state is kept",
    (await num("#count")) === 2,
    await t.text("#count"),
  );
  t.check(
    "child state is kept",
    (await num("#child")) === 1,
    await t.text("#child"),
  );
  t.check("the page shows once", (await t.count("#count")) === 1);
  await t.click("#count");
  await t.click("#flip");
  t.check(
    "kept on the way back",
    (await num("#count")) === 3,
    await t.text("#count"),
  );
  await t.click("#child");
  t.check("the child still answers", (await num("#child")) === 2);
  t.check(
    "the hooks run for each move",
    logs.length === 5,
    JSON.stringify(logs),
  );

  await t.click("#to-about");
  await t.click("#score");
  await t.click("#frame");
  t.check("content moves into the box", (await t.count("#boxed #score")) === 1);
  t.check(
    "content state is kept",
    (await num("#score")) === 1,
    await t.text("#score"),
  );
  await t.click("#flip");
  await t.click("#score");
  t.check(
    "content answers after a flip",
    (await num("#score")) === 2,
    await t.text("#score"),
  );

  await t.click("#to-home");
  t.check(
    "a route change starts over",
    (await num("#count")) === 0,
    await t.text("#count"),
  );

  await t.click("#to-item-1");
  await t.click("#seen");
  t.check("item counts", (await num("#seen")) === 1);
  await t.click("#to-item-2");
  t.check(
    "another id starts over",
    (await num("#seen")) === 0,
    await t.text("#seen"),
  );
  await t.click("#flip");
  await t.click("#seen");
  t.check("item answers after a flip", (await num("#seen")) === 1);

  t.check("no page errors", t.errors.length === 0, t.errors.join("; "));
};
