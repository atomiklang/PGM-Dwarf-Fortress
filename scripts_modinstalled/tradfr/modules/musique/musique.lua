--@module = true
-- TradFr — Musique PGM. Trois interrupteurs : musique du jeu de base (ambiance seulement : les morceaux
-- d'événement restent), SoundSense Originals de Simon Swerwer (si le mod est chargé), et les musiques du
-- joueur déposées dans « PGM - Ajouts/Musiques ». Celles-ci sont jouées par le plugin pgm-musique (FMOD du
-- jeu) dans les silences du jeu, en forteresse, même sur une partie en cours.

local registre = reqscript('tradfr/socle/registre')
local reglages = reqscript('tradfr/socle/reglages')
local ajouts = reqscript('tradfr/socle/ajouts')

local EXT = { 'ogg', 'mp3', 'wav', 'flac' }
local FONDU = 3
local SILENCE_MIN, SILENCE_MAX = 20, 45
local CLES = { jeu = 'musique_jeu', soundsense = 'musique_soundsense', joueur = 'musique_joueur' }

-- Points d'accès au jeu, remplaçables dans les tests.
_maintenant = function() return dfhack.getTickCount() / 1000 end
_hasard = function(a, b) return math.random(a, b) end

function etat_jeu()
    local ms = df.global.musicsound
    local e = { forteresse = dfhack.isMapLoaded() and dfhack.world.isFortressMode(), song = ms.song, actif = ms.music_active }
    -- music_by_id / loaded_music ne contiennent que les morceaux de mods (champ id = numéro global du morceau) ;
    -- les morceaux vanilla n'y sont pas (relevé au banc, 14 déc.).
    if ms.song ~= -1 then
        pcall(function()
            for _, info in pairs(ms.music_by_id) do
                if info.id == ms.song then e.titre, e.auteur = info.title, info.author end
            end
        end)
    end
    -- Morceau d'événement (siège, bête, taverne…) : le jeu a noté un événement. Ruling : critère à confirmer en jeu.
    e.evenement = ms.latest_event ~= -1
    local m = df.global.init.media
    e.volume = math.max(0, math.min(1, (m.volume_master / 255) * (m.volume_music_fort / 255)))
    return e
end

function soundsense_charge()
    local ok, trouve = pcall(function()
        for _, info in pairs(df.global.musicsound.music_by_id) do
            if info.author == 'Simon Swerwer' then return true end
        end
        return false
    end)
    return ok and trouve
end

function plugin_joue()
    local sortie = dfhack.run_command_silent('pgm-musique', 'etat')
    return tostring(sortie):find('joue=1', 1, true) ~= nil
end

-- Coupe le morceau du jeu ; renvoie false si on n'a pas pu l'arrêter net (on attend alors sa fin).
function sauter_jeu()
    df.global.musicsound.song = -1
    return true
end

function actif(id) return reglages.lire(CLES[id], true) ~= false end

local function cmd(...) return dfhack.run_command_silent('pgm-musique', ...) end

local etat, echeance, paquet, dernier, nous, deja_tente = 'attente', 0, {}, nil, false, nil

function reinitialiser() etat, echeance, paquet, dernier, nous, deja_tente = 'attente', 0, {}, nil, false, nil end

local function fichiers() return ajouts.lister('Musiques', EXT) end

local function suivant()
    local presents = {}
    for _, f in ipairs(fichiers()) do presents[f.chemin] = true end
    for i = #paquet, 1, -1 do if not presents[paquet[i]] then table.remove(paquet, i) end end
    if #paquet == 0 then
        for c in pairs(presents) do paquet[#paquet + 1] = c end
        table.sort(paquet)
        for i = #paquet, 2, -1 do local j = _hasard(1, i); paquet[i], paquet[j] = paquet[j], paquet[i] end
        if #paquet > 1 and paquet[#paquet] == dernier then paquet[1], paquet[#paquet] = paquet[#paquet], paquet[1] end
    end
    dernier = table.remove(paquet)
    return dernier
end

local function couper()
    if nous then cmd('fondu', tostring(FONDU)) end
    nous, etat = false, 'attente'
end

local function categorie(j)
    if j.evenement then return nil end                 -- les musiques d'événement restent toujours
    if j.auteur == 'Simon Swerwer' then return 'soundsense' end
    if not j.auteur then return 'jeu' end              -- pas de titre lisible : morceau vanilla
end

function tick()
    local j = etat_jeu()
    if not j.forteresse then couper(); return end
    if j.actif then   -- music_active seul : un song=-1 écrit par nous ne prouve pas que le jeu s'est tu
        if nous then couper() end
        etat = 'attente'
        local cat = categorie(j)
        if cat and j.song ~= -1 and not actif(cat) and deja_tente ~= j.song then
            deja_tente = j.song
            sauter_jeu()
        end
        return
    end
    deja_tente = nil
    if etat == 'joue' then
        if plugin_joue() then return end
        nous, etat = false, 'attente'
    end
    local t = _maintenant()
    if etat == 'attente' then echeance, etat = t + _hasard(SILENCE_MIN, SILENCE_MAX), 'silence' end
    if etat == 'silence' and t >= echeance then
        etat = 'attente'
        if not actif('joueur') then return end
        local f = suivant()
        if not f then return end
        local _, res = cmd('jouer', f, tostring(math.floor(j.volume * 255 + 0.5)))   -- entier 0-255 : pas de virgule selon la langue
        if res == 0 then nous, etat = true, 'joue' end
    end
end

function categories()
    local c = { { id = 'jeu', nom = { fr = 'Musique du jeu de base', en = 'Base game music' } } }
    if soundsense_charge() then c[#c + 1] = { id = 'soundsense', nom = { fr = 'SoundSense Originals (Simon Swerwer)', en = 'SoundSense Originals (Simon Swerwer)' } } end
    local n = #fichiers()
    c[#c + 1] = { id = 'joueur', nb = n, nom = { fr = 'Mes musiques (' .. n .. ' morceaux) — PGM - Ajouts/Musiques', en = 'My music (' .. n .. ' tracks) — PGM - Ajouts/Musiques' } }
    return c
end

function basculer(id)
    local v = not actif(id)
    reglages.ecrire(CLES[id], v)
    if id == 'joueur' and not v then couper() end
    return v
end

registre.enregistrer({
    id = 'musique', volet = 'musique', intervalle = 30,
    nom = { fr = 'Musique PGM', en = 'PGM music' },
    demarrer = function()
        local _, res = cmd('etat')
        if res ~= 0 then error('plugin pgm-musique absent : relancez l\'installateur PGM') end
        local sortie, r2 = dfhack.run_command_silent('enable', 'pgm-musique')
        if r2 ~= 0 then error('FMOD introuvable : ' .. tostring(sortie)) end
        reinitialiser()
    end,
    tick = function() tick() end,
    arreter = function() dfhack.run_command_silent('disable', 'pgm-musique'); reinitialiser() end,
})
