-- Mascots of party members who have the addon too. They stand next to yours and wave when they arrive.
-- What is sent, to your party only: which skin, colour and hat yours has, and a random number to tell copies apart.
local _, ns = ...

local PREFIX, MOST = "ForeverMascot", 4
local EVERY, GONE = 60, 150 -- seconds between hellos, and until someone silent has left
local friends, spare = {}, {}
local me, lastSent, queued = nil, -100, false
local actions = { wave = "wave", dance = "dance", boss = "happy" }
local lastAction, lastReceive, pendingVictory = -100, -100, nil
local function socialReady()
    return ns.db.social and ns.db.friends and not ns.fighting and not ns.db.hidden and not ns.life
end

local function channel()
    if not IsInGroup() or IsInRaid() then return nil end
    if LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
    return "PARTY"
end

-- Match the sender against the current party, not the untrusted random id in its packet.
-- Prefer full name + realm; a short sender name may only match a same-realm roster member.
local function realmKey(realm)
    if not ns.Readable(realm) or type(realm) ~= "string" or realm == "" then return nil end
    return realm:gsub("%s", ""):lower()
end

local function memberKey(sender)
    if not (UnitFullName and ns.Readable(sender) and type(sender) == "string") then return nil end
    local name, realm = sender:match("^([^-]+)%-(.+)$")
    name = (name or sender):lower()
    local senderRealm = realmKey(realm)
    local _, playerRealm = UnitFullName("player")
    local localRealm = realmKey(playerRealm)
        or realmKey(GetNormalizedRealmName and GetNormalizedRealmName())
        or realmKey(GetRealmName and GetRealmName())
    local found
    for i = 1, MOST do
        local member, memberRealm = UnitFullName("party" .. i)
        if ns.Readable(member) and type(member) == "string"
            and (memberRealm == nil or ns.Readable(memberRealm)) and member:lower() == name then
            local keyRealm = realmKey(memberRealm)
            -- UnitFullName may omit a same-realm member's realm. Never guess an explicit remote realm.
            local sameRealm = not keyRealm or (localRealm and keyRealm == localRealm)
            local resolvedRealm = keyRealm or localRealm
            if (senderRealm and resolvedRealm == senderRealm) or (not senderRealm and sameRealm) then
                local key = name .. "-" .. (resolvedRealm or "")
                if found then return nil end -- ambiguous roster, fail closed
                found = key
            end
        end
    end
    return found
end

function ns.ShareAction(action)
    if action == "boss" and ns.fighting and ns.db.social and ns.db.friends and not ns.db.hidden and not ns.life and channel() then
        pendingVictory = GetTime() + 15 -- local observed victory; send only after combat ends
        return
    end
    if not actions[action] or not socialReady() or not me then return end
    local to, now = channel(), GetTime()
    if not to or now - lastAction < 8 then return end
    lastAction = now
    C_ChatInfo.SendAddonMessage(PREFIX, "2;" .. action, to)
end
function ns.FlushVictory()
    if pendingVictory and GetTime() <= pendingVictory then ns.ShareAction("boss") end
    pendingVictory = nil
end
local function send()
    queued = false
    local to = channel()
    if not (to and ns.db.friends) then return end
    lastSent = GetTime()
    local skin, color, hat = ns.Look()
    if ns.IsCustomKey(ns.Get("skin")) then skin, color, hat = "nib", "own", nil end -- custom choices remain local only
    C_ChatInfo.SendAddonMessage(PREFIX, ("1;%s;%s;%s;%s"):format(me, skin, color, hat or "none"), to)
end

-- Soon, and at most once in 3 seconds however often it is asked for.
function ns.ShareLook()
    if queued or not me then return end
    queued = true
    C_Timer.After(math.max(1, lastSent + 3 - GetTime()), send)
end

