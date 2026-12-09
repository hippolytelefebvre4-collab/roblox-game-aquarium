// Génère les maillages low poly du décor en .glb (facettes plates, une pièce par couleur) dans assets/models/out/.
// Chaque fichier contient un ou plusieurs nœuds nommés (ex. « Foliage », « Trunk ») : à l'import Roblox, chaque nœud
// devient une MeshPart ; le jeu lit leurs MeshId (GameConfig.Meshes) et pose couleur et matériau en code.
// Usage : node assets/models/make_models.js
const fs = require('fs');
const path = require('path');

const OUT = path.join(__dirname, 'out');
fs.mkdirSync(OUT, { recursive: true });

// ---------------------------------------------------------------- Outils
function rng(seed) {
	let a = seed >>> 0;
	const f = () => {
		a = (a + 0x6d2b79f5) >>> 0;
		let t = a;
		t = Math.imul(t ^ (t >>> 15), t | 1);
		t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
		return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
	};
	f.range = (lo, hi) => lo + (hi - lo) * f();
	return f;
}
const v = (x, y, z) => [x, y, z];
const add = (a, b) => [a[0] + b[0], a[1] + b[1], a[2] + b[2]];
const sub = (a, b) => [a[0] - b[0], a[1] - b[1], a[2] - b[2]];
const mul = (a, k) => [a[0] * k, a[1] * k, a[2] * k];
const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
const len = (a) => Math.hypot(a[0], a[1], a[2]);
const norm = (a) => mul(a, 1 / (len(a) || 1));
const lerp = (a, b, t) => add(a, mul(sub(b, a), t));
function rotY(p, a) {
	const c = Math.cos(a), s = Math.sin(a);
	return [p[0] * c + p[2] * s, p[1], -p[0] * s + p[2] * c];
}
function rotX(p, a) {
	const c = Math.cos(a), s = Math.sin(a);
	return [p[0], p[1] * c - p[2] * s, p[1] * s + p[2] * c];
}
function rotZ(p, a) {
	const c = Math.cos(a), s = Math.sin(a);
	return [p[0] * c - p[1] * s, p[0] * s + p[1] * c, p[2]];
}

// Maillage à facettes plates : chaque triangle a ses 3 sommets et sa normale.
class Mesh {
	constructor(name, color) {
		this.name = name;
		this.color = color || [0.7, 0.7, 0.7];
		this.tris = [];
	}
	tri(a, b, c) {
		if (len(cross(sub(b, a), sub(c, a))) < 1e-9) return this;
		this.tris.push([a, b, c]);
		return this;
	}
	quad(a, b, c, d) {
		return this.tri(a, b, c).tri(a, c, d);
	}
	map(fn) {
		this.tris = this.tris.map((t) => t.map(fn));
		return this;
	}
	merge(other) {
		this.tris.push(...other.tris);
		return this;
	}
}

// Anneaux de sommets reliés (tronc, cône, branche) : rings = [[p...], ...] du bas vers le haut, même nombre de points.
function loft(m, rings, capBottom, capTop) {
	for (let r = 0; r < rings.length - 1; r++) {
		const A = rings[r], B = rings[r + 1], n = A.length;
		for (let i = 0; i < n; i++) {
			const j = (i + 1) % n;
			m.quad(A[i], A[j], B[j], B[i]);
		}
	}
	const fan = (ring, flip) => {
		const c = mul(ring.reduce((s, p) => add(s, p), [0, 0, 0]), 1 / ring.length);
		for (let i = 0; i < ring.length; i++) {
			const j = (i + 1) % ring.length;
			if (flip) m.tri(c, ring[i], ring[j]);
			else m.tri(c, ring[j], ring[i]);
		}
	};
	if (capBottom) fan(rings[0], false);
	if (capTop) fan(rings[rings.length - 1], true);
	return m;
}
function ring(center, radius, n, phase = 0, jitter = null) {
	const out = [];
	for (let i = 0; i < n; i++) {
		const a = phase + (i / n) * Math.PI * 2;
		const r = radius * (jitter ? jitter(i) : 1);
		out.push(add(center, [Math.cos(a) * r, 0, Math.sin(a) * r]));
	}
	return out;
}
// Ligne entre deux points : prisme effilé à n côtés (branches, tiges).
function tube(m, a, b, ra, rb, n = 6) {
	const axis = norm(sub(b, a));
	const ref = Math.abs(axis[1]) > 0.9 ? [1, 0, 0] : [0, 1, 0];
	const u = norm(cross(axis, ref)), w = cross(axis, u);
	const mk = (c, r) => {
		const out = [];
		for (let i = 0; i < n; i++) {
			const t = (i / n) * Math.PI * 2;
			out.push(add(c, add(mul(u, Math.cos(t) * r), mul(w, Math.sin(t) * r))));
		}
		return out;
	};
	return loft(m, [mk(a, ra), mk(b, rb)], true, true);
}

