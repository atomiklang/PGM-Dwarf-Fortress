'use strict';
(() => {
  const $ = (id) => document.getElementById(id);
  const api = window.pgm;
  const S = { ecran: null, langue: 'fr', jeu: null, etat: null, info: null, examen: null, faites: [], action: 'installer', resultat: null, erreur: null };
  const T = () => window.TEXTES[S.langue];

  // Petite fabrique d'éléments : jamais de HTML construit avec des données (chemins, messages d'erreur).
  const el = (balise, classe, ...enfants) => { const e = document.createElement(balise); if (classe) e.className = classe; e.append(...enfants.filter((x) => x !== null && x !== undefined)); return e; };
  const TRACES = {
    ok: 'M5 12l5 5L20 7', croix: 'M6 6l12 12M18 6L6 18', attention: 'M12 8v5M12 16.5v.01M10.3 3.9 2.4 17.5A2 2 0 0 0 4.1 20.5h15.8a2 2 0 0 0 1.7-3L13.7 3.9a2 2 0 0 0-3.4 0z',
    tourne: 'M12 3a9 9 0 1 0 9 9', bouclier: 'M12 3l7 3v5c0 5-3 8-7 10-4-2-7-5-7-10V6zM9 12l2 2 4-4', recharger: 'M20 11a8 8 0 1 0-2 6M20 4v7h-7', liste: 'M9 6h11M9 12h11M9 18h11M4 6v.01M4 12v.01M4 18v.01', aide: 'M12 3v3M12 18v3M3 12h3M18 12h3M8 12a4 4 0 1 0 8 0 4 4 0 0 0-8 0', attente: 'M8 12h8',
  };
  function icone(nom, classe) {
    const n = 'http://www.w3.org/2000/svg', s = document.createElementNS(n, 'svg'), p = document.createElementNS(n, 'path');
    for (const [k, v] of Object.entries({ viewBox: '0 0 24 24', fill: 'none', stroke: 'currentColor', 'stroke-width': '2', 'stroke-linecap': 'round', 'stroke-linejoin': 'round', 'aria-hidden': 'true', class: `size-5 shrink-0 ${classe}` })) s.setAttribute(k, v);
    p.setAttribute('d', TRACES[nom]); s.append(p);
    return s;
  }
  const COULEUR = { ok: ['ok', 'text-mousse'], attention: ['attention', 'text-ambre'], bloque: ['croix', 'text-brique'] };
  const bouton = (texte, f, genre = 'simple') => {
    const b = el('button', { fort: 'btn btn-fort', simple: 'btn', lien: 'btn-lien', danger: 'btn btn-danger' }[genre], texte);
    b.type = 'button'; b.onclick = f; return b;
  };
  const titre = (t, p) => el('div', '', el('h1', 'text-2xl font-semibold text-creme', t), p ? el('p', 'mt-2 text-sable leading-relaxed', p) : null);
  const ligne = (ic, couleur, t, s, extra) => el('li', 'flex items-center gap-3 px-4 py-2.5', icone(ic, couleur), el('span', 'text-creme', t), s ? el('span', 'ml-auto text-right text-sm text-poussiere', s) : null, extra ? el('span', s ? '' : 'ml-auto', extra) : null);
  const cadre = (...l) => el('ul', 'mt-5 divide-y divide-bord rounded-xl border border-bord bg-fond2', ...l);

  function choixLangue(grand) {
    const g = el('div', grand ? 'mt-6 grid grid-cols-2 gap-4' : 'flex gap-2');
    g.setAttribute('role', 'radiogroup'); g.setAttribute('aria-label', T().langueTitre);
    for (const [l, nom] of [['fr', 'Français'], ['en', 'English']]) {
      const b = el('button', `${grand ? 'py-8 text-xl' : 'px-3 py-1.5 text-sm'} rounded-xl border-2 transition-colors ${S.langue === l ? 'border-orange bg-orange/15 text-creme' : 'border-bord bg-fond2 text-sable hover:border-bord2'}`, nom);
      b.type = 'button'; b.lang = l; b.setAttribute('role', 'radio'); b.setAttribute('aria-checked', String(S.langue === l));
      b.onclick = () => { S.langue = l; dessiner(); [...document.querySelectorAll('[role=radio]')].find((x) => x.lang === l).focus(); };
      g.append(b);
    }
    return g;
  }

  // Chaque écran rend { etape, corps, gauche, droite } ; gauche et droite sont les boutons du bas.
  const ECRANS = {
    langue: () => ({ etape: 1, corps: [titre(T().langueTitre, T().langueTexte), choixLangue(true)], droite: [bouton(T().b.continuer, verifier, 'fort')] }),
    accueil: () => {
      const e = S.etat, memes = e.version === S.info.version;
      return {
        etape: 1,
        corps: [titre(T().accueilTitre, T().accueilTexte(e.version, S.info.version)),
          e.abimes.length ? cadre(ligne('attention', 'text-ambre', T().abimes(e.abimes.length))) : null,
          el('div', 'mt-6 flex items-center justify-between rounded-xl border border-bord bg-fond2 px-4 py-3', el('span', 'text-creme', T().langueJeu), choixLangue(false))],
        gauche: [bouton(T().b.desinstaller, () => aller('confirme'))], droite: [bouton(memes ? T().b.reparer : T().b.maj, verifier, 'fort')],
      };
    },
    absent: () => ({ etape: 2, corps: [titre(T().absentTitre, T().absentTexte)], gauche: [bouton(T().b.retour, () => aller('langue'))], droite: [bouton(T().b.reverifier, chercher), bouton(T().b.choisir, choisir, 'fort')] }),
    verification: () => {
      const x = S.examen, bloque = !x.ok, remarque = x.lignes.some((l) => l.etat === 'attention');
      const cle = bloque ? 'verifBloque' : remarque ? 'verifAttention' : 'verifPret';
      const lignes = x.lignes.map((l) => {
        const [t, s] = T().c[l.code](l.valeur), [ic, c] = COULEUR[l.etat];
        const lien = l.id === 'mods' && l.etat !== 'ok' ? bouton(T().b.collection, () => api.ouvrir('collection'), 'lien') : l.id === 'dfhack' && l.etat !== 'ok' ? bouton(T().b.obtenir, () => api.ouvrir('dfhack'), 'lien') : null;
        return ligne(ic, c, t, s, lien);
      });
      if (!bloque) lignes.push(ligne('bouclier', 'text-mousse', T().sauvegardes, T().jamais));
      const chemin = el('p', 'mt-3 truncate text-sm text-poussiere', `${T().dossier}${S.langue === 'fr' ? ' : ' : ': '}${S.jeu}`); chemin.title = S.jeu;
      return {
        etape: 2, corps: [titre(T()[cle], T()[cle + 'Texte']), cadre(...lignes), chemin],
        gauche: [bouton(T().b.retour, () => aller(S.etat && S.etat.installe ? 'accueil' : 'langue')), bouton(T().b.autre, choisir, 'lien')],
        droite: bloque ? [bouton(T().b.reverifier, verifier, 'fort')] : [remarque ? bouton(T().b.reverifier, verifier) : null, bouton(S.etat && S.etat.installe ? (S.etat.version === S.info.version ? T().b.reparer : T().b.maj) : T().b.installer, () => lancer('installer'), 'fort')],
      };
    },
    cours: () => {
      const retrait = S.action === 'desinstaller', ordre = retrait ? ['reglages', 'fichiers'] : ['sauvegarde', 'traduction', 'modules', 'scripts', 'presets', 'reglages', 'fin'];
      const barre = el('div', 'h-2 rounded-full bg-orange transition-[width] duration-150'); barre.id = 'barre'; barre.style.width = '0%';
      const l = ordre.map((e) => { const li = ligne('attente', 'text-bord2', T().etapes[e]); li.dataset.etape = e; return li; });
      const p = el('div', 'mt-5 rounded-full bg-bord', barre); p.id = 'progression'; p.setAttribute('role', 'progressbar'); p.setAttribute('aria-valuemin', '0'); p.setAttribute('aria-valuemax', '100');
      return { etape: 3, corps: [titre(retrait ? T().retraitTitre : T().coursTitre, retrait ? T().retraitTexte : T().coursTexte), cadre(...l), p] };
    },
    fin: () => {
      const m = S.examen && S.examen.lignes.find((l) => l.id === 'mods'), g = S.resultat.gardes || [];
      return {
        etape: 4,
        corps: [titre(T().finTitre, T().finTexte), cadre(ligne('liste', 'text-orange', T().finMods),
          m && m.etat !== 'ok' ? ligne('attention', 'text-ambre', ...T().c[m.code](m.valeur), bouton(T().b.collection, () => api.ouvrir('collection'), 'lien')) : null,
          ligne('aide', 'text-orange', T().finAides, T().finAidesTexte), ligne('recharger', 'text-orange', T().finRelance, T().finRelanceTexte)),
        g.length ? el('p', 'mt-3 text-sm text-poussiere', T().finGardes(g.length)) : null],
        droite: [bouton(T().b.fermer, () => api.quitter(), 'fort')],
      };
    },
    confirme: () => ({ etape: 0, corps: [titre(T().confirmeTitre, T().confirmeTexte)], gauche: [bouton(T().b.annuler, () => aller('accueil'))], droite: [bouton(T().b.desinstaller, () => lancer('desinstaller'), 'danger')] }),
    retire: () => {
      const g = S.resultat.gardes || [];
      return { etape: 0, corps: [titre(T().retireTitre, T().retireTexte), cadre(ligne('attention', 'text-ambre', T().retireMondes)), g.length ? el('p', 'mt-3 text-sm text-poussiere', T().finGardes(g.length)) : null], droite: [bouton(T().b.fermer, () => api.quitter(), 'fort')] };
    },
    erreur: () => {
      const e = S.erreur, code = String(e.code).split(' ')[0], d = el('details', 'mt-4 text-sm text-poussiere', el('summary', 'cursor-pointer', T().detail), el('pre', 'mt-2 whitespace-pre-wrap break-all select-text rounded-lg bg-fond2 p-3', e.message));
      return { etape: 0, corps: [titre(T().erreurTitre, code === 'COPIE_ABIMEE' ? null : T().erreurTexte), cadre(ligne('croix', 'text-brique', T().e[code] || e.message)), d], gauche: [bouton(T().b.fermer, () => api.quitter())], droite: [bouton(T().b.reessayer, demarrer, 'fort')] };
    },
  };

  function dessiner() {
    const r = ECRANS[S.ecran]();
    document.documentElement.lang = S.langue;
    $('titre').textContent = T().titre;
    $('etape').textContent = r.etape ? T().etape(r.etape) : '';
    $('avance').style.width = r.etape ? r.etape * 25 + '%' : '0%';
    $('corps').replaceChildren(...r.corps.filter(Boolean));
    $('gauche').replaceChildren(...(r.gauche || []).filter(Boolean));
    $('droite').replaceChildren(...(r.droite || []).filter(Boolean));
  }
  function aller(ecran) {
    S.ecran = ecran; dessiner(); $('corps').scrollTop = 0;
    const b = $('droite').querySelector('.btn-fort'); if (b) b.focus(); else $('corps').focus();
  }
  const rate = (r) => { if (!r || !r.erreur) return false; S.erreur = r.erreur; aller('erreur'); return true; };

  async function demarrer() {
    const i = await api.demarrer(); if (rate(i)) return;
    S.info = i; const g = i.jeux.find((j) => j.etat.installe) || i.jeux[0];
    S.jeu = g ? g.jeu : null; S.etat = g ? g.etat : null;
    S.langue = S.etat && S.etat.installe ? S.etat.langue : S.choisie || i.systeme; S.choisie = S.langue;
    aller(S.etat && S.etat.installe ? 'accueil' : 'langue');
  }
  async function chercher() {
    const i = await api.demarrer(); if (rate(i)) return;
    S.info = i; if (i.jeux[0]) { S.jeu = i.jeux[0].jeu; S.etat = i.jeux[0].etat; } verifier();
  }
  async function choisir() { const r = await api.choisir(); if (!r || rate(r)) return; S.jeu = r.jeu; S.etat = r.etat; verifier(); }
  async function verifier() {
    if (!S.jeu) return aller('absent');
    const r = await api.examiner(S.jeu); if (rate(r)) return;
    S.examen = r; aller('verification');
  }
  async function lancer(action) {
    S.action = action; aller('cours');
    const r = await api[action](S.jeu, S.langue);
    if (r && r.erreur && r.erreur.code === 'BLOQUE' && action === 'installer') return verifier();
    if (rate(r)) return;
    S.resultat = r; aller(action === 'installer' ? 'fin' : 'retire');
  }
  api.surProgres((p) => {
    if (S.ecran !== 'cours') return;
    const li = [...document.querySelectorAll('[data-etape]')], n = li.findIndex((x) => x.dataset.etape === p.etape), pc = Math.round((p.fait / Math.max(1, p.total)) * 100);
    $('barre').style.width = pc + '%'; $('progression').setAttribute('aria-valuenow', String(pc));
    if (n < 0) return;
    li.forEach((x, i) => {
      const fait = i < n || p.fait === p.total, etat = fait ? 'ok' : i === n ? 'tourne' : 'attente';
      if (x.dataset.etat === etat) return;
      x.dataset.etat = etat; x.firstChild.replaceWith(icone(etat, { ok: 'text-mousse', tourne: 'text-orange animate-spin', attente: 'text-bord2' }[etat]));
    });
  });
  window.__etat = S;
  demarrer();
})();
