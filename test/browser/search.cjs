// Run against the built Flutter app and the standalone companion demo.
// PORT defaults to 8080, DEMO_PORT defaults to 8957.
const { chromium } = require("playwright");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const output = process.env.CAPTURE;
if (output) fs.mkdirSync(output, { recursive: true });
const shot = async (p, name) => {
  if (output) {
    await p.waitForTimeout(220);
    await p.screenshot({ path: path.join(output, name + ".png") });
  }
};
async function check(browser, width, height, flutter) {
  const p = await browser.newPage({
    viewport: { width, height },
    hasTouch: width < 600,
    isMobile: width < 600,
  });
  const errors = [];
  p.setDefaultTimeout(12000);
  p.on("pageerror", (e) => errors.push(e.message));
  const btn = (name) => p.getByRole("button", { name, exact: true }).first();
  const click = async (name) => {
    if (flutter) {
      // A hovered Flutter tooltip can repeat the control's accessible name.
      const control = p
        .getByRole("button", {
          name: new RegExp("^" + name + "(?: " + name + ")?$"),
        })
        .first();
      if (name === "Play Glass Hours") await control.click();
      else await control.evaluate((e) => e.click());
    } else await btn(name).click();
    await p.waitForTimeout(200);
  };
  const box = p.getByRole("textbox").first();
  const loaded = async () => {
    await p.locator("flutter-view canvas").first().waitFor({ timeout: 26000 });
    const enable = p.locator("flt-semantics-placeholder");
    if (await enable.count()) await enable.evaluate((e) => e.click());
    await p.locator("flt-semantics").first().waitFor({ state: "attached" });
  };
  try {
    if (flutter) {
      await p.addInitScript(() => {
        localStorage.setItem(
          "flutter.sidewave.profile.v1",
          JSON.stringify(JSON.stringify({ onboarded: true })),
        );
        const original = HTMLMediaElement.prototype.play;
        HTMLMediaElement.prototype.play = function () {
          window.currentSound = this;
          return original.call(this);
        };
      });
      await p.goto(
        "http://127.0.0.1:" + (process.env.PORT || 8080) + "/#/search",
      );
      await loaded();
      await btn("Focus").waitFor();
      await shot(p, "flutter-search");
      await box.click();
      const result = p.waitForResponse(
        (r) =>
          r.url().includes("/_api/catalog?") &&
          new URL(r.url()).searchParams.get("q") === "gla",
      );
      await p.keyboard.type("gla");
      assert.equal((await result).status(), 200);
      await click("Search for Glass Hours");
      await btn("Play Glass Hours").waitFor();
      await shot(p, "flutter-top");
      await click("Play Glass Hours");
      await p.waitForFunction(
        () =>
          window.currentSound?.currentSrc.includes("glass-hours") &&
          window.currentSound.currentTime > 0.08,
      );
      await click("Pause Glass Hours");
      await click("Clear search");
      await click("Focus");
      await click("Play Focus");
      await p.waitForFunction(
        () =>
          window.currentSound?.currentSrc.includes("open-window") &&
          window.currentSound.currentTime > 0.1,
      );
      await click("Pause Focus");
      const queue = await p.evaluate(() =>
        JSON.parse(
          JSON.parse(localStorage.getItem("flutter.sidewave.queueOrder.v1")),
        ),
      );
      assert.deepEqual(queue, ["open-window", "blue-hour", "glass-hours"]);
      await shot(p, "flutter-focus");
      console.log(
        "Flutter music search, API, completion, preview playback and mood queue passed",
      );
    } else {
      await p.goto(
        "http://127.0.0.1:" +
          (process.env.DEMO_PORT || 8957) +
          "/floot/player.html",
      );
      await click("Open discovery and queue");
      await click("Search");
      await btn("Focus").waitFor();
      await p.waitForFunction(() =>
        Array.from(document.images).every((img) => img.naturalWidth > 0),
      );
      await shot(p, "search-" + width);
      assert.ok(
        await p.evaluate(
          () =>
            document.querySelector("main").scrollWidth <= innerWidth &&
            document.querySelector("aside").scrollWidth <=
              document.querySelector("aside").clientWidth,
        ),
      );
      await box.fill("mare");
      await click("Search for Maré Sol");
      await click("Artists (1)");
      await click("Artist Maré Sol");
      await click("Back");
      await box.fill("gla");
      await click("Search for Glass Hours");
      await click("Albums (1)");
      await click("Single Glass Hours");
      await click("Play collection Glass Hours");
      await p.waitForFunction(
        () => document.querySelector("audio").currentTime > 0.1,
      );
      await click("Pause collection Glass Hours");
      await click("Clear search");
      await click("Focus");
      await click("Play collection Focus");
      await p.waitForFunction(
        () =>
          document.querySelector("audio").currentSrc.includes("open-window") &&
          document.querySelector("audio").currentTime > 0.1,
      );
      await click("Pause collection Focus");
      await shot(p, "mood-" + width);
      await click("Back");
      await box.fill("nig");
      await click("Playlists (1)");
      await click("Playlist Night drive");
      await click("Recent searches");
      await p.getByLabel("Pause search history").check();
      await click("Done");
      await box.fill("violet");
      await box.press("Enter");
      await p.reload();
      await click("Open discovery and queue");
      await click("Search");
      await click("Recent searches");
      assert.equal(await btn("violet").count(), 0);
      await click("Remove Glass Hours");
      await click("Clear recent searches");
      await click("Clear all");
      await p.getByText("No recent searches").waitFor();
      console.log(
        width,
        "search, accents, history, playlists, albums and mood playback passed",
      );
    }
    assert.deepEqual(errors, []);
  } catch (e) {
    await shot(p, "error-" + width);
    console.error(
      errors,
      (await p.locator("body").ariaSnapshot()).slice(-1470),
    );
    throw e;
  } finally {
    await p.close();
  }
}
(async () => {
  const browser = await chromium.launch({
    executablePath: process.env.CHROMIUM_PATH,
  });
  try {
    if (!process.env.SKIP_DEMO)
      for (const [w, h] of [
        [1280, 820],
        [393, 852],
        [320, 568],
      ])
        await check(browser, w, h, false);
    if (!process.env.SKIP_FLUTTER) await check(browser, 393, 852, true);
  } finally {
    await browser.close();
  }
})().catch((e) => {
  console.error(e);
  process.exitCode = 1;
});