// Icosphère (sommets partagés pendant la construction, puis facettes plates).
function icosphere(sub_) {
	const t = (1 + Math.sqrt(5)) / 2;
	let verts = [[-1, t, 0], [1, t, 0], [-1, -t, 0], [1, -t, 0], [0, -1, t], [0, 1, t], [0, -1, -t], [0, 1, -t], [t, 0, -1], [t, 0, 1], [-t, 0, -1], [-t, 0, 1]].map(norm);
	let faces = [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8], [3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]];
	for (let s = 0; s < sub_; s++) {
		const cache = {};
		const mid = (a, b) => {
			const k = a < b ? a + '_' + b : b + '_' + a;
			if (cache[k] === undefined) {
				cache[k] = verts.length;
				verts.push(norm(mul(add(verts[a], verts[b]), 0.5)));
			}
			return cache[k];
		};
		const nf = [];
		for (const [a, b, c] of faces) {
			const ab = mid(a, b), bc = mid(b, c), ca = mid(c, a);
			nf.push([a, ab, ca], [b, bc, ab], [c, ca, bc], [ab, bc, ca]);
		}
		faces = nf;
	}
	return { verts, faces };
}
function noise3(r, k = 5, freq = [1.5, 3.5]) {
	const waves = [];
	for (let i = 0; i < k; i++) waves.push({ w: mul(norm([r() - 0.5, r() - 0.5, r() - 0.5]), r.range(freq[0], freq[1])), p: r() * 6.28, a: 1 / (i + 1) });
	const tot = waves.reduce((s, w) => s + w.a, 0);
	return (p) => waves.reduce((s, w) => s + w.a * Math.sin(dot(p, w.w) + w.p), 0) / tot;
}

// ---------------------------------------------------------------- Écriture glb
function writeGlb(file, meshes) {
	const bins = [], accessors = [], views = [], gmeshes = [], nodes = [], materials = [];
	let offset = 0;
	const push = (buf, target) => {
		const pad = (4 - (buf.length % 4)) % 4;
		views.push({ buffer: 0, byteOffset: offset, byteLength: buf.length, target });
		bins.push(buf, Buffer.alloc(pad));
		offset += buf.length + pad;
		return views.length - 1;
	};
	for (const m of meshes) {
		const n = m.tris.length * 3;
		const pos = new Float32Array(n * 3), nor = new Float32Array(n * 3);
		const min = [Infinity, Infinity, Infinity], max = [-Infinity, -Infinity, -Infinity];
		m.tris.forEach((t, i) => {
			const fn = norm(cross(sub(t[1], t[0]), sub(t[2], t[0])));
			t.forEach((p, k) => {
				for (let d = 0; d < 3; d++) {
					pos[(i * 3 + k) * 3 + d] = p[d];
					nor[(i * 3 + k) * 3 + d] = fn[d];
					min[d] = Math.min(min[d], p[d]);
					max[d] = Math.max(max[d], p[d]);
				}
			});
		});
		const pv = push(Buffer.from(pos.buffer), 34962), nv = push(Buffer.from(nor.buffer), 34962);
		accessors.push({ bufferView: pv, componentType: 5126, count: n, type: 'VEC3', min, max });
		accessors.push({ bufferView: nv, componentType: 5126, count: n, type: 'VEC3' });
		materials.push({ name: m.name, pbrMetallicRoughness: { baseColorFactor: [...m.color, 1], metallicFactor: 0, roughnessFactor: 1 } });
		gmeshes.push({ name: m.name, primitives: [{ attributes: { POSITION: accessors.length - 2, NORMAL: accessors.length - 1 }, material: materials.length - 1 }] });
		nodes.push({ name: m.name, mesh: gmeshes.length - 1 });
	}
	const bin = Buffer.concat(bins);
	const json = { asset: { version: '2.0', generator: 'make_models.js' }, scene: 0, scenes: [{ nodes: nodes.map((_, i) => i) }], nodes, meshes: gmeshes, materials, accessors, bufferViews: views, buffers: [{ byteLength: bin.length }] };
	let js = Buffer.from(JSON.stringify(json));
	js = Buffer.concat([js, Buffer.alloc((4 - (js.length % 4)) % 4, 0x20)]);
	const header = Buffer.alloc(12);
	header.writeUInt32LE(0x46546c67, 0);
	header.writeUInt32LE(2, 4);
	header.writeUInt32LE(12 + 8 + js.length + 8 + bin.length, 8);
	const ch = (buf, type) => {
		const h = Buffer.alloc(8);
		h.writeUInt32LE(buf.length, 0);
		h.writeUInt32LE(type, 4);
		return Buffer.concat([h, buf]);
	};
	fs.writeFileSync(path.join(OUT, file + '.glb'), Buffer.concat([header, ch(js, 0x4e4f534a), ch(bin, 0x004e4942)]));
	const tris = meshes.reduce((s, m) => s + m.tris.length, 0);
	console.log(file.padEnd(16), String(tris).padStart(5), 'tri', meshes.map((m) => m.name).join(', '));
	return tris;
}

