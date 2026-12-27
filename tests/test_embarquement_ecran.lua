-- L'écran « Préparer le voyage » entier, sur un faux écran du jeu.
local T = {}
local function vec(t)
    local n, d = #t, {}; for i, x in ipairs(t) do d[i - 1] = x end
    local u = newproxy(true); local m = getmetatable(u)
    local M = { insert = function(_, _, x) d[n] = x; n = n + 1 end, erase = function(_, i) for k = i, n - 2 do d[k] = d[k + 1] end; d[n - 1] = nil; n = n - 1 end,
        assign = function(_, l) d, n = {}, #l; for i, x in ipairs(l) do d[i - 1] = x end end }
    m.__len = function() return n end
    m.__index = function(_, k) if type(k) == 'number' then return d[k] end return M[k] end
    m.__newindex = function(_, k, x) d[k] = x end
    return u
end
local function enum(l) local e = { attrs = setmetatable({}, { __index = function() return { caption_noun = '?' } end }) }; for i, n in ipairs(l) do e[i - 1] = n; e[n] = i - 1 end; return e end
local ipairs_lua = ipairs
local function monter()
    -- ipairs du jeu : part de 0 sur ses vecteurs
    ipairs = function(t) if type(t) ~= 'userdata' then return ipairs_lua(t) end return function(_, i) i = i + 1; if i < #t then return i, t[i] end end, nil, -1 end
    local I = { DRINK = { 'chope', 2 }, WEAPON = { 'pioche', 20 }, SEEDS = { 'graines', 1 } }
    local function classe(typ)
        return { new = function()
            local it = { n = 1, getType = function() return df.item_type[typ] end, getSubtype = function(s) return type(s.subtype) == 'table' and s.subtype.i or -1 end,
                getMaterial = function(s) return s.mat_type end, getMaterialIndex = function(s) return s.mat_index end, getStackSize = function(s) return s.n end, setStackSize = function(s, k) s.n = k end, delete = function() end }
            it.nom, it.valeur = I[typ][1], I[typ][2]
            return it
        end }
    end
    local PIC, HACHE = { i = 0, id = 'ITEM_WEAPON_PICK', name = 'pick', skill_melee = 0 }, { i = 1, id = 'ITEM_WEAPON_AXE_BATTLE', name = 'battle axe', skill_melee = 1 }
    local chien = function(sexe) return { caste_name = vec{ 'dog' }, child_name = vec{ '' }, sex = sexe, flags = { TRAINABLE_WAR = true }, shearable_tissue_layer = vec{}, misc = { petvalue = 30 } } end
    df = { item_type = enum{ 'DRINK', 'WEAPON', 'SEEDS' }, entity_sell_category = enum{ 'Drinks', 'Weapons', 'DiggingImplements', 'Seeds' }, job_skill = enum{ 'MINING', 'AXE', 'WOODCUTTING', 'ENGRAVE_STONE', 'CARPENTRY', 'APPRAISAL' },
        profession = enum{ 'STANDARD', 'TRAINED_WAR', 'CHILD' }, creature_raw = { find = function() return { creature_id = 'DOG', caste = vec{ chien(0), chien(1) }, general_child_name = vec{ 'puppy' } } end },
        item_drinkst = classe 'DRINK', item_weaponst = classe 'WEAPON', item_seedsst = classe 'SEEDS', global = { gps = { dimx = 192, dimy = 67, mouse_x = 0, mouse_y = 0, precise_mouse_x = 0, precise_mouse_y = 0, tile_pixel_x = 10, tile_pixel_y = 16 }, enabler = { mouse_lbut = 0 } } }
    local function info(t, sub, mi) return { item_type = df.item_type[t], item_subtype = sub, mattype = 1, matindex = mi } end
    local function nain() local s = {}; for i = 1, 6 do s[i] = 0 end; return { skilllevel = vec(s), skill_picks_left = 10 } end
    local v = { mode = 0, points_remaining = 200, embark_confirmation = false, saving_profile = 0, viewing_objections = 0, preparing_map_timer = 0, current_category = 0, scroll_position_category_item = 0, item_filter = '',
        etl = { list = vec{ vec{ info('DRINK', -1, 1) }, vec{ info('WEAPON', 1, 5) }, vec{ info('WEAPON', 0, 5) }, vec{ info('SEEDS', -1, 2), info('SEEDS', -1, 3) } }, race = vec{ 9, 9, 9, 9 }, caste = vec{ 0, 1, 0, 0 }, profession = vec{ 0, 0, 1, 2 } },
        s_item = vec{ vec{}, vec{}, vec{}, vec{} }, availpetrace_num = vec{ 0, 0, 0, 0 }, chosen_pet_index = vec{}, chosen_pet_num = vec{}, dwarf_info = vec{ nain(), nain() }, s_unit = vec{ { name = 'Logem Keskal' }, { name = 'Urist Doren' } },
        embark_skills = vec{ vec{ 0, 2, 3 }, vec{ 4 }, vec{ 1 }, vec{ 5 } }, render = function() end }
    df.viewscreen_setupdwarfgamest = { is_instance = function(_, x) return x == v end }
    local souris = { 0, 0 }
    dfhack.gui = { getDFViewscreen = function() return v end, matchFocusString = function() return true end }
    dfhack.units, dfhack.translation = {}, { translateName = function(n) return n end }
    dfhack.items = { getSubtypeDef = function(t, s) return t == 1 and (s == 0 and PIC or HACHE) or nil end, getValue = function(it) return it.valeur * it.n end, getDescription = function(it) return it.nom .. (it.n > 1 and ' [' .. it.n .. ']' or '') end }
    dfhack.matinfo = { decode = function(_, i) return { toString = function() return 'mat' .. i end, getToken = function() return 'M' .. i end, material = { flags = { EDIBLE_RAW = true } }, plant = (i == 2 or i == 3) and { id = i == 2 and 'MUSHROOM_HELMET_PLUMP' or 'BARLEY', flags = { BIOME_SUBTERRANEAN_WATER = i == 2 } } or nil } end }
    dfhack.screen = { getWindowSize = function() return 192, 67 end, getMousePos = function() return souris[1], souris[2] end, readTile = function() end, paintTile = function() end, fillRect = function() end }
    dfhack.textures.getTexposByHandle = function() return 0 end
    dfhack.isWorldLoaded = function() return false end
    dfhack.internal, dfhack.getTickCount = { getModifiers = function() return {} end }, function() return 0 end
    dfhack.filesystem = { mkdir_recursive = function() end, listdir = function() return {} end, isfile = function() return false end, exists = function() return false end }
    dfhack.pen = { parse = function(t) return t end }
    local clics = {}
    local modules = { ['plugins.overlay'] = { OverlayWidget = {} }, ['gui.widgets'] = { Panel = {}, Widget = {} }, json = { encode_file = function(o, p) T.fichier = o end, decode_file = function() return T.fichier end },
        gui = { ZScreen = {}, simulateInput = function() clics[#clics + 1] = { df.global.gps.mouse_x, df.global.gps.mouse_y, #v.etl.list[v.current_category] }
            local e = v.etl.list[v.current_category][0]; local it = df.item_drinkst:new(); it.mat_type, it.mat_index = e.mattype, e.matindex; v.s_item[0]:insert('#', it); v.points_remaining = v.points_remaining - 2 end } }
    local vrai = require
    require = function(n) return modules[n] or vrai(n) end
    DEFAULT_NIL = nil
    defclass = function(_, parent) local c = { ATTRS = setmetatable({}, { __call = function(t, a) for k, x in pairs(a) do t[k] = x end end }), super = parent or {} }; c.__index = c
        return setmetatable(c, { __index = parent, __call = function(k, a) local o = setmetatable({}, k); for x, y in pairs(k.ATTRS) do o[x] = y end; for x, y in pairs(a or {}) do o[x] = y end; if k.init then k.init(o) end; return o end }) end
    local M = reqscript('tradfr/modules/interface/preparation')
    local e = M.EcranVoyage{}
    return e, v, clics, souris, function() ipairs, require, df, defclass = ipairs_lua, vrai, nil, nil end
end
local function avec(f) return function() local e, v, c, s, fin = monter(); local ok, err = pcall(f, e, v, c, s); fin(); assert(ok, err) end end
T.test_les_trois_pages_se_dessinent = avec(function(e, v)
    for i = 1, 3 do e:render(); assert(e.peinte and #e.peinte.zones > 10, 'page ' .. i); assert(e.page == i and v.mode == i - 1); e:onInput{ CUSTOM_TAB = true } end
    assert(e.page == 1)
end)
T.test_nains_talents_roles_equipe = avec(function(e, v)
    e:render()
    assert(e.nains[1].court == 'Logem' and e.nains[1].role_vide and e.vifs[1])
    e:talent(e.talents[1], 1); e:render()
    assert(v.dwarf_info[0].skilllevel[0] == 1 and e.talents[1].niveau == 1 and e.nains[1].reste == 9 and not e.nains[1].role_vide)
    e:equipe(); e:render()
    assert(v.dwarf_info[0].skill_picks_left == 9 and v.dwarf_info[1].skill_picks_left < 10 and not e.vifs[1], 'seul le nain sans métier en reçoit un')
end)
T.test_boisson_prise_par_le_jeu_puis_quantite = avec(function(e, v, clics)
    e:render(); e:onglet(2); e:render()
    local biere; for _, x in ipairs(e.tous) do if x.cat == 'Drinks' then biere = x end end
    v.mode = 1
    e:regler(biere, 60); e:render()
    assert(#clics == 1 and clics[1][1] == 179 and clics[1][2] == 12, 'un seul clic du jeu')
    assert(v.s_item[0][0].n == 60 and v.points_remaining == 80 and biere.qte == 60, v.points_remaining)
    assert(#v.etl.list[0] == 1 and v.mode == 1 and df.global.gps.mouse_x == 0)
    e:changer(e.chariot[2], -1); assert(biere.qte == 59 and v.points_remaining == 82)
end)
T.test_conseils_completer_vider_remettre = avec(function(e, v)
    e:render(); e:onglet(2); e:render()
    local avant = v.points_remaining
    e:completer(); e:render()
    local q = {}; for _, x in ipairs(e.tous) do q[x.cat .. x.sorte .. (x.plante or '')] = x.qte end
    assert(q['DiggingImplementsITEM_WEAPON_PICK'] == 2 and q['WeaponsITEM_WEAPON_AXE_BATTLE'] == 1 and q['Drinks'] == 60 and q['SeedsMUSHROOM_HELMET_PLUMP'] == 15, 'conseils')
    assert(q['SeedsBARLEY'] == 0, 'pas de graine de surface pour des champs de caverne')
    assert(v.points_remaining == avant - 40 - 20 - 120 - 15)
    e:vider(); e:render(); assert(v.points_remaining == avant and #e.chariot == 0 and e.corbeille)
    e:vider(); e:render(); assert(v.points_remaining == avant - 195 and not e.corbeille)
end)
T.test_betes_couple_et_trop_cher = avec(function(e, v)
    e:render(); e:onglet(3); e:render()
    assert(#e.objets == 4 and e.conseils[1] and not e.conseils[1].ok)
    e:conseil(1); e:render()
    assert(v.points_remaining == 200 - 32 and #v.chosen_pet_index == 2 and e.conseils[1].ok, 'un mâle et une femelle')
    e:regler(e.betail[1], 100); assert(v.points_remaining >= 0 and e.message)
end)
T.test_recherche_et_familles = avec(function(e)
    e:render(); e:onglet(2); e:render(); assert(e.famille_choisie == 2); e:choisir_famille(1); e:render()
    local tout = #e.objets
    e:onInput{ CUSTOM_CTRL_F = true }; for c in ('PIO'):gmatch('.') do e:onInput{ _STRING = c:byte() } end; e:render()
    e.etat.recherche = 'pio'; e:render(); assert(#e.objets == 2 and #e.objets < tout, #e.objets)
    e:onInput{ LEAVESCREEN = true }; assert(not e.etat.saisie)
    e.etat.recherche = ''; e:choisir_famille(5); e:render(); assert(#e.objets == 2)
    e:trier(); e:render(); assert(e.par_prix)
end)
T.test_enregistrer_puis_reprendre = avec(function(e, v)
    local O = reqscript('tradfr/modules/interface/embarquement-objets')
    e:render(); e:role(1); e:onglet(2); e:render(); e:completer(); e:onglet(3); e:render(); e:conseil(1)
    local points = v.points_remaining
    O.sauver_preset(v, 'essai')
    O.vider(v, e.tous, e.betail); assert(v.points_remaining == 200)
    v.dwarf_info[0].skilllevel[0], v.dwarf_info[0].skill_picks_left = 0, 10 - v.dwarf_info[0].skilllevel[3]
    local mis, manques = O.charger_preset(v, 'essai', e.tous, e.betail)
    assert(manques == 0 and v.points_remaining == points, manques .. ' ' .. v.points_remaining)
    assert(v.dwarf_info[0].skilllevel[0] == 5)
end)
T.test_s_efface_devant_le_jeu_et_croix = avec(function(e, v, _, souris)
    e:render(); v.embark_confirmation = true; e:render()
    assert(not e.peinte and e:onInput{ _MOUSE_L = true } == false)
    v.embark_confirmation = false; e:render(); e:fermer(); e:render()
    assert(#e.peinte.zones == 1)
    souris[1], souris[2] = 192 - 15, 1
    assert(e:onInput{ _MOUSE_L = true }); e:render(); assert(not e.natif and #e.peinte.zones > 10)
    assert(e:onInput{ LEAVESCREEN = true } == false and e:onInput{ LEAVESCREEN = true, _MOUSE_R = true })
end)
T.test_sans_points_on_repart_du_depart_conseille = avec(function(e, v)
    e:render(); e:onglet(2); e:render()
    local graines
    for _, x in ipairs(e.tous) do if x.cat == 'Seeds' then graines = x end end
    e:regler(graines, 200); e:render(); assert(v.points_remaining == 0 and graines.qte == 200)
    e:completer(); e:render(); assert(e.refaire, 'propose de repartir')
    e:repartir(); e:render()
    assert(e.message == nil and e.conseils[1].ok and e.conseils[2].ok, 'départ conseillé pris') assert(v.points_remaining >= 0 and e.corbeille and not e.refaire)
    e:vider(); e:render()
    assert(graines.qte == 200 and v.points_remaining == 0 and #e.chariot == 2, 'ancien chariot rendu ' .. #e.chariot)
end)
T.test_partir_demande_avant = avec(function(e, v)
    local O, clics = reqscript('tradfr/modules/interface/embarquement-objets'), {}
    O.clic_bouton = function(_, n) clics[#clics + 1] = n; v.embark_confirmation = n == 'partir' end
    e:render(); e:partir(); e:render(); assert(e.demande and #clics == 0)
    e:onInput{ LEAVESCREEN = true }; assert(not e.demande)
    e:partir(); e:render(); e:partir_vraiment(); assert(table.concat(clics, ' ') == 'partir pret')
end)
T.test_morceaux_de_betes_en_francais = avec(function()
    local O = reqscript('tradfr/modules/interface/embarquement-objets')
    assert(O.pluriel('fleur de lin') == 'fleurs de lin' and O.pluriel('radis') == 'radis' and O.pluriel('noyau dur') == 'noyaux dur' and O.pluriel('melon') == 'melons')
    local d = { aardvark = 'oryct\x82rope', cow = 'vache', yak = 'yak' }
    assert(O.morceau('aardvark leather', 'aardvark', d) == "cuir d'oryct\x82rope")
    assert(O.morceau('prepared cow brain', 'cow', d) == 'cervelle de vache')
    assert(O.morceau('chopped aardvark liver', 'aardvark', d) == "foie d'oryct\x82rope" and O.morceau('cow paste', 'cow', d) == dfhack.utf2df('pâte') .. ' de vache')
    assert(O.morceau('cow zzz', 'cow', d) == nil and O.morceau('cow meat', 'cow', {}) == nil)
end)
T.test_boutons_du_jeu_trouves_a_leur_texte = avec(function()
    local O = reqscript('tradfr/modules/interface/embarquement-objets')
    local l = { [62] = ('%-20s%-20s%-30s%-20s'):format('Forteresse', 'Groupe', 'Symbole de groupe', 'Partir !') }
    assert(O.chercher(l, O.BOUTONS.fort) == 5 and O.chercher(l, O.BOUTONS.groupe) == 23 and O.chercher(l, O.BOUTONS.symbole) == 43 and O.chercher(l, O.BOUTONS.partir) == 73)
    assert(O.chercher({ [1] = 'rien' }, 1) == nil)
end)
return T
