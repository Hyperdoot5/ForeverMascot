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
local function assertNativeOnly()
    eq(M.settingsRegistrations,1);eq(M.nativeRegistrationCount,1)
    assert(M.nativeCategory.vertical and M.nativeCategory.name=="Forever Mascot")
    eq(next(M.nativePanels),nil);eq(M.settingsOpens,0)
end
local function detailPages(ns)
   return {{ns.OpenOptions,ForeverMascotOptions},{ns.OpenWardrobe,ForeverMascotWardrobe},{ns.OpenCatalogue,ForeverMascotCatalogue},
       {ns.OpenDisplay,ForeverMascotDisplay},{ns.OpenLocations,ForeverMascotLocations},{ns.OpenMovement,ForeverMascotMovement},
       {ns.OpenReactions,ForeverMascotReactions},{ns.OpenAdventures,ForeverMascotAdventure},{ns.OpenCustom,ForeverMascotCustom},{ns.OpenSounds,ForeverMascotSounds}}
end
local f=0
f=f+test("single documented native category, detailed views independently reachable",function()
    local ns=M.Boot(ADDON_DIR,{strolls=false},{gamepadUI=true});assertNativeOnly()
    M.UserOpenNative("Forever Mascot");eq(ForeverMascotOptions:IsVisible(),false)
    local all=detailPages(ns)
    for _,entry in ipairs(all) do entry[1]();assert(entry[2]:IsVisible());for _,other in ipairs(all) do eq(other[2]:IsVisible(),entry==other) end end
    assertNativeOnly()
    ns.OpenDisplay();assert(picker("mascotLayer"))
end)
f=f+test("gamepad owned menu retains available choices and opens only our detail window",function()
    local ns=M.Boot(ADDON_DIR,{xp=150,strolls=false},{gamepadUI=true})
    ForeverMascotFrame.scripts.OnMouseUp(ForeverMascotFrame,"RightButton")
    eq(M.nativeMenuCalls,0);M.ClickOwnedPath("Mascot","Classic","Morel");eq(ns.Get("skin"),"morel")
    ForeverMascotFrame.scripts.OnMouseUp(ForeverMascotFrame,"RightButton")
    M.ClickOwnedPath("Settings");assert(ForeverMascotOptions:IsVisible());eq(M.nativeMenuCalls,0)
    SlashCmdList.FOREVERMASCOT("");assert(ForeverMascotOptions:IsVisible())
    SlashCmdList.FOREVERMASCOT("settings");assert(ForeverMascotOptions:IsVisible());assertNativeOnly()
end)
f=f+test("detailed movement settings retain route and bounded speed controls",function()
    local ns=M.Boot(ADDON_DIR,{strolls=false,strollArea="route"},{gamepadUI=true})
    ns.OpenMovement()
    local drop=picker("strollArea");drop.scripts.OnClick(drop);eq(M.nativeMenuCalls,0);M.ClickOwnedPath("Custom rectangle")
    eq(ns.db.strollArea,"custom")
    assert(ForeverMascotBoundsLeft:IsVisible() and ForeverMascotBoundsBottom:IsVisible())
    assert(ForeverMascotSpeedSlider:IsVisible())
    click(ForeverMascotMovement,"Placement & display");assert(ForeverMascotDisplay:IsVisible());assertNativeOnly()
end)
f=f+test("detailed Browse and Back buttons route locally regardless of input mode",function()
    local ns=M.Boot(ADDON_DIR,{strolls=false},{gamepadUI=false})
    assertNativeOnly();SlashCmdList.FOREVERMASCOT("");assert(ForeverMascotOptions:IsVisible())
    click(ForeverMascotOptions,"Browse all mascots");assert(ForeverMascotCatalogue:IsVisible())
    click(ForeverMascotCatalogue,"< Back");assert(ForeverMascotOptions:IsVisible())
    M.player.gamepadUI=true
    click(ForeverMascotOptions,"All colors & hats");assert(ForeverMascotWardrobe:IsVisible())
    click(ForeverMascotWardrobe,"< Back");assert(ForeverMascotOptions:IsVisible());assertNativeOnly()
end)
f=f+test("missing and throwing gamepad mode API cannot prevent owned navigation",function()
    for _,state in ipairs({{missingGamepadMode=true},{badGamepadMode=true}}) do
        local ns=M.Boot(ADDON_DIR,{strolls=false},state)
        assertNativeOnly();ns.OpenCatalogue("all");assert(ForeverMascotCatalogue:IsVisible());assertNativeOnly()
    end
end)
f=f+test("native stock proxies use validated live mascot state, no dropdowns",function()
    local ns=M.Boot(ADDON_DIR,{strolls=true,strollSpeed=45,xp=30},{gamepadUI=true})
    assertNativeOnly();M.UserOpenNative("Forever Mascot")
    local function set(key,v) M.UserChangeNative("FOREVERMASCOT_"..key,v) end
    local function get(key) return M.nativeControls["FOREVERMASCOT_"..key].get() end
    set("FREE",true);eq(ns.MascotMode(),"free");eq(get("FREE"),true);eq(ns.db.xp,30)
    set("STROLLS",false);eq(ns.db.strolls,false);eq(get("STROLLS"),false)
    set("SOUNDENABLED",true);eq(ns.db.soundEnabled,true);eq(get("SOUNDENABLED"),true)
    set("SOUNDENABLED","true");eq(ns.db.soundEnabled,true)
    set("SIZE",256);eq(ns.db.size,256);eq(get("SIZE"),256)
    set("SIZE",0);eq(ns.db.size,256);set("SIZE",M.SECRET);eq(ns.db.size,256)
    set("STROLLSPEED",85);eq(ns.db.strollSpeed,85);set("STROLLSPEED",math.huge);eq(ns.db.strollSpeed,85)
    for _,c in pairs(M.nativeControls) do assert(c.control=="slider" or c.control=="checkbox") end
    ns.OpenOptions();click(ForeverMascotOptions,"Progression mode");eq(get("FREE"),false);assertNativeOnly()
end)
f=f+test("native settings has no action callback and slash detail route survives missing APIs",function()
    local ns=M.Boot(ADDON_DIR,{strolls=false},{gamepadUI=true})
    M.UserOpenNative("Forever Mascot")
    eq(next(M.nativeButtons),nil);SlashCmdList.FOREVERMASCOT("settings")
    assert(ForeverMascotOptions:IsVisible());eq(M.nativeOpened,"Forever Mascot");assertNativeOnly()
    ns=M.Boot(ADDON_DIR,{strolls=false},{gamepadUI=true,missingNativeButton=true})
    assertNativeOnly();eq(next(M.nativeButtons),nil);SlashCmdList.FOREVERMASCOT("settings");assert(ForeverMascotOptions:IsVisible())
    ns=M.Boot(ADDON_DIR,{strolls=false},{gamepadUI=true,missingNativeSettings=true})
    eq(M.settingsRegistrations,0);SlashCmdList.FOREVERMASCOT("settings");assert(ForeverMascotOptions:IsVisible());eq(M.settingsOpens,0)
end)
f=f+test("owned top-level close clears catalogue preview and preserves all native state",function()
    local ns=M.Boot(ADDON_DIR,{strolls=false,discoveryMigration=1},{gamepadUI=true})
    M.UserOpenNative("Forever Mascot");ns.OpenCatalogue("all");assert(ns.BeginCataloguePreview("ashfang"))
    click(ForeverMascotDetailedSettings,"Close");assert(not ForeverMascotCatalogue:IsVisible());assert(not ns.CataloguePreviewActive())
    eq(M.nativeOpened,"Forever Mascot");eq(M.settingsOpens,0)
    ns.OpenOptions();assert(ForeverMascotOptions:IsVisible())
end)
f=f+test("stock and owned settings never capture keyboard/gamepad or call native panel controls",function()
    local ns=M.Boot(ADDON_DIR,{strolls=false,discoveryMigration=1},{gamepadUI=true})
    M.UserOpenNative("Forever Mascot");M.UserChangeNative("FOREVERMASCOT_SIZE",256)
    SlashCmdList.FOREVERMASCOT("settings");assert(ForeverMascotOptions:IsVisible())
    click(ForeverMascotOptions,"Browse all mascots");assert(ForeverMascotCatalogue:IsVisible())
    click(ForeverMascotCatalogue,"< Back");click(ForeverMascotDetailedSettings,"Close")
    assert(not ForeverMascotDetailedSettings:IsShown())
    eq(#M.inputCalls,0);eq(M.settingsOpens,0);eq(M.nativeOpened,"Forever Mascot")
    -- Existing non-input emote observer is not a native navigation hook.
    eq(#M.hookCalls,1);eq(M.hookCalls[1],"PerformEmote")
end)
out("Gamepad navigation and native stock settings: 9 tests, "..f.." failed")
return f
