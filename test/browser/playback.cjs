// Run after building Flutter web and starting the local development API.
// A fresh browser context isolates guest data. No account is required.
const { chromium } = require("playwright");
const assert = require("node:assert/strict");
(async () => {
  const browser = await chromium.launch({
    executablePath: process.env.CHROMIUM_PATH,
  });
  const port = Number(process.env.PORT ?? 8080);
  const output = process.env.CAPTURE;
  if (output) require("node:fs").mkdirSync(output, { recursive: true });
  const page = await browser.newPage({
    viewport: { width: 393, height: 852 },
    isMobile: true,
    hasTouch: true,
  });
  const errors = [];
  const watchdog = setTimeout(() => {
    console.error("Playback stalled");
    process.exit(1);
  }, 75000);
  page.setDefaultTimeout(8500);
  page.on("pageerror", (e) => errors.push(e.message));
  page.on("console", (m) => {
    if (m.text().includes("Sidewave preview error")) errors.push(m.text());
  });
  const semantics = async () => {
    await page
      .locator("flutter-view canvas")
      .first()
      .waitFor({ timeout: 22000 });
    const p = page.locator("flt-semantics-placeholder");
    if (await p.count()) await p.evaluate((e) => e.click());
    await page.locator("flt-semantics").first().waitFor({ state: "attached" });
  };
  const tap = async (name) => {
    await page
      .getByRole("button", { name, exact: typeof name === "string" })
      .first()
      .evaluate((e) => e.click());
    await page.waitForTimeout(240);
  };
  const trace = () =>
    page.evaluate(() => ({
      playing: window.audioLog.slice(-8),
      mode: localStorage.getItem("flutter.sidewave.queueSettings.v1"),
      active: localStorage.getItem("flutter.sidewave.playback.v1"),
      time: window.testAudio?.currentTime,
    }));
  const shot = async (id) => {
    await page.waitForTimeout(400);
    if (output)
      await page.screenshot({
        path: require("node:path").join(output, id + ".png"),
      });
  };
  const done = async () => {
    await page.evaluate(() => {
      window.testAudio.currentTime = window.testAudio.duration - 0.2;
    });
  };
  try {
    await page.addInitScript(() => {
      localStorage.setItem(
        "flutter.sidewave.profile.v1",
        JSON.stringify(JSON.stringify({ onboarded: true })),
      );
      localStorage.setItem(
        "flutter.sidewave.playlists.v1",
        JSON.stringify(
          JSON.stringify([
            {
              id: "browser-check",
              name: "Night drive",
              releaseIds: ["violet-skies", "glass-hours"],
            },
          ]),
        ),
      );
      const play = HTMLMediaElement.prototype.play;
      window.audioLog = [];
      HTMLMediaElement.prototype.play = function () {
        window.testAudio = this;
        window.audioLog.push(this.src || this.currentSrc);
        return play.call(this);
      };
    });
    await page.goto(
      `http://127.0.0.1:${port}/#/library/playlist/browser-check`,
    );
    await semantics();
    await page.getByRole("heading", { name: /Night drive/ }).waitFor();
    await page.getByRole("button", { name: /Play Violet Skies/ }).click();
    await page.waitForFunction(() => window.testAudio?.currentTime > 0.05);
    await tap(/Open Now Playing/);
    await page.waitForTimeout(320);
    await page.waitForFunction(() => window.testAudio?.currentTime > 0.1);
    await tap("Pause sample");
    await shot("now");
    assert.ok((await trace()).time > 0);
    await tap("Shuffle");
    await tap("Repeat off");
    await tap("Repeat all");
    await shot("one");
    await tap("Play sample");
    await page.waitForFunction(() => window.testAudio?.currentTime > 0.1);
    const first = await page.evaluate(() => window.audioLog.length);
    await done();
    await page.waitForFunction(
      (n) => window.audioLog.length > n && window.testAudio?.currentTime > 0.08,
      first,
    );
    assert.equal(
      await page.evaluate(() =>
        window.testAudio.currentSrc.includes("violet-skies"),
      ),
      true,
    );
    console.log("repeat-one replayed the first sample");
    await tap("Repeat one");
    await done();
    await page.waitForFunction(
      () =>
        window.testAudio?.currentSrc.includes("glass-hours") &&
        window.testAudio.currentTime > 0.08,
    );
    await tap("Repeat off");
    await done();
    await page.waitForFunction(
      () =>
        window.testAudio?.currentSrc.includes("violet-skies") &&
        window.testAudio.currentTime > 0.08,
    );
    await tap("Pause sample");
    const wrapped = await trace();
    assert.match(wrapped.playing.at(-1), /violet-skies.mp3$/);
    assert.match(wrapped.playing.at(-2), /glass-hours.mp3$/);
    console.log("repeat-all advanced and wrapped");
    await tap("Preview queue");
    await shot("queue");
    await page.reload();
    await semantics();
    await page
      .getByRole("button", { name: "Play preview", exact: true })
      .waitFor();
    assert.equal((await trace()).playing.length, 0);
    await tap(/Open Now Playing/);
    await page.waitForTimeout(320);
    await tap("Turn off shuffle");
    await tap("Repeat all");
    await tap("Repeat one");
    await tap("Next sample");
    await page.waitForFunction(
      () =>
        window.testAudio?.currentSrc.includes("glass-hours") &&
        window.testAudio.currentTime > 0.08,
    );
    await done();
    await page.waitForFunction(
      () => window.testAudio.paused && window.testAudio.currentTime < 0.05,
    );
    await page.waitForTimeout(500);
    const result = await trace();
    console.log("restored without autoplay, played last and stopped");
    assert.equal(result.playing.length, 1);
    assert.deepEqual(errors, []);
    console.log("Web playback passed");

    // Start from the same guest profile. A fresh navigation must keep the mix
    // and listening history, without restarting playback on reload.
    await page.goto(`http://127.0.0.1:${port}/`);
    await page.reload();
    await semantics();
    await page
      .getByRole("button", { name: /Play Daily Mix/ })
      .first()
      .click();
    await page.waitForFunction(() => window.testAudio?.currentTime > 0.1);
    await tap(/Pause Daily Mix/);
    const discovery = () =>
      page.evaluate(() => {
        const read = (k) =>
          JSON.parse(
            JSON.parse(
              localStorage.getItem("flutter.sidewave." + k + ".v1") || "null",
            ),
          );
        return {
          mix: read("daily"),
          queue: read("queueOrder"),
          source: read("queueSettings")?.source,
          recent: read("history")?.map((e) => e.releaseId),
        };
      });
    const pinned = await discovery();
    assert.equal(pinned.mix.ids.length, 6);
    assert.deepEqual(pinned.queue, pinned.mix.ids);
    assert.match(pinned.source, /^mix:daily-/);
    assert.equal(pinned.recent[0], pinned.mix.ids[0]);
    await shot("daily-home");
    await tap(/Play Daily Mix/);
    await page.waitForFunction(() => !window.testAudio.paused);
    await done();
    await page.waitForFunction(
      (id) =>
        window.testAudio.currentSrc.includes(id) &&
        window.testAudio.currentTime > 0.1,
      pinned.mix.ids[1],
    );
    await tap(/Pause Daily Mix/);
    assert.deepEqual(
      (await discovery()).recent.slice(0, 2),
      pinned.mix.ids.slice(0, 2).reverse(),
    );
    await page.reload();
    await semantics();
    await page
      .getByRole("button", { name: /Play Daily Mix/ })
      .first()
      .waitFor();
    assert.equal((await trace()).playing.length, 0);
    assert.deepEqual((await discovery()).mix, pinned.mix);
    await tap(/Replay /);
    await page.waitForFunction(() => window.testAudio?.currentTime > 0.1);
    await tap(/Pause Daily Mix/);
    await shot("recent");
    assert.deepEqual(errors, []);
    console.log(
      "Daily Mix, real audio, queue order, recents, reload and replay passed",
    );
  } catch (e) {
    console.error(e.message, errors, await trace());
    console.log((await page.locator("body").ariaSnapshot()).slice(0, 1680));
    await shot("failure");
    process.exitCode = 1;
  } finally {
    clearTimeout(watchdog);
    await browser.close();
  }
})();
