'use strict';
// Fabrique le programme pour un système. Usage : node empaqueter.js linux|windows <dossier de fabrication> <dossier des archives Electron>
// Le dossier de fabrication contient node_modules (electron-builder, tailwind) ; rien n'y est pris pour le programme livré.
const fs = require('node:fs'), path = require('node:path'), crypto = require('node:crypto'), { execFileSync } = require('node:child_process');
const { assembler, INTERDIT } = require('./livraison.js');
const ICI = path.resolve(__dirname, '..'), [, , plateforme, F, archives] = process.argv;
const fab = path.resolve(F), win = plateforme === 'windows', ELECTRON = '45.8.2';
const eb = require(path.join(fab, 'node_modules/electron-builder'));
const version = require('../package.json').version, travail = path.join(fab, 'travail-' + plateforme);
const taille = (p) => { const s = fs.lstatSync(p); return s.isDirectory() ? fs.readdirSync(p).reduce((a, n) => a + taille(path.join(p, n)), 0) : s.size; };
const tous = (d) => fs.readdirSync(d, { withFileTypes: true }).flatMap((e) => (e.isDirectory() ? tous(path.join(d, e.name)) : [path.join(d, e.name)]));

// Archive d'Electron : on contrôle l'empreinte publiée avant de s'en servir.
const nom = `electron-v${ELECTRON}-${win ? 'win32' : 'linux'}-x64.zip`, zip = path.join(path.resolve(archives), nom);
const attendu = fs.readFileSync(path.join(archives, 'SHASUMS256.txt'), 'utf8').split('\n').find((l) => l.endsWith('*' + nom)).split(' ')[0];
if (crypto.createHash('sha256').update(fs.readFileSync(zip)).digest('hex') !== attendu) throw new Error('empreinte fausse : ' + nom);

fs.rmSync(travail, { recursive: true, force: true });
const appli = path.join(travail, 'appli'), dist = path.join(travail, 'electron');
fs.mkdirSync(dist, { recursive: true });
execFileSync('unzip', ['-q', zip, '-d', dist]);
execFileSync(path.join(__dirname, 'style.sh'), [fab]);
const m = assembler(plateforme, path.join(travail, 'paquet'), version);
for (const f of ['fenetre/main.js', 'fenetre/preload.js', 'fenetre/index.html', 'fenetre/ui.js', 'fenetre/textes.js', 'fenetre/style.css', 'fenetre/icone.png', 'moteur/moteur.js', 'moteur/detection.js', 'moteur/transaction.js', 'moteur/textes.js']) {
  fs.mkdirSync(path.dirname(path.join(appli, f)), { recursive: true });
  fs.copyFileSync(path.join(ICI, f), path.join(appli, f));
}
const { name, productName, description, author, main } = require('../package.json');
fs.writeFileSync(path.join(appli, 'package.json'), JSON.stringify({ name, productName, version, description, author, main }));

// Composants d'Electron inutiles à quatre écrans sans 3D ni vidéo. Chaque retrait a été essayé.
const GARDE_LANGUES = new Set(['fr.pak', 'en-US.pak']);
const RETIRE = ['libvk_swiftshader.so', 'vk_swiftshader_icd.json', 'libvulkan.so.1', 'vk_swiftshader.dll', 'vulkan-1.dll', 'dxcompiler.dll', 'dxil.dll', 'd3dcompiler_47.dll', 'libEGL.so', 'libGLESv2.so', 'libEGL.dll', 'libGLESv2.dll', 'chrome-sandbox', 'chrome_crashpad_handler', 'resources/default_app.asar'];
function alleger(ctx) {
  const d = ctx.appOutDir, avant = taille(d);
  for (const n of fs.readdirSync(path.join(d, 'locales'))) if (!GARDE_LANGUES.has(n)) fs.rmSync(path.join(d, 'locales', n));
  for (const n of RETIRE) fs.rmSync(path.join(d, n), { force: true });
  if (!win) { // Certains systèmes (Ubuntu récente) interdisent le bac à sable de Chromium : on le demande seulement s'il est permis.
    const b = path.join(d, name);
    fs.renameSync(b, b + '-bin');
    fs.writeFileSync(b, `#!/bin/sh\nici=$(dirname "$(readlink -f "$0")")\nif [ "$(cat /proc/sys/kernel/apparmor_restrict_unprivileged_userns 2>/dev/null)" != 1 ] && unshare -Ur true 2>/dev/null; then set -- "$@"; else set -- --no-sandbox "$@"; fi\nexec "$ici/${name}-bin" "$@"\n`, { mode: 0o755 });
  }
  const interdits = tous(d).filter((f) => INTERDIT.test(path.relative(d, f)));
  if (interdits.length) throw new Error('interdit dans le livrable : ' + interdits.join(', '));
  console.log(`allégé : ${(avant / 1e6).toFixed(0)} -> ${(taille(d) / 1e6).toFixed(0)} Mo dépliés`);
}

