-- Préparation du voyage : talents, bêtes, familles, départ conseillé.
local T = {}
local function L() return reqscript('tradfr/modules/interface/embarquement-logique'), reqscript('tradfr/modules/interface/embarquement-talents') end
local function vec(t)
    local n, d = #t, {}; for i, x in ipairs(t) do d[i - 1] = x end
    local u = newproxy(true); local m = getmetatable(u)
    local M = { insert = function(_, _, x) d[n] = x; n = n + 1 end, erase = function(_, i) for k = i, n - 2 do d[k] = d[k + 1] end; d[n - 1] = nil; n = n - 1 end }
    m.__len = function() return n end
    m.__index = function(_, k) if type(k) == 'number' then return d[k] end return M[k] end
    m.__newindex = function(_, k, x) d[k] = x end
    return u
end
function T.test_talents_cinq_au_plus_et_dix_a_donner()
    local l = L()
    local n = { skill_picks_left = 10, skilllevel = { [1] = 0, [2] = 0, [3] = 0 } }
    assert(l.talent(n, 1, 10) == 5 and n.skilllevel[1] == 5 and n.skill_picks_left == 5)
    assert(l.talent(n, 2, 10) == 5 and n.skill_picks_left == 0)
    assert(l.talent(n, 3, 1) == 0 and n.skilllevel[3] == 0)
    assert(l.talent(n, 1, -1) == -1 and n.skill_picks_left == 1)
    l.oublier(n, { 1, 2, 3 }); assert(n.skill_picks_left == 10 and n.skilllevel[2] == 0)
