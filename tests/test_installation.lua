local T = {}
local CH = '/df/tradfr/installe.json'
local function prep(F)
    local I = reqscript('tradfr/socle/installation')
    I._fs, I._json = F.fs, F.json
    return I
end
function T.test_sans_marqueur_refuse(F)
    assert(prep(F).ok() == false)
end
function T.test_version_trop_ancienne_refuse(F)
    F.fichiers[CH] = F.json.encode({ version = 150 })
    assert(prep(F).ok() == false)
end
function T.test_marqueur_correct_accepte(F)
    F.fichiers[CH] = F.json.encode({ version = 200 })
    assert(prep(F).ok() == true)
end
function T.test_marqueur_abime_refuse(F)
    F.fichiers[CH] = '%%%'
    assert(prep(F).ok() == false)
end
function T.test_message_suit_la_langue(F)
    local I = prep(F)
    assert(I.message('fr'):find('Lancez l'))
    assert(I.message('en'):find('Run the PGM installer'))
end
return T