// L'empaqueteur compresse au niveau par défaut : on refait l'image au plus serré, avec le même lanceur.
function resserrer(f) {
  const lanceur = fs.readFileSync(f).subarray(0, Number(execFileSync(f, ['--appimage-offset'], { encoding: 'utf8' })));
  execFileSync(f, ['--appimage-extract'], { cwd: travail, stdio: 'ignore' });
  const racine = path.join(process.env.ELECTRON_BUILDER_CACHE, 'appimage@1.0.3'), outil = path.join(racine, fs.readdirSync(racine).find((n) => fs.existsSync(path.join(racine, n, 'linux/x64/mksquashfs'))), 'linux/x64/mksquashfs');
  fs.rmSync(f);
  execFileSync(outil, [path.join(travail, 'squashfs-root'), f, '-offset', String(lanceur.length), '-all-root', '-noappend', '-no-progress', '-quiet', '-no-xattrs', '-comp', 'zstd', '-Xcompression-level', '22', '-b', '1M']);
  const d = fs.openSync(f, 'r+'); fs.writeSync(d, lanceur, 0, lanceur.length, 0); fs.closeSync(d);
  fs.chmodSync(f, 0o755);
  fs.rmSync(path.join(travail, 'squashfs-root'), { recursive: true });
}

process.env.ELECTRON_BUILDER_CACHE ||= path.join(fab, 'cache');
const parasites = ['appli', 'paquet'].flatMap((d) => fs.readdirSync(path.join(travail, d), { recursive: true })).filter((f) => /(^|[\\/])\.claude|\.avant-/.test(f));
if (parasites.length) throw new Error('à ne pas livrer : ' + parasites.join(', '));
// electron-builder n'accepte pas d'autre lanceur portable : on remplace son modèle, dans notre dossier de fabrication.
fs.copyFileSync(path.join(ICI, 'fabrique/portable.nsi'), path.join(fab, 'node_modules/app-builder-lib/templates/nsis/portable.nsi'));
eb.build({
  targets: (win ? eb.Platform.WINDOWS : eb.Platform.LINUX).createTarget(win ? 'portable' : 'AppImage', eb.Arch.x64),
  projectDir: appli, publish: 'never',
  config: {
    appId: 'fr.atomiklang.pgm', productName, electronVersion: ELECTRON, electronDist: dist, npmRebuild: false, asar: true, compression: 'maximum',
    directories: { output: path.join(travail, 'sortie'), buildResources: path.join(ICI, 'fenetre') },
    files: ['**/*'], extraResources: [{ from: path.join(travail, 'paquet'), to: 'paquet' }], afterPack: alleger,
    icon: path.join(ICI, 'fenetre/icone.png'),
    toolsets: { appimage: '1.0.3' }, // lanceur sans dépendance : l'ancien demande FUSE 2, absent des Ubuntu récentes
    linux: { category: 'Game', executableName: name, artifactName: `PGM-Installateur-${version}-Linux.AppImage` },
    win: { artifactName: `PGM-Installateur-${version}-Windows.exe` }, portable: { useZip: false, splashImage: path.join(ICI, 'fabrique/attente.bmp') },
  },
}).then((l) => {
  if (!win) l.filter((x) => x.endsWith('.AppImage')).forEach(resserrer);
  for (const f of l.filter((x) => /\.(AppImage|exe)$/.test(x))) console.log(`${path.basename(f)} : ${(fs.statSync(f).size / 1e6).toFixed(1)} Mo, ${m.fichiers.length} fichiers livrés\n${f}`);
}, (e) => { console.error(e); process.exit(1); });
