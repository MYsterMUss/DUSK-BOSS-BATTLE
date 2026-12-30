// Draws the heroes: node tools/make_heroes.mjs
// art/hero_portraits.png: large pictures for the choice, 96 x 112 each, in plain colours.
// art/hero_sprites.png:   small ones for the field, 32 x 32 each, 9 pictures from the front and 9 from the back in each row.
//                         Like art/sheet.png they hold materials and steps, so light, land and cloth colour them later.
import { deflateSync, crc32 } from "node:zlib";
import { writeFileSync } from "node:fs";
const here = new URL("../art/", import.meta.url);

const png = (name, w, h, pixels) => {
  const rows = Buffer.alloc(h * (w * 4 + 1));
  for (let y = 0; y < h; y++) Buffer.from(pixels.buffer, pixels.byteOffset + y * w * 4, w * 4).copy(rows, y * (w * 4 + 1) + 1);
  const chunk = (type, data) => { const body = Buffer.concat([Buffer.from(type), data]), out = Buffer.alloc(body.length + 8); out.writeUInt32BE(data.length); body.copy(out, 4); out.writeUInt32BE(crc32(body), body.length + 4); return out; };
  const head = Buffer.alloc(13); head.writeUInt32BE(w); head.writeUInt32BE(h, 4); head.set([8, 6, 0, 0, 0], 8);
  writeFileSync(new URL(name, here), Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk("IHDR", head), chunk("IDAT", deflateSync(rows, { level: 9 })), chunk("IEND", Buffer.alloc(0))]));
};

// ---------------------------------------------------------------- portraits
const PW = 96, PH = 112;
const hex = (...list) => list.map(h => [parseInt(h.slice(0, 2), 16), parseInt(h.slice(2, 4), 16), parseInt(h.slice(4, 6), 16)]);
// each ramp runs from deep shadow to highlight; the light is a low sun on the right, so highlights are warm and shadows violet
const R = {
  iron: hex("1a1626", "2c2739", "464155", "6b6577", "9a909a", "d3c1b4", "fff0d2"),
  crimson: hex("2a0d1f", "4d1428", "7c1d2e", "ad2e30", "d8523a", "f58a55", "ffc687"),
  gold: hex("3a1c1c", "6b3420", "a35a24", "d58a2e", "f3b64a", "ffdf86", "fff6cf"),
  skin: hex("3b1a2a", "6b3136", "9c5344", "c97c5a", "e8a679", "ffcfa0", "ffe9c8"),
  dark: hex("150f1f", "241a30", "382742", "523655", "74496a", "9a6a80", "c4949a"),
  beard: hex("35101a", "5e1c1b", "95341d", "c9571f", "ee8431", "ffb558", "ffdc92"),
  leather: hex("1f1220", "3a2028", "5c3530", "845039", "ad7447", "d4a062", "f3cf93"),
  saffron: hex("421a1f", "78331f", "b35a1e", "e0871f", "f8b433", "ffd766", "fff2b0"),
  horse: hex("1e1019", "3a1c22", "5d2f2b", "864832", "b06a40", "d79658", "f4c88a"),
  white: hex("3d3450", "655a78", "9188a0", "bdb2bd", "e2d6d2", "f9eee0", "ffffff"),
  moss: hex("10191f", "1b2d2c", "2b4736", "43673f", "688c4a", "98b45c", "d4dc86"),
  mint: hex("12302f", "1f5247", "36805f", "5fb27c", "93dba0", "c6f6c6", "f4ffe8"),
  bark: hex("1b1220", "33222b", "513838", "755546", "9b7759", "c5a077", "ecd0a4"),
  night: hex("0e0c22", "181739", "262858", "39417f", "5564ab", "8493d4", "c3cff5"),
  star: hex("20325c", "2f5b8c", "4c90b8", "7fc6d9", "b4ecec", "e2fff6", "ffffff"),
  ember: hex("4a0f1a", "8c1f1c", "d3401d", "ff7a26", "ffb03c", "ffe07a", "fffbe0"),
};
const bayer = (x, y) => { const n = (x & 3) ^ (y & 3); return ((((n & 1) << 3) | ((y & 1) << 2) | (n & 2) | ((y & 2) >> 1)) + 0.5) / 16 - 0.5; };
let salt = 1;
const rnd = () => { salt = (salt * 16807) % 2147483647; return salt / 2147483647; };
const hash = (x, y) => { const s = Math.sin(x * 127.1 + y * 311.7) * 43758.5453; return s - Math.floor(s); };

class Layer {
  constructor() { this.c = new Array(PW * PH).fill(null); }
  set(x, y, c) { x = Math.round(x); y = Math.round(y); if (x >= 0 && y >= 0 && x < PW && y < PH) this.c[y * PW + x] = c; }
  get(x, y) { return x >= 0 && y >= 0 && x < PW && y < PH ? this.c[y * PW + x] : null; }
  tone(x, y, ramp, s) { const r = R[ramp]; this.set(x, y, r[Math.max(0, Math.min(r.length - 1, Math.floor(s + bayer(x, y) * 0.8 + 0.5)))]); }
  // a filled outline. base: middle step, gain: how much the light from the right and above changes it, grain: roughness
  poly(points, ramp, { base = 3, gain = 1.7, grain = 0, folds = 0, down = 0.6 } = {}) {
    const xs = points.map(p => p[0]), ys = points.map(p => p[1]), x0 = Math.min(...xs), x1 = Math.max(...xs), y0 = Math.min(...ys), y1 = Math.max(...ys);
    for (let y = Math.floor(y0); y <= y1; y++) for (let x = Math.floor(x0); x <= x1; x++) {
      let inside = false;
      for (let i = 0, j = points.length - 1; i < points.length; j = i++) { const [ax, ay] = points[i], [bx, by] = points[j]; if ((ay > y + 0.5) !== (by > y + 0.5) && x + 0.5 < (bx - ax) * (y + 0.5 - ay) / (by - ay) + ax) inside = !inside; }
      if (!inside) continue;
      const u = (x - (x0 + x1) / 2) / Math.max(1, (x1 - x0) / 2), v = (y - (y0 + y1) / 2) / Math.max(1, (y1 - y0) / 2);
      this.tone(x, y, ramp, base + gain * (u * 0.85 - v * down) + grain * (hash(x, y) - 0.5) * 2 + folds * Math.sin(u * 9 + v * 2.2 + Math.sin(v * 3) * 1.2));
    }
    return this;
  }
  ball(cx, cy, rx, ry, ramp, { base = 3, gain = 2.4, grain = 0 } = {}) {
    for (let y = Math.floor(cy - ry); y <= cy + ry; y++) for (let x = Math.floor(cx - rx); x <= cx + rx; x++) {
      const u = (x - cx) / rx, v = (y - cy) / ry, d = u * u + v * v;
      if (d <= 1) this.tone(x, y, ramp, base + gain * (u * 0.7 - v * 0.65) + (1 - d) * 0.5 + grain * (hash(x, y) - 0.5) * 2);
    }
    return this;
  }
  // an arm, a leg, a pole: round across its length
  limb(x0, y0, w0, x1, y1, w1, ramp, { base = 3, gain = 1.9, grain = 0 } = {}) {
    const dx = x1 - x0, dy = y1 - y0, long = Math.hypot(dx, dy) || 1, nx = -dy / long, ny = dx / long, m = Math.max(w0, w1);
    for (let y = Math.floor(Math.min(y0, y1) - m); y <= Math.max(y0, y1) + m; y++) for (let x = Math.floor(Math.min(x0, x1) - m); x <= Math.max(x0, x1) + m; x++) {
      const t = Math.max(0, Math.min(1, ((x - x0) * dx + (y - y0) * dy) / (long * long))), px = x - x0 - dx * t, py = y - y0 - dy * t, w = (w0 + (w1 - w0) * t) / 2, d = Math.hypot(px, py);
      if (d > w) continue;
      const side = (px * nx + py * ny) / Math.max(w, 0.5), to = nx * 0.75 - ny * 0.65;
      this.tone(x, y, ramp, base + gain * side * Math.sign(to || 1) * Math.min(1, Math.abs(to) * 1.4) + grain * (hash(x, y) - 0.5) * 2);
    }
    return this;
  }
  line(points, ramp, step) { for (let i = 1; i < points.length; i++) { const [a, b] = points[i - 1], [c, d] = points[i], n = Math.max(1, Math.ceil(Math.max(Math.abs(c - a), Math.abs(d - b)))); for (let k = 0; k <= n; k++) this.set(a + (c - a) * k / n, b + (d - b) * k / n, R[ramp][step]); } return this; }
  ring(cx, cy, r, ramp, step, { from = 0, to = Math.PI * 2, wide = 1, squash = 1 } = {}) { for (let a = from; a < to; a += 0.5 / r) for (let w = 0; w < wide; w++) this.set(cx + Math.cos(a) * (r + w), cy + Math.sin(a) * (r + w) * squash, R[ramp][step]); return this; }
  dots(list, ramp, step) { for (const [x, y] of list) this.set(x, y, R[ramp][step]); return this; }
  // lay it over a picture: dark outline all around, and a rim of sunlight on the right edges
  onto(pic, { rim = "gold", ink = [16, 11, 24], glow = 5 } = {}) {
    for (let y = 0; y < PH; y++) for (let x = 0; x < PW; x++) {
      const c = this.get(x, y);
      if (c) { const edge = rim && !this.get(x + 1, y) && this.get(x - 1, y) && this.get(x - 2, y); pic.set(x, y, edge && c[0] + c[1] + c[2] < 640 ? R[rim][glow].map((v, i) => Math.round(v * 0.62 + c[i] * 0.38)) : c); }
      else if (this.get(x - 1, y) || this.get(x + 1, y) || this.get(x, y - 1) || this.get(x, y + 1)) pic.set(x, y, ink);
    }
  }
}
const sky = (pic, colours, from = 0, to = PH) => { for (let y = from; y < to; y++) for (let x = 0; x < PW; x++) { const t = (y - from) / (to - from) * colours.length + bayer(x, y) * 1.1; pic.set(x, y, colours[Math.max(0, Math.min(colours.length - 1, Math.floor(t)))]); } };
const glow = (pic, cx, cy, r, colour, strong = 0.8) => { for (let y = Math.floor(cy - r); y <= cy + r; y++) for (let x = Math.floor(cx - r); x <= cx + r; x++) { const c = pic.get(x, y), d = Math.hypot(x - cx, y - cy) / r; if (c && d < 1 && (1 - d) * strong > bayer(x, y) * 0.9 + 0.12) pic.set(x, y, c.map((v, i) => Math.round(v + (colour[i] - v) * Math.min(1, (1 - d) * strong + 0.12)))); } };

