--@module = true
-- TradFr — Missions pour les voisins : qui demande quoi, combien de soldats, quelle prime. Aucun accès au jeu ici.
-- Sortes : camp (bandits), taniere (une bête), renfort (guerre d'un allié), mercenaire (raid payé contre un autre peuple).

DELAI = 336   -- jours pour tenir une mission acceptée
local GAIN = { camp = 8, taniere = 8, renfort = 14, mercenaire = 6 }
MANQUE, CONTRE = -8, -10   -- mission acceptée puis oubliée ; peuple attaqué pour le compte d'un autre
NOTE, NOTE_LIBRE = -20, -60   -- relation en dessous de laquelle personne ne nous demande rien
function au_plus(libre) return libre and 3 or 2 end

-- Une bête vaut plusieurs ennemis : de 3 à 30 selon sa taille adulte ; les monstres légendaires comptent 30.
function force_bete(taille, monstre) return monstre and 30 or math.max(3, math.min(30, math.ceil(taille / 100000))) end
function soldats(force) return math.max(3, math.min(20, math.ceil(force * 0.6))) end
function risque(force) return force <= 6 and 1 or force <= 16 and 2 or 3 end   -- faible, moyen, fort
function rang(m) return math.max(risque(m.force), m.sorte == 'renfort' and 2 or 1) end   -- rang demandé au chef de milice
function niveau(force) return ({ 2, 5, 9 })[risque(force)] end                  -- niveau de combat conseillé
function prime(m, libre)
    local p = 150 + 35 * math.min(60, m.force) + 20 * m.distance
    if m.sorte == 'renfort' then p = p * 0.7 elseif m.sorte == 'mercenaire' then p = p * 1.4 end
    return math.min(6000, math.floor(p * (libre and 1.25 or 1) / 50 + 0.5) * 50)
end
-- Une compagnie libre est payée, pas aimée : la relation gagne moitié moins.
function gain(sorte, libre) return math.ceil(GAIN[sorte] / (libre and 2 or 1)) end

-- Une demande par saison au plus. candidats = { { sorte, client, ville, cible, contre, force, distance } } ; prises = { [cible] = true }.
function demande(candidats, ouvertes, prises, libre, hasard)
    if ouvertes >= au_plus(libre) or hasard() >= (libre and 0.9 or 0.6) then return nil end
    local par, sortes = {}, {}
    for _, c in ipairs(candidats) do
        if not prises[c.cible] then
            if not par[c.sorte] then par[c.sorte] = {}; sortes[#sortes + 1] = c.sorte end
            table.insert(par[c.sorte], c)
        end
    end
    if #sortes == 0 then return nil end
    table.sort(sortes)   -- d'abord la sorte, puis une demande de cette sorte : les camps, nombreux, ne prennent pas toute la place
    local l = par[sortes[1 + math.floor(hasard() * #sortes)]]
    local c = l[1 + math.floor(hasard() * #l)]
    return { sorte = c.sorte, client = c.client, ville = c.ville, cible = c.cible, contre = c.contre, force = c.force, distance = c.distance, prime = prime(c, libre) }
end

-- Au retour de l'expédition : la menace est-elle levée ? reste = force encore là ; revenus = part des soldats rentrés.
function reussie(m, reste, revenus)
    if m.sorte == 'camp' or m.sorte == 'taniere' then return reste <= m.force / 2 end
    return revenus >= 0.5
end
