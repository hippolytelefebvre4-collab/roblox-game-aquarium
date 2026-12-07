// Rend l'aperçu en PNG sans serveur : node tools/preview/render.js [dossier de sortie]
// Il faut three.js : npm i three (n'importe où au-dessus de ce dossier, ou NODE_PATH).
const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');
const here = __dirname, out = process.argv[2] || here;
const threeFile = path.join(path.dirname(require.resolve('three', { paths: [here, process.cwd(), ...(process.env.NODE_PATH || '').split(':').map(p => path.dirname(p))] })), 'three.module.js');
const files = { 'three.module.js': threeFile };
(async () => {
  const browser = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
  const page = await browser.newPage({ viewport: { width: 1280, height: 720 } });
  await page.route('http://preview.local/**', route => {
    const rel = decodeURIComponent(new URL(route.request().url()).pathname.slice(1));
    const file = files[rel] || (rel.startsWith('ground/') ? path.join(here, '../../assets', rel) : path.join(here, rel));
    const type = { '.js': 'text/javascript', '.html': 'text/html', '.png': 'image/png' }[path.extname(file)];
    route.fulfill({ body: fs.readFileSync(file), contentType: type });
  });
  page.on('pageerror', e => console.error('erreur page :', e.message));
  for (const view of ['all', 'small', 'tall', 'nature']) {
    await page.goto('http://preview.local/index.html?view=' + view);
    await page.waitForFunction(() => document.title === 'prêt', null, { timeout: 60000 });
    await page.screenshot({ path: path.join(out, `apercu-${view}.png`) });
  }
  await browser.close();
})();
