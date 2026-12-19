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
      await page.goto(base + "/#/library/organize");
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
    const saved = async (name) => {
      const next = page.waitForResponse(
        (r) =>
          r.url().endsWith("/_api/account/library") &&
          r.request().method() === "POST",
      );
      await tap(name);
      assert.equal((await next).status(), 200);
    };
    const first = await device(true);
    await tap("Organize Drive");
    await saved("Pin playlist");
    await tap("Organize Drive");
    await tap("Move to folder");
    await tap("New folder");
    await page.getByRole("textbox").first().click();
    await page.keyboard.type("Weekends");
    await saved("Create");
    await tap("Smart playlist");
    await saved("Create playlist");
    const original = await first();
    const second = await device(false);
    const copy = await second();
    assert.deepEqual(copy.data.organizer, original.data.organizer);
    const meta = copy.data.organizer;
    assert.equal(meta.items.find((p) => p.id === "road").pinned, true);
    assert.equal(
      meta.items.find((p) => p.id === "road").folder,
      meta.folders[0].id,
    );
    assert.equal(meta.folders[0].name, "Weekends");
    assert.ok(meta.items.some((p) => p.rule === "saved"));
    await tap("Organize Drive");
    await saved("Unpin playlist");
    assert.ok(
      !(await first()).data.organizer.items.find((p) => p.id === "road").pinned,
    );
    console.log(
      "Flutter two-session library save, folder, pin, smart playlist, restore and second-device edit passed",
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
