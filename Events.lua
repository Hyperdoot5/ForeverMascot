-- Turns what happens in the game into the mascot's reactions.
local _, ns = ...

-- ---------------------------------------------------------------- loot

-- "You receive loot: %s." as a search pattern, in the client's own language.
local function toPattern(format)
    local p = format:gsub("[%(%)%.%+%-%*%?%[%]%^%$%%]", "%%%0")
    p = p:gsub("%%%%%d%%%$[sd]", ".+"):gsub("%%%%[sd]", ".+")
    return "^" .. p .. "$"
end

local lootPatterns
local function isMyLoot(text)
    if not lootPatterns then
        lootPatterns = {}
        for _, format in ipairs({ LOOT_ITEM_SELF or false, LOOT_ITEM_SELF_MULTIPLE or false }) do
            if format then lootPatterns[#lootPatterns + 1] = toPattern(format) end
        end
    end
    for _, p in ipairs(lootPatterns) do if text:find(p) then return true end end
    return false
end

local function qualityOf(link)
    local quality = C_Item and C_Item.GetItemQualityByID and C_Item.GetItemQualityByID(link)
    if ns.Readable(quality) then return quality end
    return tonumber(link:match("|cnIQ(%d)")) -- newer links carry it in their colour
end

local function onLoot(text)
    if not (ns.db.loot and ns.Readable(text) and isMyLoot(text)) then return end
    local link, name = text:match("(|c.-|Hitem:.-|h%[(.-)%]|h|r)")
    if not link then return end
    local quality = qualityOf(link)
    if not quality or quality < ns.db.lootQuality then return end

    -- Several items at once: name the best one and count the rest.
    local old, more = ns.note, 0
    if old and old.kind == "loot" and GetTime() < old.ends then
        more = old.more + 1
        if old.quality > quality then name, quality = old.name, old.quality end
    end
    local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
    ns.React({
        kind = "loot", rank = 2, seconds = 5, pose = "wow",
        name = name, quality = quality, more = more,
        color = c and { c.r, c.g, c.b },
        title = quality >= 4 and "WOW!" or quality == 3 and "Ooh, shiny!" or "Ooh!",
        line = more > 0 and ("%s and %d more"):format(name, more) or name,
    })
end

-- ---------------------------------------------------------------- big moments and adventures

local function onLevel(level)
    ns.Record("level")
    if ns.db.big then
        ns.React({ kind = "level", rank = 3, seconds = 7, pose = "happy",
            title = ns.Readable(level) and ("Level %d!"):format(level) or "Level up!", line = "Look at you go!" })
    end
    ns.Gain(50)
end

local function onAchievement(id, already)
    if not ns.Readable(already) and already ~= nil then return end
    if already then return end
    ns.Record("achievement")
    if ns.db.big then
        local ok, _, name = pcall(GetAchievementInfo or error, id)
        ns.React({ kind = "achievement", rank = 3, seconds = 6, pose = "happy", title = "Achievement!",
            line = ok and ns.Readable(name) and name or nil })
    end
    ns.Gain(25)
end

local function onEncounter(_, name, _, _, success)
    if not ns.Readable(success) or success ~= 1 then return end
    ns.Record("boss")
    if ns.ShareAction then ns.ShareAction("boss") end
    if ns.db.big then
        ns.React({ kind = "boss", rank = 3, seconds = 6, pose = "happy", title = "We did it!",
            line = ns.Readable(name) and name .. " is down." or nil })
    end
    ns.Gain(30)
end

local function onQuest()
    ns.Record("quest")
    if ns.db.adventure then
        ns.figure:HandIn()
        ns.React({ kind = "quest", rank = 1, seconds = 3, pose = "cheer", title = "Quest done!" })
    end
    ns.Gain(10)
end

-- Read actual player map/instance IDs. Never infer a discovery from a UI-selected map,
-- untyped name, historic text-only exploration, or an unavailable/secret value.
local function currentDiscoveryLocation()
    local ok, _, kind, _, _, _, _, _, instance = pcall(GetInstanceInfo)
    if not ok or type(kind) ~= "string" or (issecretvalue and issecretvalue(kind)) then return end
    local map
    if kind == "none" and C_Map and type(C_Map.GetBestMapForUnit) == "function" then
        local valid, value = pcall(C_Map.GetBestMapForUnit, "player")
        if valid and type(value) == "number" and not (issecretvalue and issecretvalue(value)) then map = value end
    end
    if type(instance) ~= "number" or (issecretvalue and issecretvalue(instance)) then instance = nil end
    return kind,map,instance
end
function ns.CurrentCatalogueLocation()
    local kind,map,instance=currentDiscoveryLocation()
    if kind=="none" and map and map>0 and map==math.floor(map) then return "map:"..map,kind end
    if (kind=="party" or kind=="raid") and instance and instance>0 and instance==math.floor(instance) then return "instance:"..instance,kind end
    return nil
end
local function discover(quiet)
    if ns.MascotMode()=="free" then return end
    local kind,map,instance=currentDiscoveryLocation()
    if not kind then return end
    ns.RememberDiscoveryLocation(kind=="none" and map or nil,(kind=="party" or kind=="raid") and instance or nil)
    local found={}
    for _, key in ipairs(ns.DISCOVERY_ORDER) do
        local d = ns.DISCOVERIES[key]
        if not ns.Skin(key).duplicateOf and not ns.db.discoveredMascots[key] and ((kind == "none" and map and (d.map == map or d.maps and d.maps[map]))
            or ((kind == "party" or kind == "raid") and instance and d.instance == instance and (not d.instanceKind or d.instanceKind == kind))) then
            ns.db.discoveredMascots[key] = true
            ns.Record("discovery", key)
            found[#found+1]=ns.Skin(key).title
        end
    end
    if #found>0 then
        if not quiet and ns.PlayMascotSound then ns.PlayMascotSound("discovery") end
        ns.Print("Mascot discovered: "..table.concat(found,", ").."! Available for all your characters.")
        if ns.UpdateOptions then ns.UpdateOptions() end
    end
end
local discoveryRevision = 0
function ns.CancelDiscoveryRetry() discoveryRevision=discoveryRevision+1 end
local function checkDiscovery(quiet)
    discoveryRevision = discoveryRevision + 1
    if ns.MascotMode()=="free" then return end
    local revision = discoveryRevision
    discover(quiet==true)
    -- Map APIs may briefly lag PLAYER_ENTERING_WORLD or zone-change events; bounded retries only.
    for _, delay in ipairs({ .8, 2.5 }) do
        C_Timer.After(delay, function() if revision == discoveryRevision then discover(quiet==true) end end)
    end
end

-- The first visit since the addon was installed counts as new.
local function onZone(quiet)
    checkDiscovery(quiet)
    if ns.MascotMode()=="free" then return end
    local zone = GetRealZoneText()
    if not ns.Readable(zone) or type(zone) ~= "string" or zone == "" or ns.db.zones[zone] then return end
    local first = next(ns.db.zones) == nil
    ns.db.zones[zone] = true
    if first then return end -- where you were when you installed it
    ns.Record("zone")
    if ns.db.adventure then
        ns.React({ kind = "zone", rank = 2, seconds = 5, pose = "wow", title = "A new place!", line = zone })
    end
    ns.Gain(15,quiet==true)
end

-- ---------------------------------------------------------------- death and AFK

local function lifeNow()
    if UnitIsGhost("player") then return "ghost" end
    if UnitIsDeadOrGhost("player") then return "dead" end
    return nil
end

-- quiet: after a loading screen, where nothing just happened.
local function checkLife(quiet)
    local before = ns.life
    ns.life = lifeNow()
    if ns.life == before then return end
    if ns.db.death and not quiet then
        if ns.life == "dead" then
            ns.React({ kind = "death", rank = 4, seconds = 6, title = "Ouch.", line = "We'll get them next time." })
        elseif ns.life == "ghost" then
            ns.React({ kind = "death", rank = 4, seconds = 6, title = "Boo.", line = "Let's go find your body." })
        else
            ns.React({ kind = "death", rank = 4, seconds = 4, title = "Back on our feet!" })
        end
    end
    ns.Refresh()
end

local function setAFK(afk, quiet)
    if afk == ns.afk then return end
    ns.afk = afk
    if not afk and ns.db.afk and not quiet then
        if ns.PlayMascotSound then ns.PlayMascotSound("wake") end
        ns.React({ kind = "afk", rank = 1, seconds = 4, pose = "wave", title = "Welcome back!" })
    end
    ns.Refresh()
end

local function checkAFK(quiet)
    local afk = UnitIsAFK("player")
    if not ns.Readable(afk) then return end -- not told right now: asked again after the fight
    if afk then
        setAFK(true)
    elseif ns.afk then
        -- Forever AFK clears the flag for a moment when it sets its own message, so look twice before waking up.
        C_Timer.After(quiet and 0 or 1, function()
            local still = UnitIsAFK("player")
            if ns.Readable(still) and not still then setAFK(false, quiet) end
        end)
    end
end

-- ---------------------------------------------------------------- dozing at an inn or in a city, after a minute of standing still

local DOZE_AFTER = 60
local stoodSince = 0

local function moved()
    stoodSince = nil
    if ns.dozing then
        ns.dozing = false
        if not ns.afk and ns.db.cozy and ns.PlayMascotSound then ns.PlayMascotSound("wake") end
        ns.Refresh()
    end
end

function ns.TickDoze(now)
    if ns.dozing or not stoodSince or now - stoodSince < DOZE_AFTER or not ns.db.cozy or ns.fighting then return end
    if IsResting() then
        ns.dozing = true
        ns.Refresh()
    end
end

-- ---------------------------------------------------------------- nudges

local hadMail, wereFull = nil, nil

local function onMail()
    local mail = HasNewMail() and true or false
    if mail and hadMail == false and ns.db.nudges then
        ns.React({ kind = "mail", rank = 1, seconds = 6, pose = "wave", title = "You've got mail!" })
    end
    hadMail = mail
end

local function onBags()
    local free, unknown = 0, false
    for bag = 0, NUM_BAG_SLOTS or 4 do
        -- An unequipped bag slot is not an unknown or full bag.
        local capacity = C_Container.GetContainerNumSlots and C_Container.GetContainerNumSlots(bag)
        if bag == 0 or not ns.Readable(capacity) or capacity ~= 0 then
            local slots, family = C_Container.GetContainerNumFreeSlots(bag)
            if bag == 0 or (ns.Readable(family) and type(family) == "number" and family == 0) then
                if ns.Readable(slots) and type(slots) == "number" and slots >= 0 then
                    free = free + slots
                else
                    unknown = true
                end
            elseif not ns.Readable(family) or type(family) ~= "number" then
                unknown = true -- could be an ordinary bag; don't assume it is full
            end -- ignore known quivers and other specialty bags
        end
    end
    -- Any known free ordinary slot proves we're not full; only a complete zero sample proves full.
    if free == 0 and unknown then return end
    local full = free == 0
    if full and wereFull == false and ns.db.nudges then
        ns.React({ kind = "bags", rank = 1, seconds = 6, pose = "wow", title = "Your bags are full!" })
    end
    wereFull = full
end

local function onReadyCheck()
    if ns.db.nudges then
        ns.React({ kind = "ready", rank = 5, seconds = 8, pose = "wow", title = "Ready check!" })
    end
end

-- ---------------------------------------------------------------- emotes: watched as you use them, so any language works

local function emote(tokens, pose, seconds, title)
    local list = {}
    for token in tokens:gmatch("%S+") do list[token] = { pose = pose, seconds = seconds, title = title } end
    return list
end

local EMOTES = {}
for _, group in ipairs({
    emote("WAVE HELLO GREET HAIL WELCOME", "wave", 3.5, "Hi!"),
    emote("BYE GOODBYE", "wave", 3.5, "Bye!"),
    emote("DANCE", "dance", 8),
    emote("CHEER APPLAUD CLAP BRAVO CONGRATULATE VICTORY", "cheer", 3, "Woohoo!"),
    emote("LAUGH LOL ROFL GIGGLE CACKLE CHUCKLE JOKE", "cheer", 3, "Hee hee!"),
    emote("HUG KISS LOVE CUDDLE PET THANK", "love", 3.5),
    emote("CRY SOB SAD", "love", 4, "Aww, it's okay."),
    emote("ROAR FLEX CHARGE SURPRISED GASP", "wow", 3, "Eep!"),
    emote("SLEEP YAWN TIRED BORED", "yawn", 3),
}) do
    for token, answer in pairs(group) do EMOTES[token] = answer end
end

function ns.OnEmote(token)
    if not (ns.db and ns.db.emotes and ns.Readable(token) and type(token) == "string") then return end
    local answer = EMOTES[token:upper()]
    if answer then
        if ns.ShareAction then
            if answer.pose == "wave" or answer.pose == "dance" then ns.ShareAction(answer.pose) end
        end
        ns.React({ kind = "emote", rank = 1, seconds = answer.seconds, pose = answer.pose, title = answer.title })
    end
end

-- ---------------------------------------------------------------- optional activities (display-only)

local activityAt = {}
local function activity(kind, pose, title, gap)
    if not ns.db.activities or ns.life then return end
    local now = GetTime()
    if activityAt[kind] and now - activityAt[kind] < (gap or 8) then return end
    activityAt[kind] = now
    ns.Record(kind)
    local line
    if ns.Get("personality") == "lively" then line = "Let's go!"
    elseif ns.Get("personality") == "calm" then line = "One moment at a time." end
    ns.React({ kind = kind, rank = 1, seconds = 4, pose = pose, title = title, line = line })
end

local mounted, fishingUntil, nearDeath, recipes, lastCast
local function mountChanged(quiet)
    if not IsMounted then return end
    local value = IsMounted()
    if not ns.Readable(value) or type(value) ~= "boolean" then return end
    if mounted == false and value and not quiet then activity("mount", "wave", "Away we go!", 10) end
    mounted = value
end

local function fishingStarted(unit, _, spell)
    if not (ns.Readable(unit) and unit == "player" and ns.Readable(spell) and spell == 7620) then return end
    -- This client's fishing spell; the loot window must independently confirm fishing.
    fishingUntil = GetTime() + 35
end
local function fishingLoot()
    if not (fishingUntil and GetTime() <= fishingUntil and IsFishingLoot) then return end
    local caught = IsFishingLoot()
    if ns.Readable(caught) and caught == true then
        fishingUntil = nil
        activity("fishing", "cheer", "A lovely catch!", 8)
    end
end

local function scanRecipes()
    if not (C_TradeSkillUI and C_TradeSkillUI.GetAllRecipeIDs and C_TradeSkillUI.GetRecipeInfo) then return end
    local ok, ids = pcall(C_TradeSkillUI.GetAllRecipeIDs)
    if not (ok and ns.Readable(ids) and type(ids) == "table") then return end
    recipes = {}
    for _, id in ipairs(ids) do
        if ns.Readable(id) and type(id) == "number" then recipes[id] = true end
    end
end
local function craftSucceeded(unit, cast, spell)
    if not (recipes and ns.Readable(unit) and unit == "player" and ns.Readable(spell) and type(spell) == "number" and recipes[spell]
        and ns.Readable(cast) and type(cast) == "string" and cast ~= lastCast) then return end
    local ok, info = pcall(C_TradeSkillUI.GetRecipeInfo, spell)
    if not (ok and ns.Readable(info) and type(info) == "table" and ns.Readable(info.learned) and info.learned == true) then return end
    lastCast = cast
    activity("craft", "cheer", "Made something!", 12) -- bulk crafts count as one moment, not one entry per item
end
local function healthChanged(unit)
    if not (ns.Readable(unit) and unit == "player" and UnitHealth and UnitHealthMax) then return end
    if ns.life then nearDeath = nil; return end
    local hp, max = UnitHealth("player"), UnitHealthMax("player")
    if not (ns.Readable(hp) and ns.Readable(max) and type(hp) == "number" and type(max) == "number" and max > 0 and hp > 0) then return end
    local ratio = hp / max
    if ns.fighting and ratio < .20 then nearDeath = true end
    if not ns.fighting and nearDeath and ratio > .50 then
        nearDeath = nil
        activity("recovery", "love", "Glad you're okay!", 20)
    end
end
local function dungeonDone()
    activity("dungeon", "happy", "Dungeon complete!", 60)
end

local function optionalEvent(frame, event, unit)
    if C_EventUtils and C_EventUtils.IsEventValid then
        local ok, valid = pcall(C_EventUtils.IsEventValid, event)
        if not (ok and ns.Readable(valid) and valid) then return end
    end
    if unit then pcall(frame.RegisterUnitEvent, frame, event, unit) else pcall(frame.RegisterEvent, frame, event) end
end

-- ---------------------------------------------------------------- previews, for the settings page and /mascot test

local PREVIEWS = {
    level = { pose = "happy", title = "Level 60!", line = "Look at you go!" },
    loot = { pose = "wow", title = "Ooh, shiny!", line = "A very nice sword", color = { 0, 0.44, 0.87 } },
    quest = { pose = "cheer", title = "Quest done!" },
    dead = { pose = "dead", title = "Ouch.", line = "We'll get them next time." },
    ghost = { pose = "ghost", title = "Boo.", line = "Let's go find your body." },
    afk = { pose = "asleep" },
    sleep = { pose = "asleep" },
    dance = { pose = "dance" },
    wave = { pose = "wave", title = "Hi!" },
    love = { pose = "love" },
    dizzy = { pose = "dizzy", title = "Whoa, stars..." },
    yawn = { pose = "yawn" },
}

function ns.Preview(kind)
    if kind == "stroll" then
        if ns.StopMascotSound then ns.StopMascotSound() end
        local ok,reason=ns.StartStroll()
        if not ok then ns.Print("it can't stroll: "..(reason or "check movement settings.")) end
        return true
    end
    local p = PREVIEWS[kind]
    if not p then return false end
    if ns.StopMascotSound then ns.StopMascotSound() end
    if ns.db.hidden then ns.Set("hidden", false) end
    if kind == "quest" then ns.figure:HandIn() end
    ns.React({ kind = "preview", preview = true, rank = 9, seconds = 6,
        pose = p.pose, title = p.title, line = p.line, color = p.color })
    return true
end

-- ---------------------------------------------------------------- start

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")

local function start(self)
    ns.InitDB()
    ns.CreateStage()
    ns.CreateFriends()
    ns.CreateOptions()
    for _, name in ipairs({ "PLAYER_LEVEL_UP", "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST", "CHAT_MSG_LOOT",
        "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED", "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED", "QUEST_TURNED_IN",
        "ACHIEVEMENT_EARNED", "ENCOUNTER_END", "ZONE_CHANGED_NEW_AREA", "UPDATE_PENDING_MAIL", "BAG_UPDATE_DELAYED",
        "READY_CHECK", "PLAYER_STARTED_MOVING", "PLAYER_STOPPED_MOVING" }) do
        self:RegisterEvent(name)
    end
    self:RegisterUnitEvent("PLAYER_FLAGS_CHANGED", "player")
    for _, name in ipairs({ "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "PLAYER_MOUNT_DISPLAY_CHANGED", "LOOT_OPENED", "TRADE_SKILL_SHOW", "TRADE_SKILL_LIST_UPDATE",
        "TRADE_SKILL_CLOSE", "TRADE_SKILL_DATA_SOURCE_CHANGED", "LFG_COMPLETION_REWARD", "CHALLENGE_MODE_COMPLETED" }) do optionalEvent(self, name) end
    for _, name in ipairs({ "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_SUCCEEDED", "UNIT_HEALTH" }) do
        optionalEvent(self, name, "player")
    end
    if C_ChatInfo and C_ChatInfo.PerformEmote then hooksecurefunc(C_ChatInfo, "PerformEmote", ns.OnEmote) end
    onBags()
end

local HANDLERS = {
    PLAYER_LEVEL_UP = onLevel,
    CHAT_MSG_LOOT = onLoot,
    QUEST_TURNED_IN = onQuest,
    ACHIEVEMENT_EARNED = onAchievement,
    ENCOUNTER_END = onEncounter,
    ZONE_CHANGED_NEW_AREA = onZone,
    ZONE_CHANGED = checkDiscovery,
    ZONE_CHANGED_INDOORS = checkDiscovery,
    UPDATE_PENDING_MAIL = onMail,
    BAG_UPDATE_DELAYED = onBags,
    READY_CHECK = onReadyCheck,
    PLAYER_STARTED_MOVING = moved,
    PLAYER_STOPPED_MOVING = function() stoodSince = GetTime() end,
    PLAYER_FLAGS_CHANGED = function() checkAFK() end,
    PLAYER_DEAD = function() nearDeath = nil; checkLife() end,
    PLAYER_MOUNT_DISPLAY_CHANGED = function() mountChanged(false) end,
    UNIT_SPELLCAST_CHANNEL_START = fishingStarted,
    LOOT_OPENED = fishingLoot,
    TRADE_SKILL_SHOW = function() recipes = {}; scanRecipes() end,
    TRADE_SKILL_LIST_UPDATE = function() if recipes then scanRecipes() end end,
    TRADE_SKILL_DATA_SOURCE_CHANGED = function() if recipes then recipes = {}; scanRecipes() end end,
    TRADE_SKILL_CLOSE = function() recipes = nil end,
    UNIT_SPELLCAST_SUCCEEDED = craftSucceeded,
    UNIT_HEALTH = healthChanged,
    LFG_COMPLETION_REWARD = dungeonDone,
    CHALLENGE_MODE_COMPLETED = dungeonDone,
    PLAYER_REGEN_DISABLED = function()
        ns.fighting, ns.dozing, stoodSince = true, false, GetTime()
        if ns.CloseOwnedMenu then ns.CloseOwnedMenu() end
        if ns.StopMascotSound then ns.StopMascotSound() end
        if ns.CloseCataloguePreview then ns.CloseCataloguePreview() end
        if ns.CloseWardrobePreview then ns.CloseWardrobePreview() end
        ns.Refresh()
    end,
    PLAYER_REGEN_ENABLED = function()
        ns.fighting, stoodSince = false, GetTime()
        ns.Refresh()
        checkAFK()
        healthChanged("player")
        if ns.FlushVictory then ns.FlushVictory() end
    end,
}
-- PLAYER_ALIVE also fires when the spirit is released: let the game settle before looking.
HANDLERS.PLAYER_ALIVE = function() C_Timer.After(0.5, function() checkLife() end) end
HANDLERS.PLAYER_UNGHOST = HANDLERS.PLAYER_ALIVE
HANDLERS.UI_SCALE_CHANGED = function() ns.Restage() end
HANDLERS.DISPLAY_SIZE_CHANGED = HANDLERS.UI_SCALE_CHANGED

events:SetScript("OnEvent", function(self, event, ...)
    if event ~= "PLAYER_ENTERING_WORLD" then return HANDLERS[event](...) end
    ns.soundReady=false
    if ns.StopMascotSound then ns.StopMascotSound() end
    if not ns.db then start(self) else ns.ResolveCharacter() end
    ns.fighting = InCombatLockdown() and true or false
    ns.dozing, stoodSince = false, GetTime()
    checkLife(true)
    checkAFK(true)
    mountChanged(true)
    nearDeath = nil
    onZone(true)
    ns.CheckPastDiscoveries(false)
    ns.Restage() -- the game's own frames are in place now, for perching
    ns.soundReady=true
end)

local COMMANDS = {
    [""] = function() ns.OpenOptions() end,
    settings = function() ns.OpenOptions() end,
    show = function() ns.SetHidden(false) end,
    hide = function() ns.SetHidden(true) end,
    lock = function() ns.SetLocked(true) end,
    unlock = function() ns.SetLocked(false) end,
    reset = function() ns.ResetPlace() end,
}

SLASH_FOREVERMASCOT1 = "/mascot"
SLASH_FOREVERMASCOT2 = "/nib"
SlashCmdList.FOREVERMASCOT = function(input)
    if not ns.db then return end
    local command, rest = (input or ""):match("^%s*(%S*)%s*(.-)%s*$")
    command = command:lower()
    if command == "name" then
        ns.Set("nickname", rest)
        ns.Print("Name: " .. ns.Name())
        return
    end
    if command == "history" then ns.CheckPastDiscoveries(true);return end
    if command == "catalogue" then ns.OpenCatalogue();return end
    if command == "adopt" then ns.AdoptTarget();return end
    if command == "creature" or command == "display" then ns.ImportModel(command,rest);return end
    if command == "journal" then
        ns.Print("Adventure journal (latest 10):")
        for i = #ns.db.journal, math.max(1, #ns.db.journal - 9), -1 do
            local entry = ns.db.journal[i]
            ns.Print(entry.day .. " - " .. ns.JournalTitle(entry))
        end
        return
    end
    rest = rest:lower()
    if command == "test" and ns.Preview(rest) then return end
    if COMMANDS[command] then return COMMANDS[command]() end
    ns.Print("/mascot (settings), /mascot name <name>, /mascot journal, adopt, creature <id>, display <id>, show, hide, lock, unlock, reset, or /mascot test level, loot, quest, dead, ghost, "
        .. "afk, sleep, dance, wave, love, dizzy, yawn, stroll")
end
