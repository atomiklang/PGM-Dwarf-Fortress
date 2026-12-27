'use strict';
// Fichiers texte qui appartiennent au joueur : on n'y change que nos lignes. Fonctions pures, textes en latin1.
const fin = (t) => (/\r\n/.test(t) ? '\r\n' : '\n');
const ligne = (cle) => new RegExp('^([ \\t]*)\\[' + cle + ':([^\\]\\r\\n]*)\\]', 'm');

function poserReglages(texte, valeurs, precedent) {
  const memoire = {}, nl = fin(texte);
  for (const [cle, voulu] of Object.entries(valeurs)) {
    const m = ligne(cle).exec(texte), actuel = m ? m[2] : null, p = precedent && precedent[cle];
    if (p && actuel !== p.pose) { memoire[cle] = p; continue; } // changé par le joueur depuis : on n'y touche plus
    memoire[cle] = { avant: p ? p.avant : actuel, pose: voulu };
    if (m) texte = texte.slice(0, m.index) + `${m[1]}[${cle}:${voulu}]` + texte.slice(m.index + m[0].length);
    else texte += (texte && !texte.endsWith('\n') ? nl : '') + `[${cle}:${voulu}]${nl}`;
  }
  return { texte, memoire };
}

function retirerReglages(texte, memoire) {
  for (const [cle, { avant, pose }] of Object.entries(memoire || {})) {
    const m = ligne(cle).exec(texte);
    if (!m || m[2] !== pose) continue;
    const apres = texte.slice(m.index + m[0].length);
    texte = avant === null ? texte.slice(0, m.index) + apres.replace(/^[^\r\n]*\r?\n?/, '') : texte.slice(0, m.index) + `${m[1]}[${cle}:${avant}]` + apres;
  }
  return texte;
}

const aLaMode = (bloc, nl) => bloc.replace(/\r?\n/g, nl);
const TITRE = /\[TITLE:PGM\]/;
function ajouterMonde(texte, bloc, origine) {
  if (texte === null || !texte.trim()) texte = origine;
  if (TITRE.test(texte)) return texte;
  const nl = fin(texte);
  if (!texte.endsWith('\n')) texte += nl;
  return texte + nl + aLaMode(bloc, nl);
}
function retirerMonde(texte, bloc) {
  const nl = fin(texte), b = aLaMode(bloc, nl);
  const i = texte.indexOf(b);
  if (i < 0) return texte;
  const suite = texte.slice(i + b.length);
  if (/^[ \t]*\[(?!WORLD_GEN)/.test(suite)) return texte; // le joueur a ajouté des lignes à ce monde
  let debut = texte.slice(0, i);
  if (debut.endsWith(nl + nl)) debut = debut.slice(0, -nl.length);
  return debut + suite;
}

const NOTRES = new Set(['tradfr', 'traducfr', 'pgm']), ANCIENS = new Set(['Normal', 'PGM Full', 'PGM Normal', 'PGM']);
function lirePresets(texte) {
  if (texte === null || !texte.trim()) return [];
  let l;
  try { l = JSON.parse(texte); } catch { throw new Error('PRESETS_ILLISIBLES'); }
  if (!Array.isArray(l)) { if (l && typeof l === 'object' && !Object.keys(l).length) return []; throw new Error('PRESETS_ILLISIBLES'); }
  return l;
}
const ecrirePresets = (l) => JSON.stringify(l, null, '\t') + '\n';
const deNous = (p) => (p.modlist || []).some((m) => NOTRES.has(m.id));

function poserPresets(texte, notres, precedent) {
  let l = lirePresets(texte);
  const noms = notres.map((p) => p.name), anciensNoms = new Set(precedent ? precedent.noms : []);
  const defaut = (l.find((p) => p.default) || {}).name || null;
  l = l.filter((p) => !(deNous(p) && (ANCIENS.has(p.name) || anciensNoms.has(p.name) || noms.includes(p.name))));
  const pris = new Set([...l.map((p) => p.name), ...noms]);
  for (const p of l) if (noms.includes(p.name)) { let n = 2; while (pris.has(`${p.name} (${n})`)) n++; p.name = `${p.name} (${n})`; pris.add(p.name); }
  const joueurChoisit = precedent && defaut && l.some((p) => p.default);
  const ajout = notres.map((p) => ({ ...p, default: false }));
  const voulu = joueurChoisit ? null : precedent && noms.includes(defaut) ? defaut : (notres.find((p) => p.default) || {}).name;
  if (voulu) { l.forEach((p) => { p.default = false; }); ajout.find((p) => p.name === voulu).default = true; }
  const avant = precedent ? precedent.defaut : l.some((p) => p.name === defaut) ? defaut : null;
  return { texte: ecrirePresets([...ajout, ...l]), memoire: { defaut: avant, noms } };
}
function retirerPresets(texte, memoire) {
  let l = lirePresets(texte);
  l = l.filter((p) => !(memoire.noms.includes(p.name) && deNous(p)));
  if (memoire.defaut && !l.some((p) => p.default)) { const p = l.find((x) => x.name === memoire.defaut); if (p) p.default = true; }
  return ecrirePresets(l);
}

const NOS_LIGNES = [/^tradfr\/socle$/, /^tradfr-dfhack\b/, /^traducfr-/, /^keybinding add Ctrl-F6\S* "?(tradfr|traducfr)-quetes"?$/, /^keybinding add Ctrl-F7\S* "?(tradfr|traducfr)-touches/, /^keybinding add Ctrl-F8\S* "?(tradfr|traducfr)-fps"?$/];
function nettoyerInit(texte) {
  const nl = fin(texte), L = texte.split(/\r?\n/), garde = [];
  let touche = false;
  for (const l of L) {
    if (NOS_LIGNES.some((r) => r.test(l.trim()))) {
      touche = true;
      while (garde.length && /^\s*#/.test(garde.at(-1)) && /tradfr|traducfr|PGM|depuis le menu DFHack|raccourcis DFHack/i.test(garde.at(-1))) garde.pop();
      while (garde.length && !garde.at(-1).trim()) garde.pop();
    } else garde.push(l);
  }
  return touche ? garde.join(nl).replace(/\s*$/, '') + (garde.some((l) => l.trim()) ? nl : '') : texte;
}
module.exports = { poserReglages, retirerReglages, ajouterMonde, retirerMonde, poserPresets, retirerPresets, nettoyerInit };
