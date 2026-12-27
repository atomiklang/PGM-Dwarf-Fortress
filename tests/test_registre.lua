local T = {}
local function compteur()
    local c = { demarrer = 0, arreter = 0, tick = 0 }
    return c, {
        demarrer = function() c.demarrer = c.demarrer + 1 end,
        arreter = function() c.arreter = c.arreter + 1 end,
    }
end
local function module(id, extra)
    local c, fn = compteur()
    local def = { id = id, nom = { fr = id, en = id }, volet = 'interface',
                  demarrer = fn.demarrer, arreter = fn.arreter }
    for k, v in pairs(extra or {}) do def[k] = v end
    return c, def
end

function T.test_demarre_une_seule_fois()
    local R = reqscript('tradfr/socle/registre')
    local c, def = module('a')
    R.enregistrer(def); R.enregistrer(def)
    R.activer('a'); R.activer('a')
    assert(c.demarrer == 1, 'demarrer appelé ' .. c.demarrer .. ' fois')
    assert(R.etat('a') == 'actif')
end

function T.test_erreur_coupe_le_module()
    local R = reqscript('tradfr/socle/registre')
    local signale = 0
    R.signaler = function() signale = signale + 1 end
    local c, def = module('b', { tick = function() error('boum') end })
    R.enregistrer(def); R.activer('b')
    for _ = 1, 3 do R.appeler('b', 'tick', 1) end
    assert(R.etat('b') == 'en_erreur')
    assert(#R.actifs() == 0)
    assert(signale == 1, 'signalé ' .. signale .. ' fois')
    assert(c.arreter == 1)
end

function T.test_un_module_en_erreur_n_arrete_pas_les_autres()
    local R = reqscript('tradfr/socle/registre')
    R.signaler = function() end
    local _, mauvais = module('m', { tick = function() error('x') end })
    local vus = 0
    local _, bon = module('n', { tick = function() vus = vus + 1 end })
    R.enregistrer(mauvais); R.enregistrer(bon)
    R.activer('m'); R.activer('n')
    for _, d in ipairs(R.actifs()) do R.appeler(d.id, 'tick', 1) end
    for _, d in ipairs(R.actifs()) do R.appeler(d.id, 'tick', 2) end
    assert(vus == 2)
    assert(R.etat('n') == 'actif')
end

function T.test_desactiver_appelle_arreter()
    local R = reqscript('tradfr/socle/registre')
    local c, def = module('d')
    R.enregistrer(def); R.activer('d'); R.desactiver('d')
    assert(c.arreter == 1 and R.etat('d') == 'inactif')
end

function T.test_erreur_au_demarrage()
    local R = reqscript('tradfr/socle/registre')
    R.signaler = function() end
    local _, def = module('e')
    def.demarrer = function() error('démarrage raté') end
    R.enregistrer(def); R.activer('e')
    assert(R.etat('e') == 'en_erreur')
end

function T.test_appeler_fonction_absente_ne_fait_rien()
    local R = reqscript('tradfr/socle/registre')
    local _, def = module('f')
    R.enregistrer(def); R.activer('f')
    assert(R.appeler('f', 'dessiner', {}) == true)
    assert(R.etat('f') == 'actif')
end
function T.test_actifs_en_cache_meme_table_sans_changement()
    local R = reqscript('tradfr/socle/registre')
    local _, def = module('c1')
    R.enregistrer(def); R.activer('c1')
    local a = R.actifs()
    assert(R.actifs() == a, 'liste recréée à chaque appel')
    R.desactiver('c1')
    assert(#R.actifs() == 0)
end
function T.test_relancer_systemes_en_erreur()
    local R = reqscript('tradfr/socle/registre')
    R.signaler = function() end
    local n = 0
    R.enregistrer({ id = 'sys', systeme = true, demarrer = function() n = n + 1 end, tick = function() error('x') end })
    R.activer('sys'); R.appeler('sys', 'tick', 1)
    assert(R.etat('sys') == 'en_erreur')
    R.relancer('sys')
    assert(R.etat('sys') == 'actif' and n == 2)
end
function T.test_surcouches_absentes_ne_sont_pas_coupees()
    local R, cmds, vrai = reqscript('tradfr/socle/registre'), {}, require
    dfhack.run_command_silent = function(...) cmds[#cmds + 1] = table.concat({ ... }, ' ') end
    require = function(n) if n == 'plugins.overlay' then return { get_state = function() return { db = { ['vieux.b'] = {} } } end } end return vrai(n) end
    R.enregistrer({ id = 'neuf', remplace = { 'vieux.a', 'vieux.b' } })
    local ok, err = pcall(R.activer, 'neuf')
    require = vrai
    assert(ok, err); assert(table.concat(cmds, ',') == 'overlay disable vieux.b', table.concat(cmds, ','))
end
function T.test_activer_coupe_les_anciennes_surcouches_remplacees()
    local cmds = {}
    dfhack.run_command_silent = function(...) cmds[#cmds+1] = table.concat({...}, ' ') end
    local R = reqscript('tradfr/socle/registre')
    R.enregistrer({ id = 'neuf', remplace = { 'vieux.a', 'vieux.b' } })
    R.activer('neuf')
    assert(cmds[1] == 'overlay disable vieux.a' and cmds[2] == 'overlay disable vieux.b', table.concat(cmds, ' | '))
end
return T
