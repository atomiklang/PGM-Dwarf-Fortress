'use strict';
const test = require('node:test'), assert = require('node:assert/strict'), fs = require('node:fs'), path = require('node:path'), { spawnSync } = require('node:child_process');
const M = require('../moteur/moteur.js'), D = require('../moteur/detection.js'), A = require('./aide.js');
const lire = (...p) => fs.readFileSync(path.join(...p), 'latin1');
const cas = (nom, opt, f) => test(nom, async () => {
  const g = A.fauxJeu(opt);
  try {
    const paquet = A.fauxPaquet(g.base, g.env.plateforme);
    await f({ ...g, paquet, o: (x = {}) => ({ jeu: g.jeu, langue: 'fr', env: g.env, sondes: A.ferme, paquet, ...x }) });
  } finally { g.fin(); }
});

for (const opt of [{}, { steam: false }, { plateforme: 'windows' }, { plateforme: 'windows', steam: false }, { portable: true }, { prefs: false }, { plateforme: 'windows', prefs: false }])
  cas('installer puis désinstaller rend tout à l’identique ' + JSON.stringify(opt), opt, async (g) => {
    const avant = A.photo(g.base), etapes = new Set();
    await M.installer(g.o(), (p) => etapes.add(p.etape));
    assert.equal(lire(g.jeu, 'tradfr/langue'), 'fr\n');
    assert.equal(JSON.parse(lire(g.jeu, 'tradfr/installe.json')).version, 200);
    assert.match(lire(g.prefs, 'init.txt'), /\[FONT:pgm_recursive\.png\]/);
    assert.match(lire(g.prefs, 'world_gen.txt'), /TITLE:PGM/);
    assert.ok(fs.existsSync(path.join(g.hack, 'plugins/pgm-visuel.plug.so')));
    assert.equal(JSON.parse(lire(g.jeu, 'dfhack-config/mod-manager.json'))[0].name, 'Vanilla+');
    assert.deepEqual([M.etat(g.jeu).installe, M.etat(g.jeu).abimes], [true, []]);
    assert.ok(etapes.has('modules') && etapes.has('reglages'));
    assert.deepEqual((await M.desinstaller(g.o())).gardes, []);
    assert.deepEqual(A.photo(g.base), avant);
  });

cas('désinstaller après que le jeu a réécrit ses réglages', {}, async (g) => {
  await M.installer(g.o());
  const p = path.join(g.prefs, 'init.txt');
  fs.writeFileSync(p, lire(p).replace('[SOUND:YES]', '[SOUND:NO]') + '[VOLUME:3]\n');
  await M.desinstaller(g.o());
  assert.equal(lire(p), '[SOUND:NO]\n[FONT:curses_640x300.png]\n[G_FPS_CAP:50]\n[VOLUME:3]\n');
});

cas('mise à jour : retire l’ancien, garde les choix du joueur, copie ce qu’il a modifié', {}, async (g) => {
  await M.installer(g.o({ paquet: A.fauxPaquet(g.base, 'linux', '1.0.0', { 'config/scripts/vieux.lua': 'v' }) }));
  const s = path.join(g.jeu, 'dfhack-config/scripts/tradfr/socle.lua'), p = path.join(g.prefs, 'init.txt'), rj = path.join(g.jeu, 'dfhack-config/tradfr/reglages.json');
  fs.writeFileSync(s, 'à moi');
  fs.writeFileSync(path.join(g.jeu, 'tradfr/reglages.txt'), 'mes touches');
  fs.writeFileSync(p, lire(p).replace('[G_FPS_CAP:100]', '[G_FPS_CAP:60]'));
  A.ecrire(rj, '{"langue":"fr","modules":{}}');
  assert.deepEqual(M.etat(g.jeu).abimes, ['jeu/tradfr/reglages.txt', 'config/scripts/tradfr/socle.lua']);
  const r = await M.installer(g.o({ langue: 'en' }));
  assert.equal(r.avant, '1.0.0');
  assert.deepEqual(r.gardes, ['config/scripts/tradfr/socle.lua']);
  assert.ok(!fs.existsSync(path.join(g.jeu, 'dfhack-config/scripts/vieux.lua')));
  assert.equal(lire(s), 's 2.0.0');
  assert.equal(fs.readFileSync(path.join(g.jeu, 'pgm-installation/modifies/config/scripts/tradfr/socle.lua'), 'utf8'), 'à moi');
  assert.equal(lire(g.jeu, 'tradfr/reglages.txt'), 'mes touches');
  assert.match(lire(p), /\[G_FPS_CAP:60\]/);
  assert.equal(lire(g.jeu, 'tradfr/langue'), 'en\n');
  assert.equal(JSON.parse(lire(rj)).langue, 'en');
  await M.desinstaller(g.o());
  assert.match(lire(p), /\[FONT:curses_640x300\.png\]\n\[G_FPS_CAP:60\]/);
  assert.ok(!fs.existsSync(path.join(g.jeu, 'data/art/pgm_recursive.png')) && !fs.existsSync(path.join(g.hack, 'plugins/pgm-visuel.plug.so')));
  assert.ok(fs.existsSync(rj), 'les préférences du joueur restent');
});

