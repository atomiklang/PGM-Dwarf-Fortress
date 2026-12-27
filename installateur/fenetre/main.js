'use strict';
const { app, BrowserWindow, Menu, ipcMain, dialog, shell, session } = require('electron');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const M = require('../moteur/moteur.js'), D = require('../moteur/detection.js');

const LIENS = {
  collection: 'https://steamcommunity.com/sharedfiles/filedetails/?id=3817551587',
  dfhack: 'https://store.steampowered.com/app/2346660/DFHack/',
  dfhackClassique: 'https://github.com/DFHack/dfhack/releases/tag/53.18-r1',
  jeu: 'https://store.steampowered.com/app/975370/Dwarf_Fortress/',
};
// Rien n'est laissé sur le disque : le profil d'Electron vit dans un dossier temporaire, effacé à la sortie.
// Sous Windows, ses fichiers restent verrouillés jusqu'à la fin : on le met dans le dossier déplié, que le .exe efface après nous.
const profil = fs.mkdtempSync(path.join(process.env.PORTABLE_EXECUTABLE_DIR ? path.dirname(process.execPath) : os.tmpdir(), 'pgm-installateur-'));
app.setPath('userData', profil);
app.disableHardwareAcceleration(); // quatre écrans fixes : la carte graphique ne sert à rien, et un pilote en panne n'empêche plus de s'ouvrir
app.on('quit', () => { try { fs.rmSync(profil, { recursive: true, force: true, maxRetries: 3 }); } catch { /* sans importance */ } });

const paquet = process.env.PGM_PAQUET && !app.isPackaged ? process.env.PGM_PAQUET : path.join(process.resourcesPath, 'paquet');
let fenetre = null, occupe = false;
const connus = new Set(); // seuls les dossiers trouvés ou choisis par le joueur sont acceptés

const enClair = (e) => ({ erreur: { code: e.code || e.message, message: String(e.message || e), lignes: e.lignes || null } });
const action = (nom, f) => ipcMain.handle(nom, async (ev, ...a) => {
  if (!fenetre || ev.senderFrame !== fenetre.webContents.mainFrame) return enClair(new Error('REFUSE'));
  try { return await f(...a); } catch (e) { return enClair(e); }
});
const verifier = (jeu) => { if (!connus.has(jeu)) throw new Error('DOSSIER_INCONNU'); return jeu; };
const seul = async (f) => { if (occupe) throw new Error('DEJA_EN_COURS'); occupe = true; try { return await f(); } finally { occupe = false; } };
const progres = (p) => { if (fenetre) fenetre.webContents.send('progres', p); };

action('demarrer', () => {
  const m = M.lireManifeste(paquet), jeux = D.chercherJeux();
  jeux.forEach((j) => connus.add(j));
  return { version: m.version, df: m.df, dfhack: m.dfhack, jeux: jeux.map((jeu) => ({ jeu, etat: M.etat(jeu) })), systeme: /^fr/i.test(app.getLocale() || app.getSystemLocale()) ? 'fr' : 'en' };
});
action('choisir', async () => {
  const r = await dialog.showOpenDialog(fenetre, { properties: ['openDirectory'] });
  if (r.canceled || !r.filePaths[0]) return null;
  const jeu = fs.realpathSync(r.filePaths[0]);
  connus.add(jeu);
  return { jeu, etat: M.etat(jeu) };
});
action('examiner', (jeu) => { const { lignes, ok } = D.examiner(verifier(jeu), M.lireManifeste(paquet)); return { lignes, ok }; });
action('installer', (jeu, langue) => seul(() => M.installer({ jeu: verifier(jeu), langue, paquet }, progres)));
action('desinstaller', (jeu) => seul(() => M.desinstaller({ jeu: verifier(jeu), paquet }, progres)));
action('ouvrir', (id) => { if (Object.hasOwn(LIENS, id)) shell.openExternal(LIENS[id]); });
action('quitter', () => { if (!occupe) app.quit(); });

app.whenReady().then(() => {
  Menu.setApplicationMenu(null);
  session.defaultSession.setPermissionRequestHandler((_w, _p, rendre) => rendre(false));
  session.defaultSession.webRequest.onBeforeRequest((d, rendre) => rendre({ cancel: !/^(file|devtools|data):/.test(d.url) })); // aucun accès à Internet
  fenetre = new BrowserWindow({
    width: 780, height: 640, minWidth: 560, minHeight: 520, show: false, backgroundColor: '#1c1714', title: 'PGM - Dwarf Fortress', icon: path.join(__dirname, 'icone.png'),
    webPreferences: { preload: path.join(__dirname, 'preload.js'), contextIsolation: true, nodeIntegration: false, sandbox: true, devTools: !app.isPackaged, spellcheck: false },
  });
  fenetre.once('ready-to-show', () => fenetre.show());
  fenetre.on('close', (e) => { if (occupe) e.preventDefault(); }); // on ne coupe pas une installation en cours
  fenetre.on('closed', () => { fenetre = null; });
  fenetre.webContents.setWindowOpenHandler(() => ({ action: 'deny' }));
  fenetre.webContents.on('will-navigate', (e) => e.preventDefault());
  fenetre.loadFile(path.join(__dirname, 'index.html'));
});
app.on('window-all-closed', () => app.quit());
