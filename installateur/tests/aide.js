'use strict';
const fs = require('node:fs'), path = require('node:path'), os = require('node:os'), { sha } = require('../moteur/transaction.js');
const ecrire = (p, s) => { fs.mkdirSync(path.dirname(p), { recursive: true }); fs.writeFileSync(p, s); };
const DONNEES = path.join(__dirname, '..', 'donnees');

// Faux jeu, avec espaces et accents dans les chemins. DFHack à côté du jeu (Steam) ou dedans (Classique).
function fauxJeu({ plateforme = 'linux', steam = true, df = '53.18', dfhack = '53.18-r1', prefs = true, portable = false } = {}) {
  const base = fs.mkdtempSync(path.join(os.tmpdir(), 'pgm é ')), w = plateforme === 'windows', nl = w ? '\r\n' : '\n';
  const commun = path.join(base, 'Bibliothèque', 'steamapps', 'common'), jeu = path.join(commun, 'Dwarf Fortress');
  const hack = steam ? path.join(commun, 'DFHack', 'hack') : path.join(jeu, 'hack');
  ecrire(path.join(jeu, w ? 'Dwarf Fortress.exe' : 'dwarfort'), `xx\0${df}\0yy`);
  ecrire(path.join(jeu, 'release notes.txt'), `Release notes for ${df} (x):\n`);
  ecrire(path.join(jeu, 'data', 'art', 'curses.png'), 'png');
  ecrire(path.join(hack, 'plugins', 'autre.plug.so'), 'x');
  ecrire(path.join(hack, w ? 'dfhack.dll' : 'libdfhack.so'), `a\0${dfhack}\0b`);
  const crochet = w ? 'dfhooks_dfhack.dll' : 'libdfhooks_dfhack.so';
  ecrire(path.join(hack, crochet), 'c');
  ecrire(path.join(jeu, 'dfhooks_dfhack.ini'), steam ? path.join(hack, crochet) : 'hack/' + crochet);
  ecrire(path.join(jeu, 'dfhack-config', 'init', 'dfhack.init'), '# a moi\nkeybinding add Ctrl-K "x"\n');
  const maison = path.join(base, 'maison'), env = { plateforme, maison, env: w ? { APPDATA: path.join(maison, 'Roaming') } : {} };
  const dp = portable ? path.join(jeu, 'prefs') : path.join(maison, w ? 'Roaming' : '.local/share', 'Bay 12 Games', 'Dwarf Fortress', 'prefs');
  if (portable) ecrire(path.join(dp, 'portable.txt'), 'x');
  if (prefs) {
    ecrire(path.join(dp, 'init.txt'), ['[SOUND:YES]', '[FONT:curses_640x300.png]', '[G_FPS_CAP:50]', ''].join(nl));
    ecrire(path.join(dp, 'd_init.txt'), ['[AUTOSAVE:SEASONAL]', '[SPECIFIC_SEED_CAP:200]', ''].join(nl));
  }
  ecrire(path.join(maison, 'sauvegarde.sav'), 'partie');
  return { base, jeu, hack, prefs: dp, env, fin: () => fs.rmSync(base, { recursive: true, force: true }) };
}

function fauxPaquet(base, plateforme, version = '2.0.0', plus = {}) {
  const d = path.join(base, 'paquet ' + version);
  const F = {
    'jeu/data/art/pgm_recursive.png': 'police', 'jeu/tradfr/dictionnaire.csv': 'dico ' + version, 'jeu/tradfr/reglages.txt': 'reglages ' + version,
    'hack/plugins/pgm-visuel.plug.so': 'plug ' + version, 'hack/lua/pgm/boucle.lua': 'b',
    'config/scripts/tradfr/socle.lua': 's ' + version, 'config/init/dfhack.pgm.init': 'tradfr/socle\n', ...plus,
  };
  const fichiers = Object.entries(F).map(([k, s]) => {
    const [zone, ...r] = k.split('/');
    ecrire(path.join(d, 'fichiers', k), s);
    return { zone, dest: r.join('/'), sha256: sha(Buffer.from(s)), taille: s.length, ...(k.endsWith('reglages.txt') ? { garder: true } : {}) };
  });
  const j = (n) => JSON.parse(fs.readFileSync(path.join(DONNEES, n), 'utf8')), t = (n) => fs.readFileSync(path.join(DONNEES, n), 'latin1');
  ecrire(path.join(d, 'manifeste.json'), JSON.stringify({
    version, plateforme, df: '53.18', dfhack: '53.18-r1', marqueur: 200, dossiers: plateforme === 'windows' ? [{ zone: 'jeu', dest: 'pgm-hook' }] : [],
    reglages: j('reglages.json'), anciens: j('anciens.json'), presets: j('presets.json'), collection: j('collection.json'), monde: t('monde-pgm.txt'), mondesOrigine: t('mondes-origine.txt'), fichiers,
  }));
  return d;
}

// Empreinte de tout un dossier (contenu et droits), hors paquets d'essai.
function photo(d, r = {}, b = d) {
  for (const e of fs.readdirSync(d, { withFileTypes: true })) {
    const p = path.join(d, e.name);
    if (e.name.startsWith('paquet ')) continue;
    if (e.isDirectory()) { r[path.relative(b, p) + '/'] = 'd'; photo(p, r, b); } else r[path.relative(b, p)] = sha(fs.readFileSync(p)) + (fs.statSync(p).mode & 0o777).toString(8);
  }
  return r;
}
module.exports = { fauxJeu, fauxPaquet, photo, ecrire, ferme: { jeuOuvert: () => false } };
