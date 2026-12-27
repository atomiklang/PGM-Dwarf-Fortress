--@module = true
-- TradFr : module "Textes DFHack" (volet traduction).
-- Traduit l'interface de DFHack (textes dessines, titres de cadres, textes longs, dialogues,
-- notifications, aide des commandes) et les sorties du mod Advanced Agriculture.
-- Les crochets sont poses au demarrage du module et retires a son arret ; tant que le
-- module est coupe ou que le jeu est en anglais, chaque crochet laisse passer le texte tel quel.

local registre = reqscript('tradfr/socle/registre')
local M = reqscript('tradfr/traduction/moteur')
local AA = reqscript('tradfr/traduction/aa')
local MODS = reqscript('tradfr/traduction/mods').TEXTES

en_service = false
ORIG = ORIG or setmetatable({}, { __mode = 'k' })      -- [objet][cle] = fonction d'origine (survit au rechargement du script)
POSE = POSE or setmetatable({}, { __mode = 'k' })      -- [objet][cle] = notre fonction

-- Garde la fonction d'origine (une seule fois) et la renvoie.
function garder(objet, cle)
    ORIG[objet] = ORIG[objet] or {}
    if ORIG[objet][cle] == nil then ORIG[objet][cle] = objet[cle] end
    return ORIG[objet][cle]
end
function remplacer(objet, cle, f)
    garder(objet, cle)
    POSE[objet] = POSE[objet] or {}
    POSE[objet][cle] = f
    objet[cle] = f
end
-- Remet les fonctions d'origine, seulement la ou notre crochet est encore en place.
local function retirer_tout()
    for objet, cles in pairs(POSE) do
        for cle, f in pairs(cles) do
            if objet[cle] == f then objet[cle] = ORIG[objet][cle] end
        end
    end
    POSE = setmetatable({}, { __mode = 'k' })
end

local function fr() return en_service and M.actif() end
-- Une erreur de traduction ne doit jamais casser l'affichage : on rend le texte source.
local signale = false
local function sur(f, s)
    if not fr() then return s end
    local ok, r = pcall(f, s)
    if ok then return r end
    if not signale then signale = true; dfhack.printerr('[TradFr] textes DFHack : ' .. tostring(r)) end
    return s
end
-- Textes de mods DFHack (Military Reequip, Better Prepare Carefully...) : prioritaires sur le dictionnaire.
local function traduire_mods(s)
    if type(s) == 'string' then
        local t = MODS[s]
        if t then return t end
    end
    return M.traduire(s)
end
local function T(s) return sur(traduire_mods, s) end
local function TM(s) return sur(M.traduire_message, s) end

local function poser_dialogues()
    local dialogs = require('gui.dialogs')
    for _, nom in ipairs({ 'showMessage', 'showYesNoPrompt', 'showInputPrompt', 'showListPrompt' }) do
        if type(dialogs[nom]) == 'function' then
            local original = garder(dialogs, nom)
            remplacer(dialogs, nom, function(titre, texte, ...) return original(T(titre), TM(texte), ...) end)
        end
    end
end

local function poser_dessin()
    local gui = require('gui')
    local WrappedLabel = require('gui.widgets.labels.wrapped_label')
    local chaine = garder(gui.Painter, 'string')
    remplacer(gui.Painter, 'string', function(self, texte, ...) return chaine(self, T(texte), ...) end)
    local cadre = garder(gui, 'paint_frame')
    remplacer(gui, 'paint_frame', function(dc, rect, style, titre, ...) return cadre(dc, rect, style, T(titre), ...) end)
    -- Textes longs : traduits AVANT d'etre coupes en lignes.
    local couper = garder(WrappedLabel, 'getWrappedText')
    remplacer(WrappedLabel, 'getWrappedText', function(self, largeur)
        local source = self.text_to_wrap
        if not source or type(largeur) ~= "number" or largeur <= 0 or not fr() then return couper(self, largeur) end
        local contenu = source
        if type(source) == 'function' then contenu = source() end
        if type(contenu) == 'table' then contenu = TM(contenu) else contenu = T(contenu) end
        self.text_to_wrap = contenu
        local ok, resultat = pcall(couper, self, largeur)
        self.text_to_wrap = source
        if not ok then error(resultat, 0) end
        return resultat
    end)
end

-- Notifications : la largeur doit etre calculee sur le texte traduit.
local function poser_notifications()
    local ok, module = pcall(reqscript, 'gui/notify')
    if not ok or not module or not module.NotifyOverlay then return end
    local classe = module.NotifyOverlay
    local maj = garder(classe, 'overlay_onupdate')
    remplacer(classe, 'overlay_onupdate', function(self, ...)
        local liste = self.subviews and self.subviews.list
        if liste and not (POSE[liste] and POSE[liste].setChoices) then
            local choisir = garder(liste, 'setChoices')
            remplacer(liste, 'setChoices', function(vue, choix, ...)
                local traduits = choix
                if type(choix) == 'table' and fr() then
                    traduits = {}
                    for i, c in ipairs(choix) do
                        if type(c) == 'table' then
                            local copie = {}
                            for k, v in pairs(c) do copie[k] = v end
                            copie.text = TM(c.text)
                            traduits[i] = setmetatable(copie, getmetatable(c))
                        else traduits[i] = c end
                    end
                end
                return choisir(vue, traduits, ...)
            end)
        end
        return maj(self, ...)
    end)
end

-- Aide des commandes DFHack : aide_dfhack.txt (cp850), livré avec les scripts du mod.
function chemin_aide()
    local moteur = dfhack.findScript and dfhack.findScript('tradfr/traduction/moteur')
    if type(moteur) == 'string' then return (moteur:gsub('moteur%.lua$', 'aide_dfhack.txt')) end
    return dfhack.getDFPath() .. '/tradfr/aide_dfhack.txt'
