-- Saved settings, levels, looks, and which pose and words the mascot shows right now.
-- The mascot only watches and draws: it never moves the character, casts, clicks or writes in chat.
local _, ns = ...

ns.SIZES = { { "Small", 128 }, { "Medium", 192 }, { "Large", 264 } }
ns.SIZE_MIN, ns.SIZE_MAX, ns.SIZE_DEFAULT = 60, 360, 192
function ns.ClampSize(value)
    if type(value) ~= "number" or value ~= value then return ns.SIZE_DEFAULT end
    return math.floor(math.max(ns.SIZE_MIN, math.min(value, ns.SIZE_MAX)) + .5)
end

local function boundedNumber(value,min,max,default)
    if type(value)~="number" or value~=value then return default end
    return math.floor(math.max(min,math.min(value,max))+.5)
end
ns.STROLL_INTERVAL_MIN,ns.STROLL_INTERVAL_MAX=30,900
ns.STROLL_RADIUS_MIN,ns.STROLL_RADIUS_MAX=60,500
ns.STROLL_SPEED_MIN,ns.STROLL_SPEED_MAX,ns.STROLL_SPEED_DEFAULT,ns.STROLL_SPEED_STEP=15,120,45,5
local function strollSpeed(v)
    return math.floor(boundedNumber(v,ns.STROLL_SPEED_MIN,ns.STROLL_SPEED_MAX,ns.STROLL_SPEED_DEFAULT)/ns.STROLL_SPEED_STEP+.5)*ns.STROLL_SPEED_STEP
end
ns.MASCOT_LAYERS={{key="BACKGROUND",title="Background"},{key="LOW",title="Low"},{key="MEDIUM",title="Medium (default)"},{key="HIGH",title="High"}}
local function validLayer(v)
    for _,layer in ipairs(ns.MASCOT_LAYERS) do if v==layer.key then return true end end
    return false
end
ns.STROLL_AREAS={{key="bottom",title="Bottom route"},{key="near",title="Around home"},{key="custom",title="Custom rectangle"},{key="route",title="Custom route"}}
local boundsKeys={strollLeft=true,strollRight=true,strollBottom=true,strollTop=true}
local function validArea(v) return v=="bottom" or v=="near" or v=="custom" or v=="route" end
ns.MAX_ROUTE_POINTS=24
function ns.FiniteRouteCoordinate(v)
    return type(v)=="number" and v==v and v~=math.huge and v~=-math.huge
