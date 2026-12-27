--@module = true
-- TradFr — moteur d'effets commun (lumières, animations). Les effets sont mis à
-- jour par l'horloge et dessinés par la couche, par priorité croissante.
-- Un effet qui plante est retiré seul, avec un seul avertissement.
-- effet = { id, priorite, mettre_a_jour(n)?, dessiner(dc, vue)?, vues? }

local registre = reqscript('tradfr/socle/registre')

liste = liste or {}

local rang = 0   -- ordre d'ajout, pour départager deux effets de même priorité
local function trier()
    table.sort(liste, function(a, b)
        local pa, pb = a.priorite or 0, b.priorite or 0
        if pa ~= pb then return pa < pb end
        return a._rang < b._rang
    end)
end

function retirer(id)
    for i = #liste, 1, -1 do if liste[i].id == id then table.remove(liste, i) end end
end

function ajouter(effet)
    assert(type(effet) == 'table' and effet.id, 'effet sans id')
    retirer(effet.id)
    rang = rang + 1
    effet._rang = rang
    liste[#liste+1] = effet
    trier()
end

local function appeler(effet, nom, ...)
    local f = effet[nom]
    if not f then return end
    local ok, err = pcall(f, ...)
    if not ok then
        retirer(effet.id)
        dfhack.printerr(('[TradFr] effet « %s » retiré après une erreur : %s'):format(effet.id, tostring(err)))
    end
end

local function concerne(e, vue)
    if not e.vues then return true end
    for _, v in ipairs(e.vues) do if v == vue then return true end end
    return false
end

local function copier()
    local c = {}
    for i, e in ipairs(liste) do c[i] = e end
    return c
end

function mettre_a_jour_effets(n)
    local copie = copier()
    for _, e in ipairs(copie) do appeler(e, 'mettre_a_jour', n) end
end

function dessiner_effets(dc, vue)
    local copie = copier()
    for _, e in ipairs(copie) do if concerne(e, vue) then appeler(e, 'dessiner', dc, vue) end end
end

registre.enregistrer({
    id = 'socle.effets', nom = { fr = 'Moteur d\'effets', en = 'Effects engine' }, volet = 'visuels',
    systeme = true,
    demarrer = function() end,
    arreter = function() end,
    tick = mettre_a_jour_effets,
    dessiner = dessiner_effets,
})
