return function()   -- fausses données (tests et aperçu)
    local f = { w = 78, h = 38, titre = { fr = 'PREPARATIONS', en = 'LOADOUTS' }, choisi = 2, etat = { nom = 'Fort du nord' }, message = { 'Enregistre : Mineurs (24 sortes d\'objets).', 'vert' },
        liste = { { nom = 'Depart simple', sortes = 18 }, { nom = 'Mineurs', sortes = 24, betes = 6 }, { nom = 'Militaire', sortes = 31 } } }
    function f:existe() return false end
    for _, n in ipairs({ 'choisir', 'charger', 'sauver' }) do f[n] = function(_, x) f.dernier = { n, x } end end
    return f
end
