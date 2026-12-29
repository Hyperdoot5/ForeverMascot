local M=Mock;local out=print
local function eq(a,b,m) assert(a==b,(m or "value")..": "..tostring(a).." ~= "..tostring(b)) end
local function test(name,fn) local ok,e=pcall(fn);if not ok then out("FAIL "..name..": "..tostring(e));return 1 end;out("ok   "..name);return 0 end
local function click(parent,label)
    for _,w in ipairs(M.widgets) do
        if w.parent==parent and w:IsVisible() and (w.text==label or w.label==label) and w.scripts.OnClick then w.scripts.OnClick(w);return w end
    end
    error("Visible control missing: "..label)
end
local function picker(key)
    for _,w in ipairs(M.widgets) do if w.picker==key and w.pickerDropdown and w:IsVisible() then return w end end
    error("Visible picker missing: "..key)
end
local pages={"Forever Mascot","All colors & hats","Mascot catalogue","Placement & display","Saved locations","Walking & movement","What it reacts to","Mascot adventures","Custom Mascots"}
local function assertAllPages()
    eq(M.settingsRegistrations,9)
    for _,id in ipairs(pages) do assert(M.nativePanels[id],"Native settings category missing: "..id) end
end
local function hint(name)
    assert(M.printed[#M.printed]:find("Options > AddOns",1,true) and M.printed[#M.printed]:find(name,1,true),"Missing navigation hint: "..name)
end
local f=0

f=f+test("gamepad owner directly opens every real native category",function()
    local ns=M.Boot(ADDON_DIR,{strolls=false},{gamepadUI=true})
    assertAllPages()
    for _,id in ipairs(pages) do M.UserOpenNative(id);assert(M.nativePanels[id]:IsVisible());eq(M.opened,id) end
    eq(M.settingsOpens,0)
    M.UserOpenNative("Placement & display");assert(picker("mascotLayer"))
end)

f=f+test("gamepad native menu retains available choices and does not programmatically open Settings",function()
    local ns=M.Boot(ADDON_DIR,{xp=150,strolls=false},{gamepadUI=true})
    ForeverMascotFrame.scripts.OnMouseUp(ForeverMascotFrame,"RightButton")
    assert(M.nativeMenuCalls>0);assert(M.menu["Mascot/Classic/Morel"]);M.menu["Mascot/Classic/Morel"]();eq(ns.Get("skin"),"morel")
    ForeverMascotFrame.scripts.OnMouseUp(ForeverMascotFrame,"RightButton")
    M.menu.Settings();eq(M.settingsOpens,0);hint("Forever Mascot")
    SlashCmdList.FOREVERMASCOT("");eq(M.settingsOpens,0);hint("Forever Mascot")
    SlashCmdList.FOREVERMASCOT("settings");eq(M.settingsOpens,0);hint("Forever Mascot")
end)

f=f+test("gamepad native movement settings retain route and bounded speed controls",function()
    local ns=M.Boot(ADDON_DIR,{strolls=false,strollArea="route"},{gamepadUI=true})
    M.UserOpenNative("Walking & movement")
    local drop=picker("strollArea");drop.scripts.OnClick(drop);eq(M.nativeMenuCalls,1);assert(M.menu["Custom rectangle"]);M.menu["Custom rectangle"]()
    eq(ns.db.strollArea,"custom")
    assert(ForeverMascotBoundsLeft:IsVisible() and ForeverMascotBoundsBottom:IsVisible())
    assert(ForeverMascotSpeedSlider:IsVisible())
    click(ForeverMascotMovement,"Placement & display");eq(M.settingsOpens,0);hint("Placement & display")
    M.UserOpenNative("Placement & display");assert(ForeverMascotDisplay:IsVisible())
end)

f=f+test("mouse mode preserves programmatic native navigation and gamepad switch redirects without re-registering",function()
    local ns=M.Boot(ADDON_DIR,{strolls=false},{gamepadUI=false})
    assertAllPages()
    SlashCmdList.FOREVERMASCOT("");eq(M.settingsOpens,1);eq(M.opened,"Forever Mascot")
    ns.OpenMovement();eq(M.opened,"Walking & movement");eq(M.settingsOpens,2)
    M.player.gamepadUI=true
    ns.OpenDisplay();eq(M.settingsOpens,2);hint("Placement & display");assertAllPages()
    M.UserOpenNative("Placement & display");assert(ForeverMascotDisplay:IsVisible())
end)

f=f+test("missing and throwing gamepad mode API retains native categories, avoids programmatic transition",function()
    for _,state in ipairs({{missingGamepadMode=true},{badGamepadMode=true}}) do
        local ns=M.Boot(ADDON_DIR,{strolls=false},state)
        assertAllPages()
        ns.OpenCatalogue("all");eq(M.settingsOpens,0);hint("Mascot catalogue")
        M.UserOpenNative("Mascot catalogue");assert(ForeverMascotCatalogue:IsVisible())
    end
end)
out("Gamepad beta17 accessibility: 5 tests, "..f.." failed")
return f