end
function T.test_roles_comptent_dix_talents_connus()
    local l, D = L()
    for _, r in ipairs(D.ROLES) do
        local s = 0
        for k, x in pairs(r.talents) do assert(D.TALENTS[k], k); assert(x <= 5); s = s + x end
        assert(s == 10, r.fr .. ' ' .. s)
    end
    local num, tous, n = {}, {}, { skill_picks_left = 3, skilllevel = {} }
    for k in pairs(D.TALENTS) do tous[#tous + 1] = #tous + 1; num[k] = #tous; n.skilllevel[#tous] = 0 end
    n.skilllevel[num.COOK], n.skill_picks_left = 5, 5
    l.donner_role(n, D.ROLES[1], tous, function(k) return num[k] end)
    assert(n.skill_picks_left == 0 and n.skilllevel[num.MINING] == 5 and n.skilllevel[num.COOK] == 0)
end
function T.test_textes_des_talents_tiennent()
    local _, D = L()
    for k, t in pairs(D.TALENTS) do
        assert(#t == 4, k)
        for i = 1, 4 do local n = select(2, t[i]:gsub('[^\128-\191]', '')); assert(n <= (i < 3 and 21 or 52), k .. ' : ' .. t[i]) end
    end
    for _, m in ipairs(D.METIERS) do for _, k in ipairs(m.talents) do assert(D.TALENTS[k], k) end end
end
function T.test_metier_et_equipe()
    local l = L()
    assert(l.metier({}) == nil)
    assert(l.metier({ MINING = 5 }) == 'Mineur')
    assert(l.metier({ WOODCUTTING = 5, CARPENTRY = 4 }) == 'Bûcheron et charpentier')
    assert(l.metier({ MINING = 5, APPRAISAL = 4 }) == 'Mineur et évaluateur', l.metier({ MINING = 5, APPRAISAL = 4 }))
    local m = l.metiers({ { court = 'A', noms = { MINING = 2 } }, { court = 'B', noms = { MINING = 4 } } })
    assert(m[1].qui == 'B' and m[2].qui == nil)
end
function T.test_betes_comme_le_jeu()
    local l = L()
    assert(l.prix_bete(30) == 16 and l.prix_bete(30, true) == 31 and l.prix_bete(20) == 11 and l.prix_bete(200) == 101)   -- prix lus dans le jeu
    local v = { chosen_pet_index = vec{}, chosen_pet_num = vec{}, availpetrace_num = vec{ 0, 0, 0 }, points_remaining = 40 }
    assert(l.changer_bete(v, 1, 5, 16) == 2 and v.points_remaining == 8 and v.availpetrace_num[1] == 2)
    assert(#v.chosen_pet_index == 1 and v.chosen_pet_index[0] == 1 and v.chosen_pet_num[0] == 2)
    assert(l.changer_bete(v, 1, -10, 16) == -2 and v.points_remaining == 40 and #v.chosen_pet_index == 0 and v.availpetrace_num[1] == 0)
    assert(l.changer_bete(v, 0, -1, 16) == 0)
end
function T.test_familles_et_icones()
    local l = L()
    local P = reqscript('tradfr/socle/planches')
    assert(l.FAMILLES[l.famille('Tools', 'ITEM_TOOL_JUG')].fr == 'Outils' and l.FAMILLES[l.famille('Tools', 'PART_LUTE')].fr == 'Divers')
    assert(l.FAMILLES[l.famille('NouvelleCategorie')].fr == 'Divers')
    for _, f in ipairs(l.FAMILLES) do assert(P.ICONES[f.icone], f.icone); for _, c in ipairs(f.cats or {}) do assert(P.ICONES[l.icone(c, '')], c) end end
    for _, f in ipairs(l.FAMILLES_BETES) do assert(P.ICONES[f.icone], f.icone) end
    local _, D = L(); for _, r in ipairs(D.ROLES) do assert(P.ICONES[r.icone], r.icone) end
    assert(l.icone('Weapons', 'ITEM_WEAPON_AXE_BATTLE') == 'hache')
end
local function o(cat, prix, qte, plus) local x = { cat = cat, sorte = '', qte = qte or 0, prix = function() return prix end }; for k, y in pairs(plus or {}) do x[k] = y end; return x end
function T.test_depart_prend_ce_qui_existe()
    local l = L()
    local c = {}; for _, x in ipairs(l.DEPARTS.vanilla) do c[x.cle] = x end
    local dodu, autre = o('Seeds', 4, 0, { plante = 'MUSHROOM_HELMET_PLUMP', souterraine = true }), o('Seeds', 1, 0, { plante = 'STONECAP_FFF', souterraine = true })
    assert(l.meilleur(c.semer, { autre, dodu }) == dodu)      -- le casque dodu s'il est là
    assert(l.meilleur(c.semer, { autre }) == autre)           -- sinon une autre graine de caverne
    assert(l.meilleur(c.semer, { o('Seeds', 1, 0, { plante = 'BARLEY', souterraine = false }) }) == nil)
    assert(l.meilleur(c.enclume, { o('Anvils', 100), o('Anvils', 50) }).prix() == 50)
    local r = l.conseils(l.DEPARTS.vanilla, { o('Drinks', 1, 45), o('Anvils', 50, 1) })
    assert(#r == 2 and r[1].ok and not r[2].ok and r[2].manque == 15)
end
function T.test_full_overhaul_a_son_propre_depart()
    local l = L()
    local cles = {}; for i, x in ipairs(l.DEPARTS.overhaul) do cles[x.cle] = i end
    assert(cles.surface and cles.garde and #l.DEPARTS.overhaul == #l.DEPARTS.vanilla + 2)
    for _, x in ipairs(l.DEPARTS.vanilla) do assert(x.cle ~= 'surface' and x.cle ~= 'garde') end
end
function T.test_famille_montree_par_une_bete()
    local L = reqscript('tradfr/modules/interface/embarquement-logique')
    local coq, poule, petit, oie = { id = 'BIRD_CHICKEN', oeufs = true, adulte = true }, { id = 'BIRD_CHICKEN', oeufs = true, adulte = true, femelle = true }, { id = 'BIRD_CHICKEN', oeufs = true, femelle = true }, { id = 'BIRD_GOOSE', oeufs = true, adulte = true, femelle = true }
    local f = { cle = 'oeufs', modeles = { 'BIRD_CHICKEN' } }
    assert(L.exemple(f, { petit, oie, coq, poule }) == poule and L.exemple(f, { petit, oie }) == oie and L.exemple(f, { petit }) == nil and L.exemple({}, { poule }) == nil)
end
return T
