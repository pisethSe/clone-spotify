const { chromium } = require("playwright");
const assert = require("node:assert/strict");
async function run() {
  const browser = await chromium.launch({
    executablePath: process.env.CHROMIUM_PATH,
  });
  try {
    const ctx = await browser.newContext(),
      errors = [];
    async function page(width) {
      const p = await ctx.newPage();
      p.setDefaultTimeout(6000);
      p.on("pageerror", (err) => errors.push(err.message));
      await p.setViewportSize({ width, height: 852 });
      await p.goto(
        "http://127.0.0.1:" +
          Number(process.env.PORT || 8957) +
          "/floot/messages.html",
      );
      await p.waitForFunction(
        () => document.querySelector("img")?.naturalWidth > 0,
      );
      return p;
    }
    const a = await page(393);
    const tap = (p, name) =>
      p.getByRole("button", { name, exact: true }).first().click();
    for (const width of [393, 320, 1280]) {
      await a.setViewportSize({ width, height: 852 });
      assert.equal(
        await a.evaluate(() => document.body.scrollWidth <= innerWidth),
        true,
      );
      if (process.env.CAPTURE)
        await a.screenshot({
          path: process.env.CAPTURE + "/demo" + width + ".png",
          fullPage: true,
        });
    }
    const b = await page(393);
    await tap(b, "Switch listener");
    await tap(b, "Uma Rivera");
    await a.getByRole("textbox").fill("Try this sample");
    await tap(a, "Share music");
    await tap(a, "Song");
    await a.getByRole("button", { name: /Blue Hour/ }).click();
    await tap(a, "Send");
    await b.getByRole("log").getByText("Try this sample").waitFor();
    await tap(b, "Play Blue Hour");
    await b.waitForFunction(
      () => document.querySelector("audio").currentTime > 0.1,
    );
    await tap(b, "Share music");
    await tap(b, "Playlist");
    await b.getByRole("button", { name: /City lights/ }).click();
    await tap(b, "Send");
    await tap(a, "Open City lights");
    await tap(a, "Save a copy");
    await a.getByText("Copy saved").waitFor();
    await tap(a, "Close");
    await tap(a, "Notifications");
    await tap(a, "Invites");
    await a.getByText("Invited you to listen together").waitFor();
    await a
      .getByRole("dialog")
      .getByRole("button", { name: "Notification settings" })
      .click();
    await a.getByRole("switch", { name: "Messages" }).click();
    await tap(a, "Close");
    await tap(b, "Share music");
    await tap(b, "Listening session");
    await tap(b, "Send");
    await tap(a, "Open Listening session");
    assert.ok(
      (
        await a
          .getByRole("link", { name: "Open guest session" })
          .getAttribute("href")
      ).includes("party.html"),
    );
    assert.deepEqual(errors, []);
    console.log(
      "Linked tabs, audio, playlist, settings and invitation passed at three widths",
    );
  } finally {
    await browser.close();
  }
}
run().catch((e) => {
  console.error(e);
  process.exitCode = 1;
});
