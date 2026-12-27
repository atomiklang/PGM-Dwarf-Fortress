'use strict';
const fs = require('node:fs'), path = require('node:path');
const D = require('./detection.js'), T = require('./textes.js'), { Transaction, DOSSIER, sha, lire } = require('./transaction.js');
const L1 = 'latin1';
// Fichiers créés en jeu par PGM : retirés à la désinstallation. Les préférences du joueur (dfhack-config) restent.
const PRODUITS = {
  jeu: ['tradfr/langue', 'tradfr/langue-defaut', 'tradfr/installe.json', 'tradfr/langue_demande', 'tradfr/tradfr.log', 'tradfr/manquants.txt', 'tradfr/manquants-dfhack.txt', 'tradfr/brut.txt', 'tradfr/quetes.log', 'tradfr/touches.txt', 'pgm-hook/windows.log', 'pgm-hook/language.txt'],
};
const erreur = (code, plus) => Object.assign(new Error(code), { code, ...plus });
const zonesDe = (r) => ({ jeu: r.jeu, hack: r.hack, config: path.join(r.jeu, 'dfhack-config'), prefs: r.prefs });
const lireManifeste = (paquet) => JSON.parse(fs.readFileSync(path.join(paquet, 'manifeste.json'), 'utf8'));
const respirer = () => new Promise((r) => setImmediate(r)); // laisse la fenêtre se dessiner

function fichiersSous(p) {
  let s;
  try { s = fs.lstatSync(p); } catch { return []; }
  if (!s.isDirectory()) return [p];
  return fs.readdirSync(p).flatMap((n) => fichiersSous(path.join(p, n)));
}
function retirerVides(d) {
  try {
    for (const n of fs.readdirSync(d)) { const p = path.join(d, n); if (fs.lstatSync(p).isDirectory()) retirerVides(p); }
    fs.rmdirSync(d);
  } catch { /* pas vide */ }
}

// Les textes du joueur : où ils sont, comment y mettre nos lignes et les en retirer.
function textes(m) {
  const reglage = (n) => ({
    id: n, zone: 'prefs', dest: n, etape: 'reglages',
    poser: (t, mem) => T.poserReglages(t ?? '', m.reglages[n], mem),
    retirer: (t, mem) => T.retirerReglages(t, mem), vide: (t) => !t.trim(), // absent : le jeu lit d'abord ses valeurs d'origine, nos lignes suffisent
  });
  return [
    { id: 'presets', zone: 'config', dest: 'mod-manager.json', etape: 'presets', enc: 'utf8', poser: (t, mem) => T.poserPresets(t, m.presets, mem), retirer: T.retirerPresets, vide: (t) => t.trim() === '[]' },
    {
      id: 'monde', zone: 'prefs', dest: 'world_gen.txt', etape: 'presets',
      poser: (t) => ({ texte: T.ajouterMonde(t, m.monde, m.mondesOrigine), memoire: { bloc: m.monde } }),
      retirer: (t, mem) => T.retirerMonde(t, mem.bloc), vide: (t) => t.trim() === m.mondesOrigine.trim(),
    },
    ...Object.keys(m.reglages).map(reglage),
  ];
}

async function executer(t, ops, sondes, progres) {
  for (const [i, o] of ops.entries()) {
    if (sondes && sondes.avantEcriture) sondes.avantEcriture(o, i);
    t.ecrire(o);
    progres({ etape: o.etape, fait: i + 1, total: ops.length });
    if (i % 4 === 0) await respirer();
  }
}