end
function ns.CleanStrollRoute(raw)
    local points={}
    if type(raw)~="table" then return points end
    for i=1,ns.MAX_ROUTE_POINTS do
        local p=raw[i]
        if p==nil then break end
        if type(p)=="table" and ns.FiniteRouteCoordinate(p.x) and ns.FiniteRouteCoordinate(p.y) then
            points[#points+1]={x=math.max(0,math.min(1,p.x)),y=math.max(0,math.min(1,p.y))}
        end
    end
    return points
end
local function initStroll(db)
    db.strollInterval=boundedNumber(db.strollInterval,30,900,270)
    db.strollRadius=boundedNumber(db.strollRadius,60,500,180)
    db.strollSpeed=strollSpeed(db.strollSpeed)
    if not validLayer(db.mascotLayer) then db.mascotLayer="MEDIUM" end
    if not validArea(db.strollArea) then db.strollArea="bottom" end
    db.strollRoute=ns.CleanStrollRoute(db.strollRoute)
    for key in pairs(boundsKeys) do db[key]=boundedNumber(db[key],0,100,(key=="strollRight" or key=="strollTop") and 100 or 0) end
    if db.strollRight-db.strollLeft<5 then db.strollLeft,db.strollRight=0,100 end
    if db.strollTop-db.strollBottom<5 then db.strollBottom,db.strollTop=0,100 end
end
local DEFAULTS = {
    size = ns.SIZE_DEFAULT, hidden = false, locked = false, bubbles = true, lootQuality = 2, still = false,
    skin = "nib", color = "own", hat = "none", perch = "free", combat = "fade", xp = 0,
    -- What it reacts to.
    big = true, loot = true, adventure = true, death = true, afk = true, nudges = true, emotes = true, cozy = true,
    strolls = true, strollInterval = 270, strollArea = "bottom", strollRadius = 180, strollPerched = false,
    strollLeft = 0, strollRight = 100, strollBottom = 0, strollTop = 100,
    strollSpeed = ns.STROLL_SPEED_DEFAULT, mascotLayer = "MEDIUM",
    friends = true, nickname = "", personality = "classic", activities = true, social = false, journalEnabled = true,
    mascotMode = "progression",
    soundEnabled=false, soundPet=true, soundWake=true, soundDiscovery=true, soundLevel=true,
}

ns.PERSONALITIES = {
    { key = "classic", title = "Classic", low = 30, high = 70, description = "Idle hop or yawn every 30-70 seconds." },
    { key = "lively", title = "Lively", low = 20, high = 45, description = "More frequent idle hops or yawns: 20-45 seconds." },
    { key = "calm", title = "Calm", low = 70, high = 120, description = "More occasional idle hops or yawns: 70-120 seconds." },
}
ns.ADVENTURES = { level = "Level up", quest = "Quest", zone = "New place", achievement = "Achievement",
    boss = "Boss victory", fishing = "Fishing", craft = "Crafting", mount = "Mount", dungeon = "Dungeon", recovery = "Recovered", discovery = "Mascot discovered", historical = "Past discovery credited" }
ns.REWARDS = {
    travelpin = { title = "Explorer's star", requirement = "10 new places", event = "zone", count = 10 },
    championpin = { title = "Champion's pin", requirement = "5 boss victories or level 13", event = "boss", count = 5, level = 13 },
}
local REWARD_ORDER = { "travelpin", "championpin" }
-- Only these choices can be character-specific. Progress, journal, position, size and behavior are shared.
local APPEARANCE = { skin = true, color = true, hat = true, nickname = true, personality = true }
local characterKey, characterAlias
ns.profileRevision = 0

local function readableString(value)
    if type(value) ~= "string" or (issecretvalue and issecretvalue(value)) then return nil end
    return value ~= "" and value or nil
end
local function callIdentity(fn, unit)
    if type(fn) ~= "function" then return nil end
    local ok, a, b
    if unit then ok, a, b = pcall(fn, unit) else ok, a, b = pcall(fn) end
    if ok then return a, b end
end
local function identity()
    -- Full readable player GUID is stable and contains the realm ID. When unavailable,
    -- require the full name AND readable realm (UnitFullName, normalized name, then realm name).
    local guid = readableString(callIdentity(UnitGUID, "player"))
    local guidKey = guid and guid:match("^Player%-%d+%-%x+$") and ("guid:" .. guid:lower()) or nil
    local name, realm = callIdentity(UnitFullName, "player")
    name, realm = readableString(name), readableString(realm)
    if not realm then realm = readableString(callIdentity(GetNormalizedRealmName)) end
    if not realm then realm = readableString(callIdentity(GetRealmName)) end
    local alias
    if name and realm then
        name, realm = name:lower(), realm:gsub("%s", ""):lower()
        if realm ~= "" then alias = "name:" .. #name .. ":" .. name .. ":" .. realm end
    end
    return guidKey, alias
end
-- Names belong to a mascot key, not a skin selection shared across all mascots.
-- Retain the legacy nickname field as a mirror of the currently selected key for migration.
local function nicknameKey(key)
    if type(key)~="string" then return nil end
    local skin=ns.Skin(key)
    if skin then return skin.duplicateOf or key end
    if ns.IsCustomKey(key) then return key end -- retain a name even when a pack is unavailable
end
local function nameMapCopy(from)
    local result={}
    if type(from)~="table" then return result end
    for k,v in pairs(from) do
        local key=nicknameKey(k)
        if key and key==k then
            local name=ns.CleanName(v)
            if name~="" then result[key]=name end
        end
    end
    -- Canonical keys win when an obsolete alias and its canonical key both have a name.
    for k,v in pairs(from) do
        local key=nicknameKey(k)
        if key and not result[key] then
            local name=ns.CleanName(v)
            if name~="" then result[key]=name end
        end
    end
    return result
end
local function syncNickname(profile)
    local key=nicknameKey(profile.skin)
    profile.nickname=key and profile.nicknames[key] or ""
end
local function initNicknames(profile)
    local hadMap=type(profile.nicknames)=="table"
    local old=ns.CleanName(profile.nickname)
    profile.nicknames=nameMapCopy(profile.nicknames)
    local key=nicknameKey(profile.skin)
    if not hadMap and key and old~="" then profile.nicknames[key]=old end
    syncNickname(profile)
end
local function appearanceCopy(from)
    local result = {}
    for key in pairs(APPEARANCE) do
        local value = from[key]
        result[key] = type(value) == "string" and value or DEFAULTS[key]
    end
    if not ns.Skin(result.skin) and not ns.IsCustomKey(result.skin) then result.skin = "nib" end
    if not ns.Color(result.color) then result.color = "own" end
    if not ns.CanChoose(result.hat) then result.hat = "none" end
    if type(from.freeSkin)=="string" and (ns.Skin(from.freeSkin) or ns.IsCustomKey(from.freeSkin)) then
        result.freeSkin=from.freeSkin
    end
    result.nicknames=nameMapCopy(from.nicknames)
    if type(from.nicknames)~="table" then
        local name,key=ns.CleanName(from.nickname),nicknameKey(result.skin)
        if key and name~="" then result.nicknames[key]=name end
    end
    syncNickname(result)
    local valid
    for _, choice in ipairs(ns.PERSONALITIES) do if choice.key == result.personality then valid = true end end
    if not valid then result.personality = "classic" end
    return result
end
local function selectedProfile()
    local p = characterKey and ns.db.characterProfiles[characterKey]
    if type(p) == "table" and p.enabled == true then return p end
end
function ns.MascotMode()
    return ns.db and ns.db.mascotMode=="free" and "free" or "progression"
end
function ns.Get(key)
    local p = APPEARANCE[key] and selectedProfile()
    if key=="skin" and ns.MascotMode()=="free" then
        local profile=p or ns.db
        local skin=ns.Skin(profile.freeSkin)
        local free=skin and (skin.duplicateOf or skin.key)
        if free and ns.CanSelectSkin(free) then return free end
        local earned=ns.Skin(profile.skin)
        local fallback=earned and (earned.duplicateOf or earned.key)
        return fallback and ns.Unlocked("skin",fallback) and fallback or "nib"
    end
    if key=="nickname" then
        local profile=p or ns.db
        local keyForName=nicknameKey(ns.Get("skin"))
        return keyForName and profile.nicknames and profile.nicknames[keyForName] or ""
    end
    if p then return type(p[key]) == "string" and p[key] or DEFAULTS[key] end
    return ns.db[key]
end
function ns.CharacterAppearanceAvailable() return characterKey ~= nil end
function ns.CharacterAppearanceEnabled() return selectedProfile() ~= nil end
local function appearanceChanged()
    ns.profileRevision = ns.profileRevision + 1
    if ns.ResetFidget then ns.ResetFidget() end
    if ns.Restage then ns.Restage() end
    if ns.ShareLook then ns.ShareLook() end
end
function ns.ResolveCharacter()
    -- Retain a previously proven identity for this login through temporary unavailable reads.
    if characterKey then return end
    local guidKey, alias = identity()
    local aliases, profiles = ns.db.characterAliases, ns.db.characterProfiles
    characterAlias = alias
    if guidKey then
        characterKey = guidKey
        if alias and aliases[alias] ~= false then
            if type(aliases[alias]) == "string" and aliases[alias] ~= guidKey then
                aliases[alias] = false -- reused name is ambiguous without a readable GUID
            elseif type(profiles[guidKey]) == "table" or type(profiles[alias]) == "table" then
                if type(profiles[guidKey]) ~= "table" and type(profiles[alias]) == "table" and aliases[alias] == nil then
                    local from = profiles[alias]
                    local copy = appearanceCopy(from)
                    copy.enabled = from.enabled == true
                    profiles[guidKey] = copy -- retain original fallback profile
                end
                aliases[alias] = guidKey
            end
        end
    elseif alias and aliases[alias] ~= false then
        local known = aliases[alias]
        characterKey = type(known) == "string" and known:match("^guid:player%-%d+%-%x+$") and known or alias
    end
    if characterKey then
        local p = profiles[characterKey]
        if type(p) == "table" then
            for key in pairs(APPEARANCE) do if type(p[key]) ~= "string" then p[key] = ns.db[key] end end
            if not ns.Skin(p.skin) and not ns.IsCustomKey(p.skin) then p.skin = "nib" end
            if not ns.Color(p.color) then p.color = "own" end
            if not ns.CanChoose(p.hat) then p.hat = "none" end
            initNicknames(p)
            local valid
            for _, choice in ipairs(ns.PERSONALITIES) do if choice.key == p.personality then valid = true end end
            if not valid then p.personality = "classic" end
        end
        -- During initial setup the stage does not yet exist; the stage reads this profile
        -- when created. A late identity recovery refreshes the already created stage.
        if ns.stage then appearanceChanged() end
    end
end
function ns.SetCharacterAppearance(enabled)
    if not characterKey then ns.Print("Character identity unavailable; using account appearance."); return false end
    local profiles = ns.db.characterProfiles
    local p = profiles[characterKey]
    if type(p) ~= "table" then
        if not enabled then return true end
        p = appearanceCopy(ns.db)
        profiles[characterKey] = p
    end
    p.enabled = enabled and true or false
    if characterAlias and characterKey:match("^guid:") and ns.db.characterAliases[characterAlias] ~= false then
        local old = ns.db.characterAliases[characterAlias]
        if old and old ~= characterKey then ns.db.characterAliases[characterAlias] = false
        else ns.db.characterAliases[characterAlias] = characterKey end
    end
    appearanceChanged()
    return true
end
function ns.CopyAccountAppearance()
    local p = selectedProfile()
    if not p then return false end
    local copied=appearanceCopy(ns.db)
    p.freeSkin=copied.freeSkin
    for key, value in pairs(copied) do p[key] = value end
    appearanceChanged()
    return true
end

function ns.CleanName(name)
    if type(name) ~= "string" then return "" end
    name = name:gsub("[%c|]", ""):match("^%s*(.-)%s*$")
    if #name > 24 then
        local at = 25
        while at > 1 and name:byte(at) and name:byte(at) >= 128 and name:byte(at) < 192 do at = at - 1 end
        name = name:sub(1, at - 1)
    end
    return name
end
local function initJournal(db)
    local old = type(db.journal) == "table" and db.journal or {}
    db.journal = {}
    for i = math.max(1, #old - 99), #old do
        local e = old[i]
        if type(e) == "table" and ns.ADVENTURES[e.kind] and type(e.day) == "string"
            and e.day:match("^%d%d%d%d%-%d%d%-%d%d$") then
            local hasSkin=e.kind=="discovery" or e.kind=="historical"
            if (not hasSkin or ns.DISCOVERIES[e.skin]) and (e.kind~="historical" or ns.HISTORY_REASONS[e.reason]) then
                db.journal[#db.journal + 1] = { kind=e.kind, day=e.day, skin=hasSkin and e.skin or nil,
                    reason=e.kind=="historical" and e.reason or nil }
            end
        end
    end
    local totals = type(db.totals) == "table" and db.totals or {}
    db.totals = {}
    for kind in pairs(ns.ADVENTURES) do
        local n = totals[kind]
        db.totals[kind] = type(n) == "number" and math.min(1000000, math.max(0, math.floor(n))) or 0
    end
    local zones = 0
    for _, seen in pairs(db.zones) do if seen == true then zones = zones + 1 end end
    db.totals.zone = math.min(1000000, math.max(db.totals.zone, zones - 1))
    local earned = type(db.earned) == "table" and db.earned or {}
    db.earned = {}
    for key in pairs(ns.REWARDS) do db.earned[key] = earned[key] == true or nil end
    db.schema = 3
end
function ns.CheckRewards()
    if ns.MascotMode()=="free" then return end
    for key, reward in pairs(ns.REWARDS) do
        if ns.db.totals[reward.event] >= reward.count or (reward.level and ns.Level() >= reward.level) then
            ns.db.earned[key] = true
        end
    end
end
function ns.JournalTitle(entry)
    local skin = (entry.kind=="discovery" or entry.kind=="historical") and ns.Skin(entry.skin)
    if skin and entry.kind=="historical" then
        return "Past discovery credited: "..skin.title.." ("..(ns.HISTORY_REASONS[entry.reason] or "prior evidence")..")"
    end
    return skin and ("Discovered " .. skin.title) or ns.ADVENTURES[entry.kind]
end
function ns.Record(kind, skin, reason)
    if ns.MascotMode()=="free" then return end
    local hasSkin=kind=="discovery" or kind=="historical"
    if not ns.ADVENTURES[kind] or (hasSkin and not ns.DISCOVERIES[skin])
        or (kind=="historical" and not ns.HISTORY_REASONS[reason]) then return end
    local db = ns.db
    db.totals[kind] = math.min(1000000, db.totals[kind] + 1)
    if db.journalEnabled then
        local day = date("%Y-%m-%d")
        if type(day) == "string" and day:match("^%d%d%d%d%-%d%d%-%d%d$") then
            db.journal[#db.journal + 1] = { kind=kind, day=day, skin=hasSkin and skin or nil, reason=kind=="historical" and reason or nil }
            while #db.journal > 100 do table.remove(db.journal, 1) end
        end
    end
    ns.CheckRewards()
end
function ns.InitDB()
    if type(ForeverMascotDB) ~= "table" then ForeverMascotDB = {} end
    ns.db = ForeverMascotDB
    local db = ns.db
    ns.LoadCustomModels(db)
    for key, value in pairs(DEFAULTS) do
        if type(db[key]) ~= type(value) then db[key] = value end
    end
    if db.mascotMode~="progression" and db.mascotMode~="free" then db.mascotMode="progression" end
    if type(db.freeSkin)~="string" then db.freeSkin=nil end
    if not ns.CanChoose(db.hat) then db.hat = "none" end -- an extra from an older version
    db.size = ns.ClampSize(db.size)
    initStroll(db)
    ns.InitPlacements(db)
    db.xp = math.max(0, db.xp)
    if type(db.x) ~= "number" or type(db.y) ~= "number" then db.x, db.y = nil, nil end
    if type(db.zones) ~= "table" then db.zones = {} end
    initNicknames(db)
    local valid
    for _, p in ipairs(ns.PERSONALITIES) do if p.key == db.personality then valid = true end end
    if not valid then db.personality = "classic" end
    initJournal(db)
    ns.CheckRewards()
    if type(db.characterProfiles) ~= "table" then db.characterProfiles = {} end
    if type(db.characterAliases) ~= "table" then db.characterAliases = {} end
    -- Convert legacy nickname fields even on profiles that are not currently enabled.
    for _,profile in pairs(db.characterProfiles) do
        if type(profile)=="table" then
            if type(profile.skin)~="string" then profile.skin=db.skin end
            if type(profile.freeSkin)~="string" then profile.freeSkin=nil end
            initNicknames(profile)
        end
    end
    -- Migrate once before resolving character identity. Include inactive and fallback-name profiles.
    local old = type(db.discoveredMascots) == "table" and db.discoveredMascots or {}
    db.discoveredMascots = {}
    for key in pairs(ns.DISCOVERIES) do if old[key] == true then db.discoveredMascots[key] = true end end
    if db.discoveryMigration ~= 1 then
        local function keep(p)
            if type(p) == "table" and type(p.skin) == "string" and ns.DISCOVERIES[p.skin] then
                db.discoveredMascots[p.skin] = true
            end
        end
        keep(db)
        for _, p in pairs(db.characterProfiles) do keep(p) end
        db.discoveryMigration = 1
    end
    ns.InitHistory(db)
    ns.ResolveCharacter()
end

function ns.Print(words)
    print("|cffdc7853Forever Mascot:|r " .. words)
end

-- Values the game marks secret (chat and AFK during some fights) can't be compared by addons.
function ns.Readable(value)
    return value ~= nil and not (issecretvalue and issecretvalue(value))
end

-- ---------------------------------------------------------------- levels: they only unlock colours and hats

ns.MAX_LEVEL = 13
ns.UNLOCKS = { -- [level] = { kind, key }
    [2] = { "hat", "quest" }, [3] = { "color", "moss" }, [4] = { "hat", "fishing" }, [5] = { "color", "frost" },
    [6] = { "hat", "goggles" }, [7] = { "hat", "chef" }, [8] = { "color", "plum" }, [9] = { "hat", "wizard" },
    [10] = { "hat", "miner" }, [11] = { "hat", "backpack" }, [12] = { "hat", "pirate" }, [13] = { "hat", "hood" },
}

function ns.XPFor(level) return 25 * level * (level - 1) end

function ns.Level()
    local level = 1
    while level < ns.MAX_LEVEL and ns.db.xp >= ns.XPFor(level + 1) do level = level + 1 end
    return level
end

-- The level that unlocks something; 1 for what was never locked.
function ns.NeedsLevel(kind, key)
    for level, unlock in pairs(ns.UNLOCKS) do
        if unlock[1] == kind and unlock[2] == key then return level end
    end
    return 1
end

function ns.Unlocked(kind, key)
    if kind == "skin" then local s=ns.Skin(key);return s ~= nil and not s.duplicateOf and (not ns.DISCOVERIES[key] or ns.db.discoveredMascots[key] == true) end
    if kind == "hat" and ns.REWARDS[key] then return ns.db.earned[key] == true end
    return ns.Level() >= ns.NeedsLevel(kind, key)
end
-- Availability is separate from earned truth. Free never changes discoveredMascots.
function ns.CanSelectSkin(key)
    if ns.Unlocked("skin",key) then return true end
    local skin=ns.Skin(key)
    return ns.MascotMode()=="free" and skin~=nil and not skin.duplicateOf
        and skin.collection~="Custom Mascots" and ns.DISCOVERIES[key]~=nil
end
function ns.UnlockRequirement(kind, key)
    if kind == "skin" then return ns.DISCOVERIES[key] and ns.DISCOVERIES[key].clue or "" end
    if kind == "hat" and ns.REWARDS[key] then return ns.REWARDS[key].requirement end
    return ("level %d"):format(ns.NeedsLevel(kind, key))
end

local function find(list, key)
    for i, entry in ipairs(list) do if entry.key == key then return entry, i end end
end

function ns.Skin(key) return find(ns.SKINS, key) end
function ns.Color(key) return find(ns.COLORS, key) end

-- The hats to choose from, in the order they unlock.
ns.HAT_LIST = { { key = "none", title = "Nothing" } }
for level = 2, ns.MAX_LEVEL do
    local unlock = ns.UNLOCKS[level]
    if unlock[1] == "hat" then ns.HAT_LIST[#ns.HAT_LIST + 1] = { key = unlock[2], title = ns.HATS[unlock[2]].title } end
end

for _, key in ipairs(REWARD_ORDER) do ns.HAT_LIST[#ns.HAT_LIST + 1] = { key = key, title = ns.REWARDS[key].title } end
function ns.CanChoose(hat) return find(ns.HAT_LIST, hat) ~= nil end

function ns.UnlockTitle(level)
    local unlock = ns.UNLOCKS[level]
    if not unlock then return nil end
    if unlock[1] == "hat" then return ns.HATS[unlock[2]].title end
    return "the " .. ns.Color(unlock[2]).title .. " color"
end

local HOLIDAYS = { -- from, to (month and day), what it wears
    { 1215, 1231, "winter" }, { 101, 102, "winter" }, { 919, 919, "pirate" }, { 1018, 1101, "witch" },
}

function ns.HolidayHat()
    if not ns.db.cozy then return nil end
    local today = tonumber(date("%m%d"))
    for _, holiday in ipairs(HOLIDAYS) do
        if today >= holiday[1] and today <= holiday[2] then return holiday[3] end
    end
end

-- What it wears now: skin, colour, own hat, holiday hat. Anything unknown or still locked falls back.
function ns.Look()
    local skin, color, hat = ns.Get("skin"), ns.Get("color"), ns.Get("hat")
    local info = ns.Skin(skin); if info and info.duplicateOf then skin=info.duplicateOf end
    skin = ns.CanSelectSkin(skin) and skin or "nib"
    color = ns.Color(color) and ns.Unlocked("color", color) and color or "own"
    hat = ns.HATS[hat] and ns.Unlocked("hat", hat) and hat or nil
    if ns.IsNativeSkin(ns.Skin(skin)) then return skin, "own", nil, ns.HolidayHat() end -- native model keeps its appearance; seasonal badge is local
    return skin, color, hat, ns.HolidayHat()
end

function ns.MascotNickname(key)
    local profile=selectedProfile() or ns.db
    key=nicknameKey(key)
    return key and profile.nicknames and profile.nicknames[key] or ""
end
-- Readable label for selectors, local settings and menus; do not send names to party members.
function ns.MascotLabel(key)
    local skin=ns.Skin(key)
    if not skin then return "Missing custom mascot" end
    local nickname=ns.MascotNickname(key)
    return nickname~="" and nickname~=skin.title and (nickname.." ("..skin.title..")") or skin.title
end
function ns.Name()
    local key=ns.Look()
    local nickname=ns.MascotNickname(key)
    return nickname ~= "" and nickname or (ns.Skin(key) or ns.SKINS[1]).title
end

-- ---------------------------------------------------------------- what is going on

local COLORS = {
    happy = { 0.263, 0.710, 0.506 }, cheer = { 0.263, 0.710, 0.506 }, dance = { 0.263, 0.710, 0.506 },
    wave = { 0.263, 0.710, 0.506 }, love = { 0.91, 0.38, 0.48 }, wow = { 0.961, 0.647, 0.141 },
    asleep = { 0.604, 0.576, 0.549 }, dead = { 0.604, 0.576, 0.549 }, ghost = { 0.75, 0.9, 1 },
}
local CALM = { 0.914, 0.788, 0.643 }

-- life = nil, "dead" or "ghost". note = what it is reacting to; later = what it says after that.
ns.life, ns.afk, ns.dozing, ns.fighting, ns.note, ns.later = nil, false, false, false, nil, nil

-- note = { rank =, pose =, color =, title =, line =, seconds = }. A more important one isn't interrupted.
function ns.React(note)
    local now = GetTime()
    if ns.note and now < ns.note.ends and ns.note.rank > note.rank then return false end
    note.ends = now + note.seconds
    ns.note = note
    ns.Refresh()
    return true
end

function ns.Gain(xp,quiet)
    if ns.MascotMode()=="free" then return end
    local before = ns.Level()
    ns.db.xp = math.min(ns.db.xp + xp, ns.XPFor(ns.MAX_LEVEL))
    local level = ns.Level()
    ns.CheckRewards()
    if level == before then
        if ns.UpdateOptions then ns.UpdateOptions() end
        return
    end
    if not quiet and ns.PlayMascotSound then ns.PlayMascotSound("level") end
    local note = { kind = "grown", rank = 3, seconds = 7, pose = "happy", title = ("%s is level %d!"):format(ns.Name(), level),
        line = "Unlocked " .. ns.UnlockTitle(level) }
    if ns.note and GetTime() < ns.note.ends then ns.later = note else ns.React(note) end
end

-- Which pose, bead colour and words to show now.
function ns.Current()
    local note = ns.note
    if note and GetTime() >= note.ends then
        note, ns.note, ns.later = ns.later, ns.later, nil
        if note then note.ends = GetTime() + note.seconds end
    end
    local db = ns.db
    local pose = (note and note.preview and note.pose)
        or (db.death and ns.life)
        or (note and note.pose)
        or (db.afk and ns.afk and "asleep")
        or (ns.Walking and ns.Walking() and "walk")
        or (db.cozy and ns.dozing and "asleep")
        or "idle"
    return pose, note and note.pose == pose and note.color or COLORS[pose] or CALM, note
end

-- ---------------------------------------------------------------- changing settings

function ns.SetMascotMode(mode)
    if mode~="progression" and mode~="free" then return false end
    if ns.MascotMode()==mode then return true end
    if ns.CloseCataloguePreview then ns.CloseCataloguePreview() end
    if ns.CloseWardrobePreview then ns.CloseWardrobePreview() end
    if ns.CancelPastDiscoveryScan then ns.CancelPastDiscoveryScan() end
    if ns.CancelDiscoveryRetry then ns.CancelDiscoveryRetry() end
    ns.db.mascotMode=mode
    appearanceChanged()
    if mode=="free" then
        ns.Print("Free mode: choose curated mascots immediately. Earned XP and discoveries are paused.")
    else
        ns.Print("Progression mode restored. Showing "..ns.MascotLabel((ns.Look()))..". Earned progress is unchanged.")
    end
    if ns.UpdateOptions then ns.UpdateOptions() end
    return true
end

function ns.Set(key, value)
    if key=="mascotMode" then return ns.SetMascotMode(value) end
    if key=="soundEnabled" or key=="soundPet" or key=="soundWake" or key=="soundDiscovery" or key=="soundLevel" then
        if type(value)~="boolean" then return false end
        ns.db[key]=value
        if ns.SoundSettingChanged then ns.SoundSettingChanged(key,value) end
        if ns.UpdateOptions then ns.UpdateOptions() end
        return true
    end
    if key == "perch" and not ns.GetPlacement(value) then return false end
    if key=="strollInterval" then value=boundedNumber(value,30,900,270)
    elseif key=="strollRadius" then value=boundedNumber(value,60,500,180)
    elseif key=="strollSpeed" then value=strollSpeed(value)
    elseif key=="mascotLayer" and not validLayer(value) then return false
    elseif key=="strollArea" and not validArea(value) then return false
    elseif key=="strollRoute" then value=ns.CleanStrollRoute(value)
    elseif boundsKeys[key] then
        local opposite={strollLeft=ns.db.strollRight-5,strollRight=ns.db.strollLeft+5,strollBottom=ns.db.strollTop-5,strollTop=ns.db.strollBottom+5}
        value=boundedNumber(value,0,100,ns.db[key])
        if key=="strollLeft" or key=="strollBottom" then value=math.min(value,opposite[key]) else value=math.max(value,opposite[key]) end
    end
    if key == "size" then value = ns.ClampSize(value); if value == ns.db.size then return end end
    if key == "skin" and not ns.CanSelectSkin(value) then return false end
    local target = APPEARANCE[key] and selectedProfile() or ns.db
    if key=="nickname" then
        local skinKey=nicknameKey(ns.Get("skin"))
        if not skinKey then return false end
        value=ns.CleanName(value)
        target.nicknames=target.nicknames or {}
        target.nicknames[skinKey]=value~="" and value or nil
        syncNickname(target)
    elseif key=="skin" and ns.MascotMode()=="free" then
        target.freeSkin=value
    else
        target[key] = value
        if key=="skin" then syncNickname(target) end
    end
    if key == "personality" and ns.ResetFidget then ns.ResetFidget() end
    if key:sub(1,6)=="stroll" and ns.ResetStroll then ns.ResetStroll() end
    if ns.Restage then ns.Restage() end
    if (key == "skin" or key == "color" or key == "hat" or key == "friends") and ns.ShareLook then ns.ShareLook() end
end

function ns.SetHidden(hidden)
    if hidden and ns.StopMascotSound then ns.StopMascotSound() end
    ns.Set("hidden", hidden)
    if hidden then ns.Print("hidden. /mascot show brings it back.") end
end

function ns.SetLocked(locked)
    ns.Set("locked", locked)
    if locked then ns.Print("locked in place, and clicks go through. /mascot unlock undoes it.") end
end

function ns.ResetPlace()
    ns.db.x, ns.db.y, ns.db.perch, ns.db.hidden, ns.db.locked = nil, nil, "free", false, false
    ns.Restage()
end
