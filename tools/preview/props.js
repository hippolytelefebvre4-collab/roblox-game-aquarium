// Copie en JavaScript de la géométrie des objets 3D du jeu, pour les voir sans Roblox.
// shortcut: copie manuelle de src/server/Map/Props.luau, AquariumService (coffre), EggModel et MapService (panneau) :
// à remettre en phase après chaque changement de forme. Passer à un export automatique si les objets changent souvent.
import * as THREE from 'three';

// ---------- mini CFrame (même repère que Roblox : Y en haut, l'avant = -Z) ----------
export const CF = (x = 0, y = 0, z = 0) => new THREE.Matrix4().makeTranslation(x, y, z);
// CFrame.Angles(rx, ry, rz) = Rx * Ry * Rz
export const ANG = (rx, ry, rz) => new THREE.Matrix4().makeRotationX(rx)
  .multiply(new THREE.Matrix4().makeRotationY(ry)).multiply(new THREE.Matrix4().makeRotationZ(rz));
export const mul = (...ms) => ms.reduce((a, b) => a.clone().multiply(b));
const pos = m => new THREE.Vector3().setFromMatrixPosition(m);
export function lookAt(from, to) { // CFrame.lookAt : -Z vers la cible
  const m = new THREE.Matrix4().lookAt(from, to, new THREE.Vector3(0, 1, 0));
  m.setPosition(from);
  return m;
}
const rad = d => d * Math.PI / 180;
const rgb = (r, g, b) => [r, g, b];
const lerp = (a, b, t) => a.map((v, i) => v + (b[i] - v) * t);

export const C = {
  wood: rgb(160, 110, 70), lightWood: rgb(222, 188, 140), darkWood: rgb(105, 72, 48), white: rgb(250, 247, 238),
  navy: rgb(38, 64, 110), gold: rgb(246, 202, 84), leaf: rgb(82, 178, 88), darkLeaf: rgb(48, 138, 72), trunk: rgb(150, 112, 74),
};

export class Random { // remplace Random.new(seed)
  constructor(seed) { this.s = seed; }
  NextNumber(a = 0, b = 1) { this.s = (this.s * 16807) % 2147483647; return a + (b - a) * (this.s - 1) / 2147483646; }
}

let scene = null;
export function setScene(s) { scene = s; }
// Part : Shape 'Block' | 'Ball' | 'Cylinder' (axe X comme Roblox) ; sphere = SpecialMesh sphère (ellipsoïde)
export function part({ Size, CFrame, Color, Shape = 'Block', Material = 'SmoothPlastic', sphere = false, Transparency = 0 }) {
  let geo;
  if (sphere) geo = new THREE.SphereGeometry(0.5, 32, 20).scale(Size[0], Size[1], Size[2]);
  else if (Shape === 'Ball') { const r = Math.min(...Size) / 2; geo = new THREE.SphereGeometry(r, 32, 20); }
  else if (Shape === 'Cylinder') { const r = Math.min(Size[1], Size[2]) / 2; geo = new THREE.CylinderGeometry(r, r, Size[0], 32).rotateZ(Math.PI / 2); }
  else geo = new THREE.BoxGeometry(...Size);
  const color = new THREE.Color(Color[0] / 255, Color[1] / 255, Color[2] / 255);
  const mat = new THREE.MeshStandardMaterial({
    color, roughness: Material === 'Metal' ? 0.35 : 0.8, metalness: Material === 'Metal' ? 0.5 : 0,
    emissive: Material === 'Neon' ? color : 0x000000, emissiveIntensity: Material === 'Neon' ? 1.2 : 0,
    transparent: Transparency > 0, opacity: 1 - Transparency,
  });
  const mesh = new THREE.Mesh(geo, mat);
  mesh.castShadow = mesh.receiveShadow = true;
  mesh.matrixAutoUpdate = false;
  mesh.matrix.copy(CFrame);
  scene.add(mesh);
  return mesh;
}
// Props.cylinder : cylindre debout
const cylinder = (cf, h, d, Color, extra = {}) => part({ Shape: 'Cylinder', Size: [h, d, d], CFrame: mul(cf, ANG(0, 0, rad(90))), Color, ...extra });
const ball = (cf, s, Color, extra = {}) => part({ Size: s, CFrame: cf, Color, ...(s[0] === s[1] && s[1] === s[2] ? { Shape: 'Ball' } : { sphere: true }), ...extra });

