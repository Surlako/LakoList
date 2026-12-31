// Optional developer tool. The add-on ships the completed atlas and license.
// Linux x64, Node 24, from the repository root:
// deps=$(mktemp -d)
// npm install --prefix "$deps" --no-save lucide@1.96.0 playwright@1.66.1 @sparticuz/chromium@158.0.1
// NODE_PATH="$deps/node_modules" node scripts/icons.cjs
const fs = require("node:fs");
const path = require("node:path");
const { pathToFileURL } = require("node:url");
const { chromium } = require("playwright");
const lucide = path.dirname(require.resolve("lucide/package.json"));
const out = path.resolve(__dirname, "../LakoList");
const size = 128;
const icons = [
  "vault", "users-round", "backpack", "rotate-ccw",
  "search", "x", "chevron-down", "chevron-right",
  "check", "shield", "briefcase-business",
];

async function rasterize() {
  const chrome = (await import(pathToFileURL(require.resolve("@sparticuz/chromium")))).default;
  const browser = await chromium.launch({ executablePath: await chrome.executablePath(), args: chrome.args });
  try {
    const page = await browser.newPage();
    await page.addScriptTag({ path: path.join(lucide, "dist/umd/lucide.min.js") });
    return await page.evaluate(async ({ icons, size }) => {
      const canvas = document.createElement("canvas");
      canvas.width = canvas.height = size;
      const ctx = canvas.getContext("2d");
      const cell = size / 4;
      for (const [i, name] of icons.entries()) {
        const node = document.createElement("i");
        node.setAttribute("data-lucide", name);
        document.body.replaceChildren(node);
        lucide.createIcons({ attrs: { width: cell, height: cell, color: "white" } });
        const svg = document.querySelector("svg");
        if (!svg) throw Error("Icon not found: " + name);
        if (name === "shield") {
          svg.setAttribute("fill", "#d7a209");
          svg.setAttribute("stroke", "#ffe982");
        }
        const image = new Image();
        const text = new XMLSerializer().serializeToString(svg);
        image.src = "data:image/svg+xml;charset=utf-8," + encodeURIComponent(text);
        await image.decode();
        ctx.drawImage(image, (i % 4) * cell, Math.floor(i / 4) * cell);
      }
      return Array.from(ctx.getImageData(0, 0, size, size).data);
    }, { icons, size });
  } finally {
    await browser.close();
  }
}

function save(rgba) {
  // Uncompressed true-color TGA. The first stored scanline is the bottom row.
  const tga = Buffer.alloc(18 + size * size * 4);
  tga[2] = 2;
  tga.writeUInt16LE(size, 12);
  tga.writeUInt16LE(size, 14);
  tga[16] = 32;
  tga[17] = 8;
  for (let y = 0; y < size; y++) {
    for (let x = 0; x < size; x++) {
      const src = (y * size + x) * 4;
      const dst = 18 + ((size - y - 1) * size + x) * 4;
      // White RGB under transparent pixels avoids dark edges when filtered.
      tga[dst]     = rgba[src + 3] ? rgba[src + 2] : 255;
      tga[dst + 1] = rgba[src + 3] ? rgba[src + 1] : 255;
      tga[dst + 2] = rgba[src + 3] ? rgba[src] : 255;
      tga[dst + 3] = rgba[src + 3];
    }
  }
  fs.writeFileSync(path.join(out, "Icons.tga"), tga);
  const notice = "Icons.tga uses Lucide 1.96.0 (https://lucide.dev).\n"
    + "The glyphs were rasterized into an atlas and the shield was colored.\n\n";
  fs.writeFileSync(path.join(out, "Icons-LICENSE.txt"), notice + fs.readFileSync(path.join(lucide, "LICENSE"), "utf8"));
}

rasterize().then(save).catch(error => {
  console.error(error);
  process.exitCode = 1;
});
