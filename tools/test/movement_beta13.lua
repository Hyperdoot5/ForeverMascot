local M=Mock
local out=print
local function eq(a,b,msg) assert(a==b,(msg or "value")..": "..tostring(a).." ~= "..tostring(b)) end
local function approx(a,b,msg) assert(math.abs(a-b)<.01,(msg or "position")..": "..tostring(a).." ~= "..tostring(b)) end
local function test(name,fn) local ok,e=pcall(fn); if not ok then out("FAIL "..name..": "..tostring(e));return 1 end;out("ok   "..name);return 0 end
local f=0
f=f+test("wide custom area uses far screen space beyond around-home cap and walks diagonally",function()
    local ns=M.Boot(ADDON_DIR,{size=128,x=100,y=100,strollArea="custom",strollLeft=0,strollRight=100,strollBottom=0,strollTop=100,strollInterval=900})
    local frame=ForeverMascotFrame
    local maxX,lastX,lastY,diagonal=100,100,100,false
    assert(ns.StartStroll())
    for i=1,700 do
        M.Wait(.1)
        local x,y=frame.point[4],frame.point[5]
        assert(x>=64-.01 and x<=1301+.01 and y>=-.01 and y<=640+.01,"whole mascot left rectangle")
        maxX=math.max(maxX,x)
        if ns.Walking() and math.abs(x-lastX)>.01 and math.abs(y-lastY)>.01 then diagonal=true end
        lastX,lastY=x,y
    end
    assert(maxX>460,"wide custom area never traveled beyond the old 360-unit cap: "..maxX)
    assert(diagonal,"custom walking still uses the around-home vertical-then-horizontal route")
    approx(frame.point[4],100);approx(frame.point[5],100)
    eq(ns.Walking(),false)
end)

f=f+test("custom walk reacts to new bounds and never leaves a restricted region",function()
    local ns=M.Boot(ADDON_DIR,{size=128,x=700,y=300,strollArea="custom",strollLeft=35,strollRight=65,strollBottom=30,strollTop=70,strollInterval=900})
    local frame=ForeverMascotFrame
    assert(ns.StartStroll())
    local moved=false
    for i=1,300 do
        M.Wait(.1);local x,y=frame.point[4],frame.point[5]
        assert(x-64>=477.75-.01 and x+64<=887.25+.01 and y>=230.4-.01 and y+128<=537.6+.01,"restricted rectangle violated")
        moved=moved or math.abs(x-700)+math.abs(y-300)>.1
    end
    assert(moved);approx(frame.point[4],700);approx(frame.point[5],300)
    assert(ns.StartStroll());M.Wait(1);ns.Set("strollRight",60);approx(frame.point[4],700);approx(frame.point[5],300)
    eq(ns.Walking(),false)
    local preview=assert(ns.GetStrollPreviewBounds());approx(preview.right,819)
    assert(ns.StartStroll());M.Wait(1);M.Fire("PLAYER_REGEN_DISABLED");M.Wait(.1)
    approx(frame.point[4],700);approx(frame.point[5],300);eq(ns.Walking(),false)
end)

f=f+test("around-home retains its radius and returns home",function()
    local ns=M.Boot(ADDON_DIR,{size=128,x=700,y=300,strollArea="near",strollRadius=80,strollInterval=900})
    local frame=ForeverMascotFrame
    assert(ns.StartStroll())
    local lastX,lastY=700,300
    for i=1,200 do
        M.Wait(.1)
        local x,y=frame.point[4],frame.point[5]
        assert(x>=620-.01 and x<=780+.01 and y>=220-.01 and y<=380+.01,"radius violated")
        -- Sample at true frame intervals to avoid phase transitions in one sample.
        lastX,lastY=x,y
    end
    approx(frame.point[4],700);approx(frame.point[5],300)
end)

f=f+test("four saved default rectangle thumbs are positioned on first visible show without editing settings",function()
    local ns=M.Boot(ADDON_DIR,{strollArea="custom",strolls=false})
    M.ns.OpenMovement()
    local left,right,bottom,top=ForeverMascotBoundsLeft,ForeverMascotBoundsRight,ForeverMascotBoundsBottom,ForeverMascotBoundsTop
    for _,entry in ipairs({{left,"strollLeft",0},{right,"strollRight",100},{bottom,"strollBottom",0},{top,"strollTop",100}}) do
        local s,key,value=entry[1],entry[2],entry[3]
        assert(s:IsVisible(),key.." slider is not visible")
        eq(s:GetValue(),value,key.." native value");eq(ns.db[key],value,key.." saved value")
        eq(s.thumbPosition,value,key.." handle was never initialized")
    end
end)

f=f+test("rectangle thumbs initialize when mode becomes visible and retain clamped value when dragged",function()
    local ns=M.Boot(ADDON_DIR,{strollArea="bottom",strolls=false,strollLeft=0,strollRight=80,strollBottom=20,strollTop=90})
    M.ns.OpenMovement()
    assert(not ForeverMascotBoundsLeft:IsVisible())
    ns.Set("strollArea","custom")
    local left,right,bottom,top=ForeverMascotBoundsLeft,ForeverMascotBoundsRight,ForeverMascotBoundsBottom,ForeverMascotBoundsTop
    eq(left.thumbPosition,0);eq(right.thumbPosition,80);eq(bottom.thumbPosition,20);eq(top.thumbPosition,90)
    left:SetValue(100);eq(ns.db.strollLeft,75);eq(left:GetValue(),75);eq(left.thumbPosition,75)
    bottom:SetValue(100);eq(ns.db.strollBottom,85);eq(bottom.thumbPosition,85)
    ns.Set("strollArea","near")
    assert(not left:IsVisible() and not bottom:IsVisible())
    ns.Set("strollArea","custom")
    eq(left.thumbPosition,75);eq(bottom.thumbPosition,85)
    eq(ns.db.strollRight,80);eq(ns.db.strollTop,90)
end)
f=f+test("custom walk changes back to idle pose upon arriving home",function()
    local ns=M.Boot(ADDON_DIR,{size=128,x=700,y=300,strollArea="custom",strollLeft=35,strollRight=65,strollBottom=30,strollTop=70,strollInterval=900})
    local frame=ForeverMascotFrame
    assert(ns.StartStroll())
    eq(ns.figure.pose,"walk")
    local moved=false
    for i=1,1500 do
        M.Wait(.02)
        local x,y=frame.point[4],frame.point[5]
        moved=moved or math.abs(x-700)+math.abs(y-300)>1
        if moved and x==700 and y==300 and not ns.Walking() then
            eq(ns.figure.pose,"idle","mascot kept walking in place after returning")
            return
        end
    end
    error("mascot did not return home")
end)

out("Custom stroll + sliders: 6 tests, "..f.." failed")
return f
