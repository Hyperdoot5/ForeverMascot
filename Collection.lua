-- Additional collections are separate from generated Art.lua, so rebuilding legacy art preserves them.
local _, ns = ...
for _, skin in ipairs(ns.SKINS) do skin.collection = "Classic" end
local function add(key, title, group, sprite, species, creature)
    ns.SKINS[#ns.SKINS + 1] = { key = key, title = title, collection = group, sprite = sprite,
        species = species, creature = creature, bead = { 100, 32 }, mark = { 146, 24 },
        head = { 100, 48, 0 }, earl = { 60, 96 }, earr = { 140, 96 } }
end
-- Staged candidate: the original collection is enabled only after all five TGA assets pass preflight.
local ORIGINAL_ART_READY = true
if ORIGINAL_ART_READY then
add("cinderclaw", "Cinderclaw", "Original creatures", true)
add("ashfang", "Ashfang", "Original creatures", true)
add("scrapwing", "Scrapwing", "Original creatures", true)
add("wisp", "Wisp", "Original creatures", true)
add("bristle", "Bristle", "Original creatures", true)
-- Hand-aligned attachment points on the generated sprites (200x200 logical canvas).
local anchors = {
    cinderclaw = {{122,42,0},{132,65},{65,127}},
    ashfang = {{137,41,0},{145,71},{67,132}},
    scrapwing = {{121,37,0},{133,46},{66,125}},
    wisp = {{104,77,0},{112,96},{80,130}},
    bristle = {{118,45,0},{134,79},{62,124}},
}
for _, skin in ipairs(ns.SKINS) do
    local anchor = anchors[skin.key]
    if anchor then skin.head, skin.face, skin.pack = anchor[1], anchor[2], anchor[3] end
end
end
-- Verified Forever species and creature IDs. Resolve display information from the client itself,
-- never from website image filenames. No copyrighted game media is packaged.
add("azurky", "Azurky", "Azeroth companions", nil, 5179, 275487)
add("azurewhelpling", "Azure Whelpling", "Azeroth companions", nil, 57, 7547)
add("prairiewolfpup", "Prairie Wolf Pup", "Azeroth companions", nil, 5121, 268707)
add("eagleowl", "Eagle Owl", "Azeroth companions", nil, 5158, 7556)
add("spectralbearcub", "Spectral Bear Cub", "Azeroth companions", nil, 5122, 268840)
add("babycrocolisk", "Baby Crocolisk", "Azeroth companions", nil, 5162, 273391)
ns.COLLECTIONS = ORIGINAL_ART_READY and { "Classic", "Original creatures", "Azeroth companions" } or { "Classic", "Azeroth companions" }
-- Forever client UiMap/Map records (build 1.60.1.71542); do not confuse the two ID namespaces.
-- Azurky uses Westfall as a whole: the coastal clue is thematic, not an unverified coordinate test.
ns.DISCOVERIES = {
    azurewhelpling = { map = 1452, clue = "Where snowy pines shelter blue dragons." },
    prairiewolfpup = { map = 1413, clue = "Across wide golden savannas." },
    azurky = { map = 1436, clue = "Where golden fields meet the sea." },
    ashfang = { instance = 33, clue = "Inside a haunted keep of wolves." },
    scrapwing = { instance = 90, clue = "Inside the lost city of gears." },
    bristle = { map = 1411, clue = "Among red rocks and dusty boar trails." },
}
ns.DISCOVERY_ORDER = { "azurewhelpling", "prairiewolfpup", "azurky", "ashfang", "scrapwing", "bristle" }



