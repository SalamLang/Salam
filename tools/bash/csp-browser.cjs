const path = require("path");
const pw = require(path.join(process.env.SALAM_PW, "playwright-core"));

async function main() {
    const url = process.argv[2];
    const lang = process.argv[3] || "en";
    const browser = await pw.chromium.launch({
        executablePath: process.env.SALAM_CHROME,
        headless: true,
        args: ["--no-sandbox", "--disable-gpu"]
    });
    const page = await browser.newPage();
    const refused = [];
    page.on("console", (m) => {
        if (/Content Security Policy|Refused to/i.test(m.text())) refused.push(m.text());
    });
    page.on("pageerror", (e) => refused.push("pageerror " + e.message));
    await page.goto(url, { waitUntil: "load" });
    await page.waitForSelector(".counter .up");
    const ups = page.locator(".counter .up");
    await ups.nth(0).click();
    await ups.nth(0).click();
    await ups.nth(1).click();
    await page.waitForTimeout(300);
    const values = await page.locator(".counter .value").allTextContents();
    const word = lang === "fa" ? "شمار" : "count";
    console.log("== values");
    for (const v of values) console.log(v.replace(word, "count"));
    console.log("== violations");
    console.log(refused.length);
    if (refused.length) for (const r of refused) console.error(r);
    await browser.close();
}

main().catch((e) => {
    console.error(e);
    process.exit(1);
});
