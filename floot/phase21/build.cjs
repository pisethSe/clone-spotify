const { buildSync } = require("esbuild");
const fs = require("node:fs");
const path = require("node:path");
const { outputFiles } = buildSync({
  absWorkingDir: __dirname,
  stdin: {
    contents:
      'import {createRoot} from "react-dom/client";import Player from "./pages/__dev.socialmix";createRoot(document.querySelector("#app")).render(<Player />)',
    loader: "tsx",
    resolveDir: __dirname,
  },
  outdir: "build",
  bundle: true,
  write: false,
  minify: true,
  jsx: "automatic",
  define: { "process.env.NODE_ENV": '"production"' },
  nodePaths: process.env.NODE_PATH?.split(path.delimiter) || [],
});
const code = outputFiles
  .find((file) => file.path.endsWith(".js"))
  .text.replaceAll("</script>", "<\\/script>");
const style = outputFiles.find((file) => file.path.endsWith(".css")).text;
const result =
  '<!DOCTYPE html><html lang="en"><head><meta charset="UTF-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>Sidewave · Community</title><style>@font-face{font-family:Inter;src:url(../assets/fonts/Inter.ttf)}body{margin:0;background:#101012}' +
  style +
  '</style></head><body><div id="app"></div><script>' +
  code +
  "</script></body></html>";
fs.writeFileSync(path.resolve(__dirname, "../socialmix.html"), result);
