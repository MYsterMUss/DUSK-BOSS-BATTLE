// Draws the pictures the game reads: node tools/make_art.mjs ../asset-naker/gergasi
// A pixel of the sheet does not hold a colour. Red is a step on a ramp, green is a material, so light, land and
// regiment decide the colour later. The soldiers are drawn here. The plants, ramps and noise come from the game Gergasi,
// a folder of the repository asset-naker: give its place as the first argument.
import { createRequire } from "node:module";
import { deflateSync, crc32 } from "node:zlib";
import { existsSync, writeFileSync } from "node:fs";
import { resolve } from "node:path";
const require = createRequire(import.meta.url), here = new URL("../art/", import.meta.url);
const gergasi = resolve(process.argv[2] ?? "../gergasi");
if (!existsSync(`${gergasi}/js/palettes.js`)) {
  console.error(`No Gergasi in ${gergasi}. Usage: node tools/make_art.mjs <folder of gergasi>`);
  process.exit(1);
}
for (const f of ["math", "palettes", "sprites"]) require(`${gergasi}/js/${f}.js`);
const G = globalThis.Gergasi, { MAT } = G, W = 512, H = 512, CELL = 20;

const png = (name, w, h, pixels) => {
  const rows = Buffer.alloc(h * (w * 4 + 1));
  for (let y = 0; y < h; y++) Buffer.from(pixels.buffer, pixels.byteOffset + y * w * 4, w * 4).copy(rows, y * (w * 4 + 1) + 1);
  const chunk = (type, data) => {
    const body = Buffer.concat([Buffer.from(type), data]), out = Buffer.alloc(body.length + 8);
    out.writeUInt32BE(data.length); body.copy(out, 4); out.writeUInt32BE(crc32(body), body.length + 4);
    return out;
  };
  const head = Buffer.alloc(13); head.writeUInt32BE(w); head.writeUInt32BE(h, 4); head.set([8, 6, 0, 0, 0], 8);
  writeFileSync(new URL(name, here), Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk("IHDR", head), chunk("IDAT", deflateSync(rows, { level: 9 })), chunk("IEND", Buffer.alloc(0))]));
};

const sheet = new Uint8Array(W * H * 4);
const put = (x, y, mat, step) => sheet.set([Math.max(0, Math.min(7, Math.round(step))) * 32 + 16, mat * 8 + 4, 0, 255], (y * W + x) * 4);