const brannoc = pic => {
  sky(pic, hex("120c1c", "1c1226", "2b1729", "43202b", "652c2b", "8a3a2a"));
  // the mouth of the furnace behind him
  const f = new Layer();
  f.poly([[14, 104], [14, 44], [24, 26], [48, 18], [72, 26], [82, 44], [82, 104]], "dark", { base: 1.6, gain: 0.8, grain: 0.5 });
  f.onto(pic, { rim: null });
  for (let y = 34; y < 104; y++) for (let x = 22; x < 75; x++) { const top = 34 + Math.pow((x - 48) / 27, 2) * 16; if (y > top) pic.tone(x, y, "ember", 1.2 + (y - 40) / 17 + Math.sin(x * 0.7 + y * 0.25) * 0.5 - Math.abs(x - 48) / 26); }
  for (let k = 0; k < 46; k++) pic.set(6 + rnd() * 84, 6 + rnd() * 90, R.ember[3 + Math.floor(rnd() * 4)]);
  for (const x of [6, 90]) for (let y = 0; y < 60; y++) if (y % 6 < 4) { pic.set(x - (y % 6 === 0 || y % 6 === 3 ? 0 : 1), y, R.iron[3]); pic.set(x + (y % 6 === 0 || y % 6 === 3 ? 0 : 1), y, R.iron[2]); }
  const b = new Layer(); // chimneys on his back
  b.limb(31, 44, 9, 27, 14, 7, "iron", { base: 2.3 }).limb(66, 44, 9, 70, 14, 7, "iron", { base: 2.3 });
  b.poly([[22, 15], [32, 15], [31, 10], [23, 10]], "gold", { base: 2.6 }).poly([[65, 15], [75, 15], [74, 10], [66, 10]], "gold", { base: 2.8 });
  b.onto(pic);
  for (const [cx, k0] of [[27, 0], [70, 3]]) for (let k = 0; k < 7; k++) { const x = cx + Math.sin(k + k0) * 3, y = 8 - k * 2.2; pic.set(x, y, R.ember[Math.max(1, 5 - k)]); pic.set(x + 1, y, R.ember[Math.max(0, 4 - k)]); }
  const p = new Layer();
  p.limb(38, 82, 14, 34, 100, 13, "iron", { base: 2.4 }).limb(58, 82, 14, 62, 100, 13, "iron", { base: 2.9 }); // legs
  p.poly([[25, 106], [43, 106], [42, 97], [29, 97]], "iron", { base: 2.6 }).poly([[53, 106], [72, 106], [68, 97], [55, 97]], "iron", { base: 3.1 });
  p.poly([[27, 78], [69, 78], [74, 92], [60, 95], [48, 92], [36, 95], [22, 92]], "iron", { base: 2.9, gain: 1.6 }); // skirt of plates
  p.line([[36, 79], [33, 93]], "iron", 1).line([[60, 79], [63, 93]], "iron", 1);
  p.poly([[25, 47], [71, 47], [69, 80], [27, 80]], "iron", { base: 3, gain: 2, down: 0.8 }); // the barrel of his chest
  p.poly([[40, 50], [56, 50], [58, 98], [48, 103], [38, 98]], "crimson", { base: 3, gain: 1.5, folds: 0.5 }); // tabard
  p.line([[40, 50], [38, 98], [48, 103], [58, 98], [56, 50]], "gold", 4);
  p.poly([[48, 66], [54, 73], [50, 73], [50, 82], [46, 82], [46, 73], [42, 73]], "gold", { base: 4.4 }); // a hammer on it
  p.poly([[27, 76], [69, 76], [69, 81], [27, 81]], "leather", { base: 3 }).poly([[44, 75], [52, 75], [52, 82], [44, 82]], "gold", { base: 4 });
  p.limb(24, 54, 13, 16, 70, 12, "iron", { base: 2.4 }).limb(16, 70, 12, 24, 82, 11, "leather", { base: 2.8 }).ball(26, 83, 6, 5.5, "skin", { base: 2.8 }); // left arm
  p.limb(73, 54, 13, 81, 66, 12, "iron", { base: 3.3 });
  p.ball(24, 50, 12, 10, "iron", { base: 2.8, gain: 2.6 }).ball(73, 50, 12, 10, "iron", { base: 3.5, gain: 2.6 }); // shoulders
  p.ring(24, 50, 11, "gold", 3, { from: 0.2, to: 3.0, squash: 0.85 }).ring(73, 50, 11, "gold", 4, { from: 0.2, to: 3.0, squash: 0.85 });
  for (const [x, y] of [[17, 47], [24, 43], [31, 47], [66, 47], [73, 43], [80, 47]]) p.ball(x, y, 1.6, 1.6, "gold", { base: 4 });
  p.poly([[37, 34], [59, 34], [64, 46], [60, 60], [53, 70], [48, 73], [43, 70], [36, 60], [32, 46]], "beard", { base: 3, gain: 1.7, folds: 1.2 }); // beard
  p.line([[42, 46], [41, 62]], "beard", 1).line([[54, 46], [54, 63]], "beard", 1).poly([[45, 66], [51, 66], [50, 71], [46, 71]], "gold", { base: 4 });
  p.ball(48, 33, 10, 9, "skin", { base: 3.2, gain: 1.8 });
  p.poly([[38, 37], [58, 37], [60, 43], [54, 42], [48, 45], [42, 42], [36, 43]], "beard", { base: 3.8, gain: 1.4 }); // moustache
  p.ball(48.5, 36, 3, 2.6, "skin", { base: 4 });
  p.poly([[36, 32], [60, 32], [60, 25], [55, 17], [48, 14], [41, 17], [36, 25]], "iron", { base: 3.4, gain: 2.2 }); // helm
  p.poly([[36, 29], [60, 29], [60, 33], [36, 33]], "gold", { base: 3.6 }).poly([[46, 13], [50, 13], [51, 35], [45, 35]], "gold", { base: 4 });
  p.line([[40, 34], [44, 35]], "ember", 5).line([[52, 35], [56, 34]], "ember", 6).dots([[42, 35], [54, 35]], "ember", 6);
  p.onto(pic);
  const h = new Layer(); // the hammer, head down
  h.limb(84, 22, 4.4, 84, 96, 4.4, "leather", { base: 3.2 });
  for (let y = 28; y < 92; y += 6) h.line([[82, y + 2], [86, y]], "gold", 3);
  h.poly([[80, 24], [88, 24], [88, 18], [80, 18]], "gold", { base: 4 });
  h.poly([[69, 91], [95, 91], [95, 107], [69, 107]], "iron", { base: 3, gain: 1.9 }).poly([[69, 89], [95, 89], [95, 92], [69, 92]], "gold", { base: 4 });
  h.line([[76, 96], [80, 103], [84, 96], [88, 103]], "ember", 5).line([[76, 97], [80, 104], [84, 97], [88, 104]], "ember", 3);
  h.onto(pic);
  const g = new Layer(); g.ball(83, 67, 6.5, 6, "leather", { base: 3.4 }).ball(83, 68, 4.4, 4, "skin", { base: 3.6 }); g.line([[80, 66], [86, 66]], "skin", 1).line([[80, 69], [86, 69]], "skin", 1); g.onto(pic);
  for (let x = 0; x < PW; x++) for (let y = 106; y < PH; y++) pic.tone(x, y, "dark", 1.4 + hash(x >> 2, y) * 0.9 - (y - 106) * 0.2);
  glow(pic, 82, 100, 16, [255, 122, 38], 0.34);
};

