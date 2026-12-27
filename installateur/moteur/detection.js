'use strict';
// Trouve le jeu, DFHack et les réglages ; dit ce qui manque. N'écrit rien.
const fs = require('node:fs'), path = require('node:path'), os = require('node:os'), { execFileSync } = require('node:child_process');
const existe = (p) => { try { fs.accessSync(p); return true; } catch { return false; } };
const lire = (p) => { try { return fs.readFileSync(p); } catch { return null; } };
const reel = (p) => { try { return fs.realpathSync(p); } catch { return p; } };
const environnement = () => ({ plateforme: process.platform === 'win32' ? 'windows' : 'linux', maison: os.homedir(), env: process.env });

// Steam en Flatpak ou Snap a son propre « dossier du joueur » : le jeu y range ses réglages.
const PRIVES = ['.var/app/com.valvesoftware.Steam', 'snap/steam/common'];
const sous = (p, d) => p === d || p.startsWith(d + path.sep);
function racinesSteam({ plateforme, maison, env }) {
  if (plateforme === 'linux') return ['.local/share/Steam', '.steam/steam', '.steam/root', '.var/app/com.valvesoftware.Steam/.local/share/Steam', 'snap/steam/common/.local/share/Steam'].map((x) => path.join(maison, x));
  const L = [];
  for (const [cle, nom] of [['HKCU\\Software\\Valve\\Steam', 'SteamPath'], ['HKLM\\SOFTWARE\\WOW6432Node\\Valve\\Steam', 'InstallPath']]) {
    try { const m = /REG_SZ\s+(.+)/.exec(execFileSync('reg', ['query', cle, '/v', nom], { encoding: 'utf8', windowsHide: true, timeout: 5000 })); if (m) L.push(m[1].trim()); } catch { /* clé absente */ }
  }
  L.push(path.join(env['ProgramFiles(x86)'] || 'C:\\Program Files (x86)', 'Steam'));
  return L;
}
function bibliotheques(e, racines = racinesSteam(e)) {
  const L = [];
  for (const r of racines) {
    if (!existe(r)) continue;
    L.push(r);
    const v = lire(path.join(r, 'steamapps', 'libraryfolders.vdf'));
    if (v) for (const m of v.toString('utf8').matchAll(/"path"\s+"((?:[^"\\]|\\.)*)"/g)) L.push(m[1].replace(/\\(.)/g, '$1'));
  }
  return [...new Set(L.map(reel))].filter(existe);
}
const executable = (jeu, plateforme) => path.join(jeu, plateforme === 'windows' ? 'Dwarf Fortress.exe' : 'dwarfort');
function chercherJeux(e = environnement()) {
  return bibliotheques(e).map((b) => path.join(b, 'steamapps', 'common', 'Dwarf Fortress')).filter((j) => existe(executable(j, e.plateforme)) || existe(executable(j, 'windows')));
}

