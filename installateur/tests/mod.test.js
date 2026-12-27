'use strict';
// Le mod publié : un seul mod, complet, sans doublon.
const test = require('node:test'), assert = require('node:assert/strict'), fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { assemblerMod } = require('../fabrique/mod.js');
const d = fs.mkdtempSync(path.join(os.tmpdir(), 'pgm-mod-'));
test.after(() => fs.rmSync(d, { recursive: true, force: true }));
const mod = path.join(d, 'mod');
const tous = (p, b = p) => fs.readdirSync(p, { withFileTypes: true }).flatMap((e) => (e.isDirectory() ? tous(path.join(p, e.name), b) : [path.relative(b, path.join(p, e.name))]));
const texte = (f) => fs.readFileSync(path.join(mod, f), 'latin1');
const fichiers = assemblerMod(mod);

test('identité : remplace l’ancien mod et refuse de cohabiter avec lui', () => {
  const i = texte('info.txt'), champ = (n) => [...i.matchAll(new RegExp(`\\[${n}:([^\\]]*)\\]`, 'g'))].map((m) => m[1]);
  assert.deepEqual(champ('ID'), ['tradfr']);
  assert.deepEqual(champ('STEAM_FILE_ID'), ['3841490386']);
  assert.ok(champ('CONFLICTS_WITH_ID').includes('pgm'));
  // Un monde qui a déjà « pgm » ne doit pas recevoir cette version : tout y serait en double.
  assert.equal(champ('EARLIEST_COMPATIBLE_NUMERIC_VERSION')[0], champ('NUMERIC_VERSION')[0]);
  for (const p of require('../donnees/presets.json')) {
    assert.ok(!p.modlist.some((m) => m.id === 'pgm'), p.name);
    assert.deepEqual(p.modlist.filter((m) => m.id === 'tradfr').map((m) => String(m.version)), champ('NUMERIC_VERSION'));
    assert.equal(p.modlist.at(-1).id, 'tradfr');
  }
});
test('contenu : rien de défini deux fois, chaque image et chaque son existe', () => {
  const vus = new Map(), manque = [];
  for (const f of fichiers.filter((x) => /^(objects|graphics|sound)\/[^/]+\.txt$/.test(x))) {
    const t = texte(f);
    assert.equal(t.split(/\r?\n/)[0].trim(), path.basename(f, '.txt'), `première ligne de ${f}`);
    for (const [, sorte, id] of t.matchAll(/\[(BUILDING_WORKSHOP|BUILDING_FURNACE|REACTION|ITEM_[A-Z]+|CREATURE|ENTITY|INORGANIC|PLANT|COLOR|TILE_PAGE|SOUND_FILE|SOUND):(\w+)\]/g)) {
      const k = sorte + ':' + id;
      if (t.match(new RegExp(`^\\s*\\[${sorte}:${id}\\]`, 'm'))) { assert.ok(!vus.has(k), `${k} dans ${vus.get(k)} et ${f}`); vus.set(k, f); }
    }
    if (!t.includes('[OBJECT:SOUND]')) for (const [, img] of t.matchAll(/\[FILE:([^\]]+)\]/g)) if (!fs.existsSync(path.join(mod, path.dirname(f), img))) manque.push(`${f} : ${img}`);
  }
  assert.ok(vus.size > 100, String(vus.size));
  assert.deepEqual(manque, []);
});
test('contenu des deux anciens mods présent, restes et dossiers de travail absents', () => {
  for (const f of ['objects/reaction_pgm_recyclage.txt', 'objects/building_pgm_universite.txt', 'graphics/palette_pgm_metallic.txt', 'scripts/init.lua', 'sound/sound_file_pgm.txt', 'scripts_modinstalled/tradfr/socle.lua', 'art/pgm-quetes.png', 'LICENSE.txt', 'CREDITS.md', 'CREDITS-INTERFACE.txt', 'CREDITS-lumieres.txt', 'preview.png'])
    assert.ok(fichiers.includes(f), f);
  assert.deepEqual(fichiers.filter((f) => /\.claude|\.avant|\.bak|\.sauvegarde|translation-linux|\.so$|\.dll$|\.cpp$|^art\/.*\.(py|lua)$|^(tests|installateur|lumieres|presets|traduction)\//.test(f)), []);
  assert.deepEqual(fichiers, tous(mod).sort());
});
// Droits : rien de ryno et mcnuggy n'est recopié. Leur mod est dans la collection et les presets, avant Fantastic Fantasy Fortress ; le module « animaux » lève l'exigence qui les empêchait de cohabiter.
test('animaux domestiques : on se sert du mod d’origine, on n’en livre rien', () => {
  const id = 'accurate_domestic_animal_graphics';
  assert.ok(!texte('info.txt').includes(`[CONFLICTS_WITH_ID:${id}]`));
  assert.ok(fichiers.includes('scripts_modinstalled/tradfr/modules/contenu/animaux.lua'));
  assert.deepEqual(fichiers.filter((f) => /accurate|(alpaca|camels?|cavy|cow|cat|dog|donkey|equines|goat|horse|llama|mule|muskox|pig|rabbit|reindeer|sheep|horns|nose|buffalo|yak)_[a-z_]*graphics|saddle_?bags/.test(f)), []);
  assert.deepEqual(require('../donnees/collection.json').filter((m) => m.mod === id).map((m) => m.id), ['3072627813']);
  for (const p of require('../donnees/presets.json')) {
    const l = p.modlist.map((m) => m.id);
    assert.ok(l.includes(id) && l.indexOf(id) === l.indexOf('FANTASTIC_FANTASY_FORTRESS') - 1, p.name);
  }
});
