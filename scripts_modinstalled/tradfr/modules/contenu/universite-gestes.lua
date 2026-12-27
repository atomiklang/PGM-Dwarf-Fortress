--@module = true
-- TradFr — Université : le pupitre et les gestes d'un élève, en petits rectangles (32 points par case). Aucun accès au jeu ici.
-- Le pupitre reprend au point près celui d'art/universite.py : dessiné par-dessus l'élève, il cache ses jambes.
-- Rien n'étire ni ne déforme le nain ; il écrit, tourne une page ou réfléchit, et passe de l'un à l'autre.

PAS = 32            -- images d'un geste
CADENCE = 130       -- durée d'une image, en millièmes de seconde
local SORTES = { 'ecrire', 'lire', 'penser', 'lire' }
local CONTOUR, OMBRE = '1e1c26', '3a3a44'
local BOIS = { '422a20', '68422c', '8e5e3a', 'b27e4e' }
local PAPIER, PLI, ENCRE, BLANC, BLEU = 'e8dec0', 'c6ba98', '685a4a', 'fafaf2', '465a96'
local LIVRES = { { '3e6292', '2b4466' }, { '4a7a4e', '335536' }, { 'bc9442', '83672e' } }

-- Ce que fait l'élève n à l'instant t (en millièmes) : sorte, image de 0 à PAS - 1.
function geste(n, t)
    local i = math.floor(t / CADENCE) + n * 11
    return SORTES[(math.floor(i / PAS) + n) % #SORTES + 1], i % PAS
end

local function pupitre(r)
    r(2, 30, 28, 2, OMBRE)
    r(3, 26, 3, 6, BOIS[1]); r(26, 26, 3, 6, BOIS[1])
    r(0, 14, 32, 13, CONTOUR); r(1, 15, 30, 5, BOIS[3]); r(1, 15, 30, 1, BOIS[4]); r(1, 20, 30, 1, BOIS[1]); r(1, 21, 30, 5, BOIS[2])
end
local DESSINS = {}
local PAGE = { { 23, -2 }, { 21, -5 }, { 18, -7 }, { 14, -7 }, { 11, -5 }, { 9, -2 } }   -- bord libre de la page qui tourne
function DESSINS.lire(r, k)
    r(8, 13, 17, 7, CONTOUR); r(9, 13, 7, 6, PAPIER); r(17, 13, 7, 6, PAPIER); r(16, 13, 1, 6, PLI)
    for y = 14, 16, 2 do r(10, y, 5, 1, ENCRE); r(18, y, 5, 1, ENCRE) end
    local b = PAGE[k + 1]
    if not b then return end
    local sens, large = b[1] >= 16 and 1 or -1, math.abs(b[1] - 16)
    for i = 0, large do
        local y = 13 + math.floor(b[2] * i / math.max(1, large) + 0.5)
        r(16 + sens * i, y, 1, 6, (i == large or i == 0) and PLI or PAPIER)
    end
end
function DESSINS.ecrire(r, k)
    r(7, 13, 14, 7, CONTOUR); r(8, 13, 12, 6, PAPIER)
    r(24, 15, 5, 4, CONTOUR); r(25, 15, 3, 1, BLEU)
    local ligne, pas = math.floor(k / 10), k % 10
    for l = 0, 2 do
        local n = l < ligne and 10 or l == ligne and pas or 0
        if n > 0 then r(9, 14 + l * 2, n, 1, ENCRE) end
    end
    local x, y = 26, 15   -- la plume retourne à l'encrier
    if ligne < 3 then x, y = 9 + pas, 14 + ligne * 2 end
    y = y - pas % 2
    r(x, y, 1, 1, ENCRE)
    for i = 1, 4 do r(x + i - 1, y - i * 2 + 1, 2, 2, BLANC) end
end
function DESSINS.penser(r, k)
    for i, c in ipairs(LIVRES) do r(3, 20 - i * 3, 10, 3, c[2]); r(3, 20 - i * 3, 10, 2, c[1]) end
    r(16, 14, 10, 5, PAPIER); r(17, 15, 7, 1, ENCRE); r(17, 17, 5, 1, ENCRE)
    if k < 4 or k > 26 then return end
    r(20, -8, 13, 8, CONTOUR); r(19, -7, 15, 6, CONTOUR); r(20, -7, 13, 6, PAPIER)   -- bulle : trois points l'un après l'autre
    r(20, 1, 1, 1, PAPIER); r(18, 3, 1, 1, PAPIER)
    for i = 0, math.min(3, math.floor((k - 2) / 5)) - 1 do r(22 + i * 4, -5, 2, 2, ENCRE) end
end

-- eleves = { { x, y, n } } sur l'étage affiché -> lignes « x y dx dy l h rrvvbb » pour pgm-animations.
function texte(eleves, t)
    local l = {}
    for _, e in ipairs(eleves) do
        local function r(x, y, w, h, c) l[#l + 1] = ('%d %d %d %d %d %d %s'):format(e.x, e.y, x, y, w, h, c) end
        local sorte, k = geste(e.n, t)
        pupitre(r)
        DESSINS[sorte](r, k)
    end
    return table.concat(l, '\n')
end