const sarnai = pic => {
  sky(pic, hex("241a4a", "402459", "6d2f63", "a4405f", "dc6350", "f9934c", "ffc364", "ffe29a"), 0, 84);
  for (let y = 0; y < 84; y++) for (let x = 0; x < PW; x++) { const d = Math.hypot(x - 60, y - 58); if (d < 25) pic.set(x, y, d < 22 + bayer(x, y) * 3 ? [255, 246, 208] : [255, 226, 148]); }
  for (let k = 0; k < 7; k++) { const y = 20 + k * 6 + hash(k, 3) * 4, x0 = hash(k, 1) * 60 - 10, w = 26 + hash(k, 2) * 34; for (let x = x0; x < x0 + w; x++) if (hash(Math.floor(x / 3), k) > 0.2) pic.set(x, y, [250, 160, 104]); }
  for (let x = 0; x < PW; x++) { const far = 78 - Math.abs(Math.sin(x * 0.05 + 1)) * 6 - Math.abs(Math.sin(x * 0.13)) * 3; for (let y = Math.floor(far); y < 90; y++) pic.set(x, y, y - far < 1.5 ? [180, 76, 84] : [110, 44, 74]); }
  for (let y = 86; y < PH; y++) for (let x = 0; x < PW; x++) pic.tone(x, y, "saffron", 2.4 - (y - 86) * 0.055 + Math.sin(x * 0.4 + y) * 0.35 + (hash(x, y) - 0.5) * 1.2);
  const cape = new Layer();
  cape.poly([[43, 40], [36, 38], [24, 34], [8, 38], [2, 48], [12, 47], [6, 57], [20, 53], [17, 62], [34, 58], [46, 56]], "saffron", { base: 2.6, gain: 1.4, folds: 1.1 }); cape.onto(pic);
  const h = new Layer();
  h.limb(24, 68, 6, 10, 70, 5, "dark", { base: 2.4 }).limb(10, 70, 6, 2, 84, 2, "dark", { base: 2.2 }).line([[20, 70], [6, 80]], "dark", 4); // tail
  h.limb(30, 80, 9, 20, 90, 6, "horse", { base: 2 }).limb(20, 90, 5, 27, 104, 4, "horse", { base: 1.8 }); // far legs
  h.limb(62, 78, 8, 78, 84, 6, "horse", { base: 2.2 }).limb(78, 84, 5, 73, 95, 4, "horse", { base: 2.2 });
  h.ball(45, 73, 26, 12.5, "horse", { base: 3, gain: 2.2 }).ball(28, 74, 12, 12, "horse", { base: 2.8, gain: 1.8 }).ball(64, 71, 11, 12, "horse", { base: 3.4, gain: 1.9 });
  h.limb(30, 82, 10, 30, 93, 6, "horse", { base: 2.7 }).limb(30, 93, 5, 19, 104, 4, "horse", { base: 2.6 }).limb(64, 80, 9, 74, 92, 6, "horse", { base: 3.4 }).limb(74, 92, 5, 66, 101, 4, "horse", { base: 3.2 }); // near legs
  h.poly([[16, 103], [22, 103], [22, 107], [15, 107]], "dark", { base: 2 }).poly([[24, 103], [30, 103], [30, 107], [24, 107]], "dark", { base: 1.8 }).poly([[63, 99], [69, 100], [68, 105], [62, 104]], "dark", { base: 2.4 }).poly([[71, 93], [76, 94], [75, 99], [70, 98]], "dark", { base: 2.2 });
  h.limb(64, 66, 15, 77, 46, 9, "horse", { base: 3.3, gain: 2 }).limb(76, 45, 9, 90, 55, 6, "horse", { base: 3.7, gain: 1.8 }); // neck and head
  h.poly([[73, 42], [75, 34], [78, 42]], "horse", { base: 3 }).poly([[77, 42], [80, 35], [81, 43]], "horse", { base: 3.6 }).dots([[80, 46], [81, 46]], "dark", 0).dots([[81, 45]], "gold", 6).dots([[90, 56], [91, 55]], "dark", 1);
  h.poly([[74, 38], [68, 44], [60, 54], [54, 64], [60, 63], [57, 70], [66, 62], [72, 52], [77, 44]], "dark", { base: 3, gain: 1.4, folds: 1.2 }); // mane
  h.line([[79, 41], [82, 52], [90, 52]], "gold", 4).line([[82, 52], [66, 60], [52, 60]], "gold", 3).ball(82, 52, 1.6, 1.6, "gold", { base: 5 });
  h.poly([[34, 62], [58, 62], [60, 78], [48, 83], [33, 78]], "crimson", { base: 2.9, gain: 1.6, folds: 0.4 }).line([[33, 78], [48, 83], [60, 78]], "gold", 4); // cloth
  for (let x = 35; x < 60; x += 4) h.line([[x, 80 + (x < 48 ? (x - 33) * 0.3 : (60 - x) * 0.35)], [x, 84 + (x < 48 ? (x - 33) * 0.3 : (60 - x) * 0.35)]], "gold", 3);
  h.onto(pic);
  const p = new Layer();
  p.limb(47, 60, 10, 57, 74, 8, "leather", { base: 3 }).limb(57, 74, 8, 54, 87, 6, "leather", { base: 2.6 }).poly([[51, 85], [62, 86], [62, 90], [51, 90]], "dark", { base: 3 }); // leg
  p.poly([[38, 41], [54, 40], [56, 52], [58, 66], [38, 67], [39, 53]], "saffron", { base: 3.3, gain: 1.9, folds: 0.5 }); // coat
  p.line([[51, 41], [45, 54], [44, 66]], "crimson", 3).line([[52, 41], [46, 54], [45, 66]], "gold", 5).poly([[38, 56], [57, 55], [57, 59], [38, 60]], "crimson", { base: 3.4 });
  p.limb(42, 44, 8, 34, 46, 6, "saffron", { base: 2.8 }).limb(34, 46, 6, 45, 41, 5, "saffron", { base: 3 }).ball(47, 40, 2.8, 2.6, "skin", { base: 3.6 }); // the arm that draws the bow
  p.limb(38, 34, 5, 28, 41, 4, "dark", { base: 2 }).limb(28, 41, 4, 20, 40, 3, "dark", { base: 2.2 }).ball(20, 40, 2, 2, "gold", { base: 4 }); // braid
  p.ball(47, 32, 7, 7.5, "skin", { base: 3.4, gain: 2 });
  p.poly([[39, 29], [55, 28], [56, 32], [39, 33]], "white", { base: 3.4, grain: 0.9 }).poly([[39, 29], [55, 28], [54, 22], [48, 19], [41, 22]], "night", { base: 3.4, gain: 1.9 }).poly([[45, 20], [51, 20], [49, 13], [47, 13]], "gold", { base: 4 }).line([[41, 26], [54, 25]], "gold", 5); // a cap with fur and a golden tip
  p.poly([[43, 24], [36, 17], [27, 14], [33, 20], [40, 27]], "crimson", { base: 3.6, gain: 1.5 }).line([[42, 24], [29, 15]], "crimson", 6); // and a feather
  p.poly([[39, 32], [43, 32], [43, 40], [40, 42]], "white", { base: 2.6, grain: 0.8 });
  p.line([[50, 33], [53, 33]], "dark", 0).dots([[51, 34], [52, 34]], "dark", 1).line([[49, 31], [53, 31]], "dark", 1).dots([[51, 38], [52, 38]], "crimson", 2);
  p.limb(52, 44, 7, 66, 41, 5, "saffron", { base: 3.8 }).ball(68, 41, 3, 2.8, "skin", { base: 4 }); // the arm that holds it
  p.onto(pic);
  const w = new Layer();
  const bow = [[62, 16], [67, 20], [70, 28], [69, 36], [69, 45], [70, 53], [66, 61], [61, 65]];
  for (let i = 1; i < bow.length; i++) w.limb(...bow[i - 1], 2.6, ...bow[i], 2.6, "leather", { base: 3.8 });
  w.onto(pic, { rim: null });
  for (const [a, b] of [[[62, 16], [47, 40]], [[47, 40], [61, 65]]]) { const n = 40; for (let k = 0; k <= n; k++) pic.set(a[0] + (b[0] - a[0]) * k / n, a[1] + (b[1] - a[1]) * k / n, R.white[5]); }
  for (let x = 47; x < 84; x++) pic.set(x, 40, R.white[x > 79 ? 6 : 4]);
  pic.set(82, 39, R.iron[6]); pic.set(82, 41, R.iron[4]); pic.set(48, 39, R.crimson[5]); pic.set(49, 41, R.crimson[4]); pic.set(50, 39, R.crimson[5]);
  for (let k = 0; k < 70; k++) { const x = rnd() * 60, y = 96 + rnd() * 14; pic.set(x, y, R.saffron[4 + Math.floor(rnd() * 3)]); }
  for (let k = 0; k < 26; k++) { const x = Math.floor(rnd() * PW), y = 104 + Math.floor(rnd() * 8), t = 3 + Math.floor(rnd() * 5); for (let j = 0; j < t; j++) pic.set(x + (j > 2 ? 1 : 0), y - j, R.saffron[j < 2 ? 2 : 4]); }
};

