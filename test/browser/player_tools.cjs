const { chromium } = require("playwright");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const dir = process.env.CAPTURE;
if (dir) fs.mkdirSync(dir, { recursive: true });
async function check(browser, width, height) {
  const page = await browser.newPage({
    viewport: { width, height },
    isMobile: width < 600,
    hasTouch: width < 600,
  });
  const errs = [];
  page.on("pageerror", (e) => errs.push(e.message));
  page.setDefaultTimeout(9000);
  const btn = (name) => page.getByRole("button", { name, exact: true }).first();
  const click = (name) => btn(name).click();
  async function shot(text) {
    await page.waitForTimeout(240);
    if (dir)
      await page.screenshot({
        path: path.join(dir, text + "-" + width + ".png"),
      });
    assert.ok(
      await page.evaluate(
        () =>
          document.documentElement.scrollWidth <= innerWidth &&
          document.querySelector("main").scrollWidth <= innerWidth,
      ),
    );
  }
  try {
    await page.addInitScript(() => {
      window.signals = [];
      const start = AudioBufferSourceNode.prototype.start;
      AudioBufferSourceNode.prototype.start = function (...args) {
        window.signals.push({ length: this.buffer.duration, offset: args[1] });
        return start.apply(this, args);
      };
    });
    await page.goto(
      "http://127.0.0.1:" +
        (process.env.DEMO_PORT || 8957) +
        "/floot/player.html",
    );
    await btn("Play").waitFor();
    await shot("playing");
    await click("Sound settings");
    await click("Gapless");
    await click("Bass boost");
    await shot("sound");
    await click(width > 720 ? "Play" : "Play · Violet Skies");
    await page.waitForFunction(() => window.signals.length > 0);
    const gapless = await page.evaluate(() => window.signals[0].length);
    await click("Crossfade");
    await page.waitForFunction(() => window.signals.length > 1);
    const cross = await page.evaluate(() => window.signals.at(-1).length);
    assert.ok(Math.abs(gapless - cross - 3) < 0.005);
    await click("Lyrics");
    await click("Violet skies");
    await shot("lyrics");
    assert.ok((await page.evaluate(() => window.signals.at(-1).offset)) > 2.5);
    await click("Timer");
    await click("Start timer");
    await click("Add 5 minutes");
    await click("Cancel timer");
    await click("End of track");
    await shot("sleep");
    await page.getByText("Choose a duration").waitFor();
    await click("Stats");
    await page.getByText("1 play", { exact: true }).waitFor();
    await shot("stats");
    assert.equal(
      await page.evaluate(
        () => JSON.parse(localStorage.getItem("sidewave.plays")).length,
      ),
      1,
    );
    await page.reload();
    await click("Sound settings");
    assert.equal(await btn("Crossfade").getAttribute("aria-pressed"), "true");
    await click("Reset");
    assert.deepEqual(errs, []);
    console.log(
      width,
      "gapless",
      gapless,
      "crossfade",
      cross,
      "seek, auto-stop, countdown, stats and reset passed",
    );
  } catch (err) {
    console.error(errs, (await page.locator("body").innerText()).slice(0, 580));
    await shot("error");
    throw err;
  } finally {
    await page.close();
  }
}
(async () => {
  const browser = await chromium.launch({
    executablePath: process.env.CHROMIUM_PATH,
  });
  try {
    for (const [w, h] of [
      [393, 852],
      [320, 568],
      [1280, 820],
    ])
      await check(browser, w, h);
  } finally {
    await browser.close();
  }
})().catch((e) => {
  console.error(e);
  process.exitCode = 1;
});
