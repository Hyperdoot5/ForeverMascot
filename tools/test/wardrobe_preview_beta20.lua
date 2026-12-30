local M=Mock;local out=print
local function eq(a,b,msg) assert(a==b,(msg or "value")..": "..tostring(a).." ~= "..tostring(b)) end
local function test(name,fn) local ok,e=pcall(fn);if not ok then out("FAIL "..name..": "..tostring(e));return 1 end;out("ok   "..name);return 0 end
local function equalTree(a,b,seen)
 if type(a)~=type(b) then return false end
 if type(a)~="table" then return a==b end
 seen=seen or {};if seen[a] then return seen[a]==b end;seen[a]=b
 for k,v in pairs(a) do if not equalTree(v,b[k],seen) then return false end end
 for k in pairs(b) do if a[k]==nil then return false end end
 return true
end
local function copy(t)
 if type(t)~="table" then return t end
 local result={};for k,v in pairs(t) do result[k]=copy(v) end;return result
end
local function open(ns)
 ns.OpenWardrobe()
 return ForeverMascotWardrobe
end
local function preview(row)
 assert(row.preview and row.preview.enabled and row.preview:IsVisible(),"preview button missing or disabled")
 row.preview.scripts.OnClick(row.preview)
end
local f=0
f=f+test("locked color preview renders isolated sprite look without changing progression",function()
 local ns=M.Boot(ADDON_DIR,{skin="morel",xp=0,discoveryMigration=1},{gamepadUI=true,mapID=1})
 local p=open(ns);local before=copy(ns.db);local sent=#M.sent
 local row=p.colorRows.frost;eq(row.select.enabled,false);preview(row)
 assert(ns.WardrobePreviewActive());local state=ns.WardrobePreviewState()
 eq(state.key,"morel");eq(state.color,"frost");eq(state.kind,"color");eq(state.item,"frost")
 eq(p.wardrobePreviewFigure.skin.key,"morel");eq(p.wardrobePreviewFigure.pose,"idle")
 local texture=p.wardrobePreviewFigure.tex.shell
 assert(texture and texture.file and texture.file:find("morel-frost-",1,true),"locked tint texture not shown")
 eq(ns.Unlocked("color","frost"),false);eq(ns.Get("color"),"own");eq(ns.Look(),"morel")
 assert(equalTree(ns.db,before));eq(#M.sent,sent);assert(not row.select:IsVisible())
 p.wardrobePreviewClose.scripts.OnClick(p.wardrobePreviewClose)
 eq(ns.WardrobePreviewActive(),false);eq(row.select.enabled,false);assert(row.preview:IsVisible())
end)
f=f+test("locked hats and milestone extras preview in free mode without equipping or earning",function()
 local ns=M.Boot(ADDON_DIR,{skin="nib",xp=0,discoveryMigration=1,mascotMode="free"},{gamepadUI=true,mapID=1})
 local p=open(ns);local before=copy(ns.db)
 for _,key in ipairs({"hood","travelpin","championpin"}) do
  local row=p.hatRows[key];eq(row.select.enabled,false);preview(row)
  eq(ns.WardrobePreviewState().hat,key);eq(ns.Unlocked("hat",key),false);eq(ns.Get("hat"),"none")
  local visible=false;for _,h in pairs(p.wardrobePreviewFigure.worn) do if h==ns.HATS[key] then visible=true end end
  assert(visible,"accessory missing from rendered figure")
  assert(equalTree(ns.db,before));assert(ns.CloseWardrobePreview())
 end
end)
f=f+test("native mascot cosmetic preview uses clear Nib sample and remains unequippable",function()
 local ns=M.Boot(ADDON_DIR,{skin="nib",xp=3900,mascotMode="free",freeSkin="azurewhelpling",discoveryMigration=1},{gamepadUI=true,mapID=1})
 local p=open(ns);assert(ns.IsNativeSkin(ns.Skin(ns.Get("skin"))))
 local before=copy(ns.db);local row=p.hatRows.wizard;eq(row.select.enabled,false)
 preview(row);local state=ns.WardrobePreviewState();eq(state.key,"nib");eq(state.sample,true);eq(state.hat,"wizard")
 eq(p.wardrobePreviewFigure.skin.key,"nib");assert(p.wardrobePreviewNote.text:find("Native",1,true))
 eq(ns.Get("skin"),"azurewhelpling");assert(equalTree(ns.db,before));eq(M.settingsOpens,0)
end)
f=f+test("locked preview closes on leaving page or combat; invalid inputs fail closed",function()
 local ns=M.Boot(ADDON_DIR,{skin="morel",xp=0,discoveryMigration=1},{gamepadUI=true,mapID=1})
 assert(not ns.BeginWardrobePreview("color","frost"))
 local p=open(ns);assert(not ns.BeginWardrobePreview("color","unknown"));assert(not ns.BeginWardrobePreview("skin","nib"))
 assert(not ns.BeginWardrobePreview("hat","winter"))
 preview(p.colorRows.frost);ns.OpenOptions();eq(ns.WardrobePreviewActive(),false)
 p=open(ns);preview(p.hatRows.hood);M.Fire("PLAYER_REGEN_DISABLED");eq(ns.WardrobePreviewActive(),false)
 assert(not ns.BeginWardrobePreview("hat","hood"));eq(ns.Get("hat"),"none")
 M.Fire("PLAYER_REGEN_ENABLED");assert(ns.BeginWardrobePreview("hat","hood"));ns.CloseWardrobePreview()
end)
f=f+test("wardrobe preview silences sound effects and does not alter saved cosmetics",function()
 local ns=M.Boot(ADDON_DIR,{skin="morel",xp=3900,discoveryMigration=1,soundEnabled=true,soundPet=true,cozy=false},{gamepadUI=true,mapID=1})
 ns.Set("hat","wizard");ns.Set("color","moss");local p=open(ns);local before=copy(ns.db)
 local count=#M.sounds;preview(p.colorRows.frost)
 eq(ns.WardrobePreviewState().hat,"wizard");eq(ns.WardrobePreviewState().color,"frost")
 eq(ns.PlayMascotSound("pet"),false);eq(#M.sounds,count)
 assert(equalTree(ns.db,before));ns.CloseWardrobePreview();eq(ns.Get("hat"),"wizard");eq(ns.Get("color"),"moss")
end)
f=f+test("mode change closes preview, all real wardrobe items preview and earned selections still work",function()
 local ns=M.Boot(ADDON_DIR,{skin="nib",xp=3900,discoveryMigration=1},{gamepadUI=true,mapID=1})
 local p=open(ns);local earned=copy(ns.db.earned)
 for _,entry in ipairs(ns.COLORS) do preview(p.colorRows[entry.key]);eq(ns.WardrobePreviewState().color,entry.key);ns.CloseWardrobePreview() end
 for _,entry in ipairs(ns.HAT_LIST) do preview(p.hatRows[entry.key]);eq(ns.WardrobePreviewState().hat,entry.key);ns.CloseWardrobePreview() end
 preview(p.hatRows.wizard);eq(ns.SetMascotMode("free"),true);eq(ns.WardrobePreviewActive(),false)
 eq(ns.Get("hat"),"none");assert(p.hatRows.wizard.select.enabled and p.hatRows.wizard.select:IsVisible())
 p.hatRows.wizard.select.scripts.OnClick(p.hatRows.wizard.select);eq(ns.Get("hat"),"wizard")
 assert(equalTree(ns.db.earned,earned))
end)
out("Wardrobe previews beta20: 6 tests, "..f.." failed")
return f
