// Exercise the guest companion against a local HTTP server serving the project.
const { chromium } = require("playwright");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const out = process.env.CAPTURE;
if (out) fs.mkdirSync(out, { recursive: true });
async function check(browser, width, height) {
  const p = await browser.newPage({
    viewport: { width, height },
    hasTouch: width < 600,
    isMobile: width < 600,
  });
  const errors = [];
  p.on("pageerror", (e) => errors.push(e.message));
  p.setDefaultTimeout(7000);
  const button = (name) =>
    p.getByRole("button", { name, exact: typeof name === "string" }).first();
  const click = (name) => button(name).click();
  const shot = async (label) => {
    if (out)
      await p.screenshot({
        path: path.join(out, label + "-" + width + ".png"),
      });
  };
  const read = () =>
    p.evaluate(() => JSON.parse(localStorage.getItem("sidewave.personal.v14")));
  try {
    await p.goto(
      "http://127.0.0.1:" +
        (process.env.DEMO_PORT || 8957) +
        "/floot/player.html",
    );
    await click("Open discovery and queue");
    await click("Library");
    await button("Smart playlist").waitFor();
    await p.waitForFunction(() =>
      Array.from(document.images).every((i) => i.naturalWidth),
    );
    await shot("library");
    assert.ok(
      await p.evaluate(
        () =>
          document.querySelector("main").scrollWidth <= innerWidth &&
          document.querySelector("aside").scrollWidth <=
            document.querySelector("aside").clientWidth,
      ),
    );
    await click("New folder");
    await p.getByLabel("Folder name").fill("City lights");
    await click("Create");
    await click("Organize Slow mornings");
    await click("Move to folder");
    await click("City lights");
    await click("Organize Slow mornings");
    await click("Pin playlist");
    await click("Organize Slow mornings");
    await click("Change cover");
    await click("Use Blue Hour cover");
    await click("Select tracks");
    await click(/^The Long Way/);
    await click("Move");
    await click("Night drive");
    await click("Back");
    await click("Smart playlist");
    await p.getByLabel("Playlist name").fill("My picks");
    await click("Artists you follow");
    await click("Create playlist");
    await click("Play playlist");
    await p.waitForFunction(
      () => document.querySelector("audio").currentTime > 0.1,
    );
    await shot("smart");
    await p.reload();
    await click("Open discovery and queue");
    await click("Library");
    await button("Organize My picks").waitFor();
    const data = await read();
    const slow = data.lists.find((x) => x.id === "slow");
    assert.equal(slow.folder, "City lights");
    assert.equal(slow.cover, 7);
    assert.equal(slow.pin, true);
    assert.deepEqual(slow.ids, [3, 5, 6]);
    assert.deepEqual(
      data.lists.find((x) => x.id === "night").ids,
      [0, 2, 4, 7, 1],
    );
    assert.equal(data.lists[0].rule, "Artists you follow");
    await click("Smart");
    assert.equal(await button("Organize Slow mornings").count(), 0);
    await click("Manage City lights");
    await click("Delete folder");
    await click("Delete");
    assert.equal(
      (await read()).lists.find((x) => x.id === "slow").folder,
      undefined,
    );
    assert.deepEqual(errors, []);
    console.log(
      width,
      "folder, pin, cover, move, smart playback, reload and filter passed",
    );
  } catch (e) {
    await shot("error-library");
    console.error(errors, (await p.locator("body").innerText()).slice(0, 380));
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
    for (const [w, h] of [
      [393, 852],
      [320, 568],
      [1280, 820],
    ])
      await check(browser, w, h);
  } finally {
    await browser.close();
  }
})().catch((e) => {
  console.error(e);
  process.exitCode = 1;
});
