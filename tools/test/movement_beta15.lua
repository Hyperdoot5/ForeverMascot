local M=Mock
local out=print
local function eq(a,b,msg) assert(a==b,(msg or "value")..": "..tostring(a).." ~= "..tostring(b)) end
local function approx(a,b,msg) assert(math.abs(a-b)<.15,(msg or "position")..": "..tostring(a).." ~= "..tostring(b)) end
local function test(name,fn) local ok,e=pcall(fn);if not ok then out("FAIL "..name..": "..tostring(e));return 1 end;out("ok   "..name);return 0 end
local function clicked(label,parent)
    for _,w in ipairs(M.widgets) do
        if w.parent==parent and w.text==label then w.scripts.OnClick(w);return w end
    end
    error(label.." missing")
end
local function selectRoutePoint(x,y)
    M.cursorX,M.cursorY=x*M.uiScale,y*M.uiScale
    ForeverMascotRouteEditor.scripts.OnMouseUp(ForeverMascotRouteEditor,"LeftButton")
end
local f=0

f=f+test("walk-speed default is 45, slider changes pace and bounded values persist",function()
    local ns=M.Boot(ADDON_DIR,{size=128,x=700,y=300,strollArea="route",strollRoute={{x=1100/1365,y=300/768}},strollInterval=900})
    eq(ns.db.strollSpeed,45)
    M.ns.OpenMovement()
    local slider=assert(ForeverMascotSpeedSlider)
    eq(slider.low,15);eq(slider.high,120);eq(slider.step,5);eq(slider:GetValue(),45)
    slider:SetValue(15);eq(ns.db.strollSpeed,15)
    assert(ns.StartStroll());M.Wait(1);approx(ForeverMascotFrame.point[4],715)
    slider:SetValue(120);eq(ns.db.strollSpeed,120);eq(ns.Walking(),false)
    assert(ns.StartStroll());M.Wait(1);approx(ForeverMascotFrame.point[4],820)
    ns.Set("strollSpeed",9999);eq(ns.db.strollSpeed,120)
    ns.Set("strollSpeed",0);eq(ns.db.strollSpeed,15)
    ns.Set("strollSpeed",42);eq(ns.db.strollSpeed,40)
    local db=ns.db;ns=M.Boot(ADDON_DIR,db);eq(ns.db.strollSpeed,40)
    ns.Set("strollSpeed",0/0);eq(ns.db.strollSpeed,45)
end)

f=f+test("custom area transit and classic/near vertical phases respond to speed",function()
    local function displacement(mode,speed)
        local db={size=128,x=1250,y=300,strollArea=mode,strollLeft=0,strollRight=35,strollBottom=20,strollTop=80,strollSpeed=speed,strollInterval=900}
        local ns=M.Boot(ADDON_DIR,db)
        assert(ns.StartStroll());M.Wait(.1)
        local frame=ForeverMascotFrame
        return math.abs(frame.point[4]-1250)+math.abs(frame.point[5]-300)
    end
    for _,mode in ipairs({"custom","bottom","near"}) do
        local low,high=displacement(mode,15),displacement(mode,120)
        assert(high>low*2,mode.." movement ignored speed: "..low.." vs "..high)
    end
end)

f=f+test("layer selector changes only own stage and descendants, default medium is preserved",function()
    local ns=M.Boot(ADDON_DIR,{})
    eq(ns.db.mascotLayer,"MEDIUM");eq(ForeverMascotFrame:GetFrameStrata(),"MEDIUM")
    ChatFrame1:SetFrameStrata("DIALOG")
    M.ns.OpenDisplay()
    local picker
    for _,w in ipairs(M.widgets) do if w.picker=="mascotLayer" then picker=w;break end end
    assert(picker,"missing layer selector")
    picker.scripts.OnClick(picker);M.menu["Low"]()
    eq(ns.db.mascotLayer,"LOW");eq(ForeverMascotFrame:GetFrameStrata(),"LOW");eq(ns.figure.frame:GetFrameStrata(),"LOW")
    eq(ChatFrame1:GetFrameStrata(),"DIALOG")
    ns.Set("mascotLayer","HIGH");eq(ForeverMascotFrame:GetFrameStrata(),"HIGH")
    eq(ChatFrame1:GetFrameStrata(),"DIALOG")
    eq(ns.Set("mascotLayer","TOOLTIP"),false);eq(ns.db.mascotLayer,"HIGH")
    local db=ns.db;ns=M.Boot(ADDON_DIR,db);eq(ForeverMascotFrame:GetFrameStrata(),"HIGH")
    ns=M.Boot(ADDON_DIR,{mascotLayer="TOOLTIP"});eq(ns.db.mascotLayer,"MEDIUM");eq(ForeverMascotFrame:GetFrameStrata(),"MEDIUM")
end)

f=f+test("click existing middle waypoint selects/highlights and Delete point preserves remaining order",function()
    local ns=M.Boot(ADDON_DIR,{size=128,strollArea="route",strollRoute={{x=.2,y=.2},{x=.4,y=.4},{x=.7,y=.6}}})
    assert(ns.BeginRouteEdit());local editor=ForeverMascotRouteEditor
    M.uiScale=2
    selectRoutePoint(.4*1365,.4*768)
    eq(ns.RouteSelectedPoint(),2)
    assert(editor.dots[3].size[1]>editor.dots[2].size[1],"selected marker not distinguished")
    clicked("Delete point",editor)
    eq(#ns.db.strollRoute,3,"delete modified saved route before Save")
    assert(ns.SaveRouteEdit())
    eq(#ns.db.strollRoute,2);approx(ns.db.strollRoute[1].x,.2);approx(ns.db.strollRoute[2].x,.7)
end)

f=f+test("coincident waypoint selections cycle deterministically; cancel discards draft deletion",function()
    local ns=M.Boot(ADDON_DIR,{size=128,strollArea="route",strollRoute={{x=.3,y=.3},{x=.3,y=.3},{x=.8,y=.5}}})
    assert(ns.BeginRouteEdit())
    selectRoutePoint(.3*1365,.3*768);eq(ns.RouteSelectedPoint(),1)
    selectRoutePoint(.3*1365,.3*768);eq(ns.RouteSelectedPoint(),2)
    selectRoutePoint(.3*1365,.3*768);eq(ns.RouteSelectedPoint(),1)
    assert(ns.DeleteSelectedRoutePoint())
    assert(not ns.DeleteSelectedRoutePoint(),"no selected waypoint should not delete another")
    ns.CancelRouteEdit();eq(#ns.db.strollRoute,3)
end)

f=f+test("add, undo-last and clear still operate separately from selected-point deletion",function()
    local ns=M.Boot(ADDON_DIR,{size=128,strollArea="route",strollRoute={{x=.2,y=.2},{x=.4,y=.4},{x=.7,y=.6}}})
    assert(ns.BeginRouteEdit())
    selectRoutePoint(.2*1365,.2*768);eq(ns.RouteSelectedPoint(),1)
    assert(ns.UndoRoutePoint());eq(ns.RouteSelectedPoint(),1)
    selectRoutePoint(1100,200);eq(ns.RouteSelectedPoint(),3)
    assert(ns.SaveRouteEdit());eq(#ns.db.strollRoute,3);approx(ns.db.strollRoute[3].x*1365,1100)
    assert(ns.BeginRouteEdit());ns.ClearRouteDraft();eq(ns.RouteSelectedPoint(),nil)
    assert(ns.SaveRouteEdit());eq(#ns.db.strollRoute,0)
end)
out("Movement polish beta15: 6 tests, "..f.." failed")
return f