const maelis = pic => {
  sky(pic, hex("0b1420", "0f2029", "163331", "22503f", "3a6e4c", "6a9458", "a9b965"));
  for (let k = 0; k < 9; k++) { const x = k * 12 - 3 + hash(k, 5) * 7, w = 3 + hash(k, 6) * 5, far = k % 2; for (let y = 0; y < 100; y++) for (let i = 0; i < w; i++) pic.set(x + i + Math.sin(y * 0.07 + k) * 1.4, y, far ? [18, 46, 46] : [11, 25, 32]); }
  for (let y = 0; y < 104; y++) for (let x = 0; x < PW; x++) { const c = pic.get(x, y), beam = (x + y * 0.55 + 8) % 34; if (c && beam < 9 && bayer(x, y) > 0.05 + y / 260) pic.set(x, y, c.map((v, i) => Math.min(255, v + [46, 58, 30][i]))); }
  for (let x = 0; x < PW; x++) for (let y = 0; y < 15 + Math.abs(Math.sin(x * 0.23)) * 6 + Math.abs(Math.sin(x * 0.09 + 2)) * 8; y++) if (hash(x >> 1, y >> 1) > 0.18) pic.set(x, y, hash(x, y) > 0.75 ? [32, 74, 56] : [12, 32, 36]);
  const c = new Layer(); // the cloak
  c.poly([[48, 28], [58, 34], [68, 46], [73, 62], [77, 84], [84, 106], [72, 103], [64, 107], [52, 103], [42, 107], [32, 103], [22, 107], [12, 104], [20, 84], [24, 62], [29, 45], [38, 34]], "moss", { base: 2.6, gain: 1.9, folds: 0.7, grain: 0.35 });
  for (let k = 0; k < 95; k++) { const x = 18 + rnd() * 62, y = 46 + rnd() * 58; if (c.get(x, y) && c.get(x + 2, y + 1)) { const s = x > 50 ? 4 : 3; c.set(x, y, R.moss[s + 1]); c.set(x + 1, y, R.moss[s]); c.set(x, y + 1, R.moss[1]); } }
  c.onto(pic, { rim: "mint", glow: 4 });
  const p = new Layer();
  p.poly([[40, 46], [56, 46], [60, 74], [62, 104], [50, 106], [36, 104], [37, 74]], "bark", { base: 3.4, gain: 1.8, folds: 0.8 }); // the robe under it
  p.poly([[45, 48], [51, 48], [52, 104], [44, 104]], "white", { base: 3, gain: 1.2, folds: 0.4 });
  p.poly([[37, 70], [60, 70], [60, 74], [37, 74]], "leather", { base: 3.2 }).ball(48, 72, 3, 3, "mint", { base: 4 });
  for (const y of [80, 88, 96]) p.line([[45, y], [48, y + 3], [51, y]], "mint", 2);
  p.poly([[28, 47], [40, 38], [56, 38], [69, 47], [62, 54], [48, 50], [34, 54]], "moss", { base: 3.6, gain: 1.9, grain: 0.9 }); // moss on the shoulders
  p.poly([[37, 33], [40, 21], [48, 15], [56, 21], [60, 33], [57, 44], [48, 48], [40, 44]], "moss", { base: 2.8, gain: 2, folds: 0.4 }); // hood
  p.poly([[41, 33], [44, 25], [48, 23], [53, 25], [56, 33], [53, 41], [48, 45], [44, 41]], "dark", { base: 0.6, gain: 0.6 });
  p.poly([[43, 32], [48, 29], [54, 32], [53, 38], [49, 43], [47, 43], [44, 38]], "skin", { base: 3, gain: 1.9 });
  p.line([[44, 34], [46, 34]], "mint", 5).line([[50, 34], [53, 34]], "mint", 6).dots([[48, 37], [48, 38]], "skin", 2).line([[47, 40], [50, 40]], "crimson", 2).line([[46, 36], [46, 39]], "mint", 3).line([[52, 36], [52, 39]], "mint", 3); // a mark under each eye
  p.line([[42, 40], [40, 56], [42, 64]], "white", 3).line([[43, 41], [41, 56], [43, 66]], "white", 4).line([[55, 40], [57, 56], [55, 65]], "white", 5).line([[54, 41], [56, 56], [54, 66]], "white", 4); // white hair
  p.onto(pic, { rim: "mint", glow: 4 });
  const a = new Layer(); // antlers
  for (const s of [-1, 1]) {
    const at = (x, y) => [48 + s * x, y], b = s > 0 ? 4 : 3;
    const arm = (pts, w) => { for (let i = 1; i < pts.length; i++) a.limb(...at(...pts[i - 1]), w - (i - 1) * 0.45, ...at(...pts[i]), w - i * 0.45, "bark", { base: b, gain: 1.4 }); };
    arm([[6, 22], [13, 16], [19, 9], [20, 1]], 3.6); arm([[13, 16], [22, 15], [28, 9]], 2.8); arm([[17, 11], [25, 5]], 2.2); arm([[9, 19], [9, 10]], 2.2);
  }
  a.onto(pic, { rim: null });
  for (const [x, y] of [[29, 9], [66, 11], [24, 14], [73, 14]]) { pic.set(x, y + 2, R.mint[4]); pic.set(x, y + 3, R.mint[3]); }
  const w = new Layer(); // the living staff
  const s = [[74, 108], [76, 88], [73, 66], [76, 46], [74, 30], [79, 20], [86, 18], [88, 25], [83, 29]];
  for (let i = 1; i < s.length; i++) w.limb(...s[i - 1], 4 - i * 0.18, ...s[i], 4 - (i + 1) * 0.18, "bark", { base: 3.6, grain: 0.4 });
  w.line([[73, 92], [77, 86], [73, 80], [76, 74]], "moss", 5).poly([[70, 56], [74, 53], [73, 58]], "moss", { base: 5 }).poly([[78, 42], [83, 38], [81, 44]], "moss", { base: 5 }).poly([[72, 36], [67, 32], [71, 31]], "moss", { base: 5 });
  w.onto(pic);
  glow(pic, 81, 25, 15, [150, 255, 178], 0.75); const o = new Layer(); o.ball(81.5, 25, 3.4, 3.4, "mint", { base: 5, gain: 1.4 }); o.onto(pic, { rim: null, ink: R.mint[2] });
  const g = new Layer(); g.limb(66, 52, 9, 73, 62, 7, "moss", { base: 3.8 }).ball(75, 63, 3.6, 3.2, "skin", { base: 3.8 }); g.limb(30, 52, 9, 24, 66, 7, "moss", { base: 2.6 }).limb(24, 66, 6, 30, 76, 5, "bark", { base: 2.8 }).ball(32, 77, 3.4, 3, "skin", { base: 3 }); g.onto(pic, { rim: "mint", glow: 4 });
  glow(pic, 32, 70, 9, [150, 255, 178], 0.6); pic.set(32, 69, R.mint[6]); pic.set(33, 70, R.mint[5]); pic.set(31, 70, R.mint[5]); pic.set(32, 71, R.mint[4]); pic.set(32, 72, R.moss[5]); pic.set(32, 73, R.moss[4]); // a seedling in the hand
  for (let k = 0; k < 24; k++) { const x = rnd() * PW, y = 14 + rnd() * 90; pic.set(x, y, R.mint[4 + Math.floor(rnd() * 3)]); }
  for (let x = 0; x < PW; x++) for (let y = 104 + Math.floor(Math.abs(Math.sin(x * 0.31)) * 3); y < PH; y++) pic.tone(x, y, "moss", 1.8 + (hash(x, y) - 0.4) * 2 - (y - 104) * 0.12);
};