async function installer({ jeu, langue, paquet, env = D.environnement(), sondes }, progres = () => {}) {
  if (!['fr', 'en'].includes(langue)) throw erreur('LANGUE_INCONNUE');
  const m = lireManifeste(paquet);
  if (m.plateforme !== env.plateforme) throw erreur('MAUVAIS_PAQUET');
  progres({ etape: 'verification', fait: 0, total: 1 });
  const r = D.examiner(jeu, m, env, sondes);
  if (!r.ok) throw erreur('BLOQUE', { lignes: r.lignes });
  const t = new Transaction(zonesDe(r));
  t.ouvrir();
  try {
    const avant = t.journal(), posesAvant = new Map((avant ? avant.fichiers : []).map((f) => [f.zone + '/' + f.dest, f]));
    const ops = [], copies = [], fichiers = [], gardes = [], videsApres = [], memoire = {};
    const copier = (dest, donnees) => copies.push({ etape: 'sauvegarde', zone: 'jeu', dest: `${DOSSIER}/${dest}`, donnees });
    const garder = (zone, dest, b) => { copier(`modifies/${zone}/${dest}`, b); gardes.push(`${zone}/${dest}`); };

    for (const f of m.fichiers) {
      const cle = f.zone + '/' + f.dest, b = fs.readFileSync(path.join(paquet, 'fichiers', f.zone, f.dest));
      if (sha(b) !== f.sha256) throw erreur('PAQUET_ABIME', { fichier: cle });
      const la = lire(t.chemin(f.zone, f.dest)), hla = la && sha(la), p = posesAvant.get(cle);
      posesAvant.delete(cle);
      if (la && hla !== f.sha256 && !(p && p.sha === hla)) { // présent, et pas posé par nous tel quel
        if (f.garder) { if (p) fichiers.push(p); continue; }
        garder(f.zone, f.dest, la);
      }
      fichiers.push({ zone: f.zone, dest: f.dest, sha: f.sha256 });
      if (hla !== f.sha256) ops.push({ etape: { hack: 'modules', config: 'scripts', jeu: 'traduction' }[f.zone], zone: f.zone, dest: f.dest, donnees: b });
    }
    for (const f of posesAvant.values()) { // livrés par la version d'avant, plus par celle-ci
      const la = lire(t.chemin(f.zone, f.dest));
      if (!la) continue;
      if (sha(la) !== f.sha) garder(f.zone, f.dest, la);
      ops.push({ etape: 'scripts', zone: f.zone, dest: f.dest, donnees: null });
    }
    for (const [zone, l] of Object.entries(m.anciens)) for (const x of l) {
      const racine = t.chemin(zone, x);
      for (const p of fichiersSous(racine)) ops.push({ etape: 'scripts', zone, dest: path.relative(t.zones[zone], p), donnees: null });
      if (fs.existsSync(racine) && fs.lstatSync(racine).isDirectory()) videsApres.push(racine);
    }
    for (const x of textes(m)) {
      const enc = x.enc || L1, b = lire(t.chemin(x.zone, x.dest)), p = avant && avant.textes[x.id];
      const { texte, memoire: mem } = x.poser(b ? b.toString(enc) : null, p ? p.memoire : null);
      const neuf = Buffer.from(texte, enc), original = `originaux/${x.dest}`;
      if (!p && b) copier(original, b);
      memoire[x.id] = {
        cree: p ? p.cree : !b,
        original: p ? (b && sha(b) === p.sha ? p.original : null) : b ? `${DOSSIER}/${original}` : null, // rendu tel quel seulement si rien n'a bougé depuis
        memoire: mem, sha: sha(neuf),
      };
      if (!b || !b.equals(neuf)) ops.push({ etape: x.etape, zone: x.zone, dest: x.dest, donnees: neuf });
    }
    const ini = lire(t.chemin('config', 'init/dfhack.init'));
    if (ini) {
      const n = Buffer.from(T.nettoyerInit(ini.toString(L1)), L1);
      if (!n.equals(ini)) { copier('modifies/config/init/dfhack.init', ini); ops.push({ etape: 'scripts', zone: 'config', dest: 'init/dfhack.init', donnees: n }); }
    }
    // Langue : le choix fait ici s'applique partout, y compris à un réglage déjà pris en jeu.
    const marquer = (dest, s) => ops.push({ etape: 'fin', zone: 'jeu', dest, donnees: Buffer.from(s) });
    marquer('tradfr/langue-defaut', langue + '\n');
    marquer('tradfr/langue', langue + '\n');
    const rg = lire(t.chemin('config', 'tradfr/reglages.json'));
    if (rg) {
      try {
        const j = JSON.parse(rg.toString('utf8'));
        if (j.langue && j.langue !== langue) ops.push({ etape: 'fin', zone: 'config', dest: 'tradfr/reglages.json', donnees: Buffer.from(JSON.stringify({ ...j, langue })) });
      } catch { /* illisible : le socle le réécrira */ }
    }
    marquer('tradfr/installe.json', JSON.stringify({ version: m.marqueur, installateur: m.version }) + '\n');

    const tout = [...copies, ...ops];
    progres({ etape: 'sauvegarde', fait: 0, total: tout.length });
    t.preparer(tout);
    const crees = new Set([...(avant ? avant.crees : []), ...t.crees]);
    await executer(t, tout, sondes, progres);
    for (const d of m.dossiers) {
      const p = t.chemin(d.zone, d.dest);
      if (!fs.existsSync(p)) { fs.mkdirSync(p, { recursive: true }); crees.add(p); }
    }
    t.valider({ format: 1, version: m.version, plateforme: m.plateforme, langue, zones: t.zones, fichiers, textes: memoire, crees: [...crees], date: new Date().toISOString() });
    videsApres.forEach(retirerVides);
    return { version: m.version, avant: avant && avant.version, gardes, lignes: r.lignes };
  } catch (e) { t.annuler(); throw e; } finally { t.fermer(); }
}