cas('réparer : un fichier effacé revient', {}, async (g) => {
  await M.installer(g.o());
  const f = path.join(g.hack, 'plugins/pgm-visuel.plug.so');
  fs.rmSync(f);
  assert.equal(M.etat(g.jeu).abimes.length, 1);
  await M.installer(g.o());
  assert.ok(fs.existsSync(f));
  assert.deepEqual(M.etat(g.jeu).abimes, []);
});

cas('une panne à n’importe quelle étape remet tout en l’état', {}, async (g) => {
  const jusquaBout = async (action, depart) => {
    for (let n = 0; ; n++) {
      let e = null;
      try { await action(g.o({ sondes: { ...A.ferme, avantEcriture: (_, i) => { if (i === n) throw Object.assign(new Error('plein'), { code: 'ENOSPC' }); } } })); } catch (x) { e = x; }
      if (!e) return n;
      assert.equal(e.code, 'ENOSPC');
      assert.deepEqual(A.photo(g.base), depart, 'étape ' + n);
    }
  };
  const avant = A.photo(g.base);
  assert.ok(await jusquaBout(M.installer, avant) > 10);
  assert.ok(await jusquaBout(M.desinstaller, A.photo(g.base)) > 10);
  assert.deepEqual(A.photo(g.base), avant);
});

cas('coupure brutale : le lancement suivant repart d’un état sain', {}, async (g) => {
  const avant = A.photo(g.base), o = { jeu: g.jeu, langue: 'fr', env: g.env, paquet: g.paquet };
  const code = `require(${JSON.stringify(path.join(__dirname, '../moteur/moteur.js'))}).installer({...${JSON.stringify(o)},sondes:{jeuOuvert:()=>false,avantEcriture:(_,i)=>{if(i===6)process.kill(process.pid,'SIGKILL')}}})`;
  assert.equal(spawnSync(process.execPath, ['-e', code]).signal, 'SIGKILL');
  assert.equal(M.etat(g.jeu).interrompu, true);
  await M.installer(g.o());
  await M.desinstaller(g.o());
  assert.deepEqual(A.photo(g.base), avant);
});

const refus = (nom, opt, code, preparer = () => {}, sondes = A.ferme) => cas('refus sans rien écrire : ' + nom, opt, async (g) => {
  preparer(g);
  const avant = A.photo(g.base);
  await assert.rejects(M.installer(g.o({ sondes })), (e) => e.code === 'BLOQUE' && e.lignes.some((l) => l.code === code && l.etat === 'bloque'));
  assert.deepEqual(A.photo(g.base), avant);
});
refus('jeu ouvert', {}, 'JEU_OUVERT', undefined, { jeuOuvert: () => true });
refus('mauvaise version du jeu', { df: '53.17' }, 'JEU_VERSION');
refus('mauvais DFHack', { dfhack: '53.17-r2' }, 'DFHACK_VERSION');
refus('DFHack absent', {}, 'DFHACK_ABSENT', (g) => fs.rmSync(path.join(g.jeu, 'dfhooks_dfhack.ini')));
// Steam en Flatpak voit son dossier privé comme s'il était celui du joueur : les chemins qu'il écrit sont à traduire.
for (const [nom, prive] of [['Flatpak', '.var/app/com.valvesoftware.Steam'], ['Snap', 'snap/steam/common']]) for (const ailleurs of [false, true])
  cas(`Steam en ${nom} : bons dossiers${ailleurs ? ', jeu sur un autre disque' : ''}`, { prefs: false }, async (g) => {
    const m = g.env.maison, steam = path.join(m, prive, '.local/share/Steam'), commun = ailleurs ? path.join(g.base, 'Bibliothèque/steamapps/common') : path.join(steam, 'steamapps/common');
    const jeu = path.join(commun, 'Dwarf Fortress');
    if (!ailleurs) {
      fs.mkdirSync(path.dirname(commun), { recursive: true });
      fs.renameSync(path.dirname(g.jeu), commun);
      A.ecrire(path.join(jeu, 'dfhooks_dfhack.ini'), path.join(nom === 'Flatpak' ? m : path.join(m, prive), '.local/share/Steam/steamapps/common/DFHack/hack/libdfhooks_dfhack.so'));
    }
    A.ecrire(path.join(steam, 'steamapps/libraryfolders.vdf'), `"path" "${ailleurs ? path.join(g.base, 'Bibliothèque') : path.join(m, '.local/share/Steam')}"`);
    const r = D.examiner(jeu, M.lireManifeste(g.paquet), { ...g.env, env: { XDG_DATA_HOME: path.join(m, 'xdg') } }, A.ferme);
    assert.equal(r.hack, path.join(commun, 'DFHack/hack'));
    assert.equal(r.prefs, path.join(m, prive, '.local/share/Bay 12 Games/Dwarf Fortress/prefs'));
    assert.ok(r.ok);
  });
