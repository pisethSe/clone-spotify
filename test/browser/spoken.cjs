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
      await page.goto(base + "/#/listen/last-ferry-1");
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
        const prefs = (await read()).data.spoken;
        if (prefs && predicate(prefs)) return prefs;
        await page.waitForTimeout(250);
      }
      throw Error("Spoken preferences did not sync");
    }

    const first = await device(true);
    const visible = async (name) =>
      page
        .getByRole("button", { name: new RegExp(name) })
        .first()
        .waitFor({ state: "attached" });
    await tap("Download chapter");
    await visible("Remove download for");
    await page.route("**/assets/spoken/*.mp3", (route) => route.abort());
    await tap("^1×");
    await tap("1.5×");
    await tap("Play chapter");
    await visible("Pause chapter");
    await page.waitForTimeout(1600);
    await tap("Pause chapter");
    await tap("Add bookmark");
    const saved = await until(
      first,
      (p) =>
        p.progress[0]?.ms > 1000 && p.marks.length === 1 && p.speed === 1.5,
    );
    console.log("Checkpoint", saved.progress[0]);
    assert.equal(saved.marks[0].id, "last-ferry-1");
    assert.equal(saved.progress[0].done, false);
    await page.context().setOffline(true);
    await tap("Play chapter");
    await visible("Pause chapter");
    await page.waitForTimeout(800);
    await tap("Pause chapter");
    await page.context().setOffline(false);
    await page.waitForTimeout(1200);
    const second = await device(false);
    await visible("Download chapter");
    await visible("1.5×");
    const copy = await second();
    assert.deepEqual(copy.data.spoken.marks, saved.marks);
    await tap("Play chapter");
    await visible("Pause chapter");
    await tap("Forward 15 seconds");
    await until(second, (p) =>
      p.progress.some((t) => t.id === "last-ferry-1" && t.done),
    );
    await visible("Pause chapter");
    await page.waitForTimeout(950);
    assert.match(
      await page.locator("body").ariaSnapshot(),
      /The seventh light/,
    );
    await tap("Pause chapter");
    await until(
      second,
      (p) => p.progress[0]?.id === "last-ferry-2" && p.progress[0].ms > 0,
    );
    await tap("Sleep timer");
    await tap("End of chapter");
    await tap("Play chapter");
    await tap("Forward 15 seconds");
    const ended = await until(second, (p) =>
      p.progress.some((t) => t.id === "last-ferry-2" && t.done),
    );
    assert.ok(!ended.progress.some((t) => t.id === "last-ferry-3"));
    assert.match(
      await page.locator("body").ariaSnapshot(),
      /The seventh light/,
    );
    console.log(
      "Playback from cache, rate, offline replay, bookmark sync, resume, chapter advance and end timer passed.",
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
