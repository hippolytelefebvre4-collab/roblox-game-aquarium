// Génère les textures d'effets (assets/vfx/*.png) et les icônes de l'interface (assets/vfx/icons/*.png).
// Sans dépendance : rendu par champs de distance (SDF) avec anticrénelage, PNG encodé avec zlib (Node).
// Usage : node assets/vfx/make_vfx.js   — puis importer les PNG sur Roblox et copier les ids dans GameConfig.Textures.
// Les textures d'effets sont blanches (la couleur vient de ImageColor3 / ParticleEmitter.Color), sauf la lave et les icônes.
const fs = require('fs');
const path = require('path');
const zlib = require('zlib');

// ---------------------------------------------------------------- PNG
const CRC = new Int32Array(256).map((_, n) => {
  let c = n;
  for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
  return c;
});
function crc32(buf) {
  let c = -1;
  for (const b of buf) c = CRC[(c ^ b) & 255] ^ (c >>> 8);
  return (c ^ -1) >>> 0;
}
function chunk(type, data) {
  const len = Buffer.alloc(4); len.writeUInt32BE(data.length);
  const td = Buffer.concat([Buffer.from(type), data]);
  const crc = Buffer.alloc(4); crc.writeUInt32BE(crc32(td));
  return Buffer.concat([len, td, crc]);
}
function png(w, h, rgba) {
  const raw = Buffer.alloc((w * 4 + 1) * h);
  for (let y = 0; y < h; y++) {
    raw[y * (w * 4 + 1)] = 0;
    for (let x = 0; x < w * 4; x++) raw[y * (w * 4 + 1) + 1 + x] = Math.max(0, Math.min(255, Math.round(rgba[y * w * 4 + x])));
  }
  const ihdr = Buffer.alloc(13);
  ihdr.writeUInt32BE(w, 0); ihdr.writeUInt32BE(h, 4); ihdr[8] = 8; ihdr[9] = 6;
  return Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', ihdr), chunk('IDAT', zlib.deflateSync(raw, { level: 9 })), chunk('IEND', Buffer.alloc(0))]);
}

// Image de taille w×h ; fn(u, v) renvoie [r, g, b, a] (0-1), u et v de -1 à 1 (v vers le bas).
function image(file, w, h, fn) {
  const data = new Float32Array(w * h * 4);
  for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
    const [r, g, b, a] = fn((x + 0.5) / w * 2 - 1, (y + 0.5) / h * 2 - 1, x, y);
    const i = (y * w + x) * 4;
    data[i] = r * 255; data[i + 1] = g * 255; data[i + 2] = b * 255; data[i + 3] = a * 255;
  }
  fs.mkdirSync(path.dirname(file), { recursive: true });
  fs.writeFileSync(file, png(w, h, data));
  console.log('  ' + path.relative(process.cwd(), file));
}

// ---------------------------------------------------------------- Outils
const clamp = (x, a = 0, b = 1) => Math.max(a, Math.min(b, x));
const smooth = (e0, e1, x) => { const t = clamp((x - e0) / (e1 - e0)); return t * t * (3 - 2 * t); };
const len = (x, y) => Math.hypot(x, y);
const white = (a) => [1, 1, 1, clamp(a)];
let seed = 7;
const rand = () => ((seed = (seed * 16807) % 2147483647) / 2147483647);
// bruit de valeur lissé + fbm
const P = Array.from({ length: 512 }, () => rand());
const hash = (x, y) => P[((x & 255) + ((y & 255) * 57)) & 511];
function noise(x, y) {
  const xi = Math.floor(x), yi = Math.floor(y), xf = x - xi, yf = y - yi;
  const u = xf * xf * (3 - 2 * xf), v = yf * yf * (3 - 2 * yf);
  const a = hash(xi, yi), b = hash(xi + 1, yi), c = hash(xi, yi + 1), d = hash(xi + 1, yi + 1);
  return a + (b - a) * u + (c - a) * v + (a - b - c + d) * u * v;
}
const fbm = (x, y) => { let s = 0, amp = 0.5; for (let i = 0; i < 5; i++) { s += noise(x, y) * amp; x *= 2.03; y *= 2.03; amp *= 0.5; } return s; };

