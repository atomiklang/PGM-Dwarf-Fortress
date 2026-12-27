-- Module « musique » : musiques du joueur dans les silences du jeu, interrupteurs Jeu de base / SoundSense / joueur.
local T = {}
local function prepare(o)
    o = o or {}
    local M = reqscript('tradfr/modules/musique/musique')
    local R = reqscript('tradfr/socle/reglages')
    local regl = {}
    R.lire = function(k, d) if regl[k] == nil then return d end return regl[k] end
    R.ecrire = function(k, v) regl[k] = v; return false end
    local A = reqscript('tradfr/socle/ajouts')
    local fichiers = o.fichiers or { 'a', 'b', 'c' }
    A.lister = function()
        local l = {}
        for _, n in ipairs(fichiers) do l[#l + 1] = { nom = n, ext = 'ogg', chemin = '/m/' .. n .. '.ogg' } end
        return l
    end
    local jeu = { forteresse = true, song = -1, actif = false, volume = 1, titre = nil, auteur = nil }
    if o.jeu then for k, v in pairs(o.jeu) do jeu[k] = v end end
    local t = 0
    local nous = false
    local cmds, sauts = {}, 0
    M._maintenant = function() return t end
    M._hasard = function(a, b) return a end   -- toujours le plus court délai (20 s), mélange déterministe
    M.etat_jeu = function() return jeu end
    M.soundsense_charge = function() return o.soundsense or false end
    M.plugin_joue = function() return nous end
    M.sauter_jeu = function() sauts = sauts + 1; jeu.song = -1; jeu.actif = false; return true end
    dfhack.run_command_silent = function(...)
        local a = table.concat({ ... }, ' ')
        cmds[#cmds + 1] = a
        if a:match('^pgm%-musique jouer ') then nous = true end
        if a:match('^pgm%-musique fondu') then nous = false end
        return 'pgm-musique: ok', 0
    end
    M.reinitialiser()
    local ctl = {
        M = M, jeu = jeu, cmds = cmds, regl = regl,
        avancer = function(s) for _ = 1, s do t = t + 1; M.tick() end end,
        fini = function() nous = false end,
        sauts = function() return sauts end,
        fichiers = fichiers,
    }
    return ctl
end
local function lectures(c)
    local l = {}
    for _, x in ipairs(c.cmds) do local f = x:match('^pgm%-musique jouer (%S+)') if f then l[#l + 1] = f end end
    return l
end

function T.test_musique_categories_sans_soundsense()
    local c = prepare()
    local cats = c.M.categories()
    assert(#cats == 2 and cats[1].id == 'jeu' and cats[2].id == 'joueur' and cats[2].nb == 3)
end
function T.test_musique_categories_avec_soundsense()
    local c = prepare({ soundsense = true })
    local cats = c.M.categories()
    assert(#cats == 3 and cats[2].id == 'soundsense')
end
function T.test_musique_silence_puis_joue()
    local c = prepare()
    c.avancer(19); assert(#lectures(c) == 0, 'trop tôt')
    c.avancer(2); assert(#lectures(c) == 1, #lectures(c))
    assert(c.cmds[#c.cmds]:match(' 255$'), c.cmds[#c.cmds])   -- volume du jeu, entier 0-255
end
function T.test_musique_fondu_quand_le_jeu_reprend()
    local c = prepare()
    c.avancer(21)
    c.jeu.song, c.jeu.actif = 4, true
    c.avancer(1)
    assert(c.cmds[#c.cmds] == 'pgm-musique fondu 3', c.cmds[#c.cmds])
end
function T.test_musique_paquet_sans_repetition()
    local c = prepare()
    for _ = 1, 3 do c.avancer(21); c.fini() end
    local l, vu = lectures(c), {}
    assert(#l == 3, #l)
    for _, f in ipairs(l) do assert(not vu[f], 'répété ' .. f); vu[f] = true end
end
function T.test_musique_un_seul_fichier_rejoue_apres_silence()
    local c = prepare({ fichiers = { 'seul' } })
    c.avancer(21); c.fini(); c.avancer(5)
    assert(#lectures(c) == 1, 'pas de boucle immédiate')
    c.avancer(20)
    assert(#lectures(c) == 2)
end
function T.test_musique_dossier_vide_ne_joue_rien()
    local c = prepare({ fichiers = {} })
    c.avancer(60)
    assert(#lectures(c) == 0)
end
function T.test_musique_fichier_disparu_saute()
    local c = prepare({ fichiers = { 'a', 'b' } })
    c.avancer(21); c.fini()
    local premier = lectures(c)[1]
    for i = #c.fichiers, 1, -1 do if '/m/' .. c.fichiers[i] .. '.ogg' ~= premier then table.remove(c.fichiers, i) end end
    c.avancer(21)
    local l = lectures(c)
    assert(l[2] == premier, 'le fichier disparu ne doit pas être joué : ' .. tostring(l[2]))
end
function T.test_musique_joueur_coupe_pendant_lecture_fondu()
    local c = prepare()
    c.avancer(21)
    c.M.basculer('joueur')
    assert(c.cmds[#c.cmds] == 'pgm-musique fondu 3', c.cmds[#c.cmds])
    assert(c.regl.musique_joueur == false)
end
function T.test_musique_volume_jeu_zero_joue_muet()
    local c = prepare({ jeu = { volume = 0 } })
    c.avancer(21)
    assert(c.cmds[#c.cmds]:match(' 0$'), c.cmds[#c.cmds])
end
function T.test_musique_jeu_coupe_saute_ambiance_pas_evenement()
    local c = prepare()
    c.M.basculer('jeu')
    c.jeu.song, c.jeu.actif, c.jeu.titre = 3, true, nil
    c.avancer(1)
    assert(c.sauts() == 1, 'ambiance vanilla sautée')
    c.jeu.song, c.jeu.actif, c.jeu.titre, c.jeu.evenement = 7, true, nil, true
    c.avancer(1)
    assert(c.sauts() == 1, 'événement gardé')
end
function T.test_musique_soundsense_coupe_saute_ses_morceaux()
    local c = prepare({ soundsense = true })
    c.M.basculer('soundsense')
    c.jeu.song, c.jeu.actif, c.jeu.titre, c.jeu.auteur = 9, true, 'Galena', 'Simon Swerwer'
    c.avancer(1)
    assert(c.sauts() == 1)
end
function T.test_musique_saut_impossible_attend_la_fin()
    local c = prepare()
    c.M.basculer('jeu')
    c.M.sauter_jeu = function() return false end   -- seulement muet : le jeu « joue » encore
    c.jeu.song, c.jeu.actif, c.jeu.titre = 3, true, 'Hill Dwarf'
    c.avancer(60)
    assert(#lectures(c) == 0, 'on attend la fin du morceau muet')
    c.jeu.song, c.jeu.actif = -1, false
    c.avancer(21)
    assert(#lectures(c) == 1)
end
function T.test_musique_hors_forteresse_ne_joue_rien()
    local c = prepare({ jeu = { forteresse = false } })
    c.avancer(60)
    assert(#lectures(c) == 0)
end
function T.test_musique_options_lignes()
    local c = prepare({ soundsense = true })
    local l = reqscript('tradfr/socle/catalogue').SOUS.musique()
    assert(#l == 3)
    assert(l[1].coche == true and l[3].texte.fr:find('3'), l[3].texte.fr)
    l[1].agir()
    assert(reqscript('tradfr/socle/catalogue').SOUS.musique()[1].coche == false)
end
function T.test_musique_saut_sans_effet_ne_joue_pas_par_dessus()
    local c = prepare()
    c.M.basculer('jeu')
    c.M.sauter_jeu = function() c.jeu.song = -1; return true end   -- song remis à -1 mais le jeu joue encore
    c.jeu.song, c.jeu.actif = 3, true
    c.avancer(60)
    assert(#lectures(c) == 0, 'jamais par-dessus la musique du jeu')
end
function T.test_musique_arreter_sans_fondu_inutile()
    local c = prepare()
    c.avancer(21)
    local R = reqscript('tradfr/socle/registre')
    local def; for _, d in ipairs(R.tous()) do if d.id == 'musique' then def = d end end
    def.arreter()
    for _, x in ipairs(c.cmds) do assert(x ~= 'pgm-musique fondu 1', 'fondu coupé net par disable') end
end
return T
