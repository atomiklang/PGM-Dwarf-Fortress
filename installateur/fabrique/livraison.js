'use strict';
// Rassemble les fichiers livrés pour un système, avec leurs empreintes. Usage : node livraison.js linux|windows <sortie>
const fs = require('node:fs'), path = require('node:path'), crypto = require('node:crypto');
const ICI = path.resolve(__dirname, '..'), DEPOT = path.resolve(ICI, '..');
const INTERDIT = /(^|\/)\.claude(\/|$)|\.avant|\.bak$|\.sauvegarde|~$|\.orig$/;
const sha = (b) => crypto.createHash('sha256').update(b).digest('hex');

function liste(plateforme) {
  const win = plateforme === 'windows', L = [];
  const un = (source, zone, dest, garder) => L.push({ source: path.join(DEPOT, source), zone, dest, ...(garder ? { garder } : {}) });
  const dossier = (source, zone, dest, filtre = () => true) => {
    const base = path.join(DEPOT, source);
    for (const e of fs.readdirSync(base, { withFileTypes: true }).sort((a, b) => (a.name < b.name ? -1 : 1))) {
      const s = path.join(source, e.name), d = path.posix.join(dest, e.name);
      if (INTERDIT.test('/' + e.name)) continue;
      if (e.isDirectory()) dossier(s, zone, d, filtre);
      else if (e.isFile() && filtre(e.name)) un(s, zone, d);
    }
  };
  // Licences des œuvres reprises, posées avec les fichiers qu'elles couvrent.
  for (const [source, nom] of [['LICENSE.txt', 'PGM.txt'], ['CREDITS.md', 'CREDITS.md'], ['lumieres/dfhack-src/LICENSE.rst', 'DFHack.rst'], ['lumieres/amont/LICENSE', 'Dynamic-Lighting.txt'], ['carte/LICENSE', 'Worldmap-Zoom.txt'], ['carte/THIRD_PARTY_NOTICES.md', 'Worldmap-Zoom-tiers.md'], ['polices/amont/LICENSE-stb.txt', 'stb.txt'], ['police/OFL-Recursive.txt', 'Recursive-OFL.txt'], ...(win ? [['traduction/vendor/minhook/LICENSE.txt', 'MinHook.txt']] : [])])
    un(source, 'jeu', 'tradfr/licences/' + nom);
  // La police d'abord : les réglages y font référence et le jeu plante sans elle.
  un('police/pgm_recursive.png', 'jeu', 'data/art/pgm_recursive.png');
  if (win) un('traduction/sortie/dfhooks_pgm.dll', 'jeu', 'dfhooks_pgm.dll');
  else un('traduction/sortie/libdfhooks_tradfr.so', 'jeu', 'libdfhooks_tradfr.so');
  un('traduction/donnees/dictionnaire.csv', 'jeu', 'tradfr/dictionnaire.csv');
  un('traduction/donnees/modeles.txt', 'jeu', 'tradfr/modeles.txt');
  un('installateur/donnees/reglages.txt', 'jeu', 'tradfr/reglages.txt', true);
  dossier('art', 'jeu', 'tradfr', (n) => n.endsWith('.png'));
  for (const m of ['animations', 'lumieres', 'musique', 'polices', 'qualite', 'visuel'])
    un(win ? `lumieres/sortie/windows/pgm-${m}.plug.dll` : `${m}/sortie/pgm-${m}.plug.so`, 'hack', `plugins/pgm-${m}.plug.${win ? 'dll' : 'so'}`);
  un(win ? 'lumieres/sortie/windows/worldmap-zoom-render.plug.dll' : 'carte/sortie/worldmap-zoom-render.plug.so', 'hack', `plugins/worldmap-zoom-render.plug.${win ? 'dll' : 'so'}`);
  dossier('carte/hack/lua', 'hack', 'lua');
  dossier('lumieres/amont/data', 'hack', 'data/pgm-lumieres');
  dossier('scripts_modinstalled', 'config', 'scripts');
  dossier('installateur/donnees/scripts', 'config', 'scripts');
  dossier('installateur/donnees/init', 'config', 'init');
  return L;
}

function assembler(plateforme, sortie, version) {
  if (!['linux', 'windows'].includes(plateforme)) throw new Error('système inconnu : ' + plateforme);
  fs.rmSync(sortie, { recursive: true, force: true });
  const vus = new Set(), fichiers = [];
  for (const f of liste(plateforme)) {
    const cle = f.zone + '/' + f.dest;
    if (INTERDIT.test(cle)) throw new Error('fichier interdit : ' + cle);
    if (vus.has(cle.toLowerCase())) throw new Error('livré deux fois : ' + cle);
    vus.add(cle.toLowerCase());
    const b = fs.readFileSync(f.source), c = path.join(sortie, 'fichiers', f.zone, f.dest);
    fs.mkdirSync(path.dirname(c), { recursive: true });
    fs.writeFileSync(c, b);
    fichiers.push({ zone: f.zone, dest: f.dest, sha256: sha(b), taille: b.length, ...(f.garder ? { garder: true } : {}) });
  }
  const lire = (n) => fs.readFileSync(path.join(ICI, 'donnees', n), 'latin1');
  const manifeste = {
    version, plateforme, df: '53.18', dfhack: '53.18-r1', marqueur: 200,
    dossiers: plateforme === 'windows' ? [{ zone: 'jeu', dest: 'pgm-hook' }] : [],
    reglages: JSON.parse(lire('reglages.json')), anciens: JSON.parse(lire('anciens.json')),
    presets: JSON.parse(fs.readFileSync(path.join(ICI, 'donnees/presets.json'), 'utf8')),
    collection: JSON.parse(fs.readFileSync(path.join(ICI, 'donnees/collection.json'), 'utf8')),
    monde: lire('monde-pgm.txt'), mondesOrigine: lire('mondes-origine.txt'), fichiers,
  };
  fs.writeFileSync(path.join(sortie, 'manifeste.json'), JSON.stringify(manifeste));
  return manifeste;
}
module.exports = { assembler, liste, INTERDIT };
if (require.main === module) {
  const [, , p, s] = process.argv;
  const m = assembler(p, path.resolve(s), require('../package.json').version);
  console.log(`${p} : ${m.fichiers.length} fichiers, ${(m.fichiers.reduce((a, f) => a + f.taille, 0) / 1e6).toFixed(1)} Mo`);
}
