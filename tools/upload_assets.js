// Téléverse images (.png), modèles 3D (.glb, .fbx) et animations (.rbxm) sur Roblox via l'API Assets d'Open Cloud.
// Les identifiants obtenus vont dans assets/uploaded.json (fichier -> id + empreinte) et src/shared/AssetIds.luau.
// Un fichier déjà envoyé et inchangé (même empreinte SHA-256) n'est pas renvoyé.
//
// Clé : variable d'environnement ROBLOX_ASSETS_API_KEY (jamais écrite dans un fichier).
// Permissions de la clé (Creator Dashboard > Open Cloud > API Keys) : Assets API -> Read + Write.
//
// Usage :
//   node tools/upload_assets.js                 -> tout assets/models/out
//   node tools/upload_assets.js fichier1 ...    -> les fichiers donnés (images ou modèles)
//   node tools/upload_assets.js --dry-run ...   -> liste ce qui serait envoyé, sans réseau
const fs = require('fs');
const path = require('path');
const crypto = require('crypto');

const ROOT = path.join(__dirname, '..');
const LEDGER = path.join(ROOT, 'assets', 'uploaded.json');
const LUAU = path.join(ROOT, 'src', 'shared', 'AssetIds.luau');
const CREATOR = { userId: process.env.ROBLOX_CREATOR_ID || '5160820548' }; // propriétaire de la place
const API = 'https://apis.roblox.com/assets/v1';

const TYPES = {
	'.png': { assetType: 'Image', mime: 'image/png', section: 'Images' },
	'.glb': { assetType: 'Model', mime: 'model/gltf-binary', section: 'Models' },
	'.fbx': { assetType: 'Model', mime: 'model/fbx', section: 'Models' },
	'.rbxm': { assetType: 'Animation', mime: 'model/x-rbxm', section: 'Animations' }, // KeyframeSequence (assets/animations)
};

const args = process.argv.slice(2);
const dryRun = args.includes('--dry-run');
let files = args.filter((a) => a !== '--dry-run');
if (files.length === 0) {
	const dir = path.join(ROOT, 'assets', 'models', 'out');
	files = fs.readdirSync(dir).filter((f) => TYPES[path.extname(f).toLowerCase()]).map((f) => path.join(dir, f));
}

const rel = (f) => path.relative(ROOT, path.resolve(f)).split(path.sep).join('/');
const ledger = fs.existsSync(LEDGER) ? JSON.parse(fs.readFileSync(LEDGER, 'utf8')) : {};
const sha = (f) => crypto.createHash('sha256').update(fs.readFileSync(f)).digest('hex');

function fail(status, body) {
	if (status === 401 || status === 403) {
		console.error(`\nRefusé (${status}). Dans le Creator Dashboard > Open Cloud > API Keys, vérifie que la clé a :`);
		console.error('  - Assets API : Read et Write (asset:read, asset:write) ;');
		console.error('  - ton compte comme propriétaire autorisé (même compte que la place) ;');
		console.error("  - ton adresse IP dans « Accepted IP Addresses » (ou 0.0.0.0/0).");
	}
	throw new Error(`HTTP ${status} : ${body.slice(0, 400)}`);
}

async function upload(file, key) {
	const type = TYPES[path.extname(file).toLowerCase()];
	const name = path.basename(file, path.extname(file));
	const form = new FormData();
	form.append('request', JSON.stringify({ assetType: type.assetType, displayName: name, description: 'Faire pousser un aquarium', creationContext: { creator: CREATOR } }));
	form.append('fileContent', new Blob([fs.readFileSync(file)], { type: type.mime }), path.basename(file));
	const res = await fetch(`${API}/assets`, { method: 'POST', headers: { 'x-api-key': key }, body: form });
	const text = await res.text();
	if (!res.ok) fail(res.status, text);
	let op = JSON.parse(text);
	// L'envoi rend une opération : on attend qu'elle se termine pour avoir l'id.
	for (let i = 0; !op.done && i < 60; i++) {
		await new Promise((r) => setTimeout(r, 1000 + i * 250));
		const id = op.operationId || op.path.split('/').pop();
		const poll = await fetch(`${API}/operations/${id}`, { headers: { 'x-api-key': key } });
		const body = await poll.text();
		if (!poll.ok) fail(poll.status, body);
		op = JSON.parse(body);
	}
	if (!op.done) throw new Error(`${name} : opération toujours en cours après l'attente`);
	if (op.error) throw new Error(`${name} : ${JSON.stringify(op.error)}`);
	return Number(op.response.assetId);
}

function writeLuau() {
	const sections = {};
	for (const [file, e] of Object.entries(ledger)) {
		(sections[e.section] ||= {})[path.basename(file, path.extname(file))] = e.id;
	}
	let out = '-- Généré par tools/upload_assets.js à partir de assets/uploaded.json : ne pas modifier à la main.\n-- Modèles : ids d\'assets Model (chargés par le serveur avec InsertService:LoadAsset).\n\nreturn {\n';
	for (const s of Object.keys(sections).sort()) {
		out += `\t${s} = {\n`;
		for (const k of Object.keys(sections[s]).sort()) out += `\t\t${k} = ${sections[s][k]},\n`;
		out += '\t},\n';
	}
	fs.writeFileSync(LUAU, out + '}\n');
}

(async () => {
	const todo = files.filter((f) => {
		const e = ledger[rel(f)];
		return !(e && e.sha256 === sha(f));
	});
	console.log(`${files.length} fichier(s), ${todo.length} à envoyer.`);
	if (dryRun) return todo.forEach((f) => console.log('  ' + rel(f)));
	if (todo.length === 0) return writeLuau();
	const key = process.env.ROBLOX_ASSETS_API_KEY;
	if (!key) {
		console.error('ROBLOX_ASSETS_API_KEY absente de l\'environnement.');
		process.exit(1);
	}
	for (const f of todo) {
		const id = await upload(f, key);
		ledger[rel(f)] = { id, section: TYPES[path.extname(f).toLowerCase()].section, sha256: sha(f) };
		fs.writeFileSync(LEDGER, JSON.stringify(ledger, null, '\t') + '\n'); // sauvegarde après chaque envoi
		console.log(`  ${rel(f)} -> ${id}`);
	}
	writeLuau();
	console.log('assets/uploaded.json et src/shared/AssetIds.luau à jour.');
})().catch((e) => {
	console.error(e.message);
	process.exit(1);
});