local function remove(id)
    local friend = friends[id]
    if not friend then return end
    friends[id] = nil
    friend.figure.frame:Hide()
    spare[#spare + 1] = friend.figure
    ns.PlaceFriends()
end

local function clear()
    for id in pairs(friends) do remove(id) end
end

local function count()
    local n = 0
    for _ in pairs(friends) do n = n + 1 end
    return n
end

function ns.PlaceFriends()
    local list = {}
    for _, friend in pairs(friends) do list[#list + 1] = friend end
    table.sort(list, function(a, b) return a.order < b.order end)
    local size = ns.db.size * 0.62
    local x = ns.stage:GetCenter()
    local side = ns.Readable(x) and x < UIParent:GetWidth() / 2 and 1 or -1 -- towards the middle of the screen
    for i, friend in ipairs(list) do
        local f = friend.figure
        f:SetSize(size)
        f.frame:ClearAllPoints()
        f.frame:SetPoint("BOTTOM", ns.stage, "BOTTOM", side * (ns.db.size * 0.72 + (i - 1) * size * 0.95), 0)
    end
end

local CALM, GLAD = { 0.914, 0.788, 0.643 }, { 0.263, 0.710, 0.506 }
local function dress(friend) -- waves on arrival, then walks along when yours goes for a stroll
    local pose = (ns.db.social and not ns.fighting and friend.action and friend.actionUntil > GetTime() and actions[friend.action])
        or friend.waving and "wave" or ns.Walking() and "walk" or "idle"
    friend.figure:SetPose(pose, friend.waving and GLAD or CALM)
end

function ns.DrawFriends()
    local now = GetTime()
    for id, friend in pairs(friends) do
        if now - friend.heard > GONE then
            remove(id)
        else
            if friend.waving and now >= friend.waving then friend.waving = nil end
            dress(friend)
            friend.figure:Draw(ns.db.still)
        end
    end
end

local order = 0
-- Everything in the message comes from someone else's computer: only known words are used.
local function onMessage(prefix, text, receivedChannel, sender)
    local expected = channel()
    if not (expected and ns.Readable(receivedChannel) and receivedChannel == expected
        and ns.Readable(prefix) and prefix == PREFIX and ns.Readable(text) and ns.db.friends) then return end
    local key = memberKey(sender)
    if not key then return end
    local action = text:match("^2;(%l+)$")
    if action then
        local friend, now = friends[key], GetTime()
        if not (actions[action] and socialReady() and friend and now - lastReceive >= 2
            and (not friend.lastAction or now - friend.lastAction >= 8)) then return end
        lastReceive, friend.lastAction = now, now
        friend.action, friend.actionUntil = action, now + 4
        dress(friend)
        -- Shared dance and victory animations are local, fixed, no echo and no received text.
        if action ~= "wave" then ns.React({ kind = "social", rank = 1, seconds = 4, pose = actions[action] }) end
        return
    end
    local id, skin, color, hat = text:match("^1;(%d+);(%l+);(%l+);(%l+)$")
    if not id or #id > 9 or not ns.Skin(skin) or ns.IsCustomKey(skin) or not ns.Color(color) then return end
    if not ns.HATS[hat] then hat = "none" end -- one that only their version has

    local friend = friends[key]
    if not friend then
        if count() >= MOST then return end
        order = order + 1
        friend = { figure = table.remove(spare) or ns.NewFigure(ns.stage, 60), order = order, waving = GetTime() + 4 }
        if not friend.figure.name then
            friend.figure.name = friend.figure.frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            friend.figure.name:SetPoint("TOP", friend.figure.frame, "BOTTOM", 0, 2)
        end
        friend.figure.name:SetText(ns.Readable(sender) and Ambiguate(sender, "short"):gsub("|", "") or "")
        friends[key] = friend
        ns.ShareLook() -- they are new here, so they don't know yours yet
    end
    friend.heard = GetTime()
    local look = skin .. color .. hat
    if friend.look ~= look then
        friend.look = look
        friend.figure:SetLook(skin, color, hat ~= "none" and hat or nil, ns.HolidayHat())
        dress(friend)
    end
    friend.figure.frame:Show()
    friend.figure:Draw(ns.db.still)
    ns.PlaceFriends()
end

local function tick()
    if channel() and ns.db.friends and GetTime() - lastSent >= EVERY - 1 then ns.ShareLook() end
    if not ns.db.friends then clear() end
    C_Timer.After(EVERY / 2, tick)
end

local function onRoster()
    pendingVictory = nil
    if not channel() then return clear() end
    -- Someone came or left: everyone says hello again, and whoever stays silent goes.
    for _, friend in pairs(friends) do friend.heard = math.min(friend.heard, GetTime() - GONE + 12) end
    ns.ShareLook()
end

function ns.CreateFriends()
    if not (C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix and C_ChatInfo.SendAddonMessage) then return end
    me = tostring(math.random(1, 999999999))
    C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
    local listener = CreateFrame("Frame")
    listener:RegisterEvent("CHAT_MSG_ADDON")
    listener:RegisterEvent("GROUP_ROSTER_UPDATE")
    listener:SetScript("OnEvent", function(_, event, prefix, text, receivedChannel, sender)
        if event == "CHAT_MSG_ADDON" then onMessage(prefix, text, receivedChannel, sender) else onRoster() end
    end)
    ns.ShareLook()
    tick()
end