for (const steam of [true, false]) cas(`bibliothèque déplacée après l’installation : rien ne reste (${steam ? 'Steam' : 'Classique'})`, { steam }, async (g) => {
  const avant = A.photo(path.join(g.base, 'Bibliothèque'));
  await M.installer(g.o());
  fs.renameSync(path.join(g.base, 'Bibliothèque'), path.join(g.base, 'Ailleurs'));
  const jeu = path.join(g.base, 'Ailleurs/steamapps/common/Dwarf Fortress');
  assert.deepEqual(M.etat(jeu).abimes, []);
  await M.desinstaller(g.o({ jeu }));
  assert.deepEqual(A.photo(path.join(g.base, 'Ailleurs')), avant);
});
cas('les journaux écrits en jeu partent, les musiques et mods du joueur restent', {}, async (g) => {
  await M.installer(g.o());
  const crees = ['tradfr/tradfr.log', 'tradfr/manquants.txt', 'tradfr/brut.txt', 'tradfr/quetes.log', 'pgm-hook/windows.log'], perso = 'PGM - Ajouts/Musiques/moi.ogg';
  for (const f of [...crees, perso]) A.ecrire(path.join(g.jeu, f), 'x');
  await M.desinstaller(g.o());
  assert.deepEqual(crees.filter((f) => fs.existsSync(path.join(g.jeu, f))), []);
  assert.equal(lire(path.join(g.jeu, perso)), 'x');
});
cas('jeu neuf sans réglages : un réglage fait ensuite par le joueur survit à la désinstallation', { prefs: false }, async (g) => {
  await M.installer(g.o());
  const p = path.join(g.prefs, 'init.txt');
  assert.equal(lire(p), '[FONT:pgm_recursive.png]\n[FULLFONT:pgm_recursive.png]\n[BASIC_FONT:pgm_recursive.png]\n[G_FPS_CAP:100]\n[PRINT_MODE:STANDARD]\n');
  fs.appendFileSync(p, '[SOUND:NO]\n');
  await M.desinstaller(g.o());
  assert.equal(lire(p), '[SOUND:NO]\n');
});
refus('DF-FR présent (Windows)', { plateforme: 'windows' }, 'AUTRE_TRADUCTION', (g) => fs.mkdirSync(path.join(g.jeu, 'dffr')));
refus('version Windows du jeu sous Linux', {}, 'JEU_WINDOWS_SOUS_LINUX', (g) => fs.renameSync(path.join(g.jeu, 'dwarfort'), path.join(g.jeu, 'Dwarf Fortress.exe')));

cas('paquet abîmé : refus', {}, async (g) => {
  A.ecrire(path.join(g.paquet, 'fichiers/jeu/tradfr/dictionnaire.csv'), 'zut');
  const avant = A.photo(g.base);
  await assert.rejects(M.installer(g.o()), /PAQUET_ABIME/);
  assert.deepEqual(A.photo(g.base), avant);
});
cas('deux installateurs en même temps : le second est refusé', {}, async (g) => {
  A.ecrire(path.join(g.jeu, 'pgm-installation/verrou'), String(process.ppid));
  await assert.rejects(M.installer(g.o()), /DEJA_EN_COURS/);
});
cas('anciennes versions PGM nettoyées, lignes du joueur gardées', {}, async (g) => {
  const vieux = [[g.hack, 'plugins/pgm-motion.plug.so'], [g.jeu, '.pgm-animations/state.json'], [g.jeu, 'dfhack-config/init/onMapLoad.pgm-fluidity.init']];
  for (const p of vieux) A.ecrire(path.join(...p), 'x');
  fs.appendFileSync(path.join(g.jeu, 'dfhack-config/init/dfhack.init'), '\n# tradfr : traduction\ntradfr/socle\n');
  await M.installer(g.o());
  for (const p of vieux) assert.ok(!fs.existsSync(path.join(...p)), p[1]);
  assert.ok(!fs.existsSync(path.join(g.jeu, '.pgm-animations')));
  assert.equal(lire(g.jeu, 'dfhack-config/init/dfhack.init'), '# a moi\nkeybinding add Ctrl-K "x"\n');
});
cas('mods manquants : signalés, sans bloquer', {}, async (g) => {
  const m = M.lireManifeste(g.paquet);
  A.ecrire(path.join(g.jeu, '../../workshop/content/975370', m.collection[0].id, 'info.txt'), 'x');
  const r = D.examiner(g.jeu, m, g.env, A.ferme), l = r.lignes.find((x) => x.id === 'mods');
  assert.equal(r.ok, true);
  assert.deepEqual([l.etat, l.valeur.presents, l.valeur.total], ['attention', 1, m.collection.length]);
});
cas('Steam : bibliothèque trouvée', {}, async (g) => {
  A.ecrire(path.join(g.env.maison, '.local/share/Steam/steamapps/libraryfolders.vdf'), `"libraryfolders"\n{\n"0"\n{\n"path"\t\t"${path.join(g.base, 'Bibliothèque')}"\n}\n}`);
  assert.deepEqual(D.chercherJeux(g.env), [fs.realpathSync(g.jeu)]);
});
