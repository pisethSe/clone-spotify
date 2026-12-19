// Generate the browser engine and its matching typed Floot implementation.
const { readFileSync, writeFileSync } = require("node:fs");
const { transformSync } = require("esbuild");
const path = require("node:path");
const file = (name) => path.resolve(__dirname, name);
const source = readFileSync(file("mixer.ts"), "utf8");
const js = transformSync(source + "\nwindow.SidewaveMixer = SidewaveMixer;", {
  loader: "ts",
  target: "es2020",
}).code;
writeFileSync(
  file("../../web/sidewave_mixer.js"),
  "// Generated from floot/phase15/mixer.ts\n" + js,
);
const page = file("pages/__dev.listen.tsx");
const text = readFileSync(page, "utf8");
writeFileSync(
  page,
  text.split("// BEGIN AUDIO ENGINE")[0].trimEnd() +
    "\n\n// BEGIN AUDIO ENGINE\n" +
    source,
);