// SDF
const sdCircle = (x, y, cx, cy, r) => len(x - cx, y - cy) - r;
function sdBox(x, y, cx, cy, hw, hh, r = 0) {
  const dx = Math.abs(x - cx) - hw + r, dy = Math.abs(y - cy) - hh + r;
  return len(Math.max(dx, 0), Math.max(dy, 0)) + Math.min(Math.max(dx, dy), 0) - r;
}
function sdSeg(x, y, ax, ay, bx, by, r) {
  const px = x - ax, py = y - ay, dx = bx - ax, dy = by - ay;
  const h = clamp((px * dx + py * dy) / (dx * dx + dy * dy));
  return len(px - dx * h, py - dy * h) - r;
}
function sdPoly(x, y, pts) {
  let d = Infinity, s = 1;
  for (let i = 0, j = pts.length - 1; i < pts.length; j = i++) {
    const [ax, ay] = pts[j], [bx, by] = pts[i];
    d = Math.min(d, sdSeg(x, y, ax, ay, bx, by, 0));
    if ((by > y) !== (ay > y) && x < (ax - bx) * (y - by) / (ay - by) + bx) s = -s;
  }
  return s * d;
}
function starPts(cx, cy, r1, r2, n, rot = -Math.PI / 2) {
  const pts = [];
  for (let i = 0; i < n * 2; i++) {
    const r = i % 2 ? r2 : r1, a = rot + i * Math.PI / n;
    pts.push([cx + r * Math.cos(a), cy + r * Math.sin(a)]);
  }
  return pts;
}

// ---------------------------------------------------------------- Textures d'effets (blanches)
const OUT = __dirname;
console.log('Textures d\'effets :');

image(path.join(OUT, 'sun_rays.png'), 512, 512, (u, v) => {
  const r = len(u, v), a = Math.atan2(v, u);
  const rays = Math.pow(Math.abs(Math.cos(a * 8)), 6) * 0.8 + Math.pow(Math.abs(Math.cos(a * 8 + 0.2)), 18) * 0.4;
  return white(rays * smooth(1, 0.15, r) * smooth(0, 0.08, r) + smooth(0.35, 0, r) * 0.6);
});
image(path.join(OUT, 'ring.png'), 256, 256, (u, v) => white(Math.exp(-Math.pow((len(u, v) - 0.78) / 0.07, 2))));
image(path.join(OUT, 'glow.png'), 256, 256, (u, v) => white(Math.exp(-Math.pow(len(u, v) / 0.45, 2))));
image(path.join(OUT, 'sparkle.png'), 256, 256, (u, v) => {
  const cross = Math.exp(-Math.abs(u) * 30) * smooth(1, 0, Math.abs(v)) + Math.exp(-Math.abs(v) * 30) * smooth(1, 0, Math.abs(u));
  return white(cross + Math.exp(-Math.pow(len(u, v) / 0.18, 2)));
});
image(path.join(OUT, 'star.png'), 256, 256, (u, v) => {
  const d = sdPoly(u, v, starPts(0, 0.05, 0.9, 0.38, 5));
  return white(smooth(0.03, -0.03, d) + Math.exp(-Math.max(d, 0) * 8) * 0.35);
});
seed = 11;
const stars = Array.from({ length: 220 }, () => [rand() * 2 - 1, rand() * 2 - 1, 0.002 + rand() * rand() * 0.012, 0.4 + rand() * 0.6]);
image(path.join(OUT, 'starfield.png'), 512, 512, (u, v) => {
  let a = 0;
  for (const [sx, sy, r, b] of stars) {
    const d = len(u - sx, v - sy);
    if (d < r * 6) a += b * Math.exp(-Math.pow(d / r, 2));
  }
  return white(a);
});
image(path.join(OUT, 'nebula.png'), 512, 512, (u, v) => {
  const n = fbm(u * 2.2 + 3, v * 2.2 + 7);
  return white(smooth(0.35, 0.8, n) * smooth(1, 0.3, len(u, v)));
});
image(path.join(OUT, 'beam_gradient.png'), 64, 256, (u, v) => white(smooth(1, -1, v) * (1 - Math.pow(Math.abs(u), 3) * 0.6)));
seed = 23;
const drops = Array.from({ length: 14 }, () => [rand() * Math.PI * 2, 0.45 + rand() * 0.45, 0.05 + rand() * 0.07]);
image(path.join(OUT, 'splash.png'), 256, 256, (u, v) => {
  let a = smooth(0.02, -0.02, len(u, v) - 0.3) * 0.9;
  for (const [ang, dist, r] of drops) a = Math.max(a, smooth(0.02, -0.02, sdCircle(u, v, Math.cos(ang) * dist, Math.sin(ang) * dist, r)));
  return white(a);
});
image(path.join(OUT, 'ripple.png'), 256, 256, (u, v) => white(Math.exp(-Math.pow((len(u, v) - 0.85) / 0.04, 2)) + Math.exp(-Math.pow((len(u, v) - 0.6) / 0.03, 2)) * 0.4));
image(path.join(OUT, 'bubble.png'), 128, 128, (u, v) => {
  const r = len(u, v);
  const rim = Math.exp(-Math.pow((r - 0.82) / 0.08, 2));
  const hi = smooth(0.02, -0.02, sdCircle(u, v, -0.3, -0.35, 0.16));
  return white(rim + hi + smooth(0.9, 0, r) * 0.12);
});
image(path.join(OUT, 'shine.png'), 256, 64, (u, v) => white(Math.exp(-Math.pow((u - v * 0.35) / 0.12, 2)) * 0.9));
image(path.join(OUT, 'stripes.png'), 64, 64, (u, v, x, y) => white(((x + y) % 32) < 14 ? 0.85 : 0));
// Lave : fissures orange et dorées sur roche noire (diagramme de Voronoï)
seed = 31;
const cells = Array.from({ length: 26 }, () => [rand() * 2 - 1, rand() * 2 - 1]);
image(path.join(OUT, 'lava_cracks.png'), 512, 512, (u, v) => {
  let d1 = 9, d2 = 9;
  for (const [cx, cy] of cells) for (const ox of [-2, 0, 2]) for (const oy of [-2, 0, 2]) {
    const d = len(u - cx - ox, v - cy - oy);
    if (d < d1) { d2 = d1; d1 = d; } else if (d < d2) d2 = d;
  }
  const edge = d2 - d1;
  const glow = Math.exp(-edge * 40), core = Math.exp(-edge * 140);
  const rock = 0.06 + fbm(u * 6, v * 6) * 0.06;
  return [clamp(rock + glow * 1 + core), clamp(rock * 0.8 + glow * 0.45 + core * 0.8), clamp(rock * 0.7 + core * 0.4), 1];
});

