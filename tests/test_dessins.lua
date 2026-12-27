-- Les dessins du jeu dans nos fenêtres : trouvés dans ses listes, sinon rien (nos icônes servent).
local T = {}
local vieux_df, vieux_items, vieux_mat
local function monde(F, longueur)
    vieux_df, vieux_items, vieux_mat = df, dfhack.items, dfhack.matinfo
    local function deux(a) return { [0] = { [0] = a }, { [0] = a } } end
    local function vignette(n, grand) return { [0] = { [0] = n, 0 }, { [0] = grand or 0, 0 }, { [0] = 0, 0 } } end
    local function graph(n, enfant, grand)
        return { creature_texture_texpos = deux(vignette(n, grand)), creature_texture_sheet_icon_texpos = deux(0), profession_texpos = deux({ [7] = vignette(enfant or 0) }), profession_sheet_icon_texpos = deux({ [7] = 0 }), list_icon_texpos = 99 }
    end
    local b7 = setmetatable({}, { __index = function(_, i) return 7000 + i end, __len = function() return longueur or 458 end })
    df = { global = { gps = { texture_indices7 = b7 } }, profession = { CHILD = 7 }, item_type = { [1] = 'WEAPON', [2] = 'SEEDS', [3] = 'INCONNU' },
        creature_raw = { find = function(r) return ({ { caste = { [0] = { caste_graphics = graph(11) } }, graphics = graph(10, 20) }, { caste = { [0] = {} }, graphics = graph(30, 0, 31) } })[r] end } }
    dfhack.items = { getSubtypeDef = function(_, s) return ({ [5] = { texpos_item_wood = 51, texpos_item_default = 50 }, [6] = {} })[s] end }
    dfhack.matinfo = { decode = function(mt) return { material = { flags = { WOOD = mt == 1 } } } end }
    return reqscript('tradfr/socle/dessins')
end
local function rendre() df, dfhack.items, dfhack.matinfo = vieux_df, vieux_items, vieux_mat end
function T.test_bete_caste_petit_et_grande(F)
    local D = monde(F)
    local a, b, c, d = D.bete(1, 0, 'STANDARD'), D.bete(2, 0, nil), D.bete(9, 0), D.bete(2, 0, 'CHILD')
    rendre()
    assert(a == 11, 'le dessin de la femelle ou du mâle passe avant ' .. tostring(a))
    assert(b == 99 and d == 99, 'grande bête : icône de liste ' .. tostring(b)); assert(c == nil)
end
function T.test_objet_modele_matiere_et_secours(F)
    local D = monde(F)
    local metal, bois, vide, graine, rien = D.objet(1, 5, 0, 0), D.objet(1, 5, 1, 0), D.objet(1, 6, 0, 0), D.objet(2, -1, 0, 0), D.objet(3, -1, 0, 0)
    local arme, semence = D.place('weapon'), D.place('seeds')
    rendre()
    assert(metal == 50 and bois == 51, tostring(metal) .. ' ' .. tostring(bois))
    assert(vide == arme and graine == semence and arme ~= semence and arme > 7000 and rien == nil)
end
function T.test_jeu_different_aucun_dessin_au_hasard(F)
    local D = monde(F, 460)
    local n = D.place('seeds'); rendre()
    assert(n == nil)
end
function T.test_poser_et_degager(F)
    vieux_df = df
    local D = reqscript('tradfr/socle/dessins')
    local function t() return setmetatable({}, { __index = function() return 0 end }) end
    local g = { dimx = 20, dimy = 10, screentexpos_anchored = t(), screentexpos_anchored_x = t(), screentexpos_anchored_y = t(), screentexpos_flag = t() }
    df = { global = { gps = g } }
    assert(D.poser(2, 3, 77) and not D.poser(18, 3, 77))
    assert(g.screentexpos_anchored[23] == 77 and g.screentexpos_flag[23] == 0 and g.screentexpos_flag[24] == 4 + 4096 and g.screentexpos_flag[33] == 4 + 64)
    D.degager(4, 4, 10, 5)   -- une fenêtre recouvre le coin de l'image : elle disparaît
    df = vieux_df
    assert(g.screentexpos_anchored[23] == 0)