async function desinstaller({ jeu, paquet, env = D.environnement(), sondes = {} }, progres = () => {}) {
  if ((sondes.jeuOuvert || D.jeuOuvert)(env.plateforme)) throw erreur('BLOQUE', { lignes: [{ id: 'ferme', etat: 'bloque', code: 'JEU_OUVERT' }] });
  const m = lireManifeste(paquet), dossier = path.join(jeu, DOSSIER);
  if (!['journal.json', 'en-cours.json'].some((n) => fs.existsSync(path.join(dossier, n)))) throw erreur('PAS_INSTALLE');
  const t = new Transaction({ jeu });
  t.ouvrir();
  try {
    const j = t.journal();
    if (!j) throw erreur('PAS_INSTALLE');
    t.zones = zonesNotees(j, jeu, env);
    const ops = [], gardes = [];
    // Les réglages d'abord, la police en dernier : le jeu ne doit jamais demander une police absente.
    for (const x of textes(m)) {
      const s = j.textes[x.id], enc = x.enc || L1, b = lire(t.chemin(x.zone, x.dest));
      if (!s || !b) continue;
      let neuf = s.original && sha(b) === s.sha ? lire(t.chemin('jeu', s.original)) : null;
      if (!neuf) {
        const texte = x.retirer(b.toString(enc), s.memoire);
        neuf = s.cree && x.vide && x.vide(texte) ? null : Buffer.from(texte, enc);
      }
      if (!neuf || !neuf.equals(b)) ops.push({ etape: 'reglages', zone: x.zone, dest: x.dest, donnees: neuf });
    }
    for (const f of [...j.fichiers].reverse()) {
      const la = t.zones[f.zone] && lire(t.chemin(f.zone, f.dest));
      if (!la) continue;
      if (sha(la) !== f.sha) {
        ops.push({ etape: 'fichiers', zone: 'jeu', dest: `${DOSSIER}/modifies/${f.zone}/${f.dest}`, donnees: la });
        gardes.push(`${f.zone}/${f.dest}`);
      }
      ops.push({ etape: 'fichiers', zone: f.zone, dest: f.dest, donnees: null });
    }
    for (const [zone, l] of Object.entries(PRODUITS)) for (const dest of l) if (lire(t.chemin(zone, dest))) ops.push({ etape: 'fichiers', zone, dest, donnees: null });
    for (const p of fichiersSous(path.join(dossier, 'originaux'))) ops.push({ etape: 'fin', zone: 'jeu', dest: path.relative(jeu, p), donnees: null });
    t.preparer(ops);
    await executer(t, ops, sondes, progres);
    t.valider(null);
    const suivre = (d) => { for (const n of ['hack', 'prefs', 'jeu']) if (d === j.zones[n] || d.startsWith(j.zones[n] + path.sep)) return path.join(t.zones[n], path.relative(j.zones[n], d)); return d; };
    for (const d of j.crees.map(suivre).sort((a, b) => b.length - a.length)) { try { fs.rmdirSync(d); } catch { /* pas vide */ } }
    retirerVides(path.join(dossier, 'originaux'));
    return { gardes };
  } catch (e) { t.annuler(); throw e; } finally { t.fermer(); }
}

// Dossiers notés à l'installation, corrigés si la bibliothèque a été déplacée depuis.
function zonesNotees(j, jeu, env) {
  const z = { ...j.zones, jeu, config: path.join(jeu, 'dfhack-config') };
  if (path.resolve(j.zones.jeu) !== path.resolve(jeu)) {
    z.hack = D.dossierHack(jeu, j.plateforme, env) || z.hack;
    if (fs.existsSync(path.join(jeu, 'prefs', 'portable.txt'))) z.prefs = path.join(jeu, 'prefs');
  }
  return z;
}

function etat(jeu, env = D.environnement()) {
  const interrompu = fs.existsSync(path.join(jeu, DOSSIER, 'en-cours.json')), b = lire(path.join(jeu, DOSSIER, 'journal.json'));
  if (!b) return { installe: false, interrompu };
  const j = JSON.parse(b), z = zonesNotees(j, jeu, env);
  const abimes = j.fichiers.filter((f) => { const x = z[f.zone] && lire(path.join(z[f.zone], f.dest)); return !x || sha(x) !== f.sha; }).map((f) => `${f.zone}/${f.dest}`);
  const l = lire(path.join(jeu, 'tradfr', 'langue'));
  return { installe: true, version: j.version, langue: l && l.toString().trim() === 'en' ? 'en' : 'fr', abimes, interrompu };
}
module.exports = { installer, desinstaller, etat, lireManifeste };
