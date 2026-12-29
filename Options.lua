-- Right-click quick menu and settings: game menu > Options > AddOns > Forever Mascot.
local _, ns = ...

local category, catalogueCategory, wardrobeCategory, displayCategory, customCategory, catalogueFrame, locationsCategory, movementCategory
local reactionCategory, adventureCategory, movementReturn
local pages = {}

local LOOT = {
    { 0, "Everything" }, { 2, "Green or better" }, { 3, "Blue or better" }, { 4, "Purple or better" },
}
local COMBAT = { { "fade", "Fades" }, { "hide", "Hides" }, { "show", "Stays as it is" } }

local function lootChoice()
    for i, choice in ipairs(LOOT) do if choice[1] >= ns.db.lootQuality then return i end end
    return #LOOT
end

-- ---------------------------------------------------------------- the menu

local function choices(root, title, list, setting, kind)
    local menu
    for _, entry in ipairs(list) do
        if not kind or ns.Unlocked(kind, entry.key) then
            menu = menu or root:CreateButton(title)
            menu:CreateRadio(kind=="skin" and ns.MascotLabel(entry.key) or entry.title, function() return ns.Get(setting) == entry.key end, function() ns.Set(setting, entry.key) end)
        end
    end
end

local function mascotChoices(mascot)
    for _, group in ipairs(ns.COLLECTIONS) do
        local list = {}
        for _, skin in ipairs(ns.SKINS) do if skin.collection == group and not skin.duplicateOf then list[#list + 1] = skin end end
        if group=="Custom Mascots" then
            local menu=mascot:CreateButton(group)
            if ns.CanAdoptTarget() then menu:CreateButton("Adopt Target",ns.AdoptTarget) end
            menu:CreateButton("Manage custom mascots",ns.OpenCustom)
            for _,skin in ipairs(list) do if ns.Unlocked("skin",skin.key) then
                menu:CreateRadio(ns.MascotLabel(skin.key),function() return ns.Get("skin")==skin.key end,function() ns.Set("skin",skin.key) end)
            end end
        elseif group=="Azeroth companions" and #list>16 then
            local menu=mascot:CreateButton(group)
            menu:CreateButton("Search catalogue",function() ns.OpenCatalogue() end)
            local ranges={{"A–F","a","f"},{"G–L","g","l"},{"M–R","m","r"},{"S–Z","s","z"}}
            for _,r in ipairs(ranges) do
                local entries={}
                for _,skin in ipairs(list) do
                    local initial=skin.title:sub(1,1):lower()
                    if initial>=r[2] and initial<=r[3] then entries[#entries+1]=skin end
                end
                table.sort(entries,function(a,b) return a.title<b.title end)
                choices(menu,r[1],entries,"skin","skin")
            end
        else choices(mascot, group, list, "skin", "skin") end
    end
end

function ns.OpenMenu(owner)
    if not (MenuUtil and MenuUtil.CreateContextMenu) then return ns.OpenOptions() end
    MenuUtil.CreateContextMenu(owner, function(_, root)
        root:CreateTitle(("%s, level %d"):format(ns.MascotLabel((ns.Look())), ns.Level()))
        local mascot = root:CreateButton("Mascot")
        mascotChoices(mascot)
        root:CreateButton("Browse all mascots",function() ns.OpenCatalogue("all") end)
        root:CreateButton("Browse Azeroth companions",function() ns.OpenCatalogue() end)
        if not ns.IsNativeSkin(ns.Skin(ns.Get("skin"))) then
            choices(root, "Color", ns.COLORS, "color", "color")
            choices(root, "Wears", ns.HAT_LIST, "hat", "hat")
        end
        choices(root, "Sits on", ns.AvailablePlacements(), "perch")
        choices(root, "Personality", ns.PERSONALITIES, "personality")
        local sizes = root:CreateButton("Size")
        for _, size in ipairs(ns.SIZES) do
            sizes:CreateRadio(size[1], function() return ns.db.size == size[2] end, function() ns.Set("size", size[2]) end)
        end
        sizes:CreateButton("Custom size", function() ns.OpenOptions() end)
        root:CreateButton("Lock in place", function() ns.SetLocked(true) end)
        root:CreateButton("Hide", function() ns.SetHidden(true) end)
        root:CreateButton("Settings", function() ns.OpenOptions() end)
    end)
end

-- ---------------------------------------------------------------- building blocks

local function newPage(name, title, explain)
    local page = CreateFrame("Frame", name, UIParent)
    page:Hide()
    page.widgets = {}
    pages[#pages + 1] = page
    function page:Text(words, font, x, y)
        local line = page:CreateFontString(nil, "ARTWORK", font)
        line:SetPoint("TOPLEFT", x, y)
        line:SetText(words)
        return line
    end
    function page:Add(widget, update)
        widget.Update = update
        page.widgets[#page.widgets + 1] = widget
        return widget
    end
    page:Text(title, "GameFontNormalLarge", 16, -16)
    page:Text(explain, "GameFontDisableSmall", 16, -38)
    page:SetScript("OnShow", function() ns.UpdateOptions() end)
    return page
end

local function wrapped(page, words, font, x, y, width)
    local line = page:Text(words, font, x, y)
    line:SetWidth(width); line:SetJustifyH("LEFT")
    return line
end

local function checkbox(page, x, y, label, get, set)
    local box = CreateFrame("CheckButton", nil, page, "UICheckButtonTemplate")
    box:SetPoint("TOPLEFT", x, y)
    local words = box:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    words:SetPoint("LEFT", box, "RIGHT", 4, 1)
    words:SetText(label)
    box.label = label
    box:SetScript("OnClick", function(self) set(self:GetChecked() and true or false) end)
    return page:Add(box, function(self) self:SetChecked(get()) end)
end

local function setting(page, x, y, key, label)
    return checkbox(page, x, y, label, function() return ns.db[key] end, function(on) ns.Set(key, on) end)
end

local function button(page, x, y, width, label, click, update)
    local b = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
    b:SetSize(width, 22)
    b:SetPoint("TOPLEFT", x, y)
    b:SetText(label)
    b:SetScript("OnClick", click)
    return page:Add(b, update)
end

-- The settings selectors use the same categorized menus as the short menu.
-- Locked entries remain visible with clues in the catalogue/wardrobe, never selectable here.
local function picker(page, y, label, list, key, kind)
    page:Text(label, "GameFontNormal", 210, y)
    local function items()
        return type(list)=="function" and list() or list
    end
    local hint=(kind=="skin" or key=="personality") and wrapped(page,"","GameFontDisableSmall",210,y-17,352) or nil
    local function canChoose()
        return not ((key=="color" or key=="hat") and ns.IsNativeSkin(ns.Skin(ns.Get("skin"))))
    end
    local selectButton
    local function open(self)
        if not canChoose() then return end
        if not (MenuUtil and MenuUtil.CreateContextMenu) then
            if kind=="skin" then ns.OpenCatalogue("all")
            elseif kind=="color" or kind=="hat" then ns.OpenWardrobe()
            elseif key=="perch" then ns.OpenLocations()
            else ns.Print("This client does not provide the selection menu.") end
            return
        end
        MenuUtil.CreateContextMenu(self,function(_,root)
            if kind=="skin" then
                mascotChoices(root)
                root:CreateButton("Browse all mascots",function() ns.OpenCatalogue("all") end)
                return
            end
            for _,entry in ipairs(items()) do
                if (not kind or ns.Unlocked(kind,entry.key)) and (key~="perch" or ns.PerchAvailable(entry.key)) then
                    root:CreateRadio(entry.title,function() return ns.Get(key)==entry.key end,function() ns.Set(key,entry.key);ns.UpdateOptions() end)
                end
            end
            if key=="perch" then root:CreateButton("Manage saved locations",ns.OpenLocations) end
        end)
    end
    selectButton=button(page,296,y+5,266,"",open,function(self)
        self:SetEnabled(canChoose())
        local selected=ns.Get(key)
        if kind=="skin" then
            local skin=ns.Skin(selected)
            if not skin then
                self:SetText("Missing custom mascot")
                local record=ns.db.customModels and ns.db.customModels[selected]
                hint:SetText(record and record.blockedAlias and "Known catalogue match; use its actual discovery instead."
                    or "Reinstall its pack or choose another mascot.")
            else
                self:SetText(ns.MascotLabel(selected))
                hint:SetText(not ns.Unlocked("skin",selected) and ns.UnlockRequirement("skin",selected)
                    or skin.partial and "Custom local | catalogue alias check pending"
                    or (skin.collection or "Classic") .. " | Available")
            end
            return
        end
        for _,entry in ipairs(items()) do
            if entry.key==selected then
                self:SetText(entry.title .. (canChoose() and "" or " (saved)"))
                if hint then hint:SetText(entry.description or "") end
                return
            end
        end
        self:SetText("Choose...")
        if hint then hint:SetText("") end
    end)
    local arrow=selectButton:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
    arrow:SetPoint("RIGHT",selectButton,"RIGHT",-9,0)
    arrow:SetText("v")
    if selectButton.GetFontString then
        local text=selectButton:GetFontString()
        if text and text.SetWidth then text:SetWidth(230);if text.SetWordWrap then text:SetWordWrap(false) end end
    end
    selectButton.picker,selectButton.pickerDropdown=key,true
    return selectButton
end

local function addBack(page,onBack)
    local b=button(page,478,-12,82,"< Back",onBack)
    b.isBackButton=true
    return b
end

function ns.UpdateOptions()
    for _, page in ipairs(pages) do
        if page:IsShown() then
            for _, widget in ipairs(page.widgets) do if widget.Update then widget:Update() end end
        end
    end
end

-- ---------------------------------------------------------------- the pages

local function lookPage()
    local page = newPage("ForeverMascotOptions", "Forever Mascot",
        "Appearance and progression. Drag to move, click to pet, right-click for available choices.")
    local model = ns.NewFigure(page, 170)
    model.frame:SetPoint("TOPLEFT", 16, -65)
    local status = wrapped(page, "", "GameFontDisableSmall", 20, -235, 178)
    local lastStatus
    local function updateStatus()
        local skin = ns.Skin(ns.Get("skin"))
        local words = ns.IsNativeSkin(skin) and ("Native model: " .. (model.nativeReady and "ready" or model.nativeUntil and "loading" or "Nib fallback") .. ". Seasonal badge only; sprite cosmetics saved.")
            or ("Collection: " .. (skin and skin.collection or "Classic"))
        if words ~= lastStatus then status:SetText(words); lastStatus = words end
    end
    page:SetScript("OnUpdate", function() model:Draw(ns.db.still); updateStatus() end)
    page:Add(model.frame, function()
        model:SetLook(ns.Look())
        model:SetPose("idle", { 0.914, 0.788, 0.643 })
        model:Draw(ns.db.still)
    end)
    page.model = model
    picker(page, -77, "Mascot", ns.SKINS, "skin", "skin")
    picker(page, -124, "Color", ns.COLORS, "color", "color")
    picker(page, -155, "Wears", ns.HAT_LIST, "hat", "hat")
    picker(page, -186, "Personality", ns.PERSONALITIES, "personality")
    page:Add(status, updateStatus)
    button(page,210,-226,165,"Browse all mascots",function() ns.OpenCatalogue("all") end)
    button(page,384,-226,178,"All colors & hats",function() ns.OpenWardrobe() end)
    page:Text("Personality changes idle fidgets only, not XP or event reactions.", "GameFontDisableSmall", 210, -253)

    local sizeLabel = page:Text("", "GameFontNormal", 20,-285)
    local slider=CreateFrame("Slider", "ForeverMascotSizeSlider", page, "OptionsSliderTemplate")
    slider:SetPoint("TOPLEFT", 155, -285); slider:SetSize(400, 16)
    slider:SetMinMaxValues(ns.SIZE_MIN,ns.SIZE_MAX)
    slider:SetValueStep(1)
    if slider.SetObeyStepOnDrag then slider:SetObeyStepOnDrag(true) end
    local updating=false
    slider:SetScript("OnValueChanged",function(_, value)
        if not updating then ns.Set("size",value) end
    end)
    page:Add(slider,function(self)
        sizeLabel:SetText(("Size: %d"):format(ns.db.size))
        if self:GetValue() ~= ns.db.size then updating=true;self:SetValue(ns.db.size);updating=false end
    end)
    page.sizeSlider=slider
    if slider.Low then slider.Low:SetText(tostring(ns.SIZE_MIN)) end
    if slider.High then slider.High:SetText(tostring(ns.SIZE_MAX)) end
    for i,size in ipairs(ns.SIZES) do
        button(page, 155+(i-1)*134, -310, 128, size[1] .. " (" .. size[2] .. ")", function() ns.Set("size",size[2]) end,
            function(self) self:SetEnabled(ns.db.size ~= size[2]) end)
    end
    page:Text("Nickname", "GameFontNormal", 20, -348)
    local input=CreateFrame("EditBox",nil,page,"InputBoxTemplate")
    input:SetSize(245,26);input:SetPoint("TOPLEFT",120,-342);input:SetAutoFocus(false);input:SetMaxLetters(24)
    local function applyName() ns.Set("nickname",input:GetText() or "");input:ClearFocus() end
    local nick,revision,editedSkin
    page:Add(input,function(self)
        if nick~=ns.Get("nickname") or revision~=ns.profileRevision or editedSkin~=ns.Get("skin") then
            nick,revision,editedSkin=ns.Get("nickname"),ns.profileRevision,ns.Get("skin")
            self:SetText(nick or "")
        end
    end)
    input:SetScript("OnEnterPressed",applyName)
    input:SetScript("OnEscapePressed",function(self) self:SetText(ns.Get("nickname"));self:ClearFocus() end)
    button(page,375,-343,87,"Apply",applyName)
    button(page,471,-343,90,"Reset",function() ns.Set("nickname","");input:SetText("");input:ClearFocus() end)
    local profile = checkbox(page, 16, -374, "Use a separate mascot for this character", ns.CharacterAppearanceEnabled, ns.SetCharacterAppearance)
    local updateProfile = profile.Update
    profile.Update = function(self)
        updateProfile(self)
        self:SetEnabled(ns.CharacterAppearanceAvailable())
    end
    button(page, 306, -373, 230, "Copy account appearance", ns.CopyAccountAppearance,
        function(self) self:SetEnabled(ns.CharacterAppearanceEnabled()) end)
    page:Add(wrapped(page, "", "GameFontDisableSmall", 20, -402, 542), function(self)
        self:SetText(not ns.CharacterAppearanceAvailable() and "Character unavailable: account look in use."
            or ns.CharacterAppearanceEnabled() and "Character skin, color, hat, mascot nicknames and personality; shared XP and settings."
            or "Account appearance in use. Saved character looks are retained.")
    end)
    page:Add(wrapped(page, "", "GameFontNormal", 20, -427, 542), function(self)
        local level = ns.Level()
        if level >= ns.MAX_LEVEL then
            self:SetText(("%s is level %d. All level rewards are unlocked!"):format(ns.MascotLabel((ns.Look())), level))
        else
            self:SetText(("%s is level %d. %d of %d to level %d, which unlocks %s."):format(ns.MascotLabel((ns.Look())), level,
                ns.db.xp - ns.XPFor(level), ns.XPFor(level + 1) - ns.XPFor(level), level + 1, ns.UnlockTitle(level + 1)))
        end
    end)
    wrapped(page,"Quests 10 XP | New places 15 | Achievements 25 | Bosses 30 | Your level-ups 50. No care required.",
        "GameFontDisableSmall",20,-451,542)
    button(page,20,-474,132,"Placement & display",function() ns.OpenDisplay() end)
    button(page,158,-474,132,"Adopt / import",function() ns.OpenCustom() end)
    button(page,296,-474,132,"Reactions",function() ns.OpenReactions() end)
    button(page,434,-474,126,"Adventures",function() ns.OpenAdventures() end)
    return page
end

local function displayPage()
    local page=newPage("ForeverMascotDisplay","Placement & display","These controls apply account-wide; character looks do not change them.")
    picker(page,-77,"Sits on",ns.PlacementChoices,"perch")
    page:Add(wrapped(page,"","GameFontDisableSmall",20,-106,542),function(self) self:SetText(ns.PlacementStatus()) end)
    wrapped(page,"Action bar follows the primary bar. Drag above stacked bars, then replace the preset with your own fixed spot.", "GameFontDisableSmall",20,-123,542)
    checkbox(page,16,-145,"Show it",function() return not ns.db.hidden end,function(on) ns.SetHidden(not on) end)
    checkbox(page,16,-177,"Lock in place, and let clicks go through",function() return ns.db.locked end,ns.SetLocked)
    setting(page,16,-209,"bubbles","Speech bubbles")
    setting(page,16,-241,"still","Less motion")
    page:Text("In a fight it","GameFontHighlight",20,-285)
    button(page,147,-280,145,"",function()
        for i,choice in ipairs(COMBAT) do
            if choice[1]==ns.db.combat then return ns.Set("combat",COMBAT[i % #COMBAT+1][1]) end
        end
        ns.Set("combat","fade")
    end,function(self)
        for _,choice in ipairs(COMBAT) do if choice[1]==ns.db.combat then self:SetText(choice[2]) end end
    end)
    wrapped(page,"Fade or hide keeps the figure out of the way during combat. Less motion holds poses still.", "GameFontDisableSmall",20,-313,542)
    button(page,20,-344,140,"Reset position",ns.ResetPlace)
    button(page,172,-344,190,"Manage saved locations",function() ns.OpenLocations() end)
    button(page,374,-344,186,"Walking & movement",function() ns.OpenMovement() end)
    picker(page,-389,"UI layer",ns.MASCOT_LAYERS,"mascotLayer")
    wrapped(page,"Choose whether the mascot sits behind or above more interface panels. Medium preserves the original layer. Addons in the same layer may still cover it, and dialogs/tooltips keep their own order.", "GameFontDisableSmall",20,-420,542)
    return page
end

local function locationsPage()
    local page=newPage("ForeverMascotLocations","Saved locations","Drag your mascot to the desired spot. Save it under a name or replace a preset.")
    wrapped(page,"Fixed saved spots follow the screen proportionally, not moving action bars or unit frames.", "GameFontDisableSmall",20,-63,542)
    local rows={}
    local index,pageSize,target,previousTarget=1,5,nil,nil
    local nameBox
    local note=wrapped(page,"","GameFontDisableSmall",20,-449,542)
    local selected=page:Text("","GameFontNormal",20,-315)
    local count=page:Text("","GameFontDisableSmall",20,-280)
    local previous,nextButton,go,replace,rename,delete
    local function list()
        local result={}
        for _,p in ipairs(ns.PlacementChoices()) do if p.key~="free" then result[#result+1]=p end end
        return result
    end
    local function refresh()
        local entries=list()
        local n=math.max(1,math.ceil(#entries/pageSize))
        index=math.min(index,n)
        if target and not ns.GetPlacement(target) then target=nil end
        if not target and entries[1] then target=entries[1].key end
        local p=target and ns.GetPlacement(target)
        selected:SetText(p and ("Managing: "..p.title) or "No saved presets selected")
        if target~=previousTarget then
            previousTarget=target
            nameBox:SetText(p and p.title or "")
        end
        count:SetText(("%d presets | Page %d/%d"):format(#entries,index,n))
        previous:SetEnabled(index>1);nextButton:SetEnabled(index<n)
        for i,row in ipairs(rows) do
            local entry=entries[(index-1)*pageSize+i]
            row.key=entry and entry.key or nil
            row.title:SetText(entry and entry.title or "")
            row.detail:SetText(entry and (entry.fixed and "Fixed screen spot" or ns.PerchAvailable(entry.key) and "Built-in live anchor" or "Unavailable: UI hidden/replaced; use Replace") or "")
            row.select:SetShown(entry~=nil)
            row.select:SetText(entry and entry.key==target and "Selected" or "Manage")
            row.select:SetEnabled(entry~=nil and entry.key~=target)
        end
        go:SetEnabled(p~=nil and ns.PerchAvailable(target))
        replace:SetEnabled(p~=nil)
        rename:SetEnabled(p~=nil and p.fixed==true)
        delete:SetEnabled(p~=nil)
    end
    for i=1,pageSize do
        local y=-91-(i-1)*37
        local row={title=page:Text("","GameFontHighlight",20,y),detail=page:Text("","GameFontDisableSmall",20,y-17)}
        row.select=button(page,440,y+3,120,"Manage",function()
            if row.key then target=row.key;refresh();note:SetText("") end
        end)
        rows[i]=row
    end
    previous=button(page,386,-275,82,"Previous",function() index=index-1;refresh() end)
    nextButton=button(page,478,-275,82,"Next",function() index=index+1;refresh() end)
    page:Text("Name", "GameFontNormal",20,-347)
    nameBox=CreateFrame("EditBox",nil,page,"InputBoxTemplate")
    nameBox:SetSize(250,26);nameBox:SetPoint("TOPLEFT",90,-341);nameBox:SetAutoFocus(false);nameBox:SetMaxLetters(24)
    nameBox:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
    local function save(key)
        local ok,result=ns.SavePlacement(nameBox:GetText() or "",key)
        if ok then
            target=result;previousTarget=nil;refresh()
            note:SetText("Saved the current position under "..ns.GetPlacement(result).title..".")
        else note:SetText(result) end
    end
    button(page,354,-341,206,"Save new at current position",function() save(nil) end)
    go=button(page,20,-378,118,"Go to selected",function()
        if target and ns.PerchAvailable(target) then ns.Set("perch",target);note:SetText(ns.PlacementStatus()) end
    end)
    replace=button(page,144,-378,200,"Replace with current position",function() if target then save(target) end end)
    rename=button(page,350,-378,100,"Rename",function()
        if target then
            local ok,result=ns.RenamePlacement(target,nameBox:GetText() or "")
            note:SetText(ok and "Saved the new name." or result)
            refresh()
        end
    end)
    delete=button(page,456,-378,104,"Delete",function()
        if target then
            local ok,result=ns.DeletePlacement(target)
            if ok then target,previousTarget=nil,nil;refresh();note:SetText("Removed the selected preset.")
            else note:SetText(result) end
        end
    end)
    button(page,20,-410,208,"Restore built-in defaults",function()
        ns.RestoreBuiltins();previousTarget=nil;refresh();note:SetText("Restored original four anchors; separately named custom spots kept.")
    end)
    wrapped(page,"Restore unhides built-ins and removes their overrides; it keeps all separately named custom locations.",
        "GameFontDisableSmall",239,-409,321)
    page:Add(count,refresh)
    page.locationName=nameBox
    page.locationRows=rows
    return page
end

-- Every cosmetic is visible here, including requirements and why native models can't wear sprite art.
local function movementSlider(page,name,key,x,y,width,low,high,step,label,enabled,visible)
    local words=page:Text("","GameFontHighlightSmall",x,y)
    local slider=CreateFrame("Slider",name,page,"OptionsSliderTemplate")
    slider:SetPoint("TOPLEFT",x+155,y+2);slider:SetSize(width,16)
    slider:SetMinMaxValues(low,high);slider:SetValueStep(step)
    if slider.SetObeyStepOnDrag then slider:SetObeyStepOnDrag(true) end
    local updating,thumbReady=false,false
    slider:SetScript("OnValueChanged",function(_,v)
        if not updating and (not enabled or enabled()) then ns.Set(key,v) end
    end)
    page:Add(slider,function(self)
        words:SetText(label(ns.db[key]))
        local show=not visible or visible()
        if visible then
            words:SetShown(show)
            self:SetShown(show)
        end
        if enabled then
            if self.SetEnabled then self:SetEnabled(enabled()) else self:EnableMouse(enabled()) end
        end
        if not show then thumbReady=false;return end
        local value=ns.db[key]
        if not thumbReady or self:GetValue()~=value then
            updating=true
            -- The native template can report its default minimum before laying out
            -- the thumb. A real, guarded value change forces placement even at 0%.
            if not thumbReady and self:GetValue()==value then
                self:SetValue(value==low and high or low)
            end
            self:SetValue(value)
            updating=false
            thumbReady=true
        end
    end)
    if slider.Low then slider.Low:SetText(tostring(low)) end
    if slider.High then slider.High:SetText(tostring(high)) end
    return slider
end
local function movementPage()
    local page=newPage("ForeverMascotMovement","Walking & movement","Choose when and where your on-screen mascot strolls. No character movement.")
    setting(page,16,-60,"strolls","Enable automatic strolls")
    page.speedSlider=movementSlider(page,"ForeverMascotSpeedSlider","strollSpeed",245,-65,155,ns.STROLL_SPEED_MIN,ns.STROLL_SPEED_MAX,ns.STROLL_SPEED_STEP,function(v)
        return ("Speed: %d UI/s"):format(v)
    end)
    page.intervalSlider=movementSlider(page,"ForeverMascotIntervalSlider","strollInterval",20,-103,380,30,900,15,function(v)
        return ("Interval: %ds"):format(v)
    end)
    page:Add(wrapped(page,"","GameFontDisableSmall",20,-132,542),function(self)
        local low,high=ns.StrollDelayRange();self:SetText(("Random wait: %d-%d seconds. Default 180-360 seconds; a busy mascot waits."):format(low,high))
    end)
    picker(page,-163,"Walk area",ns.STROLL_AREAS,"strollArea")
    page:Add(wrapped(page,"","GameFontDisableSmall",20,-192,542),function(self)
        local mode=ns.db.strollArea
        self:SetText(mode=="bottom" and "Original route to the screen bottom and back. Use a free or fixed home."
            or mode=="near" and "Walk in a square around home, up to the selected distance horizontally and vertically, then return."
            or mode=="custom" and "Walk from home into the rectangle, explore inside it, then return. Home may be outside the rectangle."
            or "Record ordered screen waypoints, then travel from home through them and back.")
    end)
    local homeLabel=wrapped(page,"","GameFontHighlightSmall",20,-228,542)
    page:Add(homeLabel,function(self)
        self:SetText(ns.StrollHomeLabel and ns.StrollHomeLabel() or ns.PlacementStatus())
    end)
    local function near() return ns.db.strollArea=="near" end
    page.radiusSlider=movementSlider(page,"ForeverMascotRadiusSlider","strollRadius",20,-265,380,60,500,10,function(v)
        return ("Distance: %d UI units"):format(v)
    end,near,near)
    local fromPerch=setting(page,16,-301,"strollPerched","Allow strolls from home when home follows a live UI anchor")
    local update=fromPerch.Update
    fromPerch.Update=function(self) update(self);self:SetEnabled(near());self:SetShown(near()) end
    local function custom() return ns.db.strollArea=="custom" end
    local heading=page:Text("Rectangle edges: screen % from left / bottom","GameFontNormal",20,-256)
    page:Add(heading,function(self) self:SetShown(custom()) end)
    for i,entry in ipairs({{"Left","strollLeft"},{"Right","strollRight"},{"Bottom","strollBottom"},{"Top","strollTop"}}) do
        movementSlider(page,"ForeverMascotBounds"..entry[1],entry[2],20,-282-(i-1)*28,380,0,100,5,
            function(v) return entry[1]..": "..v.."%" end,custom,custom)
    end
    local function route() return ns.db.strollArea=="route" end
    local routeInfo=wrapped(page,"","GameFontHighlightSmall",20,-256,542)
    page:Add(routeInfo,function(self)
        self:SetShown(route());self:SetText(("%d/%d waypoints saved. Edit route to add, select/delete, undo or clear points."):format(#ns.db.strollRoute,ns.MAX_ROUTE_POINTS))
    end)
    local routeEdit=button(page,20,-300,165,"Edit route",function()
        local ok,reason=ns.BeginRouteEdit()
        if not ok then ns.Print(reason or "Route editor unavailable.") end
    end,function(self) self:SetShown(route()) end)
    local preview=checkbox(page,16,-396,"Show current stroll zone on screen",
        function() return ns.StrollPreviewEnabled and ns.StrollPreviewEnabled() or false end,
        function(on) if ns.SetStrollPreview then ns.SetStrollPreview(on) end;ns.UpdateOptions() end)
    local oldUpdate=preview.Update
    preview.Update=function(self)
        oldUpdate(self);self:SetEnabled(ns.SetStrollPreview~=nil)
        if ns.RefreshStrollPreview then ns.RefreshStrollPreview() end
    end
    local status=wrapped(page,"","GameFontDisableSmall",20,-428,542)
    page:Add(status,function(self) self:SetText(ns.StrollStatus()) end)
    local elapsedSince=0
    page:SetScript("OnUpdate",function(_,elapsed)
        elapsedSince=elapsedSince+elapsed
        if elapsedSince>=.5 then
            elapsedSince=0;homeLabel:Update();status:Update()
            if ns.RefreshStrollPreview then ns.RefreshStrollPreview() end
        end
    end)
    page:SetScript("OnHide",function()
        movementReturn=nil
        if ns.CancelRouteEdit then ns.CancelRouteEdit() end
        if ns.SetStrollPreview then ns.SetStrollPreview(false) end
    end)
    button(page,20,-470,160,"Try a stroll",function() ns.Preview("stroll") end)
    button(page,192,-470,180,"Placement & display",function() ns.OpenDisplay() end)
    return page
end

local function wardrobePage()
    local page=newPage("ForeverMascotWardrobe","All colors & hats","Choose any unlocked sprite cosmetic. Native models keep their own appearance.")
    local seasonal=wrapped(page,"","GameFontDisableSmall",20,-61,542)
    page:Add(seasonal,function(self)
        local h=ns.HolidayHat()
        self:SetText(h and ("Seasonal: "..ns.HATS[h].title.." automatically overrides headwear. Native models show a floating seasonal badge.")
            or "Seasonal hats appear automatically when Cozy reactions are enabled.")
    end)
    page.colorRows,page.hatRows={},{}
    local descriptions={own="Original look",moss="Green tint",frost="Cool blue tint",plum="Purple tint",none="No selected accessory",
        quest="Changes from ! to ? after quests",fishing="Headwear",goggles="Face accessory",chef="Headwear",
        wizard="Headwear",miner="Helmet lights up at night",backpack="Body accessory",pirate="Headwear",
        hood="Hood over the original face",travelpin="Explorer milestone",championpin="Boss milestone"}
    local function row(entry,kind,key,y,rows)
        local name=page:Text(entry.title,"GameFontHighlight",20,y)
        name:SetWidth(205);name:SetJustifyH("LEFT")
        local detail=page:Text("","GameFontDisableSmall",230,y)
        detail:SetWidth(240);detail:SetJustifyH("LEFT")
        local choose=button(page,470,y+4,88,"Choose",function()
            if not ns.IsNativeSkin(ns.Skin(ns.Get("skin"))) and ns.Unlocked(kind,entry.key) then ns.Set(key,entry.key) end
        end)
        page:Add(detail,function(self)
            local unlocked=ns.Unlocked(kind,entry.key)
            local selected=ns.Get(key)==entry.key
            local native=ns.IsNativeSkin(ns.Skin(ns.Get("skin")))
            local reason=not unlocked and ("Unlocks at "..ns.UnlockRequirement(kind,entry.key))
                or native and "Available for sprite mascots"
                or descriptions[entry.key] or "Available"
            self:SetText(reason)
            choose:SetText(selected and "Selected" or unlocked and "Choose" or "Locked")
            choose:SetEnabled(unlocked and not native and not selected)
        end)
        rows[entry.key]={select=choose,detail=detail}
    end
    page:Text("Colors", "GameFontNormal",20,-93)
    for i,entry in ipairs(ns.COLORS) do row(entry,"color","color",-112-(i-1)*21,page.colorRows) end
    page:Text("Hats and extras", "GameFontNormal",20,-202)
    for i,entry in ipairs(ns.HAT_LIST) do row(entry,"hat","hat",-224-(i-1)*21,page.hatRows) end
    return page
end

local function reactionPage()
    local page = newPage("ForeverMascotReactions", "What it reacts to", "Untick what you don't want.")
    setting(page, 16, -58, "big", "Level-ups, achievements and bosses")
    setting(page, 16, -86, "loot", "Loot:")
    button(page, 120, -91, 140, "", function()
        ns.Set("lootQuality", LOOT[lootChoice() % #LOOT + 1][1])
    end, function(self) self:SetText(LOOT[lootChoice()][2]) end)
    setting(page, 16, -114, "adventure", "Quests and new places")
    setting(page, 16, -142, "death", "Dying, running back as a ghost, and getting up again")
    setting(page, 16, -170, "afk", "Going AFK")
    setting(page, 16, -198, "emotes", "Your emotes, like /wave and /dance")
    setting(page, 16, -226, "nudges", "Reminders: new mail, full bags and ready checks")
    setting(page, 16, -254, "cozy", "Dozing at inns and in cities, yawning at night, and holiday hats")
    setting(page, 16, -282, "strolls", "Automatic strolls (frequency and area in Walking & movement)")
    setting(page, 16, -310, "friends", "Mascots of party members who have this addon (yours visits them too)")

    page:Text("Try them", "GameFontNormal", 20, -352)
    for i, try in ipairs({ "Level", "Loot", "Quest", "Dead", "Ghost", "Sleep", "Dance", "Wave", "Love", "Dizzy", "Yawn", "Stroll" }) do
        button(page, 20 + ((i - 1) % 6) * 86, -370 - math.floor((i - 1) / 6) * 28, 80, try, function() ns.Preview(try:lower()) end)
    end
    wrapped(page,"Native models may not support certain skeletal animations. Sleep/yawn still show a local Zz cue.", "GameFontDisableSmall",20,-432,542)
    button(page,20,-460,190,"Walking & movement",function() ns.OpenMovement("reactions") end)
    return page
end

local function adventurePage()
    local page = newPage("ForeverMascotAdventure", "Mascot adventures", "Names and the journal stay on this computer.")
    page:Add(page:Text("", "GameFontHighlight", 20, -62), function(self) self:SetText("Name: " .. ns.MascotLabel((ns.Look())) .. "  (/mascot name <name>, or /mascot name to reset)") end)
    page:Text("Personality and each mascot’s own nickname are set on the main appearance page.", "GameFontDisableSmall", 20, -100)
    setting(page, 16, -136, "activities", "Fishing, crafting, mounting, dungeon and recovery reactions")
    setting(page, 16, -164, "social", "Party waves and shared dances/victories (opt in, never in combat)")
    setting(page, 16, -192, "journalEnabled", "Save dated adventure journal locally (last 100 entries)")
    page:Add(page:Text("", "GameFontHighlight", 20, -232), function(self)
        self:SetText(("Explorer: %d/10 places | Champion: %d/5 bosses (or level 13)"):format(
            math.min(10, ns.db.totals.zone), math.min(5, ns.db.totals.boss)))
    end)
    page:Add(page:Text("", "GameFontHighlight", 20, -252), function(self)
        local n,total = 0,0
        for _, key in ipairs(ns.DISCOVERY_ORDER) do if not ns.Skin(key).duplicateOf then
            total=total+1;if ns.Unlocked("skin", key) then n=n+1 end
        end end
        self:SetText(("Discovery mascots: %d/%d unlocked account-wide."):format(n,total))
    end)
    page:Text("Milestone hats in Wears. /mascot journal; /mascot history rechecks past discoveries.",
        "GameFontDisableSmall", 20, -272)
    page:Text("Recent adventures", "GameFontNormal", 20, -300)
    for i = 1, 7 do
        page:Add(page:Text("", "GameFontHighlight", 20, -302 - i * 22), function(self)
            local e = ns.db.journal[#ns.db.journal - i + 1]
            self:SetText(e and (e.day .. " - " .. ns.JournalTitle(e)) or "")
        end)
    end
    return page
end
-- A real scroll frame and bounded text rows; no model frames are created for catalogue entries.
local function cataloguePage()
    local page=newPage("ForeverMascotCatalogue","Mascot catalogue","Scroll the collection, search names, filter exact discovery locations, and choose an available mascot.")
    local group,location="Azeroth companions","all"
    local ROW,HEIGHT=48,310
    page:Text("Search","GameFontNormal",20,-109)
    local search=CreateFrame("EditBox",nil,page,"InputBoxTemplate")
    search:SetSize(195,28);search:SetPoint("TOPLEFT",85,-103);search:SetAutoFocus(false);search:SetMaxLetters(40)
    local scroll=CreateFrame("ScrollFrame","ForeverMascotCatalogueScroll",page,"UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT",20,-147);scroll:SetSize(515,HEIGHT)
    local content=CreateFrame("Frame",nil,scroll)
    content:SetSize(511,HEIGHT);scroll:SetScrollChild(content);scroll:EnableMouseWheel(true)
    local rows,filtered={},{}
    local status=wrapped(page,"","GameFontHighlightSmall",20,-463,540)
    local groups={{"All","all"},{"Classic","Classic"},{"Original","Original creatures"},{"Azeroth","Azeroth companions"},{"Custom","Custom Mascots"}}
    local tabs={}
    local locationButton
    local function textButtonRow(index)
        local row={frame=CreateFrame("Frame",nil,content)}
        row.frame:SetPoint("TOPLEFT",0,-(index-1)*ROW);row.frame:SetSize(511,ROW)
        local function label(font,y)
            local w=row.frame:CreateFontString(nil,"ARTWORK",font)
            w:SetPoint("TOPLEFT",2,y);w:SetWidth(400);w:SetJustifyH("LEFT")
            return w
        end
        row.name=label("GameFontHighlight",-1)
        if row.name.SetWordWrap then row.name:SetWordWrap(false) end
        row.clue=label("GameFontDisableSmall",-17)
        row.location=label("GameFontDisableSmall",-32)
        row.select=CreateFrame("Button",nil,row.frame,"UIPanelButtonTemplate")
        row.select:SetSize(92,23);row.select:SetPoint("TOPRIGHT",-2,-4)
        row.select:SetScript("OnClick",function()
            if row.key and ns.Unlocked("skin",row.key) then ns.Set("skin",row.key) end
        end)
        return row
    end
    local function setScroll(v)
        scroll:SetVerticalScroll(math.max(0,math.min(math.max(0,#filtered*ROW-HEIGHT),v)))
    end
    scroll:SetScript("OnMouseWheel",function(_,delta) setScroll(scroll:GetVerticalScroll()-delta*ROW*2) end)
    local function refresh()
        local q=(search:GetText() or ""):lower()
        local current,currentKind=ns.CurrentCatalogueLocation()
        filtered={}
        local unlocked=0
        for _,skin in ipairs(ns.SKINS) do
            if (group=="all" or skin.collection==group) and not skin.duplicateOf
                and ns.CatalogueLocationMatches(skin.key,location,current,currentKind)
                and (q=="" or ns.MascotLabel(skin.key):lower():find(q,1,true)) then
                filtered[#filtered+1]=skin
                if ns.Unlocked("skin",skin.key) then unlocked=unlocked+1 end
            end
        end
        table.sort(filtered,function(a,b) return a.title<b.title end)
        for _,tab in ipairs(tabs) do tab.button:SetEnabled(tab.group~=group) end
        locationButton:SetText(location=="here" and (current and ("Here: "..ns.CatalogueLocationLabel(current)) or "Here: unavailable")
            or ns.CatalogueLocationLabel(location))
        if location=="here" and not current then status:SetText("Your exact current location is unavailable; no matching locations inferred.")
        else status:SetText(("%d results | %d available | Scroll to browse"):format(#filtered,unlocked)) end
        for i=1,#filtered do if not rows[i] then rows[i]=textButtonRow(i) end end
        for i,row in ipairs(rows) do
            local skin=filtered[i]
            row.key=skin and skin.key or nil
            row.name:SetText(skin and ns.MascotLabel(skin.key) or "")
            if skin then
                local available=ns.Unlocked("skin",skin.key)
                row.clue:SetText(available and (skin.partial and "Provisional local creature; catalogue alias check pending"
                    or ns.Get("skin")==skin.key and "Selected" or "Available") or ns.UnlockRequirement("skin",skin.key))
                row.location:SetText(ns.CatalogueSkinLocations(skin.key))
                row.select:SetText(available and "Choose" or "Locked")
                row.select:SetEnabled(available and ns.Get("skin")~=skin.key)
                row.select:Show();row.frame:Show()
            else row.clue:SetText("");row.location:SetText("");row.select:Hide();row.frame:Hide() end
        end
        content:SetHeight(math.max(HEIGHT,#filtered*ROW))
        setScroll(scroll:GetVerticalScroll())
    end
    function page.selectGroup(key) group=key or "Azeroth companions";scroll:SetVerticalScroll(0);refresh() end
    function page.setLocation(key) location=key or "all";scroll:SetVerticalScroll(0);refresh() end
    for i,choice in ipairs(groups) do
        local tab=button(page,20+(i-1)*108,-65,102,choice[1],function() page.selectGroup(choice[2]) end)
        tabs[#tabs+1]={button=tab,group=choice[2]}
    end
    locationButton=button(page,290,-105,270,"Any location",function(self)
        if not (MenuUtil and MenuUtil.CreateContextMenu) then page.setLocation(location=="all" and "here" or "all");return end
        MenuUtil.CreateContextMenu(self,function(_,root)
            root:CreateRadio("Any location",function() return location=="all" end,function() page.setLocation("all") end)
            root:CreateRadio("Your location",function() return location=="here" end,function() page.selectGroup("all");page.setLocation("here") end)
            local zones=root:CreateButton("Zones")
            local instances=root:CreateButton("Dungeons")
            for _,entry in ipairs(ns.CatalogueLocations()) do
                local menu=entry.key:find("^map:") and zones or instances
                menu:CreateRadio(entry.title,function() return location==entry.key end,function() page.selectGroup("all");page.setLocation(entry.key) end)
            end
        end)
    end)
    search:SetScript("OnTextChanged",function() scroll:SetVerticalScroll(0);refresh() end)
    search:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
    page:Add(status,refresh)
    local elapsedSince=0
    page:SetScript("OnUpdate",function(_,elapsed)
        if location~="here" then return end
        elapsedSince=elapsedSince+elapsed
        if elapsedSince>=1 then elapsedSince=0;refresh() end
    end)
    page.catalogueSearch=search;page.catalogueRows=rows;page.catalogueScroll=scroll
    return page
end
local function customPage()
    local page = newPage("ForeverMascotCustom", "Custom Mascots", "Personal choices only; party visitors see Nib instead.")
    page:Text("Import your artwork", "GameFontNormal", 20, -65)
    page:Text("Run the Windows Forever Mascot Importer, select a PNG, choose a pack, then restart WoW.", "GameFontHighlightSmall", 20, -88)
    page:Text("Your separate artwork packs survive addon updates. Choose them in the Mascot catalogue: Custom tab.", "GameFontHighlightSmall", 20, -108)
    page:Text("Adopt a model", "GameFontNormal", 20, -151)
    button(page,20,-172,160,"Adopt Target",ns.AdoptTarget)
    page:Text("Select a creature NPC in the world, or enter a known numeric ID below.", "GameFontHighlightSmall", 20, -202)
    local input=CreateFrame("EditBox",nil,page,"InputBoxTemplate")
    input:SetSize(170,28);input:SetPoint("TOPLEFT",25,-230);input:SetAutoFocus(false);input:SetMaxLetters(10)
    input:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
    button(page,205,-230,144,"Use creature ID",function() ns.ImportModel("creature",input:GetText() or "") end)
    button(page,356,-230,144,"Use display ID",function() ns.ImportModel("display",input:GetText() or "") end)
    page:Text("Model must load before your current mascot changes. Check the local status message.", "GameFontDisableSmall", 20, -270)
    page:Text("Model names/nicknames and imported IDs stay on this computer; no real pet is obtained.", "GameFontDisableSmall", 20, -294)
    page:Text("Maximum: 24 personal model choices and 24 separate image packs.", "GameFontDisableSmall", 20, -318)
    wrapped(page,"Known curated NPC/display matches require catalogue discoveries. An actual readable target may be provisional when journal data is incomplete; manual IDs still require full checks.", "GameFontDisableSmall",20,-345,542)
    page:Add(wrapped(page,"","GameFontHighlightSmall",20,-389,542),function(self)
        self:SetText(ns.customStatus or "Select a creature outside combat and keep it targeted during verification.")
    end)
    return page
end
function ns.CreateOptions()
    local look, reactions, adventures, custom, catalogue, wardrobe, display, locations, movement = lookPage(), reactionPage(), adventurePage(), customPage(), cataloguePage(), wardrobePage(), displayPage(), locationsPage(), movementPage()
    catalogueFrame=catalogue
    for _,page in ipairs({wardrobe,catalogue,display,reactions,adventures,custom}) do
        addBack(page,function() ns.OpenOptions() end)
    end
    addBack(locations,function() ns.OpenDisplay() end)
    addBack(movement,function()
        if movementReturn=="reactions" then movementReturn=nil;ns.OpenReactions()
        else ns.OpenDisplay() end
    end)
    if Settings and Settings.RegisterCanvasLayoutCategory then
        category = Settings.RegisterCanvasLayoutCategory(look, "Forever Mascot")
        wardrobeCategory=Settings.RegisterCanvasLayoutSubcategory(category,wardrobe,"All colors & hats")
        catalogueCategory=Settings.RegisterCanvasLayoutSubcategory(category,catalogue,"Mascot catalogue")
        displayCategory=Settings.RegisterCanvasLayoutSubcategory(category,display,"Placement & display")
        locationsCategory=Settings.RegisterCanvasLayoutSubcategory(category,locations,"Saved locations")
        movementCategory=Settings.RegisterCanvasLayoutSubcategory(category,movement,"Walking & movement")
        reactionCategory=Settings.RegisterCanvasLayoutSubcategory(category, reactions, "What it reacts to")
        adventureCategory=Settings.RegisterCanvasLayoutSubcategory(category, adventures, "Mascot adventures")
        customCategory=Settings.RegisterCanvasLayoutSubcategory(category, custom, "Custom Mascots")
        Settings.RegisterAddOnCategory(category)
    end
end

-- Preserve the native AddOns tree and controller navigation; never initiate
-- a native panel transition from our Lua when gamepad UI is on or unreadable.
-- A user can still open every registered category using Blizzard's own UI.
local function knownMouseMode()
    if not InputUtil or type(InputUtil.IsGamepadUIEnabled)~="function" then return false end
    local ok,value=pcall(InputUtil.IsGamepadUIEnabled)
    return ok and ns.Readable(value) and value==false
end
local function openCategory(cat,title)
    if not cat then ns.Print("Settings are unavailable on this client.");return end
    if knownMouseMode() and Settings and Settings.OpenToCategory then
        Settings.OpenToCategory(cat:GetID())
    else
        local path="Game menu > Options > AddOns > Forever Mascot"
        if title~="Forever Mascot" then path=path.." > "..title end
        ns.Print("Choose "..path.." in the native menu. Use the AddOns category list to navigate.")
    end
end
function ns.OpenCatalogue(group)
    if ns.RecheckCatalogue then ns.RecheckCatalogue() end
    if catalogueFrame then catalogueFrame.setLocation("all");catalogueFrame.selectGroup(group or "Azeroth companions") end
    openCategory(catalogueCategory,"Mascot catalogue")
end
function ns.OpenWardrobe() openCategory(wardrobeCategory,"All colors & hats") end
function ns.OpenDisplay() openCategory(displayCategory,"Placement & display") end
function ns.OpenMovement(from)
    movementReturn=from
    openCategory(movementCategory,"Walking & movement")
end
function ns.OpenReactions() openCategory(reactionCategory,"What it reacts to") end
function ns.OpenAdventures() openCategory(adventureCategory,"Mascot adventures") end
function ns.OpenLocations() openCategory(locationsCategory,"Saved locations") end
function ns.OpenCustom() openCategory(customCategory,"Custom Mascots") end
function ns.OpenOptions() openCategory(category,"Forever Mascot") end
