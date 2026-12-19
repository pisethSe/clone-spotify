// Run only against the loopback development server with a disposable database.
const { chromium } = require("playwright");
const assert = require("node:assert/strict");
const { randomUUID } = require("node:crypto");
const base = "http://127.0.0.1:" + Number(process.env.PORT || 8080);
async function run() {
  const browser = await chromium.launch({
    executablePath: process.env.CHROMIUM_PATH,
  });
  let current;
  const call = async (p, path, data) => {
    const { status, body } = await p.evaluate(
      async ({ path, data }) => {
        const response = await fetch("/_api/" + path, {
          method: data ? "POST" : "GET",
          headers: { "Content-Type": "application/json" },
          body: data ? JSON.stringify(data) : undefined,
        });
        return { status: response.status, body: await response.json() };
      },
      { path, data },
    );
    assert.equal(status, 200, path + " " + (body.error || ""));
    return body;
  };
  async function listener(name) {
    const p = await browser.newPage({
      viewport: { width: 393, height: 852 },
      isMobile: true,
      hasTouch: true,
    });
    p.setDefaultTimeout(18000);
    await p.goto(base + "/manifest.json");
    const id = randomUUID();
    const { json } = await call(p, "auth/register_with_password", {
      json: {
        email: id + "@example.test",
        displayName: name,
        password: randomUUID() + "Aa1!",
      },
    });
    await call(p, "account/library", {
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
            id: "home",
            name: "Night shift",
            releaseIds: [
              "neon-rain",
              "glass-hours",
              "blue-hour",
              "open-window",
            ],
          },
        ],
      },
    });
    await call(p, "account/social", {
      action: "profile",
      handle: "mix_" + id.slice(0, 8),
      name,
      private: false,
      listed: true,
      bio: "New music every week",
      revision: 0,
      messages: "mutual",
      alerts: true,
    });
    return { p, id: json.user.id };
  }
  async function go(p, route) {
    current = p;
    await p.goto(base + "/#/" + route);
    await p.reload();
    await p.locator("flutter-view canvas").first().waitFor({ timeout: 40000 });
    const placeholder = p.locator("flt-semantics-placeholder");
    if (await placeholder.count()) await placeholder.evaluate((e) => e.click());
    await p.locator("flt-semantics").first().waitFor({ state: "attached" });
    await p.waitForTimeout(650);
  }
  async function tap(name) {
    await current
      .getByRole("button", { name })
      .first()
      .evaluate((el) => el.click());
    await current.waitForTimeout(520);
  }
  try {
    const a = await listener("Mina Lee"),
      b = await listener("Noah Bell");
    await call(a.p, "account/social", { action: "follow", who: b.id });
    await call(b.p, "account/social", { action: "follow", who: a.id });
    await go(a.p, "home/listeners/edit");
    await tap(/Copy from playlist/);
    await tap(/Night shift/);
    await tap(/Feature on profile/);
    await tap(/Publish mix/);
    const detail = { action: "detail", who: a.id };
    const hit = await call(b.p, "account/mixes", detail);
    assert.deepEqual(hit.mix.tracks, [
      "neon-rain",
      "glass-hours",
      "blue-hour",
      "open-window",
    ]);
    console.log("Published private playlist copy");
    await go(b.p, "home/listeners/mix?who=" + a.id);
    await tap(/Like mix/);
    assert.equal((await call(a.p, "account/mixes", detail)).mix.hearts, 1);
    const media = b.p.waitForResponse(
      (r) => r.url().endsWith("/neon-rain.mp3") && r.ok(),
    );
    await tap(/Play mix/);
    await media;
    await tap(/Pause mix/);
    await tap(/Close preview/);
    await tap(/Start a shared copy/);
    await tap(/Create shared copy/);
    await tap(/Invite friends/);
    await tap(/Invite Mina Lee/);
    await tap(/Editor · Can change/);
    const offers = await call(a.p, "account/mixes", { action: "inbox" });
    assert.equal(offers.invites.length, 1);
    console.log(
      "Liked and streamed track, created independent copy, invited friend",
    );
    await go(a.p, "home/listeners/invites");
    await tap(/Accept invitation/);
    await current
      .getByRole("button", { name: /Rename/ })
      .first()
      .waitFor({ state: "attached" });
    const shared = (await call(a.p, "account/shared")).playlists[0];
    assert.equal(shared.role, "editor");
    assert.deepEqual(shared.releaseIds, hit.mix.tracks);
    assert.equal(
      (await call(b.p, "account/mixes", { action: "inbox" })).invites.length,
      0,
    );
    await call(a.p, "account/shared", {
      action: "edit",
      id: shared.id,
      revision: shared.revision,
      name: "Our picks",
      releaseIds: ["neon-rain"],
    });
    assert.equal(
      (await call(b.p, "account/shared")).playlists[0].name,
      "Our picks",
    );
    assert.equal(
      (await call(b.p, "account/mixes", detail)).mix.title,
      "Night shift",
    );
    console.log(
      "Recipient joined, edits visible to owner, profile snapshot unchanged",
    );
  } catch (e) {
    if (current)
      console.error(
        (await current.locator("body").ariaSnapshot()).slice(-1250),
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
