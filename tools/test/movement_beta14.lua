local M=Mock
local out=print
local function eq(a,b,msg) assert(a==b,(msg or "value")..": "..tostring(a).." ~= "..tostring(b)) end
local function approx(a,b,msg) assert(math.abs(a-b)<.05,(msg or "position")..": "..tostring(a).." ~= "..tostring(b)) end
local function test(name,fn) local ok,e=pcall(fn);if not ok then out("FAIL "..name..": "..tostring(e));return 1 end;out("ok   "..name);return 0 end
local function safePosition(frame)
    local x,y=frame.point[4],frame.point[5]
    assert(x>=64-.01 and x<=1301+.01 and y>=-.01 and y<=640+.01,"mascot off-screen")
    return x,y
end
local function clicked(label, parent)
    for _,w in ipairs(M.widgets) do
        if w.text==label and w.parent==parent then assert(w:IsVisible(),label.." hidden");w.scripts.OnClick(w);return end
    end
    error(label.." not found")
end
local f=0

f=f+test("custom area outside home enters continuously, explores, exits continuously and returns",function()
    local ns=M.Boot(ADDON_DIR,{size=128,x=1250,y=300,strollArea="custom",strollLeft=0,strollRight=35,strollBottom=20,strollTop=80,strollInterval=900})
    local frame=ForeverMascotFrame
    local a=assert(ns.GetStrollPreviewBounds())
    eq(a.valid,true);approx(a.right,477.75);approx(a.homeX,1250)
    assert(ns.StartStroll())
    local entry=413.75
    local state,minX,lastX,lastY=0,1250,1250,300
    for i=1,1100 do
        M.Wait(.1);local x,y=safePosition(frame)
        assert((x-lastX)^2+(y-lastY)^2<30,"unexpected jump rather than continuous transit")
        minX=math.min(x,minX)
        if x<=entry+.05 then
            assert(y>=153.6-.05 and y<=486.4+.05,"inside rectangle but vertically out of bounds")
            assert(state~=2,"reentered after exit")
            state=1
        elseif state==1 then state=2 end
        lastX,lastY=x,y
        if state==2 and x==1250 and y==300 and not ns.Walking() then
            assert(minX<entry-25,"never explored rectangle beyond entry")
            eq(ns.figure.pose,"idle")
            return
        end
    end
    error("did not enter, explore, exit and return home")
end)

f=f+test("waypoint route follows actual ordered points and returns, each frame stays on screen",function()
    local ns=M.Boot(ADDON_DIR,{size=128,x=700,y=300,strollArea="route",strollRoute={{x=.2,y=.2},{x=.6,y=.7},{x=.92,y=.1}},strollInterval=900})
    eq(ns.db.strollArea,"route");assert(ns.StartStroll())
    local frame=ForeverMascotFrame
    local targets={{273,153.6},{819,537.6},{1255.8,76.8},{700,300}}
    local next=1
    for i=1,5000 do
        M.Wait(.02);local x,y=safePosition(frame)
        local t=targets[next]
        if math.abs(x-t[1])<.01 and math.abs(y-t[2])<.01 then
            next=next+1
            if next==5 then eq(ns.figure.pose,"idle");eq(ns.Walking(),false);return end
        end
    end
    error("unreached ordered point "..next)
end)

