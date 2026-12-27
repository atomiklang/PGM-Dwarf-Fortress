--@module = true
-- TradFr — Instincts des animaux sauvages : les proies fuient les chasseurs qui approchent, les chasseurs gardent leur sang-froid,
-- les très gros herbivores blessés chargent au lieu de fuir. Marche dans tous les mondes : aucune créature n'est modifiée.
-- Jamais vos bêtes, ni les animaux en cage, enchaînés, dressés ou menés par un ennemi.

local registre = reqscript('tradfr/socle/registre')
local L = reqscript('tradfr/modules/contenu/instincts-logique')

local vues   -- bêtes déjà rencontrées : { [id] = { froid, blessures } }, le temps de la partie
function oublier() vues = {} end
oublier()

function avancer()
    if not acces.pret() then return end
    local betes, chasseurs = acces.betes(), {}
    for _, b in ipairs(betes) do
        local v = vues[b.id]
        if not v then v = { blessures = b.blessures }; vues[b.id] = v end
        if b.predateur then
            chasseurs[#chasseurs + 1] = b
            if not v.froid then v.froid = true; acces.sang_froid(b.id) end
        elseif b.blessures > v.blessures and L.geant(b) then acces.rage(b.id) end
        v.blessures = b.blessures
    end
    for _, b in ipairs(#chasseurs > 0 and betes or {}) do
        local pire, d
        for _, c in ipairs(not b.predateur and chasseurs or {}) do
            local e = c.z == b.z and math.max(math.abs(c.x - b.x), math.abs(c.y - b.y)) or 99
            if e <= L.VUE and (not d or e < d) and L.fait_peur(c, b) then pire, d = c, e end
        end
        local ou = pire and L.fuite(b, pire, function(x, y) return acces.libre(b.id, x, y, b.z) end)
        if ou then acces.fuir(b.id, { x = ou.x, y = ou.y, z = b.z }, pire.id) end
    end
end

-- Accès au jeu (remplacé dans les tests) --------------------------------------------------------------------------
acces = {}
function acces.pret() return dfhack.isMapLoaded() and dfhack.world.isFortressMode() and not df.global.pause_state end
local function drapeau(f, nom) return f[nom] == true end
function acces.betes()
    local r, U = {}, dfhack.units
    for _, u in ipairs(df.global.world.units.active) do
        local f = u.flags1
        if U.isActive(u) and not U.isDead(u) and U.isWildlife(u) and not (f.caged or f.chained or f.inactive or f.tame) and u.mount_type == df.rider_positions_type.STANDARD and u.counters.unconscious == 0 then
            local race = df.creature_raw.find(u.race)
            local c = race and race.caste[u.caste]
            if c and not drapeau(c.flags, 'CAN_LEARN') and not drapeau(c.flags, 'MEGABEAST') and not drapeau(c.flags, 'SEMIMEGABEAST') and not drapeau(c.flags, 'OPPOSED_TO_LIFE') and not U.isHidden(u) then
                r[#r + 1] = { id = u.id, x = u.pos.x, y = u.pos.y, z = u.pos.z, taille = c.misc.adult_size, predateur = drapeau(c.flags, 'LARGE_PREDATOR'),
                    herbivore = drapeau(c.flags, 'GRAZER') or drapeau(c.flags, 'BENIGN'), blessures = #u.body.wounds }
            end
        end
    end
    return r
end
function acces.libre(id, x, y, z)
    local u = df.unit.find(id)
    return dfhack.maps.isValidTilePos(x, y, z) and dfhack.maps.canWalkBetween(u.pos, xyz2pos(x, y, z))
end
function acces.fuir(id, ou, chasseur)
    local u, c = df.unit.find(id), df.unit.find(chasseur)
    if not u or not c then return end
    local o, p = u.opponent, u.path
    o.unit_id, o.timer = c.id, 100
    o.unit_pos.x, o.unit_pos.y, o.unit_pos.z = c.pos.x, c.pos.y, c.pos.z
    if p.goal == df.unit_path_goal.FleeFromOpponent and #p.path.x > 0 then return end   -- déjà en fuite : on la laisse courir
    p.goal = df.unit_path_goal.FleeFromOpponent
    p.dest.x, p.dest.y, p.dest.z = ou.x, ou.y, ou.z
    p.path.x:resize(0); p.path.y:resize(0); p.path.z:resize(0)
end
-- Sang-froid : la discipline du jeu, au moins au niveau 5, pour ne pas fuir à la première égratignure.
function acces.sang_froid(id)
    local u = df.unit.find(id)
    local s = u and u.status.current_soul
    if not s then return end
    local num = df.job_skill.DISCIPLINE
    for _, c in ipairs(s.skills) do if c.id == num then c.rating = math.max(c.rating, 5); return end end
    require('utils').insert_or_update(s.skills, { new = true, id = num, rating = 5, experience = 0 }, 'id')
end
function acces.rage(id)
    local c = df.unit.find(id).counters
    c.soldier_mood, c.soldier_mood_countdown = df.soldier_mood_type.Enraged, 300
end

registre.enregistrer({
    id = 'instincts', volet = 'contenu', intervalle = 25,
    nom = { fr = 'Instincts des animaux sauvages', en = 'Wild animal instincts' },
    demarrer = oublier,
    evenement = function(code) if code == SC_MAP_LOADED or code == SC_MAP_UNLOADED then oublier() end end,
    tick = function() avancer() end,
})