// ---------- Props.luau ----------
export function palm(cf, height, rng) {
  const lean = rad(rng.NextNumber(10, 24)) / 6, segment = height / 6;
  let c = mul(cf, ANG(0, rng.NextNumber(0, Math.PI * 2), 0));
  for (let i = 1; i <= 6; i++) {
    c = mul(c, ANG(lean, 0, 0));
    const width = 2.4 - i * 0.18;
    cylinder(mul(c, CF(0, segment / 2, 0)), segment + 0.4, width, i % 2 === 0 ? C.trunk : lerp(C.trunk, C.darkWood, 0.25));
    cylinder(mul(c, CF(0, segment * 0.08, 0)), 0.35, width + 0.25, C.darkWood);
    c = mul(c, CF(0, segment, 0));
  }
  const p = pos(c), crown = mul(CF(p.x, p.y, p.z), ANG(0, rng.NextNumber(0, Math.PI), 0));
  ball(crown, [2.2, 1.4, 2.2], C.darkLeaf);
  for (let k = 1; k <= 8; k++) {
    const color = k % 2 === 0 ? C.leaf : C.darkLeaf;
    let f = mul(crown, ANG(0, k * Math.PI / 4 + rng.NextNumber(-0.15, 0.15), 0), ANG(rad(rng.NextNumber(10, 24)), 0, 0));
    [[4.5, 2.2], [4, 2.6], [3, 1.5]].forEach((seg, idx) => {
      const j = idx + 1;
      f = mul(f, ANG(rad(-10 * j), 0, 0));
      part({ Size: [seg[1], 0.3, seg[0]], Color: color, CFrame: mul(f, CF(0, 0, -seg[0] / 2)) });
      if (j < 3) part({ Size: [0.25, 0.4, seg[0]], Color: lerp(C.darkLeaf, C.trunk, 0.3), CFrame: mul(f, CF(0, 0.05, -seg[0] / 2)) });
      f = mul(f, CF(0, 0, -seg[0] + 0.2));
    });
  }
  for (let k = 1; k <= 3; k++) { const a = k * Math.PI * 2 / 3; ball(mul(crown, CF(Math.cos(a) * 0.9, -0.9, Math.sin(a) * 0.9)), [1.2, 1.2, 1.2], C.darkWood); }
}

export function lamp(cf) {
  cylinder(mul(cf, CF(0, 0.3, 0)), 0.6, 2.4, C.navy);
  cylinder(mul(cf, CF(0, 0.9, 0)), 0.6, 1.6, C.navy);
  cylinder(mul(cf, CF(0, 5, 0)), 8.4, 0.6, C.navy);
  for (const y of [2, 6.5, 8.6]) cylinder(mul(cf, CF(0, y, 0)), 0.3, 0.95, C.gold, { Material: 'Metal' });
  part({ Size: [1.8, 0.3, 1.8], Color: C.navy, CFrame: mul(cf, CF(0, 9.25, 0)) });
  part({ Size: [1.2, 1.6, 1.2], Material: 'Neon', Color: rgb(255, 222, 150), CFrame: mul(cf, CF(0, 10.2, 0)) });
  for (const x of [-0.75, 0.75]) for (const z of [-0.75, 0.75]) part({ Size: [0.2, 1.8, 0.2], Color: C.navy, CFrame: mul(cf, CF(x, 10.2, z)) });
  part({ Size: [2.2, 0.35, 2.2], Color: C.navy, CFrame: mul(cf, CF(0, 11.2, 0)) });
  part({ Size: [1.4, 0.4, 1.4], Color: C.navy, CFrame: mul(cf, CF(0, 11.55, 0)) });
  ball(mul(cf, CF(0, 12, 0)), [0.6, 0.6, 0.6], C.gold, { Material: 'Metal' });
}