const caelum = pic => {
  sky(pic, hex("070717", "0c0c27", "13123a", "1d1a50", "2d2468", "43307c", "5f3f8a", "84528f"));
  for (let k = 0; k < 110; k++) { const x = Math.floor(rnd() * PW), y = Math.floor(rnd() * 92); pic.set(x, y, R.star[3 + Math.floor(rnd() * 4)]); if (rnd() > 0.88) for (const [i, j] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) pic.set(x + i, y + j, R.star[2]); }
  for (let y = 4; y < 40; y++) for (let x = 0; x < 32; x++) { const d = Math.hypot(x - 14, y - 20), e = Math.hypot(x - 19, y - 17); if (d < 11 && e > 9.5) pic.tone(x, y, "white", 4.6 + (14 - x) * 0.08); }
  const stars = [[66, 8], [76, 15], [88, 10], [90, 26], [80, 32]]; for (let i = 1; i < stars.length; i++) { const [a, b] = stars[i - 1], [c, d] = stars[i]; for (let k = 0; k < 14; k += 2) pic.set(a + (c - a) * k / 14, b + (d - b) * k / 14, R.night[5]); } for (const [x, y] of stars) { pic.set(x, y, R.star[6]); pic.set(x + 1, y, R.star[5]); pic.set(x, y + 1, R.star[4]); }
  const r = new Layer(); // the rings behind the head
  r.ring(48, 32, 23, "gold", 4, { wide: 2 }).ring(48, 32, 27, "gold", 2).ring(48, 32, 18, "gold", 3);
  for (let k = 0; k < 24; k++) { const a = k * Math.PI / 12; r.line([[48 + Math.cos(a) * 25, 32 + Math.sin(a) * 25], [48 + Math.cos(a) * (k % 3 ? 27 : 30), 32 + Math.sin(a) * (k % 3 ? 27 : 30)]], "gold", k % 3 ? 3 : 5); }
  r.onto(pic, { rim: null });
  for (const [a, q] of [[-0.7, 23], [2.5, 27], [-2.2, 18]]) { const x = 48 + Math.cos(a) * q, y = 32 + Math.sin(a) * q; glow(pic, x, y, 6, [180, 236, 236], 0.7); const o = new Layer(); o.ball(x, y, 2.4, 2.4, "star", { base: 5 }); o.onto(pic, { rim: null }); }
  const p = new Layer();
  p.poly([[40, 46], [57, 46], [64, 60], [68, 80], [76, 101], [66, 98], [60, 106], [52, 99], [46, 107], [39, 99], [30, 105], [22, 100], [29, 80], [33, 60]], "night", { base: 2.9, gain: 2, folds: 0.8 }); // the robe ends in rags above the ground
  p.poly([[44, 48], [53, 48], [56, 98], [48, 104], [41, 98]], "white", { base: 3.2, gain: 1.4, folds: 0.4 }).line([[44, 48], [41, 98], [48, 104], [56, 98], [53, 48]], "gold", 4);
  for (const y of [62, 74, 86]) p.line([[48, y - 3], [48, y + 3]], "gold", 4).line([[45, y], [51, y]], "gold", 4);
  p.poly([[34, 60], [63, 60], [63, 64], [34, 64]], "gold", { base: 3.4 }).ball(48.5, 62, 3, 3, "star", { base: 5 });
  for (let k = 0; k < 36; k++) { const x = 24 + rnd() * 50, y = 50 + rnd() * 50, c = p.get(x, y); if (c && c[2] > c[0] * 1.3) p.set(x, y, R.star[4 + Math.floor(rnd() * 3)]); }
  p.poly([[41, 48], [30, 50], [16, 60], [8, 76], [16, 73], [20, 80], [28, 68], [38, 62]], "night", { base: 2.7, gain: 1.7, folds: 0.7 }).line([[8, 76], [16, 73], [20, 80], [28, 68]], "gold", 4); // wide sleeves
  p.poly([[55, 48], [66, 50], [78, 58], [88, 72], [80, 70], [76, 77], [68, 67], [58, 62]], "night", { base: 3.6, gain: 1.7, folds: 0.7 }).line([[88, 72], [80, 70], [76, 77], [68, 67]], "gold", 5);
  p.poly([[32, 50], [40, 43], [57, 43], [65, 50], [58, 55], [48, 52], [39, 55]], "gold", { base: 3.4, gain: 1.6 }).line([[36, 50], [48, 48], [61, 50]], "gold", 1); // collar
  p.poly([[37, 34], [39, 22], [48, 15], [57, 22], [59, 34], [56, 46], [48, 49], [40, 46]], "night", { base: 2.7, gain: 1.9 }); // hood
  p.poly([[41, 26], [48, 22], [55, 26], [56, 34], [53, 41], [48, 46], [43, 41], [40, 34]], "gold", { base: 4, gain: 2 }); // a smooth golden mask
  p.line([[43, 33], [46, 34]], "night", 0).line([[50, 34], [53, 33]], "night", 0).dots([[44, 33], [52, 33]], "star", 6).line([[48, 24], [48, 41]], "gold", 6).line([[47, 40], [49, 40]], "gold", 1);
  p.line([[48, 25], [48, 31]], "star", 6).line([[45, 28], [51, 28]], "star", 6).dots([[46, 26], [50, 26], [46, 30], [50, 30]], "star", 4);
  p.onto(pic, { rim: "star", glow: 4 });
  glow(pic, 17, 55, 15, [170, 236, 240], 0.8); // a star over the left hand
  const o = new Layer(); o.poly([[17, 45], [19, 53], [27, 55], [19, 57], [17, 65], [15, 57], [7, 55], [15, 53]], "star", { base: 5.4, gain: 0.8 }); o.onto(pic, { rim: null, ink: R.star[1] });
  const g = new Layer(); g.ball(17, 70, 3.6, 3, "skin", { base: 2.8 }).line([[14, 68], [13, 65]], "skin", 3).line([[20, 68], [21, 65]], "skin", 4).line([[17, 67], [17, 65]], "skin", 4); g.onto(pic, { rim: null });
  const w = new Layer(); // staff with a crescent
  w.limb(82, 30, 3, 80, 108, 3, "bark", { base: 3.6 }); for (const y of [40, 60, 88]) w.poly([[79, y], [85, y], [85, y + 3], [79, y + 3]], "gold", { base: 4 });
  for (let y = 10; y < 34; y++) for (let x = 70; x < 95; x++) { const d = Math.hypot(x - 82, y - 21), e = Math.hypot(x - 82, y - 17); if (d < 10 && e > 8.4) w.tone(x, y, "gold", 4 + (x - 82) * 0.12); }
  w.onto(pic); glow(pic, 82, 17, 9, [170, 236, 240], 0.8); const q = new Layer(); q.ball(82, 17, 3, 3, "star", { base: 5.4 }); q.onto(pic, { rim: null, ink: R.star[1] });
  const k = new Layer(); k.ball(82, 70, 3.6, 3.4, "skin", { base: 3.8 }).line([[80, 69], [84, 69]], "skin", 2); k.onto(pic, { rim: null });
  for (let x = 0; x < PW; x++) for (let y = 107; y < PH; y++) pic.tone(x, y, "night", 1.6 + hash(x >> 2, y) - (y - 107) * 0.2);
  for (let i = 0; i < 60; i++) { const a = rnd() * Math.PI * 2, d = 20 + rnd() * 16; pic.set(48 + Math.cos(a) * d, 106 + Math.sin(a) * d * 0.12, R.star[2 + Math.floor(rnd() * 3)]); }
};

