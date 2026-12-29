-- Additional private beta10 adoption tests; run via the stock mock.
local M, failures, count, print = Mock, 0, 0, print
local function test(name, fn)
    count=count+1
    local ok,err=xpcall(fn,debug.traceback)
    if ok then print("ok   "..name) else failures=failures+1;print("FAIL "..name.."\n"..err) end
end
local function eq(got,want)
    assert(got==want,"got "..tostring(got)..", want "..tostring(want))
end
local key="customcreature:12345"
local guid="Creature-0-12-34-56-12345-ABCDEF"
local function boot(state)
    state=state or {}
    state.targetGUID=guid
    local ns=M.Boot(ADDON_DIR,{strolls=false},state)
    return ns
end
local function unreadable(unitDisplay, creatureDisplay)
    -- Override the new probe only. The underlying client mock still loads model files.
    local create=CreateFrame
    local probe
    local function getProbe() return probe end
    CreateFrame=function(kind,name,parent,...)
        local w=create(kind,name,parent,...)
        if kind=="PlayerModel" and parent==UIParent then
            probe=w
            local unit,creature,get=w.SetUnit,w.SetCreature,w.GetDisplayInfo
            w.SetUnit=function(self,...)
                self.probeMode="unit"; return unit(self,...)
            end
            w.SetCreature=function(self,...)
                self.probeMode="creature"; return creature(self,...)
            end
            w.GetDisplayInfo=function(self)
                if self.probeMode=="unit" then return unitDisplay end
                if self.probeMode=="creature" and creatureDisplay~=nil then return creatureDisplay end
                return get(self)
            end
        end
        return w
    end
    return getProbe
end
test("loaded target with zero display retries default NPC and pins verified display",function()
    local ns=boot()
    local probe=unreadable(0)
    assert(ns.AdoptTarget()); M.Wait(16.4)
    eq(ns.Get("skin"),key)
    eq(ns.db.customModels[key].display,212345)
    eq(ns.db.customModels[key].liveTarget,true)
    eq(ns.figure.nativeModel:GetDisplayInfo(),212345)
    assert(ns.customStatus:find("default",1,true))
    eq(ns.db.totals.discovery,0)
    eq(probe().shown,false)
    ns=M.Boot(ADDON_DIR,ns.db,{creatureDisplay={[12345]=999999}})
    eq(ns.figure.nativeModel:GetDisplayInfo(),212345)
end)
test("catalogue-known alias on fallback is never recorded or unlocked",function()
    local ns=boot({displayVariants={[52]={998877}},creatureDisplay={[12345]=998877}})
    unreadable(0)
    assert(ns.AdoptTarget()); M.Wait(16.4)
    eq(ns.Get("skin"),"nib");eq(ns.db.customModels[key],nil);eq(ns.Unlocked("skin","anconachicken"),false)
    assert(ns.customStatus:find("Clue",1,true))
end)
test("verified selected NPC fallback is provisional when unrelated catalogue data is incomplete",function()
    local ns=boot({noJournal=true})
    unreadable(0)
    assert(ns.AdoptTarget());M.Wait(16.4)
    eq(ns.Get("skin"),key)
    local record=ns.db.customModels[key]
    eq(record.liveTarget,true);eq(record.partial,true);eq(record.display,212345)
    eq(ns.figure.nativeModel:GetDisplayInfo(),212345)
    assert(ns.customStatus:find("provisional local creature",1,true))
    assert(ns.customStatus:find("default",1,true))
    eq(ns.db.totals.discovery,0);eq(ns.Unlocked("skin","anconachicken"),false)
end)
test("the provisional fallback never grants a discovery when a missing alias later resolves",function()
    local ns=boot({noJournal=true,creatureDisplay={[12345]=998877}})
    unreadable(0)
    assert(ns.AdoptTarget());M.Wait(16.4)
    eq(ns.Get("skin"),key)
    local db=ns.db
    ns=M.Boot(ADDON_DIR,db,{displayVariants={[52]={998877}}})
    eq(ns.db.customModels[key].blockedAlias,"anconachicken")
    eq(ns.Skin(key),nil);eq(ns.Unlocked("skin","anconachicken"),false)
    eq(ns.db.totals.discovery,0)
end)
test("mismatched selected target identity cannot authorize a provisional default",function()
    local ns=boot({noJournal=true})
    unreadable(0)
    eq(ns.ImportModel("creature","54321",guid),false)
    M.Wait(16.4);eq(ns.db.customModels["customcreature:54321"],nil)
    eq(ns.Get("skin"),"nib")
end)
test("target change during immediate creature fallback cancels operation",function()
    local ns=boot({noSetUnit=true,modelDelay=1})
    assert(ns.AdoptTarget())
    M.player.targetGUID="Creature-0-12-34-56-54321-ABCDEF";M.Wait(1.4)
    eq(ns.Get("skin"),"nib");eq(ns.db.customModels[key],nil)
    assert(ns.customStatus:find("changed",1,true))
end)
test("target change during delayed creature fallback cancels operation",function()
    local ns=boot({modelDelay=1})
    local getProbe=unreadable(0)
    assert(ns.AdoptTarget());M.Wait(8.05)
    eq(getProbe().probeMode,"creature")
    M.player.targetGUID="Creature-0-12-34-56-54321-ABCDEF";M.Wait(1.4)
    eq(ns.Get("skin"),"nib");eq(ns.db.customModels[key],nil)
    assert(ns.customStatus:find("changed",1,true))
end)
test("secret display stops rather than attempting alternate read",function()
    local ns=boot()
    local getProbe=unreadable(M.SECRET)
    assert(ns.AdoptTarget());M.Wait(16.4)
    eq(ns.Get("skin"),"nib");eq(ns.db.customModels[key],nil)
    eq(getProbe().probeMode,"unit")
    assert(ns.customStatus:find("restricted",1,true))
end)
test("fallback with no readable display preserves current mascot",function()
    local ns=boot()
    unreadable(0,0)
    assert(ns.AdoptTarget());M.Wait(16.4)
    eq(ns.Get("skin"),"nib");eq(ns.db.customModels[key],nil)
    assert(ns.customStatus:find("NPC ID 12345",1,true))
    assert(ns.customStatus:find("display ID",1,true))
end)
test("legacy custom alias remap preserves each mascot nickname and existing canonical preference",function()
    local mapped="customcreature:7394"
    local canonical
    local before=boot()
    for _,s in ipairs(before.SKINS) do if s.creature==7394 then canonical=s.duplicateOf or s.key end end
    assert(canonical,"expected existing curated NPC")
    local db={strolls=false,skin=mapped,nickname="Same nickname",xp=500,discoveryMigration=1,
       nicknames={[mapped]="Same nickname"},
       customModels={[mapped]={kind="creature",id=7394}},
       characterProfiles={["guid:player-1111-aaaa"]={skin=mapped,enabled=false,nickname="Alias",nicknames={[mapped]="Alias",[canonical]="Canonical"}}}}
    local ns=M.Boot(ADDON_DIR,db,{})
    eq(ns.db.skin,canonical);eq(ns.db.nicknames[canonical],"Same nickname");eq(ns.db.nickname,"Same nickname")
    local profile=ns.db.characterProfiles["guid:player-1111-aaaa"]
    eq(profile.skin,canonical);eq(profile.nicknames[canonical],"Canonical");eq(profile.nickname,"Canonical")
end)

