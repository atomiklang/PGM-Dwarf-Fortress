'use strict';
// Écriture « tout ou rien ». Dossier d'état : <jeu>/pgm-installation/
//   journal.json : ce qui est installé ; en-cours.json + precedent/ : de quoi revenir en arrière si on est coupé.
const fs = require('node:fs'), path = require('node:path'), crypto = require('node:crypto');
const DOSSIER = 'pgm-installation';
const sha = (b) => crypto.createHash('sha256').update(b).digest('hex');
const lire = (p) => { try { return fs.readFileSync(p); } catch (e) { if (e.code === 'ENOENT' || e.code === 'ENOTDIR') return null; throw e; } };
const lireJson = (p) => { const b = lire(p); return b ? JSON.parse(b.toString('utf8')) : null; };

function ecrireSur(chemin, donnees, mode) {
  const tmp = `${chemin}.pgm-tmp`;
  const f = fs.openSync(tmp, 'w', mode ?? 0o644);
  try { fs.writeFileSync(f, donnees); fs.fsyncSync(f); } finally { fs.closeSync(f); }
  if (mode !== undefined) fs.chmodSync(tmp, mode);
  for (let i = 0; ; i++) {
    try { fs.renameSync(tmp, chemin); return; } catch (e) { // antivirus Windows : le fichier peut être tenu un instant
      if (i >= 20 || !['EPERM', 'EACCES', 'EBUSY'].includes(e.code)) { fs.rmSync(tmp, { force: true }); throw e; }
      Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, 100);
    }
  }
}

class Transaction {
  constructor(zones) { // zones : { jeu, hack, config, prefs } en chemins absolus
    this.zones = zones; this.etat = path.join(zones.jeu, DOSSIER); this.verrouille = false;
    this.enCours = path.join(this.etat, 'en-cours.json'); this.precedent = path.join(this.etat, 'precedent');
  }
  chemin(zone, dest) {
    const base = this.zones[zone];
    if (!base) throw new Error('ZONE_INCONNUE ' + zone);
    const p = path.resolve(base, dest);
    if (p === path.resolve(base) || !p.startsWith(path.resolve(base) + path.sep)) throw new Error('CHEMIN_INTERDIT ' + dest);
    return p;
  }
  journal() { return lireJson(path.join(this.etat, 'journal.json')); }
  ouvrir() {
    fs.mkdirSync(this.etat, { recursive: true });
    const v = path.join(this.etat, 'verrou');
    for (let i = 0; i < 2; i++) {
      try { fs.writeFileSync(v, String(process.pid), { flag: 'wx' }); this.verrouille = true; break; } catch (e) {
        if (e.code !== 'EEXIST') throw e;
        const pid = Number(lire(v));
        let vivant = false;
        if (pid && pid !== process.pid) try { process.kill(pid, 0); vivant = true; } catch (x) { vivant = x.code === 'EPERM'; }
        if (vivant || i) throw new Error('DEJA_EN_COURS');
        fs.rmSync(v, { force: true });
      }
    }
    if (fs.existsSync(this.enCours)) this.annuler(); // coupure précédente
  }
  fermer() { if (this.verrouille) fs.rmSync(path.join(this.etat, 'verrou'), { force: true }); this.verrouille = false; try { fs.rmdirSync(this.etat); } catch { /* pas vide */ } }

  // ops : { zone, dest, donnees: Buffer | null (supprimer) }. Copie d'abord l'état actuel de tout ce qui va changer.
  preparer(ops) {
    fs.rmSync(this.precedent, { recursive: true, force: true });
    fs.mkdirSync(this.precedent, { recursive: true });
    const L = [], crees = new Set();
    let besoin = 0;
    ops.forEach((o, i) => {
      const p = this.chemin(o.zone, o.dest), b = lire(p);
      if (b) { fs.writeFileSync(path.join(this.precedent, String(i)), b); besoin += b.length; }
      if (o.donnees) {
        besoin += o.donnees.length;
        for (let d = path.dirname(p); !fs.existsSync(d); d = path.dirname(d)) crees.add(d);
      }
      L.push({ zone: o.zone, dest: o.dest, avant: b ? { copie: String(i), sha: sha(b), mode: fs.statSync(p).mode & 0o777 } : null });
    });
    const s = fs.statfsSync(this.etat);
    if (s.bavail * s.bsize < besoin + 20e6) { fs.rmSync(this.precedent, { recursive: true, force: true }); throw new Error('DISQUE_PLEIN'); }
    ecrireSur(this.enCours, JSON.stringify({ zones: this.zones, ops: L, crees: [...crees].sort((a, b) => b.length - a.length) }));
    this.crees = [...crees];
  }
  ecrire(o) {
    const p = this.chemin(o.zone, o.dest);
    if (o.donnees === null) { fs.rmSync(p, { force: true }); return; }
    fs.mkdirSync(path.dirname(p), { recursive: true });
    let mode; try { mode = fs.statSync(p).mode & 0o777; } catch { /* nouveau */ }
    ecrireSur(p, o.donnees, mode);
    if (sha(fs.readFileSync(p)) !== sha(o.donnees)) throw new Error('ECRITURE_ABIMEE ' + o.dest);
  }
  valider(journal) { // journal null : plus rien d'installé
    const j = path.join(this.etat, 'journal.json');
    if (journal) ecrireSur(j, JSON.stringify(journal, null, 1)); else fs.rmSync(j, { force: true });
    fs.rmSync(this.enCours, { force: true });
    fs.rmSync(this.precedent, { recursive: true, force: true });
  }
  annuler() {
    const e = lireJson(this.enCours);
    if (!e) return;
    const t = new Transaction(e.zones);
    for (const o of e.ops) {
      const p = t.chemin(o.zone, o.dest);
      if (!o.avant) { fs.rmSync(p, { force: true }); continue; }
      const b = lire(path.join(this.precedent, o.avant.copie));
      if (!b || sha(b) !== o.avant.sha) throw new Error('COPIE_ABIMEE ' + o.dest);
      const actuel = lire(p);
      if (actuel && sha(actuel) === o.avant.sha) continue;
      fs.mkdirSync(path.dirname(p), { recursive: true });
      ecrireSur(p, b, o.avant.mode);
    }
    for (const d of e.crees) { try { fs.rmdirSync(d); } catch { /* pas vide */ } }
    fs.rmSync(this.enCours, { force: true });
    fs.rmSync(this.precedent, { recursive: true, force: true });
  }
}
module.exports = { Transaction, DOSSIER, sha, lire };