// ---------------------------------------------------------------- Modèles

// Rocher facetté : icosphère déformée, base aplatie, mousse sur les faces tournées vers le ciel.
function rock(seed, opts = {}) {
	const r = rng(seed);
	const n = noise3(r, 5, [1.2, 3]);
	const { verts, faces } = icosphere(opts.smooth ? 2 : 1);
	const sq = opts.squash || [r.range(1, 1.35), r.range(0.6, 0.85), r.range(0.8, 1.1)];
	const P = verts.map((p) => {
		const k = 1 + (opts.bump ?? 0.28) * n(p);
		let q = [p[0] * k * sq[0], p[1] * k * sq[1], p[2] * k * sq[2]];
		if (q[1] < -0.25) q[1] = -0.25 - (q[1] + 0.25) * 0.15; // base presque plate, posée au sol
		return q;
	});
	const body = new Mesh('Rock', [0.35, 0.37, 0.45]);
	const moss = new Mesh('Moss', [0.3, 0.55, 0.3]);
	for (const [a, b, c] of faces) {
		const A = P[a], B = P[b], C = P[c];
		body.tri(A, B, C);
		const fn = norm(cross(sub(B, A), sub(C, A)));
		if (opts.moss !== false && fn[1] > 0.72) {
			const o = mul(fn, 0.035);
			moss.tri(add(A, o), add(B, o), add(C, o));
		}
	}
	return opts.moss === false ? [body] : [body, moss];
}

// Sapin : tronc hexagonal + 4 ou 5 jupes irrégulières, légèrement penchées, de plus en plus étroites.
function pine(seed, tiers) {
	const r = rng(seed);
	const trunk = new Mesh('Trunk', [0.3, 0.2, 0.14]);
	const fol = new Mesh('Foliage', [0.12, 0.3, 0.26]);
	const H = 10;
	loft(trunk, [ring([0, 0, 0], 0.42, 6), ring([0, H * 0.3, 0], 0.3, 6)], true, true);
	let lean = [0, 0, 0];
	for (let i = 0; i < tiers; i++) {
		const t = i / (tiers - 1);
		const y0 = H * (0.18 + t * 0.6);
		const rad = (2.6 - t * 1.75) * r.range(0.9, 1.1);
		const h = (H * 0.34) * (1 - t * 0.35);
		lean = add(lean, [r.range(-0.12, 0.12), 0, r.range(-0.12, 0.12)]);
		const sides = 7 + (i % 2);
		const phase = r() * 6;
		const base = ring(add([0, y0, 0], lean), rad, sides, phase, () => r.range(0.85, 1.12)).map((p, k) => add(p, [0, r.range(-0.35, 0.05) - (k % 2) * 0.25, 0]));
		const inner = ring(add([0, y0 + 0.25, 0], lean), rad * 0.45, sides, phase);
		const apex = add([0, y0 + h, 0], add(lean, [r.range(-0.15, 0.15), 0, r.range(-0.15, 0.15)]));
		for (let k = 0; k < sides; k++) {
			const j = (k + 1) % sides;
			fol.tri(base[k], apex, base[j]);
			fol.quad(base[j], inner[j], inner[k], base[k]); // dessous : la jupe ne laisse pas voir à travers
		}
	}
	return [trunk, fol];
}

