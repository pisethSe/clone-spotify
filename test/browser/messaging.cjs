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
      const registration = await post("auth/register_with_password", {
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
      await post("account/social", {
        action: "profile",
        name,
        handle: name.toLowerCase() + randomUUID().slice(0, 7),
        bio: "",
        revision: 0,
        private: true,
        listed: false,
        messages: "everyone",
        alerts: true,
      });
      const id = registration.json.user.id;
      async function chat(other) {
        await p.goto(base + "/#/community/chat?who=" + other);
        await p
          .locator("flutter-view canvas")
          .first()
          .waitFor({ timeout: 30000 });
        const enable = p.locator("flt-semantics-placeholder");
        if (await enable.count()) await enable.evaluate((el) => el.click());
        await p.locator("flt-semantics").first().waitFor({ state: "attached" });
        await p.keyboard.press("Tab");
      }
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
      return { tap, post, p, id, chat };
    }
    const [a, b] = await Promise.all([device("Theo"), device("Lina")]);
    const { room } = await a.post("account/rooms", {
      action: "create",
      track: "violet-skies",
    });
    const heartbeat = setInterval(
      () => a.post("account/rooms", { action: "sync" }).catch(() => {}),
      3000,
    );
    heartbeat.unref();
    await Promise.all([a.chat(b.id), b.chat(a.id)]);
    const waitText = (p, text) =>
      p.waitForFunction(
        (text) =>
          document.body.innerText.includes(text) ||
          Array.from(document.querySelectorAll("flt-semantics")).some((el) =>
            (el.getAttribute("aria-label") || "").includes(text),
          ),
        text,
      );
    await b.p.getByRole("textbox").first().waitFor({ state: "attached" });
    await a.p.getByRole("textbox").first().fill("On my way");
    const start = Date.now();
    await a.tap("Send");
    await waitText(b.p, "On my way");
    console.log("Live message received", Date.now() - start, "ms");
    await waitText(a.p, "Seen");
    await a.tap("Share music");
    await a.tap("^Song");
    await a.tap("Violet Skies");
    await a.tap("Send");
    await waitText(b.p, "Violet Skies");
    console.log("Read receipt and song card delivered");
    await a.tap("Share music");
    await a.tap("^Playlist");
    await a.tap("Party mix");
    await a.tap("Send");
    await waitText(b.p, "Party mix");
    await b.tap("Party mix");
    await b.tap("Save a copy");
    await b.p.waitForFunction(
      async () =>
        (await (await fetch("/_api/account/library")).json()).data.playlists
          .length === 2,
    );
    console.log("Playlist copied and synced to recipient library");
    await a.tap("Share music");
    await a.tap("Listening session");
    await a.tap("Send");
    await waitText(b.p, "View invitation");
    await b.tap("View invitation");
    await b.tap("Join invited session");
    const joined = await b.post("account/rooms", { action: "sync" });
    assert.equal(joined.room.id, room.id);
    assert.equal(joined.room.code, null);
    console.log("Addressed invitation opened the host room");
    clearInterval(heartbeat);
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
