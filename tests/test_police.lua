-- Police au choix : police du jeu, Recursive PGM, ou police du joueur (PNG, TTF/OTF converti).
local T = {}
local function prepare(fichiers_joueur, reponses)
    local P = reqscript('tradfr/modules/interface/police')
    local disque = { ['/prefs/init.txt'] = '[SOUND:YES]\n', ['/mod/police/pgm_recursive.png'] = 'RECURSIVE' }
    P.fichier_lire = function(p) return disque[p] end
    P.fichier_ecrire = function(p, s) disque[p] = s; return true end
    P.init_prefs = function() return '/prefs/init.txt' end
    P.source = function() return '/mod/police/pgm_recursive.png' end
    dfhack.getDFPath = function() return '/df' end
    local A = reqscript('tradfr/socle/ajouts')
    A.lister = function() return fichiers_joueur or {} end
    local cmds = {}
    dfhack.run_command_silent = function(...)
        local a = { ... }
        cmds[#cmds + 1] = table.concat(a, ' ')
        local r = reponses and reponses[a[2]]
        if a[2] == 'convertir' and (not r or r == 0) then disque[a[4]] = 'PNG-CONVERTI' end
        return (r and r ~= 0) and 'pgm-polices: refus pas une police' or 'pgm-polices: ok', r or 0
    end
    return P, disque, cmds
end
local function compte(s, motif) local n = 0; for _ in s:gmatch(motif) do n = n + 1 end; return n end

function T.test_police_choix_sans_dossier()
    local P = prepare()
    local c = P.choix()
    assert(#c == 2 and c[1].id == 'jeu' and c[2].id == 'recursive', #c)
end
function T.test_police_choix_liste_les_polices_du_joueur()
    local P = prepare({ { nom = 'Élégante', ext = 'ttf', chemin = '/aj/Élégante.ttf' } })
    local c = P.choix()
    assert(#c == 3 and c[3].id == 'perso:Élégante' and c[3].nom == 'Élégante')
end
function T.test_police_recursive_puis_jeu_init_propre()
    local P, disque = prepare()
    assert(P.appliquer('recursive'))
    assert(disque['/df/data/art/pgm_recursive.png'] == 'RECURSIVE')
    assert(compte(disque['/prefs/init.txt'], 'pgm_recursive') == 3)
    assert(P.appliquer('jeu'))
    assert(disque['/prefs/init.txt'] == '[SOUND:YES]\n', disque['/prefs/init.txt'])
end
function T.test_police_ttf_converti_et_applique()
    local P, disque, cmds = prepare({ { nom = 'Ma police', ext = 'ttf', chemin = '/aj/Ma police.ttf' } })
    local ok, msg = P.appliquer('perso:Ma police')
    assert(ok, msg)
    assert(cmds[#cmds] == 'pgm-polices convertir /aj/Ma police.ttf /df/data/art/pgm_police.png', cmds[#cmds])
    local s = disque['/prefs/init.txt']
    assert(compte(s, 'pgm_police%.png') == 3 and not s:find('pgm_recursive'), s)
end
function T.test_police_png_refuse_garde_ancienne()
    local P, disque = prepare({ { nom = 'Cassée', ext = 'png', chemin = '/aj/Cassée.png' } }, { verifier = 1 })
    assert(P.appliquer('recursive'))
    local avant = disque['/prefs/init.txt']
    local ok, msg = P.appliquer('perso:Cassée')
    assert(not ok and msg and msg ~= '', 'refus attendu')
    assert(disque['/prefs/init.txt'] == avant, 'la police en place doit rester')
end
function T.test_police_deux_fois_pas_de_doublon()
    local P, disque = prepare({ { nom = 'Ma police', ext = 'otf', chemin = '/aj/Ma police.otf' } })
    assert(P.appliquer('perso:Ma police')); assert(P.appliquer('perso:Ma police'))
    assert(compte(disque['/prefs/init.txt'], 'FONT:') == 3, disque['/prefs/init.txt'])
end
function T.test_police_inconnue_refusee()
    local P = prepare()
    assert(not P.appliquer('perso:Absente'))
end
local function png(l, h)
    local function u32(n) return string.char(math.floor(n / 16777216) % 256, math.floor(n / 65536) % 256, math.floor(n / 256) % 256, n % 256) end
    return '\137PNG\r\n\26\n' .. u32(13) .. 'IHDR' .. u32(l) .. u32(h) .. '\8\6\0\0\0'
end
function T.test_police_png_valide_sans_plugin()
    local P, disque = prepare({ { nom = 'Grille', ext = 'png', chemin = '/aj/Grille.png' } }, { verifier = 2, convertir = 2 })
    disque['/aj/Grille.png'] = png(128, 192)
    local ok, msg = P.appliquer('perso:Grille')
    assert(ok, msg and msg.fr)
    assert(disque['/df/data/art/pgm_police.png'] == png(128, 192))
end
function T.test_police_png_mauvaise_grille_refusee()
    local P, disque = prepare({ { nom = 'Bancale', ext = 'png', chemin = '/aj/Bancale.png' } })
    disque['/aj/Bancale.png'] = png(130, 192)
    assert(not P.appliquer('perso:Bancale'))
end
function T.test_police_ttf_sans_plugin_message_clair()
    local P = prepare({ { nom = 'Ma police', ext = 'ttf', chemin = '/aj/Ma police.ttf' } }, { convertir = 2 })
    P.plugin_present = function() return false end
    local ok, msg = P.appliquer('perso:Ma police')
    assert(not ok and msg.fr:find('pgm%-polices'), msg and msg.fr)
end
function T.test_police_jeton_en_premiere_ligne_retire()
    local P = prepare()
    local s = P.avec_police('[FONT:pgm_police.png]\n[SOUND:YES]\n', nil)
    assert(s == '[SOUND:YES]\n', s)
end
return T
