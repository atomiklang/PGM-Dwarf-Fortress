-- Quêtes des nouveautés : apparition selon le monde, validation, textes complets.
local T = {}
local function N(o)
    local M = reqscript('tradfr/modules/interface/quetes-nouveautes')
    local m = { modeles = {}, recettes = {}, construits = {}, lingots = {}, actifs = {}, objets = {}, faites = {}, evts = {}, villes = {}, escouades = 0 }
    for k, v in pairs(o or {}) do m[k] = v end
    local A = M.acces
    A.modele = function(c) return m.modeles[c] end
    A.recette = function(c) return m.recettes[c] end
    A.construit = function(c) return m.construits[c] or false end
    A.fini = function(_, n) return m.construits[n] or false end
    A.lingot = function(c) return m.lingots[c] or false end
    A.objet = function(g) return m.objets[g] or false end
    A.objet_nomme = function(_, n) return m.objets[n] or false end
    A.graine = function() return m.objets.graine or false end
    A.actif = function(i) return m.actifs[i] or false end
    A.eleve = function() return m.eleve or false end
    A.villes = function() return m.villes end
    A.faite = function(i) return m.faites[i] or false end
    A.evenement = function(i) return m.evts[i] or false end
    A.escouades = function() return m.escouades end
    A.taverne = function() return m.taverne or false end
    A.temple = function() return m.temple or false end
    local q = {}
    for _, x in ipairs(M.QUETES) do q[x.id] = x end
    return M, m, q
end
function T.test_jeu_de_base_seul_aucune_quete()
    local M = N()
    assert(#M.QUETES == 16)
    for _, q in ipairs(M.QUETES) do assert(not q.visible(), q.id) end
end
function T.test_textes_complets_et_affichables()
    -- lettres accentuées que la police du jeu possède (cp437)
    local permis = {}
    for c in ('éèêëàâäçîïôöûùüÿÉÆæÇ'):gmatch('[\195][\128-\191]') do permis[c] = true end
    local M, vus = N(), {}
    for _, q in ipairs(M.QUETES) do
        assert(q.bonus and not vus[q.id], q.id); vus[q.id] = true
        for _, c in ipairs({ 'titre', 'but', 'p', 'e', 'a' }) do assert(q[c .. '_fr'] and q[c .. '_en'], q.id .. ' ' .. c) end
        assert(#q.e_fr == #q.e_en and #q.e_fr >= 2 and #q.e_fr <= 4, q.id)
        for k in pairs(q.etapes or {}) do assert(q.e_fr[k], q.id .. ' étape ' .. k) end
        local function lisible(s) for c in s:gmatch('[\194-\244][\128-\191]*') do assert(permis[c], q.id .. ' : ' .. c) end end
        for k, v in pairs(q) do if type(v) == 'string' then lisible(v) end end
        for _, s in ipairs(q.e_fr) do lisible(s) end
        for _, s in ipairs(q.e_en) do assert(not s:find('[\128-\255]'), q.id) end
    end
end
function T.test_module_coupe_masque()
    local _, m, q = N({ modeles = { PGM_UNIVERSITY = {} }, escouades = 3 })
    assert(not q.pgm_universite.visible() and not q.pgm_ville.visible() and not q.pgm_escouades.visible())
    m.actifs = { universite = true, royaume = true, escouades = true }
    assert(q.pgm_universite.visible() and q.pgm_ville.visible() and q.pgm_escouades.visible())
    m.escouades = 1; assert(not q.pgm_ville.visible() and q.pgm_escouades.visible())
end
function T.test_metaux_dans_l_ordre()
    local _, m, q = N({ recettes = { PURIFY_MITHRIL_FFF = true, MAKE_DWARFSTEEL_FFF = true }, modeles = { BLAST_FURNACE_FFF = {}, RUNECRAFTER_FFF = {} } })
    assert(q.pgm_mithril.visible() and not q.pgm_haut_fourneau.visible() and not q.pgm_acier_nain.visible() and not q.pgm_runes.visible())
    m.lingots.IMPURE_MITHRIL_FFF = true; assert(q.pgm_mithril.ok() and not q.pgm_haut_fourneau.ok())
    m.faites.magma = true; assert(q.pgm_haut_fourneau.visible() and not q.pgm_acier_nain.visible())
    m.construits.BLAST_FURNACE_FFF = true; assert(q.pgm_acier_nain.visible())
    m.lingots.MITHRIL_MEPH = true; assert(q.pgm_haut_fourneau.ok())
    m.evts.adamantine = true; assert(q.pgm_runes.visible() and not q.pgm_runes.ok())
    m.objets.RUNEFORGED = true; assert(q.pgm_runes.ok())
end
function T.test_ville_prise_puis_gardee()
    local _, m, q = N({ actifs = { royaume = true }, escouades = 2 })
    assert(not q.pgm_ville.ok() and not q.pgm_loyaute.visible())
    m.villes = { 40 }; m.escouades = 0
    assert(q.pgm_ville.visible() and q.pgm_ville.ok() and q.pgm_loyaute.visible() and not q.pgm_loyaute.ok())
    m.villes = { 40, 60 }; assert(q.pgm_loyaute.ok())
end
return T
