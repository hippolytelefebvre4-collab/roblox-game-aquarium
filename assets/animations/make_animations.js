// Génère les animations de pêche du personnage (R15) en vrais KeyframeSequence : assets/animations/<Nom>.rbxmx,
// puis `rojo build` les convertit en .rbxm (format téléversé sur Roblox par tools/upload_assets.js).
// Usage : node assets/animations/make_animations.js
//
// Angles en degrés, dans le repère de chaque articulation (Pose.CFrame = Transform) :
//   épaule X : 0 = bras le long du corps, 90 = tendu devant, 180 = levé ; coude X : plié vers l'avant ;
//   taille (Waist) X : + = penché en arrière, - = en avant ; Y : - = torse tourné vers la droite ;
//   cou (Neck) X : + = regarde en haut.
const fs = require('fs');
const path = require('path');
const { execFileSync } = require('child_process');

const OUT = __dirname;

// Hiérarchie des poses R15 (parent -> enfants) : seules les branches animées sont écrites.
const PARENT = {
	LowerTorso: 'HumanoidRootPart',
	UpperTorso: 'LowerTorso',
	Head: 'UpperTorso',
	RightUpperArm: 'UpperTorso',
	RightLowerArm: 'RightUpperArm',
	RightHand: 'RightLowerArm',
	LeftUpperArm: 'UpperTorso',
	LeftLowerArm: 'LeftUpperArm',
	LeftHand: 'LeftLowerArm',
};
// Nom court utilisé dans les définitions -> partie dont la pose porte le Transform de l'articulation.
const JOINT = { root: 'LowerTorso', waist: 'UpperTorso', neck: 'Head', rShoulder: 'RightUpperArm', rElbow: 'RightLowerArm', rWrist: 'RightHand',
	lShoulder: 'LeftUpperArm', lElbow: 'LeftLowerArm', lWrist: 'LeftHand' };

const EASING = { Linear: 0, Constant: 1, Elastic: 2, Cubic: 3, Bounce: 4, CubicV2: 5 };
const DIRECTION = { In: 0, Out: 1, InOut: 2 };
const PRIORITY = { Action2: 3 }; // au-dessus de l'animation « tenir un outil »

const rad = (d) => (d * Math.PI) / 180;
// Matrice de rotation X puis Y puis Z (comme CFrame.Angles) + translation.
function cframe([x = 0, y = 0, z = 0] = [], [px = 0, py = 0, pz = 0] = []) {
	const [a, b, c] = [rad(x), rad(y), rad(z)];
	const Rx = [[1, 0, 0], [0, Math.cos(a), -Math.sin(a)], [0, Math.sin(a), Math.cos(a)]];
	const Ry = [[Math.cos(b), 0, Math.sin(b)], [0, 1, 0], [-Math.sin(b), 0, Math.cos(b)]];
	const Rz = [[Math.cos(c), -Math.sin(c), 0], [Math.sin(c), Math.cos(c), 0], [0, 0, 1]];
	const mul = (A, B) => A.map((row) => [0, 1, 2].map((j) => row[0] * B[0][j] + row[1] * B[1][j] + row[2] * B[2][j]));
	const R = mul(mul(Rx, Ry), Rz);
	const n = (v) => (Math.abs(v) < 1e-9 ? 0 : +v.toFixed(6));
	return `<X>${n(px)}</X><Y>${n(py)}</Y><Z>${n(pz)}</Z>` +
		R.map((row, i) => row.map((v, j) => `<R${i}${j}>${n(v)}</R${i}${j}>`).join('')).join('');
}

let ref = 0;
const id = () => `RBX${(ref++).toString(16).toUpperCase()}`;
const esc = (s) => s.replace(/&/g, '&amp;').replace(/</g, '&lt;');

function pose(name, transform, children, easing) {
	const [style, dir] = easing;
	return `<Item class="Pose" referent="${id()}"><Properties><string name="Name">${esc(name)}</string>` +
		`<CoordinateFrame name="CFrame">${cframe(transform.rot, transform.pos)}</CoordinateFrame>` +
		`<token name="EasingDirection">${DIRECTION[dir]}</token><token name="EasingStyle">${EASING[style]}</token>` +
		`<float name="Weight">1</float></Properties>${children.join('')}</Item>`;
}