export function bench(cf) {
  [-0.65, 0, 0.65].forEach((z, i) => part({ Size: [6, 0.3, 0.55], Color: i === 1 ? C.wood : lerp(C.wood, C.lightWood, 0.2), CFrame: mul(cf, CF(0, 1.65, z)) }));
  [2.4, 3.2].forEach((y, i) => part({ Size: [6, 0.55, 0.25], Color: i === 0 ? C.wood : lerp(C.wood, C.lightWood, 0.2),
    CFrame: mul(cf, CF(0, y, 1.0 + (y - 2.4) * 0.18), ANG(rad(-12), 0, 0)) }));
  for (const x of [-2.6, 2.6]) {
    part({ Size: [0.3, 1.5, 0.3], Color: C.navy, CFrame: mul(cf, CF(x, 0.75, -0.7)) });
    part({ Size: [0.3, 3.5, 0.3], Color: C.navy, CFrame: mul(cf, CF(x, 1.75, 0.95), ANG(rad(-8), 0, 0)) });
    part({ Size: [0.35, 0.3, 2], Color: C.navy, CFrame: mul(cf, CF(x, 2.5, 0.1)) });
    part({ Size: [0.3, 0.9, 0.3], Color: C.navy, CFrame: mul(cf, CF(x, 2.05, -0.75)) });
  }
}

export function crate(cf, size) {
  const box = mul(cf, CF(0, size / 2, 0));
  part({ Size: [size, size, size], Color: C.lightWood, CFrame: box });
  const e = size * 0.14, h = size / 2 - size * 0.06;
  for (const a of [-1, 1]) for (const b of [-1, 1]) {
    part({ Size: [e, size + 0.05, e], Color: C.darkWood, CFrame: mul(box, CF(a * h, 0, b * h)) });
    part({ Size: [size + 0.05, e, e], Color: C.darkWood, CFrame: mul(box, CF(0, a * h, b * h)) });
    part({ Size: [e, e, size + 0.05], Color: C.darkWood, CFrame: mul(box, CF(a * h, b * h, 0)) });
  }
  for (const z of [-1, 1]) part({ Size: [size * 1.2, e * 0.9, 0.1], Color: C.wood, CFrame: mul(box, CF(0, 0, z * (size / 2 + 0.05)), ANG(0, 0, rad(45))) });
}

export function barrel(cf) {
  cylinder(mul(cf, CF(0, 0.55, 0)), 1.1, 2.3, C.wood);
  cylinder(mul(cf, CF(0, 1.6, 0)), 1.1, 2.6, C.wood);
  cylinder(mul(cf, CF(0, 2.65, 0)), 1.1, 2.3, C.wood);
  for (const [y, d] of [[0.35, 2.4], [1.2, 2.7], [2, 2.7], [2.85, 2.4]]) cylinder(mul(cf, CF(0, y, 0)), 0.22, d, C.navy, { Material: 'Metal' });
  cylinder(mul(cf, CF(0, 3.22, 0)), 0.06, 2.1, C.lightWood);
}

export function signpost(cf, targets) {
  const height = 4 + targets.length * 1.8;
  part({ Size: [0.8, height, 0.8], Color: C.wood, CFrame: mul(cf, CF(0, height / 2, 0)) });
  ball(mul(cf, CF(0, height + 0.3, 0)), [1.1, 1.1, 1.1], C.gold);
  cylinder(mul(cf, CF(0, 0.3, 0)), 0.6, 1.6, C.darkWood);
  targets.forEach((t, i) => {
    const k = i + 1, at = pos(cf).add(new THREE.Vector3(0, 2.6 + k * 1.8, 0));
    const boardCf = mul(lookAt(at, new THREE.Vector3(t.x, at.y, t.z)), ANG(0, rad(90), 0), CF(3.4, 0, 0));
    part({ Size: [7.2, 1.4, 0.3], Color: C.lightWood, CFrame: boardCf });
    part({ Size: [0.99, 0.99, 0.3], Color: C.lightWood, CFrame: mul(boardCf, CF(3.6, 0, 0), ANG(0, 0, rad(45))) });
    part({ Size: [7.2, 0.18, 0.34], Color: C.wood, CFrame: mul(boardCf, CF(0, -0.62, 0)) });
    part({ Size: [5, 0.5, 0.32], Color: C.darkWood, CFrame: mul(boardCf, CF(-0.3, 0.05, 0)) }); // à la place du texte
  });
}

