// Run against a disposable loopback database. Each browser context has its own cookie.
const { chromium } = require("playwright");
const assert = require("node:assert/strict");
const { randomUUID } = require("node:crypto");
const base = "http://127.0.0.1:" + Number(process.env.PORT || 8080);
async function run() {
  const browser = await chromium.launch({
    executablePath: process.env.CHROMIUM_PATH,
  });
  const pages = [];
  try {
    async function device(name) {
      const ctx = await browser.newContext({
        viewport: { width: 393, height: 852 },
        isMobile: true,
        hasTouch: true,
      });
      const p = await ctx.newPage();
      pages.push(p);
      p.on("pageerror", (e) =>
        console.log("Browser error", e.message.slice(0, 170)),
      );
      p.setDefaultTimeout(9000);
      await p.goto(base + "/manifest.json");
      const post = (path, data) =>
        p.evaluate(
          async ([url, data]) => {
            const response = await fetch("/_api/" + url, {
              method: "POST",
              headers: { "content-type": "application/json" },
              body: JSON.stringify(data),
            });
            if (!response.ok)
              throw new Error("Request failed " + response.status + " " + url);
            return response.json();
          },
          [path, data],
        );
      await post("auth/register_with_password", {
        json: {
          email: randomUUID() + "@example.test",
          password: randomUUID() + "Aa1!",
          displayName: name,
        },
      });
      await post("account/library", {
        revision: 0,
        data: {
          profile: {
            name,
            complete: true,
            reduceMotion: false,
            artists: ["Nova Lane"],
            podcasts: [],
          },
          saved: [],
          playlists: [
            {
              id: "party",
              name: "Party mix",
              releaseIds: ["violet-skies", "blue-hour", "glass-hours"],
            },
          ],
        },
      });
      await p.addInitScript(() => {
        const play = HTMLMediaElement.prototype.play;
        HTMLMediaElement.prototype.play = function () {
          window.currentAudio = this;
          return play.apply(this, arguments);
        };
      });
      await p.goto(base + "/#/session");
      await p
        .locator("flutter-view canvas")
        .first()
        .waitFor({ timeout: 30000 });
      const enable = p.locator("flt-semantics-placeholder");
      if (await enable.count()) await enable.evaluate((el) => el.click());
      await p.locator("flt-semantics").first().waitFor({ state: "attached" });
      await p.keyboard.press("Tab");
      const tap = async (name) => {
        await p
          .getByRole(
            ["Playing", "Queue", "Listeners"].includes(name)
              ? "checkbox"
              : "button",
            { name: new RegExp(name) },
          )
          .first()
          .evaluate((b) => b.click());
        await p.waitForTimeout(350);
      };
      const sync = async () =>
        (await post("account/rooms", { action: "sync" })).room;
      return { tap, sync, p };
    }
    const [a, b] = await Promise.all([device("Alex"), device("Uma")]);
    await a.tap("Start from playlist");
    await a.tap("Party mix");
    const { code, queue } = await a.sync();
    assert.equal(queue.length, 3);
    await b.tap("Join with code");
    await b.p.getByRole("textbox").first().fill(code);
    await b.tap("Join session");
    assert.equal((await b.sync()).code, null);
    console.log("Two listeners joined an ordered playlist");
    await b.tap("Queue");
    await b.tap("Vote for Glass Hours");
    assert.equal((await a.sync()).queue[2].votes, 1);
    await a.tap("Queue");
    await a.tap("Options for Glass Hours");
    await a.tap("Play next");
    assert.equal((await b.sync()).queue[1].votes, 1);
    console.log("Guest vote followed promoted entry");
    await a.tap("Playing");
    await b.tap("Playing");
    await b.tap("React with Fire");
    assert.equal(
      (await a.sync()).people.find((p) => p.name === "Uma").reaction,
      "fire",
    );
    await a.tap("Play session");
    const audio = async (p, id) =>
      p.waitForFunction(
        (id) => {
          const el = window.currentAudio;
          return (
            el &&
            !el.paused &&
            el.currentTime > 0.15 &&
            el.currentSrc.includes(id)
          );
        },
        id,
        { timeout: 10500 },
      );
    for (const id of ["violet-skies", "glass-hours"]) {
      await Promise.all(pages.map((p) => audio(p, id)));
      await a.p.waitForTimeout(650);
      const times = await Promise.all(
        pages.map((p) => p.evaluate(() => window.currentAudio.currentTime)),
      );
      console.log(id, "playheads in seconds", times);
      assert.ok(Math.abs(times[0] - times[1]) < 0.4);
    }
    await a.tap("Pause session");
    await b.p.waitForFunction(() => window.currentAudio.paused);
    await a.tap("Listeners");
    await a.tap("Save and invite");
    await a.p.getByRole("textbox").first().fill("After hours");
    await a.tap("^Create");
    await a.tap("Can edit");
    await b.tap("Accept");
    const response = await b.p.evaluate(async () =>
      (await fetch("/_api/account/shared")).json(),
    );
    assert.ok(
      response.playlists.some(
        (list) => list.name === "After hours" && list.role === "editor",
      ),
    );
    console.log(
      "Host pause reached both devices and guest accepted editor access",
    );
  } catch (e) {
    for (const p of pages)
      console.log((await p.locator("body").ariaSnapshot()).slice(0, 1100));
    throw e;
  } finally {
    await browser.close();
  }
}
run().catch((e) => {
  console.error(e);
  process.exitCode = 1;
});
