-- Options PGM : chaque module rangé une seule fois, expliqué dans les deux langues ; lignes d'un onglet.
local T = {}
local function lire(p) local f = assert(io.open(p)); local s = f:read('*a'); f:close(); return s end
local function modules_livres()
    local ids = {}
    for chemin in lire('scripts_modinstalled/tradfr/socle.lua'):match('MODULES = (%b{})'):gmatch("'(tradfr/[^']+)'") do
        local s, trouve = lire('scripts_modinstalled/' .. chemin .. '.lua'), false
        for bloc in s:gmatch('enregistrer(%b())') do local id = bloc:match("id = '([^']+)'"); if id then ids[id] = true; trouve = true end end
        for bloc in s:gmatch('heberger%s*(%b{})') do local id = bloc:match("id = '([^']+)'"); if id then ids[id] = true; trouve = true end end
        for bloc in s:gmatch('heberger(%b())') do local id = bloc:match("id = '([^']+)'"); if id then ids[id] = true; trouve = true end end
        assert(trouve, 'aucun module trouvé dans ' .. chemin)
    end
    return ids
end
local function ranges(C)
    local vus = {}
    for _, o in ipairs(C.ONGLETS) do for _, s in ipairs(o.sections) do for _, id in ipairs(s.modules) do vus[id] = (vus[id] or 0) + 1 end end end
    return vus
end
local function prepare(F)
    local G = reqscript('tradfr/socle/reglages'); G._fs, G._json = F.fs, F.json; G.charger()
    return reqscript('tradfr/socle/catalogue'), reqscript('tradfr/socle/registre'), G
end
local function trouver(l, id) for _, x in ipairs(l) do if x.id == id then return x end end end

function T.test_chaque_module_range_une_seule_fois(F)
    local C = prepare(F)
    local livres, vus = modules_livres(), ranges(C)
    for id in pairs(livres) do assert(vus[id] == 1, id .. ' rangé ' .. tostring(vus[id] or 0) .. ' fois') end
    for id in pairs(vus) do assert(livres[id], id .. " n'existe pas") end
end
function T.test_nom_et_explication_dans_les_deux_langues(F)
    local C = prepare(F)
    for id in pairs(ranges(C)) do
        local t = C.TEXTES[id]; assert(t, id .. ' sans texte')
        for _, l in ipairs({ 'fr', 'en' }) do
            assert(t.nom[l] and #t.nom[l] > 0 and t.aide[l] and #t.aide[l] > 20, id .. ' ' .. l)
            local _, n = t.nom[l]:gsub('[^\128-\191]', ''); assert(n <= 56, id .. ' nom trop long : ' .. n)
            _, n = t.aide[l]:gsub('[^\128-\191]', ''); assert(n <= 200, id .. ' aide trop longue : ' .. n)
        end
    end
end
function T.test_lignes_titre_case_et_explication(F)
    local C, R = prepare(F)
    R.enregistrer({ id = 'vitesse', volet = 'interface', nom = { fr = 'x', en = 'x' } }); R.activer('vitesse')
    local l = C.lignes('gameplay')
    assert(l[1].titre and l[1].texte.fr == 'Combat')
    local v = trouver(l, 'vitesse')
    assert(v.coche == true and not v.erreur and v.texte == C.TEXTES.vitesse.nom and v.aide == C.TEXTES.vitesse.aide)
    for i, x in ipairs(l) do if x.titre then assert(l[i + 1] and not l[i + 1].titre, 'section vide affichée') end end
    assert(not trouver(C.lignes('interface'), 'vitesse'))
end
function T.test_module_coupe_et_en_erreur(F)
    local C, R, G = prepare(F)
    R.signaler = function() end
    R.enregistrer({ id = 'vitesse', volet = 'interface', nom = {} })
    G.module_choisir('vitesse', false)
    assert(trouver(C.lignes('gameplay'), 'vitesse').coche == false)
    R.enregistrer({ id = 'quetes', volet = 'interface', nom = {}, demarrer = function() error('raté') end }); R.activer('quetes')
    assert(trouver(C.lignes('gameplay'), 'quetes').erreur == true)
end
function T.test_module_inconnu_visible_dans_autres(F)
    local C, R = prepare(F)
    R.enregistrer({ id = 'nouveau', volet = 'contenu', nom = { fr = 'Nouveau', en = 'New' } })
    local v = trouver(C.lignes('gameplay'), 'nouveau')
    assert(v and v.texte.fr == 'Nouveau')
end
function T.test_module_systeme_seulement_en_erreur(F)
    local C, R = prepare(F)
    R.signaler = function() end
    R.enregistrer({ id = 'socle.x', systeme = true, volet = 'interface', nom = { fr = 'X', en = 'X' }, demarrer = function() error('raté') end })
    assert(#C.lignes('gameplay') == 0)
    R.activer('socle.x')
    for _, o in ipairs(C.ONGLETS) do assert(C.lignes(o.id)[1].relancer == 'socle.x') end
end
function T.test_sous_reglages_sous_leur_module(F)
    local C, R = prepare(F)
    R.enregistrer({ id = 'ennemis', volet = 'contenu', nom = {} }); R.activer('ennemis')
    C.SOUS.ennemis = function() return { { texte = { fr = 'Niveau : Rusé', en = 'Level: Cunning' }, agir = function() end } } end
    local l = C.lignes('gameplay')
    for i, x in ipairs(l) do if x.id == 'ennemis' then assert(l[i + 1].agir and l[i + 1].retrait and l[i + 1].aide, 'réglage absent') end end
    C.SOUS.ennemis = function() error('panne') end
    assert(trouver(C.lignes('gameplay'), 'ennemis'), 'une panne de sous-réglage cache le module')
end
function T.test_module_retire_reste_cache(F)
    local C, R = prepare(F)
    R.enregistrer({ id = 'demo', volet = 'interface', nom = { fr = 'Démo', en = 'Demo' } })   -- vieille copie du mod, relue par DFHack
    assert(#C.lignes('gameplay') == 0)
end
return T