-- Verified Forever species/NPC records; clues intentionally describe the theme, not exact coordinates.
-- Zone IDs are UiMapID; instance IDs identify physical dungeon maps. No purchases or in-game acquisition required.
local more = {
    {"anconachicken","Ancona Chicken",52,7394,{map=1441,clue="Among towering stone needles."}},
    {"arctichare","Arctic Hare",4180,7559,{map=1426,clue="Snowy farms beneath the mountain capital."}},
    {"blackkingsnake","Black Kingsnake",75,7565,{map=1454,clue="A red-stone city of warriors."}},
    {"blacktabby","Black Tabby",42,7383,{map=1416,clue="High mountain ruins and lonely roads."}},
    {"bombay","Bombay",40,7385,{map=1429,clue="Among farms and friendly woodland homes."}},
    {"browngroundsquirrel","Brown Ground Squirrel",5154,271979,{map=1456,clue="A city high on grassy bluffs."}},
    {"brownrabbit","Brown Rabbit",5157,271993,{map=1426,clue="A ranch tucked amid snowy hills."}},
    {"condorhatchling","Condor Hatchling",5167,273956,{map=1432,clue="A great loch ringed by mountains."}},
    {"excitableslime","Excitable Slime",5075,266735,{map=1458,clue="Green canals below a ruined capital."}},
    {"cockatiel","Cockatiel",47,7390,{map=1434,clue="A tropical port of pirates and palms."}},
    {"corruptedkitten","Corrupted Kitten",5006,9936,{map=2482,clue="A sacred mountain haunted by corruption."}},
    {"crimsonwhelpling","Crimson Whelpling",58,7544,{map=1437,clue="Marshes where red dragons lurk."}},
    {"darkwhelpling","Dark Whelpling",56,7543,{maps={[1418]=true,[1445]=true},clue="Dry dragon ravines or murky southern marshes."}},
    {"disgustingoozeling","Disgusting Oozeling",114,15429,{maps={[1448]=true,[1449]=true,[1423]=true},clue="Blighted woods, a primordial crater or plagued lands."}},
    {"emeraldwhelpling","Emerald Whelpling",59,7545,{map=1435,clue="A swamp sheltered by green dragons."}},
    {"greenwingmacaw","Green Wing Macaw",50,7387,{instance=36,clue="Inside a pirate ship hidden in the mines."}},
    {"hyacinthmacaw","Hyacinth Macaw",49,7391,{map=1434,clue="In a jungle of pirates and parrots."}},
    {"minfernal","Minfernal",5174,274412,{map=1448,clue="Where tainted forests hide infernals."}},
    {"minimule","Minimule",5176,274947,{map=1433,clue="A supply route between red mountain ridges."}},
    {"crimsonsnake","Crimson Snake",78,7567,{map=1454,clue="A serpent vendor in a red-stone city."}},
    {"greathornedowl","Great Horned Owl",68,7553,{map=1457,clue="Moonlit halls among a great world tree."}},
    {"jungleboa","Jungle Boa",5153,271915,{map=1454,clue="A winding path through an orcish city."}},
    {"mechanicalchicken","Mechanical Chicken",83,8376,{map=1434,clue="A rescued mechanical bird finds a tropical port."}},
    {"mechanicalsquirrel","Mechanical Squirrel",39,2671,{instance=90,clue="Inside a lost city full of ingenious machinery."}},
    {"lilsmoky","Lil' Smoky",86,9657,{instance=90,clue="Inside a gnome city of smoke and gears."}},
    {"senegal","Senegal",51,7389,{map=1434,clue="A colorful parrot near a tropical harbor."}},
    {"siamese","Siamese",44,7380,{instance=36,clue="Inside the mines where Cookie once cooked."}},
    {"smolderwebhatchling","Smolderweb Hatchling",90,10598,{instance=229,clue="Inside a mountain spire filled with webs."}},
    {"snowshoerabbit","Snowshoe Rabbit",72,7560,{map=1426,clue="Follow snowy tracks near dwarven ranches."}},
    {"spritedarterhatchling","Sprite Darter Hatchling",87,9662,{maps={[1444]=true,[1425]=true},clue="Lush ancient woods or wild green highlands."}},
    {"tinywalkingbomb","Tiny Walking Bomb",85,9656,{instance=90,clue="Inside a dangerous underground workshop."}},
    {"tranquilmechanicalyeti","Tranquil Mechanical Yeti",116,15699,{map=1452,clue="A snowy land famous for yetis and inventions."}},
    {"treefrog","Tree Frog",65,7549,{maps={[1412]=true,[1429]=true},clue="The fair's grassy fields, even when the tents are gone."}},
    {"whitekitten","White Kitten",46,7386,{map=1453,clue="A stone city with canals and a wandering kitten."}},
    {"plaguedcockroach","Plagued Cockroach",5151,271913,{map=1458,clue="In canals beneath the ruined northern city."}},
    {"weevilknievel","Weevil K. Neevil",5136,271636,{map=1435,clue="Little insect friends among the southern swamps."}},
    {"tallstriderhatchling","Tallstrider Hatchling",5172,274334,{map=1439,clue="A misty coast where tallstriders roam."}},
    {"spawnofgrubthor","Spawn of Grubthor",5183,276331,{map=1451,clue="A vast insect-haunted desert."}},
    {"wiltedlashling","Wilted Lashling",5202,249702,{instance=2974,clue="Inside a demonic hold where hungry plants grow."}},
    {"worgpup","Worg Pup",89,10259,{instance=229,clue="Inside the black mountain's worg-filled spire."}},
    {"bronzewhelpling","Bronze Whelpling",1563,7546,{map=2548,clue="A shady trading port in the riverlands."}},
    {"hippogryphhatchling","Hippogryph Hatchling",130,17255,{map=2548,clue="A curious auction at a hidden riverside port."}},
    {"flowerylashling","Flowery Lashling",5203,249700,{map=2548,clue="A flowering oddity from a riverside market."}},
}
for _, row in ipairs(more) do
    add(row[1],row[2],"Azeroth companions",nil,row[3],row[4])
    ns.SKINS[#ns.SKINS].expanded=true
    ns.DISCOVERIES[row[1]]=row[5]
    ns.DISCOVERY_ORDER[#ns.DISCOVERY_ORDER+1]=row[1]
end
-- Zephras client-derived identical-model/colour comparison: Musical Gustjumper shares Tree Frog look.
ns.CURATED_ALIASES = { [259842] = "treefrog" }

-- Labels only: verified installed UiMap records, never location/discovery evidence.
local mapLabels={
 [1411]="Durotar",[1412]="Mulgore",[1413]="The Barrens",[1416]="Alterac Mountains",[1418]="Badlands",
 [1423]="Eastern Plaguelands",[1425]="The Hinterlands",[1426]="Dun Morogh",[1429]="Elwynn Forest",
 [1432]="Loch Modan",[1433]="Redridge Mountains",[1434]="Stranglethorn Vale",[1435]="Swamp of Sorrows",
 [1436]="Westfall",[1437]="Wetlands",[1439]="Darkshore",[1441]="Thousand Needles",[1444]="Feralas",
 [1445]="Dustwallow Marsh",[1448]="Felwood",[1449]="Un'Goro Crater",[1451]="Silithus",[1452]="Winterspring",
 [1453]="Stormwind City",[1454]="Orgrimmar",[1456]="Thunder Bluff",[1457]="Darnassus",[1458]="Undercity",
 [2482]="Mount Hyjal",[2548]="Riverglades",
}
local instanceLabels={[33]="Shadowfang Keep",[36]="The Deadmines",[90]="Gnomeregan",[229]="Blackrock Spire",[2974]="Blackmaw Hold"}
local function locationLabel(kind,id)
    if kind=="map" then
        if C_Map and type(C_Map.GetMapInfo)=="function" then
            local ok,info=pcall(C_Map.GetMapInfo,id)
            if ok and ns.Readable(info) and type(info)=="table" and ns.Readable(info.mapID) and info.mapID==id
                and ns.Readable(info.name) and type(info.name)=="string" and info.name~="" then return info.name end
        end
        return mapLabels[id] or ("Zone map "..id)
    end
    return instanceLabels[id] or ("Instance "..id)
end
function ns.CatalogueLocationLabel(key)
    if key=="all" then return "Any location" end
    if key=="here" then return "Your location" end
    local kind,id=key:match("^(%a+):(%d+)$")
    return kind and locationLabel(kind,tonumber(id)) or "Unknown location"
end
function ns.CatalogueLocations()
    local set={}
    for _,d in pairs(ns.DISCOVERIES) do
        if d.map then set["map:"..d.map]=true end
        if d.maps then for id in pairs(d.maps) do set["map:"..id]=true end end
        if d.instance then set["instance:"..d.instance]=true end
    end
    local list={}
    for key in pairs(set) do list[#list+1]={key=key,title=ns.CatalogueLocationLabel(key)} end
    table.sort(list,function(a,b) return a.title<b.title end)
    return list
end
function ns.CatalogueLocationMatches(skinKey,filter,current,currentKind)
    if filter=="all" then return true end
    local exact=filter=="here" and current or filter
    if not exact or exact=="here" then return false end
    local d=ns.DISCOVERIES[skinKey]
    if not d then return false end
    local kind,id=exact:match("^(%a+):(%d+)$");id=tonumber(id)
    if not id then return false end
    if kind=="map" then return d.map==id or d.maps and d.maps[id]==true or false end
    if kind=="instance" then return d.instance==id and (filter~="here" or not d.instanceKind or d.instanceKind==currentKind) end
    return false
end
function ns.CatalogueSkinLocations(skinKey)
    local d=ns.DISCOVERIES[skinKey]
    if not d then return "No location requirement" end
    local names={}
    if d.map then names[#names+1]=locationLabel("map",d.map) end
    if d.maps then for id in pairs(d.maps) do names[#names+1]=locationLabel("map",id) end end
    if d.instance then names[#names+1]=locationLabel("instance",d.instance) end
    table.sort(names);return table.concat(names," / ")
end