// ---- soldiers: one row for each kind, 9 pictures from the front, then 9 from the back ----
const FRAMES = ["stand", "walk1", "walk2", "walk3", "walk4", "ready", "strike", "after", "fall"];
const KINDS = ["spear", "sword", "archer", "crew", "standard", "rider", "hammer", "warden", ...Array(5).fill(null), "bowrider", "caller"]; // rows 8 to 12 hold the plants // the order is `sprite_row` in a RegimentDef
// step 1 of ink is the outline: the shader recolours it when the regiment is selected
const outline = (mat, dot) => {
  const has = (i, j) => i >= 0 && j >= 0 && i < CELL && j < CELL && mat[j * CELL + i] !== 255, edge = [];
  for (let j = 0; j < CELL; j++) for (let i = 0; i < CELL; i++) if (!has(i, j) && (has(i - 1, j) || has(i + 1, j) || has(i, j - 1) || has(i, j + 1))) edge.push([i, j]);
  for (const [i, j] of edge) dot(i, j, "ink", 1);
};
const rider = (dot, box, line, frame, back, bow) => { // a horse from the side, whichever way it goes, and a man with a lance
  const cloth = "amber";
  if (frame === "fall") {
    box(3, 13, 11, 4, "wood", 4); box(3, 13, 11, 1, "wood", 6); line(13, 14, 17, 12, "wood", 5); line(5, 12, 3, 9, "wood", 3); line(11, 12, 13, 9, "wood", 3);
    box(6, 9, 5, 3, cloth, 5); box(4, 8, 3, 3, "skin", 5); return;
  }
  const n = { walk1: 0, walk2: 1, walk3: 2, walk4: 3 }[frame], up = n === 1 || n === 3 ? 1 : 0, strike = frame === "strike" || frame === "after", ready = frame === "ready";
  const swing = n === undefined ? [0, 0, 0, 0] : [[-2, 1, -1, 2], [0, 0, 0, 0], [2, -1, 1, -2], [0, 0, 0, 0]][n], b = 10 - up;
  [5, 7, 12, 14].forEach((x, k) => line(x, b + 4, x + swing[k], 18, "wood", k % 2 ? 2 : 4));
  box(4, b, 11, 4, "wood", 4); box(4, b, 11, 1, "wood", 6); box(4, b + 3, 11, 1, "wood", 3); line(3, b + 1, 2, b + 5, "ink", 4);
  line(14, b, 16, b - 4, "wood", 5); line(15, b + 1, 17, b - 3, "wood", 4); box(16, b - 5, 3, 2, "wood", 5); line(13, b - 1, 15, b - 5, "ink", 4);
  box(6, b, 5, 3, cloth, 4); box(6, b, 5, 1, cloth, 6); // the cloth under the saddle
  box(7, b - 5, 4, 5, cloth, 5); box(7, b - 5, 1, 4, cloth, 7); box(10, b - 4, 1, 4, cloth, 3); box(8, b, 2, 3, "ink", 4);
  box(7, b - 8, 4, 3, "skin", 5); box(7, b - 9, 4, 2, "metal", 6); box(10, b - 9, 1, 2, "metal", 4); dot(8, b - 10, "metal", 7);
  if (back) { box(7, b - 7, 4, 2, "metal", 4); box(6, b - 5, 4, 5, cloth, 4); } else dot(10, b - 6, "ink", 0);
  if (bow) { // a short bow instead of the lance
    const at = ready || strike ? 0 : 2;
    for (let i = -4; i <= 4; i++) dot(14 - Math.abs(i) * 0.5, b - 4 + i + at, "gold", 5);
    line(10, b - 4, 13, b - 4 + at, cloth, 6); if (ready) line(8, b - 4, 15, b - 4, "bone", 7);
  }
  else if (strike) { line(8, b - 2, 18, b - 1, "wood", 6); dot(19, b - 1, "metal", 7); }
  else if (ready) { line(6, b - 1, 16, b - 6, "wood", 6); dot(17, b - 7, "metal", 7); }
  else { line(12, b - 9, 11, b + 1, "wood", 6); dot(12, b - 10, "metal", 7); }
};
const soldier = (kind, frame, back) => {
  const mat = new Uint8Array(CELL * CELL).fill(255), step = new Uint8Array(CELL * CELL);
  const dot = (x, y, m, s) => { x = Math.round(x); y = Math.round(y); if (x >= 0 && y >= 0 && x < CELL && y < CELL) { mat[y * CELL + x] = MAT[m]; step[y * CELL + x] = s; } };
  const box = (x, y, w, h, m, s) => { for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) dot(x + i, y + j, m, s); };
  const line = (x0, y0, x1, y1, m, s) => { const n = Math.max(1, Math.round(Math.max(Math.abs(x1 - x0), Math.abs(y1 - y0)))); for (let i = 0; i <= n; i++) dot(x0 + (x1 - x0) * i / n, y0 + (y1 - y0) * i / n, m, s); };
  if (kind === "rider" || kind === "bowrider") { rider(dot, box, line, frame, back, kind === "bowrider"); outline(mat, dot); return { mat, step }; }
  const walk = { walk1: [2, -1], walk2: [1, 0], walk3: [-1, 2], walk4: [0, 1] }[frame] || [0, 0], fall = frame === "fall", ready = frame === "ready", strike = frame === "strike";
  const bob = frame === "walk2" || frame === "walk4" ? 1 : 0, x = 8 + (strike ? 1 : ready ? -1 : 0), y = 7 - bob, cloth = "amber"; // "amber" stands for the colour of the regiment
  const weapon = () => {
    if (kind === "spear") {
      if (strike || frame === "after") { line(x - 2, y + 5, x + 9, y + 3, "wood", 5); box(x + 9, y + 2, 2, 2, "metal", 7); }
      else if (ready) { line(x - 5, y + 6, x + 6, y + 2, "wood", 5); box(x + 6, y + 1, 2, 2, "metal", 7); }
      else { line(x + 6, y - 5, x + 5, y + 10, "wood", 5); box(x + 6, y - 7, 1, 3, "metal", 7); }
    } else if (kind === "sword") {
      if (strike) { line(x + 5, y + 5, x + 10, y + 5, "metal", 7); line(x + 5, y + 6, x + 9, y + 6, "metal", 5); dot(x + 5, y + 4, "gold", 5); dot(x + 5, y + 7, "gold", 5); }
      else if (ready) { line(x + 5, y + 2, x + 8, y - 5, "metal", 7); line(x + 6, y + 2, x + 9, y - 4, "metal", 5); dot(x + 5, y + 3, "gold", 5); }
      else { line(x + 6, y + 5, x + 9, y - 1, "metal", 6); dot(x + 5, y + 5, "gold", 5); dot(x + 7, y + 6, "gold", 5); }
    } else if (kind === "archer") {
      const up = ready || strike ? -3 : 0;
      for (let i = -4; i <= 4; i++) dot(x + 7 - Math.abs(i) * 0.6, y + 4 + up + i, "wood", 6);
      if (ready) { line(x + 2, y + 2, x + 8, y - 1, "bone", 6); line(x + 3, y - 2, x + 2, y + 4, "bone", 4); }
    } else if (kind === "hammer") {
      if (strike) { line(x + 4, y + 5, x + 9, y + 7, "wood", 5); box(x + 8, y + 5, 4, 5, "metal", 6); box(x + 8, y + 5, 1, 5, "metal", 7); }
      else if (ready) { line(x + 5, y + 4, x + 3, y - 4, "wood", 5); box(x + 1, y - 7, 6, 4, "metal", 6); box(x + 1, y - 7, 6, 1, "metal", 7); }
      else { line(x + 6, y - 2, x + 6, y + 10, "wood", 5); box(x + 4, y - 5, 5, 4, "metal", 6); box(x + 4, y - 5, 5, 1, "metal", 7); }
    } else if (kind === "warden") { // a long spear of living wood
      if (strike || frame === "after") { line(x - 2, y + 5, x + 10, y + 3, "wood", 6); dot(x + 11, y + 3, "bone", 7); dot(x + 10, y + 2, "bone", 7); }
      else if (ready) { line(x - 5, y + 6, x + 8, y + 1, "wood", 6); dot(x + 9, y, "bone", 7); }
      else { line(x + 6, y - 5, x + 5, y + 10, "wood", 6); line(x + 6, y - 7, x + 6, y - 5, "bone", 7); dot(x + 7, y - 4, "leaf", 6); }
    } else if (kind === "caller") { // a staff with a small star
      const up = ready || strike ? -3 : 0;
      line(x + 7, y - 2 + up, x + 6, y + 10, "wood", 5); box(x + 6, y - 5 + up, 3, 3, "magic", ready || strike ? 7 : 5); if (ready || strike) { dot(x + 7, y - 6 + up, "magic", 6); dot(x + 5, y - 4 + up, "magic", 6); dot(x + 9, y - 4 + up, "magic", 6); }
    } else if (kind === "standard") { // a tall pole with the colours of the army
      const lean = strike ? 1 : 0;
      line(x + 6 + lean, y - 6, x + 5, y + 11, "wood", 5); dot(x + 6 + lean, y - 6, "gold", 7);
      const wave = bob; box(x + 7 + lean, y - 5 + wave, 4 - lean, 5, cloth, 5); box(x + 7 + lean, y - 5 + wave, 4 - lean, 1, cloth, 7); dot(x + 8 + lean, y - 3 + wave, "gold", 7);
    } else { const up = ready ? -4 : 0; line(x + 6, y + 7 + up, x + 7, y + 1 + up, "wood", 5); box(x + 6, y - 1 + up, 4, 2, "metal", 5); }
  };
  if (back) weapon();
  if (fall) { line(x, y + 7, x - 3, y + 11, "ink", 4); line(x + 4, y + 7, x + 7, y + 10, "ink", 4); }
  else { box(x + walk[0] * 0.5, y + 8, 2, 4 - Math.max(0, -walk[1]) + bob, "ink", 4); box(x + 3 - walk[0] * 0.5, y + 8, 2, 4 - Math.max(0, walk[1] - 1) + bob, "ink", 3); }
  box(x - 1, y + 3, 7, 5, cloth, 4); box(x - 1, y + 3, 2, 4, cloth, 6); box(x + 4, y + 4, 2, 4, cloth, 3); box(x - 1, y + 7, 7, 1, "ink", 3);
  if (kind === "spear") { // a tall shield in the colour of the regiment
    box(x - 2, y + 3, 2, 2, "metal", 6); box(x + 5, y + 3, 2, 2, "metal", 5);
    if (back) box(x, y + 4, 5, 6, cloth, 3); else if (!fall) { box(x - 4, y + 2, 4, 8, cloth, 5); box(x - 4, y + 2, 1, 8, cloth, 7); box(x - 4, y + 2, 4, 1, "metal", 6); line(x - 2, y + 3, x - 2, y + 9, "bone", 6); }
  }
  if (kind === "sword" || kind === "standard") { // mail, a cape and a round shield
    box(x - 1, y + 3, 7, 2, "metal", 5); box(x - 2, y + 3, 2, 2, "metal", 7);
    if (back) box(x - 1, y + 4, 7, 6, cloth, 4); else if (!fall) { box(x - 4, y + 4, 4, 4, cloth, 5); box(x - 3, y + 3, 2, 6, cloth, 6); dot(x - 3, y + 5, "gold", 7); dot(x - 2, y + 6, "gold", 5); }
  }
  if (kind === "hammer") { box(x - 2, y + 3, 9, 5, "metal", 4); box(x - 2, y + 3, 2, 5, "metal", 6); box(x + 1, y + 4, 3, 6, cloth, 5); box(x - 3, y + 2, 3, 3, "metal", 6); box(x + 5, y + 2, 3, 3, "metal", 5); if (back) box(x, y + 4, 5, 5, cloth, 4); }
  if (kind === "warden") { box(x - 2, y + 3, 8, 7, cloth, 4); box(x - 2, y + 3, 2, 7, cloth, 6); box(x + 4, y + 5, 2, 5, cloth, 3); box(x + 1, y + 4, 2, 6, "wood", 5); if (back) box(x - 1, y + 3, 7, 8, cloth, 3); }
  if (kind === "caller") { box(x - 2, y + 3, 8, 8, cloth, 4); box(x - 2, y + 3, 2, 8, cloth, 6); box(x + 4, y + 5, 2, 6, cloth, 3); if (!back) box(x + 1, y + 4, 2, 7, "bone", 6); box(x - 1, y + 3, 7, 1, "gold", 5); }
  if (kind === "archer") { box(x - 1, y + 4, 7, 5, "wood", 4); box(x - 1, y + 4, 2, 4, "wood", 6); box(x + 4, y + 5, 2, 3, "wood", 3); box(x - 1, y + 3, 7, 1, cloth, 4); } // a leather coat, so a block of archers is no wall
  if (kind === "archer" && back) { line(x, y + 3, x + 3, y + 8, "wood", 3); box(x - 1, y + 1, 2, 3, "bone", 5); }
  if (kind === "crew") box(x, y + 4, 4, 5, "wood", 4); // a leather apron
  if (fall) { line(x - 1, y + 4, x - 4, y + 1, cloth, 5); line(x + 5, y + 4, x + 8, y + 1, cloth, 5); }
  box(x, y - 1, 5, 4, "skin", 5); box(x + 3, y, 2, 3, "skin", 3);
  if (!back) { dot(x + 2, y + 1, "ink", 0); dot(x + 4, y + 1, "ink", 0); }
  if (kind === "spear") { box(x, y - 2, 5, 2, "metal", 6); box(x + 3, y - 2, 2, 2, "metal", 4); dot(x + 2, y - 3, "metal", 7); if (back) box(x, y - 1, 5, 3, "metal", 4); }
  if (kind === "standard") { box(x, y - 2, 5, 2, "gold", 6); box(x + 3, y - 2, 2, 2, "gold", 4); if (back) box(x, y - 1, 5, 3, "gold", 4); }
  if (kind === "sword") { box(x, y - 2, 5, 2, "metal", 6); box(x + 3, y - 2, 2, 2, "metal", 4); box(x + 1, y - 5, 3, 3, cloth, 6); box(x, y - 4, 1, 3, cloth, 5); if (back) box(x, y - 1, 5, 3, "metal", 4); }
  if (kind === "archer") { box(x - 1, y - 2, 6, 2, cloth, 5); box(x - 1, y, 1, 3, cloth, 4); if (back) box(x - 1, y - 1, 6, 4, cloth, 4); }
  if (kind === "hammer") { box(x, y - 3, 5, 3, "metal", 5); box(x, y - 3, 2, 3, "metal", 7); box(x + 2, y - 4, 1, 4, "gold", 6); if (back) box(x, y - 1, 5, 3, "metal", 4); else box(x, y + 1, 5, 2, "wood", 6); }
  if (kind === "warden") { box(x - 1, y - 2, 7, 2, cloth, 5); box(x - 1, y, 1, 3, cloth, 5); box(x + 5, y, 1, 3, cloth, 3); if (back) box(x - 1, y - 1, 7, 4, cloth, 4); dot(x - 1, y - 3, "bone", 6); dot(x - 2, y - 4, "bone", 6); dot(x + 5, y - 3, "bone", 5); dot(x + 6, y - 4, "bone", 5); }
  if (kind === "caller") { box(x - 1, y - 2, 7, 2, cloth, 5); box(x + 1, y - 3, 3, 1, cloth, 6); box(x - 1, y, 1, 3, cloth, 5); if (back) box(x - 1, y - 1, 7, 4, cloth, 4); else box(x, y, 5, 3, "gold", 6); if (!back) { dot(x + 1, y + 1, "ink", 0); dot(x + 3, y + 1, "ink", 0); } }
  if (kind === "crew") { box(x, y - 2, 5, 1, cloth, 6); if (back) box(x, y - 1, 5, 2, "wood", 2); }
  if (!back && !fall) weapon();
  outline(mat, dot);
  return { mat, step };
};
KINDS.forEach((kind, row) => kind && [false, true].forEach((back, side) => FRAMES.forEach((frame, n) => {
  const { mat, step } = soldier(kind, frame, back);
  for (let j = 0; j < CELL; j++) for (let i = 0; i < CELL; i++) if (mat[j * CELL + i] !== 255) put((side * 9 + n) * CELL + i, row * CELL + j, mat[j * CELL + i], step[j * CELL + i]);
})));

