// Use only with the local development server and a disposable database.
// This test creates a random local listener and opens two browser profiles.
const { chromium } = require("playwright");
const assert = require("node:assert/strict");
const { randomUUID } = require("node:crypto");
const base = "http://127.0.0.1:" + Number(process.env.PORT || 8080);
async function run() {
  const browser = await chromium.launch({
    executablePath: process.env.CHROMIUM_PATH,
  });
  const profile = {
    email: randomUUID() + "@example.test",
    displayName: "Test listener",
    password: randomUUID() + "Aa1!",
  };
  let page;
  try {
    async function device(register) {
      const context = await browser.newContext({
        viewport: { width: 393, height: 852 },
        isMobile: true,
        hasTouch: true,
      });
      const devicePage = await context.newPage();
      page = devicePage;
      await page.goto(base + "/manifest.json");
      const post = async (endpoint, body) =>
        devicePage.evaluate(
          async ([url, body]) =>
            (
              await fetch(url, {
                method: "POST",
                headers: { "Content-Type": "application/json" },
                body: JSON.stringify(body),
              })
            ).status,
          [endpoint, body],
        );
      const auth = await post(
        base +
          "/_api/auth/" +
          (register ? "register_with_password" : "login_with_password"),
        { json: profile },
      );
      assert.equal(auth, 200, "Development sign-in failed");
      const endpoint = base + "/_api/account/library";
      if (register) {
        const data = {
          profile: {
            name: "Test listener",
            complete: true,
            reduceMotion: false,
            artists: ["Nova Lane"],
            podcasts: [],
          },
          saved: ["blue-hour"],
          playlists: [
            { id: "morning", name: "Morning", releaseIds: ["glass-hours"] },
            { id: "road", name: "Drive", releaseIds: [] },
          ],
        };
        const create = await post(endpoint, { revision: 0, data });
        assert.equal(create, 200);
      }

      page.setDefaultTimeout(11000);
      await page.goto(base + "/#/home/artist/nova-lane/alerts");
      await page
        .locator("flutter-view canvas")
        .first()
        .waitFor({ timeout: 26000 });
      const placeholder = page.locator("flt-semantics-placeholder");
      if (await placeholder.count())
        await placeholder.evaluate((el) => el.click());
      await page
        .locator("flt-semantics")
        .first()
        .waitFor({ state: "attached" });
      await page.waitForTimeout(500);
      return async () =>
        devicePage.evaluate(async (url) => (await fetch(url)).json(), endpoint);
    }
    const tap = async (name) => {
      await page
        .getByRole("button", { name: new RegExp(name) })
        .first()
        .evaluate((b) => b.click());
      await page.waitForTimeout(320);
    };

    async function until(read, predicate) {
      for (let i = 0; i < 55; i++) {
        const prefs = (await read()).data.artistPrefs;
        if (prefs && predicate(prefs)) return prefs;
        await page.waitForTimeout(250);
      }
      throw Error("Artist preferences did not sync");
    }

    const first = await device(true);
    const go = async (path) => {
      await page.evaluate((path) => {
        location.hash = "/home/artist/nova-lane/" + path;
      }, path);
      await page.waitForTimeout(900);
    };
    const toggle = async (name, role = "switch") => {
      await page
        .getByRole(role, { name })
        .first()
        .evaluate((b) => b.click());
      await page.waitForTimeout(400);
    };
    await toggle(/^In-app alerts/);
    await until(first, (p) => p.alerts.includes("nova-lane"));
    await tap("Open release inbox");
    await tap("Mark all read");
    await until(
      first,
      (p) =>
        p.read.includes("past-midnight") && p.read.includes("violet-skies"),
    );
    await go("tee");
    await toggle(/^M$/, "checkbox");
    await tap("Save to wishlist");
    await until(first, (p) => p.wishlist["nova-lane-tee"] === "M");
    await go("stats");
    await toggle(/^Include my plays/);
    await until(first, (p) => p.contribute === true);
    await go("picks");
    await page.evaluate(() => {
      const play = HTMLMediaElement.prototype.play;
      HTMLMediaElement.prototype.play = function (...args) {
        window.testAudio = this;
        return play.apply(this, args);
      };
      const start = AudioBufferSourceNode.prototype.start;
      AudioBufferSourceNode.prototype.start = function (...args) {
        window.bufferNode = this;
        return start.apply(this, args);
      };
    });
    const trackRequest = page.waitForResponse(
      (res) => res.url().endsWith("/neon-rain.mp3") && res.ok(),
    );
    await tap("Open Neon Rain");
    await page
      .getByRole("button", { name: /Slow Motion Audio sample/ })
      .first()
      .waitFor({ state: "attached" });
    await tap("Play sample");
    await trackRequest;
    await page
      .getByRole("button", { name: "Pause sample" })
      .first()
      .waitFor({ state: "attached" });
    await tap("Pause sample");
    await tap("Close preview");
    await tap("^Back$");
    await tap("Play playlist");
    await page.waitForFunction(
      () =>
        (window.testAudio &&
          !window.testAudio.paused &&
          window.testAudio.currentTime > 0.1) ||
        (window.bufferNode?.buffer?.duration > 1 &&
          window.bufferNode.context.state === "running"),
      null,
      { timeout: 4200 },
    );
    await tap("Pause playlist");
    await tap("Save as playlist");
    await page.waitForTimeout(1400);
    const second = await device(false);
    assert.equal(
      await page.getByRole("switch", { name: /In-app alerts/ }).isChecked(),
      true,
    );
    const synced = await until(
      second,
      (p) =>
        p.contribute &&
        p.read.length === 2 &&
        p.wishlist["nova-lane-tee"] === "M",
    );
    assert.deepEqual(synced.alerts, ["nova-lane"]);
    const playlists = (await second()).data.playlists;
    assert.deepEqual(
      playlists.find((p) => p.name === "Soft lights").releaseIds,
      ["violet-skies", "soft-tides", "neon-rain", "open-window", "slow-motion"],
    );
    await go("wishlist");
    await tap("Remove Nova Lane Tour tee");
    await until(first, (p) => !p.wishlist["nova-lane-tee"]);
    console.log(
      "Release subscriptions, read state, wishlist, opt-in, audio playback and saved playlist verified across two sessions.",
    );
  } catch (e) {
    if (page)
      console.error((await page.locator("body").ariaSnapshot()).slice(-1700));
    throw e;
  } finally {
    await browser.close();
  }
}
run().catch((e) => {
  console.error(e);
  process.exitCode = 1;
});
