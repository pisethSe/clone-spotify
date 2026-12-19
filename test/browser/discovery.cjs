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
      await page.goto(base + "/#/home/for-you");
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
        const prefs = (await read()).data.discovery;
        if (prefs && predicate(prefs)) return prefs;
        await page.waitForTimeout(250);
      }
      throw Error("Discovery preferences did not sync");
    }
    const first = await device(true);
    await tap("Discover Weekly");
    const initial = await until(first, (p) => p.weekly?.ids.length === 5);
    assert.equal(new Set(initial.weekly.ids).size, 5);
    const song = initial.weekly.ids[0];
    await tap("Recommendations for ");
    await tap("More like this");
    const edited = await until(
      first,
      (p) => p.feedback[song] === "more" && p.weekly?.ids[0] === song,
    );
    await tap("Play station");
    await page
      .getByRole("button", { name: "Pause station" })
      .first()
      .waitFor({ state: "attached" });
    await tap("Pause station");
    await page.waitForTimeout(1700);
    assert.deepEqual((await first()).data.discovery, edited);
    const second = await device(false);
    await tap("Discover Weekly");
    assert.deepEqual((await second()).data.discovery, edited);
    assert.match(
      await page.locator("body").ariaSnapshot(),
      /You asked for more like this/,
    );
    await tap("Recommendations for ");
    await tap("Undo more like this");
    await until(first, (p) => !p.feedback[song] && p.weekly?.ids.length === 5);
    console.log(
      "Two signed-in browsers restored the weekly mix, played and paused, persisted and removed a recommendation vote.",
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
