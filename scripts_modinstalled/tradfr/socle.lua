--@module = true
-- TradFr — point d'entrée du socle. Vérifie l'installateur, charge les réglages,
-- démarre les modules choisis, l'horloge et le bouton « PGM » d'ouverture des options.
-- Protégé contre un double démarrage (rechargement de script ou de partie).

local registre = reqscript('tradfr/socle/registre')
local reglages = reqscript('tradfr/socle/reglages')
local installation = reqscript('tradfr/socle/installation')
local horloge = reqscript('tradfr/socle/horloge')
reqscript('tradfr/socle/effets')
reqscript('tradfr/socle/couche')
reqscript('tradfr/socle/bouton')
local evenements = reqscript('tradfr/socle/evenements')

-- Modules livrés (chacun s'enregistre auprès du registre quand il est chargé).
MODULES = {
    'tradfr/modules/traduction', 'tradfr/modules/textes-dfhack', 'tradfr/modules/touches',
    'tradfr/modules/interface/naissances', 'tradfr/modules/interface/etiquettes',
    'tradfr/modules/interface/icones-ateliers', 'tradfr/modules/interface/mois',
    'tradfr/modules/interface/quitter', 'tradfr/modules/interface/astuces-site',
    'tradfr/modules/interface/police', 'tradfr/modules/interface/couleurs-sexe',
    'tradfr/modules/interface/metiers', 'tradfr/modules/interface/sites',
    'tradfr/modules/interface/bilan-site', 'tradfr/modules/interface/outils',
    'tradfr/modules/interface/ressources',
    'tradfr/modules/interface/quetes', 'tradfr/modules/interface/alertes',
    'tradfr/modules/interface/preparation', 'tradfr/modules/interface/preparez-vous',
    'tradfr/modules/visuels/lumieres',
    'tradfr/modules/visuels/meteo',
    'tradfr/modules/visuels/animations',
    'tradfr/modules/musique/musique',
    'tradfr/modules/contenu/nains-par-defaut',
    'tradfr/modules/contenu/animaux',
    'tradfr/modules/contenu/monde',
    'tradfr/modules/contenu/ennemis',
    'tradfr/modules/contenu/royaume',
    'tradfr/modules/contenu/universite',
    'tradfr/modules/contenu/arbres',
    'tradfr/modules/contenu/instincts',
    'tradfr/modules/interface/escouades',
    'tradfr/modules/interface/carte',
    'tradfr/modules/interface/vitesse',
    'tradfr/modules/interface/qualite',
}
-- Un seul message par module en erreur, affiché en bulle et dans la console.
registre.signaler = function(id, err)
    dfhack.printerr(('[TradFr] module « %s » coupé après une erreur : %s'):format(id, tostring(err)))
    local fr = reglages.langue() == 'fr'
    pcall(dfhack.gui.showAnnouncement,
        fr and ('PGM : le module « ' .. id .. ' » a rencontré une erreur et a été coupé.')
           or ('PGM: module "' .. id .. '" hit an error and was turned off.'), COLOR_LIGHTRED, true)
end

function demarrer()
    if TRADFR_SOCLE_DEMARRE then return end
    reglages.charger()
    if not installation.ok() then
        local msg = installation.message(reglages.langue())
        dfhack.printerr('[TradFr] ' .. msg)
        pcall(dfhack.gui.showPopupAnnouncement, msg, COLOR_LIGHTRED)
        return
    end
    TRADFR_SOCLE_DEMARRE = true
    reglages.socle_demarre = function() return TRADFR_SOCLE_DEMARRE == true end
    registre.relancer('socle.effets')
    registre.relancer('socle.bouton')
    for _, chemin in ipairs(MODULES) do
        local ok, err = pcall(reqscript, chemin)
        if not ok then dfhack.printerr(('[TradFr] module « %s » non chargé : %s'):format(chemin, tostring(err))) end
    end
    local connus = {}
    for _, def in ipairs(registre.tous()) do connus[def.id] = true end
    reglages.nettoyer_inconnus(connus)
    for _, def in ipairs(registre.tous()) do
        if not def.systeme and reglages.module_actif(def.id) then registre.activer(def.id) end
    end
    evenements.brancher()
    horloge.demarrer()
end

if not dfhack_flags.module then demarrer() end
