--@module = true
-- TradFr — Icônes d'ateliers : dans le menu de construction, chaque atelier de mod montre sa propre
-- icône (LIST_ICON de ses graphismes) au lieu de l'icône générique. Idée de Topples' Workshop Icons.
-- Arrêt : rien à remettre, le jeu reconstruit le menu à chaque ouverture.

local registre = reqscript('tradfr/socle/registre')

function corriger()
    if not dfhack.isMapLoaded() then return end
    local pages = df.global.game.main_interface.construction.page
    if #pages < 2 then return end
    local ateliers = df.global.world.raws.buildings.workshops
    for p = 1, #pages - 1 do
        for _, bouton in ipairs(pages[p].bb_button) do
            local id = bouton.custom_building_id
            if id and id > -1 then
                local def = df.building_def.find(id)
                local tex = def and def.list_icon_texpos or (ateliers[id] and ateliers[id].list_icon_texpos)
                if tex and tex > 0 and bouton.texpos ~= tex then bouton.texpos = tex end
            end
        end
    end
end

registre.enregistrer({
    id = 'icones-ateliers', volet = 'interface',
    nom = { fr = "Icônes des ateliers de mods", en = 'Modded workshop icons' },
    intervalle = 10,
    demarrer = function() end, arreter = function() end,
    tick = corriger,
})
