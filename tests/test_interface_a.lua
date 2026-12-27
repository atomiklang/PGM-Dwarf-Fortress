local T = {}
local function charger(n) return reqscript('tradfr/modules/interface/' .. n) end

function T.test_mois_granite_est_mars_et_boucle()
    local M = charger('mois')
    assert(M.mois(0) == 0 and M.mois(33600 * 2) == 2 and M.mois(33600 * 12) == 0)
end
function T.test_police_ajoute_puis_retire_sans_toucher_le_reste()
    local P = charger('police')
    local base = '[SOUND:YES]\n[FONT:curses_640x300.png]\n'
    local avec = P.avec_police(base, true)
    assert(avec:find('%[FONT:pgm_recursive%.png%]') and avec:find('%[BASIC_FONT:pgm_recursive%.png%]'))
    assert(P.avec_police(avec, true) == avec, 'doublé')
    assert(P.avec_police(avec, false) == base, P.avec_police(avec, false))
end
function T.test_naissances_leve_puis_remet_les_plafonds()
    local p = { total_civ_population = 15000, site_cap = 1500 }
    df = df or {}
    df.global = { world = { worldgen = { worldgen_parms = p } } }
    dfhack.isWorldLoaded = function() return true end
    local R = reqscript('tradfr/socle/registre')
    charger('naissances')
    R.activer('naissances')
    assert(p.total_civ_population == -1 and p.site_cap == -1)
    R.desactiver('naissances')
    assert(p.total_civ_population == 15000 and p.site_cap == 1500)
end
function T.test_etiquettes_restaure_les_noms()
    local E = charger('etiquettes')
    local m = { state_name = { [0] = 'granite [flux]' } }
    E.origine[m] = { [0] = 'granite' }
    m.state_name[0] = 'granite [flux]'
    dfhack.isWorldLoaded = function() return true end
    E.restaurer()
    assert(m.state_name[0] == 'granite')
end
function T.test_outils_lampes_pour_le_peuple_joue()
    local O = reqscript('tradfr/modules/interface/outils')
    local batiments, w = {}, {}
    local function ajout(t) t.insert = nil; return setmetatable(t, { __index = { insert = function(self, _, x) self[#self+1] = x end } }) end
    for i, code in ipairs({ 'SOAP_MAKER', 'DFL_STAND_TORCH', 'DFL_CHANDELIER' }) do batiments[i] = { code = code, id = 10 + i } end
    w.permitted_building_str = ajout({ { value = 'SOAP_MAKER' }, { value = 'DFL_CHANDELIER' } })
    w.permitted_building_id = ajout({ 11, 13 })
    local avant = df
    df = { historical_entity = { find = function() return { entity_raw = { code = 'SM_CV_MOON_ELF', workshops = w } } end },
           global = { plotinfo = { civ_id = 1 }, world = { raws = { buildings = { all = batiments } } } } }
    local ok, err = pcall(function()
        assert(O.assurer_lampes() == 1, 'une lampe manquait')
        assert(w.permitted_building_id[3] == 12 and w.permitted_building_str[3].value == 'DFL_STAND_TORCH', 'torche absente')
        assert(O.assurer_lampes() == 0, 'ajoutée deux fois')
    end)
    df = avant
    assert(ok, err)
end
return T