end
-- Format : "@@ nom", puis "court: resume", puis l'aide complete. Outil absent : aide anglaise.
local AIDE = nil
local function aide_charger()
    if AIDE then return AIDE end
    AIDE = {}
    local f = io.open(chemin_aide(), 'rb')
    if not f then return AIDE end
    local src = f:read('*a'); f:close()
    local nom, court, lignes
    local function fin()
        if nom then AIDE[nom] = { court = court, long = (table.concat(lignes, '\n'):gsub('%s+$', '')) } end
    end
    for l0 in (src .. '\n'):gmatch('([^\n]*)\n') do
        local l = l0:gsub('\r$', '')
        local n = l:match('^@@ (%S+)%s*$')
        if n then fin(); nom, court, lignes = n, nil, {}
        elseif nom and not court and l:match('^court: ') then court = l:sub(8)
        elseif nom then lignes[#lignes + 1] = l end
    end
    fin()
    return AIDE
end
local function aide_couper(texte,largeur)
    largeur=largeur or 80
    local out={}
    for ligne in (texte..'\n'):gmatch('([^\n]*)\n') do
        if #ligne<=largeur then out[#out+1]=ligne
        else
            local indent=ligne:match('^(%s*)')
            local cur=''
            for mot in ligne:gmatch('%S+') do
                if cur=='' then cur=indent..mot
                elseif #cur+1+#mot>largeur then out[#out+1]=cur;cur=indent..mot
                else cur=cur..' '..mot end
            end
            if cur~='' then out[#out+1]=cur end
        end
    end
    return table.concat(out,'\n')
end

local function poser_aide()
    local ok, helpdb = pcall(require, 'helpdb')
    if not ok or not helpdb then return end
    local court0 = garder(helpdb, 'get_entry_short_help')
    local long0 = garder(helpdb, 'get_entry_long_help')
    remplacer(helpdb, 'get_entry_short_help', function(entree)
        local a = fr() and aide_charger()[entree]
        if a and a.court then return a.court end
        return court0(entree)
    end)
    remplacer(helpdb, 'get_entry_long_help', function(entree, largeur)
        local a = fr() and aide_charger()[entree]
        if a and a.long and a.long ~= '' then return aide_couper(a.long, largeur) end
        if fr() then M.releve('aide', tostring(entree)) end
        return long0(entree, largeur)
    end)
end

-- Advanced Agriculture : traduction des sorties de ses scripts d'origine seulement.
local function poser_aa()
    if type(dfhack.run_script_with_env)~='function' then return end
    local original=garder(dfhack,'run_script_with_env')
    remplacer(dfhack,'run_script_with_env',function(vars,name,flags,...)
        if not en_service or not AA.aa_original(name) or (vars and vars.print~=nil) then
            local returned=table.pack(original(vars,name,flags,...))
            return table.unpack(returned,1,returned.n)
        end
        local scoped={}
        for k,v in pairs(vars or {}) do scoped[k]=v end
        scoped.print=AA.aa_output
        if not scoped.dfhack then
            scoped.dfhack=setmetatable({script_help=function(requested,extension)
                if requested==nil or requested==name then
                    if name=='AA-ban-cooking' then return AA.AA_BAN_HELP end
                    if name=='advanced-agriculture' then return AA.AA_MAIN_HELP end
                end
                return dfhack.script_help(requested,extension)
            end},{__index=dfhack})
        end
        -- Keep this frame: DFHack discovers the current script name via debug locals.
        local returned=table.pack(original(scoped,name,flags,...))
        return table.unpack(returned,1,returned.n)
    end)
    -- Already-loaded modules: only adjust their own output environment.
    -- Do not execute/load any mod, callback, command or gameplay function here.
    for path,script in pairs(dfhack.internal and dfhack.internal.scripts or {}) do
        if type(path)=='string' and type(script.env)=='table' then
            local normalized=path:gsub('\\','/')
            for name in pairs(AA.AA_NAMES) do
                if AA.aa_original(name) and normalized==dfhack.findScript(name):gsub('\\','/')
                        and (rawget(script.env,'print')==nil or rawget(script.env,'print')==AA.aa_output) then
                    script.env.print=AA.aa_output
                end
            end
        end
    end
end


local function poser_tout()
    for _, poser in ipairs({ poser_dessin, poser_dialogues, poser_notifications, poser_aide, poser_aa }) do
        local ok, err = pcall(poser)
        if not ok then dfhack.printerr('[TradFr] textes DFHack : ' .. tostring(err)) end
    end
end

registre.enregistrer({
    id = 'textes-dfhack', volet = 'traduction',
    nom = { fr = 'Traduction de DFHack et des mods', en = 'DFHack and mods translation' },
    demarrer = function()
        M.charger()
        en_service = true
        AA.en_service = true
        poser_tout()
    end,
    -- gui/notify et les quêtes traduites arrivent après le chargement d'une partie
    evenement = function(code)
        if code ~= SC_MAP_LOADED then return end
        pcall(poser_notifications)
        pcall(function()
            if not dfhack.world.isFortressMode() or not dfhack.findScript('tradfr-quetes') then return end
            local overlay = require('plugins.overlay')
            if not overlay.get_state().db['tradfr-quetes.quetes'] then overlay.rescan() end
        end)
    end,
    arreter = function()
        en_service = false
        AA.en_service = false
        retirer_tout()
        -- rend leur print aux scripts AA déjà chargés
        for _, script in pairs(dfhack.internal and dfhack.internal.scripts or {}) do
            if type(script) == 'table' and type(script.env) == 'table' and rawget(script.env, 'print') == AA.aa_output then
                script.env.print = nil
            end
        end
    end,
})
