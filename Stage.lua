-- Your mascot on the screen: its place, dragging, petting, perching, strolls, fights and the speech bubble.
local _, ns = ...

local MEDIA = "Interface\\AddOns\\ForeverMascot\\media\\"
local frame, figure, bubble
local stroll, nextStroll, nextFidget
local shownNote
local lastPerchTarget, nextPerchCheck

-- Where it can sit: { key, title, the game's frame, our point, its point, x, y }
ns.PERCHES = {
    { key = "free", title = "Anywhere" },
    { key = "chat", title = "Chat window", frame = "ChatFrame1", point = "BOTTOMRIGHT", to = "TOPRIGHT", x = 0, y = 0 },
    { key = "minimap", title = "Next to the minimap", frame = "Minimap", point = "BOTTOMRIGHT", to = "BOTTOMLEFT", x = -4, y = 0 },
    { key = "bar", title = "Action bar", frame = "MainActionBar", point = "BOTTOM", to = "TOP", x = 0, y = 2 },
    { key = "player", title = "Your portrait", frame = "PlayerFrame", point = "BOTTOM", to = "TOP", x = 0, y = -8 },
}

local BUILTINS={}
for _,p in ipairs(ns.PERCHES) do BUILTINS[p.key]=p end
local CUSTOM_MAX=12
local function validCoordinate(v)
    return type(v)=="number" and v==v and v>=0 and v<=1
end
local function cleanSpot(entry)
    if type(entry)~="table" or not validCoordinate(entry.x) or not validCoordinate(entry.y) then return nil end
    local title=ns.CleanName(entry.title)
    if title=="" then return nil end
    return {title=title,x=entry.x,y=entry.y}
end
local function customKey(i) return "custom:"..i end
local function fixedChoice(key,spot)
    return {key=key,title=spot.title,fixed=true,x=spot.x,y=spot.y}
end
function ns.GetPlacement(key)
    local db=ns.db.placements
    if BUILTINS[key] then
        if key=="free" then return BUILTINS.free end
        if db.hidden[key] then return nil end
        local override=db.overrides[key]
        return override and fixedChoice(key,override) or BUILTINS[key]
    end
    local spot=db.custom[key]
    return spot and fixedChoice(key,spot) or nil
end
function ns.PlacementChoices()
    local list={}
    for _,entry in ipairs(ns.PERCHES) do
        local p=ns.GetPlacement(entry.key)
        if p then list[#list+1]=p end
    end
    for i=1,CUSTOM_MAX do
        local p=ns.GetPlacement(customKey(i))
        if p then list[#list+1]=p end
    end
    return list
end
function ns.InitPlacements(db)
    local old=type(db.placements)=="table" and db.placements or {}
    local result={custom={},overrides={},hidden={}}
    local hidden=type(old.hidden)=="table" and old.hidden or {}
    local overrides=type(old.overrides)=="table" and old.overrides or {}
    local custom=type(old.custom)=="table" and old.custom or {}
    for _,p in ipairs(ns.PERCHES) do if p.key~="free" then
        if hidden[p.key]==true then result.hidden[p.key]=true
        else result.overrides[p.key]=cleanSpot(overrides[p.key]) end
    end end
    for i=1,CUSTOM_MAX do
        local key=customKey(i)
        result.custom[key]=cleanSpot(custom[key])
    end
    db.placements=result
    if not ns.GetPlacement(db.perch) then db.perch="free" end
end

local function frameVisible(target)
    if not target or type(target.IsVisible)~="function" then return false end
    local ok,visible=pcall(target.IsVisible,target)
    if not ok or not ns.Readable(visible) or visible~=true then return false end
    -- Ellesmere's player-frame visibility can be driven by a wrapper's alpha.
    if type(target.GetEffectiveAlpha)=="function" then
        local readable,alpha=pcall(target.GetEffectiveAlpha,target)
        if not readable or not ns.Readable(alpha) or type(alpha)~="number" or alpha<=0 then return false end
    end
    return true
end
local function anchorFor(perch)
    if not perch or not perch.frame then return nil end
    if perch.key=="player" then
        -- Installed EllesmereUIUnitFrames spawns this exact named player frame when replacing Blizzard's.
        -- The portrait backdrop can be attached, detached, hidden or disabled: prefer it if actually visible.
        local eui=_G.EllesmereUIUnitFrames_Player
        if frameVisible(eui) then
            local portrait=eui.Portrait and eui.Portrait.backdrop
            if frameVisible(portrait) then return portrait end
            return eui
        end
    end
    if perch.key=="bar" then
        -- Verified EllesmereUIActionBars frame for Action Bar 1; never move or modify it.
        local eab=_G.EABBar_MainBar
        if frameVisible(eab) then return eab end
    end
    local target=_G[perch.frame]
    if frameVisible(target) then return target end
end
local function perchNow()
    local p=ns.GetPlacement(ns.db.perch)
    local target=anchorFor(p)
    if target then return p,target end
end
function ns.PerchAvailable(key)
    local p=ns.GetPlacement(key)
    return p and (p.key=="free" or p.fixed==true or anchorFor(p)~=nil) or false
end
function ns.AvailablePlacements()
    local result={}
    for _,p in ipairs(ns.PlacementChoices()) do
        if ns.PerchAvailable(p.key) then result[#result+1]=p end
    end
    return result
end
function ns.PlacementStatus(key)
    local p=ns.GetPlacement(key or ns.db.perch)
    if not p or p.key=="free" then return "Free position: drag to move." end
    if p.fixed then return "Saved screen position (not a moving UI anchor)." end
    if anchorFor(p) then return "Following its visible UI anchor." end
    return p.title.." UI anchor not visible (hidden, replaced, or not loaded). Using free position until it returns; drag and save a fixed spot in Saved locations."
end
local function capture()
    if not frame then return nil end
    local ok,x,y=pcall(frame.GetCenter,frame)
    local width,height=UIParent:GetWidth(),UIParent:GetHeight()
    if not ok or not ns.Readable(x) or not ns.Readable(y) or type(x)~="number" or type(y)~="number"
        or x~=x or y~=y or width<=0 or height<=0 then return nil end
    return math.max(0,math.min(1,x/width)),math.max(0,math.min(1,(y-ns.db.size/2)/height))
end
local function validTitle(title,except)
    title=ns.CleanName(title)
    if title=="" then return nil,"Enter a name." end
    local lowered=title:lower()
    -- Reserve all default names, including hidden presets, so restoring defaults never creates an ambiguous label.
    for _,p in ipairs(ns.PERCHES) do
        if p.key~=except and p.title:lower()==lowered then return nil,"That preset name is already used." end
    end
    for _,p in ipairs(ns.PlacementChoices()) do
        if p.key~=except and p.title:lower()==lowered then return nil,"That preset name is already used." end
    end
    return title
end
function ns.SavePlacement(title,key)
    local db=ns.db.placements
    if key and (key=="free" or not ns.GetPlacement(key)) then return false,"Choose a saved preset to replace." end
    local name,reason=validTitle(title,key)
    if not name then return false,reason end
    if not key then
        for i=1,CUSTOM_MAX do if not db.custom[customKey(i)] then key=customKey(i);break end end
        if not key then return false,"At most 12 custom positions; replace or delete one first." end
    end
    local x,y=capture()
    if not x then return false,"Show and position the mascot before saving." end
    local spot={title=name,x=x,y=y}
    if BUILTINS[key] then db.overrides[key]=spot;db.hidden[key]=nil else db.custom[key]=spot end
    ns.Set("perch",key)
    return true,key
end
function ns.RenamePlacement(key,title)
    local db=ns.db.placements
    local spot=db.overrides[key] or db.custom[key]
    if not spot then return false,"Replace a built-in with a fixed position before renaming." end
    local name,reason=validTitle(title,key)
    if not name then return false,reason end
    spot.title=name
    ns.Restage()
    return true,key
end
function ns.DeletePlacement(key)
    if key=="free" or not ns.GetPlacement(key) then return false,"Choose a saved preset to delete." end
    local db=ns.db.placements
    if ns.db.perch==key then
        local x,y=capture()
        if x then ns.db.x,ns.db.y=x*UIParent:GetWidth(),y*UIParent:GetHeight() end
        ns.db.perch="free"
    end
    if BUILTINS[key] then db.overrides[key]=nil;db.hidden[key]=true else db.custom[key]=nil end
    ns.Restage()
    return true
end
function ns.RestoreBuiltins()
    local db=ns.db.placements
    db.hidden={};db.overrides={}
    ns.Restage()
end

-- ---------------------------------------------------------------- the speech bubble

local MAX_TEXT = 210

local function fit(line)
    line:SetWidth(0)
    local width = math.min(MAX_TEXT, math.ceil(line:GetStringWidth()) + 1)
    line:SetWidth(width)
    return width
end

local function placeBubble()
    bubble:ClearAllPoints()
    local top, screen = frame:GetTop(), UIParent:GetHeight()
    if ns.Readable(top) and top + bubble:GetHeight() + 6 > screen then
        bubble:SetPoint("TOP", frame, "BOTTOM", 0, -2)
    else
        bubble:SetPoint("BOTTOM", frame, "TOP", 0, 2)
    end
end

local function setBubble(note)
    local quiet = ns.fighting and ns.db.combat ~= "show" and note and note.rank < 3
    if not (note and note.title and ns.db.bubbles) or quiet then
        bubble:Hide()
        return
    end
    bubble.title:SetText(note.title)
    bubble.line:SetText(note.line or "")
    local width = math.max(fit(bubble.title), note.line and fit(bubble.line) or 0)
    local height = bubble.title:GetStringHeight() + (note.line and bubble.line:GetStringHeight() + 2 or 0)
    bubble:SetSize(width + 28, height + 18)
    placeBubble()
    bubble:Show()
end

local function words(size, r, g, b)
    local line = bubble:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    line:SetFont((line:GetFont()), size, "") -- the game's own font, which has every language's letters
    line:SetTextColor(r, g, b)
    line:SetShadowColor(0, 0, 0, 0)
    line:SetJustifyH("CENTER")
    return line
end

-- ---------------------------------------------------------------- place

-- Its own spot: the middle of its feet, from the bottom left of the screen.
local function home()
    local size, width, height = ns.db.size, UIParent:GetWidth(), UIParent:GetHeight()
    local x, y = ns.db.x or width * 0.8, ns.db.y or height * 0.3
    local p=ns.GetPlacement(ns.db.perch)
    if p and p.fixed then x,y=p.x*width,p.y*height end
    return math.max(size / 2, math.min(x, width - size / 2)), math.max(0, math.min(y, height - size))
end

local function place()
    local size = ns.db.size
    frame:SetSize(size, size)
    figure:SetSize(size)
    -- Only the mascot itself takes the mouse, not the empty corners.
    frame:SetHitRectInsets(size * 0.18, size * 0.18, size * 0.12, size * 0.06)
    frame:ClearAllPoints()
    local perch, target = perchNow()
    lastPerchTarget=target
    if perch and not stroll then
        frame:SetPoint(perch.point, target, perch.to, perch.x, perch.y)
    else
        local x, y = home()
        if stroll then x, y = stroll.x, stroll.y end
        frame:SetPoint("BOTTOM", UIParent, "BOTTOMLEFT", x, y)
    end
end

local function stopDragging()
    if not frame.dragging then return end
    frame.dragging = false
    frame:StopMovingOrSizing()
    local x, y = frame:GetCenter()
    if ns.Readable(x) and ns.Readable(y) then
        ns.db.x, ns.db.y, ns.db.perch = x, y - ns.db.size / 2, "free"
    end
    ns.Restage()
end

-- ---------------------------------------------------------------- strolls: bounded screen-only UI motion
local routeDraft,routeEditor,routePreviewFrame,routeSelected
local function clamp(v,lo,hi) return math.max(lo,math.min(hi,v)) end
function ns.StrollDelayRange()
    return math.max(10,math.floor(ns.db.strollInterval*2/3)),math.ceil(ns.db.strollInterval*4/3)
end
local function planStroll()
    local low,high=ns.StrollDelayRange()
    nextStroll=GetTime()+math.random(low,high)
end
ns.ResetStroll=planStroll
local function endStroll()
    if not stroll then return end
    stroll=nil
    planStroll()
    place()
end
local function canStroll()
    local db=ns.db
    if not db.strolls then return false,"walking is disabled." end
    if routeDraft then return false,"finish or cancel route editing first." end
    if db.hidden or db.still or db.locked or ns.fighting or ns.afk or ns.dozing or ns.life or frame.dragging then
        return false,"the mascot is hidden, locked, resting, away, being dragged, in combat, or using less motion."
    end
    local _,target=perchNow()
    if target and not (db.strollArea=="near" and db.strollPerched) then
        return false,"a live perch is selected. Choose Around home and allow walking from the anchor, or save a fixed/free position."
    end
    if stroll and stroll.anchor~=target then return false,"the UI anchor changed." end
    if stroll and (stroll.custom or stroll.route) and (stroll.width~=UIParent:GetWidth() or stroll.height~=UIParent:GetHeight()) then
        return false,"the screen size changed."
    end
    return true,nil,target
end
local function strollArea(target,forPreview)
    local db=ns.db
    local size,width,height=db.size,UIParent:GetWidth(),UIParent:GetHeight()
    if width<size or height<size then return nil,"the screen is too small for this mascot size." end
    local x,y=home()
    if target then
        -- Read our own display frame's current position; never manipulate another UI element.
        local ok,actualX,actualY=pcall(frame.GetCenter,frame)
        if not ok or not ns.Readable(actualX) or not ns.Readable(actualY) or type(actualX)~="number" or type(actualY)~="number" then
            return nil,"the current UI anchor position is not readable."
        end
        x,y=actualX,actualY-size/2
    end
    local left,right,bottom,top=size/2,width-size/2,0,height-size
    if db.strollArea=="near" then
        local radius=db.strollRadius
        left,right,bottom,top=math.max(left,x-radius),math.min(right,x+radius),math.max(bottom,y-radius),math.min(top,y+radius)
    elseif db.strollArea=="custom" then
        left,right=width*db.strollLeft/100+size/2,width*db.strollRight/100-size/2
        bottom,top=height*db.strollBottom/100,height*db.strollTop/100-size
    end
    local blocked
    if right-left<2 or top<bottom then blocked="the selected area is too small for this mascot."
    elseif db.strollArea~="custom" and (x<left-.01 or x>right+.01 or y<bottom-.01 or y>top+.01) then
        blocked="the mascot's home is outside its allowed area."
    elseif db.strollArea=="route" and #db.strollRoute==0 then
        blocked="record at least one waypoint using Edit route."
    end
    if blocked and not forPreview then return nil,blocked end
    return {homeX=x,homeY=y,left=left,right=right,bottom=bottom,top=top,anchor=target,classic=db.strollArea=="bottom",custom=db.strollArea=="custom",route=db.strollArea=="route",width=width,height=height,size=size},blocked
end

-- Temporary click-through overlay: visualizes the same screen-coordinate bounds as the walk.
-- The rectangle represents the whole mascot (not just its feet/center).
local previewEnabled,previewFrame,previewNext=false,nil,0
function ns.StrollHomeLabel()
    local p=ns.GetPlacement(ns.db.perch)
    if not p or p.key=="free" then return "Home: fixed free position (drag the mascot)." end
    if p.fixed then return "Home: fixed saved position - "..p.title.."." end
    if anchorFor(p) then return "Home: follows UI anchor - "..p.title.."." end
    return "Home: free position (fallback; "..p.title.." unavailable)."
end
function ns.GetStrollPreviewBounds()
    if not frame or not ns.db then return nil,"Mascot is not ready." end
    local _,target=perchNow()
    local area,reason
    if stroll then area=stroll else area,reason=strollArea(target,true) end
    if not area then return nil,reason end
    local db,size=ns.db,ns.db.size
    local width,height=UIParent:GetWidth(),UIParent:GetHeight()
    local left,right,bottom,top=area.left,area.right,area.bottom,area.top
    if area.classic then
        -- The original bottom route chooses one direction, 200-500 units along the floor.
        local x=area.homeX
        if x>width/2 then left=math.max(left,x-500);right=x
        else left=x;right=math.min(right,x+500) end
        bottom=0;top=math.min(top,area.homeY+15) -- vertical hop arc never exceeds 15 units
    end
    if target and not (db.strollArea=="near" and db.strollPerched) then
        reason=reason or "This mode cannot leave a live UI anchor. Allow Around home or save a fixed spot."
    end
    return {
        left=math.max(0,left-size/2),right=math.min(width,right+size/2),
        bottom=math.max(0,bottom),top=math.min(height,top+size),
        homeX=area.homeX,homeY=area.homeY,valid=reason==nil,reason=reason
    }
end

local function paint(t,x,y,w,h,r,g,b,a)
    t:ClearAllPoints()
    t:SetPoint("BOTTOMLEFT",previewFrame,"BOTTOMLEFT",x,y)
    t:SetSize(math.max(1,w),math.max(1,h))
    t:SetVertexColor(r,g,b,a)
end
function ns.StrollPreviewEnabled() return previewEnabled end

-- Ordered screen-relative waypoints. Only the addon's own explicit editing
-- overlay receives mouse input; the preview is always click-through.
local function routeGeometry()
    local w,h,size=UIParent:GetWidth(),UIParent:GetHeight(),ns.db.size
    if w<size or h<size then return nil end
    return w,h,size
end
function ns.GetStrollRoutePreview(useDraft)
    if not frame or not ns.db then return nil end
    local w,h,size=routeGeometry()
    if not w then return nil end
    local x,y=home()
    local points={{x=x,y=y}}
    local source=useDraft and routeDraft or ns.db.strollRoute
    for _,p in ipairs(source or {}) do
        points[#points+1]={x=clamp(p.x*w,size/2,w-size/2),y=clamp(p.y*h,0,h-size)}
    end
    points[#points+1]={x=x,y=y}
    return points
end
local function drawRoute(panel,points,selected)
    panel.lines,panel.dots,panel.labels=panel.lines or {},panel.dots or {},panel.labels or {}
    for _,t in pairs(panel.lines) do t:Hide() end
    for _,t in ipairs(panel.dots) do t:Hide() end
    for _,t in ipairs(panel.labels) do t:Hide() end
    if not points then return end
    panel:ClearAllPoints();panel:SetPoint("BOTTOMLEFT",UIParent,"BOTTOMLEFT",0,0)
    panel:SetSize(UIParent:GetWidth(),UIParent:GetHeight())
    for i=1,#points-1 do
        local a,b=points[i],points[i+1]
        local dx,dy=b.x-a.x,b.y-a.y
        local length=math.sqrt(dx*dx+dy*dy)
        if length>.1 then
            -- Native Line regions represent true endpoint geometry, including diagonals.
            local t=panel.lines[i] or panel:CreateLine(nil,"ARTWORK",nil,0)
            panel.lines[i]=t;t:SetTexture("Interface\\Buttons\\WHITE8X8");t:SetThickness(2)
            t:SetStartPoint("BOTTOMLEFT",panel,a.x,a.y);t:SetEndPoint("BOTTOMLEFT",panel,b.x,b.y)
            t:SetVertexColor(.25,.88,.69,.85);t:Show()
        end
        local dot=panel.dots[i] or panel:CreateTexture(nil,"OVERLAY")
        panel.dots[i]=dot;dot:SetTexture("Interface\\Buttons\\WHITE8X8")
        local chosen=i>1 and selected==i-1
        dot:ClearAllPoints();dot:SetPoint("CENTER",panel,"BOTTOMLEFT",a.x,a.y);dot:SetSize(chosen and 15 or 9,chosen and 15 or 9)
        if chosen then dot:SetVertexColor(1,.48,.18,1)
        elseif i==1 then dot:SetVertexColor(1,.92,.50,1)
        else dot:SetVertexColor(.25,.88,.69,1) end
        dot:Show()
        local label=panel.labels[i] or panel:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
        panel.labels[i]=label;label:ClearAllPoints();label:SetPoint("BOTTOMLEFT",panel,"BOTTOMLEFT",a.x+6,a.y+5)
        label:SetText(i==1 and "Home" or tostring(i-1)..(chosen and " (selected)" or ""));label:Show()
    end
end
local function routeEditAllowed()
    local db=ns.db
    if not frame or not db or db.strollArea~="route" or db.hidden or db.still or db.locked or frame.dragging or ns.fighting or ns.life then
        return false,"select Custom route with a visible, unlocked mascot outside combat."
    end
    if InCombatLockdown and InCombatLockdown() then return false,"cannot edit in combat." end
    local _,target=perchNow()
    if target then return false,"choose a fixed/free home before editing a route." end
    if not routeGeometry() then return false,"the screen is too small for this mascot." end
    return true
end
local function refreshRouteEditor()
    if not routeDraft or not routeEditor then return end
    drawRoute(routeEditor,ns.GetStrollRoutePreview(true),routeSelected)
    local selected=routeSelected and ("  |  Selected #"..routeSelected) or ""
    routeEditor.caption:SetText(("Click empty space to add; click a numbered point to select (%d/%d).%s  |  Save changes or Cancel."):format(#routeDraft,ns.MAX_ROUTE_POINTS,selected))
    if routeEditor.deletePoint then routeEditor.deletePoint:SetEnabled(routeSelected~=nil) end
end
function ns.RouteEditing() return routeDraft~=nil end
function ns.RouteSelectedPoint() return routeSelected end
function ns.CancelRouteEdit()
    if not routeDraft then return false end
    routeDraft,routeSelected=nil,nil
    if routeEditor then routeEditor:EnableMouse(false);routeEditor:Hide() end
    if ns.RefreshStrollPreview then ns.RefreshStrollPreview() end
    return true
end
function ns.AddRoutePoint(x,y)
    if not routeDraft then return false,"route editor is not open." end
    if not routeEditAllowed() then ns.CancelRouteEdit();return false,"editing is no longer safe." end
    if not ns.Readable(x) or not ns.Readable(y) or not ns.FiniteRouteCoordinate(x) or not ns.FiniteRouteCoordinate(y) then return false,"cursor position unavailable." end
    if #routeDraft>=ns.MAX_ROUTE_POINTS then return false,"waypoint limit reached." end
    local w,h,size=routeGeometry()
    routeDraft[#routeDraft+1]={x=clamp(x,size/2,w-size/2)/w,y=clamp(y,0,h-size)/h}
    routeSelected=#routeDraft
    refreshRouteEditor();return true
end
function ns.SelectRoutePoint(x,y)
    if not routeDraft or not routeEditAllowed() or not ns.Readable(x) or not ns.Readable(y)
        or not ns.FiniteRouteCoordinate(x) or not ns.FiniteRouteCoordinate(y) then return false end
    local points=ns.GetStrollRoutePreview(true) or {}
    local hits={}
    -- The first/last points are home, not editable waypoints. Use visible, clamped
    -- positions, also allowing a hit on the small numbered label beside the marker.
    for i=2,#points-1 do
        local p=points[i]
        local dx,dy=x-p.x,y-p.y
        local dist=dx*dx+dy*dy
        if dist<=16^2 or (dx>=4 and dx<=34 and dy>=3 and dy<=18) then
            hits[#hits+1]={index=i-1,distance=dist}
        end
    end
    if #hits==0 then return false end
    table.sort(hits,function(a,b)
        return a.distance==b.distance and a.index<b.index or a.distance<b.distance
    end)
    local index=1
    -- Repeated clicks on overlapping points cycle through them in a stable order.
    for i,hit in ipairs(hits) do
        if routeSelected==hit.index then index=i%#hits+1;break end
    end
    routeSelected=hits[index].index
    refreshRouteEditor();return true
end
function ns.DeleteSelectedRoutePoint()
    if not routeDraft or not routeSelected or not routeEditAllowed() then return false end
    if not routeDraft[routeSelected] then routeSelected=nil;refreshRouteEditor();return false end
    table.remove(routeDraft,routeSelected)
    routeSelected=nil
    refreshRouteEditor();return true
end
function ns.UndoRoutePoint()
    if not routeDraft or #routeDraft==0 then return false end
    table.remove(routeDraft)
    if routeSelected and routeSelected>#routeDraft then routeSelected=nil end
    refreshRouteEditor();return true
end
function ns.ClearRouteDraft()
    if not routeDraft then return false end
    routeDraft,routeSelected={},nil;refreshRouteEditor();return true
end
function ns.SaveRouteEdit()
    if not routeDraft or not routeEditAllowed() then ns.CancelRouteEdit();return false end
    local saved=ns.CleanStrollRoute(routeDraft)
    ns.CancelRouteEdit();ns.Set("strollRoute",saved)
    return true
end
function ns.BeginRouteEdit()
    if routeDraft then return true end
    local ok,reason=routeEditAllowed()
    if not ok then return false,reason end
    if stroll then endStroll();ns.Refresh() end
    routeDraft,routeSelected=ns.CleanStrollRoute(ns.db.strollRoute),nil
    if not routeEditor then
        local editor=CreateFrame("Frame","ForeverMascotRouteEditor",UIParent)
        routeEditor=editor
        editor:SetFrameStrata("FULLSCREEN_DIALOG");editor:Hide()
        editor.caption=editor:CreateFontString(nil,"OVERLAY","GameFontHighlight")
        editor.caption:SetPoint("TOP",editor,"TOP",0,-16)
        local function control(label,offset,callback)
            local b=CreateFrame("Button",nil,editor,"UIPanelButtonTemplate")
            b:SetSize(105,25);b:SetPoint("TOP",editor,"TOP",offset,-42);b:SetText(label)
            b:SetScript("OnClick",function() callback() end)
            return b
        end
        control("Undo",-220,ns.UndoRoutePoint)
        editor.deletePoint=control("Delete point",-110,ns.DeleteSelectedRoutePoint)
        control("Clear",0,ns.ClearRouteDraft);control("Save",110,ns.SaveRouteEdit);control("Cancel",220,ns.CancelRouteEdit)
        editor:SetScript("OnMouseUp",function(_,button)
            if not routeDraft then return end
            if button=="RightButton" then ns.UndoRoutePoint();return end
            if button~="LeftButton" then return end
            local ok,x,y=pcall(GetCursorPosition)
            local scaleOK,scale=pcall(UIParent.GetEffectiveScale,UIParent)
            if ok and scaleOK and ns.Readable(x) and ns.Readable(y) and ns.Readable(scale) and ns.FiniteRouteCoordinate(x) and ns.FiniteRouteCoordinate(y) and ns.FiniteRouteCoordinate(scale) and scale>0 then
                x,y=x/scale,y/scale
                if not ns.SelectRoutePoint(x,y) then ns.AddRoutePoint(x,y) end
            end
        end)
        editor:SetScript("OnHide",function(self) routeDraft,routeSelected=nil,nil;self:EnableMouse(false) end)
        editor:SetScript("OnUpdate",function(self)
            if not routeEditAllowed() then ns.CancelRouteEdit()
            elseif self:GetWidth()~=UIParent:GetWidth() or self:GetHeight()~=UIParent:GetHeight() then refreshRouteEditor() end
        end)
    end
    refreshRouteEditor()
    routeEditor:EnableMouse(true);routeEditor:Show()
    if ns.RefreshStrollPreview then ns.RefreshStrollPreview() end
    return true
end

function ns.RefreshStrollPreview()
    if routeDraft or not previewEnabled or ns.fighting or not frame or ns.db.hidden then
        if previewFrame then previewFrame:Hide() end
        if routePreviewFrame then routePreviewFrame:Hide() end
        return
    end
    if ns.db.strollArea=="route" then
        if previewFrame then previewFrame:Hide() end
        local points=ns.GetStrollRoutePreview()
        if not points then if routePreviewFrame then routePreviewFrame:Hide() end;return end
        if not routePreviewFrame then
            routePreviewFrame=CreateFrame("Frame","ForeverMascotRoutePreview",UIParent)
            routePreviewFrame:SetFrameStrata("HIGH");routePreviewFrame:EnableMouse(false)
        end
        drawRoute(routePreviewFrame,points);routePreviewFrame:Show();return
    end
    if routePreviewFrame then routePreviewFrame:Hide() end
    local a=ns.GetStrollPreviewBounds()
    if not a or a.right<=a.left or a.top<=a.bottom then
        if previewFrame then previewFrame:Hide() end
        return
    end
    if not previewFrame then
        previewFrame=CreateFrame("Frame","ForeverMascotStrollPreview",UIParent)
        previewFrame:SetFrameStrata("HIGH")
        previewFrame:EnableMouse(false)
        previewFrame.parts={}
        for i=1,7 do
            local t=previewFrame:CreateTexture(nil,i==1 and "BACKGROUND" or "ARTWORK")
            t:SetTexture("Interface\\Buttons\\WHITE8X8")
            previewFrame.parts[i]=t
        end
        previewFrame.legend=previewFrame:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
        previewFrame.legend:SetTextColor(1,1,1)
    end
    previewFrame:ClearAllPoints()
    previewFrame:SetPoint("BOTTOMLEFT",UIParent,"BOTTOMLEFT",0,0)
    previewFrame:SetSize(UIParent:GetWidth(),UIParent:GetHeight())
    local p=previewFrame.parts
    local r,g,b=.25,.88,.69
    if not a.valid then r,g,b=1,.64,.2 end
    local x,y,w,h=a.left,a.bottom,a.right-a.left,a.top-a.bottom
    paint(p[1],x,y,w,h,r,g,b,.10)
    paint(p[2],x,y,w,3,r,g,b,.9)
    paint(p[3],x,a.top-3,w,3,r,g,b,.9)
    paint(p[4],x,y,3,h,r,g,b,.9)
    paint(p[5],a.right-3,y,3,h,r,g,b,.9)
    -- mark the feet-centered home point separately, even when home is outside the selected bounds.
    paint(p[6],a.homeX-9,a.homeY-1.5,18,3,1,.92,.50,1)
    paint(p[7],a.homeX-1.5,a.homeY-9,3,18,1,.92,.50,1)
    local label=previewFrame.legend
    label:ClearAllPoints()
    label:SetPoint("BOTTOMLEFT",previewFrame,"BOTTOMLEFT",x+5,math.max(0,a.top-18))
    label:SetText(a.valid and "Stroll zone  |  + Home" or "Stroll zone (not ready)  |  + Home")
    previewFrame:Show()
end
function ns.SetStrollPreview(enabled)
    previewEnabled=enabled==true
    ns.RefreshStrollPreview()
    return previewEnabled
end

function ns.StrollStatus()
    if stroll and stroll.custom then
        if stroll.step=="enter" then return "Walking to the custom rectangle." end
        if stroll.step=="return" then return "Walking home from the custom rectangle." end
        return "Exploring the custom rectangle; returns to the selected home."
    end
    if stroll and stroll.route then return "Following the custom waypoints; returns home." end
    if stroll then return "Currently walking; returns to the selected home or UI anchor." end
    local ok,reason,target=canStroll()
    if not ok then return reason end
    local area,blocked=strollArea(target)
    if area and area.route then return ("Ready to follow %d waypoint(s) and return home."):format(#ns.db.strollRoute) end
    if area and area.custom then return "Ready to explore the rectangle and return home (even from outside)." end
    return area and "Ready to walk within this area." or blocked
end
function ns.StartStroll()
    if stroll then return false,"already walking." end
    local ok,reason,target=canStroll()
    if not ok then return false,reason end
    local area,blocked=strollArea(target)
    if not area then return false,blocked end
    local x,y=area.homeX,area.homeY
    local goal,destY
    if area.classic then
        local far=math.random(200,500)
        goal=x>UIParent:GetWidth()/2 and math.max(area.left,x-far) or math.min(area.right,x+far)
        destY=0
    elseif area.route then
        local points=ns.GetStrollRoutePreview()
        if not points or #points<3 then return false,"record at least one waypoint." end
        local distinct=false
        for i=2,#points-1 do
            if (points[i].x-x)^2+(points[i].y-y)^2>=1 then distinct=true;break end
        end
        if not distinct then return false,"all waypoints are at home." end
        area.points,area.pointIndex=points,2
    elseif area.custom then
        area.entryX,area.entryY=clamp(x,area.left,area.right),clamp(y,area.bottom,area.top)
        area.outside=x~=area.entryX or y~=area.entryY
        local x,y=area.entryX,area.entryY
        -- Choose anywhere inside the configured rectangle rather than reusing Around home's
        -- fixed travel limits. Avoid very short outings by sampling a few points at least
        -- halfway toward the farthest available distance, then use that corner if needed.
        local farX=x-area.left>area.right-x and area.left or area.right
        local farY=y-area.bottom>area.top-y and area.bottom or area.top
        local minTripSq=((farX-x)^2+(farY-y)^2)/4
        goal,destY=farX,farY
        for _=1,4 do
            local candidateX=area.left+(area.right-area.left)*math.random()
            local candidateY=area.bottom+(area.top-area.bottom)*math.random()
            if (candidateX-x)^2+(candidateY-y)^2>=minTripSq then
                goal,destY=candidateX,candidateY
                break
            end
        end
        if (goal-x)^2+(destY-y)^2<1 then return false,"not enough room to walk." end
    else
        local leftRoom,rightRoom=x-area.left,area.right-x
        local far=math.random(100,360)
        goal=leftRoom>rightRoom and math.max(area.left,x-far) or math.min(area.right,x+far)
        local down,up=y-area.bottom,area.top-y
        local rise=math.random(40,150)
        destY=down>up and math.max(area.bottom,y-rise) or math.min(area.top,y+rise)
    end
    if not area.custom and not area.route and math.abs(goal-x)<1 then return false,"not enough horizontal room to walk." end
    local step=area.route and "out" or area.custom and (area.outside and "enter" or "out") or "down"
    area.x,area.y,area.goal,area.destY,area.step,area.t=x,y,goal,destY,step,0
    area.speed=ns.db.strollSpeed
    stroll=area
    ns.Refresh()
    if stroll then place() end
    return true
end
function ns.Walking() return stroll~=nil and (stroll.step=="out" or stroll.step=="back" or stroll.step=="enter" or stroll.step=="return") end
local function walkTo(s,gx,gy,elapsed,bounded)
    local dx,dy=gx-s.x,gy-s.y
    local distance=math.sqrt(dx*dx+dy*dy)
    local move=s.speed*elapsed
    if distance<=move or distance<.01 then s.x,s.y=gx,gy;return true end
    local left,right,bottom,top=s.size/2,s.width-s.size/2,0,s.height-s.size
    if bounded then left,right,bottom,top=s.left,s.right,s.bottom,s.top end
    s.x=clamp(s.x+dx*move/distance,left,right)
    s.y=clamp(s.y+dy*move/distance,bottom,top)
    return false
end
local function finishWalk() endStroll();ns.Refresh() end
local function walkOn(elapsed)
    local s=stroll
    s.t=s.t+elapsed
    if s.route then
        local p=s.points[s.pointIndex]
        if walkTo(s,p.x,p.y,elapsed,false) then
            s.pointIndex=s.pointIndex+1
            if s.pointIndex>#s.points then finishWalk();return end
        end
    elseif s.custom then
        -- Home-to-entry and entry-to-home travel stays within whole-screen bounds.
        -- Only the exploring legs use the rectangle bounds; its interior is convex.
        if s.step=="enter" then
            if walkTo(s,s.entryX,s.entryY,elapsed,false) then s.step,s.t="out",0;ns.Refresh() end
        elseif s.step=="out" then
            if walkTo(s,s.goal,s.destY,elapsed,true) then s.step,s.t="rest",0;ns.Refresh() end
        elseif s.step=="back" then
            if walkTo(s,s.entryX,s.entryY,elapsed,true) then
                if not s.outside then finishWalk();return end
                s.step,s.t="return",0;ns.Refresh()
            end
        elseif s.step=="return" then
            if walkTo(s,s.homeX,s.homeY,elapsed,false) then finishWalk();return end
        elseif s.t>2.5 then
            s.step,s.t="back",0;ns.Refresh()
        end
    elseif s.step=="down" or s.step=="up" then
        local time=(.25+math.abs(s.homeY-s.destY)/900)*ns.STROLL_SPEED_DEFAULT/s.speed
        local p=math.min(1,s.t/time)
        local arc=s.classic and 60*p*(1-p) or 0
        local nextY=s.step=="down" and (s.homeY*(1-p)+s.destY*p) or (s.destY*(1-p)+s.homeY*p)
        s.y=math.max(s.bottom,math.min(s.top,nextY+arc))
        if p==1 then
            if s.step=="up" then return endStroll() end
            s.step,s.t="out",0;ns.Refresh()
        end
    elseif s.step=="out" or s.step=="back" then
        local goal=s.step=="out" and s.goal or s.homeX
        local left=goal-s.x
        local move=math.min(math.abs(left),s.speed*elapsed)
        s.x=math.max(s.left,math.min(s.right,s.x+(left<0 and -move or move)))
        if math.abs(goal-s.x)<.01 then
            s.step,s.t=s.step=="out" and "rest" or "up",0;ns.Refresh()
        end
    elseif s.t>2.5 then s.step,s.t="back",0;ns.Refresh() end
    if stroll then place() end
end

-- ---------------------------------------------------------------- petting

local pokes = {}

local function pet()
    if ns.PlayMascotSound then ns.PlayMascotSound("pet") end
    local now = GetTime()
    while pokes[1] and now - pokes[1] > 4 do table.remove(pokes, 1) end
    pokes[#pokes + 1] = now
    if #pokes > 6 then
        pokes = {}
        ns.React({ kind = "pet", rank = 1, seconds = 3.5, pose = "dizzy", title = "Whoa, stars..." })
    else
        ns.React({ kind = "pet", rank = 1, seconds = 2.2, pose = "love" })
    end
end

-- ---------------------------------------------------------------- showing it

local function planFidget()
    local personality = ns.PERSONALITIES[1]
    for _, choice in ipairs(ns.PERSONALITIES) do if choice.key == ns.Get("personality") then personality = choice; break end end
    nextFidget = GetTime() + math.random(personality.low, personality.high)
end
ns.ResetFidget = planFidget

-- Shows what is going on now. Called after every change, and when a reaction runs out.
function ns.Refresh()
    if not frame then return end
    local db = ns.db
    if routeDraft and not routeEditAllowed() then ns.CancelRouteEdit() end
    if stroll and not canStroll() then endStroll() end
    local away = ns.fighting and db.combat == "hide"
    frame:SetShown(not db.hidden and not away)
    frame:SetAlpha(ns.fighting and db.combat == "fade" and 0.35 or 1)
    frame:EnableMouse(not db.locked and not (ns.fighting and db.combat ~= "show"))
    local pose, color, note = ns.Current()
    figure:SetPose(pose, color)
    shownNote = note
    setBubble(note)
    figure:Draw(db.still)
    if ns.RefreshStrollPreview then ns.RefreshStrollPreview() end
    if ns.UpdateOptions then ns.UpdateOptions() end
end

-- After a setting changed: put on the right look, stand in the right place.
function ns.Restage()
    if not frame then return end
    if routeDraft then ns.CancelRouteEdit() end
    stroll = nil
    frame:SetFrameStrata(ns.db.mascotLayer)
    figure:SetLook(ns.Look())
    place()
    ns.Refresh()
    if ns.PlaceFriends then ns.PlaceFriends() end
end

local function onUpdate(_, elapsed)
    local now = GetTime()
    if previewEnabled and now>=previewNext then
        previewNext=now+.2;ns.RefreshStrollPreview()
    end
    if ns.db.perch~="free" and not frame.dragging and now>=(nextPerchCheck or 0) then
        nextPerchCheck=now+1
        local _,target=perchNow()
        if target~=lastPerchTarget then
            if stroll then endStroll() else place() end
            if bubble:IsShown() then placeBubble() end
            if ns.PlaceFriends then ns.PlaceFriends() end
            if ns.UpdateOptions then ns.UpdateOptions() end
        end
    end
    if shownNote and now >= shownNote.ends then ns.Refresh() end
    if ns.TickDoze then ns.TickDoze(now) end
    if stroll then
        if not canStroll() then
            endStroll()
            ns.Refresh()
        elseif not shownNote then
            walkOn(elapsed)
        end
    elseif now >= nextStroll then
        planStroll()
        if not shownNote then ns.StartStroll() end
    end
    if now >= nextFidget then
        planFidget()
        if not (shownNote or stroll or ns.life or ns.afk or ns.dozing or ns.fighting or ns.db.still) then
            local hour = GetGameTime()
            local late = ns.db.cozy and ns.Readable(hour) and (hour >= 22 or hour < 5)
            ns.React({ kind = "fidget", rank = 0, seconds = late and 2.4 or 1.1, pose = late and "yawn" or "hop" })
        end
    end
    figure:Draw(ns.db.still)
    if ns.DrawFriends then ns.DrawFriends() end
end

function ns.CreateStage()
    frame = CreateFrame("Frame", "ForeverMascotFrame", UIParent)
    frame:SetFrameStrata(ns.db.mascotLayer)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    if frame.SetDontSavePosition then frame:SetDontSavePosition(true) end -- we save it ourselves
    ns.stage = frame
    figure = ns.NewFigure(frame, ns.db.size)
    figure.frame:SetPoint("BOTTOM")
    ns.figure = figure

    bubble = CreateFrame("Frame", nil, frame)
    bubble:SetFrameLevel(frame:GetFrameLevel() + 10)
    bubble:SetClampedToScreen(true)
    bubble:Hide()
    ns.bubble = bubble
    local back = bubble:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints()
    back:SetTexture(MEDIA .. "bubble.tga")
    if back.SetTextureSliceMargins then back:SetTextureSliceMargins(12, 12, 12, 12) end
    bubble.title = words(13, 0.184, 0.161, 0.145)
    bubble.title:SetPoint("TOP", 0, -9)
    bubble.line = words(12, 0.427, 0.384, 0.353)
    bubble.line:SetPoint("TOP", bubble.title, "BOTTOM", 0, -2)

    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnMouseDown", function(self) self.moved = false end)
    frame:SetScript("OnDragStart", function(self)
        self.dragging, self.moved = true, true
        if routeDraft then ns.CancelRouteEdit() end
        stroll = nil
        self:StartMoving()
    end)
    frame:SetScript("OnDragStop", stopDragging)
    frame:SetScript("OnHide", stopDragging)
    frame:SetScript("OnMouseUp", function(self, button)
        if button == "RightButton" then
            ns.OpenMenu(self)
        elseif button == "LeftButton" and not self.moved then
            pet()
        end
    end)
    planStroll()
    planFidget()
    ns.Restage()
    frame:SetScript("OnUpdate", onUpdate)
end
