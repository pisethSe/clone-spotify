// Serve the extracted project directory over loopback, then run this script.
const { chromium } = require("playwright"),
  assert = require("node:assert/strict");
async function run() {
  const browser = await chromium.launch({
    executablePath: process.env.CHROMIUM_PATH,
  });
  try {
    const ctx = await browser.newContext();
    const url =
      "http://127.0.0.1:" +
      Number(process.env.PORT || 8957) +
      "/floot/party.html";
    const errors = [];
    async function tab(width) {
      const p = await ctx.newPage();
      p.setDefaultTimeout(7500);
      p.on("pageerror", (e) => errors.push(e.message));
      await p.setViewportSize({ width, height: 852 });
      await p.goto(url);
      await p.getByRole("heading", { name: "Violet Skies" }).waitFor();
      await p.waitForFunction(
        () => document.querySelector("img")?.naturalWidth > 0,
      );
      return p;
    }
    const a = await tab(1200),
      b = await tab(393);
    const tap = (p, name) =>
      p.getByRole("button", { name, exact: true }).click();
    for (const width of [1200, 800, 393, 320]) {
      await a.setViewportSize({ width, height: 852 });
      assert.ok(
        await a.evaluate(() => document.body.scrollWidth <= window.innerWidth),
      );
      if (process.env.CAPTURE)
        await a.screenshot({
          path: process.env.CAPTURE + "/guest" + width + ".png",
          fullPage: true,
        });
    }
    await tap(b, "Try another role");
    await b.getByRole("button", { name: /Join as Uma/ }).click();
    await tap(b, "Vote for Glass Hours");
    await a.getByText("3 votes").waitFor();
    await tap(a, "Play next Glass Hours");
    await tap(a, "Play session");
    await b.waitForFunction(
      () => document.querySelector("audio").currentTime > 0.25,
    );
    await tap(b, "React with Fire");
    await a.getByText("Uma", { exact: true }).waitFor();
    await tap(a, "Next track");
    await b.getByRole("heading", { name: "Glass Hours" }).waitFor();
    await tap(a, "Pause session");
    await tap(a, "Listeners");
    await tap(a, "Save and invite");
    await tap(a, "Send invitation");
    await tap(b, "Accept");
    await a.getByText(/Invitation accepted/).waitFor();
    await tap(a, "Friends");
    await a.getByRole("switch").click();
    await tap(b, "Queue");
    await tap(b, "Add music");
    await b
      .getByRole("dialog")
      .getByRole("button", { name: /Blue Hour/ })
      .click();
    await tap(a, "Queue");
    await a.getByRole("button", { name: "Vote for Blue Hour" }).waitFor();
    assert.deepEqual(errors, []);
    console.log("Guest demo passed at four widths with two linked tabs.");
  } finally {
    await browser.close();
  }
}
run().catch((e) => {
  console.error(e);
  process.exitCode = 1;
});
