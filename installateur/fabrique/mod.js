'use strict';
// Rassemble le mod à publier sur le Workshop. Usage : node mod.js <sortie>
const fs = require('node:fs'), path = require('node:path');
const { INTERDIT } = require('./livraison.js');
const DEPOT = path.resolve(__dirname, '..', '..');
const CONTENU = ['info.txt', 'LICENSE.txt', 'CREDITS.md', 'CREDITS-INTERFACE.txt', 'CREDITS-lumieres.txt', 'preview.png', 'art', 'graphics', 'objects', 'police', 'scripts', 'scripts_modactive', 'scripts_modinstalled', 'sound'];
function assemblerMod(sortie) {
  fs.rmSync(sortie, { recursive: true, force: true });
  const L = [];
  const copier = (r) => {
    const s = path.join(DEPOT, r);
    if (INTERDIT.test('/' + r) || /^art\/.*\.(py|lua)$/.test(r)) return;   // les outils de dessin restent chez nous
    if (fs.statSync(s).isDirectory()) { fs.readdirSync(s).forEach((n) => copier(path.posix.join(r, n))); return; }
    fs.mkdirSync(path.dirname(path.join(sortie, r)), { recursive: true });
    fs.copyFileSync(s, path.join(sortie, r));
    L.push(r);
  };
  CONTENU.forEach(copier);
  return L.sort();
}
module.exports = { assemblerMod };
if (require.main === module) {
  if (!process.argv[2]) { console.error('usage : node mod.js <sortie>'); process.exit(2); }
  const L = assemblerMod(path.resolve(process.argv[2]));
  console.log(`${L.length} fichiers, ${(L.reduce((n, f) => n + fs.statSync(path.join(DEPOT, f)).size, 0) / 1e6).toFixed(1)} Mo`);
}