// Un keyframe : { t, ease: ['Cubic', 'InOut'], joints: { rShoulder: [x, y, z], root: { rot, pos } } }
function keyframe(kf, animated) {
	const transforms = {};
	for (const [short, value] of Object.entries(kf.joints)) {
		transforms[JOINT[short]] = Array.isArray(value) ? { rot: value } : value;
	}
	// toute articulation animée dans l'animation figure dans chaque keyframe (sinon elle saute à 0)
	for (const part of animated) transforms[part] ||= { rot: [0, 0, 0] };
	const needed = new Set(['HumanoidRootPart']);
	for (const part of animated) for (let p = part; p; p = PARENT[p]) needed.add(p);
	const build = (part) => {
		const kids = Object.keys(PARENT).filter((k) => PARENT[k] === part && needed.has(k)).map(build);
		return pose(part, transforms[part] || { rot: [0, 0, 0] }, kids, kf.ease || ['Cubic', 'InOut']);
	};
	return `<Item class="Keyframe" referent="${id()}"><Properties><string name="Name">${kf.name || 'Keyframe'}</string>` +
		`<float name="Time">${kf.t}</float></Properties>${build('HumanoidRootPart')}</Item>`;
}

function sequence(name, { loop = false, keyframes }) {
	const animated = new Set();
	for (const kf of keyframes) for (const short of Object.keys(kf.joints)) animated.add(JOINT[short]);
	const body = keyframes.map((kf) => keyframe(kf, animated)).join('');
	return `<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" version="4"><Item class="KeyframeSequence" referent="${id()}"><Properties>` +
		`<string name="Name">${name}</string><bool name="Loop">${loop}</bool><token name="Priority">${PRIORITY.Action2}</token>` +
		`</Properties>${body}</Item></roblox>\n`;
}

// ---------------------------------------------------------------- Animations

