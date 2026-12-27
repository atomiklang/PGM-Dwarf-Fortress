--@module = true
-- TradFr - commande tradfr-recettes : v‚rifie ou r‚tablit les recettes d'outils de base propres
-- … votre civilisation (jamais de recettes ‚trangŠres).
local BASIC={ITEM_TOOL_NEST_BOX=true,ITEM_TOOL_JUG=true,ITEM_TOOL_LARGE_POT=true,
 ITEM_TOOL_HIVE=true,ITEM_TOOL_MINECART=true,ITEM_TOOL_WHEELBARROW=true,
 ITEM_TOOL_STEPLADDER=true,ITEM_TOOL_SCROLL_ROLLERS=true,ITEM_TOOL_BOOK_BINDING=true,
 ITEM_TOOL_SCROLL=true,ITEM_TOOL_QUIRE=true,ITEM_TOOL_BOOKCASE=true,
 ITEM_TOOL_PEDESTAL=true,ITEM_TOOL_DISPLAY_CASE=true,ITEM_TOOL_ALTAR=true,ITEM_TOOL_DIE=true}
function examiner(civ,definitions)
 local known,native={},{}
 for _,id in ipairs(civ.resources.tool_type) do known[id]=true end
 for _,id in ipairs(civ.entity_raw.equipment.tool_id) do native[id]=true end
 local missing={}
 for _,item in ipairs(definitions) do
  if BASIC[item.id] and native[item.subtype] and not known[item.subtype]
      and not item.base_flags.GENERATED then
   table.insert(missing,{id=item.id,subtype=item.subtype})
  end
 end
 return missing
end
function restaurer(civ,definitions)
 local missing=examiner(civ,definitions)
 for _,item in ipairs(missing) do civ.resources.tool_type:insert('#',item.subtype) end
 return missing
end
if dfhack_flags and dfhack_flags.module then return end
local args={...}
if not args[1] then print('Usage : tradfr-recettes verifier | tradfr-recettes reparer'); return end
if args[1] and args[1]~='verifier' and args[1]~='reparer' then
 qerror('Usage : tradfr-recettes verifier | tradfr-recettes reparer')
end
if not dfhack.isMapLoaded() or not dfhack.world.isFortressMode() then qerror('Ouvrez une forteresse.') end
local civ=df.historical_entity.find(df.global.plotinfo.civ_id)
if not civ or not civ.entity_raw then qerror('Civilisation introuvable.') end
local definitions=df.global.world.raws.itemdefs.tools
local missing=args[1]=='reparer' and restaurer(civ,definitions) or examiner(civ,definitions)
for _,item in ipairs(missing) do print((args[1]=='reparer' and 'Recette r‚tablie : ' or 'Recette absente : ')..item.id) end
print(('%d recette(s) %s.'):format(#missing,args[1]=='reparer' and 'r‚tablie(s)' or 'absente(s)'))