test("SetUnit rejection does not read a fallback through a restricted API error",function()
    local ns=boot()
    local original=CreateFrame
    CreateFrame=function(kind,name,parent,...)
        local w=original(kind,name,parent,...)
        if kind=="PlayerModel" and parent==UIParent then
            w.SetUnit=function() error("unit identity not available") end
        end
        return w
    end
    eq(ns.AdoptTarget(),false);M.Wait(.5)
    eq(ns.Get("skin"),"nib");eq(ns.db.customModels[key],nil)
    assert(ns.customStatus:find("outside combat",1,true))
end)

test("readable selected NPC name persists with pinned default and nickname remains separate",function()
    local oldName=UnitName
    local ns=boot({noJournal=true})
    unreadable(0)
    UnitName=function(unit) eq(unit,"target");return "Brown Rat" end
    assert(ns.AdoptTarget());M.Wait(16.4)
    UnitName=oldName
    eq(ns.Get("skin"),key);eq(ns.Skin(key).title,"Brown Rat");eq(ns.Name(),"Brown Rat")
    eq(ns.db.customModels[key].name,"Brown Rat")
    ns.Set("nickname","My Rat");eq(ns.Name(),"My Rat")
    ns=M.Boot(ADDON_DIR,ns.db,{noJournal=true})
    eq(ns.Skin(key).title,"Brown Rat");eq(ns.Name(),"My Rat")
    eq(ns.MascotLabel(key),"My Rat (Brown Rat)")
end)
test("re-adopting an existing ID fills in its name without changing nickname",function()
    local oldName=UnitName
    local ns=boot()
    UnitName=nil;assert(ns.AdoptTarget());M.Wait(.3)
    eq(ns.Skin(key).title,"Creature 12345")
    ns.Set("nickname","My Friend")
    UnitName=function(unit) return "Town Guard" end
    assert(ns.AdoptTarget());M.Wait(.3);UnitName=oldName
    eq(ns.Skin(key).title,"Town Guard");eq(ns.Name(),"My Friend")
    eq(ns.db.customModels[key].name,"Town Guard")
end)
test("secret or formatted NPC names and manual IDs keep safe numeric labels",function()
    local oldName=UnitName
    local ns=boot()
    UnitName=function() return M.SECRET end
    assert(ns.AdoptTarget());M.Wait(.3)
    eq(ns.Skin(key).title,"Creature 12345");eq(ns.db.customModels[key].name,nil)
    UnitName=function() return "|cfff00Unexpected|r" end
    assert(ns.AdoptTarget());M.Wait(.3);eq(ns.Skin(key).title,"Creature 12345")
    UnitName=function() return "Wrong target name" end
    assert(ns.ImportModel("creature","54321"));M.Wait(.3)
    eq(ns.Skin("customcreature:54321").title,"Creature 54321")
    eq(ns.db.customModels["customcreature:54321"].name,nil)
    UnitName=oldName
end)
print(("%d tests, %d failures"):format(count,failures))
return failures