end
local function vec(t) local v = {}; for i, x in ipairs(t) do v[i - 1] = x end; return setmetatable(v, { __len = function() return #t end }) end
local function ecran()
    local function t() return setmetatable({}, { __index = function() return 0 end }) end
    return { dimx = 20, dimy = 10, screentexpos_anchored = t(), screentexpos_anchored_x = t(), screentexpos_anchored_y = t(), screentexpos_flag = t() }
end
function T.test_calques_empiles_au_meme_endroit(F)
    vieux_df = df
    local D, g = reqscript('tradfr/socle/dessins'), ecran()
    df = { global = { gps = g } }
    D.poser(2, 3, { 71, 72, 73, 74 })
    df = vieux_df
    assert(g.screentexpos_anchored[23] == 71 and g.screentexpos_anchored[24] == 72 and g.screentexpos_anchored_y[24] == 2 - 12 and g.screentexpos_flag[24] == 0)
    assert(g.screentexpos_anchored[33] == 74 and g.screentexpos_anchored_x[33] == -8 and g.screentexpos_anchored_y[33] == 2 and g.screentexpos_flag[34] == 4 + 64 + 4096)
end
function T.test_fenetre_voisine_ne_retire_rien(F)
    vieux_df = df
    local D, g = reqscript('tradfr/socle/dessins'), ecran()
    df = { global = { gps = g } }
    D.poser(2, 3, 77); D.degager(6, 3, 5, 5)
    df = vieux_df
    assert(g.screentexpos_anchored[23] == 77 and g.screentexpos_anchored[53] == 77)
end
function T.test_robe_courante_un_calque_par_groupe(F)
    local D = monde(F)
    local function l(n, groupe, couleur, petit, charge) return { texpos = { [0] = { [0] = n }, { [0] = 0 } }, layer_group = groupe, tl_condition = vec(couleur and { { color_index = vec{ couleur } } } or {}),
        flags = petit and { child = true } or { not_child = true }, haul_min_count = charge or -1, required_item = vec{}, required_syn_class = vec{}, required_profession = vec{}, required_caste = vec{} } end
    local vide = { [0] = { [0] = 0, 0 }, { [0] = 0, 0 }, { [0] = 0, 0 } }
    local function deux(a) return { [0] = { [0] = a }, { [0] = a } } end
    local metiers = setmetatable({}, { __index = function() return vide end })
    local G = { creature_texture_texpos = deux(vide), creature_texture_sheet_icon_texpos = deux(0), profession_texpos = deux(metiers), profession_sheet_icon_texpos = deux(metiers), list_icon_texpos = 0,
        graphics_layer_set = vec{ { role = 0, prof = -1, flags = {}, graphics_layer = vec{ l(1, 0, 5), l(2, 0, 6), l(3, 1, 5), l(4, 1, 6), l(5, 2, 5, true), l(6, -1, nil, false, 1), l(7, -1) } } } }
    df.creature_raw.find = function() return { caste = { [0] = { color_modifiers = vec{ { pattern_index = vec{ 0, 1 }, pattern_frequency = vec{ 1, 9 } } } } }, graphics = G } end
    df.global.world = { raws = { descriptors = { patterns = { [0] = { colors = { [0] = 5 } }, { colors = { [0] = 6 } } } } } }
    local a, b = D.bete(1, 0), D.bete(1, 0, 'CHILD')
    rendre()
    assert(a and #a == 3 and a[1] == 2 and a[2] == 4 and a[3] == 7, 'grande : corps, oreilles, calque sans groupe, sans les sacoches')
    assert(b and #b == 1 and b[1] == 5)
end
return T
