--@module = true
-- TradFr — Instincts des animaux : qui fait peur à qui, qui fait face, par où fuir. Aucun accès au jeu ici.
-- Une bête = { id, x, y, z, taille (adulte), predateur, herbivore, blessures }.

VUE = 7                    -- cases : un animal ne réagit qu'à ce qui est proche
local GEANT = 1000000      -- éléphant, rhinocéros : ils font face
local FUITE = 12

-- Un chasseur inquiète tout ce qui n'est ni chasseur, ni bien plus gros que lui.
function fait_peur(chasseur, proie) return chasseur.predateur == true and not proie.predateur and proie.taille <= chasseur.taille * 5 end
function geant(b) return b.herbivore == true and not b.predateur and b.taille >= GEANT end
-- Case où fuir : à l'opposé si possible, sinon de côté. libre(x, y).
function fuite(moi, danger, libre)
    local a = math.atan(moi.y - danger.y, moi.x - danger.x)
    for _, loin in ipairs({ FUITE, FUITE * 2 / 3, FUITE / 3 }) do
        for _, ecart in ipairs({ 0, 0.5, -0.5, 1, -1, 1.5, -1.5 }) do
            local x, y = math.floor(moi.x + loin * math.cos(a + ecart) + 0.5), math.floor(moi.y + loin * math.sin(a + ecart) + 0.5)
            if libre(x, y) then return { x = x, y = y } end
        end
    end
end