// ---- plants: cells of 56 x 80 from line 160, grass: cells of 16 x 8 from line 240. All stand on the last line of their cell ----
const { pixels, place } = G.makeSheet();
const copy = ([sx, sy, w, h], x, y, cw, ch) => { for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) { const k = ((sy + j) * G.SHEET + sx + i) * 4; if (pixels[k + 3]) sheet.set(pixels.subarray(k, k + 4), ((y + ch - h + j) * W + x + ((cw - w) >> 1) + i) * 4); } };
["pine", "round", "birch"].forEach((kind, k) => [0, 1, 2].forEach(look => copy(place.plant[kind][look], (k * 3 + look) * 56, 160, 56, 80)));
[...place.tuft, ...place.flower.slice(0, 2)].forEach((at, i) => copy(at, i * 16, 240, 16, 8));
png("sheet.png", W, H, sheet);
png("noise.png", G.NOISE_SIZE, G.NOISE_SIZE, G.noisePicture());
// three dyes that no land has: jade, saffron and night. They follow the materials of Gergasi, see Ramp in art/ramp.gd
const DYES = ["18403f 26655a 3f9471 6dc08a 9ee3a6 c9f5c3 e8ffdf ffffff", "4a1d1c 853a1d bd661f e8951f fbbb34 ffd964 fff0a6 fffbe0", "10143c 1c2766 2c4099 4263c9 6a8fe8 9cbcf8 cfe2ff ffffff"];
for (const land in G.LANDS) {
  const ramps = G.palettePicture(land);
  DYES.forEach((dye, k) => dye.split(" ").forEach((c, i) => ramps.set([parseInt(c.slice(0, 2), 16), parseInt(c.slice(2, 4), 16), parseInt(c.slice(4, 6), 16), 255], ((29 + k) * 8 + i) * 4)));
  png(`ramps_${land}.png`, 8, 32, ramps);
}
console.log("materials:", G.MATERIALS.join(" "));