// Corail branchu : branches effilées qui se divisent, boules aux extrémités.
function coralBranch(seed) {
	const r = rng(seed);
	const m = new Mesh('Coral', [1, 0.45, 0.4]);
	const tips = new Mesh('Tips', [1, 0.75, 0.6]);
	const grow = (p, dir, radius, depth) => {
		const l = r.range(0.7, 1.1) * (0.6 + depth * 0.25);
		const q = add(p, mul(dir, l));
		tube(m, p, q, radius, radius * 0.72, 5);
		if (depth === 0) {
			const s = icosphere(0);
			for (const [a, b, c] of s.faces) tips.tri(...[a, b, c].map((i) => add(q, mul(s.verts[i], radius * 1.35))));
			return;
		}
		const kids = depth > 1 ? 2 : r() < 0.5 ? 2 : 3;
		for (let i = 0; i < kids; i++) {
			const d = norm(add(dir, [r.range(-0.8, 0.8), r.range(0.1, 0.5), r.range(-0.8, 0.8)]));
			grow(q, d, radius * 0.72, depth - 1);
		}
	};
	grow([0, 0, 0], [0, 1, 0], 0.32, 3);
	return [m, tips];
}

// Corail en éventail : grille plate ondulée (épaisse), bord irrégulier.
function coralFan(seed) {
	const r = rng(seed);
	const m = new Mesh('Fan', [0.75, 0.35, 1]);
	const stem = new Mesh('Stem', [0.45, 0.2, 0.6]);
	const NA = 9, NR = 5, th = 0.06;
	const P = [];
	for (let i = 0; i <= NR; i++) {
		P.push([]);
		for (let j = 0; j <= NA; j++) {
			const a = Math.PI * (0.1 + 0.8 * (j / NA));
			const rad = (0.25 + (2.4 * i) / NR) * (i === NR ? r.range(0.85, 1.05) : 1);
			P[i].push([Math.cos(a) * rad, Math.sin(a) * rad + 0.3, Math.sin(j * 1.3 + i) * 0.18 * (i / NR)]);
		}
	}
	for (let i = 0; i < NR; i++)
		for (let j = 0; j < NA; j++) {
			const a = P[i][j], b = P[i][j + 1], c = P[i + 1][j + 1], d = P[i + 1][j];
			const o = [0, 0, th];
			m.quad(add(a, o), add(b, o), add(c, o), add(d, o));
			m.quad(sub(d, o), sub(c, o), sub(b, o), sub(a, o));
		}
	tube(stem, [0, 0, 0], [0, 0.6, 0], 0.18, 0.12, 5);
	return [m, stem];
}

// Algue : ruban effilé qui ondule (le client la balance autour de sa base).
function seaweed(seed) {
	const r = rng(seed);
	const m = new Mesh('Weed', [0.25, 0.7, 0.35]);
	const N = 7, H = 4;
	let prevL, prevR;
	for (let i = 0; i <= N; i++) {
		const t = i / N;
		const w = 0.35 * (1 - t * 0.85);
		const x = Math.sin(t * 4 + seed) * 0.35 * t;
		const z = Math.cos(t * 3 + seed) * 0.15 * t;
		const L = [x - w, t * H, z], R = [x + w, t * H, z + 0.08];
		if (prevL) {
			m.quad(prevL, prevR, R, L);
			m.quad(L, R, prevR, prevL);
		}
		prevL = L;
		prevR = R;
	}
	return [m];
}

