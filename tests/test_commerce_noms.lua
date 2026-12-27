-- Noms des marchandises vendues par les voisins.
local T = {}
local MOTS = { cobalt = 'cobalt', arrow = 'flèche', ['nickel brass'] = 'laiton au nickel', breastplate = 'plastron', rat = 'rat', donkey = 'âne', ['donkey cheese'] = 'fromage d\'âne', sheep = 'mouton', scepter = 'sceptre',
    elephant = 'éléphant', ['indigo milk cap'] = 'lactaire indigo', ['bismuth bronze'] = 'bronze au bismuth', ['rope reed'] = 'roseau à corde' }
local function mot(s) return MOTS[s] or s end
local function fr(x) return reqscript('tradfr/modules/contenu/commerce-noms').nom(x, true, mot) end
local function en(x) return reqscript('tradfr/modules/contenu/commerce-noms').nom(x, false, mot) end
function T.test_francais()
    for _, c in ipairs({
        { { cle = 'ammunition', matiere = 'cobalt [msafe]', objet = 'arrow' }, 'flèche en cobalt' }, { { cle = 'armour', matiere = 'nickel brass', objet = 'breastplate' }, 'plastron en laiton au nickel' },
        { { cle = 'meat', matiere = 'rat muscle', creature = 'rat' }, 'viande de rat' }, { { cle = 'meat', matiere = 'donkey muscle', creature = 'donkey' }, "viande d'âne" },
        { { cle = 'leather', matiere = 'elephant leather', creature = 'elephant' }, "cuir d'éléphant" }, { { cle = 'cheese', matiere = 'donkey cheese [edi] [cook]', creature = 'donkey' }, "fromage d'âne" },
        { { cle = 'cloth', matiere = 'sheep wool', creature = 'sheep' }, 'tissu de laine de mouton' }, { { cle = 'cloth', matiere = 'rope reed' }, 'tissu de roseau à corde' },
        { { cle = 'crafts', matiere = 'rat bone', creature = 'rat', objet = 'scepter' }, 'sceptre en os de rat' }, { { cle = 'crops', matiere = 'indigo milk cap plant [cookable]' }, 'lactaire indigo' },
        { { cle = 'bars', matiere = 'bismuth bronze' }, 'bronze au bismuth' } }) do local r = fr(c[1]); assert(r == c[2], r) end
end
function T.test_anglais()
    assert(en({ cle = 'ammunition', matiere = 'cobalt [msafe]', objet = 'arrow' }) == 'cobalt arrow' and en({ cle = 'meat', matiere = 'rat muscle', creature = 'rat' }) == 'rat meat')
    assert(en({ cle = 'bars', matiere = 'iron' }) == 'iron bars' and en({ cle = 'crops', matiere = 'plump helmet plant' }) == 'plump helmet')
end
function T.test_mot_inconnu_reste_lisible() assert(fr({ cle = 'crafts', matiere = 'zorg goo', creature = 'zorg', objet = 'ring' }) == 'ring en zorg goo') end
return T