function versionDF(jeu, plateforme) {
  const b = lire(executable(jeu, plateforme));
  if (!b) return null;
  const n = lire(path.join(jeu, 'release notes.txt')), m = n && /Release notes for (\d+\.\d+)/.exec(n.toString('latin1'));
  if (b.includes('\x0053.18\x00', 0, 'latin1')) return '53.18';
  return m && m[1] !== '53.18' ? m[1] : '?';
}
// Dossier du joueur tel que le jeu le voit, s'il n'est pas l'habituel ; sinon null.
function maisonPrivee(jeu, e) {
  if (e.plateforme !== 'linux') return null;
  const j = reel(jeu), possede = (racines) => bibliotheques(e, racines).some((b) => sous(j, b));
  for (const x of PRIVES) { const d = reel(path.join(e.maison, x)); if (sous(j, d)) return d; }
  if (possede(['.local/share/Steam', '.steam/steam', '.steam/root'].map((x) => path.join(e.maison, x)))) return null;
  const x = PRIVES.find((d) => possede([path.join(e.maison, d, '.local/share/Steam')]));
  return x ? reel(path.join(e.maison, x)) : null;
}
function dossierHack(jeu, plateforme, e) {
  const ini = lire(path.join(jeu, 'dfhooks_dfhack.ini'));
  if (!ini) return null;
  const l = ini.toString('utf8').split(/\r?\n/).map((x) => x.trim()).find((x) => /dfhooks_dfhack\.(so|dll)$/i.test(x));
  if (!l) return null;
  const f = path.resolve(jeu, plateforme === 'windows' ? l : l.replace(/\\/g, '/'));
  if (existe(f)) return path.dirname(f);
  const privee = e && maisonPrivee(jeu, e), f2 = privee && sous(f, e.maison) ? path.join(privee, path.relative(e.maison, f)) : null; // chemin écrit depuis le Flatpak
  if (f2 && existe(f2)) return path.dirname(f2);
  const voisin = path.join(path.dirname(jeu), 'DFHack', 'hack'); // bibliothèque déplacée depuis : DFHack est toujours à côté
  return existe(path.join(voisin, path.basename(f.replace(/\\/g, '/')))) ? voisin : null;
}
function versionDFHack(hack, plateforme) {
  const b = hack && lire(path.join(hack, plateforme === 'windows' ? 'dfhack.dll' : 'libdfhack.so'));
  const m = b && /\0(\d+\.\d+-r\d+[a-z0-9.]*)\0/.exec(b.toString('latin1'));
  return m ? m[1] : null;
}
function dossierPrefs(jeu, e) {
  const { plateforme, maison, env } = e;
  if (existe(path.join(jeu, 'prefs', 'portable.txt'))) return path.join(jeu, 'prefs');
  const privee = maisonPrivee(jeu, e);
  const base = privee ? path.join(privee, '.local', 'share') : plateforme === 'windows' ? env.APPDATA || path.join(maison, 'AppData', 'Roaming') : env.XDG_DATA_HOME && path.isAbsolute(env.XDG_DATA_HOME) ? env.XDG_DATA_HOME : path.join(maison, '.local', 'share');
  return path.join(base, 'Bay 12 Games', 'Dwarf Fortress', 'prefs');
}
function jeuOuvert(plateforme) {
  if (plateforme === 'windows') {
    try { return /Dwarf Fortress\.exe/i.test(execFileSync('tasklist', ['/FI', 'IMAGENAME eq Dwarf Fortress.exe', '/NH'], { encoding: 'latin1', windowsHide: true, timeout: 10000 })); } catch { return false; }
  }
  for (const p of fs.readdirSync('/proc')) if (/^\d+$/.test(p)) {
    const c = lire(`/proc/${p}/comm`);
    if (c && /^(dwarfort|Dwarf Fortress)/.test(c.toString())) return true;
  }
  return false;
}
function modsManquants(jeu, collection) {
  const steamapps = path.dirname(path.dirname(jeu));
  if (path.basename(path.dirname(jeu)) !== 'common' || !existe(path.join(steamapps, 'workshop'))) return null;
  return collection.filter((m) => !existe(path.join(steamapps, 'workshop', 'content', '975370', m.id, 'info.txt')));
}
const existant = (d) => (existe(d) || path.dirname(d) === d ? d : existant(path.dirname(d))); // le dossier lui-même, ou son premier parent présent
const ecrivable = (d) => { try { const f = path.join(d, `.pgm-essai-${process.pid}`); fs.writeFileSync(f, ''); fs.unlinkSync(f); return true; } catch { return false; } };

// etat : ok | attention (n'empêche pas d'installer) | bloque
function examiner(jeu, manifeste, e = environnement(), sondes = {}) {
  const w = e.plateforme, lignes = [], plus = (id, etat, code, valeur) => lignes.push({ id, etat, code, valeur });
  const ouvert = (sondes.jeuOuvert || jeuOuvert)(w);
  const r = { jeu, hack: null, prefs: null, lignes, ok: false };
  if (!existe(executable(jeu, w))) { plus('jeu', 'bloque', w === 'linux' && existe(executable(jeu, 'windows')) ? 'JEU_WINDOWS_SOUS_LINUX' : 'JEU_ABSENT', jeu); return r; }
  const v = versionDF(jeu, w);
  plus('jeu', v === manifeste.df ? 'ok' : 'bloque', v === manifeste.df ? 'JEU_OK' : 'JEU_VERSION', v);
  r.hack = dossierHack(jeu, w, e);
  const h = versionDFHack(r.hack, w);
  plus('dfhack', h === manifeste.dfhack ? 'ok' : 'bloque', !r.hack ? 'DFHACK_ABSENT' : h === manifeste.dfhack ? 'DFHACK_OK' : 'DFHACK_VERSION', h);
  if (existe(path.join(jeu, 'dffr')) && w === 'windows' || ['dfhooks_dfint.dll', 'dfint_hook.dll', 'libdfhooks_dfint.so'].some((f) => existe(path.join(jeu, f)))) plus('traduction', 'bloque', 'AUTRE_TRADUCTION');
  r.prefs = dossierPrefs(jeu, e);
  const mq = modsManquants(jeu, manifeste.collection), total = manifeste.collection.length;
  if (mq === null) plus('mods', 'attention', 'MODS_INCONNUS', { total });
  else plus('mods', mq.length ? 'attention' : 'ok', mq.length ? 'MODS_MANQUENT' : 'MODS_OK', { presents: total - mq.length, total, manquants: mq.map((m) => m.nom) });
  plus('ferme', ouvert ? 'bloque' : 'ok', ouvert ? 'JEU_OUVERT' : 'JEU_FERME');
  if (![jeu, r.hack, r.prefs].filter(Boolean).map(existant).every(ecrivable)) plus('droits', 'bloque', 'ECRITURE_REFUSEE');
  r.ok = lignes.every((l) => l.etat !== 'bloque');
  return r;
}
module.exports = { environnement, chercherJeux, examiner, dossierHack, versionDF, versionDFHack, dossierPrefs, jeuOuvert, bibliotheques };
