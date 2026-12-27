'use strict';
const test = require('node:test'), assert = require('node:assert/strict');
const T = require('../moteur/textes.js');

test('réglages : change la ligne, garde le reste et les fins de ligne', () => {
  const r = T.poserReglages('[FPS:NO]\r\n[FONT:a.png]\r\ntexte\r\n', { FONT: 'pgm.png' }, null);
  assert.equal(r.texte, '[FPS:NO]\r\n[FONT:pgm.png]\r\ntexte\r\n');
  assert.deepEqual(r.memoire, { FONT: { avant: 'a.png', pose: 'pgm.png' } });
});
test('réglages : ajoute une ligne absente, même sans saut final', () => {
  const r = T.poserReglages('[FPS:NO]', { FONT: 'x' }, null);
  assert.equal(r.texte, '[FPS:NO]\n[FONT:x]\n');
  assert.equal(r.memoire.FONT.avant, null);
});
test('réglages : FONT ne touche pas FULLFONT', () => {
  assert.equal(T.poserReglages('[FULLFONT:b]\n[FONT:a]\n', { FONT: 'x' }, null).texte, '[FULLFONT:b]\n[FONT:x]\n');
});
test('réglages : une mise à jour laisse ce que le joueur a changé depuis', () => {
  const m = { G_FPS_CAP: { avant: '50', pose: '100' } };
  const r = T.poserReglages('[G_FPS_CAP:60]\n', { G_FPS_CAP: '100' }, m);
  assert.equal(r.texte, '[G_FPS_CAP:60]\n');
  assert.deepEqual(r.memoire, m);
});
test('réglages : une mise à jour suit notre nouvelle valeur et garde la toute première', () => {
  const r = T.poserReglages('[G_FPS_CAP:100]\n', { G_FPS_CAP: '120' }, { G_FPS_CAP: { avant: '50', pose: '100' } });
  assert.equal(r.texte, '[G_FPS_CAP:120]\n');
  assert.deepEqual(r.memoire, { G_FPS_CAP: { avant: '50', pose: '120' } });
});
test('réglages : désinstaller après une réécriture par le jeu ne rend que nos lignes', () => {
  const m = { FONT: { avant: 'a.png', pose: 'pgm.png' }, G_FPS_CAP: { avant: '50', pose: '100' }, NEUF: { avant: null, pose: '1' } };
  assert.equal(T.retirerReglages('[MUSIC:NO]\n[NEUF:1]\n[FONT:pgm.png]\n[G_FPS_CAP:75]\n', m), '[MUSIC:NO]\n[FONT:a.png]\n[G_FPS_CAP:75]\n');
});
const MONDE = '[WORLD_GEN]\n\t[TITLE:PGM]\n\t[DIM:129:129]\n';
test('monde : ajoute une fois, garde ceux du joueur', () => {
  const r = T.ajouterMonde('[WORLD_GEN]\r\n\t[TITLE:MIEN]\r\n', MONDE, 'x');
  assert.equal(r, '[WORLD_GEN]\r\n\t[TITLE:MIEN]\r\n\r\n[WORLD_GEN]\r\n\t[TITLE:PGM]\r\n\t[DIM:129:129]\r\n');
  assert.equal(T.ajouterMonde(r, MONDE, 'x'), r);
});
test('monde : fichier absent, on part des modèles du jeu', () => {
  const r = T.ajouterMonde(null, MONDE, '[WORLD_GEN]\n\t[TITLE:POCKET REGION]\n');
  assert.match(r, /POCKET REGION/); assert.match(r, /TITLE:PGM/);
});
test('monde : un PGM modifié par le joueur est gardé, le nôtre se retire', () => {
  const sien = '[WORLD_GEN]\n\t[TITLE:PGM]\n\t[DIM:33:33]\n';
  assert.equal(T.ajouterMonde(sien, MONDE, 'x'), sien);
  assert.equal(T.retirerMonde(sien, MONDE), sien);
  const avant = '[WORLD_GEN]\n\t[TITLE:MIEN]\n';
  assert.equal(T.retirerMonde(T.ajouterMonde(avant, MONDE, 'x'), MONDE), avant);
});
const P = (name, ids, d) => ({ name, default: !!d, modlist: ids.map((id) => ({ id, version: 1 })), vanilla_mods: [] });
test('presets : les nôtres d’abord posés, ceux du joueur intacts, les anciens PGM retirés', () => {
  const j = JSON.stringify([P('Ma liste', ['a'], true), P('Normal', ['traducfr']), P('PGM Full', ['pgm', 'x']), P('Normal bis', ['a'])]);
  const r = T.poserPresets(j, [P('Vanilla+', ['tradfr'], true)], null);
  const l = JSON.parse(r.texte);
  assert.deepEqual(l.map((p) => p.name).sort(), ['Ma liste', 'Normal bis', 'Vanilla+']);
  assert.deepEqual(l.filter((p) => p.default).map((p) => p.name), ['Vanilla+']);
  assert.equal(r.memoire.defaut, 'Ma liste');
});
test('presets : une mise à jour respecte le choix par défaut du joueur', () => {
  const j = JSON.stringify([P('Ma liste', ['a'], true), P('Vanilla+', ['tradfr'])]);
  const r = T.poserPresets(j, [P('Vanilla+', ['tradfr', 'b'], true)], { defaut: null, noms: ['Vanilla+'] });
  const l = JSON.parse(r.texte);
  assert.equal(l.find((p) => p.default).name, 'Ma liste');
  assert.equal(l.find((p) => p.name === 'Vanilla+').modlist.length, 2);
});
test('presets : un preset du joueur portant notre nom est renommé, pas écrasé', () => {
  const r = T.poserPresets(JSON.stringify([P('Vanilla+', ['a'])]), [P('Vanilla+', ['tradfr'], true)], null);
  assert.deepEqual(JSON.parse(r.texte).map((p) => p.name).sort(), ['Vanilla+', 'Vanilla+ (2)']);
});
test('presets : fichier absent, vide ou illisible', () => {
  assert.equal(JSON.parse(T.poserPresets(null, [P('V', ['tradfr'], true)], null).texte).length, 1);
  assert.equal(JSON.parse(T.poserPresets('', [P('V', ['tradfr'], true)], null).texte).length, 1);
  assert.throws(() => T.poserPresets('{cassé', [P('V', ['tradfr'])], null), /PRESETS_ILLISIBLES/);
});
test('presets : retirer rend le défaut d’avant', () => {
  const r = T.poserPresets(JSON.stringify([P('Ma liste', ['a'], true)]), [P('V', ['tradfr'], true)], null);
  assert.deepEqual(JSON.parse(T.retirerPresets(r.texte, r.memoire)), [P('Ma liste', ['a'], true)]);
});
test('init : retire nos anciennes lignes et leurs commentaires, rien d’autre', () => {
  const s = '# a moi\nkeybinding add Ctrl-K "x"\n\n# tradfr : traduction francaise de l interface DFHack (projet Atomiklang)\ntradfr/socle\n\n# Afficher ou masquer le compteur FPS depuis le menu DFHack\nkeybinding add Ctrl-F8 tradfr-fps\n';
  assert.equal(T.nettoyerInit(s), '# a moi\nkeybinding add Ctrl-K "x"\n');
  assert.equal(T.nettoyerInit('rien\r\n'), 'rien\r\n');
});