// ---------- MapService : panneau d'affichage ----------
export function noticeBoard(boardCf, roofColor) {
  for (const x of [-6.5, 6.5]) part({ Size: [0.9, 10, 0.9], Color: C.wood, CFrame: mul(boardCf, CF(x, 0, 0)) });
  part({ Size: [12.1, 7, 0.6], Color: rgb(196, 150, 104), CFrame: boardCf });
  for (const y of [-3.6, 3.6]) part({ Size: [12.1, 0.4, 0.9], Color: C.darkWood, CFrame: mul(boardCf, CF(0, y, 0)) });
  for (const z of [-1, 1]) part({ Size: [15, 0.5, 2.2], Color: roofColor, CFrame: mul(boardCf, CF(0, 5.5, z * 0.95), ANG(rad(z * 28), 0, 0)) });
  part({ Shape: 'Cylinder', Size: [15.2, 0.5, 0.5], Color: C.white, CFrame: mul(boardCf, CF(0, 6.05, 0)) });
  for (let k = 1; k <= 6; k++) {
    const x = -4.5 + ((k - 1) % 3) * 4.5, y = k <= 3 ? 1.6 : -1.6;
    for (const z of [-0.36, 0.36]) part({ Size: [2.6, 2.4, 0.1], Color: k % 2 === 0 ? C.white : rgb(255, 240, 190),
      CFrame: mul(boardCf, CF(x, y, z), ANG(0, 0, rad((k % 3 - 1) * 6))) });
  }
}

// ---------- AquariumService : coffre ----------
export function chest(chestCf) {
  const gold = rgb(246, 202, 84), wood = rgb(160, 100, 58), darkWood = rgb(110, 66, 40);
  part({ Size: [5, 2.4, 3.5], Color: wood, CFrame: mul(chestCf, CF(0, 1.2, 0)) });
  const piece = (size, cf, color, Shape = 'Block') => part({ Size: size, CFrame: mul(chestCf, cf), Color: color, Shape, Material: color === gold ? 'Metal' : 'Wood' });
  piece([5, 3.5, 3.5], CF(0, 2.4, 0), darkWood, 'Cylinder');
  piece([5.2, 0.35, 3.7], CF(0, 0.18, 0), gold);
  piece([5.2, 0.3, 3.7], CF(0, 2.35, 0), gold);
  for (const x of [-1.7, 1.7]) {
    piece([0.45, 2.45, 3.62], CF(x, 1.2, 0), gold);
    piece([0.45, 3.62, 3.62], CF(x, 2.4, 0), gold, 'Cylinder');
  }
  piece([0.9, 1.1, 0.3], CF(0, 2.1, -1.85), gold);
  piece([0.2, 0.4, 0.1], CF(0, 2, -2.02), darkWood);
  [[-1, 4.1, -0.6], [-0.2, 4.2, 0.1], [0.8, 4.05, -0.4]].forEach((o, i) =>
    part({ Shape: 'Cylinder', Size: [0.2, 1, 1], Color: gold, Material: 'Metal', CFrame: mul(chestCf, CF(...o), ANG(0, i + 1, rad(70))) }));
}

// ---------- shared/EggModel.luau ----------
const SPOTS = [[0, 0.15], [1.3, -0.35], [2.4, 0.45], [3.6, -0.05], [4.9, 0.35], [5.6, -0.45]];
export function egg(cf, color, s = 1) {
  part({ Size: [2 * s, 2.1 * s, 2 * s], CFrame: cf, Color: color, sphere: true });
  part({ Size: [1.7 * s, 2.3 * s, 1.7 * s], CFrame: mul(cf, CF(0, 0.4 * s, 0)), Color: color, sphere: true });
  const spot = lerp(color, [255, 255, 255], 0.55);
  for (const [a, h] of SPOTS) {
    const y = h * 0.75 * s, r = Math.sqrt(1 - (y / (1.05 * s)) ** 2) * s * 0.97;
    const at = pos(mul(cf, CF(Math.cos(a) * r, y, Math.sin(a) * r))), center = pos(mul(cf, CF(0, y, 0)));
    part({ Size: [0.55 * s, 0.5 * s, 0.16 * s], CFrame: lookAt(at, center), Color: spot, sphere: true });
  }
}
