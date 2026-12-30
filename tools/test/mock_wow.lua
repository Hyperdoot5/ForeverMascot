-- Minimal fake WoW: Forever client. It proves logic only, not real-client behaviour.
Mock = {}
local M = Mock
local function noop() end

-- Only these widget functions exist, all checked against the client's own API list (Gethe/wow-ui-source, "forever").
local PLAIN = {}
for name in ([[SetFrameStrata SetMovable SetClampedToScreen SetDontSavePosition SetHitRectInsets SetSnapToPixelGrid
    SetTexelSnappingBias SetTextureSliceMargins SetAllPoints SetShadowColor SetJustifyH SetTextColor SetFrameLevel]]):gmatch("%S+") do PLAIN[name] = noop end

local Widget = setmetatable({}, { __index = PLAIN })
local function setter(name, field) Widget["Set" .. name] = function(self, ...) self[field] = { ... } end end
setter("ColorTexture", "colorTexture"); setter("VertexColor", "tint"); setter("Size", "size"); setter("Rotation", "turn")
local function forbiddenInput(name)
    M.inputCalls[#M.inputCalls+1]=name
    error("Forbidden addon-side input manipulation: "..name)
end
function Widget.SetScript(self, name, fn)
    if name:match("^OnGamePad") or name=="OnKeyDown" or name=="OnKeyUp" or name=="OnChar" then forbiddenInput(name) end
    self.scripts[name] = fn
end
for _,name in ipairs({"EnableKeyboard","EnableGamePadButton","EnableGamePadStick","SetPropagateKeyboardInput","SetAttribute","SetBinding","SetFocus"}) do
    local operation=name
    Widget[operation]=function()forbiddenInput(operation)end
end
function Widget.SetText(self, t) self.text = t end
function Widget.GetText(self) return self.text end
function Widget.SetAutoFocus(self,v) self.autoFocus=v end
function Widget.SetMaxLetters(self,v) self.maxLetters=v end
function Widget.ClearFocus(self) self.focus=false end
function Widget.GetFont() return "font.ttf", 12, "" end
function Widget.SetFont(self, file, size) assert(file == "font.ttf"); self.fontSize = size end
function Widget.SetWidth(self, w) self.width = w end

function Widget.SetMinMaxValues(self,low,high)
    self.low,self.high=low,high
    if self.value==nil then self.value=low end
end
function Widget.SetValueStep(self,v) self.step=v end
function Widget.SetObeyStepOnDrag(self,v) self.obeyStep=v end
function Widget.GetValue(self) return self.value end
function Widget.SetValue(self,v)
    -- Native slider may initially report min before its thumb is placed; only an actual change lays it out.
    if self.value==v then return end
    self.value=v;self.thumbPosition=v
    if self.scripts.OnValueChanged then self.scripts.OnValueChanged(self,v) end
end
function Widget.SetJustifyV(self,v) self.justifyV=v end
function Widget.SetWordWrap(self,v) self.wordWrap=v end

function Widget.GetStringWidth(self) return #(self.text or "") * 6.5 end
function Widget.GetStringHeight(self)
    if (self.text or "") == "" then return 0 end
    return 13 * (self.width and self.width > 0 and math.ceil(self:GetStringWidth() / self.width) or 1)
end
function Widget.SetTexture(self, file) self.file = file end
function Widget.IsObjectLoaded(self) return not M.player.texturePending end
function Widget.SetAlpha(self, a) self.alpha = a end
function Widget.GetEffectiveAlpha(self) return (self.alpha or 1)*(self.parent and self.parent:GetEffectiveAlpha() or 1) end
function Widget.ClearModel(self) self.modelFile = nil; self.modelAt = nil end
function Widget.SetDisplayInfo(self,id)
    if M.player.noDisplay then error("unsupported display") end
    self.display, self.creature = id, nil
    if not M.player.missingModel and not M.player.missingDisplayModel then self.modelAt = M.now + (M.player.modelDelay or 0); self.modelFile = id + 1000000 end
end
function Widget.SetCreature(self,id,display)
    if M.player.noCreature then error("unsupported creature") end
    self.creature, self.display = id, display and display>0 and display or nil
    if not M.player.missingModel then self.modelAt = M.now + (M.player.modelDelay or 0); self.modelFile = id + 2000000 end
end

function Widget.SetUnit(self,unit)
    if M.player.noSetUnit then return false end
    assert(unit=="target")
    local guid=M.player.targetGUID
    local id=type(guid)=="string" and tonumber(guid:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-%x+$"))
    if not id then return false end
    self.creature=id
    self.display=M.player.targetDisplay or (M.player.creatureDisplay and M.player.creatureDisplay[id]) or id+200000
    if not M.player.missingModel then self.modelAt=M.now+(M.player.modelDelay or 0);self.modelFile=id+2000000 end
    return true
end

function Widget.GetModelFileID(self) return self.modelAt and M.now >= self.modelAt and self.modelFile or 0 end
function Widget.GetDisplayInfo(self)
    return M.player.wrongDisplay and 999 or self.display or
        self.creature and ((M.player.creatureDisplay and M.player.creatureDisplay[self.creature]) or self.creature+200000) or 0
end
function Widget.SetPaused(self,v) self.paused = v end
function Widget.HasAnimation(self,id)
    if M.player.secretAnimation then return M.SECRET end
    return id == 0 or M.player.modelAnimations and M.player.modelAnimations[id] == true or false
end
function Widget.SetAnimation(self,id,variation)
    assert(self:HasAnimation(id)==true);self.animation=id;self.variation=variation
end
function Widget.SetCamDistanceScale(self,v) self.camera = v end
function Widget.SetDesaturated(self, v) self.gray = v end
function Widget.ClearAllPoints(self) self.point = nil end
function Widget.SetPoint(self, ...) self.point = { ... } end
function Widget.Show(self)
    if self.shown then return end
    self.shown = true; if self.pageTitle then M.opened=self.pageTitle end
    if self.scripts.OnShow then self.scripts.OnShow(self) end
end
function Widget.Hide(self)
    if not self.shown then return end
    self.shown = false
    if self.scripts.OnHide then self.scripts.OnHide(self) end
end
function Widget.SetShown(self, v) if v then self:Show() else self:Hide() end end
function Widget.IsShown(self) return self.shown end
function Widget.EnableMouse(self, v) self.mouse = v end
function Widget.SetEnabled(self, v) self.enabled = v end
function Widget.SetChecked(self, v) self.checked = v end
function Widget.GetChecked(self) return self.checked end
function Widget.CreateTexture(self, name, layer, template, sub)
    assert(not sub or (sub >= -8 and sub <= 7), "sublevel " .. tostring(sub)); return M.New("Texture", nil, self)
end
function Widget.CreateLine(self,name,layer,template,sub) return M.New("Line",nil,self) end
function Widget.SetStartPoint(self,...) self.startPoint={...} end
function Widget.SetEndPoint(self,...) self.endPoint={...} end
function Widget.SetThickness(self,v) self.thickness=v end
function Widget.SetFrameStrata(self,v) self.strata=v end
function Widget.GetFrameStrata(self) return self.strata or (self.parent and self.parent:GetFrameStrata()) or "MEDIUM" end
function Widget.GetFrameLevel() return 2 end
function Widget.IsVisible(self) return self.shown and (not self.parent or self.parent:IsVisible()) end
function Widget.CreateFontString(self) return M.New("FontString", nil, self) end
function Widget.RegisterEvent(self, e) self.events[e] = true end
function Widget.RegisterUnitEvent(self, e) self.events[e] = true end
function Widget.RegisterForDrag(self, b) self.drag = b end
function Widget.StartMoving(self) self.moving = true end
function Widget.StopMovingOrSizing(self) self.moving = false end

function Widget.SetHeight(self,v) self.size=self.size or {0,0};self.size[2]=v end
function Widget.SetScrollChild(self,child) self.scrollChild=child end
function Widget.GetVerticalScroll(self) return self.verticalScroll or 0 end
function Widget.GetVerticalScrollRange(self) return math.max(0,(self.scrollChild and self.scrollChild:GetHeight() or 0)-self:GetHeight()) end
function Widget.SetVerticalScroll(self,v) self.verticalScroll=math.max(0,math.min(self:GetVerticalScrollRange(),v)) end
function Widget.EnableMouseWheel(self,v) self.mouseWheel=v end

function Widget.SetScale(self,v) self.scale=v end
function Widget.GetEffectiveScale(self) return (M.uiScale or 1)*(self.scale or 1) end
function Widget.GetWidth(self) return self.size and self.size[1] or 0 end
function Widget.GetHeight(self) return self.size and self.size[2] or 0 end
function Widget.GetTop(self) return self.point and (self.point[5] or 0) + self:GetHeight() end
function Widget.GetCenter(self)
    if self==UIParent then return self:GetWidth()/2,self:GetHeight()/2 end
    if self==ForeverMascotOwnedMenu then
        if M.menuBadCenter then return M.SECRET,M.SECRET end
        if M.menuDropX then return M.menuDropX,M.menuDropY end
        if self.point and self.point[3]=="BOTTOMLEFT" then return self.point[4],self.point[5] end
        return UIParent:GetWidth()/2,UIParent:GetHeight()/2
    end
    return M.dropX or self.point[4], M.dropY or (self.point[5] or 0) + self:GetHeight() / 2
end

function M.New(kind, name, parent)
    local titles={ForeverMascotOptions="Forever Mascot",ForeverMascotWardrobe="All colors & hats",ForeverMascotCatalogue="Mascot catalogue",ForeverMascotDisplay="Placement & display",ForeverMascotLocations="Saved locations",ForeverMascotMovement="Walking & movement",ForeverMascotReactions="What it reacts to",ForeverMascotAdventure="Mascot adventures",ForeverMascotCustom="Custom Mascots",ForeverMascotSounds="Mascot sounds"}
    local w = setmetatable({ kind = kind, scripts = {}, events = {}, shown = true, parent = parent, pageTitle=titles[name] }, { __index = Widget })
    M.widgets[#M.widgets + 1] = w
    if name then _G[name] = w end
    return w
end

local SECRET = {}
M.SECRET = SECRET

function M.Boot(dir, db, state)
    M.widgets, M.printed, M.timers, M.now, M.opened = {}, {}, {}, 1000, nil
    M.inputCalls,M.hookCalls={},{}
    M.dropX, M.dropY = nil, nil; M.menuDropX,M.menuDropY,M.menuBadCenter=nil,nil,false; M.cursorX,M.cursorY=0,0; M.uiScale=1; GetCursorPosition=function()return M.cursorX,M.cursorY end
    M.player = state or {}
    M.sent, M.hour, M.today, M.mail, M.free, M.zone = {}, 12, M.date or 420, false, M.player.free or 10, "Durotar"
    M.bags = M.player.bags or {}
    M.roster = M.player.roster or { { "Bob", "Realm" }, { "Bob", "Other Realm" }, { "Cara", "Realm" }, { "Dan", "Realm" } }
    math.randomseed(7)
    ChatFrame1, Minimap, MainActionBar, PlayerFrame, EllesmereUIUnitFrames_Player = nil, nil, nil, nil, nil
    ForeverMascotDB = db
    ForeverMascotOwnedMenu=nil
    UIParent = M.New("Frame"); UIParent.size = { 1365, 768 }
    ChatFrame1, Minimap = M.New("Frame"), M.New("Frame")
    SlashCmdList = {}
    date = function(f)
        if f == "%Y-%m-%d" then return "2026-12-24" end
        assert(f == "%m%d"); return ("%04d"):format(M.today)
    end
    C_EventUtils = { IsEventValid = function(event) return not (M.player.unsupportedEvents and M.player.unsupportedEvents[event]) end }
    IsMounted = function() return M.player.mounted or false end
    IsFishingLoot = function() return M.player.fishingLoot or false end
    UnitHealth = function() return M.player.hp or 100 end
    UnitHealthMax = function() return M.player.hpmax or 100 end
    C_TradeSkillUI = { GetAllRecipeIDs = function() return { 123 } end, GetRecipeInfo = function(id) return { learned = id == 123 } end }
    GetGameTime = function() return M.hour, 0 end
    GetRealZoneText = function() return M.zone end
    GetInstanceInfo = function()
        if M.player.instanceError then error("unavailable instance") end
        return "instance", M.player.instanceKind or "none", 0, "", 0, 0, false, M.player.instanceID or 1
    end
    C_Map = { GetBestMapForUnit = function(unit)
        assert(unit == "player")
        if M.player.mapError then error("unavailable map") end
        return M.player.mapID
    end,
    GetMapInfo=function(id)
        if not M.player.mapNames then return nil end
        return {mapID=id,name=M.player.mapNames[id] or ("Zone-"..id),mapType=3}
    end,
    GetMapChildrenInfo=function(id,kind,all)
        assert(id==947 and all==true)
        if not M.player.mapNames then return nil end
        local set={}
        for _,d in pairs(M.ns.DISCOVERIES) do
            if d.map then set[d.map]=true end
            if d.maps then for id in pairs(d.maps) do set[id]=true end end
        end
        local rows={}
        for id in pairs(set) do if id~=M.player.omitMap then rows[#rows+1]=C_Map.GetMapInfo(id) end end
        for _,row in ipairs(M.player.extraMapRows or {}) do rows[#rows+1]=row end
        return rows
    end }
    HasNewMail = function() return M.mail end
    IsResting = function() return M.player.resting or false end
    M.sounds,M.stopped={},{}
    PlaySoundFile=function(path,channel)
        local handle=#M.sounds+100
        M.sounds[#M.sounds+1]={path=path,channel=channel,handle=handle}
        if M.player.soundDecline then return nil end
        if M.player.soundError then error("sound refused") end
        return true,handle
    end
    StopSound=function(handle) M.stopped[#M.stopped+1]=handle end
    InCombatLockdown = function() return M.player.fighting or false end
    IsInGroup = function(kind) return M.player.group ~= nil and (kind == nil or M.player.group == "instance") end
    IsInRaid = function() return M.player.group == "raid" end
    LE_PARTY_CATEGORY_INSTANCE = 2
    GetAchievementInfo = function(id)
        if M.player.achievementUnavailable then error("unavailable achievement") end
        local entry=M.player.achievementResults and M.player.achievementResults[id]
        if type(entry)=="table" and entry~=M.SECRET then return entry.id or id,"Achievement",10,entry.done end
        return id,"Explore Durotar",10,entry
    end
    GetAchievementNumCriteria=function(id)
        if M.player.criteriaUnavailable then error("unavailable criteria") end
        local list=M.player.criteria and M.player.criteria[id]
        return list and #list or 0
    end
    GetAchievementCriteriaInfo=function(id,index)
        local e=M.player.criteria[id][index]
        return "Criterion",e.kind,e.done,e.quantity or 0,1,"",0,e.asset,"",e.id or 111
    end
    Ambiguate = function(name) return (name:gsub("%-.*", "")) end
    UnitFullName = function(unit)
        if unit == "player" then
            if M.player.noIdentity then return M.SECRET, M.SECRET end
            return M.player.name or "Player", M.player.realm or "Realm"
        end
        local member = M.roster[tonumber(unit:match("^party(%d)$")) or 0]
        if member then return member[1], member[2] end
    end
    GetNormalizedRealmName = function() return M.player.noIdentity and M.SECRET or M.player.realm or "Realm" end
    GetRealmName = GetNormalizedRealmName
    UnitGUID = function(unit)
        if unit == "player" then return M.player.noIdentity and M.SECRET or M.player.guid end
        if unit == "target" then return M.player.targetGUID end
    end
    UnitIsPlayer = function(unit) assert(unit=="target");return M.player.targetPlayer or false end
    C_Container = {
        GetContainerNumSlots = function(bag)
            if M.bags[bag] then return M.bags[bag].capacity end
            return (bag == 0 or bag == 4) and 16 or 0
        end,
        GetContainerNumFreeSlots = function(bag)
            if M.bags[bag] then return M.bags[bag].free, M.bags[bag].family end
            return bag == 0 and M.free or bag == 4 and 5 or 0, bag == 4 and 1 or 0
        end,
    }
    C_ChatInfo = {
        PerformEmote = noop, RegisterAddonMessagePrefix = function(p) M.prefix = p end,
        SendAddonMessage = function(prefix, text, to) M.sent[#M.sent + 1] = prefix .. " " .. to .. " " .. text end,
    }
    hooksecurefunc = function(t, name, fn) M.hookCalls[#M.hookCalls+1]=name; local old = t[name]; t[name] = function(...) old(...); fn(...) end end
    SetBinding=function()forbiddenInput("SetBinding")end
    SetOverrideBinding=function()forbiddenInput("SetOverrideBinding")end
    SetOverrideBindingClick=function()forbiddenInput("SetOverrideBindingClick")end
    ClearOverrideBindings=function()forbiddenInput("ClearOverrideBindings")end
    SetCVar=function()forbiddenInput("SetCVar")end
    SetPreferredGamepadInteractTarget=function()forbiddenInput("SetPreferredGamepadInteractTarget")end
    HideUIPanel=function()forbiddenInput("HideUIPanel")end
    ShowUIPanel=function()forbiddenInput("ShowUIPanel")end
    SmartNavigation=setmetatable({}, {__index=function(_,k)return function()forbiddenInput("SmartNavigation."..tostring(k))end end})
    C_GamePad=setmetatable({}, {__index=function(_,k)return function()forbiddenInput("C_GamePad."..tostring(k))end end})
    GetTime = function() return M.now end
    print = function(s) M.printed[#M.printed + 1] = s end
    CreateFrame = function(kind, name, parent)
        if kind == "PlayerModel" and M.player.noModelFrame then error("unsupported model") end
        return M.New(kind, name, parent)
    end
    C_UIFileAsset={IsKnownFile=function(path) return not M.player.missingTexture end}
    C_PetJournal = {
        GetNumDisplays = function(species)
            if M.player.noJournal then error("unavailable journal") end
            return M.player.displayVariants and M.player.displayVariants[species] and #M.player.displayVariants[species] or 1
        end,
        GetDisplayIDByIndex = function(species,index)
            if M.player.noJournal then error("unavailable journal") end
            return M.player.secretDisplay and M.SECRET or M.player.displayVariants and M.player.displayVariants[species]
                and M.player.displayVariants[species][index] or species + 100000
        end
    }
    C_Timer = { After = function(s, fn) M.timers[#M.timers + 1] = { at = M.now + s, fn = fn } end }
    UnitIsGhost = function() return M.player.ghost or false end
    UnitIsDeadOrGhost = function() return M.player.dead or M.player.ghost or false end
    UnitIsAFK = function() return M.player.afk or false end
    issecretvalue = function(v) return v == SECRET end
    LOOT_ITEM_SELF, LOOT_ITEM_SELF_MULTIPLE = "You receive loot: %s.", "You receive loot: %sx%d."
    M.quality = {}
    C_Item = { GetItemQualityByID = function(link) return M.quality[link:match("item:(%d+)")] end }
    ITEM_QUALITY_COLORS = { [0] = { r = .6, g = .6, b = .6 }, { r = 1, g = 1, b = 1 }, { r = .12, g = 1, b = 0 },
        { r = 0, g = .44, b = .87 }, { r = .64, g = .21, b = .93 } }
    M.settingsRegistrations,M.settingsOpens,M.nativeMenuCalls=0,0,0
    M.nativeSettingsFrame=nil;M.nativePanels={};M.nativeControls={};M.nativeButtons={};M.nativeCategory=nil;M.nativeRegistrationCount=0
    InputUtil=M.player.missingGamepadMode and nil or {IsGamepadUIEnabled=function()
        if M.player.badGamepadMode then error("mode unavailable") end
        if M.player.secretGamepadMode then return M.SECRET end
        return M.player.gamepadUI==true
    end}
    if M.player.missingGamepadMode then InputUtil=nil end
    Settings = {
        RegisterCanvasLayoutCategory = function(panel, name) M.settingsRegistrations=M.settingsRegistrations+1;M.nativeSettingsFrame=panel;M.nativePanels[name]=panel;return { GetID = function() return name end } end,
        RegisterCanvasLayoutSubcategory = function(_,panel,name) M.settingsRegistrations=M.settingsRegistrations+1;M.nativePanels[name]=panel;return {GetID=function()return name end} end,
        RegisterVerticalLayoutCategory = function(name)
            M.settingsRegistrations=M.settingsRegistrations+1
            return {GetID=function()return name end,name=name,vertical=true}
        end,
        VarType={Boolean="boolean",Number="number"},
        RegisterProxySetting=function(cat,var,kind,label,default,get,set)
            assert(cat.vertical and not M.nativeControls[var])
            local v={var=var,kind=kind,label=label,default=default,get=get,set=set};M.nativeControls[var]=v;return v
        end,
        CreateSliderOptions=function(lo,hi,step)
            return {lo=lo,hi=hi,step=step,SetLabelFormatter=noop}
        end,
        CreateSlider=function(cat,set,opts,tooltip) assert(cat.vertical);set.options=opts;set.control="slider";return set end,
        CreateCheckbox=function(cat,set,tooltip) assert(cat.vertical);set.control="checkbox";return set end,
        RegisterInitializer=function(cat,init) assert(cat.vertical);M.nativeButtons[init.text]=init;return init end,
        RegisterAddOnCategory=function(cat) M.nativeRegistrationCount=M.nativeRegistrationCount+1;M.nativeCategory=cat end,
        OpenToCategory = function(id) M.settingsOpens=M.settingsOpens+1;M.UserOpenNative(id) end,
    }
    MinimalSliderWithSteppersMixin={Label={Right=2}}
    if not M.player.missingNativeButton then
        CreateSettingsButtonInitializer=function(name,text,click,tip,tags) assert(tags~=nil);return {name=name,text=text,click=click} end
    else CreateSettingsButtonInitializer=nil end
    if M.player.missingNativeSettings then Settings.RegisterVerticalLayoutCategory=nil end
    function M.UserOpenNative(id)
        if M.nativeCategory and M.nativeCategory.vertical and M.nativeCategory.name==id then M.nativeOpened=id;return true end
        for k,panel in pairs(M.nativePanels) do if k~=id and panel:IsShown() then panel:Hide() end end
        local p=assert(M.nativePanels[id],"Native category missing "..id)
        p:Show();M.opened=id
    end
    function M.UserChangeNative(var,value)
        local control=assert(M.nativeControls[var],"Missing native control "..var)
        assert(control.control)
        return control.set(value)
    end
    MenuUtil = { CreateContextMenu = function(_, build)
        M.nativeMenuCalls=M.nativeMenuCalls+1
        assert(not (M.player.gamepadUI or M.player.missingGamepadMode or M.player.badGamepadMode or M.player.secretGamepadMode),"Native menu called while gamepad/unknown")
        M.menu = {}
        local function item(path)
            return {
                CreateTitle = noop,
                CreateButton = function(_, label, fn) M.menu[path .. label] = fn or false; return item(path .. label .. "/") end,
                CreateRadio = function(_, label, is, fn) M.menu[path .. label] = fn; if is() then M.menu[path .. "*"] = label end end,
                SetEnabled = function(_, on) M.menu[path .. "off"] = not on end,
            }
        end
        build(nil, item(""))
    end }
    if M.player.missingNativeMenu then MenuUtil=nil end
    -- Every global the addon sets has to be ours.
    M.globals = {}
    setmetatable(_G, { __newindex = function(t, k, v) M.globals[k] = true; rawset(t, k, v) end })
    local ns = {}
    for line in io.lines(dir .. "/ForeverMascot.toc") do
        line = line:gsub("\r", "")
        if line:match("%.lua$") then assert(loadfile(dir .. "/" .. line))("ForeverMascot", ns) end
    end
    M.ns = ns
    M.packResults={}
    for _,pack in ipairs(M.player.packs or {}) do M.packResults[#M.packResults+1]=ForeverMascot_RegisterCustomSprite(pack[1],pack[2]) end
    M.Fire("PLAYER_ENTERING_WORLD", true, false)
    setmetatable(_G, nil)
    return ns
end

function M.Fire(event, ...)
    for _, w in ipairs(M.widgets) do
        if w.events[event] and w.scripts.OnEvent then w.scripts.OnEvent(w, event, ...) end
    end
end

-- Let time pass, in game-sized frames.
function M.Wait(seconds)
    local stop = M.now + seconds
    while M.now < stop - 1e-9 do
        M.now = math.min(stop, M.now + 0.02)
        for i = #M.timers, 1, -1 do
            if M.now >= M.timers[i].at then table.remove(M.timers, i).fn() end
        end
        if ForeverMascotFrame.shown then ForeverMascotFrame.scripts.OnUpdate(ForeverMascotFrame, 0.02) end
    end
end

-- The pictures of one mascot, back to front: { file, x, y, w, h, alpha, r, g, b, turn, gray }; x and y are the middle.
function M.Pictures(figure)
    local list = {}
    local frame = (figure or M.ns.figure).frame
    for _, w in ipairs(M.widgets) do
        if w.kind == "Texture" and w.shown and w.parent == frame then
            local c = w.tint or { 1, 1, 1 }
            list[#list + 1] = { w.file:match("([%w%-]+)%.tga$"), w.point[4], w.point[5], w.size[1], w.size[2],
                w.alpha or 1, c[1], c[2], c[3], w.turn and w.turn[1] or 0, w.gray and true or false }
        end
    end
    return list
end

-- The words in the bubble, or nil when there is none.
function M.Bubble()
    local bubble = M.ns.bubble
    if not bubble.shown then return nil end
    return bubble.title.text .. (bubble.line.text ~= "" and "|" .. bubble.line.text or ""), bubble
end

-- Tests interact only with real visible owned button widgets, not callback
-- descriptors or fabricated native menu paths.
function M.OwnedControl(name)
    for _,w in ipairs(M.widgets) do
        if w.parent==ForeverMascotOwnedMenu and w.ownedControl==name and w:IsVisible() then return w end
    end
end
function M.OwnedRow(name)
    for _=1,80 do
        for _,w in ipairs(M.widgets) do
            if w.parent==ForeverMascotOwnedMenu and w.menuLabel==name and w:IsVisible() then return w end
        end
        local nextButton=M.OwnedControl("Next")
        if not nextButton or not nextButton.enabled then return nil end
        nextButton.scripts.OnClick(nextButton)
    end
    error("Owned menu did not reach a bounded end")
end
function M.ClickOwnedPath(...)
    for _,name in ipairs({...}) do
        local row=assert(M.OwnedRow(name),"Missing visible owned menu row: "..name)
        assert(row.enabled,"Disabled owned menu row: "..name)
        row.scripts.OnClick(row)
    end
end
