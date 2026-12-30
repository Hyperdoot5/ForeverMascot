local M=Mock;local out=print
local function eq(a,b,m) assert(a==b,(m or "value")..": "..tostring(a).." ~= "..tostring(b)) end
local function test(name,fn) local ok,e=pcall(fn);if not ok then out("FAIL "..name..": "..tostring(e));return 1 end;out("ok   "..name);return 0 end
local function pet() local f=ForeverMascotFrame;f.scripts.OnMouseDown(f,"LeftButton");f.scripts.OnMouseUp(f,"LeftButton") end
local function sound(kind) local s=assert(M.sounds[#M.sounds]);eq(s.path,"Interface\\AddOns\\ForeverMascot\\sounds\\"..kind..".ogg");eq(s.channel,"SFX") end
local function click(parent,label)
 for _,w in ipairs(M.widgets) do
  if w.parent==parent and w:IsVisible() and (w.text==label or w.label==label) and w.scripts.OnClick then
   if w.kind=="CheckButton" then w.checked=not w.checked end
   w.scripts.OnClick(w);return w
  end
 end
 error("control not visible: "..label)
end
local f=0
f=f+test("master off by default, native settings and explicit sound tests obey opt-in",function()
 local ns=M.Boot(ADDON_DIR,{discoveryMigration=1},{gamepadUI=true,mapID=1})
 eq(ns.db.soundEnabled,false);eq(ns.db.soundPet,true);eq(#M.sounds,0)
 pet();eq(#M.sounds,0)
 ns.OpenSounds();click(ForeverMascotSounds,"Enable mascot sounds")
 eq(ns.db.soundEnabled,true);click(ForeverMascotSounds,"Test pet");eq(#M.sounds,1);sound("pet")
 M.Wait(3);click(ForeverMascotSounds,"Petting");eq(ns.db.soundPet,false);click(ForeverMascotSounds,"Test pet");eq(#M.sounds,1)
 eq(M.settingsOpens,0)
end)
f=f+test("real pet click sound uses SFX channel, global and per-kind cooldown and never animation loop",function()
 local ns=M.Boot(ADDON_DIR,{soundEnabled=true,discoveryMigration=1},{mapID=1})
 eq(#M.sounds,0);pet();eq(#M.sounds,1);sound("pet")
 pet();eq(#M.sounds,1);ns.TestMascotSound("wake");eq(#M.sounds,1)
 M.Wait(1);ns.TestMascotSound("wake");eq(#M.sounds,2);sound("wake")
 M.Wait(3);pet();eq(#M.sounds,3);sound("pet")
 M.Wait(15);eq(#M.sounds,3)
end)
f=f+test("wake occurs once on confirmed AFK and doze transition, not login or duplicate flags",function()
 local ns=M.Boot(ADDON_DIR,{soundEnabled=true,discoveryMigration=1},{mapID=1,afk=true,resting=true})
 M.Wait(3);eq(#M.sounds,0);M.player.afk=false;M.Fire("PLAYER_FLAGS_CHANGED","player");M.Wait(1.1)
 eq(#M.sounds,1);sound("wake");M.Fire("PLAYER_FLAGS_CHANGED","player");M.Wait(4);eq(#M.sounds,1)
 M.Wait(65);assert(ns.dozing);M.Fire("PLAYER_STARTED_MOVING");eq(#M.sounds,2);sound("wake")
 M.Fire("PLAYER_STARTED_MOVING");eq(#M.sounds,2)
end)
f=f+test("actual discovery and earned level sounds, no initial login discovery or duplicates",function()
 local ns=M.Boot(ADDON_DIR,{soundEnabled=true,discoveryMigration=1,xp=49},{mapID=1452})
 M.Wait(3);eq(#M.sounds,0);eq(ns.db.discoveredMascots.azurewhelpling,true)
 M.player.mapID=1413;M.Fire("ZONE_CHANGED_NEW_AREA");eq(#M.sounds,1);sound("discovery")
 M.Wait(4);M.Fire("ZONE_CHANGED_NEW_AREA");eq(#M.sounds,1)
 ns.Gain(1);eq(#M.sounds,2);sound("level");M.Wait(4);ns.Gain(1);eq(#M.sounds,2)
end)
f=f+test("free progression, existing previews, and combat never cause automatic progression audio",function()
 local ns=M.Boot(ADDON_DIR,{soundEnabled=true,mascotMode="free",discoveryMigration=1,xp=49},{mapID=1})
 M.player.mapID=1452;M.Fire("ZONE_CHANGED_NEW_AREA");ns.Gain(1);eq(#M.sounds,0);eq(ns.db.xp,49)
 ns.Preview("level");eq(#M.sounds,0)
 ns.OpenCatalogue("all");assert(ns.BeginCataloguePreview("ashfang"));ns.CataloguePreviewPose("dance");eq(#M.sounds,0)
 ns.CloseCataloguePreview();ns.SetMascotMode("progression");M.Fire("PLAYER_REGEN_DISABLED");ns.Gain(1);pet();ns.TestMascotSound("pet");eq(#M.sounds,0)
end)
f=f+test("mute, hidden, API unavailable or declined playback fail closed; only stop our own handle",function()
 local ns=M.Boot(ADDON_DIR,{soundEnabled=true,discoveryMigration=1},{mapID=1})
 pet();eq(#M.sounds,1);ns.Set("soundEnabled",false);eq(#M.stopped,1);eq(M.stopped[1],M.sounds[1].handle)
 ns.Set("soundEnabled",true);M.Wait(4);ns.SetHidden(true);ns.TestMascotSound("pet");eq(#M.sounds,1)
 ns.SetHidden(false);M.player.soundDecline=true;pet();eq(#M.sounds,2);pet();eq(#M.sounds,2)
 M.Wait(4);PlaySoundFile=nil;pet();eq(#M.sounds,2)
end)
f=f+test("Free mode pet and wake remain opt-in, persisted toggles, preview/combat stop own sound",function()
 local ns=M.Boot(ADDON_DIR,{soundEnabled=true,mascotMode="free",discoveryMigration=1,soundWake=true},{mapID=1})
 pet();eq(#M.sounds,1);sound("pet")
 ns.OpenCatalogue("all");assert(ns.BeginCataloguePreview("ashfang"));eq(#M.stopped,1);eq(M.stopped[1],M.sounds[1].handle)
 ns.CloseCataloguePreview();M.Wait(4);M.player.afk=true;M.Fire("PLAYER_FLAGS_CHANGED","player");M.player.afk=false;M.Fire("PLAYER_FLAGS_CHANGED","player");M.Wait(1.1)
 eq(#M.sounds,2);sound("wake")
 M.Fire("PLAYER_REGEN_DISABLED");eq(#M.stopped,2);eq(M.stopped[2],M.sounds[2].handle)
 M.Fire("PLAYER_REGEN_ENABLED");ns.Set("soundWake",false);local db=ns.db;ns=M.Boot(ADDON_DIR,db,{mapID=1})
 eq(ns.db.soundEnabled,true);eq(ns.db.soundWake,false);eq(#M.sounds,0);pet();eq(#M.sounds,1)
end)
out("Mascot audio beta19: 7 tests, "..f.." failed")
return f
