--@module = true
-- TradFr : moteur de traduction des textes DFHack (bibliotheque, pas un module).
-- Fichier en cp850 (comme le dictionnaire). Cherche le texte exact affiche par DFHack dans
-- tradfr/dictionnaire.csv, puis quelques motifs (nombres, meteo detaillee, menus).
-- Inconnu : l'anglais reste, et le texte est releve dans tradfr/manquants-dfhack.txt.
-- Repris de tradfr-dfhack.lua (v31) le 13/12/2026, traductions inchangees.
local function CHEMIN_() return _chemin_dico or (dfhack.getDFPath() .. '/tradfr/dictionnaire.csv') end

dico = dico or {}
local cache_traductions, nb_cache = {}, 0
local CACHE_MAX = 2048

-- Two quoted CSV fields, including doubled quotes and embedded newlines.
local function csv_pair19(record)
    local fields,at={},1
    for col=1,2 do
        if record:sub(at,at)~='"' then return end
        at=at+1
        local chunks={}
        while true do
            local q=record:find('"',at,true)
            if not q then return end
            chunks[#chunks+1]=record:sub(at,q-1)
            if record:sub(q+1,q+1)=='"' then
                chunks[#chunks+1]='"';at=q+2
            else at=q+1;break end
        end
        fields[col]=table.concat(chunks)
        if col==1 then
            if record:sub(at,at)~=',' then return end
            at=at+1
        end
    end
    local rest=record:sub(at)
    if rest~='' and rest~='\r' then return end
    return fields[1],fields[2]
end
function charger()
    local CHEMIN=CHEMIN_()
    local f=io.open(CHEMIN,'rb')
    if not f then
        dfhack.printerr('tradfr-dfhack : dictionnaire introuvable ('..CHEMIN..')')
        return 0
    end
    local d,n,parts,bytes,in_quotes={},0,{},0,false
    for line in f:lines() do
        parts[#parts+1]=line;bytes=bytes+#line+1
        local at=1
        while true do
            local q=line:find('"',at,true)
            if not q then break end
            if in_quotes and line:sub(q+1,q+1)=='"' then at=q+2
            else in_quotes=not in_quotes;at=q+1 end
        end
        if bytes>1048576 then
            -- Match the native field bound; a broken local record must not grow forever.
            parts,bytes,in_quotes={},0,false
        elseif not in_quotes then
            local k,v=csv_pair19(table.concat(parts,'\n'))
            if k and k~='' and v and v~='' and d[k]==nil then d[k]=v;n=n+1 end
            parts,bytes={},0
        end
    end
    f:close()
    dico=d
    cache_traductions,nb_cache={},0
    return n
end

-- Francais actif ? (le crochet met TRADFR_EN a '1' en anglais)
function actif()
    return (_getenv or os.getenv)('TRADFR_EN') ~= '1'
end

-- textes avec un nombre (notifications DFHack) : motif anglais -> fonction qui ‚crit le fran‡ais
local function pl(n, un, plusieurs) return tonumber(n) == 1 and un or plusieurs end
local MOTIFS = {
    { '^(%d[%d, ]*) mins ago$', function(n) return 'il y a ' .. n .. ' min' end },
    { '^missing (%d+) nemesis records?$', function(n) return n .. pl(n, ' fiche nemesis absente', ' fiches nemesis absentes') end },
    { '^task starvation: (%d+) unclaimed jobs?$', function(n) return n .. pl(n, ' tƒche sans travailleur', ' tƒches sans travailleur') end },

    { '^(%d+) petitions? outstanding$', function(n) return n .. pl(n, ' p‚tition en attente', ' p‚titions en attente') end },
    { '^(%d+) agitated animals?$', function(n) return n .. pl(n, ' animal agit‚', ' animaux agit‚s') end },
    { '^(%d+) invaders?$', function(n) return n .. pl(n, ' envahisseur', ' envahisseurs') end },
    { '^(%d+) hostiles?$', function(n) return n .. pl(n, ' cr‚ature hostile', ' cr‚atures hostiles') end },
    { '^(%d+) injured citizens?(.*)$', function(n, reste)
        return n .. pl(n, ' citoyen bless‚', ' citoyens bless‚s') .. (reste == '; no functional hospital!' and ' ; pas d\'h“pital en ‚tat !' or reste) end },
    { '^(%d+) starving, dehydrated, or drowsy units?$', function(n) return n .. pl(n, ' affam‚, assoiff‚ ou ‚puis‚', ' affam‚s, assoiff‚s ou ‚puis‚s') end },
    { '^(%d+) thieving or mischievous creatures?$', function(n) return n .. pl(n, ' voleur ou farceur', ' voleurs ou farceurs') end },
    { '^(%d+) groups? of citizens %a+ stranded$', function(n) return n .. pl(n, ' groupe de citoyens isol‚', ' groupes de citoyens isol‚s') end },
    { '^(%d+) squads? needs? rescue$', function(n) return n .. pl(n, ' escouade … secourir', ' escouades … secourir') end },
    { '^(%d+) traders? %a+ ready to trade$', function(n) return n .. pl(n, ' marchand prˆt … commercer', ' marchands prˆts … commercer') end },
    { '^(%d+) production mandates? near deadline$', function(n) return n .. pl(n, ' mandat bient“t expir‚', ' mandats bient“t expir‚s') end },
    { '^It has been (%d+) minutes since your last save%.$', function(n) return 'DerniŠre sauvegarde il y a ' .. n .. ' minutes.' end },
}
local HUMEUR = {
    ecstatic='euphoriques', ['very happy']='trŠs heureux', happy='heureux',
    content='satisfaits', unhappy='m‚contents', ['very unhappy']='trŠs m‚contents',
    miserable='mis‚rables',
}
-- Only anchored display formats sourced from DFHack widgets. Captured names stay opaque.
local function texte_menu19(s)
    local n = s:match('^Burrow (%d+)$')
    if n then return 'Terrier ' .. n end
    n = s:match('^Stockpile (%d+)$')
    if n then return 'Stock ' .. n end
    n = s:match('^Current stockpiles: (%d+)$')
    if n then return 'Stocks actuels : ' .. n end
    n = s:match('^default: (%-?%d+)$')
    if n then return 'd‚faut : ' .. n end
    n = s:match('^at least (%-?%d+)$')
    if n then return 'au moins ' .. n end
    n = s:match('^at most (%-?%d+)$')
    if n then return 'au plus ' .. n end
    n = s:match('^current: (%-?%d+)$')
    if n then return 'actuel : ' .. n end
    n = s:match('^You have (%d+) items? selected for trade$')
    if n then return n .. pl(n, ' objet choisi pour le commerce', ' objets choisis pour le commerce') end
    local name
    n,name = s:match('^(%d+) order%(s%) would be enqueued for\n(.+)%.$')
    if n then return n .. pl(n,' ordre serait ajout‚ pour\n',' ordres seraient ajout‚s pour\n') .. name .. '.' end
    n,name = s:match('^(%d+) order%(s%) enqueued for\n(.+)%.$')
    if n then return n .. pl(n,' ordre ajout‚ pour\n',' ordres ajout‚s pour\n') .. name .. '.' end
    if s=='Orders enqueued' then return 'Ordres ajout‚s' end
    if s=='Orders would be enqueued' then return 'Ordres pr‚vus' end
    local types,items,squads=s:match('^(%d+) item types?, (%d+) items? total across (%d+) squads?$')
    if types then return types .. pl(types," type d'objet, "," types d'objets, ") .. items .. pl(items,' objet pour ',' objets pour ') .. squads .. pl(squads,' escouade',' escouades') end
    local tabs={Enabled='Activ‚',Autostart='Au d‚part'}
    local groups={automation="d'automatisation",bugfix='de correction',gameplay='de jeu'}
    local group_names={automation='automatisation',bugfix='correctifs',gameplay='jeu'}
    local tab,group=s:match('^Are you sure you want to restore (%a+)\ndefaults for (%a+) tools%?$')
    if tab and tabs[tab] and groups[group] then return "R‚tablir les valeurs de l'onglet " .. tabs[tab] .. '\npour les outils ' .. groups[group] .. ' ?' end
    tab,group=s:match('^(%a+) defaults restored for (%a+) tools%.$')
    if tab and tabs[tab] and group_names[group] then return 'Valeurs r‚tablies : ' .. tabs[tab] .. ' / ' .. group_names[group] .. '.' end
    local value=s:match('^Cannot find stockpile settings directory: "(.*)"$')
    if value then return 'Dossier des r‚glages de stock introuvable : "' .. value .. '"' end
    value=s:match('^invalid included element: "(.*)"$')
    if value then return '‚l‚ment inclus invalide : "' .. value .. '"' end
    value=s:match('^invalid mode: "(.*)"$')
    if value then return 'mode invalide : "' .. value .. '"' end

end

-- Lot 23 (PGM) : textes DFHack et Detailed Weather construits avec des nombres.
-- Fonction pure : pgm23(s, dico, pl) -> traduction ou nil. dico = dictionnaire exact.
local function pgm23(s, dico, pl)
    local function d(x) return dico[x] or dico[x:lower()] end
    local n, job, ticks = s:match('^task starvation: (%d+) unclaimed jobs? %(oldest: (.+), (%d+) ticks%)$')
    if n then
        local j = d(job) or job
        return n .. pl(n, ' tƒche d‚laiss‚e', ' tƒches d‚laiss‚es') .. ' (plus ancienne : ' .. j:lower() .. ', ' .. ticks .. ' ticks)'
    end
    local plante, mot, v = s:match('^(.+), (%a+) %((%d+)/100%)$')
    local GRASS = {lush='dense', thick='assez dense', thin='peu dense', sparse='rare'}
    if plante and GRASS[mot] then return (d(plante) or plante) .. ', ' .. GRASS[mot] .. ' (' .. v .. '/100)' end
    local neige, q = s:match('^(.+) %((%d+)/255%)$')
    local SNOW = {['deep snow']='neige ‚paisse', snow='neige', ['a dusting of snow']='fine couche de neige'}
    if neige and SNOW[neige] then return SNOW[neige] .. ' (' .. q .. '/255)' end
    local AIR = {['very humid']='trŠs humide', humid='humide', average='moyen', dry='sec', ['very dry']='trŠs sec'}
    local a, pc, force = s:match('^air (.-) %((%d+)%%(.-)%)$')
    if a and AIR[a] then return 'air ' .. AIR[a] .. ' (' .. pc .. ' %' .. (force == ', forced' and ', forc‚' or '') .. ')' end
    local vie = s:match('^Wildlife: (.*)$')
    if vie then
        local out = {}
        for part in (vie .. ', '):gmatch('(.-), ') do
            local k, nom = part:match('^(%d+) (.+)$')
            out[#out + 1] = k and (k .. ' ' .. (d(nom) or nom)) or part
        end
        return 'Faune : ' .. table.concat(out, ', ')
    end
    return nil
end
-- Termes de m‚t‚o s‚par‚s par ® ; ¯ (aprŠs la temp‚rature)
local METEO23 = {
    drizzling='bruine', raining='pluie', ['raining heavily']='forte pluie', ['pouring with rain']='pluie torrentielle',
    ['snowing lightly']='faible neige', snowing='neige', ['snowing heavily']='forte neige', ['a blizzard blowing']='blizzard',
    mist='brume', fog='brouillard', ['thick fog']='brouillard ‚pais', calm='calme',
}
local VENT23 = {light='vent l‚ger', breezy='brise', strong='vent fort', gale='tempˆte'}
local DIR23 = {east="de l'est", west="de l'ouest", north='du nord', south='du sud',
    ['north-east']='du nord-est', ['north-west']='du nord-ouest', ['south-east']='du sud-est', ['south-west']='du sud-ouest'}
local function meteo23(terme)
    local base, forced = terme:match('^(.-)( %(forced%))$')
    base = base or terme
    local suffixe = forced and ' (forc‚)' or ''
    if METEO23[base] then return METEO23[base] .. suffixe end
    local f, dir = base:match('^(%a+) wind from the (.+)$')
    if f and VENT23[f] and DIR23[dir] then return VENT23[f] .. ' ' .. DIR23[dir] .. suffixe end
    return nil
end

local function texte_menu(s)
    local r23=pgm23(s,dico,pl)
    if r23 then return r23 end
    local added=texte_menu19(s)
    if added then return added end
    if s == 'hazel tree: in leaf' then return 'noisetier en feuilles' end
    local humeur = s:match('^Units: (.+)$')
    if humeur and HUMEUR[humeur] then return 'Habitants ' .. HUMEUR[humeur] end
    local version = s:match('^Military Reequip%s+v([%d.]+)$')
    if version then return 'R‚‚quipement militaire v' .. version end
    local lignes = s:match('^Results: %((%d+) lines?%)$')
    if lignes then return 'R‚sultats : ' .. lignes .. pl(lignes, ' ligne', ' lignes') end
    local n, total, filtres = s:match('^Gear list %((%d+)/(%d+) sections%)(.-) | Enter on header to expand/collapse$')
    if n then
        local filtre = filtres ~= '' and ' | filtres actifs' or ''
        return ('Mat‚riel (%s/%s sections)%s | Entr‚e : ouvrir ou r‚duire'):format(n, total, filtre)
    end
    local objets, sections = s:match('^Worn clothing %((%d+) items?, (%d+) sections?%) | filter: .+ | Enter to inspect/collapse$')
    if objets then
        return ('Habits us‚s (%s objets, %s sections) | Entr‚e : inspecter ou r‚duire'):format(objets, sections)
    end
    local types = s:match('^Forge Preview %((%d+) item types?%) | set materials right, F to queue$')
    if types then return ('Aper‡u forge (%s types) | Choisir les mat‚riaux, F : commander'):format(types) end
    local erreur = s:match('^Preview error: (.+)$')
    if erreur then return "Erreur d'aper‡u : " .. erreur end
    local temp, suite = s:match('^(-?%d+) C(.*)$')
    if not temp then temp, suite = s:match('^(-?%d+) øC(.*)$') end
    if temp and (suite == '' or suite:match('^[ ,;]')) then
        suite = suite:gsub('^ under cover', ' … couvert'):gsub('^ underground', ' sous terre')
        suite = suite:gsub(', air very humid ', ', air trŠs humide '):gsub(', air humid ', ', air humide '):gsub(', air very dry ', ', air trŠs sec '):gsub(', air dry ', ', air sec ')
        local meteo = {
            calm = 'calme', drizzling = 'bruine', raining = 'pluie',
            ['raining heavily'] = 'forte pluie', ['pouring with rain'] = 'pluie torrentielle',
        }
        local directions = {east="de l'est", west="de l'ouest", north='du nord', south='du sud',
            northeast='du nord-est', northwest='du nord-ouest', southeast='du sud-est', southwest='du sud-ouest',
            ['north east']='du nord-est', ['north west']='du nord-ouest', ['south east']='du sud-est', ['south west']='du sud-ouest'}
        suite = suite:gsub('; ([^;]+)', function(terme)
            local m23 = meteo23(terme)
            if m23 then return '; ' .. m23 end
            if meteo[terme] then return '; ' .. meteo[terme] end
            local direction = terme:match('^breezy wind from the (.+)$')
            if direction and directions[direction] then return '; brise ' .. directions[direction] end
            return '; ' .. terme
        end)
        return temp .. ' øC' .. suite
    end
end


-- PGM v36 : infobulle de Detailed Weather (lignes assembl‚es : plante, herbe, neige, temp‚rature, air, vent)
local DW_ETIQ = { edi = 'comest.', cook = 'cuisine', brew = 'brassage', color = 'teinture', mill = 'moulin', msafe = 'msafe',
                  flux = 'fondant', fuel = 'combust.', eco = 'industrie' }
local DW_ETAT = { ['in leaf'] = 'en feuilles', ['leaves turning'] = 'feuilles qui roussissent', ['bare'] = 'sans feuilles', ['in flower'] = 'en fleurs' }
local DW_HERBE = { lush = 'luxuriante', thick = '‚paisse', thin = 'clairsem‚e', sparse = 'rare' }
local DW_NEIGE = { ['deep snow'] = 'neige ‚paisse', snow = 'neige', ['a dusting of snow'] = 'fine couche de neige' }
local DW_AIR = { ['very humid'] = 'trŠs humide', humid = 'humide', average = 'moyen', dry = 'sec', ['very dry'] = 'trŠs sec' }
local DW_VENT = { light = 'l‚ger', breezy = 'mod‚r‚', strong = 'fort', gale = 'violent' }
local DW_DIR = { north = 'nord', south = 'sud', east = 'est', west = 'ouest' }
local function dw_mot(s) return dico[s] or s end
local function dw_meteo_partie(p)
    if p == 'calm' then return 'calme' end
    local force, dirs, reste = p:match('^(%a+) wind from the ([%a%-]+)(.*)$')
    if force and DW_VENT[force] then
        local d = dirs:gsub('%a+', function(x) return DW_DIR[x] or x end)
        local de = (d:find('^est') or d:find('^ouest')) and " de l'" or ' du '
        return 'vent ' .. DW_VENT[force] .. de .. d .. (reste:gsub('%(forced%)', '(forc‚)'))
    end
    local brume = p:match('^(.-) fog$')
    if brume then return 'brouillard ' .. dw_mot(brume) end
    return p
end
function traduire_detailed_weather(s)
    -- temp‚rature
    local t = s:match('^(%-?%d+) C$')
    if t then return t .. ' \248C' end
    t = s:match('^(%-?%d+) C, ice$')
    if t then return t .. ' \248C, glace' end
    -- air (+ m‚t‚o aprŠs ® ; ¯)
    local air, pct, suite = s:match('^air ([%a ]-) %((%d+%%[^)]*)%)(.*)$')
    if air and DW_AIR[air] then
        local parts = {}
        for p in suite:gmatch(';%s*([^;]+)') do parts[#parts + 1] = dw_meteo_partie(p) end
        return 'air ' .. DW_AIR[air] .. ' (' .. pct:gsub(', forced', ', forc‚') .. ')' .. (#parts > 0 and ('; ' .. table.concat(parts, '; ')) or '')
    end
    -- herbe
    local herbe, qte, n = s:match('^(.-), (%a+) %((%d+)/100%)$')
    if herbe and DW_HERBE[qte] then return dw_mot(herbe) .. ', ' .. DW_HERBE[qte] .. ' (' .. n .. '/100)' end
    -- neige
    local neige, nn = s:match('^(.-) %((%d+)/255%)$')
    if neige and DW_NEIGE[neige] then return DW_NEIGE[neige] .. ' (' .. nn .. '/255)' end
    -- plante : ® nom [etiq] [etiq] genre: ‚tat, ‚tat ¯
    local gauche, droite = s:match('^(.-): (.+)$')
    if gauche and (droite:find('^in ') or droite:find('^with ') or droite:find('^bare') or droite:find('^leaves turning')) then
        local etiqs = {}
        local nom = gauche:gsub('%s*%[(%w+)%]', function(e) etiqs[#etiqs + 1] = '[' .. (DW_ETIQ[e] or e) .. ']'; return '' end)
        local genre = nom:match(' (sapling)$') or nom:match(' (shrub)$')
        nom = nom:gsub(' sapling$', ''):gsub(' shrub$', '')
        if nom:match(' tree tree$') then nom = nom:gsub(' tree$', '') end
        nom = nom:gsub('^(.-) tree$', function(base) return dico[base .. ' tree'] and (base .. ' tree') or (base .. ' tree') end)
        local fr = dico[nom] or dico[nom:gsub(' tree$', '')] or nom
        if genre == 'sapling' then fr = fr .. ' (jeune plant)' end
        local etats = {}
        for e0 in droite:gmatch('[^,]+') do
            local e = (e0:gsub('^%s+', ''))
            local avec = e:match('^with (.+)$')
            etats[#etats + 1] = DW_ETAT[e] or (avec and ('avec ' .. dw_mot(avec))) or e
        end
        return fr .. (#etiqs > 0 and (' ' .. table.concat(etiqs, ' ')) or '') .. ' : ' .. table.concat(etats, ', ')
    end
    return nil
end

local function traduire_sans_cache(s)
    if type(s) ~= 'string' or s == '' or not actif() then return s end
    local t = dico[s]
    if t then return t end
    -- motifs avec nombre : seulement si le texte commence par un chiffre ou un mot connu (rapide)
    local c = s:byte(1)
    if (c and c >= 48 and c <= 57) or s:sub(1, 8) == 'Wildlife' or s:sub(1, 11) == 'It has been' or s:sub(1, 8) == 'missing '
            or s:sub(1, 17) == 'task starvation: ' then
        for _, m in ipairs(MOTIFS) do
            local a, b = s:match(m[1])
            if a then return m[2](a, b) end
        end
    end
    if s == ' to ' then return ' … ' end
    local rang = s:match('^Position in line: (%d+)$')
    if rang then return 'Place dans la file : ' .. rang end
    local cause = s:match('^Suspended because: (.+)$')
    if cause then return 'Suspendu : ' .. (dico[cause] or cause) end
    if s:find(': ', 1, true) or s:find(' C', 1, true) or s:find('/10', 1, true) or s:find('/255', 1, true) or s:sub(1, 4) == 'air ' then
        local dw = traduire_detailed_weather(s)
        if dw then return dw end
    end
    local avant, milieu, apres = s:match('^(%s*)(.-)(%s*)$')
    if milieu and milieu ~= '' then
        t = dico[milieu]
        if not t then
            t = texte_menu(milieu)
        end
        if t then return avant .. t .. apres end
    end
    return s
end

-- PGM v31 : releve des textes DFHack/mods restes en anglais -> tradfr/manquants-dfhack.txt (cumulatif)
local releve_vus,releve_n,releve_f,releve_valeurs={},0,nil,nil
function releve(tag,s)
    if type(s)~='string' or #s<3 or #s>2000 or releve_n>=20000 or releve_vus[s] then return end
    releve_vus[s]=true
    if s:find('[\128-\255]') or not s:find('%a%a%a') then return end
    if not releve_valeurs then
        releve_valeurs={}
        for _,v in pairs(dico) do releve_valeurs[v]=true end
    end
    if releve_valeurs[s] then return end
    if not releve_f then
        local f=io.open(dfhack.getDFPath()..'/tradfr/manquants-dfhack.txt','a')
        if not f then releve_n=20000 return end
        f:setvbuf('line'); f:write('# --- partie du '..os.date('%Y-%m-%d %H:%M')..'\n'); releve_f=f
    end
    releve_n=releve_n+1
    releve_f:write('['..tag..'] '..s:gsub('[\r\n]+',' | ')..'\n')
end

-- Cache repeated labels and misses; cap dynamic dates, names and counters.
function traduire(s)
    if type(s) ~= 'string' or s == '' or not actif() then return s end
    local cached = cache_traductions[s]
    if cached ~= nil then return cached end
    local result = traduire_sans_cache(s)
    if result == s and s:find('\n', 1, true) then
        result = s:gsub('[^\r\n]+', traduire_sans_cache)
    end
    if result == s then releve('dfhack', s) end
    if #s <= 1024 then
        if nb_cache >= CACHE_MAX then cache_traductions, nb_cache = {}, 0 end
        cache_traductions[s] = result
        nb_cache = nb_cache + 1
    end
    return result
end

-- Copy display tokens only. Never alter note contents, callbacks or source tables.
function traduire_message(text)
    if type(text) == 'string' then return traduire(text) end
    if type(text) ~= 'table' or not actif() then return text end
    local result = {}
    for key, value in pairs(text) do result[key] = value end
    for i, token in ipairs(text) do
        if type(token) == 'string' then
            result[i] = traduire(token)
        elseif type(token) == 'table' and type(token.text) == 'string' then
            local copy = {}
            for key, value in pairs(token) do copy[key] = value end
            copy.text = traduire(token.text)
            result[i] = setmetatable(copy, getmetatable(token))
        end
    end
    return setmetatable(result, getmetatable(text))
end