// Coquillages : conque en spirale et coquille Saint-Jacques côtelée.
function conch() {
	const m = new Mesh('Shell', [1, 0.8, 0.7]);
	const rings_ = [];
	for (let i = 0; i <= 10; i++) {
		const t = i / 10;
		const rad = 0.55 * (1 - t) + 0.04;
		rings_.push(ring([Math.sin(t * 6) * 0.1 * (1 - t), t * 1.6, 0], rad, 7, t * 2.2, (k) => (k % 2 ? 0.85 : 1)));
	}
	loft(m, rings_, true, true);
	return [m];
}
function scallop() {
	const m = new Mesh('Scallop', [1, 0.7, 0.75]);
	const N = 9;
	const hinge = [0, 0, -0.5];
	for (let j = 0; j < N; j++) {
		const a0 = Math.PI * (0.12 + (0.76 * j) / N), a1 = Math.PI * (0.12 + (0.76 * (j + 1)) / N);
		const mid = (a0 + a1) / 2;
		const p0 = [Math.cos(a0), 0.08, Math.sin(a0) - 0.5], p1 = [Math.cos(a1), 0.08, Math.sin(a1) - 0.5];
		const pm = [Math.cos(mid) * 1.04, 0.32, Math.sin(mid) * 1.04 - 0.5];
		m.tri(hinge, pm, p0).tri(hinge, p1, pm);
		m.tri(hinge, p0, [p0[0], 0, p0[2]]).tri(hinge, [p1[0], 0, p1[2]], p1);
	}
	return [m];
}

// Grappe de cristaux : prismes hexagonaux à pointe, inclinés en éventail.
function crystals(seed) {
	const r = rng(seed);
	const m = new Mesh('Crystal', [0.6, 0.9, 1]);
	const k = 5;
	for (let i = 0; i < k; i++) {
		const h = r.range(1.2, 2.6) * (i === 0 ? 1.4 : 1);
		const rad = r.range(0.22, 0.38);
		const tilt = i === 0 ? 0 : r.range(0.25, 0.6);
		const yaw = (i / k) * Math.PI * 2 + r.range(-0.3, 0.3);
		const tf = (p) => rotY(rotX(p, tilt), yaw);
		const b = ring([0, -0.2, 0], rad, 6).map(tf), t = ring([0, h, 0], rad, 6).map(tf);
		loft(m, [b, t], true, false);
		const apex = tf([0, h + rad * 1.8, 0]);
		for (let s = 0; s < 6; s++) m.tri(t[s], apex, t[(s + 1) % 6]);
	}
	return [m];
}

// Arche de pierre : demi-tore bosselé.
function arch(seed) {
	const r = rng(seed);
	const n = noise3(r, 4, [1, 2.5]);
	const m = new Mesh('Arch', [0.45, 0.42, 0.5]);
	const R = 2.2, rr = 0.6, NA = 12, NS = 7;
	const rings_ = [];
	for (let i = 0; i <= NA; i++) {
		const a = Math.PI * (-0.08 + (1.16 * i) / NA);
		const c = [Math.cos(a) * R, Math.sin(a) * R, 0];
		const out = [Math.cos(a), Math.sin(a), 0];
		const rg = [];
		for (let s = 0; s < NS; s++) {
			const b = (s / NS) * Math.PI * 2;
			const dir = add(mul(out, Math.cos(b)), [0, 0, Math.sin(b)]);
			const p = add(c, mul(dir, rr * (1 + 0.3 * n(add(c, dir)))));
			rg.push(p);
		}
		rings_.push(rg);
	}
	loft(m, rings_, true, true);
	return [m];
}

// Épave miniature : coque en barque, mât cassé penché, planches de pont.
function wreck() {
	const hull = new Mesh('Hull', [0.42, 0.27, 0.17]);
	const deck = new Mesh('Deck', [0.6, 0.42, 0.26]);
	const mast = new Mesh('Mast', [0.33, 0.22, 0.15]);
	const rings_ = [];
	const N = 8;
	for (let i = 0; i <= N; i++) {
		const t = i / N; // de la poupe à la proue (z)
		const w = Math.sin(Math.PI * Math.min(0.97, t * 0.92 + 0.06)) * 1.1;
		const z = -2.2 + 4.4 * t;
		const rise = 0.25 * Math.pow(Math.abs(t - 0.45) * 2, 2);
		rings_.push([[w, 1 + rise, z], [w * 0.8, 0.35, z], [0, 0, z], [-w * 0.8, 0.35, z], [-w, 1 + rise, z]]);
	}
	for (let i = 0; i < N; i++)
		for (let k = 0; k < 4; k++) {
			const a = rings_[i][k], b = rings_[i][k + 1], c = rings_[i + 1][k + 1], d = rings_[i + 1][k];
			hull.quad(a, d, c, b).quad(a, b, c, d);
		}
	for (let i = 0; i < N; i++) {
		const a = rings_[i], b = rings_[i + 1];
		deck.quad(add(a[3], [0, 0.3, 0]), add(a[1], [0, 0.3, 0]), add(b[1], [0, 0.3, 0]), add(b[3], [0, 0.3, 0]));
	}
	tube(mast, [0, 0.4, -0.3], rotZ([0, 3, -0.3], 0.35), 0.13, 0.1, 6);
	tube(mast, rotZ([0, 2.2, -0.3], 0.35), add(rotZ([0, 2.2, -0.3], 0.35), [1.1, 0.2, 0.1]), 0.07, 0.06, 5);
	return [hull, deck, mast];
}