f=f+test("route editor uses ordered clicks, undo, clear, save/cancel and persistent normalized points",function()
    local ns=M.Boot(ADDON_DIR,{size=128,strollArea="route",strollRoute={{x=.25,y=.25}},strollInterval=900})
    M.ns.OpenMovement()
    clicked("Edit route",ForeverMascotMovement)
    local editor=assert(ForeverMascotRouteEditor)
    eq(ns.RouteEditing(),true);eq(editor:IsShown(),true);eq(editor.mouse,true)
    assert(not ns.StartStroll(),"walking while recording must be blocked")
    clicked("Clear",editor)
    eq(#ns.db.strollRoute,1,"unsaved draft erased committed route")
    M.cursorX,M.cursorY=10,760
    editor.scripts.OnMouseUp(editor,"LeftButton")
    M.cursorX,M.cursorY=900,200
    editor.scripts.OnMouseUp(editor,"LeftButton")
    M.cursorX,M.cursorY=500,400
    editor.scripts.OnMouseUp(editor,"LeftButton")
    clicked("Undo",editor)
    clicked("Save",editor)
    eq(ns.RouteEditing(),false);eq(editor:IsShown(),false);eq(editor.mouse,false)
    eq(#ns.db.strollRoute,2)
    approx(ns.db.strollRoute[1].x*1365,64);approx(ns.db.strollRoute[1].y*768,640)
    approx(ns.db.strollRoute[2].x*1365,900);approx(ns.db.strollRoute[2].y*768,200)
    clicked("Edit route",ForeverMascotMovement)
    clicked("Clear",editor)
    clicked("Cancel",editor)
    eq(#ns.db.strollRoute,2)
    local saved=ns.db;ns=M.Boot(ADDON_DIR,saved)
    eq(#ns.db.strollRoute,2);approx(ns.db.strollRoute[2].x*1365,900)
end)

f=f+test("route draft refuses unsafe values and is bounded; saved malformed data is sanitized",function()
    local points={{x=0,y=1},{x="bad",y=.5},{x=.3,y=.4},{x=math.huge,y=0},{x=.5,y=0/0},{x=-2,y=5}}
    for i=7,50 do points[i]={x=.5,y=.5} end
    local ns=M.Boot(ADDON_DIR,{size=128,strollArea="route",strollRoute=points})
    assert(#ns.db.strollRoute<=24)
    approx(ns.db.strollRoute[1].x,0);approx(ns.db.strollRoute[1].y,1)
    eq(ns.db.strollRoute[2].x,.3)
    for _,p in ipairs(ns.db.strollRoute) do assert(type(p.x)=="number" and type(p.y)=="number" and p.x>=0 and p.x<=1 and p.y>=0 and p.y<=1) end
    assert(ns.BeginRouteEdit());ns.ClearRouteDraft()
    assert(not ns.AddRoutePoint(0/0,20))
    for i=1,24 do assert(ns.AddRoutePoint(i*20,i*10)) end
    assert(not ns.AddRoutePoint(900,200),"route exceeded explicit max")
    assert(ns.SaveRouteEdit());eq(#ns.db.strollRoute,24)
end)

f=f+test("route click-through preview shows actual clamped home and ordered waypoints",function()
    local ns=M.Boot(ADDON_DIR,{size=128,x=700,y=300,strollArea="route",strollRoute={{x=0,y=1},{x=1,y=0}}})
    local p=assert(ns.GetStrollRoutePreview())
    eq(#p,4);eq(p[1].x,700);eq(p[1].y,300);approx(p[2].x,64);approx(p[2].y,640);approx(p[3].x,1301);approx(p[3].y,0);eq(p[4].x,700)
    ns.SetStrollPreview(true)
    local panel=assert(ForeverMascotRoutePreview);eq(panel:IsShown(),true);eq(panel.mouse,false)
    M.Fire("PLAYER_REGEN_DISABLED");eq(panel:IsShown(),false)
    M.Fire("PLAYER_REGEN_ENABLED");eq(panel:IsShown(),true)
    ns.SetStrollPreview(false);eq(panel:IsShown(),false)
end)

f=f+test("route recording discards draft and releases input upon combat, hide, drag, mode change, or settings close",function()
    local ns=M.Boot(ADDON_DIR,{size=128,strollArea="route",strollRoute={{x=.3,y=.4}}})
    M.ns.OpenMovement()
    local function begin()
        assert(ns.BeginRouteEdit());assert(ns.AddRoutePoint(800,400))
        eq(ForeverMascotRouteEditor.mouse,true)
    end
    local function inactive()
        eq(ns.RouteEditing(),false);eq(ForeverMascotRouteEditor:IsShown(),false);eq(ForeverMascotRouteEditor.mouse,false);eq(#ns.db.strollRoute,1)
    end
    begin();M.Fire("PLAYER_REGEN_DISABLED");inactive()
    assert(not ns.BeginRouteEdit());M.Fire("PLAYER_REGEN_ENABLED")
    begin();ns.Set("hidden",true);inactive();ns.Set("hidden",false)
    begin();ForeverMascotFrame.scripts.OnDragStart(ForeverMascotFrame);inactive()
    M.dropX,M.dropY=700,364;ForeverMascotFrame.scripts.OnDragStop(ForeverMascotFrame)
    begin();ns.Set("strollArea","near");inactive();ns.Set("strollArea","route")
    begin();ForeverMascotMovement:Hide();inactive()
end)

f=f+test("active route cancels safely on combat or size changes; empty route cannot start",function()
    local ns=M.Boot(ADDON_DIR,{size=128,x=700,y=300,strollArea="route",strollRoute={{x=.1,y=.1}}})
    assert(ns.StartStroll());M.Wait(1);M.Fire("PLAYER_REGEN_DISABLED");M.Wait(.1)
    eq(ForeverMascotFrame.point[4],700);eq(ForeverMascotFrame.point[5],300);eq(ns.Walking(),false)
    M.Fire("PLAYER_REGEN_ENABLED")
    assert(ns.StartStroll());M.Wait(1);ns.Set("size",192)
    eq(ForeverMascotFrame.point[4],700);eq(ForeverMascotFrame.point[5],300);eq(ns.Walking(),false)
    ns.Set("strollRoute",{});assert(not ns.StartStroll())
end)
f=f+test("preview line endpoints match path and clear stale sparse segments",function()
    local ns=M.Boot(ADDON_DIR,{size=128,x=700,y=300,strollArea="route",strollRoute={{x=700/1365,y=300/768},{x=.2,y=.2}}})
    ns.SetStrollPreview(true)
    local panel=assert(ForeverMascotRoutePreview)
    local segment=assert(panel.lines[2])
    eq(segment.kind,"Line")
    approx(segment.startPoint[3],700);approx(segment.startPoint[4],300)
    approx(segment.endPoint[3],273);approx(segment.endPoint[4],153.6)
    ns.Set("strollRoute",{})
    for _,line in pairs(panel.lines) do assert(not line:IsShown(),"stale preview segment remained after route cleared") end
end)
f=f+test("editing honors effective UI scale and resizing cancels active route safely",function()
    local ns=M.Boot(ADDON_DIR,{size=128,x=700,y=300,strollArea="route"})
    assert(ns.BeginRouteEdit())
    M.uiScale=2;M.cursorX,M.cursorY=1800,400
    ForeverMascotRouteEditor.scripts.OnMouseUp(ForeverMascotRouteEditor,"LeftButton")
    assert(ns.SaveRouteEdit())
    approx(ns.db.strollRoute[1].x*1365,900);approx(ns.db.strollRoute[1].y*768,200)
    assert(ns.StartStroll());M.Wait(1);UIParent:SetSize(1000,600);M.Wait(.1)
    eq(ns.Walking(),false);approx(ForeverMascotFrame.point[4],700);approx(ForeverMascotFrame.point[5],300)
end)

out("Custom areas and routes beta14: 9 tests, "..f.." failed")
return f
