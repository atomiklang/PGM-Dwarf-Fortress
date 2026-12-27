--@module = true
-- TradFr - Tri de l'‚cran ® Pr‚parez-vous ¯ (choix des objets … l'embarquement) :
-- cat‚gories proches regroup‚es (fils, cordes, tissus, recettes) et objets tri‚s par ordre
-- alphab‚tique de leur nom fran‡ais. En anglais, l'‚cran reste celui du jeu. Fichier cp850.

local registre = reqscript('tradfr/socle/registre')
local M = reqscript('tradfr/traduction/moteur')
local CAT

local function prep()
CAT=df.entity_sell_category
FUSION={
    {CAT.Weapons,CAT.DiggingImplements},          -- armes + pioches -> "Armes et outils"
    {CAT.BagsPlant,CAT.BagsLeather},{CAT.BagsSilk,CAT.BagsLeather},{CAT.BagsYarn,CAT.BagsLeather},
    {CAT.ThreadSilk,CAT.ThreadPlant},{CAT.ThreadYarn,CAT.ThreadPlant},
    {CAT.RopesSilk,CAT.RopesPlant},{CAT.RopesYarn,CAT.RopesPlant},
    {CAT.ClothSilk,CAT.ClothPlant},{CAT.ClothYarn,CAT.ClothPlant},
    {CAT.OtherRecipes,CAT.MeatFishRecipes},
}
SANS_ACCENT={[0x82]='e',[0x8a]='e',[0x88]='e',[0x89]='e',[0x90]='e',[0x83]='a',[0x85]='a',[0x84]='a',[0xa0]='a',
    [0x8c]='i',[0x8b]='i',[0xa1]='i',[0x93]='o',[0x94]='o',[0xa2]='o',[0x96]='u',[0x97]='u',[0x81]='u',[0xa3]='u',[0x87]='c'}
function norm(s)
    local fr=s
    do
        local ok,r=pcall(M.traduire,s)
        if ok and type(r)=='string' then fr=r end
    end
    return (fr:lower():gsub('[\128-\255]',function(c) return SANS_ACCENT[c:byte()] or c end))
end
-- Cle = nom de l'objet en francais, puis matiere (l'ecran affiche ® hache de guerre en fer ¯)
function cle_tri(item)
    local nom,mat
    local ok,def=pcall(dfhack.items.getSubtypeDef,item:getType(),item:getSubtype())
    if ok and def and def.name then nom=def.name end
    if not nom then
        local ok2,d=pcall(dfhack.items.getDescription,item,0,true)
        return norm(ok2 and d or '')
    end
    local ok3,mi=pcall(dfhack.matinfo.decode,item)
    if ok3 and mi then local ok4,s=pcall(function() return mi:toString() end); if ok4 then mat=s end end
    return norm(nom)..'|'..norm(mat or '')
end
function reorganiser(scr)
    local etl,si=scr.etl.list,scr.s_item
    for _,f in ipairs(FUSION) do
        local a,b=f[1],f[2]
        local la,sa=etl[a],si[a]
        if #la>0 and #la==#sa and #etl[b]==#si[b] then
            for i=0,#la-1 do etl[b]:insert('#',la[i]); si[b]:insert('#',sa[i]) end
            la:resize(0); sa:resize(0)
            if scr.current_category==a then scr.current_category=b end
        end
    end
    for c=0,CAT._last_item do
        if c~=CAT.Pets then
            local l,s=etl[c],si[c]
            local n=#l
            if n>1 and n==#s then
                local t={}
                for i=0,n-1 do t[#t+1]={l[i],s[i],cle_tri(s[i]),i} end
                local trie=true
                for i=2,#t do if t[i-1][3]>t[i][3] then trie=false break end end
                if not trie then
                    table.sort(t,function(x,y) if x[3]~=y[3] then return x[3]<y[3] end return x[4]<y[4] end)
                    for i,e in ipairs(t) do l[i-1]=e[1]; s[i-1]=e[2] end
                end
            end
        end
    end
end
function signature(scr)
    local sig={}
    for c=0,CAT._last_item do sig[#sig+1]=#scr.s_item[c] end
    return table.concat(sig,',')
end
end

local derniere_signature = nil
local function ecran() return dfhack.gui.getViewscreenByType(df.viewscreen_setupdwarfgamest, 0) end

registre.enregistrer({
    id = 'preparez-vous', volet = 'interface', remplace = { 'tradfr-dfhack.preparez_vous' },
    nom = { fr = 'Tri de l\'\xc3\xa9cran Pr\xc3\xa9parez-vous', en = 'Prepare-carefully sorting' },   -- UTF-8 (fichier en cp850)
    intervalle = 5,
    demarrer = function() derniere_signature = nil end,
    arreter = function() derniere_signature = nil end,
    tick = function()
        local scr = ecran()
        if not scr or not M.actif() then return end
        if not CAT then prep() end
        local sig = signature(scr)
        if sig == derniere_signature then return end
        reorganiser(scr)
        derniere_signature = signature(scr)
    end,
})