const ANIMS = {
	// Lancer (0,8 s) : armer la canne au-dessus de l'épaule en tournant le torse, puis fouetter vers l'avant.
	// Le marqueur « Release » (0,55 s) indique quand le flotteur part.
	FishCast: {
		keyframes: [
			{ t: 0, joints: { rShoulder: [80, 0, 0], rElbow: [20, 0, 0], waist: [0, 0, 0], lShoulder: [20, 0, 0], neck: [0, 0, 0] } },
			{ t: 0.35, ease: ['Cubic', 'Out'], joints: { rShoulder: [195, 0, -10], rElbow: [45, 0, 0], waist: [8, -22, 0], lShoulder: [45, 0, 15], neck: [5, 15, 0] } },
			{ t: 0.45, joints: { rShoulder: [200, 0, -10], rElbow: [50, 0, 0], waist: [10, -24, 0], lShoulder: [48, 0, 15], neck: [5, 15, 0] } },
			{ name: 'Release', t: 0.6, ease: ['Cubic', 'In'], joints: { rShoulder: [70, 0, 5], rElbow: [5, 0, 0], waist: [-14, 14, 0], lShoulder: [-15, 0, 0], neck: [-8, -5, 0] } },
			{ t: 0.8, ease: ['Cubic', 'Out'], joints: { rShoulder: [55, 0, 0], rElbow: [15, 0, 0], waist: [-4, 4, 0], lShoulder: [10, 0, 0], neck: [0, 0, 0] } },
		],
	},
	// Attente (boucle 2 s) : canne tenue basse, léger balancement et respiration.
	FishWait: {
		loop: true,
		keyframes: [
			{ t: 0, ease: ['Cubic', 'InOut'], joints: { rShoulder: [55, 0, 0], rElbow: [20, 0, 0], waist: [-2, 0, 0], lShoulder: [15, 0, 0] } },
			{ t: 1, ease: ['Cubic', 'InOut'], joints: { rShoulder: [60, 0, 3], rElbow: [24, 0, 0], waist: [1, 3, 0], lShoulder: [18, 0, 0] } },
			{ t: 2, ease: ['Cubic', 'InOut'], joints: { rShoulder: [55, 0, 0], rElbow: [20, 0, 0], waist: [-2, 0, 0], lShoulder: [15, 0, 0] } },
		],
	},
	// Combat (boucle 0,6 s) : penché en arrière, canne relevée qui tire par à-coups, main gauche qui mouline.
	FishFight: {
		loop: true,
		keyframes: [
			{ t: 0, joints: { rShoulder: [82, 0, 0], rElbow: [35, 0, 0], waist: [7, 4, 0], lShoulder: [70, 0, 25], lElbow: [60, 0, 0], neck: [-6, 0, 0], root: { rot: [0, 0, 0], pos: [0, -0.1, 0] } } },
			{ t: 0.15, joints: { rShoulder: [93, 0, 2], rElbow: [42, 0, 0], waist: [10, 2, 0], lShoulder: [85, 0, 35], lElbow: [75, 0, 0], neck: [-4, 0, 0], root: { rot: [0, 0, 0], pos: [0, -0.15, 0] } } },
			{ t: 0.3, joints: { rShoulder: [85, 0, 0], rElbow: [38, 0, 0], waist: [8, 5, 0], lShoulder: [75, 0, 45], lElbow: [55, 0, 0], neck: [-6, 0, 0], root: { rot: [0, 0, 0], pos: [0, -0.1, 0] } } },
			{ t: 0.45, joints: { rShoulder: [95, 0, -2], rElbow: [44, 0, 0], waist: [11, 3, 0], lShoulder: [62, 0, 30], lElbow: [70, 0, 0], neck: [-4, 0, 0], root: { rot: [0, 0, 0], pos: [0, -0.15, 0] } } },
			{ t: 0.6, joints: { rShoulder: [82, 0, 0], rElbow: [35, 0, 0], waist: [7, 4, 0], lShoulder: [70, 0, 25], lElbow: [60, 0, 0], neck: [-6, 0, 0], root: { rot: [0, 0, 0], pos: [0, -0.1, 0] } } },
		],
	},
	// Prise (1 s) : grand coup de canne vers le ciel, bras gauche levé de joie, puis retour.
	FishCatch: {
		keyframes: [
			{ t: 0, joints: { rShoulder: [110, 0, 0], rElbow: [40, 0, 0], waist: [15, 0, 0], lShoulder: [70, 0, 25], lElbow: [60, 0, 0], neck: [-5, 0, 0] } },
			{ t: 0.25, ease: ['Cubic', 'Out'], joints: { rShoulder: [175, 0, 0], rElbow: [10, 0, 0], waist: [20, 0, 0], lShoulder: [165, 0, -20], lElbow: [15, 0, 0], neck: [20, 0, 0] } },
			{ t: 0.6, joints: { rShoulder: [170, 0, 0], rElbow: [15, 0, 0], waist: [12, 0, 0], lShoulder: [170, 0, -25], lElbow: [10, 0, 0], neck: [15, 0, 0] } },
			{ t: 1, ease: ['Cubic', 'InOut'], joints: { rShoulder: [90, 0, 0], rElbow: [20, 0, 0], waist: [0, 0, 0], lShoulder: [0, 0, 0], lElbow: [0, 0, 0], neck: [0, 0, 0] } },
		],
	},
};

const rojo = process.env.ROJO || 'rojo';
for (const [name, def] of Object.entries(ANIMS)) {
	ref = 0;
	const xml = path.join(OUT, `${name}.rbxmx`);
	fs.writeFileSync(xml, sequence(name, def));
	// rojo build : .rbxmx (texte, relisible) -> .rbxm (binaire, téléversé)
	const project = path.join(OUT, `${name}.project.json`);
	fs.writeFileSync(project, JSON.stringify({ name, tree: { $path: `${name}.rbxmx` } }));
	try {
		execFileSync(rojo, ['build', project, '-o', path.join(OUT, `${name}.rbxm`)], { stdio: 'pipe' });
	} finally {
		fs.unlinkSync(project);
	}
	console.log(`${name} : ${def.keyframes.length} keyframes${def.loop ? ' (boucle)' : ''}`);
}