// Caustiques du fond des bassins : réseau lumineux des bords de cellules, raccordable (cellules répétées tous les 2)
seed = 47;
const caustCells = Array.from({ length: 18 }, () => [rand() * 2 - 1, rand() * 2 - 1]);
image(path.join(OUT, 'caustics.png'), 256, 256, (u, v) => {
  let d1 = 9, d2 = 9;
  for (const [cx, cy] of caustCells) for (const ox of [-2, 0, 2]) for (const oy of [-2, 0, 2]) {
    const d = len(u - cx - ox, v - cy - oy);
    if (d < d1) { d2 = d1; d1 = d; } else if (d < d2) d2 = d;
  }
  return white(Math.exp(-(d2 - d1) * 22) * 0.9);
});

// Vortex du portail : spirale à 4 bras qui s'enroule vers un cœur lumineux (la rotation se fait en jeu)
image(path.join(OUT, 'vortex.png'), 512, 512, (u, v) => {
  const r = len(u, v), a = Math.atan2(v, u);
  const arms = Math.pow(0.5 + 0.5 * Math.cos(a * 4 + Math.log(r + 0.02) * 7), 3);
  const fade = smooth(1, 0.55, r);
  return white(arms * fade * 0.85 + smooth(0.35, 0, r) * 0.9 + fbm(u * 5, v * 5) * 0.15 * fade);
});

// ---------------------------------------------------------------- Icônes (couleur, contour épais)
console.log('Icônes :');
const INK = [7 / 255, 26 / 255, 46 / 255];
// Calques : liste de [sdf(u,v), couleur]. Le contour (épaisseur t) est dessiné sous chaque forme.
function icon(name, layers, t = 0.07) {
  image(path.join(OUT, 'icons', name + '.png'), 256, 256, (u, v) => {
    let col = [0, 0, 0], a = 0;
    const over = (c, alpha) => { col = col.map((x, i) => x * (1 - alpha) + c[i] * alpha); a = a + alpha * (1 - a); };
    for (const [sdf, c, noOutline] of layers) {
      const d = sdf(u, v);
      if (!noOutline) over(INK, smooth(0.015, -0.015, d - t));
      over(c, smooth(0.015, -0.015, d));
    }
    return [...col, a];
  });
}
const hex = (h) => [parseInt(h.slice(1, 3), 16) / 255, parseInt(h.slice(3, 5), 16) / 255, parseInt(h.slice(5, 7), 16) / 255];
const HI = hex('#FFFFFF');