// Iora's halo and Vesk's crown frame the same close crop used by the battle HUD.
const masked = (pic, sun) => {
  const trim = sun ? "gold" : "mint", plate = sun ? "white" : "bark";
  for (let y = 0; y < PH; y++) for (let x = 0; x < PW; x++) {
    const r = Math.hypot(x - 48, y - 33);
    const ray = Math.cos(Math.atan2(y - 33, x - 48) * 20);
    pic.tone(x, y, sun ? "dark" : "moss", 3.7 - r / 20 + (sun ? ray * 0.45 : Math.sin(x / 3 + y / 18) * 0.7));
    if (sun && (Math.abs(r - 24) < 1 || Math.abs(r - 28) < 0.6 || (r > 25 && r < 34 && ray > 0.96))) pic.tone(x, y, trim, 5);
    if (hash(x, y) > 0.989) pic.set(x, y, R[trim][5]);
  }
  const cloak = new Layer();
  cloak.poly([[33,41],[62,41],[88,106],[47,97],[10,108]], sun ? "crimson" : "mint", {base:2, folds:1});
  for (const side of [-1,1]) {
    const at = (x,y) => [48 + side*x,y];
    for (let i=0; i<5; i++) {
      if (sun) cloak.poly([at(14,48+i*4),at(46-i,12+i*11),at(40-i,35+i*9),at(17,65)], plate, {base:4-i*0.5});
      else {
        const x = 16 + i*4;
        cloak.limb(...at(x-6,44-i*6),5,...at(x,36-i*6),3,plate);
        cloak.limb(...at(x,36-i*6),3,...at(x-2,26-i*6),1,plate);
        cloak.limb(...at(x,36-i*6),3,...at(x+8,31-i*6),1,plate);
        cloak.ball(...at(x+8,30-i*6),2,3,trim);
      }
    }
  }
  cloak.onto(pic);
  const body = new Layer();
  for (const side of [-1,1]) {
    const at = (x,y) => [48+side*x,y];
    body.limb(...at(7,69),12,...at(13,102),8,plate);
    body.limb(...at(13,103),9,...at(20,104),6,"dark");
    body.limb(...at(20,48),12,...at(28,73),8,plate);
    for (let j=2;j>=0;j--) body.poly([at(10,39+j*5),at(24,35+j*6),at(34,48+j*6),at(14,53+j*4)],j===1?trim:plate,{base:3+j*.4});
  }
  body.poly([[29,43],[67,43],[60,69],[69,89],[48,99],[27,89],[36,69]],plate,{folds:0.7});
  for (let j=0;j<4;j++) body.line([[34,48+j*7],[48,59+j*7],[62,48+j*7]],trim,5);
  body.poly([[48,43],[55,55],[48,68],[41,55]],trim,{base:4});
  body.ball(48,55,3,6,sun?"white":"mint",{base:5});
  body.onto(pic);
  const helm = new Layer();
  helm.ball(48,30,13,14,sun?"gold":"bark");
  helm.poly([[35,26],[48,31],[61,26],[57,40],[48,46],[39,40]],"dark",{base:0.6});
  for (const side of [-1,1]) {
    const at = (x,y) => [48+side*x,y];
    helm.poly([at(2,30),at(15,23),at(11,39),at(5,44),at(9,32)],plate,{base:4});
    helm.line([at(3,33),at(8,31)],trim,6);
    helm.poly([at(7,26),at(16,10),at(13,25)],trim);
  }
  helm.poly([[48,9],[54,23],[48,39],[42,23]],trim,{base:4});
  helm.line([[48,15],[48,29]],"white",6);
  helm.onto(pic);
  const weapon = new Layer();
  if (sun) {
    weapon.poly([[75,29],[81,42],[77,90],[71,90],[69,42]],"white",{base:4});
    weapon.line([[75,33],[74,88]],"gold",4);
    weapon.limb(64,67,4,85,67,4,"gold");
  } else {
    weapon.line([[73,34],[88,64],[74,93],[73,34]],"mint",5);
    weapon.limb(73,34,3,82,48,4,"bark").limb(82,48,4,88,64,3,"bark");
    weapon.limb(88,64,3,80,82,4,"bark").limb(80,82,4,74,93,3,"bark");
  }
  weapon.ball(75,73,5,5,trim);
  weapon.onto(pic);
  glow(pic,48,55,13,sun?[255,210,100]:[90,255,165],0.7);
};
const PEOPLE = [brannoc, sarnai, maelis, caelum, pic => masked(pic,true), pic => masked(pic,false)]; // the order is `picture` in a HeroDef
{
  const all = new Uint8Array(PW * PEOPLE.length * PH * 4);
  PEOPLE.forEach((paint, n) => {
    const pic = new Layer(); salt = 7 + n * 101; paint(pic);
    for (let y = 0; y < PH; y++) for (let x = 0; x < PW; x++) all.set([...(pic.get(x, y) ?? [0, 0, 0]), 255], (y * PW * PEOPLE.length + n * PW + x) * 4);
  });
  png("hero_portraits.png", PW * PEOPLE.length, PH, all);
}

