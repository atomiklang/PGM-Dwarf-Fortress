--@module = true
-- TradFr — Responsables du royaume : le nain qui tient déjà ce rôle dans l'écran Nobles décide de ce que PGM permet.
-- Rien n'est ajouté au jeu : on lit son poste, ses compétences, ses besoins, son moral et son bureau. Travailler le fait progresser.

local L = reqscript('tradfr/modules/contenu/postes-logique')
local function T(fr, en) return { fr = fr, en = en } end

-- Le meilleur responsable de ce service, avec son rang du jour ; nil si le poste est vide.
function de(service)
    local mieux
    for _, r in ipairs(acces.responsables(service)) do
        r.service = service
        r.rang, r.effectif = L.rang(r)
        r.niveau, r.efficacite, r.etats = L.niveau(service, r.niveaux), L.efficacite(r), L.etats(r)
        if not mieux or r.rang > mieux.rang or r.rang == mieux.rang and r.effectif > mieux.effectif then mieux = r end
    end
    return mieux
end
function droits(service) local r = de(service); return L.DROITS[service][r and r.rang or 0], r and r.rang or 0 end

-- Pourquoi ce rang n'est pas atteint ({ fr, en }), nil s'il l'est.
function pourquoi(service, voulu)
    local s, r = L.SERVICES[service], de(service)
    if not r then return T('Il vous faut ' .. s.un.fr .. ' : nommez-le dans l\'écran Nobles.', 'You need ' .. s.un.en .. ': appoint one in the Nobles screen.') end
    if r.rang >= voulu then return nil end
    if r.efficacite == 0 then return T(s.nom.fr .. ' à bout de nerfs : il refuse de travailler.', s.nom.en .. ' at breaking point: they refuse to work.') end
    local n = L.SEUILS[voulu]
    return T(s.nom.fr .. ' : niveau ' .. n .. ' demandé, il en a ' .. r.effectif .. ' aujourd\'hui.', s.nom.en .. ': level ' .. n .. ' needed, they have ' .. r.effectif .. ' today.')
end
function apprendre(service)
    local r = de(service)
    if r and r.rang > 0 then acces.former(r.id, L.principale(service, r.niveaux), L.SERVICES[service].gain) end
end

-- Accès au jeu (remplacé dans les tests) --------------------------------------------------------------------------
acces = {}
local ARMES = { 'AXE', 'SWORD', 'DAGGER', 'MACE', 'HAMMER', 'SPEAR', 'CROSSBOW', 'PIKE', 'WHIP', 'BOW', 'MELEE_COMBAT', 'RANGED_COMBAT', 'WRESTLING' }
local function fiche(u, poste)
    local s = u.status.current_soul
    if not s then return nil end
    local r, par = { id = u.id, nom = dfhack.df2utf(dfhack.units.getReadableName(u)), niveaux = {} }, {}
    for _, c in ipairs(s.skills) do par[c.id] = math.max(0, c.rating - math.floor(c.rusty / 2)) end
    for _, x in pairs(L.SERVICES) do for nom in pairs(x.savoirs) do if nom ~= 'arme' then r.niveaux[nom] = par[df.job_skill[nom]] or 0 end end end
    r.niveaux.arme = 0
    for _, a in ipairs(ARMES) do local k = df.job_skill[a]; if k then r.niveaux.arme = math.max(r.niveaux.arme, par[k] or 0) end end
    local p = s.personality
    r.focus = p.undistracted_focus > 0 and math.floor(100 * p.current_focus / p.undistracted_focus) or 100
    r.stress = dfhack.units.getStressCategory(u)
    if poste and poste.required_office > 0 then
        r.sans_bureau = true
        for _, z in ipairs(u.owned_buildings) do if z.type == df.civzone_type.Office then r.sans_bureau = nil end end
    end
    return r
end
local function present(u) return u and dfhack.units.isCitizen(u, true) and dfhack.units.isAlive(u) and dfhack.units.isActive(u) end
-- Les nains du fort qui tiennent un poste ayant cette charge. Un peuple sans ce poste le confie à son chef, sinon au meilleur habitant.
function acces.responsables(service)
    local g, r = df.historical_entity.find(df.global.plotinfo.group_id), {}
    if not g then return r end
    local function tenants(charge)
        local existe, postes = false, {}
        for _, p in ipairs(g.positions.own) do if p.responsibilities[charge] then postes[p.id] = p; existe = true end end
        for _, a in ipairs(g.positions.assignments) do
            local h = postes[a.position_id] and a.histfig >= 0 and df.historical_figure.find(a.histfig)
            local u = h and df.unit.find(h.unit_id)
            if present(u) then r[#r + 1] = fiche(u, postes[a.position_id]) end
        end
        return existe
    end
    if tenants(L.SERVICES[service].charge) or tenants('RECEIVE_DIPLOMATS') then return r end
    for _, u in ipairs(dfhack.units.getCitizens(true)) do if dfhack.units.isAdult(u) then r[#r + 1] = fiche(u) end end
    return r
end
function acces.former(id, metier, gain)
    local U = reqscript('tradfr/modules/contenu/universite')
    local n, e = U.acces.competence(id, metier)
    U.acces.former(id, metier, reqscript('tradfr/modules/contenu/universite-logique').gagner(n, e, gain, 20))
end
