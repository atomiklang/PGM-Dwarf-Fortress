--@module = true
-- TradFr — tâche sans atelier donnée à un nain et tenue sur une case : il y marche, y reste, puis on le libère.
-- type : un genre de tâche que le jeu n'emploie pas (df.job_type.UNUSED_…), un par usage pour ne jamais les confondre.

NOMS = NOMS or {}   -- type -> { fr, en } : le jeu n'a pas de nom pour ces tâches
function occupe(u, type) local j = u.job.current_job; return j ~= nil and j.job_type == type end
function diriger(u, x, y, z)
    local p = u.path
    p.dest.x, p.dest.y, p.dest.z = x, y, z
    p.goal = df.unit_path_goal.ComeToJobBuilding
    p.path.x:resize(0); p.path.y:resize(0); p.path.z:resize(0)
end
function appeler(u, type, x, y, z)
    local j = dfhack.job.createLinked()
    j.job_type, j.flags.special, j.completion_timer = type, true, -1
    j.pos.x, j.pos.y, j.pos.z = x, y, z
    dfhack.job.addWorker(j, u)
    diriger(u, x, y, z)
end
function guider(u, x, y, z)
    local d = u.path.dest
    if d.x ~= x or d.y ~= y or d.z ~= z or #u.path.path.x == 0 then diriger(u, x, y, z) end
end
function tenir(u) u.job.current_job.completion_timer = 300 end
function liberer(u, type) if u and occupe(u, type) then dfhack.job.removeJob(u.job.current_job) end end
-- Tâches restées d'une partie rechargée ; connus : { [nain] = true }.
function fantomes(type, connus)
    for _, u in ipairs(df.global.world.units.active) do if occupe(u, type) and not connus[u.id] then dfhack.job.removeJob(u.job.current_job) end end
end
-- Rien d'urgent pour ce nain ? Seuils du jeu : assoiffé 25000, affamé 50000, somnolent 57600.
function besoin(u)
    local c = u.counters2
    return c.thirst_timer >= 25000 or c.hunger_timer >= 50000 or c.sleepiness_timer >= 57600 or u.counters.unconscious > 0
        or (u.health ~= nil and u.health.flags.rq_diagnosis) or u.mood ~= df.mood_type.None
end
function alerte()
    local p = df.global.plotinfo
    if p.alerts.civ_alert_idx > 0 then return true end
    for _, i in ipairs(p.invasions.list) do if i.flags.active and i.flags.siege then return true end end
    return false
end
