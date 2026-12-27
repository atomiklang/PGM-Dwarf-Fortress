-- Villes capturées : composition des convois, puis leur vie dans une partie simulée.
local T = {}
local function Lo() return reqscript('tradfr/modules/contenu/villes-logique') end
local function un() return 1 end
local function total(c) local n = 0; for _, l in ipairs(c) do n = n + l.objets end; return n end

function T.test_dix_pour_cent()
    local c = Lo().convoi({ ['bars'] = 120, meat = 100, wood = 9 }, 'equilibre', function(k) return k == 'meat' and 5 or 1 end)
    assert(#c == 2 and c[1].cle == 'bars' and c[1].objets == 12, 'moins de dix unités : rien ne part')
    assert(c[2].cle == 'meat' and c[2].objets == 2 and c[2].pile == 5)
end
function T.test_trente_objets_varies()
    local r = {}
    for _, k in ipairs({ 'wood', 'stone', 'meat', 'bars' }) do r[k] = 5000 end
    r['cheese'] = 10
    local c = Lo().convoi(r, 'equilibre', un)
    assert(total(c) == 30 and #c == 5, 'toutes les sortes sont servies, même la plus petite')
end
function T.test_choix()
    local r = { ['bars'] = 100, meat = 100, wood = 100, crafts = 100, drink = 100 }
    local function cles(x) local t = {}; for _, l in ipairs(Lo().convoi(r, x, un)) do t[#t + 1] = l.cle end; table.sort(t); return table.concat(t, ' ') end
    assert(cles('metaux') == 'bars' and cles('nourriture') == 'meat' and cles('materiaux') == 'wood' and cles('rien') == '')
    assert(cles('equilibre') == 'bars crafts meat wood')
end
function T.test_marchandise_non_livrable()
    assert(#Lo().convoi({ meat = 100 }, 'equilibre', function() end) == 0)
end
function T.test_trajet()
    local M = Lo()
    assert(M.trajet(0) == 1 and M.trajet(6) == 2 and M.trajet(500) == 14)
end

function T.test_effets_de_loyaute()
    local M = Lo()
    local function de(v) return M.apres(40, M.effets(v)) end
    assert(de({ demande = true, garnison = 5, gouverneur = 2, relation = 'guerre' }) == 41)
    assert(de({ demande = true, garnison = 0, gouverneur = 0, relation = 'guerre' }) == 29)
    assert(de({ demande = false, garnison = 9, gouverneur = 9, relation = 'paix' }) == 63, 'garnison +10 et gouverneur +5 au plus')
    assert(de({ demande = true }) == 34 and M.apres(3, { { de = -6 } }) == 0 and M.apres(99, { { de = 5 } }) == 100)
end
function T.test_humeur()
    local M = Lo()
    local function un_() return 0 end
    assert(M.humeur(25, true, un_) == 'calme' and M.humeur(24, false, un_) == 'gronde', 'toujours une saison de prévenance')
    assert(M.humeur(24, true, un_) == 'revolte' and M.humeur(24, true, function() return 0.5 end) == 'gronde')
end
function T.test_ville_fidele_envoie_plus()
    local M = Lo()
    assert(M.part(74) == 0.1 and M.part(75) == 0.15)
    assert(total(M.convoi({ meat = 100 }, 'equilibre', un, M.part(80))) == 15)
end
function T.test_niveaux()
    local M = Lo()
    assert(M.niveau(499) == 0 and M.niveau(500) == 1 and M.niveau(1100) == 2 and M.niveau(1e9) == 20)
    assert(M.talent(2) == 0 and M.talent(3) == 1 and M.talent(20) == 5)
end

local function prepare(F, partie)
    local M = reqscript('tradfr/modules/contenu/villes')
    local J = { jour = 100, saison = 1000, partie = partie or {}, annonces = {}, livres = {}, tribut = false, relation = 'guerre', hasard = 0, chef = 11, soldats = { 11, 12 }, accueil = true,
        villes = { [160] = { nom = 'Famecook', distance = 6 } }, reserves = { [160] = { ['bars'] = 100, meat = 40 } } }
    M.acces = {
        pret = function() return true end,
        date = function() return J.jour, J.saison end,
        villes = function() return J.villes end,
        reserves = function(id) return J.reserves[id] end,
        depart = function(_, distance) return reqscript('tradfr/modules/contenu/villes-logique').trajet(distance), J.perte or 0 end,
        tribut = function() return J.tribut end,
        pile = function() return 1 end,
        prelever = function(id, cle, n) J.reserves[id][cle] = J.reserves[id][cle] - n; return true end,
        livrer = function(id, c) if not J.accueil then return nil end; J.livres[#J.livres + 1] = { id, c }; return total(c) end,
        hasard = function() return J.hasard end,
        relation = function() return J.relation end,
        membres = function() return J.soldats end,
        garnison = function(_, l) local r = {}; for _, h in ipairs(l) do r[#r + 1] = { id = h, nom = 'S' .. h, talent = h - 10, gouverneur = h == J.chef } end; return r end,
        nommer = function(_, h) J.chef = h; return true end,
        annoncer = function(q, v, n) J.annonces[#J.annonces + 1] = q .. ':' .. v .. (n and ':' .. n or '') end,
    }
    M.memoire = { lire = function() return J.partie.t and F.json.decode(J.partie.t) or nil end, garder = function(v) J.partie.t = F.json.encode(v) end }
    M.oublier()
    return M, J
end

function T.test_vie_d_un_convoi(F)
    local M, J = prepare(F)
    M.jour()
    assert(J.annonces[1] == 'prise:Famecook' and not M.en_route(160), 'pas de convoi la saison de la prise')
    J.saison = 1001; M.jour()
    assert(J.annonces[2] == 'part:Famecook:2' and J.reserves[160]['bars'] == 90 and J.reserves[160].meat == 36)
    M.oublier(); M.jour()   -- sauvegarde rechargée, convoi en route
    assert(#J.annonces == 2 and #J.livres == 0 and M.en_route(160).arrive == 102, 'un seul convoi par saison')
    J.jour = 102; M.jour(); M.jour()
    assert(#J.livres == 1 and total(J.livres[1][2]) == 14 and J.annonces[3] == 'arrive:Famecook:14' and not M.en_route(160))
end
function T.test_choix_garde_et_rien(F)
    local M, J = prepare(F)
    M.jour(); M.choisir(160, 'rien'); M.oublier()
    assert(M.choix(160) == 'rien')
    J.saison = 1001; M.jour()
    assert(J.reserves[160]['bars'] == 100 and not M.en_route(160))
    M.choisir(160, 'n importe quoi'); assert(M.choix(160) == 'rien')
end
function T.test_ville_perdue(F)
    local M, J = prepare(F)
    M.jour(); J.saison = 1001; M.jour()
    J.villes = {}; J.jour = 110; M.jour(); M.jour()
    assert(#J.livres == 0 and J.annonces[3] == 'perdue_convoi:Famecook' and #J.annonces == 3)
end
function T.test_tribut_du_jeu(F)
    local M, J = prepare(F)
    M.jour(); J.tribut = true; J.saison = 1001; M.jour()
    assert(not M.en_route(160) and J.reserves[160].meat == 40, 'jamais deux livraisons')
    J.tribut = false; J.saison = 1002; M.jour()
    assert(M.en_route(160))
end
function T.test_reserves_illisibles_puis_la(F)
    local M, J = prepare(F)
    M.jour()
    local r = J.reserves; J.reserves = {}; J.saison = 1001; M.jour()
    assert(not M.en_route(160))
    J.reserves = r; M.jour()
    assert(M.en_route(160), 'le convoi part dès que les réserves sont lisibles')
end
function T.test_personne_pour_recevoir(F)
    local M, J = prepare(F)
    M.jour(); J.saison = 1001; M.jour()
    J.accueil = false; J.jour = 105; M.jour()
    assert(M.en_route(160), 'le convoi attend')
    J.accueil = true; M.jour()
    assert(#J.livres == 1)
end
function T.test_loyaute_suit_la_prevision(F)
    local M, J = prepare(F)
    M.jour()
    assert(M.loyaute(160) == 40)
    local l, n = M.prevision(160)
    assert(#l == 4 and n == 34, 'convoi -6, deux soldats +4, gouverneur +1, guerre -5')
    J.saison = 1001; M.jour(); M.jour(); M.oublier()
    assert(M.loyaute(160) == 34, 'une fois par saison, comme annoncé')
end
function T.test_revolte(F)
    local M, J = prepare(F)
    J.soldats = {}
    M.jour()
    for s = 1001, 1002 do J.saison = s; M.jour() end   -- 40, 29, 18 : elle gronde
    assert(M.gronde(160) and not M.revoltee(160))
    M.oublier(); J.saison = 1003; M.jour()
    assert(M.revoltee(160) and not M.en_route(160) and J.annonces[#J.annonces] == 'revolte:Famecook')
    M.oublier(); local avant = J.reserves[160].meat
    J.saison = 1004; M.jour()
    assert(M.revoltee(160) and J.reserves[160].meat == avant, 'elle n’envoie plus rien')
    J.relation = 'paix'; M.choisir(160, 'rien')
    for s = 1005, 1011 do J.saison = s; M.jour() end
    assert(not M.revoltee(160), 'elle finit par se calmer')
end
function T.test_changer_de_gouverneur(F)
    local M, J = prepare(F)
    M.jour()
    assert(M.nommer(160, 12) and J.chef == 12 and select(2, M.prevision(160)) == 35)
    assert(not M.nommer(160, 99) and J.chef == 12, 'seulement un soldat sur place')
end
function T.test_soldats_retenus(F)
    local M, J = prepare(F)
    M.jour(); J.soldats = { 50, 51, 52 }; M.oublier(); M.jour()
    assert(#M.garnison(160) == 2, 'les habitants arrivés ensuite ne sont pas vos soldats')
end
function T.test_memoire_abimee(F)
    local M, J = prepare(F, { t = F and '{["villes"]="x",["convois"]=3}' })
    M.jour()
    assert(J.annonces[1] == 'prise:Famecook')
end
function T.test_ancien_convoi_en_route(F)
    local M, J = prepare(F, { t = '{["villes"]={["160"]={["nom"]="Famecook",["saison"]=1000}},["convois"]={{["ville"]=160,["arrive"]=99,["charge"]={{["cle"]="bars:IRON",["objets"]=3,["pile"]=1}}}}}' })
    M.jour()
    assert(J.livres[1][2][1].cle == 'bars', "convoi d'une ancienne version")
end
return T
