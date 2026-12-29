local out, failures, count = print, 0, 0
local function test(name, fn)
    count = count + 1
    local ok, err = xpcall(fn, function(e) return debug.traceback(e, 2) end)
    if not ok then failures = failures + 1; out("FAIL " .. name .. "\n     " .. tostring(err)) else out("ok   " .. name) end
end
local function eq(got, want, what)
    if got ~= want then error((what or "value") .. ": got " .. tostring(got) .. ", want " .. tostring(want), 2) end
end

local M = Mock
local function boot(db, state) return M.Boot(ADDON_DIR, db, state) end
local function shows(name, figure)
    for _, p in ipairs(M.Pictures(figure)) do if p[1] == name then return p end end
    return false
end
local function pose() return M.ns.figure.pose end
local function item(id, name, quality)
    M.quality[tostring(id)] = quality
    return ("|cff1eff00|Hitem:%d::::::::20:::::|h[%s]|h|r"):format(id, name)
end
local function loot(link, format) M.Fire("CHAT_MSG_LOOT", (format or "You receive loot: %s."):format(link)) end
local function say(text) SlashCmdList.FOREVERMASCOT(text) end
local function click() local f = ForeverMascotFrame; f.scripts.OnMouseDown(f, "LeftButton"); f.scripts.OnMouseUp(f, "LeftButton") end
local function hello(text, sender) M.Fire("CHAT_MSG_ADDON", "ForeverMascot", text, "PARTY", sender or "Bob-Realm") end
local function friends()
    local list = {}
    for _, w in ipairs(M.widgets) do
        if w.kind == "Frame" and w ~= M.ns.figure.frame and w ~= M.ns.bubble and w.parent == ForeverMascotFrame and w.shown then list[#list + 1] = w end
    end
    return #list, list
end
-- No strolls or little hops in between.
local function quiet(db) db = db or {}; db.strolls = false; return db end

test("login: idle, no bubble, nothing printed or sent, only our own globals", function()
    boot()
    eq(pose(), "idle"); eq(M.Bubble(), nil); eq(#M.printed, 0); M.Wait(5); eq(#M.sent, 0)
    for k in pairs(M.globals) do if not k:find("^ForeverMascot") and not k:find("^SLASH_FOREVERMASCOT%d$") then error("global " .. k) end end
end)

test("level up: happy with the level, then idle again", function()
    boot(quiet()); M.Fire("PLAYER_LEVEL_UP", 24, 10, 10)
    eq(pose(), "happy"); eq(M.Bubble(), "Level 24!|Look at you go!"); assert(shows("stars"))
    M.Wait(6.9); eq(M.Bubble(), "Level 24!|Look at you go!")
end)

test("mascot levels: xp adds up, the new level waits its turn, and says what it unlocked", function()
    local ns = boot(quiet()); eq(ns.Level(), 1)
    M.Fire("PLAYER_LEVEL_UP", 24); eq(ns.db.xp, 50); eq(ns.Level(), 2); eq(M.Bubble(), "Level 24!|Look at you go!")
    M.Wait(7.1); eq(M.Bubble(), "Nib is level 2!|Unlocked Quest marker"); M.Wait(7.1); eq(M.Bubble(), nil)
    ns.Gain(99); eq(ns.Level(), 2); ns.Gain(1); eq(ns.Level(), 3); eq(M.Bubble(), "Nib is level 3!|Unlocked the Moss color")
    ns.Gain(99999); eq(ns.Level(), 13); eq(ns.db.xp, 3900); ns.Gain(10); eq(ns.db.xp, 3900)
end)

test("every extra and colour has a level of its own, and what 0.2.0 had unlocked stays unlocked", function()
    local ns = boot(); local count, listed = 0, {}
    for level = 2, ns.MAX_LEVEL do count = count + 1; assert(ns.UnlockTitle(level)); eq(ns.NeedsLevel(unpack(ns.UNLOCKS[level])), level) end
    for _, hat in ipairs(ns.HAT_LIST) do listed[hat.key] = true end
    for _, key in ipairs({ "quest", "fishing", "miner", "goggles", "backpack", "chef", "pirate", "hood", "wizard" }) do assert(listed[key], key) end
    eq(count, 12); eq(#ns.HAT_LIST, 12, "nine, two milestone hats and Nothing"); eq(ns.HATS.winter.title, "Winter hat"); eq(ns.HATS.witch.title, "Witch hat")
    eq(ns.NeedsLevel("color", "moss"), 3); eq(ns.NeedsLevel("color", "frost"), 5); eq(ns.NeedsLevel("color", "plum"), 8); eq(ns.NeedsLevel("hat", "wizard"), 9)
end)

test("what each thing is worth", function()
    local ns = boot(quiet())
    M.Fire("QUEST_TURNED_IN", 1, 100, 0); eq(ns.db.xp, 10); eq(M.Bubble(), "Quest done!"); eq(pose(), "cheer")
    M.zone = "The Barrens"; M.Fire("ZONE_CHANGED_NEW_AREA"); eq(ns.db.xp, 25); eq(M.Bubble(), "A new place!|The Barrens")
    M.zone = "Durotar"; M.Fire("ZONE_CHANGED_NEW_AREA"); M.zone = "The Barrens"; M.Fire("ZONE_CHANGED_NEW_AREA"); eq(ns.db.xp, 25)
    M.Fire("ENCOUNTER_END", 1, "Mutanus", 1, 5, 0); eq(ns.db.xp, 25)
    M.Fire("ENCOUNTER_END", 1, "Mutanus", 1, 5, 1); eq(ns.db.xp, 55); eq(M.Bubble(), "We did it!|Mutanus is down.")
    M.Fire("ACHIEVEMENT_EARNED", 728, true); eq(ns.db.xp, 55)
    M.Fire("ACHIEVEMENT_EARNED", 728, false); eq(ns.db.xp, 80); eq(M.Bubble(), "Achievement!|Explore Durotar")
end)

test("locked colours and hats aren't worn, even from a changed file", function()
    local ns = boot({ color = "plum", hat = "chef" }); local s, c, h = ns.Look(); eq(c, "own"); eq(h, nil)
    ns = boot({ color = "plum", hat = "chef", xp = 3900 }); s, c, h = ns.Look(); eq(c, "plum"); eq(h, "chef")
    assert(shows("nib-plum-shell")); assert(shows("hat-chef"))
    ns = boot({ skin = "bogus", color = "x", hat = "y" }); s, c, h = ns.Look(); eq(s, "nib"); eq(c, "own"); eq(h, nil)
end)

test("loot: only green or better by default, with the bead in the item's colour", function()
    boot(quiet()); loot(item(1, "Linen Cloth", 1)); eq(pose(), "idle")
    loot(item(2, "Bright Boots", 2)); eq(pose(), "wow"); eq(M.Bubble(), "Ooh!|Bright Boots")
    local bead = shows("bead"); eq(bead[7], .12); eq(bead[8], 1); eq(bead[9], 0)
    M.Wait(5.1); eq(pose(), "idle"); eq(shows("bead")[7], 0.914)
end)

test("loot: other people's loot, vendor buys, money, unknown and secret are ignored", function()
    boot(); local link = item(3, "Epic Sword", 4)
    loot(link, "Bob receives loot: %s."); loot(link, "You receive item: %s."); M.Fire("CHAT_MSG_LOOT", "You loot 5 Silver")
    loot("|cff0070dd|Hitem:99:::|h[Mystery]|h|r"); M.Fire("CHAT_MSG_LOOT", M.SECRET); eq(pose(), "idle")
    loot("|cnIQ3:|Hitem:99:::|h[Mystery]|h|r"); eq(M.Bubble(), "Ooh, shiny!|Mystery")
end)

test("loot: stacks, several items at once, and the best one is named", function()
    boot(); loot(item(4, "Green Gem", 2), "You receive loot: %sx3."); eq(M.Bubble(), "Ooh!|Green Gem")
    loot(item(5, "Blue Axe (Rare) 100%", 3)); eq(M.Bubble(), "Ooh, shiny!|Blue Axe (Rare) 100% and 1 more")
    loot(item(6, "Green Hat", 2)); eq(M.Bubble(), "Ooh, shiny!|Blue Axe (Rare) 100% and 2 more")
end)

test("loot: the setting, and other languages' word order", function()
    local ns = boot({ lootQuality = 3 }); loot(item(7, "Green", 2)); eq(pose(), "idle")
    ns.db.lootQuality = 0; loot(item(8, "Gray", 0)); eq(pose(), "wow")
    boot(); LOOT_ITEM_SELF, LOOT_ITEM_SELF_MULTIPLE = "Ihr erhaltet Beute: %1$s.", "%2$d x %1$s (Beute)."
    loot(item(9, "Helm", 2), "Ihr erhaltet Beute: %s."); eq(pose(), "wow")
end)

test("a level-up isn't interrupted by loot; a ready check interrupts everything", function()
    boot(); M.Fire("PLAYER_LEVEL_UP", 5); loot(item(2, "Bright Boots", 2)); eq(M.Bubble(), "Level 5!|Look at you go!")
    M.Fire("READY_CHECK", "Bob", 30); eq(M.Bubble(), "Ready check!")
end)

test("death, ghost, and back alive", function()
    boot(quiet()); M.player.dead = true; M.Fire("PLAYER_DEAD")
    eq(pose(), "dead"); eq(M.Bubble(), "Ouch.|We'll get them next time.")
    M.Wait(30); eq(pose(), "dead", "still dead"); eq(M.Bubble(), nil)
    M.player = { ghost = true }; M.Fire("PLAYER_ALIVE"); M.Wait(0.6)
    eq(pose(), "ghost"); eq(M.Bubble(), "Boo.|Let's go find your body."); eq(shows("nib-own-foot"), false); assert(shows("nib-own-shell")[11])
    M.player = {}; M.Fire("PLAYER_UNGHOST"); M.Wait(0.6)
    eq(pose(), "idle"); eq(M.Bubble(), "Back on our feet!"); eq(shows("nib-own-shell")[7], 1, "colour is normal again")
end)

test("a release that the game reports late doesn't say you're alive; logging in as a ghost is quiet", function()
    boot(); M.player.dead = true; M.Fire("PLAYER_DEAD"); M.player = {}; M.Fire("PLAYER_ALIVE")
    M.Wait(0.1); M.player = { ghost = true }; M.Wait(0.6); eq(pose(), "ghost")
    boot(nil, { ghost = true }); eq(pose(), "ghost"); eq(M.Bubble(), nil)
end)

test("AFK: asleep until you're back; Forever AFK's quick off-and-on doesn't wake it; secrets change nothing", function()
    boot(quiet()); M.player.afk = true; M.Fire("PLAYER_FLAGS_CHANGED", "player"); eq(pose(), "asleep"); eq(M.Bubble(), nil)
    M.player.afk = false; M.Fire("PLAYER_FLAGS_CHANGED", "player"); M.Wait(0.3)
    M.player.afk = true; M.Fire("PLAYER_FLAGS_CHANGED", "player"); M.Wait(2); eq(pose(), "asleep")
    M.player.afk = M.SECRET; M.Fire("PLAYER_FLAGS_CHANGED", "player"); M.Wait(2); eq(pose(), "asleep")
    M.player.afk = false; M.Fire("PLAYER_REGEN_ENABLED"); M.Wait(1.1)
    eq(pose(), "wave"); eq(M.Bubble(), "Welcome back!")
end)

test("petting: hearts, stars when poked too much, and a drag isn't a pet", function()
    boot(quiet()); click(); eq(pose(), "love"); assert(shows("heart")); eq(M.Bubble(), nil); M.Wait(2.3); eq(pose(), "idle")
    M.Wait(4); for _ = 1, 6 do click(); M.Wait(0.2) end; eq(pose(), "love"); click(); eq(pose(), "dizzy"); assert(shows("star"))
    M.Wait(4); local f = ForeverMascotFrame
    f.scripts.OnMouseDown(f, "LeftButton"); f.scripts.OnDragStart(f); M.dropX, M.dropY = 400, 300
    f.scripts.OnDragStop(f); f.scripts.OnMouseUp(f, "LeftButton"); eq(pose(), "idle")
end)

test("dozes at an inn after a minute of standing, wakes when you walk; not elsewhere", function()
    boot(quiet(), { resting = true }); M.Wait(58); assert(pose() ~= "asleep"); M.Wait(5); eq(pose(), "asleep"); assert(shows("bigz"))
    M.Fire("PLAYER_STARTED_MOVING"); eq(pose(), "idle"); M.Wait(70); assert(pose() ~= "asleep")
    M.Fire("PLAYER_STOPPED_MOVING"); M.Wait(64); eq(pose(), "asleep")
    M.Fire("PLAYER_LEVEL_UP", 5); eq(pose(), "happy")
    boot(quiet()); M.Wait(70); assert(pose() ~= "asleep")
    boot(quiet({ cozy = false }), { resting = true }); M.Wait(70); assert(pose() ~= "asleep")
end)

test("yawns at night, hops by day, holds still when told to", function()
    local function seen(db, hour)
        boot(quiet(db)); M.hour = hour; local got = {}
        for _ = 1, 200 do M.Wait(1); got[pose()] = true end
        return got
    end
    local night = seen(nil, 23); assert(night.yawn and not night.hop)
    local day = seen(nil, 12); assert(day.hop and not day.yawn)
    local still = seen({ still = true }, 23); assert(not still.yawn and not still.hop)
end)

test("holiday hats: on the right days, over your own hat or hood but with your backpack, and can be turned off", function()
    local days = { [1224] = "winter", [1231] = "winter", [102] = "winter", [103] = false, [1214] = false, [1031] = "witch",
        [1102] = false, [214] = false, [701] = false, [919] = "pirate", [918] = false, [920] = false }
    for day, want in pairs(days) do
        M.date = day; local ns = boot(); eq(ns.HolidayHat() or false, want, day)
    end
    M.date = 1224
    boot({ xp = 3900, hat = "miner" }); M.hour = 23; M.Wait(0.1); assert(shows("hat-winter")); eq(shows("hat-miner"), false); eq(shows("lampglow"), false)
    boot({ xp = 3900, hat = "hood" }); assert(shows("hat-winter")); eq(shows("hat-hood"), false); eq(shows("hoodshade"), false); assert(shows("eyes"))
    for _, hat in ipairs({ "backpack", "goggles", "quest" }) do
        boot({ xp = 3900, hat = hat }); assert(shows("hat-winter")); assert(shows("hat-" .. hat))
    end
    boot({ xp = 3900, hat = "chef", cozy = false }); assert(shows("hat-chef")); eq(shows("hat-winter"), false)
    M.date = 919; boot(); assert(shows("hat-pirate")); boot({ xp = 3900, hat = "pirate" }); assert(shows("hat-pirate"))
    M.date = nil
    boot({ xp = 3900, hat = "pirate" }); assert(shows("hat-pirate"), "all year")
end)

test("extras that are gone: a saved one becomes Nothing, for good", function()
    for _, gone in ipairs({ "bow", "scarf", "glasses", "flowers", "crown", "winter" }) do
        local ns = boot({ xp = 2250, hat = gone, color = "plum" }); eq(ns.db.hat, "none", gone); eq(ForeverMascotDB.hat, "none")
        local _, color, hat = ns.Look(); eq(color, "plum"); eq(hat, nil); eq(ns.Level(), 10)
        for _, p in ipairs(M.Pictures()) do assert(not p[1]:find("^hat%-"), p[1]) end
        ForeverMascotFrame.scripts.OnMouseUp(ForeverMascotFrame, "RightButton"); eq(M.menu["Wears/*"], "Nothing"); M.Wait(1)
    end
end)

test("quest marker: ! turns into ? when a quest is handed in, then back; also during bigger news", function()
    boot(quiet({ xp = 3900, hat = "quest" })); assert(shows("hat-quest")); eq(shows("questdone"), false)
    M.Fire("QUEST_TURNED_IN", 1); M.Wait(0.1); assert(shows("questdone")); eq(shows("hat-quest"), false)
    M.Wait(4.7); assert(shows("questdone")); M.Wait(0.4); eq(shows("questdone"), false); assert(shows("hat-quest"))
    M.Fire("PLAYER_LEVEL_UP", 5); M.Fire("QUEST_TURNED_IN", 1); M.Wait(0.1); eq(pose(), "happy"); assert(shows("questdone"))
    say("test quest"); M.Wait(0.1); assert(shows("questdone"))
    boot(quiet({ xp = 3900, hat = "quest", adventure = false })); M.Fire("QUEST_TURNED_IN", 1); M.Wait(0.1); eq(shows("questdone"), false)
    boot(quiet({ xp = 3900, hat = "chef" })); M.Fire("QUEST_TURNED_IN", 1); M.Wait(0.1); eq(shows("questdone"), false); eq(shows("hat-quest"), false)
end)

test("quest marker: beside the status bead on every mascot and in every pose, and inside the mascot's square", function()
    local ns = boot(quiet()); local figure = ns.figure; figure:SetSize(200)
    for _, skin in ipairs(ns.SKINS) do if skin.collection == "Classic" then for name in pairs(ns.POSES) do for _, done in ipairs({ false, true }) do
        figure:SetLook(skin.key, "own", "quest", "winter"); figure:SetPose(name, { 1, 1, 1 }); figure.handedIn = done and M.now + 99 or nil
        for _ = 1, 40 do
            M.now = M.now + 0.13; figure:Draw(false)
            local mark, halo = shows(done and "questdone" or "hat-quest"), shows("halo")
            -- The drawn "?" is 13 to each side of its middle, the glow around the bead 15.
            assert(math.abs(mark[2] - halo[2]) >= 28, skin.key .. " " .. name .. " " .. mark[2] - halo[2])
            assert(-mark[3] - 20.5 >= -1 and mark[2] - 13 >= 0 and mark[2] + 13 <= 200, skin.key .. " " .. name)
        end
    end end end end
end)

test("miner's lamp: lit from 8 in the evening to 6 in the morning, and only on the helmet", function()
    boot(quiet({ xp = 3900, hat = "miner" }))
    for hour, lit in pairs({ [0] = true, [5] = true, [6] = false, [12] = false, [19] = false, [20] = true, [23] = true }) do
        M.hour = hour; M.Wait(0.1); eq(shows("lampglow") ~= false, lit, hour)
    end
    M.hour = M.SECRET; M.Wait(0.1); eq(shows("lampglow"), false)
    boot(quiet({ xp = 3900, hat = "chef" })); M.hour = 23; M.Wait(0.1); eq(shows("lampglow"), false)
end)

test("hood: glowing eyes instead of the usual ones, shut when it sleeps; the backpack has a back", function()
    boot(quiet({ xp = 3900, hat = "hood" })); assert(shows("hat-hood")); assert(shows("hoodshade")); assert(shows("hoodeyes")); eq(shows("eyes"), false)
    say("test afk"); eq(shows("hoodeyes"), false); assert(shows("hoodshade")); say("test loot"); assert(shows("hoodeyes"))
    M.ns.Set("hat", "backpack"); assert(shows("packback")); eq(shows("hoodshade"), false); eq(shows("hoodeyes"), false)
    M.ns.Set("hat", "none"); eq(shows("packback"), false); eq(shows("hat-backpack"), false)
end)

test("reminders: new mail once, bags when the last slot goes, not at login", function()
    boot(quiet()); M.mail = true; M.Fire("UPDATE_PENDING_MAIL"); eq(M.Bubble(), nil)
    M.mail = false; M.Fire("UPDATE_PENDING_MAIL"); M.mail = true; M.Fire("UPDATE_PENDING_MAIL"); eq(M.Bubble(), "You've got mail!")
    M.Wait(6.1); M.Fire("UPDATE_PENDING_MAIL"); eq(M.Bubble(), nil)
    M.free = 1; M.Fire("BAG_UPDATE_DELAYED"); eq(M.Bubble(), nil); M.free = 0; M.Fire("BAG_UPDATE_DELAYED"); eq(M.Bubble(), "Your bags are full!")
    M.Wait(6.1); M.Fire("BAG_UPDATE_DELAYED"); eq(M.Bubble(), nil)
end)

test("bags: incomplete samples never warn until all ordinary bags are known", function()
    boot(quiet())
    M.free = 0
    M.bags[1] = { capacity = 16, family = 0 } -- missing free count
    M.Fire("BAG_UPDATE_DELAYED"); eq(M.Bubble(), nil)
    M.bags[1] = { capacity = 16, free = 0, family = M.SECRET }
    M.Fire("BAG_UPDATE_DELAYED"); eq(M.Bubble(), nil)
    M.bags[1].family = nil
    M.Fire("BAG_UPDATE_DELAYED"); eq(M.Bubble(), nil)
    M.bags[1].family = 0
    M.Fire("BAG_UPDATE_DELAYED"); eq(M.Bubble(), "Your bags are full!")
    M.Wait(6.1)
    M.bags[1].free = M.SECRET
    M.Fire("BAG_UPDATE_DELAYED"); eq(M.Bubble(), nil)
    M.bags[1].free = 0
    M.Fire("BAG_UPDATE_DELAYED"); eq(M.Bubble(), nil, "unknown must not reset the last known state")
end)

test("bags: full login silent, specialty and unequipped bags ignored, known free slot wins", function()
    boot(quiet(), { free = 0 })
    M.Fire("BAG_UPDATE_DELAYED"); eq(M.Bubble(), nil)
    M.bags[1] = { capacity = 0 } -- unequipped
    M.bags[2] = { capacity = 16, family = 1 } -- specialty bag, unavailable count
    M.bags[3] = { capacity = 16, family = 0 } -- unknown ordinary bag
    M.free = 1
    M.Fire("BAG_UPDATE_DELAYED"); eq(M.Bubble(), nil)
    M.free = 0
    M.Fire("BAG_UPDATE_DELAYED"); eq(M.Bubble(), nil)
    M.bags[3].free = 0
    M.Fire("BAG_UPDATE_DELAYED"); eq(M.Bubble(), "Your bags are full!")
end)

test("answers your emotes, whatever case, and ignores others and secrets", function()
    boot(quiet()); C_ChatInfo.PerformEmote("DANCE"); eq(pose(), "dance"); M.Wait(8.1); eq(pose(), "idle")
    C_ChatInfo.PerformEmote("wave"); eq(pose(), "wave"); eq(M.Bubble(), "Hi!"); M.Wait(4)
    C_ChatInfo.PerformEmote("TRAIN"); C_ChatInfo.PerformEmote(M.SECRET); C_ChatInfo.PerformEmote(nil); eq(pose(), "idle")
    boot({ emotes = false }); C_ChatInfo.PerformEmote("DANCE"); eq(pose(), "idle")
end)

test("fights: fades and lets clicks through, hides, or stays; big news still shows, small talk doesn't", function()
    boot(quiet()); M.Fire("PLAYER_REGEN_DISABLED"); eq(ForeverMascotFrame.alpha, 0.35); eq(ForeverMascotFrame.mouse, false)
    loot(item(2, "Bright Boots", 2)); eq(pose(), "wow"); eq(M.Bubble(), nil)
    M.Fire("PLAYER_LEVEL_UP", 5); eq(M.Bubble(), "Level 5!|Look at you go!")
    M.Fire("PLAYER_REGEN_ENABLED"); eq(ForeverMascotFrame.alpha, 1); eq(ForeverMascotFrame.mouse, true)
    boot({ combat = "hide" }); M.Fire("PLAYER_REGEN_DISABLED"); eq(ForeverMascotFrame.shown, false)
    M.Fire("PLAYER_REGEN_ENABLED"); eq(ForeverMascotFrame.shown, true)
    boot({ combat = "show" }); M.Fire("PLAYER_REGEN_DISABLED"); eq(ForeverMascotFrame.alpha, 1); eq(ForeverMascotFrame.mouse, true)
end)

test("strolls: down, along the bottom, back home; a fight or a drag ends it", function()
    local ns = boot({ x = 1000, y = 300 }); local f = ForeverMascotFrame
    assert(ns.StartStroll()); local low, left, walked = 999, 999, false
    for _ = 1, 400 do
        M.Wait(0.1); low, left = math.min(low, f.point[5]), math.min(left, f.point[4]); walked = walked or pose() == "walk"
    end
    eq(low, 0); assert(left <= 800, left); assert(left >= 499, left); assert(walked)
    eq(f.point[4], 1000); eq(f.point[5], 300); eq(ns.db.x, 1000); eq(ns.db.y, 300)
    assert(ns.StartStroll()); M.Wait(4); M.Fire("PLAYER_REGEN_DISABLED"); M.Wait(0.1); eq(f.point[5], 300); eq(f.point[4], 1000)
    M.Fire("PLAYER_REGEN_ENABLED"); eq(ns.StartStroll(), true); M.Wait(4); f.scripts.OnDragStart(f)
    M.dropX, M.dropY = 500, 256; f.scripts.OnDragStop(f); eq(ns.Walking(), false); eq(ns.db.x, 500); eq(ns.db.y, 256-ns.db.size/2)
end)

test("strolls start by themselves within minutes, and never when off, locked, perched or less motion", function()
    local function strolls(db)
        local ns = boot(db); for _ = 1, 420 do M.Wait(1); if ns.Walking() then return true end end
        return false
    end
    eq(strolls({}), true)
    for _, db in ipairs({ { strolls = false }, { locked = true }, { perch = "chat" }, { still = true } }) do eq(strolls(db), false) end
end)

test("perching: on the chat window, back to its own spot when that is gone, and dragging takes it off", function()
    local ns = boot({ x = 700, y = 200, perch = "chat" }); local f = ForeverMascotFrame
    eq(f.point[2], ChatFrame1); eq(f.point[3], "TOPRIGHT")
    ChatFrame1:Hide(); ns.Restage(); eq(f.point[2], UIParent); eq(f.point[4], 700)
    ns.Set("perch", "bar"); eq(f.point[2], UIParent, "no such frame"); ns.Set("perch", "minimap"); eq(f.point[2], Minimap)
    f.scripts.OnDragStart(f); M.dropX, M.dropY = 400, 356; f.scripts.OnDragStop(f); eq(ns.db.perch, "free"); eq(f.point[4], 400); eq(f.point[5], 356-ns.db.size/2)
end)

test("friends: says hello to the party only, and shows who answers", function()
    local ns = boot(quiet()); M.player.group = "party"; M.Fire("GROUP_ROSTER_UPDATE"); M.Wait(1.5)
    eq(#M.sent, 1); assert(M.sent[1]:find("^ForeverMascot PARTY 1;%d+;nib;own;none$"), M.sent[1])
    hello("1;42;morel;frost;crown"); eq(friends(), 1); M.Wait(3); eq(#M.sent, 2, "answers a newcomer once")
    hello("1;42;morel;frost;crown"); eq(friends(), 1); M.Wait(4); eq(#M.sent, 2)
    hello("1;42;wick;own;none"); eq(friends(), 1); M.Wait(100); hello("1;42;wick;own;none"); M.Wait(100); eq(friends(), 1); M.Wait(60); eq(friends(), 0)
    M.player.group = "instance"; ns.ShareLook(); M.Wait(4); assert(M.sent[#M.sent]:find("INSTANCE_CHAT"))
    local before = #M.sent; M.player.group = "raid"; ns.ShareLook(); M.Wait(200); eq(#M.sent, before)
    M.player.group = nil; ns.ShareLook(); M.Wait(200); eq(#M.sent, before)
end)

test("friends: bad messages, your own, strangers and a crowd", function()
    local ns = boot(quiet(), { group = "party" }); M.Wait(1.5); local mine = M.sent[1]:match("1;.*")
    hello(mine, "Player-Realm"); eq(friends(), 0)
    for _, bad in ipairs({ "", "1;5;dragon;own;none", "1;5;nib;pink;none", "1;5;nib;own;..\\x", "2;5;nib;own;none",
        "1;5;nib;own;none;x", "1;1234567890;nib;own;none" }) do hello(bad); eq(friends(), 0, bad) end
    hello(M.SECRET); eq(friends(), 0)
    M.Fire("CHAT_MSG_ADDON", "Other", "1;5;nib;own;none", "PARTY", "Bob"); eq(friends(), 0)
    for id = 1, 9 do hello(("1;%d;nib;own;none"):format(id)) end; eq(friends(), 1)
    for _, sender in ipairs({ "Bob-OtherRealm", "Cara-Realm", "Dan-Realm" }) do hello("1;5;nib;own;none", sender) end
    eq(friends(), 4)
    M.player.group = nil; M.Fire("GROUP_ROSTER_UPDATE"); eq(friends(), 0)
    hello("1;5;nib;own;none"); eq(friends(), 0, "not in a group")
    M.player.group = "party"; ns.Set("friends", false); hello("1;5;nib;own;none"); eq(friends(), 0)
    local before = #M.sent; M.Wait(130); eq(#M.sent, before, "off sends nothing")
end)

test("friends: only the current group channel and verified party roster can visit", function()
    boot(quiet(), { group = "party" }); M.Wait(1.5)
    for _, ch in ipairs({ "WHISPER", "GUILD", "INSTANCE_CHAT", M.SECRET }) do
        M.Fire("CHAT_MSG_ADDON", "ForeverMascot", "1;42;morel;own;none", ch, "Bob-Realm")
        eq(friends(), 0)
    end
    hello("1;42;morel;own;none", "Stranger-Realm"); eq(friends(), 0)
    hello("1;42;morel;own;none", M.SECRET); eq(friends(), 0)
    hello("1;42;morel;own;none", "Bob-WrongRealm"); eq(friends(), 0)
    hello("1;42;morel;own;none", "Bob-Realm"); eq(friends(), 1)
    M.player.group = "instance"
    hello("1;42;morel;own;none", "Cara-Realm"); eq(friends(), 1)
    M.Fire("CHAT_MSG_ADDON", "ForeverMascot", "1;42;morel;own;none", "INSTANCE_CHAT", "Cara-Realm"); eq(friends(), 2)
end)

test("friends: reload ids deduplicate, full realms distinguish same names, short names only same realm", function()
    boot(quiet(), { group = "party" }); M.Wait(1.5)
    hello("1;42;morel;own;none", "Bob-Realm")
    hello("1;99;wick;own;none", "Bob"); eq(friends(), 1)
    local _, list = friends(); assert(shows("wick-own-shell", { frame = list[1] }))
    hello("1;99;nib;own;none", "Bob-OtherRealm"); eq(friends(), 2)
    hello("1;100;nib;own;none", "Bob-OtherRealm"); eq(friends(), 2)
    M.roster[3] = { "Cara", M.SECRET }
    hello("1;5;nib;own;none", "Cara"); eq(friends(), 2)
end)

test("friends: an extra this version doesn't have shows as Nothing", function()
    boot(quiet(), { group = "party" }); M.Wait(1.5)
    for _, hat in ipairs({ "bow", "scarf", "glasses", "flowers", "crown", "bomb" }) do
        hello("1;42;morel;frost;" .. hat); local n, list = friends(); eq(n, 1, hat); assert(#M.Pictures({ frame = list[1] }) > 0)
        for _, p in ipairs(M.Pictures({ frame = list[1] })) do assert(not p[1]:find("^hat%-"), p[1]) end
    end
    hello("1;42;morel;frost;fishing"); local _, list = friends(); assert(shows("hat-fishing", { frame = list[1] })); M.Wait(1)
end)

test("friends: someone who leaves goes, someone who stays keeps standing", function()
    boot(quiet(), { group = "party" }); M.Wait(1.5); hello("1;42;morel;own;none"); hello("1;43;wick;own;none", "Cara-Realm"); eq(friends(), 2)
    M.roster[1] = nil
    M.Fire("GROUP_ROSTER_UPDATE")
    hello("1;42;morel;own;none"); M.Wait(2); eq(friends(), 2, "departure grace")
    hello("1;43;wick;own;none", "Cara-Realm"); M.Wait(12); eq(friends(), 1)
end)

test("each reaction and the bubbles can be turned off", function()
    boot(quiet({ big = false, loot = false, adventure = false, death = false, afk = false, nudges = false }))
    loot(item(2, "Bright Boots", 2)); M.Fire("QUEST_TURNED_IN", 1); M.Fire("READY_CHECK"); eq(pose(), "idle"); eq(M.Bubble(), nil)
    M.player = { dead = true, afk = true }; M.Fire("PLAYER_DEAD"); M.Fire("PLAYER_FLAGS_CHANGED", "player"); eq(pose(), "idle")
    boot({ bubbles = false }); M.Fire("PLAYER_LEVEL_UP", 5); eq(pose(), "happy"); eq(M.Bubble(), nil)
end)

test("dragging is remembered, and an off-screen spot comes back on screen", function()
    boot(quiet()); local f = ForeverMascotFrame
    f.scripts.OnDragStart(f); eq(f.moving, true); M.dropX, M.dropY = 400, 356; f.scripts.OnDragStop(f)
    eq(f.moving, false); eq(ForeverMascotDB.x, 400); eq(ForeverMascotDB.y, 356-ForeverMascotDB.size/2)
    boot(ForeverMascotDB); eq(ForeverMascotFrame.point[4], 400); eq(ForeverMascotFrame.point[5], 356-ForeverMascotDB.size/2)
    boot({ x = 9000, y = 9000 }); eq(ForeverMascotFrame.point[4], 1365 - ForeverMascotDB.size/2); eq(ForeverMascotFrame.point[5], 768 - ForeverMascotDB.size)
    M.Fire("PLAYER_LEVEL_UP", 5); eq(select(2, M.Bubble()).point[1], "TOP", "bubble goes under it at the top of the screen")
    boot({ x = 400, y = 100 }); M.Fire("PLAYER_LEVEL_UP", 5); eq(select(2, M.Bubble()).point[1], "BOTTOM")
end)

test("hide, lock and reset, by command and remembered", function()
    boot(); say("hide"); eq(ForeverMascotFrame.shown, false); boot(ForeverMascotDB); eq(ForeverMascotFrame.shown, false)
    M.Fire("PLAYER_LEVEL_UP", 5); eq(ForeverMascotFrame.shown, false, "stays hidden")
    say(" SHOW "); eq(ForeverMascotFrame.shown, true); say("lock"); eq(ForeverMascotFrame.mouse, false)
    boot(ForeverMascotDB); eq(ForeverMascotFrame.mouse, false); say("unlock"); eq(ForeverMascotFrame.mouse, true)
    ForeverMascotDB.x, ForeverMascotDB.y, ForeverMascotDB.perch = 1, 1, "chat"; say("reset"); eq(ForeverMascotDB.x, nil); eq(ForeverMascotDB.perch, "free")
    say(""); eq(M.opened, "Forever Mascot"); say("what"); assert(M.printed[#M.printed]:find("/mascot name"))
    eq(SLASH_FOREVERMASCOT1, "/mascot"); eq(SLASH_FOREVERMASCOT2, "/nib")
end)

test("the right-click menu: unlocked mascots and cosmetics, size, perch, hide", function()
    local ns = boot({ xp = 150 }); local f = ForeverMascotFrame; f.scripts.OnMouseUp(f, "RightButton")
    M.menu["Mascot/Classic/Coglet"](); assert(shows("coglet-own-shell")); M.menu["Color/Moss"](); assert(shows("coglet-moss-shell"))
    eq(M.menu["Color/Frost (level 5)/off"], nil); eq(M.menu["Color/Frost"], nil); eq(M.menu["Color/*"], "Original")
    M.menu["Wears/Quest marker"](); eq(ns.db.hat, "quest"); eq(M.menu["Wears/Tattered hood (level 13)/off"], nil); M.menu["Sits on/Chat window"](); eq(f.point[2], ChatFrame1)
    M.menu["Size/Large"](); eq(ns.db.size, 264); eq(f.size[1], 264)
    M.menu.Settings(); eq(M.opened, "Forever Mascot"); M.menu.Hide(); eq(f.shown, false)
end)

test("the settings pages show and change what is saved", function()
    local ns = boot({ afk = false, xp = 60 }); ns.OpenReactions()
    local function by(field, value) for _, w in ipairs(M.widgets) do if w[field] == value then return w end end error("no " .. value) end
    local function hit(w) if w.kind == "CheckButton" then w.checked = not w.checked end; w.scripts.OnClick(w) end
    eq(by("label", "Going AFK").checked, false); eq(by("label", "Loot:").checked, true)
    ns.OpenDisplay(); hit(by("label", "Show it")); eq(ForeverMascotFrame.shown, false); hit(by("label", "Less motion")); eq(ns.db.still, true)
    ns.OpenReactions(); hit(by("text", "Green or better")); eq(ns.db.lootQuality, 3); hit(by("text", "Blue or better")); hit(by("text", "Purple or better")); eq(ns.db.lootQuality, 0)
    ns.OpenDisplay(); hit(by("text", "Fades")); eq(ns.db.combat, "hide"); by("text", "Hides")
    ns.OpenOptions(); by("text", "Nib is level 2. 10 of 100 to level 3, which unlocks the Moss color.")
    local function pick(key) for _, w in ipairs(M.widgets) do if w.picker == key and w.pickerDropdown then return w end end end
    hit(pick("skin")); M.menu["Classic/Morel"](); eq(ns.db.skin, "morel")
    hit(pick("skin")); M.menu["Classic/Nib"](); eq(ns.db.skin, "nib"); ns.Set("skin", "coglet")
    hit(pick("color")); eq(M.menu["Moss"],nil); eq(M.menu["Frost"],nil); eq(ns.db.color,"own")
    hit(pick("hat")); M.menu["Quest marker"](); eq(ns.db.hat,"quest"); by("text","Quest marker")
    ns.db.xp = 3900; ns.UpdateOptions(); by("text", "Coglet is level 13. All level rewards are unlocked!")
end)

test("previews show each pose, even while dead", function()
    boot(quiet(), { dead = true })
    for kind, want in pairs({ level = "happy", loot = "wow", quest = "cheer", dead = "dead", ghost = "ghost", afk = "asleep", dance = "dance",
        wave = "wave", love = "love", dizzy = "dizzy", yawn = "yawn" }) do say("test " .. kind); eq(pose(), want); M.Wait(1.3) end
    M.Wait(6.1); eq(pose(), "dead"); say("test stroll"); assert(M.printed[1]:find("can't stroll"))
end)

test("a broken saved file falls back to the defaults", function()
    local ns = boot({ size = "big", x = "left", y = 5, hidden = "no", lootQuality = {}, xp = -5, zones = 3, perch = "moon", combat = "?" })
    eq(ns.db.size, 192); eq(ns.db.x, nil); eq(ns.db.hidden, false); eq(ns.db.lootQuality, 2); eq(ns.db.xp, 0); M.Wait(1)
end)

test("every skin, colour, hat and pose draws, and every picture asked for is there", function()
    local seen = {}
    local ns = boot(); local figure = ns.figure
    for _, still in ipairs({ false, true }) do
        for _, skin in ipairs(ns.SKINS) do for _, color in ipairs(ns.COLORS) do for hat in pairs(ns.HATS) do for name in pairs(ns.POSES) do
            figure:SetLook(skin.key, color.key, hat); figure:SetPose(name, { 1, 1, 1 }); M.now = M.now + 0.37; figure:Draw(still)
            for _, p in ipairs(M.Pictures()) do
                seen[p[1]] = true
                assert(p[6] >= 0 and p[6] <= 1.0001, name .. " alpha " .. p[1] .. p[6]); assert(p[4] > 0 and p[5] > 0, p[1])
            end
        end end end end
    end
    for name in pairs(seen) do assert(io.open(ADDON_DIR .. "/media/" .. name .. ".tga", "rb"), name):close() end
end)

test("local names, presets and journal migration preserve progress", function()
    local zones = { Durotar = true }; for i = 1, 10 do zones["Zone " .. i] = true end
    local ns = boot(quiet({ xp = 3900, zones = zones, nickname = "  My|Mascot  ", personality = "lively" }))
    eq(ns.Name(), "MyMascot"); eq(ns.db.xp, 3900); eq(ns.db.personality, "lively"); eq(ns.db.schema, 3)
    eq(#ns.db.journal, 0, "migration does not invent past dates")
    eq(ns.Unlocked("hat", "travelpin"), true); eq(ns.Unlocked("hat", "championpin"), true)
    say("name Luma the Great"); eq(ns.Name(), "Luma the Great")
    say("name " .. string.rep("x", 60)); eq(#ns.Name(), 24)
    say("name"); eq(ns.Name(), "Nib")
    ns.Set("hat", "travelpin"); assert(shows("hat-travelpin"))
    local ns = boot(quiet({ personality = "invalid", nickname = {} })); eq(ns.db.personality, "classic"); eq(ns.Name(), "Nib")
    eq(ns.Unlocked("hat", "travelpin"), false)
end)

test("adventure journal stays bounded and reward totals survive eviction and opt out", function()
    local ns = boot(quiet())
    for i = 1, 110 do ns.Record("quest") end
    eq(#ns.db.journal, 100); eq(ns.db.totals.quest, 110)
    eq(ns.db.journal[1].day, "2026-12-24"); eq(ns.db.journal[1].kind, "quest")
    for i = 1, 5 do ns.Record("boss") end
    eq(ns.Unlocked("hat", "championpin"), true)
    ns.Set("journalEnabled", false); ns.Record("quest"); eq(#ns.db.journal, 100); eq(ns.db.totals.quest, 111)
    say("journal"); assert(M.printed[#M.printed]:find("Quest") or M.printed[#M.printed]:find("Boss"))
    ns = boot(ns.db); eq(ns.db.totals.quest, 111); eq(ns.Unlocked("hat", "championpin"), true)
end)

test("activities: mount transitions, verified fishing loot and known crafting batches", function()
    local ns = boot(quiet(), { mounted = true })
    M.Fire("PLAYER_MOUNT_DISPLAY_CHANGED"); eq(ns.db.totals.mount, 0)
    M.player.mounted = false; M.Fire("PLAYER_MOUNT_DISPLAY_CHANGED")
    M.player.mounted = true; M.Fire("PLAYER_MOUNT_DISPLAY_CHANGED"); eq(ns.db.totals.mount, 1)
    M.Wait(4.1)
    M.player.fishingLoot = true; M.Fire("LOOT_OPENED"); eq(ns.db.totals.fishing, 0)
    M.Fire("UNIT_SPELLCAST_CHANNEL_START", "party1", "cast", 7620)
    M.Fire("LOOT_OPENED"); eq(ns.db.totals.fishing, 0)
    M.Fire("UNIT_SPELLCAST_CHANNEL_START", "player", "cast", 7620)
    M.player.fishingLoot = false; M.Fire("LOOT_OPENED"); eq(ns.db.totals.fishing, 0)
    M.player.fishingLoot = true; M.Fire("LOOT_OPENED"); M.Fire("LOOT_OPENED"); eq(ns.db.totals.fishing, 1)
    M.Wait(4.1)
    M.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "c1", 123); eq(ns.db.totals.craft, 0)
    M.Fire("TRADE_SKILL_SHOW"); M.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "wrong", 456); eq(ns.db.totals.craft, 0)
    M.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "c1", 123)
    M.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "c2", 123); eq(ns.db.totals.craft, 1)
    M.Fire("TRADE_SKILL_CLOSE"); M.Wait(13); M.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "c3", 123); eq(ns.db.totals.craft, 1)
end)

test("activities: dungeon requires explicit completion and health must be readable", function()
    local ns = boot(quiet())
    M.Fire("ENCOUNTER_END", 1, "Boss", 1, 5, 1); eq(ns.db.totals.dungeon, 0)
    M.Fire("LFG_COMPLETION_REWARD"); M.Fire("CHALLENGE_MODE_COMPLETED"); eq(ns.db.totals.dungeon, 1)
    M.Wait(7.1); M.Fire("PLAYER_REGEN_DISABLED")
    M.player.hp = M.SECRET; M.Fire("UNIT_HEALTH", "player")
    M.player.hp = 15; M.Fire("UNIT_HEALTH", "player"); eq(ns.db.totals.recovery, 0)
    M.Fire("PLAYER_REGEN_ENABLED"); eq(ns.db.totals.recovery, 0)
    M.player.hp = 70; M.Fire("UNIT_HEALTH", "player"); eq(ns.db.totals.recovery, 1)
    M.Fire("UNIT_HEALTH", "player"); eq(ns.db.totals.recovery, 1)
    ns.Set("activities", false); M.player.mounted = true; M.Fire("PLAYER_MOUNT_DISPLAY_CHANGED"); eq(ns.db.totals.mount, 0)
end)

test("optional activity events are skipped when the client reports them unsupported", function()
    local ns = boot(quiet(), { unsupportedEvents = { LFG_COMPLETION_REWARD = true, CHALLENGE_MODE_COMPLETED = true,
        PLAYER_MOUNT_DISPLAY_CHANGED = true, UNIT_HEALTH = true } })
    M.Fire("LFG_COMPLETION_REWARD"); M.Fire("CHALLENGE_MODE_COMPLETED"); eq(ns.db.totals.dungeon, 0)
    M.player.mounted = true; M.Fire("PLAYER_MOUNT_DISPLAY_CHANGED"); eq(ns.db.totals.mount, 0)
end)

test("social: opt-in action packets, rate limits, known roster only, no combat sends or echoes", function()
    local ns = boot(quiet(), { group = "party" }); M.Wait(1.5)
    hello("1;42;nib;own;none")
    local function packets() local n=0; for _, p in ipairs(M.sent) do if p:find(" 2;",1,true) then n=n+1 end end; return n end
    C_ChatInfo.PerformEmote("WAVE"); eq(packets(), 0)
    ns.Set("social", true); C_ChatInfo.PerformEmote("DANCE"); eq(packets(), 1)
    C_ChatInfo.PerformEmote("WAVE"); eq(packets(), 1)
    M.Wait(9)
    hello("2;dance", "Stranger-Realm"); eq(pose(), "idle")
    M.Fire("CHAT_MSG_ADDON", "ForeverMascot", "2;dance", "GUILD", "Bob-Realm"); eq(pose(), "idle")
    hello("2;dance"); eq(pose(), "dance"); eq(packets(), 1)
    M.Wait(4.1); hello("2;dance"); eq(pose(), "idle", "same sender cooldown")
    M.Fire("PLAYER_REGEN_DISABLED"); C_ChatInfo.PerformEmote("WAVE"); eq(packets(), 1)
    hello("2;dance"); M.Fire("ENCOUNTER_END", 1, "Boss", 1, 5, 1); eq(packets(), 1)
    M.Fire("PLAYER_REGEN_ENABLED"); eq(packets(), 2)
end)

test("skin flourishes are distinct and hold still in reduced-motion mode", function()
    local ns = boot(quiet())
    ns.Set("skin", "nib"); say("test love"); assert(shows("inkdrop"))
    ns.Set("skin", "pebble"); say("test love"); assert(shows("mossfleck"))
    ns.Set("skin", "wick"); assert(shows("flameglow"))
    ns.Set("skin", "coglet"); say("test dance"); M.Wait(.2)
    local a = M.ns.figure.tex.earl.turn[1]; M.Wait(.3); assert(M.ns.figure.tex.earl.turn[1] ~= a)
    ns.Set("still", true); local a = M.ns.figure.tex.earl.turn[1]; M.Wait(.3); eq(M.ns.figure.tex.earl.turn[1], a)
    ns.Set("skin", "morel"); ns.Set("still", false); say("test dance")
    local x = M.ns.figure.sx; M.Wait(.2); assert(M.ns.figure.sx ~= x)
end)

test("character profiles: account default, first copy, distinct characters, enable/disable retains appearance and shared progress", function()
    local a = { name = "Alex", realm = "Realm", guid = "Player-1234-ABCD" }
    local b = { name = "Alex", realm = "Realm Two", guid = "Player-5678-ABCD" }
    local ns = boot(quiet({ skin = "morel", color = "moss", hat = "fishing", nickname = "Shared", personality = "calm", xp = 1000 }), a)
    eq(ns.CharacterAppearanceEnabled(), false); eq(ns.Name(), "Shared")
    eq(next(ns.db.characterProfiles), nil, "default does not create a profile")
    eq(ns.SetCharacterAppearance(true), true)
    eq(ns.Get("skin"), "morel"); eq(ns.Get("color"), "moss"); eq(ns.Get("hat"), "fishing")
    eq(ns.Get("nickname"), "Shared"); eq(ns.Get("personality"), "calm")
    ns.Set("skin", "wick"); ns.Set("color", "frost"); ns.Set("hat", "wizard"); say("name Ember"); ns.Set("personality", "lively")
    eq(ns.Name(), "Ember"); eq(ns.db.skin, "morel"); eq(ns.db.nickname, "Shared")
    ns.Gain(10); ns.Record("quest"); ns.Set("still", true); ns.Set("size", 152)
    local db = ns.db; eq(db.xp, 1010); eq(db.totals.quest, 1); eq(db.still, true); eq(db.size, 152)
    ns = boot(db, b); eq(ns.CharacterAppearanceEnabled(), false); eq(ns.Name(), "Shared")
    ns.SetCharacterAppearance(true); ns.Set("skin", "coglet"); say("name Bolt")
    eq(ns.db.xp, 1010); eq(ns.db.totals.quest, 1); eq(ns.db.still, true); eq(ns.db.size, 152)
    ns = boot(db, a); eq(ns.CharacterAppearanceEnabled(), true); eq(ns.Name(), "Ember")
    eq(ns.Get("skin"), "wick"); eq(ns.Get("color"), "frost"); eq(ns.Get("hat"), "wizard"); eq(ns.Get("personality"), "lively")
    ns.SetCharacterAppearance(false); eq(ns.Name(), "Shared"); ns.Set("skin", "pebble")
    ns.SetCharacterAppearance(true); eq(ns.Name(), "Ember"); eq(ns.Get("skin"), "wick")
    ns.CopyAccountAppearance(); eq(ns.Name(), "Pebble"); eq(ns.Get("skin"), "pebble"); eq(ns.Get("personality"), "calm")
    ns = boot(db,b); eq(ns.Name(),"Bolt"); eq(ns.Get("skin"),"coglet")
end)

test("character profiles: full-name realm fallback, GUID alias migration and ambiguous reuse fail safely", function()
    local a = { name = "Same", realm = "Home Realm" }
    local ns = boot(quiet(),a); ns.SetCharacterAppearance(true); say("name First")
    local db = ns.db
    ns = boot(db,{name="Same",realm="Other Realm"}); eq(ns.CharacterAppearanceEnabled(),false)
    ns = boot(db,{name="Same",realm="HomeRealm",guid="Player-101-AAAA"}); eq(ns.Name(),"First")
    ns = boot(db,a); eq(ns.Name(),"First")
    ns = boot(db,{name="Same",realm="HomeRealm",guid="Player-101-BBBB"}); eq(ns.CharacterAppearanceEnabled(),false)
    ns.SetCharacterAppearance(true); say("name Second")
    ns = boot(db,a); eq(ns.CharacterAppearanceAvailable(),false,"ambiguous reused identity")
    eq(ns.SetCharacterAppearance(true),false); eq(ns.Name(),"Nib")
    ns = boot(db,{name="Same",realm="HomeRealm",guid="Player-101-AAAA"}); eq(ns.Name(),"First")
    ns = boot(db,{name="Same",realm="",guid="Player-101-BBBB"}); eq(ns.Name(),"Second","GUID realm ID fallback")
end)

test("character identity unavailable keeps account look and never creates anonymous shared profile", function()
    local ns = boot(quiet({nickname="Shared"}),{noIdentity=true})
    eq(ns.CharacterAppearanceAvailable(),false); eq(ns.CharacterAppearanceEnabled(),false)
    eq(ns.SetCharacterAppearance(true),false); eq(next(ns.db.characterProfiles),nil)
    eq(ns.Name(),"Shared"); eq(ns.CopyAccountAppearance(),false)
    M.player.noIdentity=false; M.player.name="Later"; M.player.realm="Realm"; M.Fire("PLAYER_ENTERING_WORLD")
    eq(ns.CharacterAppearanceAvailable(),true); eq(ns.CharacterAppearanceEnabled(),false)
    ns.SetCharacterAppearance(true); eq(ns.Name(),"Shared")
end)

test("character profile settings UI changes actual look and party packet contains appearance only", function()
    local ns=boot(quiet({xp=1000,nickname="AccountPrivate"}),{name="Hero",realm="Realm",group="party",guid="Player-10-AAAA"})
    M.ns.OpenOptions()
    local toggle, copy, nextSkin
    for _, w in ipairs(M.widgets) do
        if w.label=="Use a separate mascot for this character" then toggle=w end
        if w.text=="Copy account appearance" then copy=w end
        if w.picker=="skin" and w.pickerDropdown then nextSkin=w end
    end
    assert(toggle and copy and nextSkin)
    eq(toggle.checked,false); eq(copy.enabled,false)
    toggle.checked=true; toggle.scripts.OnClick(toggle); eq(copy.enabled,true)
    nextSkin.scripts.OnClick(nextSkin); M.menu["Classic/Morel"](); eq(ns.Get("skin"),"morel"); eq(ns.db.skin,"nib")
    ns.Set("color","moss"); ns.Set("hat","fishing"); say("name SoloPrivate"); ns.Set("personality","calm")
    M.Wait(4)
    local last=M.sent[#M.sent]
    assert(last:match("^ForeverMascot PARTY 1;%d+;morel;moss;fishing$"),last)
    assert(not last:find("SoloPrivate",1,true)); assert(not last:find("Hero",1,true)); assert(not last:find("Realm",1,true))
    copy.scripts.OnClick(copy); eq(ns.Get("skin"),"nib"); eq(ns.Name(),"AccountPrivate")
    toggle.checked=false; toggle.scripts.OnClick(toggle); eq(copy.enabled,false)
    M.Wait(4); assert(M.sent[#M.sent]:match("^ForeverMascot PARTY 1;%d+;nib;own;none$"))
end)

local function allDiscovered(db)
    db = db or {}
    db.discoveredMascots = { azurky=true, azurewhelpling=true, prairiewolfpup=true, ashfang=true, scrapwing=true, bristle=true }
    return db
end
test("expanded catalogue preserves legacy keys and character/account isolation", function()
    local ns = boot(quiet(allDiscovered({ skin = "coglet", xp = 1000, color = "moss", hat = "fishing" })))
    eq(#ns.SKINS,59); eq(ns.Name(),"Coglet")
    ns.SetCharacterAppearance(true)
    local f=ForeverMascotFrame; f.scripts.OnMouseUp(f,"RightButton")
    M.menu["Mascot/Original creatures/Cinderclaw"](); eq(ns.Get("skin"),"cinderclaw"); eq(ns.db.skin,"coglet")
    assert(shows("cinderclaw")); eq(shows("nib-moss-shell"),false)
    M.menu["Mascot/Azeroth companions/A–F/Azurky"](); eq(ns.Get("skin"),"azurky")
    eq(ns.Get("color"),"moss"); eq(ns.Get("hat"),"fishing")
    local s,c,h=ns.Look(); eq(s,"azurky");eq(c,"own");eq(h,nil)
    ns.SetCharacterAppearance(false); eq(ns.Get("skin"),"coglet")
    ns.SetCharacterAppearance(true); eq(ns.Get("skin"),"azurky")
    ns.Set("skin","ashfang"); s,c,h=ns.Look();eq(c,"moss");eq(h,"fishing")
end)

test("five new sprites animate distinct poses and less motion holds still",function()
    local ns=boot(quiet(allDiscovered()))
    for _, key in ipairs({"cinderclaw","ashfang","scrapwing","wisp","bristle"}) do
        ns.Set("skin",key); say("test dance"); assert(shows(key)); eq(shows("nib-own-shell"),false)
        M.Wait(.23); local before=shows(key); M.Wait(.31); local after=shows(key)
        assert(before[2]~=after[2] or before[3]~=after[3] or before[10]~=after[10],key)
        ns.Set("still",true); before=shows(key); M.Wait(.25);after=shows(key)
        eq(before[2],after[2]);eq(before[3],after[3]);eq(before[10],after[10])
        ns.Set("still",false)
    end
end)

test("all curated native models resolve allowlisted species IDs, load, pause and switch back",function()
    local ns=boot(quiet(allDiscovered()))
    for _, skin in ipairs(ns.SKINS) do if skin.species then
        if ns.DISCOVERIES[skin.key] then ns.db.discoveredMascots[skin.key]=true end
        ns.Set("skin",skin.key); local model=ns.figure.nativeModel
        eq(model.display,skin.species+100000);eq(ns.figure.nativeReady,true);eq(shows("nib-own-shell"),false)
        ns.Set("still",true);eq(model.paused,true);ns.Set("still",false);eq(model.paused,false)
        say("test dance"); M.Wait(.2);assert(model.point)
        ns.Set("skin","nib");eq(model.shown,false);assert(shows("nib-own-shell"))
    end end
end)

test("native animation capability is checked per model and unsupported or secret anims fall back safely",function()
    local ns=boot(quiet({skin="azurky"}),{modelAnimations={[69]=true,[67]=true}})
    local model=ns.figure.nativeModel
    eq(model.animation,0);say("test dance");eq(model.animation,69)
    ns.Set("still",true);eq(model.paused,true);ns.Set("still",false);eq(model.paused,false)
    say("test wave");eq(model.animation,67)
    say("test level");eq(model.animation,0)
    ns=boot(quiet({skin="azurewhelpling"}),{secretAnimation=true});eq(ns.figure.nativeModel.animation,nil)
    say("test dance");eq(ns.figure.nativeModel.animation,nil);eq(ns.figure.nativeReady,true)
end)

test("native async load, failure fallback and secret IDs stay safe",function()
    local ns=boot(quiet({skin="azurky"}),{modelDelay=2});assert(shows("nib-own-shell"));eq(ns.figure.nativeReady,false)
    M.Wait(2.1);eq(ns.figure.nativeReady,true);eq(shows("nib-own-shell"),false)
    ns=boot(quiet({skin="eagleowl"}),{secretDisplay=true});eq(ns.figure.nativeModel.creature,7556);eq(ns.figure.nativeReady,true)
    ns=boot(quiet({skin="babycrocolisk"}),{missingDisplayModel=true});assert(shows("nib-own-shell"))
    M.Wait(8.2);eq(ns.figure.nativeModel.creature,273391);eq(ns.figure.nativeReady,true)
    ns=boot(quiet({skin="prairiewolfpup"}),{missingModel=true});M.Wait(16.2)
    eq(ns.figure.nativeReady,false);eq(ns.figure.nativeModel.shown,false);assert(shows("nib-own-shell"));eq(ns.Get("skin"),"prairiewolfpup")
    ns=boot(quiet({skin="spectralbearcub"}),{noModelFrame=true});assert(shows("nib-own-shell"));eq(ns.Get("skin"),"spectralbearcub")
end)

test("native model lost while visible returns to fallback and reloads without changing selection",function()
    local ns=boot(quiet({skin="azurky"}),{modelDelay=.3})
    M.Wait(.4);eq(ns.figure.nativeReady,true)
    ns.figure.nativeModel:ClearModel()
    M.Wait(1.95);eq(ns.figure.nativeReady,false);assert(shows("nib-own-shell"))
    M.Wait(.4);eq(ns.figure.nativeReady,true);eq(ns.Get("skin"),"azurky")
end)

test("party visitors accept new known looks, reject unknown, preserve native cosmetics locally",function()
    local ns=boot(quiet({skin="azurky",color="moss",hat="fishing",xp=1000}),{group="party"})
    M.Wait(4)
    assert(M.sent[#M.sent]:match("^ForeverMascot PARTY 1;%d+;azurky;own;none$"))
    hello("1;42;scrapwing;own;none");eq(friends(),1)
    hello("1;43;azurewhelpling;own;none");eq(friends(),1)
    hello("1;44;notamodel;own;none","Cara-Realm");eq(friends(),1)
    eq(ns.Get("color"),"moss");eq(ns.Get("hat"),"fishing")
end)

test("discovery choices start locked, settings show clues, direct change cannot equip",function()
    local ns=boot(quiet({xp=1000,zones={Winterspring=true,Durotar=true,Westfall=true}}))
    local n=0;for _, skin in ipairs(ns.SKINS) do if ns.Unlocked("skin",skin.key) then n=n+1 end end
    eq(n,10);eq(ns.db.totals.discovery,0)
    eq(ns.Set("skin","bristle"),false);eq(ns.Get("skin"),"nib")
    local f=ForeverMascotFrame;f.scripts.OnMouseUp(f,"RightButton")
    eq(M.menu["Mascot/Original creatures/Bristle ("..ns.DISCOVERIES.bristle.clue..")/off"],nil)
    eq(M.menu["Mascot/Original creatures/Bristle"],nil)
    M.ns.OpenOptions()
    ns.Set("skin","cinderclaw")
    local nextSkin
    for _,w in ipairs(M.widgets) do if w.picker=="skin" and w.pickerDropdown then nextSkin=w end end
    assert(nextSkin);nextSkin.scripts.OnClick(nextSkin)
    eq(ns.Get("skin"),"cinderclaw")
    eq(M.menu["Original creatures/Ashfang"],nil)
    ns.OpenCatalogue("all")
    local locked,clue
    for _,row in ipairs(ForeverMascotCatalogue.catalogueRows) do
        if row.key=="ashfang" then locked=row.select.text=="Locked" and not row.select.enabled;clue=row.clue.text==ns.DISCOVERIES.ashfang.clue end
    end
    assert(locked and clue)
    nextSkin.scripts.OnClick(nextSkin);M.menu["Original creatures/Wisp"]();eq(ns.Get("skin"),"wisp")
end)

test("all six discoveries require actual matching map or party instance, one notification and journal entry",function()
    local ns=boot(quiet())
    local cases={{"azer",1452,nil,"azurewhelpling",2},{ "barr",1413,nil,"prairiewolfpup",1 },{ "west",1436,nil,"azurky",1 },
        {"duro",1411,nil,"bristle",1},{"keep",nil,33,"ashfang",1},{"gnom",nil,90,"scrapwing",4}}
    for _,c in ipairs(cases) do
        M.player.mapID=c[2];M.player.instanceID=c[3];M.player.instanceKind=c[3] and "party" or "none"
        M.zone=c[1];local before=ns.db.totals.discovery;local messages=#M.printed
        M.Fire("ZONE_CHANGED_NEW_AREA")
        eq(ns.Unlocked("skin",c[4]),true);eq(ns.db.totals.discovery,before+c[5]);eq(#M.printed,messages+1)
        local found
        for _,e in ipairs(ns.db.journal) do if e.kind=="discovery" and e.skin==c[4] then found=e end end
        assert(found);assert(ns.JournalTitle(found):find(ns.Skin(c[4]).title,1,true))
        M.Fire("ZONE_CHANGED");M.Wait(2.6);eq(ns.db.totals.discovery,before+c[5]);eq(#M.printed,messages+1)
    end
    eq(ns.Get("skin"),"nib","do not auto equip")
    local db=ns.db;ns=boot(db,{name="Alt",realm="Other"});eq(ns.db.totals.discovery,10)
    for _,c in ipairs(cases) do eq(ns.Unlocked("skin",c[4]),true) end
    eq(#M.printed,0);say("journal");assert(table.concat(M.printed," "):find("Discovered Scrapwing",1,true))
end)

test("discovery migration keeps selected account and enabled/disabled profiles without fake journal or notice",function()
    local ns=boot(quiet({skin="ashfang",xp=1000,color="moss",hat="fishing",nickname="Shared",
        characterProfiles={["guid:player-1234-aaaa"]={skin="azurky",enabled=true,nickname="Alt"},
            ["guid:player-5678-bbbb"]={skin="bristle",enabled=false}}}),{guid="Player-1234-AAAA"})
    eq(ns.Unlocked("skin","ashfang"),true);eq(ns.Unlocked("skin","azurky"),true);eq(ns.Unlocked("skin","bristle"),true)
    eq(ns.Unlocked("skin","scrapwing"),false);eq(ns.Get("skin"),"azurky");eq(ns.db.totals.discovery,0);eq(#ns.db.journal,0);eq(#M.printed,0)
    local db=ns.db;ns=boot(db,{guid="Player-5678-BBBB"});eq(ns.Get("skin"),"ashfang")
    ns.SetCharacterAppearance(true);eq(ns.Get("skin"),"bristle")
    ns.SetCharacterAppearance(false);eq(ns.Get("skin"),"ashfang")
    eq(ns.Get("color"),"moss");eq(ns.Get("hat"),"fishing");eq(ns.db.xp,1000)
    -- Migration is not a general unlock bypass when non-grandfathered saved selections are edited later.
    db.skin="scrapwing";ns=boot(db,{});eq(ns.Unlocked("skin","scrapwing"),false);eq((ns.Look()),"nib")
end)

test("location detection fails closed on unavailable/secret/incorrect context and retries transient reads",function()
    local ns=boot(quiet(),{mapID=M.SECRET,instanceKind="none"})
    eq(ns.db.totals.discovery,0)
    M.player.mapID=1411;M.player.instanceKind="pvp";M.Fire("ZONE_CHANGED");eq(ns.Unlocked("skin","bristle"),false)
    M.player.instanceKind="none";M.player.mapID=nil;M.player.instanceID=33;M.Fire("ZONE_CHANGED")
    eq(ns.Unlocked("skin","ashfang"),false)
    M.player.instanceKind="party";M.player.instanceID=M.SECRET;M.player.mapID=1452;M.Fire("ZONE_CHANGED")
    eq(ns.Unlocked("skin","ashfang"),false);eq(ns.Unlocked("skin","azurewhelpling"),false)
    M.player.instanceKind=M.SECRET;M.Fire("ZONE_CHANGED");eq(ns.db.totals.discovery,0)
    M.player.instanceKind="none";M.player.mapError=true;M.Fire("ZONE_CHANGED")
    M.player.mapError=false;M.player.mapID=1452;M.Wait(1);eq(ns.Unlocked("skin","azurewhelpling"),true)
    eq(ns.Get("skin"),"nib")
end)

test("discovery journal opt-out and shared visitor preview never unlock local skin",function()
    local ns=boot(quiet({journalEnabled=false}),{group="party"})
    hello("1;42;scrapwing;own;none");eq(friends(),1);eq(ns.Unlocked("skin","scrapwing"),false)
    M.player.instanceKind="party";M.player.instanceID=90;M.Fire("PLAYER_ENTERING_WORLD")
    eq(ns.Unlocked("skin","scrapwing"),true);eq(ns.db.totals.discovery,4);eq(#ns.db.journal,0)
    ns.SetCharacterAppearance(true);ns.Set("skin","scrapwing");eq(ns.db.skin,"nib");eq(ns.Get("skin"),"scrapwing")
    M.Wait(4);assert(M.sent[#M.sent]:match("^ForeverMascot PARTY 1;%d+;scrapwing;own;none$"))
end)

test("custom packs register safe labels and fixed paths; missing pack preserves character choice",function()
    local packs={{"my_dragon","My Dragon"},{"my_dragon","Collision"},{"../bad","Bad"},{"ok","Bad|name"},{"wow","Good Pet"}}
    local ns=boot(quiet({xp=1000,skin="customsprite:my_dragon"}),{packs=packs,guid="Player-1234-ABCD",group="party"})
    eq(M.packResults[1],true);eq(M.packResults[2],false);eq(M.packResults[3],false);eq(M.packResults[4],false);eq(M.packResults[5],true)
    eq(ns.Get("skin"),"customsprite:my_dragon");eq(ns.figure.tex.sprite.file,"Interface\\AddOns\\ForeverMascot_Custom_my_dragon\\mascot.tga")
    ns.SetCharacterAppearance(true);ns.Set("skin","customsprite:wow");say("name My Private Pet");M.Wait(4)
    assert(M.sent[#M.sent]:match("^ForeverMascot PARTY 1;%d+;nib;own;none$"))
    local db=ns.db
    ns=boot(db,{guid="Player-1234-ABCD"});eq(ns.Get("skin"),"customsprite:wow");eq((ns.Look()),"nib")
    ns.CopyAccountAppearance();eq(ns.Get("skin"),"customsprite:my_dragon")
    ns=boot(db,{guid="Player-1234-ABCD",packs=packs});eq(ns.Get("skin"),"customsprite:my_dragon")
    eq((ns.Look()),"customsprite:my_dragon");eq(ns.Name(),"My Dragon")
    eq(ForeverMascot_RegisterCustomSprite("late","Late"),false)
end)

test("custom native model adoption validates actual readable NPC and persists local per-character selection",function()
    local ns=boot(quiet(),{guid="Player-1234-ABCD",targetGUID="Creature-0-12-34-56-12345-ABCDEF",group="party"})
    ns.SetCharacterAppearance(true);say("adopt");eq(ns.Get("skin"),"nib")
    M.Wait(.3);eq(ns.Get("skin"),"customcreature:12345");eq(ns.db.skin,"nib")
    eq(ns.db.customModels["customcreature:12345"].id,12345);eq(ns.figure.nativeModel:GetDisplayInfo(),212345)
    say("name Secret Pet");M.Wait(4);assert(M.sent[#M.sent]:match("^ForeverMascot PARTY 1;%d+;nib;own;none$"))
    assert(not table.concat(M.sent," "):find("12345",1,true))
    local db=ns.db;ns=boot(db,{guid="Player-1234-ABCD"});eq(ns.Get("skin"),"customcreature:12345");eq(ns.Name(),"Secret Pet")
    ns.SetCharacterAppearance(false);eq(ns.Get("skin"),"nib")
    local ns=boot(db,{guid="Player-9999-AAAA"});eq(ns.Get("skin"),"nib");assert(ns.Skin("customcreature:12345"))
end)

test("custom manual creature/display choices fail closed, preserve previous on missing and wrong IDs",function()
    local ns=boot(quiet())
    say("display 1234");M.Wait(.3);eq(ns.Get("skin"),"customdisplay:1234");eq(ns.figure.nativeModel.display,1234)
    say("creature 1234");M.Wait(.3);eq(ns.Get("skin"),"customcreature:1234");assert(ns.db.customModels["customdisplay:1234"])
    for _,v in ipairs({"0","-1","2147483648","1e3","12junk","12;foo","../1","12345678901"}) do
        eq(ns.ImportModel("creature",v),false)
    end
    M.player.missingModel=true;say("display 555");M.Wait(8.2)
    eq(ns.Get("skin"),"customcreature:1234");eq(ns.db.customModels["customdisplay:555"],nil)
    M.player.missingModel=false;M.player.wrongDisplay=true
    say("display 666");M.Wait(8.2);eq(ns.Get("skin"),"customcreature:1234")
    eq(ns.db.customModels["customdisplay:666"],nil)
    M.player.wrongDisplay=false;M.player.targetGUID=M.SECRET;eq(ns.AdoptTarget(),false)
    M.player.targetGUID="Player-1234-ABCD";eq(ns.AdoptTarget(),false)
    M.player.targetGUID="Pet-0-12-34-56-7547-ABCDEF";eq(ns.AdoptTarget(),false)
    M.player.targetGUID="Creature-0-12-34-56-7547-ABCDEF";M.player.targetPlayer=true;eq(ns.AdoptTarget(),false)
end)

test("custom model settings buttons use validated input and never send custom IDs or names",function()
    local ns=boot(quiet(),{targetGUID="Creature-0-12-34-56-12346-ABCDEF"})
    M.ns.OpenCustom()
    local input,display,adopt
    for _,w in ipairs(M.widgets) do
        if w.kind=="EditBox" and w.parent==ForeverMascotCustom then input=w end
        if w.text=="Use display ID" then display=w end
        if w.text=="Adopt Target" then adopt=w end
    end
    assert(input and display and adopt)
    input:SetText("456");display.scripts.OnClick(display);M.Wait(.3)
    eq(ns.Get("skin"),"customdisplay:456")
    adopt.scripts.OnClick(adopt);M.Wait(.3);eq(ns.Get("skin"),"customcreature:12346")
end)

test("custom adoption reserves all curated NPCs, dynamic display variants and verified aliases; unknown fails closed",function()
    local ns=boot(quiet(),{displayVariants={[5179]={105179,998877}},creatureDisplay={[12345]=998877}})
    for _,skin in ipairs(ns.SKINS) do if skin.species then
        eq(ns.ImportModel("creature",tostring(skin.creature)),false)
        eq(ns.ImportModel("display",tostring(skin.species+100000)),false)
    end end
    eq(ns.ImportModel("display","998877"),false)
    M.player.targetGUID="Creature-0-12-34-56-275487-ABCDE";eq(ns.AdoptTarget(),false)
    assert(M.printed[#M.printed]:find("Clue:",1,true));eq(ns.Unlocked("skin","azurky"),false)
    eq(ns.ImportModel("creature","12345"),true);M.Wait(.3);eq(ns.Get("skin"),"nib")
    eq(ns.db.customModels["customcreature:12345"],nil)
    M.player.targetGUID="Creature-0-12-34-56-12345-ABCDE";eq(ns.AdoptTarget(),true);M.Wait(.3)
    eq(ns.Get("skin"),"nib");eq(ns.db.customModels["customcreature:12345"],nil)
    ns=boot(quiet(),{noJournal=true});eq(ns.ImportModel("display","56789"),true);M.Wait(.3)
    eq(ns.Get("skin"),"nib");eq(ns.db.customModels["customdisplay:56789"],nil)
    M.player.noJournal=false;eq(ns.ImportModel("display","56789"),true);M.Wait(.3)
    eq(ns.Get("skin"),"customdisplay:56789")
end)

test("missing pack texture and concurrent appearance change fail safely",function()
    local ns=boot(quiet({skin="customsprite:my_pet"}),{packs={{"my_pet","My Pet"}},missingTexture=true})
    eq(ns.Get("skin"),"customsprite:my_pet");assert(shows("nib-own-shell"));eq(ns.figure.tex.sprite.shown,false)
    ns=boot(quiet({skin="customsprite:my_pet"}),{packs={{"my_pet","My Pet"}},texturePending=true})
    assert(shows("nib-own-shell"));eq(ns.figure.tex.sprite.alpha,0)
    M.player.texturePending=false;M.Wait(.1);eq(ns.figure.tex.sprite.alpha,1);eq(shows("nib-own-shell"),false)
    ns=boot(quiet(),{modelDelay=1});say("display 12345");ns.Set("skin","morel");M.Wait(2.1)
    assert(ns.Skin("customdisplay:12345"));eq(ns.Get("skin"),"morel")
end)

test("49 curated entries have stable unique species and NPC IDs; original six retained and new rows gated",function()
    local ns=boot(quiet());local species,npcs,keys,n={}, {}, {},0
    for _,s in ipairs(ns.SKINS) do if s.species then
        assert(not species[s.species] and not npcs[s.creature] and not keys[s.key]);species[s.species]=true;npcs[s.creature]=true;keys[s.key]=true;n=n+1
        if s.expanded then assert(ns.DISCOVERIES[s.key] and not ns.Unlocked("skin",s.key)) end
    end end
    eq(n,49);eq(#ns.DISCOVERY_ORDER,49)
    for _,k in ipairs({"azurky","azurewhelpling","prairiewolfpup","eagleowl","spectralbearcub","babycrocolisk"}) do assert(keys[k]) end
    eq(ns.Unlocked("skin","eagleowl"),true);eq(ns.Unlocked("skin","azurky"),false)
    eq(ns.ImportModel("creature","259842"),false);assert(M.printed[#M.printed]:find("Tree Frog",1,true))
end)

test("expanded location discovery uses exact zone and dungeon context and consolidates related unlocks",function()
    local ns=boot(quiet(),{mapID=1435})
    for _,k in ipairs({"emeraldwhelpling","weevilknievel"}) do eq(ns.Unlocked("skin",k),true) end
    eq(ns.db.totals.discovery,2);eq(#M.printed,1)
    M.player.mapID=1453;M.Fire("ZONE_CHANGED_NEW_AREA");eq(ns.Unlocked("skin","whitekitten"),true)
    M.player.mapID=1426;M.Fire("ZONE_CHANGED_NEW_AREA")
    for _,k in ipairs({"arctichare","brownrabbit","snowshoerabbit"}) do eq(ns.Unlocked("skin",k),true) end
    M.player.instanceKind="none";M.player.instanceID=229;M.Fire("ZONE_CHANGED");eq(ns.Unlocked("skin","worgpup"),false)
    M.player.instanceKind="party";M.Fire("ZONE_CHANGED_NEW_AREA");eq(ns.Unlocked("skin","worgpup"),true);eq(ns.Unlocked("skin","smolderwebhatchling"),true)
    M.player.instanceID=2974;M.Fire("PLAYER_ENTERING_WORLD");eq(ns.Unlocked("skin","wiltedlashling"),true)
    M.player.instanceKind="none";M.player.instanceID=nil;M.player.mapID=2548;M.Fire("ZONE_CHANGED_NEW_AREA")
    eq(ns.Unlocked("skin","bronzewhelpling"),true);eq(ns.Unlocked("skin","hippogryphhatchling"),true);eq(ns.Unlocked("skin","flowerylashling"),true)
end)

test("catalogue search and scrolling keep locks and avoid eager model frames",function()
    local ns=boot(quiet());say("catalogue");eq(M.opened,"Mascot catalogue")
    local page=ForeverMascotCatalogue;page:Show();eq(#page.catalogueRows,49)
    local function modelsSeen() local n=0;for _,w in ipairs(M.widgets) do if w.kind=="PlayerModel" then n=n+1 end end;return n end
    eq(modelsSeen(),0)
    local search=page.catalogueSearch;search:SetText("whelp");search.scripts.OnTextChanged(search)
    eq(page.catalogueRows[1].name.text,"Azure Whelpling")
    eq(page.catalogueRows[1].select.enabled,false)
    search:SetText("%[");search.scripts.OnTextChanged(search);eq(page.catalogueRows[1].key,nil)
    search:SetText("eagle owl");search.scripts.OnTextChanged(search);eq(page.catalogueRows[1].select.enabled,true)
    page.catalogueRows[1].select.scripts.OnClick(page.catalogueRows[1].select);eq(ns.Get("skin"),"eagleowl");assert(modelsSeen()>0)
    search:SetText("");search.scripts.OnTextChanged(search)
    local scroll=page.catalogueScroll
    assert(scroll:GetVerticalScrollRange()>0)
    scroll.scripts.OnMouseWheel(scroll,-1);assert(scroll:GetVerticalScroll()>0)
    assert(page.catalogueRows[49].key)
end)

test("verified duplicate primary display hidden from curated selection without changing original six",function()
    local ns=boot(quiet(),{displayVariants={[52]={105179}}})
    eq(ns.Skin("anconachicken").duplicateOf,"azurky")
    eq(ns.Unlocked("skin","anconachicken"),false);eq(ns.ImportModel("creature","7394"),false)
    M.player.mapID=1441;M.Fire("ZONE_CHANGED_NEW_AREA");eq(ns.Unlocked("skin","azurky"),false);eq(ns.db.totals.discovery,0)
    ns.OpenCatalogue("Azeroth companions");local box=ForeverMascotCatalogue.catalogueSearch
    box:SetText("ancona");box.scripts.OnTextChanged(box);eq(ForeverMascotCatalogue.catalogueRows[1].key,nil)
end)

test("late readable duplicate data preserves an already discovered identical choice",function()
    local ns=boot(quiet({skin="anconachicken",discoveredMascots={anconachicken=true},discoveryMigration=1}),{noJournal=true})
    eq(ns.Get("skin"),"anconachicken");eq(ns.Unlocked("skin","anconachicken"),true)
    M.player.noJournal=false;M.player.displayVariants={[52]={105179}}
    eq(ns.ImportModel("display","105179"),false);M.Wait(.1)
    eq(ns.Get("skin"),"azurky");eq(ns.Unlocked("skin","azurky"),true);eq(ns.db.totals.discovery,0)
end)

test("previously adopted corresponding catalogue NPC/display and saved profiles migrate only matching choices",function()
    local old={skin="customcreature:7394",discoveryMigration=1,xp=500,
        customModels={["customcreature:7394"]={kind="creature",id=7394},
            ["customdisplay:100058"]={kind="display",id=100058},["customcreature:12345"]={kind="creature",id=12345}},
        characterProfiles={["guid:player-1111-aaaa"]={skin="customdisplay:100058",enabled=false,nickname="My Dragon"}}}
    local ns=boot(quiet(old),{guid="Player-1111-AAAA"})
    eq(ns.Get("skin"),"anconachicken");eq(ns.Unlocked("skin","anconachicken"),true)
    eq(ns.Unlocked("skin","crimsonwhelpling"),true);eq(ns.Unlocked("skin","emeraldwhelpling"),false)
    eq(ns.db.totals.discovery,0);eq(#M.printed,0);eq(#ns.db.journal,0);eq(ns.db.xp,500)
    ns.SetCharacterAppearance(true);eq(ns.Get("skin"),"crimsonwhelpling");eq(ns.Name(),"My Dragon")
    assert(ns.Skin("customcreature:12345"));eq(ns.Skin("customcreature:7394"),nil)
end)

test("prior adopted alternate NPC display migrates only when its actual loaded display proves match",function()
    local ns=boot(quiet({skin="customcreature:12345",discoveryMigration=1,customModels={["customcreature:12345"]={kind="creature",id=12345}}}),
        {creatureDisplay={[12345]=100058}})
    eq(ns.Get("skin"),"customcreature:12345")
    M.Wait(.1);eq(ns.Get("skin"),"crimsonwhelpling");eq(ns.Unlocked("skin","crimsonwhelpling"),true)
    eq(ns.db.totals.discovery,0);eq(ns.db.customModels["customcreature:12345"],nil)
end)

test("past discovery: exact prior localized zone names grant only unique verified zone maps; today's name not history",function()
    local ns=boot(quiet({zones={["Durotar"]=true,["Eine andere Sprache"]=true,["Gnomeregan"]=true,["Westfall"]=true}}),
        {mapNames={[1411]="Durotar",[1436]="Westfall",[1452]="Winterquell"},extraMapRows={{mapID=9999,name="Westfall",mapType=4}}})
    M.Wait(15)
    eq(ns.Unlocked("skin","bristle"),true);eq(ns.Unlocked("skin","azurky"),false,"ambiguous name")
    eq(ns.Unlocked("skin","scrapwing"),false,"dungeon name outside is not instance")
    eq(ns.Unlocked("skin","azurewhelpling"),false,"locale mismatch")
    eq(ns.db.totals.historical,1);eq(ns.db.totals.discovery,0);eq(#M.printed,1)
    local entry=ns.db.journal[#ns.db.journal];eq(entry.kind,"historical");eq(entry.skin,"bristle");eq(entry.reason,"name")
    assert(ns.JournalTitle(entry):find("Past discovery credited",1,true))
    ns=boot(quiet(),{mapNames={[1411]="Durotar"}});M.Wait(15)
    eq(ns.db.zones.Durotar,true);eq(ns.Unlocked("skin","bristle"),false,"new unsupported current name not historical")
    ns=boot(quiet({zones={Durotar=true}}),{mapNames={[1411]="Durotar"},omitMap=1436});M.Wait(15)
    eq(ns.Unlocked("skin","bristle"),false,"incomplete tree")
end)

test("past discovery: full exact zone achievement grants, partial/secret/wrong ID do not",function()
    local ns=boot(quiet(),{achievementResults={[857]=true,[802]=false,[728]=M.SECRET,[750]={id=999,done=true}},
        criteria={[802]={{kind=43,done=true,asset=123}}}})
    M.Wait(15);eq(ns.Unlocked("skin","azurewhelpling"),true);eq(ns.Unlocked("skin","tranquilmechanicalyeti"),true)
    eq(ns.Unlocked("skin","azurky"),false);eq(ns.Unlocked("skin","bristle"),false);eq(ns.Unlocked("skin","prairiewolfpup"),false)
    eq(ns.db.totals.historical,2);eq(ns.Get("skin"),"nib");eq(#M.printed,1)
    assert(ns.db.discoveryEvidence.maps[1452]);eq(ns.db.journal[#ns.db.journal].reason,"explore")
    local db=ns.db;ns=boot(db,{name="Alt",realm="Other",achievementResults={[728]=true}})
    M.Wait(15);eq(ns.Unlocked("skin","azurewhelpling"),true);eq(ns.Unlocked("skin","bristle"),true);eq(ns.db.totals.historical,3)
    local n=#ns.db.journal;M.Fire("PLAYER_ENTERING_WORLD");M.Wait(15);eq(#ns.db.journal,n);eq(#M.printed,1)
end)

test("past discovery: typed completed dungeon criteria only exact achievement/asset; full groups safe fallback",function()
    local ns=boot(quiet(),{achievementResults={[62032]=true,[62031]=false,[62033]=false},
        criteria={[62031]={{kind=0,done=true,asset=639},{kind=0,done=false,quantity=99,asset=4275},{kind=0,done=true,asset=247234}},
            [62033]={{kind=43,done=true,asset=247234},{kind=0,done=M.SECRET,asset=247234},{kind=0,done=true,asset=9568}}}})
    M.Wait(15)
    eq(ns.Unlocked("skin","greenwingmacaw"),true);eq(ns.Unlocked("skin","siamese"),true)
    eq(ns.Unlocked("skin","scrapwing"),true);eq(ns.Unlocked("skin","mechanicalsquirrel"),true)
    eq(ns.Unlocked("skin","worgpup"),true);eq(ns.Unlocked("skin","smolderwebhatchling"),true)
    eq(ns.Unlocked("skin","ashfang"),false);eq(ns.Unlocked("skin","wiltedlashling"),false)
    eq(ns.db.totals.historical,8);eq(#M.printed,1)
    eq(ns.db.discoveryEvidence.instances[36],true);eq(ns.db.discoveryEvidence.instances[33],nil)
end)

test("past discovery delayed readiness rechecks once and manual check is bounded; no revocation or duplicate journal",function()
    local ns=boot(quiet(),{achievementUnavailable=true,criteriaUnavailable=true})
    M.Wait(3);eq(ns.db.totals.historical,0)
    M.player.achievementUnavailable=false;M.player.criteriaUnavailable=false;M.player.achievementResults={[64016]=true}
    M.Wait(12);eq(ns.Unlocked("skin","ashfang"),true);eq(ns.Unlocked("skin","greenwingmacaw"),true)
    eq(ns.db.totals.historical,3);eq(#M.printed,1)
    M.player.achievementResults={};M.Wait(20);eq(ns.db.totals.historical,3)
    say("history");M.Wait(15);eq(ns.db.totals.historical,3);eq(ns.Unlocked("skin","ashfang"),true)
    assert(M.printed[#M.printed]:find("No additional",1,true))
end)

test("past discovery restores exact recorded numeric evidence and existing journal without fake fresh XP or duplicate notice",function()
    local ns=boot(quiet({xp=500,journal={{kind="discovery",skin="azurky",day="2026-12-20"}},
        discoveryEvidence={maps={[1411]=true,[9999]=true},instances={[33]=true,[123456]=true}}}))
    M.Wait(15);eq(ns.Unlocked("skin","azurky"),true);eq(ns.Unlocked("skin","bristle"),true);eq(ns.Unlocked("skin","ashfang"),true)
    eq(ns.db.discoveryEvidence.maps[9999],nil);eq(ns.db.discoveryEvidence.instances[123456],nil)
    eq(ns.db.xp,500);eq(ns.db.totals.discovery,0);eq(ns.db.totals.historical,2)
    eq(#ns.db.journal,3);eq(ns.db.journal[1].day,"2026-12-20");eq(ns.db.journal[1].kind,"discovery")
    local db=ns.db;ns=boot(db,{});M.Wait(15);eq(#ns.db.journal,3);eq(#M.printed,0)
end)

test("past discovery journal opt-out, secret and absent APIs, and exact live numeric history",function()
    local ns=boot(quiet({journalEnabled=false}),{achievementResults={[728]=true}})
    M.Wait(15);eq(ns.Unlocked("skin","bristle"),true);eq(ns.db.totals.historical,1);eq(#ns.db.journal,0)
    M.player.mapID=1436;M.Fire("ZONE_CHANGED_NEW_AREA");eq(ns.db.discoveryEvidence.maps[1436],true);eq(ns.db.totals.discovery,1)
    M.player.instanceKind="party";M.player.instanceID=90;M.Fire("ZONE_CHANGED_NEW_AREA")
    eq(ns.db.discoveryEvidence.instances[90],true);eq(ns.db.totals.discovery,5)
    ns=boot(quiet(),{achievementUnavailable=true,criteriaUnavailable=true});M.Wait(15);eq(ns.db.totals.historical,0);eq(#M.printed,0)
end)


test("Wisp winter hat follows independent floating motion", function()
    M.date=1224
    local ns=boot(quiet({skin="wisp"})); local f=ns.figure
    f:SetSize(200); f:SetPose("idle",{1,1,1})
    for _, elapsed in ipairs({0,.25,.43,.7,1.1}) do
        M.now=M.now+elapsed; f:Draw(false)
        local hat,sprite=shows("hat-winter"),shows("wisp")
        assert(hat and sprite)
        -- Measured in the common scaled sprite canvas: anchor (104,77), hat centre offset (0,-8).
        assert(math.abs((hat[3]-sprite[3])-31*f.sy)<.001,"holiday hat drifts from floating artwork")
        assert(math.abs((hat[2]-sprite[2])-4*f.sx)<.001)
    end
    M.date=nil
end)

test("native companions visibly display the seasonal accessory only while active", function()
    M.date=1224
    local ns=boot(quiet({skin="eagleowl"}))
    local f=ns.figure
    eq(f.nativeReady,true)
    assert(f.nativeBadge and f.nativeBadge.shown,"native model lacks its seasonal badge")
    assert(f.nativeBadge.file:find("hat-winter",1,true))
    eq(f.tex.holiday.shown,false,"avoid drawing duplicate sprite hat behind native model")
    ns.Set("cozy",false);eq(f.nativeBadge.shown,false)
    ns.Set("cozy",true);eq(f.nativeBadge.shown,true)
    ns.Set("skin","wisp");eq(f.nativeBadge.shown,false);assert(shows("hat-winter"))
    M.date=nil
end)

test("right click menu hides locked choices, with settings available for all details",function()
    local ns=boot(quiet())
    ForeverMascotFrame.scripts.OnMouseUp(ForeverMascotFrame,"RightButton")
    for path in pairs(M.menu) do
        assert(not path:find("Frost",1,true) and not path:find("Bristle",1,true) and not path:find("Fishing hat",1,true),"locked choice in short menu: "..path)
    end
    assert(M.menu.Settings and M.menu["Mascot/Classic/Morel"] and M.menu["Wears/Nothing"])
end)

test("main settings provide live size slider, bigger presets, preserve saved values",function()
    local ns=boot(quiet({size=112}))
    M.ns.OpenOptions()
    local slider=ForeverMascotOptions.sizeSlider
    assert(slider,"main settings lack custom size slider")
    eq(slider:GetValue(),112);eq(ns.db.size,112)
    slider:SetValue(219);eq(ns.db.size,219);eq(ForeverMascotFrame.size[1],219)
    ns.Set("size",9999);eq(ns.db.size,360);eq(slider:GetValue(),360)
    ns.Set("size",-10);eq(ns.db.size,60);eq(slider:GetValue(),60)
    ForeverMascotFrame.scripts.OnMouseUp(ForeverMascotFrame,"RightButton")
    M.menu["Size/Large"]();eq(ns.db.size,264)
end)

test("settings expose all collections including locked and custom entries",function()
    local ns=boot(quiet(),{packs={{"my_art","My Art"}}})
    M.ns.OpenOptions()
    local browse
    for _,w in ipairs(M.widgets) do if w.text=="Browse all mascots" then browse=w end end
    assert(browse,"main settings lack complete catalogue entry")
    browse.scripts.OnClick(browse);eq(M.opened,"Mascot catalogue")

    local p=ForeverMascotCatalogue; local search=p.catalogueSearch
    search:SetText("my art");search.scripts.OnTextChanged(search)
    eq(p.catalogueRows[1].name.text,"My Art");eq(p.catalogueRows[1].select.enabled,true)
    p.catalogueRows[1].select.scripts.OnClick(p.catalogueRows[1].select)
    eq(ns.Get("skin"),"customsprite:my_art")
    search:SetText("bristle");search.scripts.OnTextChanged(search)
    eq(p.catalogueRows[1].name.text,"Bristle");eq(p.catalogueRows[1].select.enabled,false)
    eq(p.catalogueRows[1].clue.text,ns.UnlockRequirement("skin","bristle"))
end)

test("wardrobe describes unlock conditions, personality and saved native cosmetics",function()
    local ns=boot(quiet())
    assert(ns.PERSONALITIES[1].description and ns.PERSONALITIES[2].description and ns.PERSONALITIES[3].description,"missing personality guidance")
    local p=ForeverMascotWardrobe;assert(p,"missing wardrobe")
    p:Show()
    assert(p.hatRows.wizard and p.colorRows.frost)
    eq(p.hatRows.wizard.select.enabled,false)
    eq(p.colorRows.frost.select.enabled,false)
    eq(p.hatRows.wizard.detail.text,"Unlocks at level 9")
    ns.db.xp=3900;ns.UpdateOptions()
    eq(p.hatRows.wizard.select.enabled,true)
    p.hatRows.wizard.select.scripts.OnClick(p.hatRows.wizard.select);eq(ns.Get("hat"),"wizard")
    ns.Set("skin","eagleowl");eq(p.hatRows.wizard.select.enabled,false)
    eq(ns.Get("hat"),"wizard")
end)


test("Ellesmere player portrait and late visibility changes use the visible anchor",function()
    local ns=boot(quiet({perch="player",x=700,y=200}));local f=ForeverMascotFrame
    eq(f.point[2],UIParent)
    PlayerFrame=M.New("Frame",nil,UIParent)
    M.Wait(1.1);eq(f.point[2],PlayerFrame)
    EllesmereUIUnitFrames_Player=M.New("Frame",nil,UIParent)
    local portrait=M.New("Frame",nil,EllesmereUIUnitFrames_Player)
    EllesmereUIUnitFrames_Player.Portrait={backdrop=portrait}
    M.Wait(1.1);eq(f.point[2],portrait)
    portrait:Hide();M.Wait(1.1);eq(f.point[2],EllesmereUIUnitFrames_Player)
    EllesmereUIUnitFrames_Player:SetAlpha(0);M.Wait(1.1);eq(f.point[2],PlayerFrame)
    PlayerFrame:Hide();M.Wait(1.1);eq(f.point[2],UIParent);eq(ns.db.perch,"player")
    EllesmereUIUnitFrames_Player:SetAlpha(1);portrait:Show();M.Wait(1.1);eq(f.point[2],portrait)
end)

test("named saved spots capture the dragged position, persist and clamp to new screen",function()
    local ns=boot(quiet({size=192}));local f=ForeverMascotFrame
    f.scripts.OnDragStart(f);M.dropX,M.dropY=900,450;f.scripts.OnDragStop(f)
    local ok,key=ns.SavePlacement("Above my bars");assert(ok and key)
    eq(ns.db.perch,key);eq(f.point[4],900);eq(f.point[5],354)
    assert(ns.GetPlacement(key).fixed)
    assert(ns.RenamePlacement(key,"Raid spot"));eq(ns.GetPlacement(key).title,"Raid spot")
    local db=ns.db;ns=boot(db);f=ForeverMascotFrame
    eq(ns.db.perch,key);eq(ns.GetPlacement(key).title,"Raid spot");eq(f.point[4],900);eq(f.point[5],354)
    UIParent:SetSize(800,400);ns.Restage()
    assert(f.point[4]>=96 and f.point[4]<=704 and f.point[5]>=0 and f.point[5]<=208)
    assert(ns.DeletePlacement(key));eq(ns.db.perch,"free");eq(ns.GetPlacement(key),nil)
end)

test("built in location can be replaced and deleted, defaults restore without removing custom",function()
    local ns=boot(quiet({x=500,y=300}));local f=ForeverMascotFrame
    M.dropX,M.dropY=650,400
    local ok,key=ns.SavePlacement("Above stacked bars","bar");assert(ok);eq(key,"bar")
    eq(ns.db.perch,"bar");assert(ns.GetPlacement("bar").fixed);eq(ns.GetPlacement("bar").title,"Above stacked bars")
    local created,c=ns.SavePlacement("Other spot");assert(created)
    assert(ns.DeletePlacement("bar"));eq(ns.GetPlacement("bar"),nil)
    f.scripts.OnMouseUp(f,"RightButton");eq(M.menu["Sits on/Action bar"],nil);assert(M.menu["Sits on/Other spot"])
    ns.RestoreBuiltins();eq(ns.GetPlacement("bar").title,"Action bar");eq(ns.GetPlacement("bar").fixed,nil)
    eq(ns.GetPlacement(c).title,"Other spot")
    local db=ns.db;ns=boot(db);eq(ns.GetPlacement(c).title,"Other spot")
    eq(ns.SavePlacement("other spot"),false);eq(ns.SavePlacement(""),false);eq(ns.DeletePlacement("free"),false)
end)

test("malformed saved locations are sanitized and manager is available",function()
    local ns=boot(quiet({perch="custom:1",placements={custom={["custom:1"]={title="x",x=2,y=-1},["nonsense"]={title="bad",x=.1,y=.2}},hidden={free=true,chat=true},overrides={bar={title="Oops",x="x",y=.4}}}}))
    eq(ns.db.perch,"free");eq(ns.GetPlacement("custom:1"),nil);eq(ns.GetPlacement("chat"),nil);eq(ns.GetPlacement("free").title,"Anywhere")
    assert(ns.GetPlacement("bar").frame=="MainActionBar")
    M.ns.OpenDisplay()
    local b
    for _,w in ipairs(M.widgets) do if w.text=="Manage saved locations" then b=w end end
    assert(b);b.scripts.OnClick(b);eq(M.opened,"Saved locations")
    assert(ForeverMascotLocations)
end)


test("custom quick menu exposes Adopt Target only for usable creature targets",function()
    local ns=boot(quiet(),{targetGUID="Creature-0-12-34-56-12345-ABCDEF"})
    local f=ForeverMascotFrame; f.scripts.OnMouseUp(f,"RightButton")
    assert(M.menu["Mascot/Custom Mascots/Adopt Target"],"adoption missing from quick menu")
    assert(M.menu["Mascot/Custom Mascots/Manage custom mascots"])
    M.player.targetGUID="Player-1234-AAAA";f.scripts.OnMouseUp(f,"RightButton")
    eq(M.menu["Mascot/Custom Mascots/Adopt Target"],nil)
    assert(M.menu["Mascot/Custom Mascots/Manage custom mascots"])
    M.player.targetGUID="Creature-0-12-34-56-7547-ABCDEF";f.scripts.OnMouseUp(f,"RightButton")
    eq(M.menu["Mascot/Custom Mascots/Adopt Target"],nil,"reserved curated NPC isn't adoptable")
end)

test("adopt a readable target by its actual display, persist selected creature variant",function()
    local ns=boot(quiet(),{targetGUID="Creature-0-12-34-56-12345-ABCDEF",targetDisplay=888888})
    eq(ns.AdoptTarget(),true);M.Wait(.3)
    eq(ns.Get("skin"),"customcreature:12345")
    eq(ns.db.customModels["customcreature:12345"].display,888888)
    eq(ns.figure.nativeModel:GetDisplayInfo(),888888)
    local db=ns.db;ns=boot(db);eq(ns.figure.nativeModel:GetDisplayInfo(),888888)
end)

test("changing target during a live model probe never adopts the wrong target",function()
    local ns=boot(quiet(),{targetGUID="Creature-0-12-34-56-12345-ABCDEF",targetDisplay=888888,modelDelay=1})
    assert(ns.AdoptTarget());M.player.targetGUID="Creature-0-12-34-56-98765-ABCDEF"
    M.Wait(1.2)
    eq(ns.Get("skin"),"nib");eq(next(ns.db.customModels),nil)
    assert(ns.customStatus and ns.customStatus:find("changed",1,true))
end)

test("adoption works with safe creature fallback when SetUnit cannot load",function()
    local ns=boot(quiet(),{targetGUID="Creature-0-12-34-56-12345-ABCDEF",noSetUnit=true})
    assert(ns.AdoptTarget());M.Wait(.3);eq(ns.Get("skin"),"customcreature:12345")
    eq(ns.db.customModels["customcreature:12345"].display,212345)
end)

test("incomplete catalogue allows provisional actual targets, not manual IDs, never grants discoveries",function()
    local ns=boot(quiet(),{targetGUID="Creature-0-12-34-56-12345-ABCDEF",targetDisplay=888888,noJournal=true})
    assert(ns.AdoptTarget());M.Wait(.3)
    local key="customcreature:12345"
    eq(ns.Get("skin"),key);eq(ns.db.customModels[key].partial,true)
    assert(ns.customStatus:find("provisional local creature",1,true))
    eq(ns.db.totals.discovery,0);eq(ns.db.totals.historical,0)
    eq(ns.Unlocked("skin","anconachicken"),false)
    assert(ns.ImportModel("display","99999"));M.Wait(.3)
    eq(ns.db.customModels["customdisplay:99999"],nil)
    assert(ns.customStatus:find("Catalogue display check incomplete",1,true))
    ns=boot(ns.db,{noJournal=true});eq(ns.Get("skin"),key);eq(ns.figure.nativeReady,true)
    M.player.noJournal=false;M.player.displayVariants={[52]={888888}}
    assert(ns.ImportModel("display","888888")==false);M.Wait(.2)
    eq(ns.Unlocked("skin","anconachicken"),false);eq(ns.db.totals.discovery,0)
    eq(ns.Skin(key),nil);eq((ns.Look()),"nib")
    eq(ns.db.customModels[key].blockedAlias,"anconachicken")
    -- A saved provisional creature is still local, checked, and blocked after reload; no fake unlock.
    ns=boot(ns.db,{noJournal=true})
    eq(ns.Skin(key),nil);eq((ns.Look()),"nib");eq(ns.Unlocked("skin","anconachicken"),false)
end)


test("catalogue scroll exposes every result and mousewheel without creating model frames",function()
    local ns=boot(quiet());local page=ForeverMascotCatalogue;page:Show()
    local scroll=page.catalogueScroll
    assert(scroll and scroll.kind=="ScrollFrame","catalogue must have a real scroll frame")
    assert(#page.catalogueRows>=49 and scroll:GetVerticalScrollRange()>0)
    scroll.scripts.OnMouseWheel(scroll,-1);assert(scroll:GetVerticalScroll()>0)
    scroll:SetVerticalScroll(scroll:GetVerticalScrollRange())
    local last=page.catalogueRows[49];assert(last.key and last.name.text~="")
    local search=page.catalogueSearch;search:SetText("eagle owl");search.scripts.OnTextChanged(search)
    eq(scroll:GetVerticalScroll(),0);eq(scroll:GetVerticalScrollRange(),0)
    eq(page.catalogueRows[1].name.text,"Eagle Owl")
end)

test("catalogue location filter matches exact zone or instance only and never awards discovery",function()
    local ns=boot(quiet());local page=ForeverMascotCatalogue;page:Show();page.selectGroup("all")
    assert(page.setLocation,"missing location filter")
    page.setLocation("map:1436")
    eq(page.catalogueRows[1].key,"azurky");eq(page.catalogueRows[1].select.enabled,false)
    eq(page.catalogueRows[2].key,nil)
    page.setLocation("instance:33");eq(page.catalogueRows[1].key,"ashfang")
    page.setLocation("here");eq(page.catalogueRows[1].key,nil)
    M.player.mapID=1436;M.player.instanceKind="none";ns.UpdateOptions();eq(page.catalogueRows[1].key,"azurky")
    eq(ns.Unlocked("skin","azurky"),false);eq(ns.db.totals.discovery,0)
    M.player.instanceKind="party";M.player.instanceID=33;ns.UpdateOptions()
    eq(page.catalogueRows[1].key,"ashfang");eq(ns.Unlocked("skin","ashfang"),false)
    M.player.instanceError=true;ns.UpdateOptions();eq(page.catalogueRows[1].key,nil)
end)

test("sleep preview and yawn cue are visible on illustrated and native mascots",function()
    local ns=boot(quiet({skin="wisp"}));say("test sleep");eq(pose(),"asleep")
    M.Wait(.4);assert(shows("bigz"),"Wisp sleep cue hidden")
    say("test yawn");eq(pose(),"yawn");assert(shows("smallz"),"Wisp yawn needs visible cue")
    ns.Set("skin","eagleowl");say("test sleep");M.Wait(.4);eq(pose(),"asleep")
    local f=ns.figure;assert(f.nativeRest and f.nativeRest.bigz.shown,"native sleep cue hidden behind model")
    eq(f.nativeModel.animation,0);eq(f.nativeModel.paused,true)
    say("test yawn");eq(pose(),"yawn");assert(f.nativeRest.smallz.shown,"native yawn cue hidden")
    eq(f.nativeModel.animation,0);eq(f.nativeModel.paused,false)
    ns.Set("still",true);assert(f.nativeRest.smallz.shown and f.nativeRest.smallz.alpha>0)
    M.Wait(6.1);eq(f.nativeRest.smallz.shown,false)
end)

test("stroll interval is configurable and persists without changing old default range",function()
    local ns=boot({strolls=true,x=700,y=300,strollInterval=30})
    eq(ns.db.strollInterval,30)
    local walked=false
    for _=1,50 do M.Wait(1);walked=walked or ns.Walking() end
    assert(walked,"short interval did not start a walk")
    ns.Set("strollInterval",9999);eq(ns.db.strollInterval,900)
    ns.Set("strollInterval",1);eq(ns.db.strollInterval,30)
    local db=ns.db;ns=boot(db);eq(ns.db.strollInterval,30)
    M.ns.OpenMovement();assert(ForeverMascotMovement.intervalSlider)
end)

test("custom wander never leaves whole mascot inside its selected screen rectangle",function()
    local ns=boot({size=128,x=700,y=300,strolls=true,strollArea="custom",strollLeft=25,strollRight=80,strollBottom=20,strollTop=80})
    local f=ForeverMascotFrame;assert(ns.StartStroll())
    local walked=false
    for i=1,400 do
        M.Wait(.1)
        local x,y=f.point[4],f.point[5]
        assert(x-64>=1365*.25-.01 and x+64<=1365*.80+.01,"outside horizontal bounds")
        assert(y>=768*.20-.01 and y+128<=768*.80+.01,"outside vertical bounds")
        walked=walked or ns.Walking()
    end
    assert(walked);eq(f.point[4],700);eq(f.point[5],300)
    ns.Set("strollLeft",75);eq(ns.StartStroll(),false,"region too small must skip")
end)

test("near-home wander can leave and return to a read-only live perch only on opt in",function()
    local ns=boot({size=128,perch="chat",strollArea="near",strollRadius=180,strollPerched=false})
    local f=ForeverMascotFrame
    eq(ns.StartStroll(),false);eq(f.point[2],ChatFrame1)
    ns.Set("strollPerched",true);M.dropX,M.dropY=600,360
    assert(ns.StartStroll());eq(f.point[2],UIParent)
    for i=1,400 do
        M.Wait(.1)
        if f.point[2]==UIParent then
            assert(math.abs(f.point[4]-600)<=180.01 and math.abs(f.point[5]-296)<=180.01)
        end
    end
    eq(f.point[2],ChatFrame1)
end)

test("the mascot never uses a call that acts for you", function()
    for _, file in ipairs({ "Core", "Custom", "History", "Figure", "Stage", "Events", "Friends", "Options" }) do
        local f = assert(io.open(ADDON_DIR .. "/" .. file .. ".lua")); local code = f:read("*a"); f:close()
        for _, bad in ipairs({ "SendChatMessage", "MoveForward", "CastSpell", "UseAction", "RunMacro", "Secure", "TurnLeft", "DoEmote",
            "PerformEmote(", "JumpOr", "ConfirmReadyCheck", "loadstring", "RunScript" }) do
            assert(not code:find(bad, 1, true), file .. " uses " .. bad)
        end
    end
end)

test("per-mascot names migrate once and persist independently", function()
    local ns=boot(quiet({nickname="Little Nib"}))
    eq(ns.Get("nickname"),"Little Nib");eq(ns.MascotLabel("nib"),"Little Nib (Nib)")
    ns.Set("skin","morel");eq(ns.Get("nickname"),"");eq(ns.Name(),"Morel")
    say("name Mushroom");eq(ns.MascotLabel("morel"),"Mushroom (Morel)")
    ns.Set("skin","nib");eq(ns.Name(),"Little Nib")
    local db=ns.db;ns=boot(db);eq(ns.Name(),"Little Nib")
    ns.Set("skin","morel");eq(ns.Name(),"Mushroom")
    say("name");eq(ns.Name(),"Morel");eq(ns.MascotLabel("nib"),"Little Nib (Nib)")
    db=ns.db;ns=boot(db);eq(ns.Name(),"Morel");eq(ns.Get("nickname"),"")
end)

test("existing character names migrate and maps remain independent", function()
    local db=quiet({skin="morel",nickname="Account",characterProfiles={
        ["guid:player-11-aaaa"]={skin="nib",nickname="Hero",enabled=true},
        ["guid:player-22-bbbb"]={skin="morel",nickname="Other",enabled=false}}})
    local ns=boot(db,{guid="Player-11-AAAA"})
    eq(ns.Get("nickname"),"Hero")
    ns.Set("skin","morel");eq(ns.Get("nickname"),"");say("name HeroMushroom")
    ns.SetCharacterAppearance(false);eq(ns.Name(),"Account")
    ns.SetCharacterAppearance(true);eq(ns.Name(),"HeroMushroom")
    ns.CopyAccountAppearance();eq(ns.Name(),"Account");say("name Solo");ns.SetCharacterAppearance(false);eq(ns.Name(),"Account")
    ns=boot(db,{guid="Player-22-BBBB"});ns.SetCharacterAppearance(true);eq(ns.Name(),"Other")
end)

test("categorized dropdowns and catalogue show nickname and original without exposing locked picks", function()
    local ns=boot(quiet({nickname="Nibbles"}))
    M.ns.OpenOptions()
    local dropdown
    for _,w in ipairs(M.widgets) do if w.picker=="skin" and w.pickerDropdown then dropdown=w end end
    assert(dropdown);eq(dropdown.text,"Nibbles (Nib)");dropdown.scripts.OnClick(dropdown)
    assert(M.menu["Classic/Nibbles (Nib)"]);assert(M.menu["Classic/Morel"])
    eq(M.menu["Original creatures/Ashfang"],nil)
    M.menu["Classic/Morel"]();eq(ns.Get("skin"),"morel");eq(dropdown.text,"Morel")
    ns.OpenCatalogue("all")
    ForeverMascotCatalogue.catalogueSearch:SetText("Nibbles");ForeverMascotCatalogue.catalogueSearch.scripts.OnTextChanged()
    local found
    for _,row in ipairs(ForeverMascotCatalogue.catalogueRows) do
        if row.key=="nib" then eq(row.name.text,"Nibbles (Nib)");found=true end
    end
    assert(found)
end)

test("every settings subpage has Back navigation to the appropriate parent",function()
    boot(quiet())
    local checks={{ForeverMascotWardrobe,"Forever Mascot"},{ForeverMascotCatalogue,"Forever Mascot"},
        {ForeverMascotDisplay,"Forever Mascot"},{ForeverMascotLocations,"Placement & display"},
        {ForeverMascotMovement,"Placement & display"},{ForeverMascotReactions,"Forever Mascot"},
        {ForeverMascotAdventure,"Forever Mascot"},{ForeverMascotCustom,"Forever Mascot"}}
    for _,entry in ipairs(checks) do
        local found
        for _,w in ipairs(M.widgets) do
            if w.parent==entry[1] and w.isBackButton then w.scripts.OnClick(w);eq(M.opened,entry[2]);found=true end
        end
        assert(found,"missing Back on a subpage")
    end
end)

test("movement controls show only entries for the active stroll mode",function()
    local ns=boot(quiet({strollArea="bottom"}))
    M.ns.OpenMovement()
    local dropdown;for _,w in ipairs(M.widgets) do if w.picker=="strollArea" and w.pickerDropdown then dropdown=w end end
    assert(dropdown);eq(dropdown.text,"Bottom route")
    eq(ForeverMascotRadiusSlider.shown,false);eq(ForeverMascotBoundsLeft.shown,false)
    dropdown.scripts.OnClick(dropdown);M.menu["Around home"]()
    eq(ForeverMascotRadiusSlider.shown,true);eq(ForeverMascotBoundsLeft.shown,false)
    dropdown.scripts.OnClick(dropdown);M.menu["Custom rectangle"]()
    eq(ForeverMascotRadiusSlider.shown,false);eq(ForeverMascotBoundsLeft.shown,true)
end)

test("movement preview is temporary and Back returns to the reaction page",function()
    local ns=boot(quiet({perch="free",strollArea="near"}))
    M.ns.OpenReactions()
    local link
    for _,w in ipairs(M.widgets) do
        if w.parent==ForeverMascotReactions and w.text=="Walking & movement" then link=w end
    end
    assert(link);link.scripts.OnClick(link);eq(M.opened,"Walking & movement")

    local preview,back,home
    for _,w in ipairs(M.widgets) do
        if w.parent==ForeverMascotMovement then
            if w.label=="Show current stroll zone on screen" then preview=w end
            if w.isBackButton then back=w end
            if w.text=="Home: fixed free position (drag the mascot)." then home=w end
        end
    end
    assert(preview and back and home)
    preview.checked=true;preview.scripts.OnClick(preview);eq(ns.StrollPreviewEnabled(),true)
    back.scripts.OnClick(back);eq(M.opened,"What it reacts to")
    ForeverMascotMovement:Hide();eq(ns.StrollPreviewEnabled(),false)
end)

out(("%d tests, %d failed"):format(count, failures))
return failures
