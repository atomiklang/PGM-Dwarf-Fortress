'use strict';
const { contextBridge, ipcRenderer } = require('electron');
const appel = (nom) => (...a) => ipcRenderer.invoke(nom, ...a);
contextBridge.exposeInMainWorld('pgm', {
  demarrer: appel('demarrer'), choisir: appel('choisir'), examiner: appel('examiner'), installer: appel('installer'),
  desinstaller: appel('desinstaller'), ouvrir: appel('ouvrir'), quitter: appel('quitter'),
  surProgres: (f) => { ipcRenderer.on('progres', (_e, p) => f(p)); },
});