icon('coin', [
  [(u, v) => sdCircle(u, v, 0, 0, 0.78), hex('#FFC531')],
  [(u, v) => Math.abs(sdCircle(u, v, 0, 0, 0.56)) - 0.04, hex('#E39A12'), true],
  [(u, v) => sdPoly(u, v, starPts(0, 0.03, 0.36, 0.15, 5)), hex('#FFE27A'), true],
  [(u, v) => sdBox(u, v, -0.38, -0.42, 0.14, 0.07, 0.07), HI, true],
]);
icon('shop', [
  [(u, v) => sdBox(u, v, 0, 0.28, 0.66, 0.46, 0.08), hex('#9B6BFF')],
  [(u, v) => sdBox(u, v, 0, 0.38, 0.2, 0.36, 0.05), hex('#5B3CB8'), true],
  [(u, v) => sdPoly(u, v, [[-0.82, -0.2], [0.82, -0.2], [0.68, -0.62], [-0.68, -0.62]]), hex('#FF5A5A')],
  ...[-0.48, 0, 0.48].map((x) => [(u, v) => sdPoly(u, v, [[x - 0.14, -0.2], [x + 0.14, -0.2], [x + 0.11, -0.62], [x - 0.11, -0.62]]), HI, true]),
]);
icon('bag', [
  [(u, v) => Math.abs(sdCircle(u, v, 0, -0.42, 0.28)) - 0.07, hex('#C9772E')],
  [(u, v) => sdBox(u, v, 0, 0.2, 0.62, 0.6, 0.22), hex('#F49A3A')],
  [(u, v) => sdBox(u, v, 0, -0.05, 0.62, 0.2, 0.12), hex('#D9782A')],
  [(u, v) => sdBox(u, v, 0, 0.45, 0.32, 0.2, 0.08), hex('#FFB866')],
  [(u, v) => sdCircle(u, v, 0, 0.02, 0.08), hex('#FFE27A')],
]);
icon('aquarium', [
  [(u, v) => sdBox(u, v, 0, 0.1, 0.8, 0.62, 0.14), hex('#8FD8FF')],
  [(u, v) => sdBox(u, v, 0, 0.22, 0.7, 0.46, 0.08), hex('#2F8CE6'), true],
  [(u, v) => sdBox(u, v, 0, 0.6, 0.7, 0.08, 0.04), hex('#F2D58A'), true],
  [(u, v) => Math.min(sdCircle(u, v, -0.08, 0.18, 0.24) / 1.2, sdPoly(u, v, [[0.12, 0.18], [0.42, -0.02], [0.42, 0.38]])), hex('#FF8A2A')],
  [(u, v) => sdCircle(u, v, -0.2, 0.12, 0.05), INK, true],
  [(u, v) => sdCircle(u, v, -0.45, -0.18, 0.06), HI, true],
  [(u, v) => sdCircle(u, v, -0.36, -0.34, 0.04), HI, true],
  [(u, v) => sdBox(u, v, 0, -0.56, 0.86, 0.06, 0.03), hex('#3B3F57')],
]);
icon('rod', [
  [(u, v) => sdSeg(u, v, -0.62, 0.72, 0.58, -0.72, 0.06), hex('#C99A5B')],
  [(u, v) => sdSeg(u, v, -0.66, 0.78, -0.38, 0.44, 0.1), hex('#5A3A22')],
  [(u, v) => sdCircle(u, v, -0.3, 0.36, 0.16), hex('#B8C3D0')],
  [(u, v) => sdSeg(u, v, 0.58, -0.72, 0.62, 0.1, 0.018), hex('#FFFFFF'), true],
  [(u, v) => Math.max(sdCircle(u, v, 0.62, 0.26, 0.17), v - 0.26), hex('#FF4545')],
  [(u, v) => Math.max(sdCircle(u, v, 0.62, 0.26, 0.17), 0.26 - v), hex('#FFFFFF')],
]);
console.log('Terminé. Importer les PNG (Creator Hub > Développement > Ressources) et copier les ids dans GameConfig.Textures.');
