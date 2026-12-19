// Flutter web, a same-origin development server and a real Chromium audio context.
const { chromium } = require("playwright");
const assert = require("node:assert/strict");
async function run() {
  const browser = await chromium.launch({
    executablePath: process.env.CHROMIUM_PATH,
  });
  const page = await browser.newPage({
    viewport: { width: 393, height: 852 },
    isMobile: true,
    hasTouch: true,
  });
  const errors = [];
  page.on("pageerror", (e) => errors.push(e.message));
  page.on("console", (m) => {
    if (m.text().includes("Sidewave preview error")) errors.push(m.text());
  });
  page.setDefaultTimeout(14000);
  const tap = async (name) => {
    await page
      .getByRole("button", { name: new RegExp(name) })
      .first()
      .evaluate((el) => el.click());
    await page.waitForTimeout(260);
  };
  try {
    await page.addInitScript(() => {
      const save = (key, value) =>
        localStorage.setItem(
          "flutter.sidewave." + key + ".v1",
          JSON.stringify(JSON.stringify(value)),
        );
      save("profile", { onboarded: true });
      save("playback", { releaseId: "violet-skies", positionMs: 0 });
      save("sound", { mode: "crossfade", fade: 1000, bands: [4, 1, -3] });
      save("queueOrder", ["violet-skies", "glass-hours"]);
      save("queueSettings", {
        source: "playlist:test",
        title: "Test mix",
        repeat: "off",
      });
      window.plans = [];
      window.filters = [];
      const start = AudioBufferSourceNode.prototype.start;
      AudioBufferSourceNode.prototype.start = function (...args) {
        window.plans.push({
          seconds: this.buffer.duration,
          offset: args[1],
          rate: this.playbackRate.value,
        });
        return start.apply(this, args);
      };
      const filter = AudioContext.prototype.createBiquadFilter;
      AudioContext.prototype.createBiquadFilter = function () {
        const f = filter.call(this);
        window.filters.push(f);
        return f;
      };
    });
    await page.goto(
      "http://127.0.0.1:" + (process.env.PORT || 8080) + "/#/now-playing",
    );
    await page
      .locator("flutter-view canvas")
      .first()
      .waitFor({ timeout: 30000 });
    const placeholder = page.locator("flt-semantics-placeholder");
    if (await placeholder.count())
      await placeholder.evaluate((el) => el.click());
    await page.keyboard.press("Tab");
    await tap("Play sample");
    await page.waitForFunction(() => window.plans.length > 0);
    await page.waitForTimeout(350);
    const { plans, bands } = await page.evaluate(() => ({
      plans: window.plans,
      bands: window.filters.map((f) => Math.round(f.gain.value)),
    }));
    assert.ok(plans[0].seconds > 9.1 && plans[0].seconds < 9.7);
    assert.deepEqual(bands, [4, 1, -3]);
    await tap("^Lyrics");
    await tap("Violet skies");
    await page.waitForFunction(() => window.plans.length > 1);
    assert.ok((await page.evaluate(() => window.plans.at(-1).offset)) > 2.6);
    await page.getByText("Glass Hours", { exact: false }).first().waitFor();
    await tap("Pause sample");
    const log = await page.evaluate(() =>
      JSON.parse(JSON.parse(localStorage.getItem("flutter.sidewave.plays.v1"))),
    );
    assert.deepEqual(
      log.map((x) => x.releaseId),
      ["glass-hours", "violet-skies"],
    );
    assert.deepEqual(errors, []);
    console.log(
      "Flutter audio output, equalizer, cue seek, mixed transition and play history passed",
      plans[0],
    );
  } catch (e) {
    console.log(
      errors,
      (await page.locator("body").ariaSnapshot()).slice(-1150),
      await page.evaluate(() => window.plans),
    );
    throw e;
  } finally {
    await browser.close();
  }
}
run().catch((e) => {
  console.error(e);
  process.exitCode = 1;
});
