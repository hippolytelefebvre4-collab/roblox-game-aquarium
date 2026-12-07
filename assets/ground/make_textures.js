// Génère les textures de sol (512×512, raccord parfait sur les bords) : couleur + carte de relief (normal map).
// Usage : node assets/ground/make_textures.js  → assets/ground/<nom>_color.png et <nom>_normal.png
// Les noms suivent les matériaux du Terrain (Config/Map.luau → Ground).
const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');

const N = 512;
function draw(kind) {
  // Tout le dessin tourne dans le navigateur (canvas). Aléatoire à graine fixe : mêmes images à chaque génération.
  const N = 512;
  let seed = { Pavement: 7, Sandstone: 11, Sand: 3, Grass: 5 }[kind];
  const rnd = () => ((seed = (seed * 16807) % 2147483647) - 1) / 2147483646;
  const H = new Float32Array(N * N); // hauteur 0..1
  const R = new Float32Array(N * N), G = new Float32Array(N * N), B = new Float32Array(N * N);
  const wrap = v => ((v % N) + N) % N;
  const at = (x, y) => wrap(y) * N + wrap(x);
  // bruit périodique (grille de valeurs qui boucle) : raccord parfait
  function noise(cells) {
    const g = Array.from({ length: cells * cells }, rnd);
    const s = N / cells;
    return (x, y) => {
      const gx = x / s, gy = y / s, x0 = Math.floor(gx), y0 = Math.floor(gy), fx = gx - x0, fy = gy - y0;
      const v = (i, j) => g[((j % cells) + cells) % cells * cells + ((i % cells) + cells) % cells];
      const sx = fx * fx * (3 - 2 * fx), sy = fy * fy * (3 - 2 * fy);
      return (v(x0, y0) * (1 - sx) + v(x0 + 1, y0) * sx) * (1 - sy) + (v(x0, y0 + 1) * (1 - sx) + v(x0 + 1, y0 + 1) * sx) * sy;
    };
  }
  const fine = noise(64), mid = noise(16), big = noise(4);
  const set = (i, c, h) => { R[i] = c[0]; G[i] = c[1]; B[i] = c[2]; H[i] = h; };
  const mix = (a, b, t) => a.map((v, k) => v + (b[k] - v) * t);

  if (kind === 'Pavement') {
    // pavés en quinconce : 8 rangées de 64 px, 8 pavés par rangée
    const tints = Array.from({ length: 64 }, () => rnd());
    for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) {
      const row = Math.floor(y / 64), xs = wrap(x + (row % 2) * 32), col = Math.floor(xs / 64);
      const lx = xs % 64, ly = y % 64;
      const edge = Math.min(lx, 63 - lx, ly, 63 - ly) - 3 + (mid(x, y) - 0.5) * 4;
      const t = tints[row * 8 + col];
      const stone = mix([206, 198, 184], t < 0.5 ? [224, 214, 196] : [188, 182, 172], Math.abs(t - 0.5) * 2);
      const i = at(x, y), n = (fine(x, y) - 0.5) * 18;
      if (edge <= 0) set(i, [140 + n, 132 + n, 120 + n], 0);
      else { const d = Math.min(1, edge / 9); set(i, stone.map(v => v + n - (1 - d) * 14), 0.25 + 0.75 * Math.sqrt(d)); }
    }
  } else if (kind === 'Sandstone') {
    // dalles irrégulières : Voronoï qui boucle, joints sableux
    const pts = Array.from({ length: 26 }, () => [rnd() * N, rnd() * N, rnd()]);
    for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) {
      let d1 = 1e9, d2 = 1e9, best = 0;
      for (let k = 0; k < pts.length; k++) {
        let dx = Math.abs(x - pts[k][0]), dy = Math.abs(y - pts[k][1]);
        dx = Math.min(dx, N - dx); dy = Math.min(dy, N - dy);
        const d = Math.sqrt(dx * dx + dy * dy);
        if (d < d1) { d2 = d1; d1 = d; best = k; } else if (d < d2) d2 = d;
      }
      const edge = (d2 - d1) / 2 - 3 + (mid(x, y) - 0.5) * 5;
      const t = pts[best][2], i = at(x, y), n = (fine(x, y) - 0.5) * 20;
      const slab = mix([232, 204, 158], t < 0.5 ? [240, 216, 172] : [214, 180, 136], Math.abs(t - 0.5) * 2);
      if (edge <= 0) set(i, [196 + n, 172 + n, 132 + n], 0.05);
      else { const d = Math.min(1, edge / 10); set(i, slab.map(v => v + n - (1 - d) * 12), 0.3 + 0.7 * Math.sqrt(d) + (big(x, y) - 0.5) * 0.1); }
    }
  } else if (kind === 'Sand') {
    // rides de sable ondulées + grains
    for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) {
      const u = x / N, v = y / N;
      const phase = 2 * Math.PI * (7 * v + 0.12 * Math.sin(2 * Math.PI * 2 * u) + 0.05 * Math.sin(2 * Math.PI * 5 * u + 1));
      const ripple = 0.5 + 0.5 * Math.sin(phase);
      const n = fine(x, y), m = mid(x, y);
      const h = ripple * 0.6 + n * 0.25 + m * 0.15;
      const c = mix([228, 206, 152], [248, 232, 186], h).map(c => c + (n - 0.5) * 16);
      set(at(x, y), c, h);
    }
    for (let k = 0; k < 900; k++) { // grains sombres et clairs
      const x = Math.floor(rnd() * N), y = Math.floor(rnd() * N), dark = rnd() < 0.5, i = at(x, y);
      set(i, dark ? [196, 172, 126] : [255, 246, 220], H[i]);
    }
  } else if (kind === 'Grass') {
    // gazon : touffes claires/sombres + brins
    for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) {
      const t = big(x, y) * 0.5 + mid(x, y) * 0.35 + fine(x, y) * 0.15;
      set(at(x, y), mix([92, 168, 70], [140, 214, 104], t), t * 0.5);
    }
    for (let k = 0; k < 2600; k++) { // brins : petits traits inclinés
      const x0 = rnd() * N, y0 = rnd() * N, len = 6 + rnd() * 10, a = -Math.PI / 2 + (rnd() - 0.5) * 0.9;
      const c = rnd() < 0.5 ? [78, 150, 60] : [160, 226, 118];
      for (let s = 0; s < len; s++) {
        const i = at(Math.round(x0 + Math.cos(a) * s), Math.round(y0 + Math.sin(a) * s));
        set(i, c, 0.5 + 0.5 * s / len);
      }
    }
  }

  // image couleur
  const color = document.createElement('canvas'); color.width = color.height = N;
  const cctx = color.getContext('2d'), cimg = cctx.createImageData(N, N);
  // normal map (convention OpenGL, vert = haut) depuis la hauteur, en bouclant sur les bords
  const normal = document.createElement('canvas'); normal.width = normal.height = N;
  const nctx = normal.getContext('2d'), nimg = nctx.createImageData(N, N);
  const k = { Pavement: 5, Sandstone: 4, Sand: 2.5, Grass: 2 }[kind];
  for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) {
    const i = at(x, y), o = i * 4;
    cimg.data[o] = R[i]; cimg.data[o + 1] = G[i]; cimg.data[o + 2] = B[i]; cimg.data[o + 3] = 255;
    let nx = -(H[at(x + 1, y)] - H[at(x - 1, y)]) * k, ny = (H[at(x, y + 1)] - H[at(x, y - 1)]) * k, nz = 1;
    const l = Math.hypot(nx, ny, nz); nx /= l; ny /= l; nz /= l;
    nimg.data[o] = (nx * 0.5 + 0.5) * 255; nimg.data[o + 1] = (ny * 0.5 + 0.5) * 255; nimg.data[o + 2] = (nz * 0.5 + 0.5) * 255; nimg.data[o + 3] = 255;
  }
  cctx.putImageData(cimg, 0, 0); nctx.putImageData(nimg, 0, 0);
  return [color.toDataURL('image/png'), normal.toDataURL('image/png')];
}

(async () => {
  const browser = await chromium.launch();
  const page = await browser.newPage();
  for (const kind of ['Pavement', 'Sandstone', 'Sand', 'Grass']) {
    const [c, n] = await page.evaluate(draw, kind);
    fs.writeFileSync(path.join(__dirname, kind + '_color.png'), Buffer.from(c.split(',')[1], 'base64'));
    fs.writeFileSync(path.join(__dirname, kind + '_normal.png'), Buffer.from(n.split(',')[1], 'base64'));
  }
  await browser.close();
})();