// ---------------------------------------------------------------- figures for the field
const CELL = 32, FRAMES = ["stand", "walk1", "walk2", "walk3", "walk4", "ready", "strike", "after", "fall"];
const NAMES = ["ground", "fertile", "dirt", "bank", "water", "shallow", "pine", "leaf", "trunk", "rock", "stone", "flesh", "skin", "metal", "gold", "wood", "amber", "teal", "violet", "crimson", "ink", "puff", "clod", "ash", "tuft", "bone", "cap", "magic", "flower"];
const MAT = Object.fromEntries(NAMES.map((n, i) => [n, i]));
const figure = (who, frame, back) => {
  const mat = new Uint8Array(CELL * CELL).fill(255), step = new Uint8Array(CELL * CELL);
  const dot = (x, y, m, s) => { x = Math.round(x); y = Math.round(y); if (x >= 0 && y >= 0 && x < CELL && y < CELL) { mat[y * CELL + x] = MAT[m]; step[y * CELL + x] = s; } };
  const box = (x, y, w, h, m, s) => { for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) dot(x + i, y + j, m, s); };
  const line = (x0, y0, x1, y1, m, s, w = 1) => { const n = Math.max(1, Math.round(Math.max(Math.abs(x1 - x0), Math.abs(y1 - y0)))); for (let i = 0; i <= n; i++) box(x0 + (x1 - x0) * i / n, y0 + (y1 - y0) * i / n, w, 1, m, s); };
  // light from the left, as on everybody in art/sheet.png
  const block = (x, y, w, h, m, s) => { box(x, y, w, h, m, s); box(x, y, Math.max(1, w >> 2), h, m, s + 2); box(x + w - Math.max(1, w >> 2), y, Math.max(1, w >> 2), h, m, s - 1); box(x, y, w, 1, m, s + 2); };
  const walk = { walk1: 1, walk2: 0, walk3: -1, walk4: 0 }[frame] ?? 0, bob = frame === "walk2" || frame === "walk4" ? 1 : 0;
  const fall = frame === "fall", ready = frame === "ready", strike = frame === "strike" || frame === "after", cloth = "amber"; // "amber" stands for the colour of the hero
  const y = 30 - bob; // the ground
  if (who >= 4) {
    const sun = who === 4, plate = sun ? "bone" : "wood", trim = sun ? "gold" : "teal";
    if (fall) {
      block(4,22,19,7,cloth,4); block(20,19,8,8,plate,4); box(22,22,6,2,trim,6);
      line(2,28,24,20,trim,5,2);
      return end();
    }
    const x = 13 + (strike ? 2 : 0);
    for (const side of [-1,1]) {
      block(x + side*(3+walk)-2,y-8,5,8,plate,3);
      for (let j=0;j<3;j++) line(x+side*5,y-16+j*2,x+side*11,y-23+j*4,plate,5-j,2);
      if (!sun) {
        line(x+side*3,y-21,x+side*9,y-29,plate,5,2);
        line(x+side*6,y-24,x+side*5,y-29,trim,5);
      }
    }
    if (sun) for (let i=0;i<40;i++) dot(x+8*Math.cos(i*.157),y-21+8*Math.sin(i*.157),trim,6);
    block(x-6,y-17,13,12,back?cloth:plate,4);
    box(x-1,y-16,3,10,trim,5);
    block(x-4,y-25,9,9,plate,4);
    if (!back) { box(x-3,y-22,7,3,"ink",1); box(x-2,y-21,5,1,trim,7); }
    line(x,y-28,x,y-20,trim,6);
    const tip = ready ? x+3 : strike ? 30 : x+10;
    if (sun) {
      line(x+8,y-9,tip,strike?y-7:y-25,"bone",6,2);
      line(x+5,y-12,x+11,y-12,"gold",5);
    } else {
      line(tip,y-22,x+12,y-13,trim,5,2);
      line(x+12,y-13,x+8,y-3,trim,5,2);
      line(tip,y-22,x+8,y-3,"bone",4);
    }
    block(x+6,y-12,4,4,trim,4);
  } else if (who === 0) { // Brannoc: wide, with chimneys and a great hammer
    if (fall) { block(5, 21, 18, 8, "metal", 4); block(20, 19, 8, 8, "metal", 5); box(22, 21, 4, 3, "skin", 5); box(20, 24, 7, 4, "wood", 5); block(1, 24, 6, 5, "metal", 5); line(6, 26, 14, 20, "wood", 5); return end(); }
    const x = 9 + (strike ? 1 : 0);
    const hammer = () => { if (strike) { line(x + 13, y - 11, x + 19, y - 4, "wood", 5, 2); block(x + 15, y - 6, 7, 6, "metal", 5); box(x + 16, y - 4, 4, 1, "flesh", 6); } else if (ready) { line(x + 13, y - 14, x + 8, y - 25, "wood", 5, 2); block(x + 3, y - 30, 9, 6, "metal", 5); box(x + 5, y - 28, 5, 1, "flesh", 6); } else { line(x + 15, y - 20, x + 15, y - 3, "wood", 5, 2); block(x + 12, y - 25, 8, 6, "metal", 5); box(x + 14, y - 23, 4, 1, "flesh", 6); } };
    if (back) hammer();
    block(x, y - 25, 3, 8, "metal", 2); block(x + 10, y - 25, 3, 8, "metal", 2); dot(x + 1, y - 27, "flesh", 6); dot(x + 11, y - 26, "flesh", 5); // chimneys
    block(x + 1 + walk, y - 7, 5, 7, "metal", 3); block(x + 7 - walk, y - 7, 5, 7, "metal", 3);
    block(x - 1, y - 18, 15, 12, "metal", 4); box(x + 4, y - 17, 5, 13, cloth, 4); box(x + 4, y - 17, 1, 13, cloth, 6); box(x - 1, y - 9, 15, 2, "wood", 4); box(x + 5, y - 9, 3, 2, "gold", 6);
    block(x - 4, y - 19, 6, 5, "metal", 5); block(x + 11, y - 19, 6, 5, "metal", 4); box(x - 4, y - 15, 6, 1, "gold", 5); box(x + 11, y - 15, 6, 1, "gold", 4); block(x - 3, y - 14, 3, 6, "metal", 3);
    if (back) { block(x + 3, y - 26, 7, 8, "metal", 4); box(x + 2, y - 17, 9, 9, "metal", 3); box(x + 5, y - 15, 3, 4, "flesh", 5); }
    else { box(x + 3, y - 23, 7, 4, "skin", 5); block(x + 3, y - 27, 7, 4, "metal", 5); box(x + 6, y - 28, 1, 7, "gold", 6); box(x + 2, y - 20, 9, 5, "wood", 6); box(x + 3, y - 15, 7, 2, "wood", 5); box(x + 5, y - 13, 3, 2, "wood", 4); dot(x + 4, y - 22, "flesh", 7); dot(x + 8, y - 22, "flesh", 7); hammer(); }
  } else if (who === 1) { // Sarnai: on a horse, with a bow
    if (fall) { block(4, 23, 17, 6, "wood", 4); line(20, 25, 27, 22, "wood", 5, 3); line(8, 22, 4, 17, "wood", 3, 2); line(17, 22, 20, 17, "wood", 3, 2); block(9, 17, 8, 5, cloth, 5); box(6, 17, 3, 4, "skin", 5); return end(); }
    const n = { walk1: 0, walk2: 1, walk3: 2, walk4: 3 }[frame], swing = n === undefined ? [0, 0, 0, 0] : [[-4, 2, -2, 4], [0, 0, 1, -1], [4, -2, 2, -4], [0, 0, -1, 1]][n], b = 18 - (n === 1 || n === 3 ? 1 : 0);
    [6, 9, 18, 21].forEach((x, k) => line(x, b + 6, x + swing[k], 29, "wood", k % 2 ? 2 : 4, 2));
    line(4, b + 1, 1, b + 8, "ink", 4, 2);
    block(4, b, 19, 7, "wood", 4); box(4, b + 5, 19, 2, "wood", 3);
    line(21, b + 1, 25, b - 6, "wood", 5, 4); block(25, b - 8, 6, 4, "wood", 5); line(20, b - 1, 24, b - 8, "ink", 4, 2); dot(28, b - 7, "ink", 0); dot(26, b - 10, "wood", 6);
    block(9, b, 9, 6, "crimson", 4); box(9, b + 5, 9, 1, "gold", 5);
    if (!back) line(9, b - 7, 2, b - 5, cloth, 4, 3); // the cape flies
    block(10, b - 9, 7, 9, cloth, 5); line(11, b - 1, 15, b + 5, "ink", 4, 2); if (back) block(8, b - 9, 8, 9, cloth, 4);
    block(11, b - 14, 6, 5, "skin", 5); box(10, b - 15, 8, 2, "bone", 6); block(11, b - 17, 6, 2, "violet", 4); dot(13, b - 18, "gold", 7); if (back) box(11, b - 13, 6, 4, "ink", 4); else dot(15, b - 12, "ink", 0);
    const up = ready || strike ? 0 : 3; // the bow
    for (let i = -6; i <= 6; i++) dot(23 - Math.abs(i) * 0.5 + (up ? -2 : 0), b - 6 + i + up, "gold", 5);
    line(16, b - 7, 21 - (up ? 2 : 0), b - 6 + up, cloth, 6, 2);
    if (ready) { line(12, b - 7, 24, b - 6, "bone", 7); }
  } else if (who === 2) { // Maelis: hood, antlers, a living staff
    if (fall) { block(5, 22, 20, 7, cloth, 3); block(22, 20, 6, 6, cloth, 4); box(24, 22, 3, 3, "skin", 5); line(28, 20, 31, 14, "bone", 5); line(26, 19, 25, 13, "bone", 5); line(3, 28, 18, 19, "wood", 5, 1); return end(); }
    const x = 10, lean = strike ? 3 : 0;
    const staff = () => { line(x + 14 + lean, y - 24 + (ready ? -3 : 0), x + 13, y, "wood", 5); block(x + 13 + lean, y - 28 + (ready ? -2 : 0), 4, 4, "magic", 6); };
    if (back) staff();
    for (let j = 0; j < 20; j++) { const w = 6 + j * 0.42; box(x + 5 - w / 2, y - 20 + j, w, 1, cloth, j % 5 === 4 ? 2 : 3); box(x + 5 - w / 2, y - 20 + j, 2, 1, cloth, 5); }
    if (!back) { box(x + 3, y - 15, 5, 15, "wood", 5); box(x + 5, y - 14, 2, 14, "bone", 5); box(x + 3, y - 9, 5, 1, "gold", 5); }
    box(x + 2 + walk, y - 1, 3, 1, "ink", 3); box(x + 6 - walk, y - 1, 3, 1, "ink", 3);
    block(x + 1, y - 26, 9, 8, cloth, 4); if (!back) { box(x + 3, y - 24, 5, 5, "ink", 2); box(x + 4, y - 23, 4, 4, "skin", 5); dot(x + 4, y - 22, "magic", 7); dot(x + 7, y - 22, "magic", 7); }
    for (const s of [-1, 1]) { const at = x + 5 + s * 3; line(at, y - 26, at + s * 4, y - 30, "bone", 6); line(at + s * 2, y - 28, at + s * 2, y - 31, "bone", 5); }
    line(x + 9, y - 17, x + 13, y - 13, cloth, 5, 2); if (!back) staff();
  } else { // Caelum: a ring behind the head, wide sleeves, a staff with a star
    if (fall) { block(5, 23, 19, 6, cloth, 3); block(21, 21, 6, 6, cloth, 4); box(22, 22, 4, 4, "gold", 6); line(2, 27, 16, 20, "wood", 5); box(1, 24, 3, 3, "magic", 6); return end(); }
    const x = 10, hover = frame.startsWith("walk") ? 1 + bob : 1, z = y - hover, lean = strike ? 3 : 0;
    const staff = () => { line(x + 15 + lean, z - 23, x + 14, z, "wood", 5); line(x + 12 + lean, z - 26, x + 13 + lean, z - 23, "gold", 6); line(x + 18 + lean, z - 26, x + 17 + lean, z - 23, "gold", 5); box(x + 14 + lean, z - 27, 3, 3, "magic", 7); };
    for (let a = 0; a < 40; a++) dot(x + 5.5 + Math.cos(a * Math.PI / 20) * 8, z - 22 + Math.sin(a * Math.PI / 20) * 8, "gold", a % 5 ? 5 : 7);
    if (back) staff();
    for (let j = 0; j < 18; j++) { const w = 6 + j * 0.4; if (j > 15 && j % 2) continue; box(x + 5 - w / 2, z - 18 + j, w, 1, cloth, 3); box(x + 5 - w / 2, z - 18 + j, 2, 1, cloth, 5); }
    if (!back) { box(x + 4, z - 16, 3, 16, "bone", 6); box(x + 3, z - 10, 5, 1, "gold", 6); }
    const raise = ready || strike ? -5 : 0;
    line(x + 1, z - 16, x - 4, z - 11 + raise, cloth, 4, 3); line(x + 8, z - 16, x + 12, z - 12, cloth, 4, 3); box(x - 5, z - 14 + raise, 3, 3, "magic", 7);
    box(x + 1, z - 18, 9, 2, "gold", 5); block(x + 1, z - 26, 9, 8, cloth, 4); if (!back) { block(x + 3, z - 24, 5, 6, "gold", 5); dot(x + 4, z - 22, "ink", 0); dot(x + 6, z - 22, "ink", 0); staff(); }
  }
  return end();
  function end() { // the outline: step 1 of ink, which the shader recolours when the hero is chosen
    const has = (i, j) => i >= 0 && j >= 0 && i < CELL && j < CELL && mat[j * CELL + i] !== 255, edge = [];
    for (let j = 0; j < CELL; j++) for (let i = 0; i < CELL; i++) if (!has(i, j) && (has(i - 1, j) || has(i + 1, j) || has(i, j - 1) || has(i, j + 1))) edge.push([i, j]);
    for (const [i, j] of edge) dot(i, j, "ink", 1);
    return { mat, step };
  }
};
{
  const W = CELL * 18, H = CELL * PEOPLE.length, all = new Uint8Array(W * H * 4);
  PEOPLE.forEach((_, who) => [false, true].forEach((back, side) => FRAMES.forEach((frame, n) => {
    const { mat, step } = figure(who, frame, back);
    for (let j = 0; j < CELL; j++) for (let i = 0; i < CELL; i++) if (mat[j * CELL + i] !== 255) all.set([Math.max(0, Math.min(7, Math.round(step[j * CELL + i]))) * 32 + 16, mat[j * CELL + i] * 8 + 4, 0, 255], ((who * CELL + j) * W + (side * 9 + n) * CELL + i) * 4);
  })));
  png("hero_sprites.png", W, H, all);
}
