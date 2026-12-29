-- Puts one mascot together from its pictures and moves the parts. Used for yours, your friends' and the settings page.
-- Nib's numbers are the desktop Nib's. Turns are in degrees, clockwise.
local _, ns = ...

local ART, HATS, CANVAS = ns.ART, ns.HATS, ns.CANVAS
local MEDIA = "Interface\\AddOns\\ForeverMascot\\media\\"

local FACES = { "facecalm", "facehappy", "facewow", "facesleep", "faceyawn", "facedead", "facedizzy" }

-- Where the arms are: { x, y, turn } on the left and right.
local DOWN = { { 52, 150, 24 }, { 148, 150, -24 } }
local UP = { { 41, 118, -38 }, { 159, 118, 38 } }
local SLACK = { { 56, 156, 40 }, { 144, 156, -40 } }
local WAVE = { { 52, 150, 24 }, { 158, 123, 32 } }

local POSES = {
    idle = { face = "facecalm", eyes = true, arms = DOWN },
    hop = { face = "facehappy", arms = DOWN, hops = 1 },
    happy = { face = "facehappy", arms = UP, hops = 4, pulse = true, stars = true },
    cheer = { face = "facehappy", arms = UP, hops = 2, pulse = true },
    wow = { face = "facewow", arms = WAVE, ears = 9, pulse = true, wave = true, sparks = true },
    wave = { face = "facehappy", arms = WAVE, ears = 9, pulse = true, wave = true },
    dance = { face = "facehappy", arms = UP, pulse = true, dance = true },
    love = { face = "facehappy", arms = DOWN, ears = 9, pulse = true, hearts = true },
    dizzy = { face = "facedizzy", arms = SLACK, ears = -18, orbit = true },
    yawn = { face = "faceyawn", arms = DOWN, ears = -14, yawn = true },
    asleep = { face = "facesleep", arms = SLACK, ears = -24, snore = true },
    dead = { face = "facedead", arms = SLACK, ears = -24 },
    ghost = { face = "facecalm", eyes = true, arms = DOWN, ghost = true },
    walk = { face = "facecalm", eyes = true, arms = DOWN, walk = true },
}
ns.POSES = POSES

-- Back and forth between two values, slowing down at both ends; "seconds" is one way.
local function swing(from, to, seconds, t)
    return from + (to - from) * (0.5 - 0.5 * math.cos(math.pi * t / seconds))
end

local function blink(t)
    t = t % 4.6
    if t < 4.3 then return 1 end
    if t < 4.42 then return 1 - 0.92 * (t - 4.3) / 0.12 end
    if t < 4.55 then return 0.08 + 0.92 * (t - 4.42) / 0.13 end
    return 1
end

-- Hops of 1.1 seconds, 11 high.
local function hop(t, count)
    if t >= 1.1 * count then return 0 end
    local p = (t % 1.1) / 1.1
    if p < 0.25 then return swing(0, -11, 0.25, p) end
    if p < 0.55 then return swing(-11, 0, 0.30, p - 0.25) end
    return 0
end

