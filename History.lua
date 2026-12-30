-- Positive historical evidence only. Never turn map art, quest progress, names of dungeons,
-- or a missing API result into a visit. This file does not query anyone else's character profile.
local _,ns=...
local maps,instances={},{}
for _,d in pairs(ns.DISCOVERIES) do
    if d.map then maps[d.map]=true end
    if d.maps then for id in pairs(d.maps) do maps[id]=true end end
    if d.instance then instances[d.instance]=true end
end
-- Verified WoW Forever Explore <zone> achievement IDs. Capitals have no exact zone achievement.
-- Full completion only: partial criteria can include an adjacent city or otherwise ambiguous area.
local exploration={
    [1411]=728,[1412]=736,[1413]=750,[1416]=760,[1418]=765,[1423]=771,[1425]=773,
    [1426]=627,[1429]=776,[1432]=779,[1433]=780,[1434]=781,[1435]=782,[1436]=802,
    [1437]=841,[1439]=844,[1441]=846,[1444]=849,[1445]=850,[1448]=853,[1449]=854,
    [1451]=856,[1452]=857,[2482]=62356,[2548]=62354,
}
-- Exact Forever Spelunker achievements and corresponding kill-creature (criteria type 0) assets.
-- Both Blackrock wings use the same physical dungeon ID (229), which is the mascot's visit requirement.
local dungeonGroups={
    {ids={62031,64016},instances={36,33},assets={[639]=36,[4275]=33}},
    {ids={62032,64017},instances={90},assets={[7800]=90}},
    {ids={62033,64018},instances={2974,229},assets={[247234]=2974,[9568]=229,[10363]=229}},
}
local function readable(v,t) return type(v)==t and not (issecretvalue and issecretvalue(v)) end
local function idValue(v) return readable(v,"number") and v>0 and v==math.floor(v) end
local function textValue(v) return readable(v,"string") and v~="" and #v<=200 end
local function sorted(set)
    local a={};for k in pairs(set) do a[#a+1]=k end;table.sort(a);return a
end
local priorNames,started,active
ns.HISTORY_REASONS={map="recorded zone visit",instance="recorded dungeon visit",name="previously recorded zone",
    explore="completed exploration achievement",dungeon="completed dungeon evidence"}
function ns.InitHistory(db)
    -- Snapshot only pre-existing history before today's onZone event can insert anything.
    priorNames={}
    local n=0
    for name,value in pairs(db.zones or {}) do
        if textValue(name) and readable(value,"boolean") and value==true then n=n+1;if n<=512 then priorNames[name]=true end end
    end
    if n>512 then priorNames={} end -- malformed/oversized legacy history: do not cherry-pick
    local old=type(db.discoveryEvidence)=="table" and db.discoveryEvidence or {}
    db.discoveryEvidence={maps={},instances={}}
    for id in pairs(maps) do if type(old.maps)=="table" and old.maps[id]==true then db.discoveryEvidence.maps[id]=true end end
    for id in pairs(instances) do if type(old.instances)=="table" and old.instances[id]==true then db.discoveryEvidence.instances[id]=true end end
    -- An exact previous discovery journal entry is its own positive evidence. Do not duplicate the journal.
    for _,entry in ipairs(db.journal) do
        if (entry.kind=="discovery" or entry.kind=="historical") and ns.DISCOVERIES[entry.skin] then
            local skin=ns.Skin(entry.skin)
            if skin then db.discoveredMascots[skin.duplicateOf or skin.key]=true end
        end
    end
end
function ns.RememberDiscoveryLocation(map,instance)
    if idValue(map) and maps[map] then ns.db.discoveryEvidence.maps[map]=true end
    if idValue(instance) and instances[instance] then ns.db.discoveryEvidence.instances[instance]=true end
end

-- Exact localized UiMap name match, only for a unique world-zone map in the actual client tree.
-- Refuse a partial/invalid tree, duplicate names, nonzone records, or a locale mismatch.
local function nameEvidence()
    local result={}
    if not C_Map or type(C_Map.GetMapChildrenInfo)~="function" or type(C_Map.GetMapInfo)~="function" then return result,false end
    if not next(priorNames) then return result,true end
    local ok,children=pcall(C_Map.GetMapChildrenInfo,947,nil,true)
    if not ok or not readable(children,"table") or #children==0 or #children>1024 then return result,false end
    local names,seen,complete={}, {},true
    for _,row in ipairs(children) do
        if not readable(row,"table") or not idValue(row.mapID) or not textValue(row.name) or not readable(row.mapType,"number") then
            complete=false;break
        end
        if names[row.name]==nil then names[row.name]=row.mapID
        elseif names[row.name]~=row.mapID then names[row.name]=false end
        if row.mapType==3 then seen[row.mapID]=row.name end
    end
    if not complete then return result,false end
    -- The response must cover every verified relevant map; otherwise uniqueness isn't established.
    for id in pairs(maps) do if not seen[id] then return result,false end end
    for id in pairs(maps) do
        local valid,info=pcall(C_Map.GetMapInfo,id)
        if valid and readable(info,"table") and idValue(info.mapID) and info.mapID==id
            and readable(info.mapType,"number") and info.mapType==3 and textValue(info.name)
            and seen[id]==info.name and names[info.name]==id and priorNames[info.name] then result[id]=true end
    end
    return result,true
end
local function completedAchievement(id)
    if type(GetAchievementInfo)~="function" then return nil end
    local ok,returned,_,_,done=pcall(GetAchievementInfo,id)
    if ok and idValue(returned) and returned==id and readable(done,"boolean") then return done end
    return nil
end
local function dungeonEvidence(group)
    local found,known={},false
    for _,achievement in ipairs(group.ids) do
        local done=completedAchievement(achievement)
        if done==true then for _,instance in ipairs(group.instances) do found[instance]=true end;return found,true end
        if done~=nil then known=true end
        if type(GetAchievementNumCriteria)=="function" and type(GetAchievementCriteriaInfo)=="function" then
            local ok,count=pcall(GetAchievementNumCriteria,achievement)
            if ok and idValue(count) and count<=32 then
                local complete=true
                for i=1,count do
                    local valid,_,kind,earned,_,_,_,_,asset=pcall(GetAchievementCriteriaInfo,achievement,i)
                    if valid and readable(kind,"number") and readable(earned,"boolean") and idValue(asset) then
                        if kind==0 and earned==true and group.assets[asset] then found[group.assets[asset]]=true end
                    else complete=false end
                end
                if complete then known=true end
            end
        end
    end
    return found,known
end
local function pending()
    for _,key in ipairs(ns.DISCOVERY_ORDER) do if not ns.Skin(key).duplicateOf and not ns.Unlocked("skin",key) then return true end end
    return false
end
local function addEvidence(scan,zone,instance,reason)
    for _,key in ipairs(ns.DISCOVERY_ORDER) do
        local d=ns.DISCOVERIES[key]
        local match=(zone and (d.map==zone or d.maps and d.maps[zone])) or (instance and d.instance==instance)
        if match and not ns.Skin(key).duplicateOf and not ns.db.discoveredMascots[key] then
            ns.db.discoveredMascots[key]=true
            ns.Record("historical",key,reason)
            scan.count=scan.count+1
        end
    end
end
local function finish(scan)
    if active~=scan then return end
    active=nil
    if scan.count>0 then
        ns.Print(("Credited %d past mascot discover%s. Available for all your characters."):format(scan.count,scan.count==1 and "y" or "ies"))
        if ns.UpdateOptions then ns.UpdateOptions() end
    elseif scan.manual then ns.Print("No additional past discoveries could be verified. Unconfirmed mascots unlock on your next visit.") end
end
local function run(scan,pass)
    if active~=scan or ns.MascotMode()=="free" then return end
    local tasks={}
    local old=ns.db.discoveryEvidence
    for id in pairs(old.maps) do addEvidence(scan,id,nil,"map") end
    for id in pairs(old.instances) do addEvidence(scan,nil,id,"instance") end
    local nameMatches=nameEvidence()
    for id in pairs(nameMatches) do
        old.maps[id]=true;addEvidence(scan,id,nil,"name")
    end
    -- Only full zone-specific achievements and exact positive dungeon evidence; never poll overlays.
    for _,id in ipairs(sorted(exploration)) do if not old.maps[id] and pending() then
        tasks[#tasks+1]={kind="zone",run=function()
            local done=completedAchievement(exploration[id])
            if done==true then old.maps[id]=true;addEvidence(scan,id,nil,"explore") end
        end}
    end end
    for _,group in ipairs(dungeonGroups) do
        tasks[#tasks+1]={kind="dungeon",run=function()
            local found=dungeonEvidence(group)
            for id in pairs(found) do old.instances[id]=true;addEvidence(scan,nil,id,"dungeon") end
        end}
    end
    local index=1
    local function batch()
        if active~=scan or ns.MascotMode()=="free" then return end
        -- At most three zone queries OR one dungeon group per batch. No OnUpdate or indefinite scan.
        local count=0
        while index<=#tasks and count<3 do
            local task=tasks[index]
            if task.kind=="dungeon" and count>0 then break end
            task.run();index=index+1;count=count+1
            if task.kind=="dungeon" then break end
        end
        if index<=#tasks and pending() then C_Timer.After(.12,batch)
        elseif pass==1 and pending() then
            C_Timer.After(8,function()run(scan,2) end) -- one readiness retry, including initial clean negative reads
        else finish(scan) end
    end
    batch()
end
function ns.CancelPastDiscoveryScan()
    active=nil
end
function ns.CheckPastDiscoveries(manual)
    if not ns.db then return end
    if ns.MascotMode()=="free" then
        if manual then ns.Print("Past discovery credit is paused in Free mode.") end
        return
    end
    if active then if manual then ns.Print("Past discovery check already in progress.") end;return end
    if started and not manual then return end
    started=true
    if not pending() then if manual then ns.Print("All available discoveries are already credited.") end;return end
    local scan={count=0,manual=manual==true};active=scan
    C_Timer.After(1.5,function()run(scan,1) end)
end
