local M=Mock;local out=print
local function eq(a,b,msg) assert(a==b,(msg or "value")..": "..tostring(a).." ~= "..tostring(b)) end
local function test(n,fn) local ok,e=pcall(fn);if not ok then out("FAIL "..n..": "..tostring(e));return 1 end;out("ok   "..n);return 0 end
local function open() ForeverMascotFrame.scripts.OnMouseUp(ForeverMascotFrame,"RightButton") end
local function click(parent,label)
 for _,w in ipairs(M.widgets)do if w.parent==parent and w:IsVisible() and (w.text==label or w.label==label) and w.scripts.OnClick then w.scripts.OnClick(w);return w end end
 error("Missing detail control "..label)
end
local function picker(key)
 for _,w in ipairs(M.widgets)do if w.picker==key and w:IsVisible() then return w end end
 error("Missing visible picker "..key)
end
local f=0
f=f+test("gamepad and every unknown input state use owned short menu only",function()
 for _,state in ipairs({{gamepadUI=true},{missingGamepadMode=true},{badGamepadMode=true},{secretGamepadMode=true},{missingNativeMenu=true}}) do
  local ns=M.Boot(ADDON_DIR,{discoveryMigration=1,xp=150},state);open()
  assert(ForeverMascotOwnedMenu:IsVisible());eq(M.nativeMenuCalls,0)
  M.ClickOwnedPath("Mascot","Classic","Morel");eq(ns.Get("skin"),"morel");assert(not ForeverMascotOwnedMenu:IsVisible())
  M.UserOpenNative("Forever Mascot");assert(not ForeverMascotOptions:IsVisible())
  open(); M.ClickOwnedPath("Settings");eq(M.settingsOpens,0);assert(ForeverMascotOptions:IsVisible());eq(#M.inputCalls,0)
 end
end)
f=f+test("only known mouse opens legacy native menu; transition to gamepad uses owned path",function()
 local ns=M.Boot(ADDON_DIR,{discoveryMigration=1},{gamepadUI=false});open()
 assert(type(M.menu.Settings)=="function");M.menu.Settings();eq(M.settingsOpens,0);assert(ForeverMascotOptions:IsVisible())
 eq(M.nativeMenuCalls,1)
 M.player.gamepadUI=true;open();assert(ForeverMascotOwnedMenu:IsVisible());eq(M.nativeMenuCalls,1)
 M.Fire("PLAYER_REGEN_DISABLED");assert(not ForeverMascotOwnedMenu:IsVisible());assert(not ForeverMascotOwnedMenu.mouse)
 open();assert(not ForeverMascotOwnedMenu:IsVisible());eq(M.nativeMenuCalls,1);eq(M.settingsOpens,0);M.Fire("PLAYER_REGEN_ENABLED")
end)
f=f+test("compact short root displays all available actions at once with no paging",function()
 local ns=M.Boot(ADDON_DIR,{discoveryMigration=1,xp=150},{gamepadUI=true});open()
 local panel=ForeverMascotOwnedMenu;eq(panel:GetWidth(),220);eq(panel:GetHeight(),273)
 local function visibleLabels()
  local found={}
  for _,row in ipairs(M.widgets) do if row.parent==panel and row.menuLabel and row:IsVisible() then found[row.menuLabel]=true end end
  return found
 end
 local initial=visibleLabels()
 for _,name in ipairs({"Mascot mode","Mascot","Browse all mascots","Browse Azeroth companions","Color","Wears","Sits on","Personality","Size","Lock in place","Hide","Settings"}) do assert(initial[name],name.." missing from single root") end
 eq(M.OwnedControl("Next"),nil);eq(M.OwnedControl("Previous"),nil)
 panel.scripts.OnMouseWheel(panel,-1);for name in pairs(initial) do assert(visibleLabels()[name]) end
 M.ClickOwnedPath("Mascot");assert(M.OwnedControl("Back").enabled)
 M.OwnedControl("Back").scripts.OnClick(M.OwnedControl("Back"))
 M.ClickOwnedPath("Color");assert(not M.OwnedRow("Frost"));M.OwnedControl("Back").scripts.OnClick(M.OwnedControl("Back"))
 M.ClickOwnedPath("Size","Large");eq(ns.db.size,264);assert(not panel:IsVisible() and not panel.mouse)
 open();M.OwnedControl("Close").scripts.OnClick(M.OwnedControl("Close"));assert(not panel:IsVisible());eq(M.nativeMenuCalls,0)
end)
f=f+test("all detailed dropdown paths use real owned rows, location and hidden-owner cleanup",function()
 local ns=M.Boot(ADDON_DIR,{discoveryMigration=1,xp=150},{gamepadUI=true,mapID=1452});ns.OpenOptions()
 picker("skin").scripts.OnClick(picker("skin"));M.ClickOwnedPath("Classic","Morel");eq(ns.Get("skin"),"morel")
 picker("color").scripts.OnClick(picker("color"));M.ClickOwnedPath("Original");eq(ns.Get("color"),"own")
 picker("hat").scripts.OnClick(picker("hat"));M.ClickOwnedPath("Quest marker");eq(ns.Get("hat"),"quest")
 picker("personality").scripts.OnClick(picker("personality"));M.ClickOwnedPath("Calm");eq(ns.Get("personality"),"calm")
 ns.OpenDisplay();picker("mascotLayer").scripts.OnClick(picker("mascotLayer"));M.ClickOwnedPath("Low");eq(ns.db.mascotLayer,"LOW")
 ns.OpenCatalogue("all");click(ForeverMascotCatalogue,"Any location");M.ClickOwnedPath("Your location")
 local wanted;for _,e in ipairs(ns.CatalogueLocations())do if e.key:find("^map:")then wanted=e;break end end;assert(wanted)
 ns.OpenCatalogue("all");click(ForeverMascotCatalogue,"Any location");M.ClickOwnedPath("Zones",wanted.title)
 assert(not ForeverMascotOwnedMenu:IsVisible())
 ns.OpenOptions();local owner=picker("skin");owner.scripts.OnClick(owner);owner:Hide()
 ForeverMascotOwnedMenu.scripts.OnUpdate(ForeverMascotOwnedMenu,.1);assert(not ForeverMascotOwnedMenu:IsVisible());assert(not ForeverMascotOwnedMenu.mouse)
 owner:Show();owner.scripts.OnClick(owner);ns.CloseDetailedSettings();assert(not ForeverMascotOwnedMenu:IsVisible())
 eq(M.nativeMenuCalls,0);eq(M.settingsOpens,0);eq(#M.inputCalls,0)
end)
f=f+test("short menu preserves original branches and navigation in owned mode",function()
 local ns=M.Boot(ADDON_DIR,{discoveryMigration=1,xp=3900,strolls=false},{gamepadUI=true})
 open();M.ClickOwnedPath("Mascot mode","Free mode");eq(ns.MascotMode(),"free")
 open();M.ClickOwnedPath("Color","Moss");eq(ns.Get("color"),"moss")
 open();M.ClickOwnedPath("Wears","Quest marker");eq(ns.Get("hat"),"quest")
 open();M.ClickOwnedPath("Sits on","Chat window");eq(ns.db.perch,"chat")
 open();M.ClickOwnedPath("Personality","Calm");eq(ns.Get("personality"),"calm")
 open();M.ClickOwnedPath("Size","Custom size");assert(ForeverMascotOptions:IsVisible());ns.CloseDetailedSettings()
 open();M.ClickOwnedPath("Browse all mascots");assert(ForeverMascotCatalogue:IsVisible());ns.CloseDetailedSettings()
 open();M.ClickOwnedPath("Browse Azeroth companions");assert(ForeverMascotCatalogue:IsVisible());ns.CloseDetailedSettings()
 open();M.ClickOwnedPath("Mascot","Custom Mascots","Manage custom mascots");assert(ForeverMascotCustom:IsVisible());ns.CloseDetailedSettings()
 open();M.ClickOwnedPath("Hide");assert(not ForeverMascotFrame:IsVisible());assert(not ForeverMascotOwnedMenu:IsVisible())
 ns=M.Boot(ADDON_DIR,{discoveryMigration=1},{gamepadUI=true})
 open();M.ClickOwnedPath("Lock in place");assert(ns.db.locked);assert(not ForeverMascotFrame.mouse);eq(M.nativeMenuCalls,0)
end)
f=f+test("unknown input states protect detailed and catalogue popup paths too",function()
 for _,state in ipairs({{missingGamepadMode=true},{badGamepadMode=true},{secretGamepadMode=true},{missingNativeMenu=true}}) do
  local ns=M.Boot(ADDON_DIR,{discoveryMigration=1,xp=150},state)
  ns.OpenOptions();picker("skin").scripts.OnClick(picker("skin"));M.ClickOwnedPath("Classic","Morel");eq(ns.Get("skin"),"morel")
  ns.OpenCatalogue("all");click(ForeverMascotCatalogue,"Any location");M.ClickOwnedPath("Your location")
  eq(M.nativeMenuCalls,0);eq(M.settingsOpens,0);eq(#M.inputCalls,0)
 end
end)
f=f+test("long compact submenus scroll by row without losing actions and retain Back",function()
 local ns=M.Boot(ADDON_DIR,{discoveryMigration=1,xp=3900,strolls=false},{gamepadUI=true})
 open();M.ClickOwnedPath("Mascot mode","Free mode");open()
 M.ClickOwnedPath("Mascot","Azeroth companions")
 local panel=ForeverMascotOwnedMenu
 local longName
 for _,name in ipairs({"A"..string.char(226,128,147).."F","G"..string.char(226,128,147).."L","M"..string.char(226,128,147).."R","S"..string.char(226,128,147).."Z"}) do
  M.ClickOwnedPath(name)
  local nextButton=M.OwnedControl("Next")
  if nextButton and nextButton.enabled then longName=name;break end
  M.OwnedControl("Back").scripts.OnClick(M.OwnedControl("Back"))
 end
 assert(longName,"no tested long category")
 local function visible()
  local out={}
  for _,row in ipairs(M.widgets) do if row.parent==panel and row.menuLabel and row:IsVisible() then out[row.menuLabel]=true end end
  return out
 end
 local before=visible()
 panel.scripts.OnMouseWheel(panel,-1)
 local overlap=0;for k in pairs(visible()) do if before[k] then overlap=overlap+1 end end
 assert(overlap>=9,"scroll skipped instead of moving a single row")
 assert(M.OwnedControl("Previous").enabled)
 local seen=before
 for k in pairs(visible()) do seen[k]=true end
 for _=1,100 do
  local b=M.OwnedControl("Next");if not b or not b.enabled then break end
  b.scripts.OnClick(b)
  for k in pairs(visible()) do seen[k]=true end
 end
 local first,last=longName:sub(1,1):lower(),longName:sub(-1):lower()
 local expected=0
 for _,skin in ipairs(ns.SKINS) do
  local initial=skin.title:sub(1,1):lower()
  if skin.collection=="Azeroth companions" and not skin.duplicateOf and ns.CanSelectSkin(skin.key) and initial>=first and initial<=last then
   assert(seen[ns.MascotLabel(skin.key)],"unreachable compact entry "..skin.key);expected=expected+1
  end
 end
 local total=0;for _ in pairs(seen) do total=total+1 end;eq(total,expected);assert(total>12)
 M.OwnedControl("Back").scripts.OnClick(M.OwnedControl("Back"))
 assert(M.OwnedRow(longName));ns.CloseOwnedMenu();eq(M.nativeMenuCalls,0);eq(#M.inputCalls,0)
end)
f=f+test("compact native mascot root retains all usable actions without locked cosmetics",function()
 local ns=M.Boot(ADDON_DIR,{discoveryMigration=1,mascotMode="free",freeSkin="azurewhelpling"},{gamepadUI=true})
 assert(ns.IsNativeSkin(ns.Skin(ns.Get("skin"))));open()
 local panel=ForeverMascotOwnedMenu;local found={}
 for _,row in ipairs(panel.shortRows) do
  if row:IsVisible() then assert(row.mouse);found[row.menuLabel]=true end
 end
 for _,name in ipairs({"Mascot mode","Mascot","Browse all mascots","Browse Azeroth companions","Sits on","Personality","Size","Lock in place","Hide","Settings"}) do assert(found[name],name) end
 assert(not found.Color and not found.Wears);eq(M.OwnedControl("Next"),nil)
 eq(M.nativeMenuCalls,0);eq(#M.inputCalls,0);ns.CloseOwnedMenu()
end)
f=f+test("compact root does not resize the detailed settings picker",function()
 local ns=M.Boot(ADDON_DIR,{discoveryMigration=1,xp=150},{gamepadUI=true});open()
 eq(ForeverMascotOwnedMenu:GetWidth(),220);ns.CloseOwnedMenu();ns.OpenOptions()
 local owner=picker("skin");owner.scripts.OnClick(owner)
 eq(ForeverMascotOwnedMenu:GetWidth(),382);eq(ForeverMascotOwnedMenu:GetHeight(),390)
 assert(M.OwnedControl("Next") and M.OwnedControl("Previous"))
 ns.CloseOwnedMenu();ns.CloseDetailedSettings();open()
 eq(ForeverMascotOwnedMenu:GetWidth(),220);eq(ForeverMascotOwnedMenu:GetHeight(),273)
 eq(M.nativeMenuCalls,0);eq(#M.inputCalls,0)
end)
local function near(a,b) assert(math.abs(a-b)<.001,tostring(a).." not near "..tostring(b)) end
local function saved(ns)
 local pos=assert(ns.db.ownedMenuPosition)
 assert(type(pos.x)=="number" and pos.x>=0 and pos.x<=1 and type(pos.y)=="number" and pos.y>=0 and pos.y<=1)
 return pos
end
local function screenCenter(panel)
 local x,y=panel:GetCenter();local scale=panel:GetEffectiveScale()/UIParent:GetEffectiveScale()
 return x*scale,y*scale,scale
end
local function within(panel)
 local x,y,scale=screenCenter(panel)
 assert(x-panel:GetWidth()*scale/2>=7.99 and x+panel:GetWidth()*scale/2<=UIParent:GetWidth()-7.99)
 assert(y-panel:GetHeight()*scale/2>=7.99 and y+panel:GetHeight()*scale/2<=UIParent:GetHeight()-7.99)
 return x,y
end
f=f+test("first owned short menu anchors beside mascot then persists on close",function()
 local ns=M.Boot(ADDON_DIR,{discoveryMigration=1},{gamepadUI=true})
 local ox,oy=ForeverMascotFrame:GetCenter();open()
 local panel=ForeverMascotOwnedMenu;local x,y=within(panel)
 assert(math.abs(x-ox)>panel:GetWidth()/2);near(y,oy)
 assert(panel.dragHeader:IsVisible() and panel.dragHeader.mouse)
 M.OwnedControl("Close").scripts.OnClick(M.OwnedControl("Close"))
 near(saved(ns).x,x/UIParent:GetWidth());near(saved(ns).y,y/UIParent:GetHeight())
 assert(not panel.mouse and not panel.dragHeader.mouse);eq(M.nativeMenuCalls,0)
end)
f=f+test("owned header drag saves normalized position on stop and restores after reload",function()
 local ns=M.Boot(ADDON_DIR,{discoveryMigration=1},{gamepadUI=true});open()
 local panel=ForeverMascotOwnedMenu;local header=panel.dragHeader
 header.scripts.OnDragStart(header);assert(panel.moving)
 M.menuDropX,M.menuDropY=260,540
 header.scripts.OnDragStop(header);assert(not panel.moving)
 near(saved(ns).x,260/UIParent:GetWidth());near(saved(ns).y,540/UIParent:GetHeight())
 M.menuDropX,M.menuDropY=nil,nil
 ns.CloseOwnedMenu();local data=ns.db
 ns=M.Boot(ADDON_DIR,data,{gamepadUI=true});open();local x,y=within(ForeverMascotOwnedMenu)
 near(x,260);near(y,540)
 ns.CloseOwnedMenu();ns.OpenOptions();local owner=picker("skin");owner.scripts.OnClick(owner)
 x,y=within(ForeverMascotOwnedMenu);near(x,260);near(y,540);eq(M.nativeMenuCalls,0)
end)
f=f+test("malformed or offscreen saved positions fall back or clamp safely including smaller UI",function()
 for _,bad in ipairs({{x=math.huge,y=.3},{x=-.2,y=.1},{x="bad",y=.1}, {x=M.SECRET,y=.5}}) do
  local ns=M.Boot(ADDON_DIR,{ownedMenuPosition=bad},{gamepadUI=true});open();within(ForeverMascotOwnedMenu);ns.CloseOwnedMenu();saved(ns)
 end
 local ns=M.Boot(ADDON_DIR,{ownedMenuPosition={x=.98,y=.03}},{gamepadUI=true})
 UIParent:SetSize(640,480);open();within(ForeverMascotOwnedMenu);ns.CloseOwnedMenu();saved(ns)
 ns=M.Boot(ADDON_DIR,{ownedMenuPosition={x=.98,y=.03}},{gamepadUI=true})
 UIParent:SetSize(300,240);open();within(ForeverMascotOwnedMenu);ns.CloseOwnedMenu();saved(ns)
end)
f=f+test("drag clamped, lost owner and combat terminate owned movement without native calls",function()
 local ns=M.Boot(ADDON_DIR,{discoveryMigration=1},{gamepadUI=true});open()
 local panel=ForeverMascotOwnedMenu;local header=panel.dragHeader
 header.scripts.OnDragStart(header);M.menuDropX,M.menuDropY=-200,5000;header.scripts.OnDragStop(header)
 M.menuDropX,M.menuDropY=nil,nil;within(panel);saved(ns)
 header.scripts.OnDragStart(header);M.menuDropX,M.menuDropY=300,400
 ForeverMascotFrame:Hide();panel.scripts.OnUpdate(panel,.1)
 assert(not panel:IsVisible() and not panel.moving and not header.mouse)
 near(saved(ns).x,300/UIParent:GetWidth())
 M.menuDropX,M.menuDropY=nil,nil;ForeverMascotFrame:Show();open()
 header.scripts.OnDragStart(header);M.menuBadCenter=true;M.Fire("PLAYER_REGEN_DISABLED")
 assert(not panel:IsVisible() and not panel.moving and not panel.mouse and not header.mouse);saved(ns)
 eq(M.nativeMenuCalls,0);eq(M.settingsOpens,0);eq(#M.inputCalls,0)
end)
out("Owned menu gamepad isolation and position: 13 tests, "..f.." failed")
return f