-- From back to front.
local LAYERS = { "shadow", "foot1", "foot2", "packback", "earl", "earr", "shell", "sprite", "hoodshade", "eyes" }
for _, face in ipairs(FACES) do LAYERS[#LAYERS + 1] = face end
for _, name in ipairs({ "hoodeyes", "goggles", "backpack", "hood", "arm1", "arm2", "hat", "holiday", "lampglow", "quest",
    "questdone", "halo", "bead", "shine", "sparks", "stars", "bigz", "smallz", "heart1", "heart2", "heart3", "star1", "star2", "star3", "inkdrop1", "inkdrop2", "inkdrop3", "mossfleck1", "mossfleck2", "flameglow" }) do LAYERS[#LAYERS + 1] = name end
local BODY = { "foot1", "foot2", "earl", "earr", "shell", "arm1", "arm2" }
local WORN = { "goggles", "backpack", "hood", "hat", "holiday", "quest" }

local Figure = {}
Figure.__index = Figure

function ns.NewFigure(parent, size)
    local self = setmetatable({ tex = {}, size = size, worn = {} }, Figure)
    self.frame = CreateFrame("Frame", nil, parent)
    self.frame:SetSize(size, size)
    local levels = { "BACKGROUND", "BORDER", "ARTWORK", "OVERLAY" }
    for i, name in ipairs(LAYERS) do
        local t = self.frame:CreateTexture(nil, levels[math.floor((i - 1) / 16) + 1], nil, (i - 1) % 16 - 8)
        -- Without these the slow breathing jumps from pixel to pixel.
        if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false); t:SetTexelSnappingBias(0) end
        local file = name:gsub("%d$", "")
        if ART[file] then t:SetTexture(MEDIA .. file .. ".tga") end
        t:Hide()
        self.tex[name] = t
    end
    return self
end

function Figure:SetSize(size)
    self.size = size
    self.frame:SetSize(size, size)
end

local function safeCall(object, method, ...)
    if object and type(object[method]) == "function" then return pcall(object[method], object, ...) end
    return false
end
local function positiveID(value)
    return ns.Readable(value) and type(value) == "number" and value > 0 and value == math.floor(value)
end

function Figure:NativeLook(skin)
    local key = ns.IsNativeSkin(skin) and skin.key
    if self.nativeKey == key then return end
    self.nativeKey, self.nativeReady, self.nativeUntil, self.nativeStill, self.nativeCreatureTried = key, false, nil, nil, false
    self.nativeNextCheck, self.nativePose, self.nativeAnim = nil, nil, nil
    local model = self.nativeModel
    if self.nativeBadge then self.nativeBadge:Hide() end
    if self.nativeRest then for _,cue in pairs(self.nativeRest) do cue:Hide() end end
    if model then model:Hide(); safeCall(model, "ClearModel") end
    if not key then return end
    if not model then
        local ok, value = pcall(CreateFrame, "PlayerModel", nil, self.frame)
        if not ok or not value then return end
        self.nativeModel, model = value, value
        model:EnableMouse(false)
        safeCall(model, "SetKeepModelOnHide", true)
        model:Hide()
        -- A PlayerModel has no dependable 2D projection of its animated head bone.
        -- A small seasonal badge on the figure is explicitly an overlay, not fitted 3D headwear.
        local overlay = CreateFrame("Frame", nil, self.frame)
        overlay:SetAllPoints(self.frame)
        overlay:SetFrameLevel(model:GetFrameLevel() + 1)
        overlay:EnableMouse(false)
        self.nativeBadge = overlay:CreateTexture(nil, "OVERLAY")
        self.nativeBadge:Hide()
        self.nativeRest={}
        for _,name in ipairs({"bigz","smallz"}) do
            local cue=overlay:CreateTexture(nil,"OVERLAY",nil,2)
            cue:SetTexture(MEDIA..name..".tga");cue:Hide()
            self.nativeRest[name]=cue
        end
    end
    model:ClearAllPoints(); model:SetPoint("CENTER", self.frame, "CENTER", 0, 0)
    model:SetSize(self.size * .94, self.size * .94)
    model:SetAlpha(0); model:Show()
    safeCall(model, "ClearModel")
    local ok, display
    if skin.customModel == "display" then ok,display=true,skin.modelID
    elseif skin.liveTarget and positiveID(skin.verifiedDisplay) then ok,display=true,skin.verifiedDisplay
    elseif skin.species and C_PetJournal and type(C_PetJournal.GetDisplayIDByIndex) == "function" then
        ok, display = pcall(C_PetJournal.GetDisplayIDByIndex, skin.species, 1)
    end
    local loaded = ok and positiveID(display) and safeCall(model, "SetDisplayInfo", display)
    if not loaded and skin.creature then self.nativeCreatureTried = true; loaded = safeCall(model, "SetCreature", skin.creature, skin.liveTarget and skin.verifiedDisplay or 0) end
    if loaded then
        self.nativeUntil = GetTime() + 8
        safeCall(model, "SetCamDistanceScale", 1.2)
        safeCall(model, "SetRotation", 0.35)
    else
        model:Hide()
    end
end

function Figure:SetLook(skin, color, hat, holiday)
    self.skin = ns.Skin(skin) or ns.SKINS[1]
    if self.skin.duplicateOf then self.skin=ns.Skin(self.skin.duplicateOf) or ns.SKINS[1] end
    self:NativeLook(self.skin)
    self.sprite = self.skin.sprite
    self.spriteTint = ({ moss = { .72, 1, .72 }, frost = { .74, .87, 1 }, plum = { .95, .72, 1 } })[color] or { 1, 1, 1 }
    if self.sprite then
        self.tex.sprite:SetTexture(self.skin.spritePath or (MEDIA .. self.skin.key .. ".tga"))
        if self.skin.spritePath and C_UIFileAsset and type(C_UIFileAsset.IsKnownFile)=="function" then
            local ok,known=pcall(C_UIFileAsset.IsKnownFile,self.skin.spritePath)
            if ok and type(known)=="boolean" and not (issecretvalue and issecretvalue(known)) and not known then self.sprite=false end
        end
    end
    if ns.IsNativeSkin(self.skin) then hat, color = nil, "own" end
    local base = MEDIA .. ((self.skin.sprite or ns.IsNativeSkin(self.skin)) and "nib" or self.skin.key) .. "-" .. color .. "-"
    for _, name in ipairs(BODY) do self.tex[name]:SetTexture(base .. name:gsub("%d$", "") .. ".tga") end
    self.worn = {}
    -- Only one hat on the head, and a hood counts.
    if holiday and hat and (HATS[hat].where == "head" or HATS[hat].where == "hood") then hat = nil end
    self.lamp = hat == "miner"
    for _, key in pairs({ hat or false, holiday or false }) do
        local h = key and HATS[key]
        if h then
            local slot = key == holiday and "holiday" or h.where == "head" and "hat" or key
            self.tex[slot]:SetTexture(MEDIA .. "hat-" .. key .. ".tga")
            self.worn[slot] = h
        end
    end
    if self.nativeBadge then
        self.nativeBadge:Hide()
        if self.worn.holiday then self.nativeBadge:SetTexture(MEDIA .. "hat-" .. holiday .. ".tga") end
    end
    self.pose = nil -- set the pictures again
end

function Figure:SetPose(name, color)
    local tex, pose = self.tex, POSES[name]
    self.lastPose, self.lastColor = name, color
    if self.pose ~= name then
        self.pose, self.started = name, GetTime()
        local see, ghost = pose.ghost and 0.7 or 1, pose.ghost or false
        for _, t in pairs(tex) do t:Hide(); t:SetAlpha(see) end
        tex.shadow:SetAlpha(1)
        for _, part in ipairs(BODY) do
            tex[part]:Show()
            tex[part]:SetDesaturated(ghost)
            if ghost then tex[part]:SetVertexColor(0.78, 0.92, 1) else tex[part]:SetVertexColor(1, 1, 1) end
        end
        tex.foot1:SetShown(not ghost)
        tex.foot2:SetShown(not ghost)
        for _, part in ipairs({ "shadow", pose.face, "halo", "bead", "shine" }) do tex[part]:Show() end
        for _, slot in ipairs(WORN) do tex[slot]:SetShown(self.worn[slot] ~= nil) end
        -- In the hood only the eyes glow, while they are open.
        local worn = self.worn
        tex.eyes:SetShown(pose.eyes and not worn.hood or false)
        tex.hoodeyes:SetShown(worn.hood and (pose.eyes or pose.face == "facewow") or false)
        tex.hoodshade:SetShown(worn.hood ~= nil)
        tex.packback:SetShown(worn.backpack ~= nil)
        tex.sprite:SetShown(self.sprite or false)
        if self.sprite then
            tex.sprite:SetDesaturated(ghost)
            tex.sprite:SetVertexColor(unpack(self.spriteTint))
        end
        tex.stars:SetShown(pose.stars or false)
        tex.sparks:SetShown(pose.sparks or false)
        tex.bigz:SetShown(pose.snore or false)
        tex.smallz:SetShown(pose.snore or pose.yawn or false)
        for i = 1, 3 do
            tex["heart" .. i]:SetShown(pose.hearts or false)
            tex["star" .. i]:SetShown(pose.orbit or false)
        end
    end
    for _, part in ipairs({ "halo", "bead", "sparks" }) do tex[part]:SetVertexColor(color[1], color[2], color[3]) end
end

-- Puts a part's middle at x, y on the 200x200 canvas.
function Figure:Put(name, x, y, w, h, turn)
    local part, k = self.tex[name], self.k
    part:ClearAllPoints()
    part:SetPoint("CENTER", self.frame, "TOPLEFT", x * k, -y * k)
    part:SetSize(w * k, h * k)
    part:SetRotation(-math.rad(turn or 0)) -- the game counts turns the other way round, in radians
end

-- The same on the body: breathes with it and moves along.
function Figure:On(name, x, y, w, h, turn)
    local sx, sy = self.sx, self.sy
    self:Put(name, 100 + (x - 100) * sx + self.dx, 178 + (y - 178) * sy + self.dy, w * sx, h * sy, turn)
end

-- Place an attachment inside the whole illustrated sprite. First scale its canvas coordinates,
-- then rotate them about the actual sprite centre (the texture's rotation pivot).
function Figure:OnSprite(name, x, y, w, h, turn)
    local sx, sy = self.sx, self.sy
    local px, py = (x - 100) * sx, (y - 100) * sy
    local angle = math.rad(self.spriteTurn)
    self:Put(name, 100 + self.dx + px * math.cos(angle) - py * math.sin(angle),
        178 + (100 + self.spriteLift - 178) * sy + self.dy + px * math.sin(angle) + py * math.cos(angle),
        w * sx, h * sy, (turn or 0) + self.spriteTurn)
end

-- A box on the head, tilted with it.
function Figure:OnHead(name, b)
    local head = self.skin.head
    local x, y, r = b[1] + b[3] / 2, b[2] + b[4] / 2, math.rad(head[3])
    local draw = self.sprite and self.OnSprite or self.On
    draw(self, name, head[1] + x * math.cos(r) - y * math.sin(r), head[2] + x * math.sin(r) + y * math.cos(r), b[3], b[4], head[3])
end

-- The quest marker is a "?" for a while after a quest was handed in.
function Figure:HandIn() self.handedIn = GetTime() + 5 end

-- Lamps are lit from 8 in the evening until 6 in the morning, by the realm's clock.
local function dark()
    local hour = GetGameTime()
    return ns.Readable(hour) and (hour >= 20 or hour < 6)
end

local LAMP = { "halo", "bead", "shine" }
local SNORES = { { "bigz", 0 }, { "smallz", 1.5 } }
function Figure:RestCues(pose,t,still,native)
    for _,z in ipairs(SNORES) do
        local name=z[1]
        local cue=native and self.nativeRest[name] or self.tex[name]
        local visible=pose.snore or (pose.yawn and name=="smallz") or false
        cue:SetShown(visible)
        if visible then
            local b=ART[name]
            local p=still and .4 or t<z[2] and 0 or ((t-z[2])%3)/3
            local alpha=pose.yawn and (still and .8 or .55+.4*math.abs(math.sin(t*3))) or (p<.4 and p/.4 or (1-p)/.6)
            local x,y=b[1]+16,b[2]+24-18*p
            if native then
                cue:ClearAllPoints();cue:SetPoint("CENTER",self.frame,"TOPLEFT",x*self.k,-y*self.k)
                cue:SetSize(32*self.k,32*self.k)
            else self:Put(name,x,y,32,32) end
            cue:SetAlpha(alpha)
        end
    end
end
local HEARTS = { { "heart1", 38 }, { "heart2", 164 }, { "heart3", 58 } }
local STARS = { "star1", "star2", "star3" }

-- Calculate the illustration transform once, before either sprite or accessories is drawn.
local function spriteMotion(kind, pose, t, still, active)
    local turn, lift = 0, 0
    if not still then
        if kind == "wisp" then lift = -5 + 4 * math.sin(t * 3)
        elseif active and kind == "cinderclaw" then turn, lift = 7 * math.sin(t * 6), -5 * math.abs(math.sin(t * 6))
        elseif active and kind == "ashfang" then lift = -6 * math.abs(math.sin(t * 9))
        elseif active and kind == "scrapwing" then turn, lift = 8 * math.sin(t * 10), -7 * math.abs(math.sin(t * 10))
        elseif active and kind == "bristle" then turn, lift = 3 * math.sin(t * 13), -3 * math.abs(math.sin(t * 13)) end
        if pose == "asleep" or pose == "dead" then turn = 12
        elseif pose == "yawn" then turn=turn+4*math.sin(t*3);lift=lift-2*math.abs(math.sin(t*3)) end
    end
    return turn, lift
end

-- still: hold everything in place, for people who want less motion.
function Figure:Draw(still)
    local pose, tex, skin = POSES[self.pose], self.tex, self.skin
    local t = still and 0 or GetTime() - self.started
    local dx, dy, ears = 0, 0, pose.ears or 0
    if pose.hops then dy = hop(t, pose.hops) end
    if pose.ghost then dy = swing(-4, -12, 1.5, t) end
    if pose.dance then dx, dy, ears = swing(-6, 6, 0.36, t), swing(0, -6, 0.18, t), swing(-14, 14, 0.36, t) end
    if pose.walk then dx, dy, ears = swing(-2, 2, 0.3, t), swing(0, -3, 0.15, t), swing(-4, 4, 0.3, t) end
    self.k, self.dx, self.dy = self.size / CANVAS, dx, dy
    self.sx, self.sy = swing(1, 1.015, 1.6, t), swing(1, 0.975, 1.6, t)
    local flourish = pose.hops or pose.dance or pose.hearts or pose.sparks or pose.wave
    local kind = skin.key
    local active = flourish and not (pose.ghost or self.pose == "dead" or self.pose == "asleep")
    self.spriteTurn, self.spriteLift = spriteMotion(kind, self.pose, t, still, active)
    if active and kind == "morel" and not still then
        -- The cap is painted into the shell: a tiny coordinated squash keeps its face and hat aligned.
        self.sx = self.sx + .035 * math.sin(t * 9)
        self.sy = self.sy - .025 * math.sin(t * 9)
        ears = ears + 8 * math.sin(t * 9)
    end
    local spin = active and kind == "coglet" and not still and (t * 100 % 360) or 0
    if active and kind == "pebble" and not still then ears = ears + 6 * math.sin(t * 14) end

    if pose.yawn and not still then self.sy=self.sy+.06*math.abs(math.sin(t*3));self.sx=self.sx-.02*math.abs(math.sin(t*3)) end
    local b = ART.shadow
    self:Put("shadow", b[1] + b[3] / 2, b[2] + b[4] / 2, b[3], b[4])
    if pose.walk then -- one foot, then the other
        self:Put("foot1", 80 + dx, 179 + math.min(0, swing(-6, 6, 0.3, t)), 40, 20)
        self:Put("foot2", 120 + dx, 179 + math.min(0, swing(6, -6, 0.3, t)), 40, 20)
    else
        local along = pose.dance and 0 or dx
        self:Put("foot1", 80 + along, 179 + dy, 40, 20)
        self:Put("foot2", 120 + along, 179 + dy, 40, 20)
    end
    self:On("earl", skin.earl[1], skin.earl[2], 88, 88, ears + spin)
    self:On("earr", skin.earr[1], skin.earr[2], 88, 88, -ears - spin)
    self:On("shell", 100, 100, 200, 200)
    b = ART[pose.face]
    self:On(pose.face, b[1] + b[3] / 2, b[2] + b[4] / 2, b[3], b[4])
    b = ART.eyes -- shut towards their middle
    for _, eyes in ipairs({ "eyes", "hoodeyes" }) do
        self:On(eyes, b[1] + b[3] / 2, b[2] + b[4] / 2, b[3], math.max(0.1, b[4] * (pose.eyes and blink(t) or 1)))
    end
    for slot, hat in pairs(self.worn) do
        b = hat.box
        if hat.where == "head" then
            self:OnHead(slot, b)
        elseif hat.where == "over" then -- floats by itself, but keeps beside the bead
            local x, y = skin.mark[1] + dx, skin.mark[2] + swing(-1.5, 1.5, 1.2, t)
            local done = self.handedIn ~= nil and GetTime() < self.handedIn
            self:Put("quest", x, y, b[3], b[4])
            self:Put("questdone", x, y, b[3], b[4])
            tex.quest:SetShown(not done)
            tex.questdone:SetShown(done)
        elseif self.sprite and skin.face and (hat.where == "face" or hat.where == "hood") then
            self:OnSprite(slot, skin.face[1], skin.face[2], b[3] * .68, b[4] * .68, skin.head[3])
        elseif self.sprite and skin.pack and hat.where == "body" then
            self:OnSprite(slot, skin.pack[1], skin.pack[2], b[3] * .68, b[4] * .8)
        else
            self:On(slot, b[1] + b[3] / 2, b[2] + b[4] / 2, b[3], b[4])
        end
    end
    for _, part in ipairs({ "hoodshade", "packback" }) do
        b = ART[part]
        self:On(part, b[1] + b[3] / 2, b[2] + b[4] / 2, b[3], b[4])
    end
    self:OnHead("lampglow", ART.lampglow)
    tex.lampglow:SetShown(self.lamp and dark())

    local left, right = pose.arms[1], pose.arms[2]
    local lx, ly, lturn, rx, ry, rturn = left[1], left[2], left[3], right[1], right[2], right[3]
    if pose.wave then -- the whole arm turns around the shoulder, 148,138
        local a = swing(-8, 16, 0.35, t)
        local r = math.rad(a)
        rx, ry, rturn = 148 + 10 * math.cos(r) + 15 * math.sin(r), 138 + 10 * math.sin(r) - 15 * math.cos(r), rturn + a
    elseif pose.dance then
        local a = swing(0, 14, 0.36, t)
        ly, ry = ly + a, ry + 14 - a
    elseif pose.walk then
        local a = swing(-14, 14, 0.3, t)
        lturn, rturn = lturn + a, rturn + a
    end
    self:On("arm1", lx, ly, 40, 40, lturn)
    self:On("arm2", rx, ry, 40, 40, rturn)

    for _, part in ipairs(LAMP) do self:On(part, skin.bead[1], skin.bead[2], 40, 40) end
    tex.halo:SetAlpha((pose.pulse and swing(0.35, 0.1, 0.7, t) or 0.35) * (pose.ghost and 0.7 or 1))

    -- Short, bounded signature effects; less motion keeps a fixed accent.
    local ink = active and kind == "nib"
    for i = 1, 3 do
        local name = "inkdrop" .. i
        local p = still and .4 or math.min(1, math.max(0, t - (i - 1) * .12) / .8)
        local visible = ink and (still or p < 1)
        tex[name]:SetShown(visible or false)
        if visible then
            self:Put(name, 100 + (i - 2) * (24 + p * 26), 92 - 28 * p + (i % 2) * 12, 17, 17, still and 0 or (i - 2) * 20)
            tex[name]:SetAlpha(still and .75 or 1 - p)
        end
    end
    for i = 1, 2 do
        local name = "mossfleck" .. i
        local p = still and .35 or math.min(1, math.max(0, t - (i - 1) * .15) / .9)
        local visible = active and kind == "pebble" and (still or p < 1)
        tex[name]:SetShown(visible or false)
        if visible then
            self:Put(name, i == 1 and 60 - 22 * p or 140 + 22 * p, 66 + p * 36, 18, 18, still and 0 or p * 60)
            tex[name]:SetAlpha(still and .7 or 1 - p)
        end
    end
    local flame = kind == "wick" and self.pose ~= "dead" and not pose.ghost
    tex.flameglow:SetShown(flame)
    if flame then
        self:On("flameglow", 100, 30, 40, 40 + (still and 0 or 4 * math.sin(t * 11)))
        tex.flameglow:SetAlpha(still and .8 or .75 + .2 * math.sin(t * 9))
    end

    if pose.stars then self:Put("stars", 100, 100, 200, 200) end
    if pose.sparks then
        b = ART.sparks
        self:Put("sparks", b[1] + b[3] / 2, b[2] + b[4] / 2, b[3], b[4])
    end
    self:RestCues(pose,t,still,false)
    if pose.hearts then
        for i, heart in ipairs(HEARTS) do
            local wait = (i - 1) * 0.45
            local p = still and 0.3 * i - 0.1 or t < wait and 0 or ((t - wait) % 1.5) / 1.5
            tex[heart[1]]:SetAlpha(p < 0.2 and p / 0.2 or (1 - p) / 0.8)
            self:Put(heart[1], heart[2] + 4 * math.sin(p * 6 + i), 78 - 46 * p, 32, 32)
        end
    end
    if pose.orbit then
        for i, star in ipairs(STARS) do
            local a = t * 4 + i * 2 * math.pi / 3
            self:Put(star, 100 + 52 * math.cos(a), 60 + 11 * math.sin(a), 24, 24)
        end
    end
    self:DrawCollection(pose, t, still, active)
end

-- Standard AnimationData IDs, queried against each actual model before use.
-- Skeletons that lack an emote use stand and the same UI effects; nothing acts on the player.
local NATIVE_ANIMS = { idle = 0, ghost = 0, walk = 4, wave = 67, happy = 68, cheer = 68,
    dance = 69, wow = 67, love = 68, asleep = 71, dead = 1, yawn = 0 }
local function supports(model, animation)
    local ok, has = safeCall(model, "HasAnimation", animation)
    return ok and ns.Readable(has) and has == true
end
-- Native model movement/reaction effects remain local UI only.
-- A failed/unavailable model keeps the legacy Nib body visible rather than displaying a blank frame.
function Figure:DrawCollection(pose, t, still, active)
    local tex, skin = self.tex, self.skin
    local model = self.nativeModel
    if ns.IsNativeSkin(skin) and model and self.nativeUntil then
        local ok, file = safeCall(model, "GetModelFileID")
        if ok and positiveID(file) then
            local allowed,_,curated=ns.CustomModelAllowed(skin,model)
            if not allowed then
                self.nativeUntil=nil;model:Hide()
                if curated and skin.customModel and ns.db.customModels[skin.key] then
                    C_Timer.After(0,function() ns.GrandfatherLoadedAlias(skin.key,curated) end)
                end
                return
            end
            self.nativeReady, self.nativeUntil, self.nativeNextCheck = true, nil, GetTime() + 2
            safeCall(model, "SetCamDistanceScale", 1.2)
            safeCall(model, "SetRotation", .35)
        elseif GetTime() >= self.nativeUntil then
            if skin.creature and not self.nativeCreatureTried then
                self.nativeCreatureTried = true
                safeCall(model, "ClearModel")
                self.nativeUntil = safeCall(model, "SetCreature", skin.creature, skin.liveTarget and skin.verifiedDisplay or 0) and GetTime() + 8 or nil
                if not self.nativeUntil then model:Hide() end
            else
                self.nativeUntil = nil; model:Hide()
            end
        end
    end
    if ns.IsNativeSkin(skin) and model and self.nativeReady and GetTime() >= self.nativeNextCheck then
        self.nativeNextCheck = GetTime() + 2
        local ok, file = safeCall(model, "GetModelFileID")
        if not ok or not positiveID(file) then
            -- Reinitialize once after a model was lost, e.g. from hiding and showing its parent.
            self.nativeKey = nil
            self:NativeLook(skin)
            self.pose = nil
            self:SetPose(self.lastPose or "idle", self.lastColor or {1,1,1})
        end
    end
    if self.sprite and skin.spritePath and type(tex.sprite.IsObjectLoaded)=="function" then
        local ok,loaded=safeCall(tex.sprite,"IsObjectLoaded")
        if not ok or type(loaded)~="boolean" or (issecretvalue and issecretvalue(loaded)) or not loaded then
            -- Keep Nib while the texture is pending; the transparent region may load asynchronously.
            self:On("sprite",100,100,200,200)
            tex.sprite:SetAlpha(0)
            return
        end
        tex.sprite:SetAlpha(pose.ghost and .7 or 1)
    end
    if self.nativeBadge and not (self.nativeReady and self.worn.holiday) then self.nativeBadge:Hide() end
    if self.nativeRest and not self.nativeReady then for _,cue in pairs(self.nativeRest) do cue:Hide() end end
    if not (self.sprite or self.nativeReady) then return end
    for _, part in ipairs(BODY) do tex[part]:Hide() end
    for _, part in ipairs(FACES) do tex[part]:Hide() end
    for _, part in ipairs({ "eyes", "hoodeyes", "hoodshade", "packback", "halo", "shine", "bead" }) do tex[part]:Hide() end
    if self.sprite then
        -- Whole-sprite motion: distinct dragon swoop, wolf bounce, raven flutter, orb float, boar stomp.
        self:On("sprite", 100, 100 + self.spriteLift, 200, 200, self.spriteTurn)
        tex.sprite:SetShown(true)
    else
        model:ClearAllPoints()
        model:SetPoint("CENTER", self.frame, "CENTER", self.dx * self.k, -self.dy * self.k)
        local scale=pose.yawn and not still and (.94+.035*math.abs(math.sin(t*3))) or .94
        model:SetSize(self.size * scale, self.size * scale)
        model:SetAlpha(pose.ghost and .55 or 1)
        if self.nativePose ~= self.pose then
            self.nativePose = self.pose
            local requested = NATIVE_ANIMS[self.pose] or 0
            local chosen = supports(model, requested) and requested or supports(model, 0) and 0
            if chosen ~= false and chosen ~= nil and safeCall(model, "SetAnimation", chosen, 0) then
                self.nativeAnim = chosen
            else self.nativeAnim = nil end
        end
        local pause = still or ((self.pose == "dead" or self.pose == "asleep") and (not self.nativeAnim or self.nativeAnim == 0))
        if self.nativeStill ~= pause then safeCall(model, "SetPaused", pause); self.nativeStill = pause end
        model:Show()
        tex.holiday:Hide()
        tex.bigz:Hide();tex.smallz:Hide()
        if self.nativeRest then self:RestCues(pose,t,still,true) end
        if self.nativeBadge then
            if self.worn.holiday then
                local badge = self.nativeBadge
                badge:ClearAllPoints()
                badge:SetPoint("CENTER", self.frame, "TOP", self.dx * self.k, -(27 + self.dy) * self.k)
                badge:SetSize(self.size * .29, self.size * .29)
                badge:SetAlpha(pose.ghost and .7 or 1)
                badge:Show()
            else self.nativeBadge:Hide() end
        end
    end
end
