local T = {}
function T.test_cache_un_seul_chargement()
    local X = reqscript('tradfr/socle/textures')
    local n = 0
    dfhack.textures.loadTileset = function() n = n + 1; return { 101, 102 } end
    X._existe = function() return true end
    local a = X.feuille('icones', 32, 32)
    local b = X.feuille('icones', 32, 32)
    assert(n == 1 and a == b and a[1] == 101)
end
function T.test_images_du_jeu_avant_celles_du_monde()   -- la copie du mod gardée par un monde peut être plus vieille
    local X = reqscript('tradfr/socle/textures')
    local lus = {}
    dfhack.textures.loadTileset = function(c) lus[#lus + 1] = c; return { 1 } end
    X._existe = function() return true end
    X.feuille('a', 8, 12)
    X._existe = function(c) return c:find('/art/') ~= nil end
    X.feuille('b', 8, 12)
    assert(lus[1] == '/df/tradfr/a.png' and lus[2]:find('/art/b.png'), lus[1] .. ' ' .. lus[2])
end
function T.test_fichier_absent_nil_et_un_seul_avertissement(F)
    local X = reqscript('tradfr/socle/textures')
    dfhack.textures.loadTileset = function() error('ne doit pas être appelé') end
    X._existe = function() return false end
    assert(X.feuille('absente', 8, 12) == nil)
    assert(X.feuille('absente', 8, 12) == nil)
    assert(#F.erreurs == 1, 'avertissements : ' .. #F.erreurs)
end
function T.test_chargement_qui_plante_renvoie_nil(F)
    local X = reqscript('tradfr/socle/textures')
    dfhack.textures.loadTileset = function() error('png abîmé') end
    X._existe = function() return true end
    assert(X.feuille('cassee', 8, 12) == nil)
    assert(#F.erreurs == 1)
end
return T