// Sable : plaque carrée (1 × 1) avec ondulations douces, bords descendus pour se fondre au fond.
function sand() {
	const m = new Mesh('Sand', [0.95, 0.85, 0.6]);
	const N = 14;
	const h = (x, z) => {
		const edge = Math.min(1, (0.5 - Math.max(Math.abs(x), Math.abs(z))) * 12);
		return (0.025 * Math.sin(x * 38 + Math.sin(z * 9) * 1.5) + 0.02) * Math.max(0, edge);
	};
	for (let i = 0; i < N; i++)
		for (let j = 0; j < N; j++) {
			const x0 = -0.5 + i / N, x1 = -0.5 + (i + 1) / N, z0 = -0.5 + j / N, z1 = -0.5 + (j + 1) / N;
			const a = [x0, h(x0, z0), z0], b = [x1, h(x1, z0), z0], c = [x1, h(x1, z1), z1], d = [x0, h(x0, z1), z1];
			m.tri(a, d, c).tri(a, c, b);
		}
	return [m];
}

// Socle de présentation des cannes : octogone à deux gradins, chanfreins, anneau lumineux à part.
function pedestal() {
	const stone = new Mesh('Stone', [0.2, 0.22, 0.32]);
	const trim = new Mesh('Trim', [0.5, 0.52, 0.65]);
	const glowRing = new Mesh('Glow', [0.4, 0.9, 1]);
	const o = Math.PI / 8;
	loft(stone, [ring([0, 0, 0], 1.25, 8, o), ring([0, 0.35, 0], 1.25, 8, o), ring([0, 0.45, 0], 1.1, 8, o)], true, false);
	loft(trim, [ring([0, 0.45, 0], 1.1, 8, o), ring([0, 0.5, 0], 1.0, 8, o)], false, false);
	loft(stone, [ring([0, 0.5, 0], 0.86, 8, o), ring([0, 1.15, 0], 0.86, 8, o), ring([0, 1.25, 0], 0.95, 8, o), ring([0, 1.35, 0], 0.95, 8, o), ring([0, 1.4, 0], 0.88, 8, o)], true, true);
	// anneau lumineux à plat sur le dessus (tore aplati)
	const R = 0.66, rw = 0.08, N = 16;
	for (let i = 0; i < N; i++) {
		const a0 = (i / N) * Math.PI * 2, a1 = ((i + 1) / N) * Math.PI * 2;
		const p = (a, r) => [Math.cos(a) * r, 1.42, Math.sin(a) * r];
		glowRing.quad(p(a0, R - rw), p(a0, R + rw), p(a1, R + rw), p(a1, R - rw));
	}
	return [stone, trim, glowRing];
}

// ---------------------------------------------------------------- Sortie
let total = 0;
const out = (name, meshes) => (total += writeGlb(name, meshes));
out('PineA', pine(11, 4));
out('PineB', pine(23, 5));
out('PineC', pine(37, 4));
out('RockA', rock(5));
out('RockB', rock(8, { squash: [1.4, 0.55, 0.9] }));
out('RockC', rock(13, { squash: [0.9, 1.1, 0.85], bump: 0.35 }));
out('Pebble', rock(21, { smooth: true, bump: 0.12, moss: false, squash: [1.1, 0.75, 1] }));
out('CoralBranch', coralBranch(3));
out('CoralBranch2', coralBranch(9));
out('CoralFan', coralFan(4));
out('Seaweed', seaweed(1));
out('Conch', conch());
out('Scallop', scallop());
out('Crystals', crystals(6));
out('Arch', arch(2));
out('Wreck', wreck());
out('Sand', sand());
out('Pedestal', pedestal());
console.log('total', total, 'triangles');
