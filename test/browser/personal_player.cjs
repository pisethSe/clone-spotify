// Use only with a disposable local Sidewave API and the Flutter web release.
const assert = require("node:assert/strict");
const { randomUUID } = require("node:crypto");
const { chromium } = require("playwright");
const origin = "http://127.0.0.1:" + Number(process.env.PORT || 8080);

async function run() {
  const browser = await chromium.launch({ executablePath: process.env.CHROMIUM_PATH });
  let active;
  const account = {
    email: randomUUID() + "@example.test",
    password: randomUUID() + "Az1!",
  };
  async function api(path, body) {
    const result = await active.evaluate(async ({ path, body }) => {
      const r = await fetch("/_api/" + path, {
        method: body ? "POST" : "GET",
        headers: { "Content-Type": "application/json" },
        body: body && JSON.stringify(body),
      });
      return { status: r.status, data: await r.json() };
    }, { path, body });
    assert.equal(result.status, 200, path + " failed");
    return result.data;
  }
  async function login(first) {
    active = await browser.newPage({
      viewport: { width: 393, height: 852 },
      isMobile: true, hasTouch: true,
    });
    active.setDefaultTimeout(18000);
    await active.goto(origin + "/manifest.json");
    if (first) {
      await api("auth/register_with_password", { json: { ...account, displayName: "River" } });
      await api("account/library", { revision: 0, data: {
        profile: { name: "River", complete: true, reduceMotion: false, artists: [], podcasts: [] },
        saved: [], playlists: [],
        playback: { releaseId: "violet-skies", positionMs: 420 },
        queueOrder: ["violet-skies", "night-service", "glass-hours", "soft-tides", "neon-rain", "blue-hour"],
        queueSettings: { source: "manual", title: "Night drive", repeat: "off" },
      }});
    } else {
      await api("auth/login_with_password", { json: account });
    }
    await active.goto(origin + "/#/home");
    await active.locator("flutter-view canvas").first().waitFor({ timeout: 40000 });
    const placeholder = active.locator("flt-semantics-placeholder");
    if (await placeholder.count()) await placeholder.evaluate((e) => e.click());
    await tap(/Open Now Playing/);
  }
  const button = (name) => active.getByRole("button", {name}).first();
  async function tap(name) {
    await button(name).evaluate((el) => el.click());
    await active.waitForTimeout(550);
  }
  async function capture(name) {
    if (!process.env.CAPTURE) return;
    const dir = process.env.CAPTURE;
    require("node:fs").mkdirSync(dir, {recursive: true});
    await active.screenshot({path: require("node:path").join(dir, name + ".png")});
  }
  try {
    await login(true);
    await tap(/Playback speed/);
    await active.getByRole("checkbox", {name: "1.5×", exact: true}).first().evaluate(el => el.click());
    await active.waitForTimeout(850);
    await tap(/^Back/);
    await tap(/Preview queue/);
    await capture("compact");
    await tap(/Expand queue/);
    await capture("expanded");
    await active.waitForFunction(async () => {
      const response = await fetch("/_api/account/library");
      const prefs = (await response.json()).data?.playerPrefs;
      return prefs?.speed === 1.5 && prefs.expandedQueue;
    });
    const prefs = (await api("account/library")).data.playerPrefs;
    assert.deepEqual(prefs, {speed: 1.5, haptics: true, expandedQueue: true});
    console.log("Signed-in Flutter controls saved speed and queue size through the API");
    await active.close();
    await login(false);
    await button(/Playback speed.*1\.5/).waitFor({state:"attached"});
    await tap(/Preview queue/);
    await button(/Collapse queue/).waitFor({state:"attached"});
    assert.equal((await api("account/library")).data.playback.releaseId, "violet-skies");
    console.log("A separate browser session restored both settings and the active track");
  } catch (e) {
    if (active && !active.isClosed()) {
      console.error((await active.locator("body").ariaSnapshot()).slice(-1100));
    }
    throw e;
  } finally {
    await browser.close();
  }
}
run().catch(e => {console.error(e.message); process.exitCode = 1;});
