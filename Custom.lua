-- Local-only custom media and model choices. Never use arbitrary string paths or executable inputs.
local _, ns = ...
local MAX_SPRITES, MAX_MODELS = 24, 24
local sprites, models = 0, 0
local function readable(v, t) return type(v) == t and not (issecretvalue and issecretvalue(v)) end
local function validSlug(v) return readable(v,"string") and #v <= 24 and v:match("^[a-z0-9][a-z0-9_]*$") ~= nil end
local function validTitle(v)
    return readable(v,"string") and #v <= 32 and v:match("^[A-Za-z0-9][A-Za-z0-9 _%-]*$") ~= nil
end
local function validID(id) return readable(id,"number") and id >= 1 and id <= 2147483647 and math.floor(id)==id end
local function parseID(value)
    if not readable(value,"string") or #value > 10 or not value:match("^%d+$") then return nil end
    local id=tonumber(value); return validID(id) and id or nil
end
local function spriteKey(id) return "customsprite:"..id end
local function modelKey(kind,id) return "custom"..kind..":"..id end
function ns.IsCustomKey(key)
    if not readable(key,"string") then return false end
    local slug=key:match("^customsprite:(.+)$")
    if slug then return validSlug(slug) end
    local kind,num=key:match("^custom(%a+):(%d+)$")
    local id=parseID(num)
    return (kind=="creature" or kind=="display") and id~=nil and modelKey(kind,id)==key
end
function ns.IsNativeSkin(skin) return skin and (skin.species or skin.customModel) ~= nil end
local function entry(key,title)
    return {key=key,title=title,collection="Custom Mascots",custom=true,bead={100,32},mark={146,24},
        head={100,48,0},earl={60,96},earr={140,96}}
end
local function add(skin)
    if ns.Skin(skin.key) then return false end
    ns.SKINS[#ns.SKINS+1]=skin
    return true
end
-- Dependent addons can register a validated slug and short label only. Path always derives from slug.
function ForeverMascot_RegisterCustomSprite(id,title)
    if sprites >= MAX_SPRITES or not validSlug(id) or not validTitle(title) or ns.db then return false end
    local s=entry(spriteKey(id),title)
    s.sprite=true
    s.spritePath="Interface\\AddOns\\ForeverMascot_Custom_"..id.."\\mascot.tga"
    if not add(s) then return false end
    sprites=sprites+1
    return true
end
ns.COLLECTIONS[#ns.COLLECTIONS+1]="Custom Mascots"
-- Reserve the entire curated Azeroth catalogue, including every readable journal display variant.
-- NPC IDs are fixed/verified. The client supplies actual display IDs; unknown verification fails closed.
local function canonical(s) return s and s.duplicateOf and ns.Skin(s.duplicateOf) or s end
local function reservedNPC(id)
    if ns.CURATED_ALIASES and ns.CURATED_ALIASES[id] then return canonical(ns.Skin(ns.CURATED_ALIASES[id])) end
    for _,s in ipairs(ns.SKINS) do if s.species and s.creature==id then return canonical(s) end end
end
local displayIndex, displayComplete, displayMissing, reconcileDuplicates, reconcileLiveAliases
local function journal(method,species,...)
    if C_PetJournal and type(C_PetJournal[method])=="function" then return pcall(C_PetJournal[method],species,...) end
    return false
end
local function buildDisplayIndex()
    local complete,lookup,primary,missing=true,{},{},{}
    for _,s in ipairs(ns.SKINS) do if s.species then
        local countOK,count=journal("GetNumDisplays",s.species)
        local rowComplete=countOK and validID(count) and count<=32
        local countKnown=rowComplete
        if not countKnown then count=1 end
        for index=1,count do
            local ok,display=journal("GetDisplayIDByIndex",s.species,index)
            if (not ok or not validID(display)) and index==1 then
                -- The typed species info is an independent source for the main display. Count must
                -- still be known to prove every variant is covered; absent counts are never guessed.
                local infoOK,info=journal("GetPetInfoTableBySpeciesID",s.species)
                if infoOK and readable(info,"table") and validID(info.speciesID) and info.speciesID==s.species
                    and validID(info.creatureID) and info.creatureID==s.creature and validID(info.displayID) then
                    ok,display=true,info.displayID
                    if not (countKnown and count==1) then rowComplete=false end
                end
            end
            if ok and validID(display) then
                if index==1 then
                    if s.expanded and primary[display] then s.duplicateOf=primary[display].key
                    elseif not primary[display] then primary[display]=s end
                    lookup[display]=canonical(primary[display] or s)
                else
                    lookup[display]=lookup[display] or canonical(s)
                end
            else rowComplete=false end
        end
        if not rowComplete then complete=false;missing[#missing+1]=s.title end
    end end
    displayIndex,displayComplete,displayMissing=lookup,complete,missing
end
local function reservedDisplay(id)
    -- One read-only catalogue refresh per user-initiated check when data was incomplete.
    if not displayIndex or not displayComplete then
        buildDisplayIndex()
        local changed=false
        if reconcileDuplicates and ns.db then changed=reconcileDuplicates(ns.db) end
        if reconcileLiveAliases and ns.db and reconcileLiveAliases(ns.db) then changed=true end
        if changed then
            ns.profileRevision=ns.profileRevision+1
            C_Timer.After(0,function() if ns.Restage then ns.Restage() end;if ns.ShareLook then ns.ShareLook() end end)
        end
    end
    return displayIndex[id],displayComplete
end
function ns.RecheckCatalogue()
    -- User-initiated catalogue visit; no idle network/model polling.
    reservedDisplay(0)
end
local function incompleteMessage()
    return ("Catalogue display check incomplete (%d companions unresolved). Retrying outside combat may help; use a readable creature target instead of a manual ID."):format(#(displayMissing or {}))
end
local function reservedMessage(s)
    if ns.Unlocked("skin",s.key) then return s.title.." is already in Azeroth companions; choose it there." end
    return s.title.." is a discovery mascot. Clue: "..ns.UnlockRequirement("skin",s.key)
end
function ns.CustomModelAllowed(skin,model)
    if not skin or not skin.customModel then return true end
    local reserved=skin.customModel=="creature" and reservedNPC(skin.modelID)
    if reserved then return false,reservedMessage(reserved),reserved end
    local ok,id
    if model and type(model.GetDisplayInfo)=="function" then ok,id=pcall(model.GetDisplayInfo,model) end
    if not ok or not validID(id) then return false,"Could not verify the model display ID." end
    if skin.customModel=="display" and skin.modelID~=id then return false,"Requested display ID did not match the loaded model." end
    if skin.liveTarget and (not validID(skin.verifiedDisplay) or skin.verifiedDisplay~=id) then
        return false,"The loaded model did not match the verified creature appearance."
    end
    local excluded,complete=reservedDisplay(id)
    if excluded then return false,reservedMessage(excluded),excluded end
    -- Only a verified display from a live readable NPC target checked against known identities may use a provisional
    -- custom slot. The saved display must match exactly; this never discovers the curated mascot.
    if not complete and not skin.liveTarget then return false,incompleteMessage() end
    return true,nil,nil,not complete
end
-- Target names are local labels only. Do not store secret, formatted, or overlong text.
local function cleanModelName(name)
    if not readable(name,"string") or #name>64 or name:find("[%c|]") then return nil end
    name=name:match("^%s*(.-)%s*$")
    if name and name~="" then return name end
end
local function addModel(kind,id,display,liveTarget,partial,name)
    local key=modelKey(kind,id)
    local s=ns.Skin(key)
    if s then
        if liveTarget then s.liveTarget,s.verifiedDisplay,s.partial=true,display,partial==true;if name then s.title=name end end
        return key
    end
    if models>=MAX_MODELS then return nil end
    s=entry(key,name or (kind=="creature" and "Creature " or "Display ")..id)
    s.customModel=kind;s.modelID=id
    if kind=="creature" then s.creature=id end
    if liveTarget then s.liveTarget,s.verifiedDisplay,s.partial=true,display,partial==true end
    if add(s) then models=models+1;return key end
end
local function remap(db,key,curated)
    if not curated or not curated.species then return end
    if ns.DISCOVERIES[curated.key] then
        if type(db.discoveredMascots)~="table" then db.discoveredMascots={} end
        db.discoveredMascots[curated.key]=true
    end
    local function replace(p)
        if type(p)~="table" then return end
        if type(p.nicknames)=="table" then
            local original=ns.CleanName(p.nicknames[key])
            if original~="" and ns.CleanName(p.nicknames[curated.key])=="" then
                p.nicknames[curated.key]=original
            end
        end
        if p.skin==key then
            p.skin=curated.key
            if type(p.nicknames)=="table" then p.nickname=ns.CleanName(p.nicknames[curated.key]) end
        end
    end
    replace(db)
    if type(db.characterProfiles)=="table" then for _,p in pairs(db.characterProfiles) do replace(p) end end
end
reconcileDuplicates=function(db)
    local changed=false
    for _,s in ipairs(ns.SKINS) do if s.duplicateOf then
        local match=db.skin==s.key or (type(db.discoveredMascots)=="table" and db.discoveredMascots[s.key]==true)
        if not match and type(db.characterProfiles)=="table" then
            for _,p in pairs(db.characterProfiles) do if type(p)=="table" and p.skin==s.key then match=true;break end end
        end
        if match then
            remap(db,s.key,canonical(s))
            if type(db.discoveredMascots)=="table" then db.discoveredMascots[s.key]=nil end
            changed=true
        end
    end end
    return changed
end
local function removeChoice(key)
    for i,s in ipairs(ns.SKINS) do
        if s.key==key then table.remove(ns.SKINS,i);models=math.max(0,models-1);return end
    end
end
local function modelMatch(v)
    return v.kind=="creature" and reservedNPC(v.id)
        or validID(v.display) and displayIndex[v.display]
        or v.kind=="display" and displayIndex[v.id]
end
local function blockLiveAlias(db,key,curated)
    local v=db.customModels[key]
    if not v or v.blockedAlias then return false end
    v.blockedAlias=curated.key
    v.partial=false
    removeChoice(key)
    -- Deliberately do not remap profiles, grant discovery, alter XP or erase the saved record.
    return true
end
reconcileLiveAliases=function(db)
    local changed=false
    for key,v in pairs(db.customModels or {}) do if v.liveTarget and not v.blockedAlias then
        local match=modelMatch(v)
        if match then
            if blockLiveAlias(db,key,match) then changed=true; ns.Print("A saved custom creature matches "..match.title.."; use its catalogue discovery instead. No unlock was granted.") end
        elseif displayComplete then
            v.partial=false
            local skin=ns.Skin(key);if skin then skin.partial=false end
        end
    end end
    return changed
end
function ns.LoadCustomModels(db)
    buildDisplayIndex()
    reconcileDuplicates(db)
    local source=type(db.customModels)=="table" and db.customModels or {}
    db.customModels={}
    local keys={}
    for key,v in pairs(source) do
        if ns.IsCustomKey(key) and type(v)=="table" and (v.kind=="creature" or v.kind=="display")
            and validID(v.id) and modelKey(v.kind,v.id)==key then
            local live=v.liveTarget==true and v.kind=="creature" and validID(v.display)
            local matched=modelMatch(v)
            if matched and not live then remap(db,key,matched)
            else keys[#keys+1]=key end
        end
    end
    table.sort(keys)
    for i,key in ipairs(keys) do
        if i>MAX_MODELS then break end
        local v=source[key]
        local live=v.liveTarget==true and v.kind=="creature" and validID(v.display)
        local blocked=live and ((modelMatch(v) or {}).key or (type(v.blockedAlias)=="string" and ns.Skin(v.blockedAlias) and v.blockedAlias))
        local record={kind=v.kind,id=v.id,display=validID(v.display) and v.display or nil,liveTarget=live or nil,name=live and cleanModelName(v.name) or nil}
        if blocked then
            record.blockedAlias=blocked
            db.customModels[key]=record
        elseif addModel(v.kind,v.id,record.display,live,live and not displayComplete,record.name) then
            record.partial=live and not displayComplete or nil
            db.customModels[key]=record
        end
    end
end
function ns.GrandfatherLoadedAlias(key,curated)
    local v=ns.db.customModels[key]
    if not v or not curated then return end
    if v.liveTarget then
        if blockLiveAlias(ns.db,key,curated) then
            ns.Print("A saved custom creature matches "..curated.title.."; use its catalogue discovery instead. No unlock was granted.")
        end
    else
        -- Legacy records imported before the curated catalogue existed keep their previous migration policy.
        ns.db.customModels[key]=nil
        remap(ns.db,key,curated)
        removeChoice(key)
    end
    ns.profileRevision=ns.profileRevision+1
    if ns.Restage then ns.Restage() end
    if ns.ShareLook then ns.ShareLook() end
end

local probe, attempt
local function notice(words)
    ns.customStatus=words
    ns.Print(words)
    if ns.UpdateOptions then ns.UpdateOptions() end
end
local function call(object,method,...)
    if object and type(object[method])=="function" then return pcall(object[method],object,...) end
    return false
end
local function finish(token,ok,message)
    if attempt~=token then return end
    attempt=nil
    if probe then probe:Hide();call(probe,"ClearModel") end
    notice(message)
end
function ns.ImportModel(kind,value,targetGUID)
    local id=parseID(value)
    if (kind~="creature" and kind~="display") or not id then
        notice("Enter a positive creature or display ID (digits only).");return false
    end
    if not ns.db then return false end
    -- Provisional adoption is limited to the same readable creature actually selected.
    -- A manual ID cannot gain this exception by supplying an unrelated target GUID.
    if targetGUID~=nil then
        local selectedID=readable(targetGUID,"string") and targetGUID:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-%x+$")
        if kind~="creature" or not selectedID or parseID(selectedID)~=id then
            notice("Target identity does not match the requested creature. Select it again; current mascot unchanged.");return false
        end
        if UnitIsPlayer then
            local ok,player=pcall(UnitIsPlayer,"target")
            if not ok or not readable(player,"boolean") or player then
                notice("Select a readable non-player creature target outside combat.");return false
            end
        end
    end
    local reserved=kind=="creature" and reservedNPC(id) or kind=="display" and reservedDisplay(id)
    if reserved then notice(reservedMessage(reserved));return false end
    local key=modelKey(kind,id)
    local stored=0
    for _ in pairs(ns.db.customModels) do stored=stored+1 end
    local old=ns.db.customModels[key]
    if old and old.blockedAlias then notice("This custom creature matches a curated mascot. Use its catalogue discovery.");return false end
    if stored>=MAX_MODELS and not old then notice("Custom model limit reached (24).");return false end
    if attempt then notice("Wait for the current model check to finish.");return false end
    if not probe then
        local ok,frame=pcall(CreateFrame,"PlayerModel",nil,UIParent)
        if not ok or not frame then notice("Native model preview is unavailable.");return false end
        -- Keep the probe shown outside the viewport; do not depend on an invisible
        -- (alpha-zero) model exposing display information when the client loads it.
        probe=frame;probe:SetSize(80,80);probe:SetPoint("BOTTOMLEFT",UIParent,"TOPRIGHT",100,100);probe:EnableMouse(false)
    end
    local function restricted(value)
        return issecretvalue and issecretvalue(value)
    end
    local function targetMatches()
        if not targetGUID then return true end
        if type(UnitGUID)~="function" then return false end
        local ok,current=pcall(UnitGUID,"target")
        return ok and readable(current,"string") and current==targetGUID
    end
    if not targetMatches() then notice("Target changed. Select the NPC again.");return false end
    call(probe,"ClearModel");probe:Show()
    local usedUnit=false
    if targetGUID then
        -- Forever's API accepts a blend flag and returns a boolean. A false
        -- return can use SetCreature on the already verified NPC ID, not a guessed display.
        local okUnit,success=call(probe,"SetUnit","target",false)
        if (not okUnit and type(probe.SetUnit)=="function") or (okUnit and restricted(success)) then
            probe:Hide();call(probe,"ClearModel")
            notice("NPC appearance is restricted by the game. Try outside combat; current mascot unchanged.")
            return false
        end
        usedUnit=okUnit and readable(success,"boolean") and success==true
    end
    if not usedUnit then call(probe,"ClearModel") end
    local started=usedUnit or call(probe,kind=="creature" and "SetCreature" or "SetDisplayInfo",id)
    if not started then probe:Hide();call(probe,"ClearModel");notice("Model request failed; select another NPC outside combat or verify the ID. Current mascot unchanged.");return false end
    local token={revision=ns.profileRevision,skin=ns.Get("skin")};attempt=token
    local fallback=targetGUID and not usedUnit
    notice("Checking custom model. Keep the target selected until it loads.")
    local function poll()
        for _,delay in ipairs({.2,.8,2,4,8}) do
            C_Timer.After(delay,function()
                if attempt~=token then return end
                if not targetMatches() then
                    finish(token,false,"Target changed during the model check. Select it and try again; current mascot unchanged.");return
                end
                local ok,file=call(probe,"GetModelFileID")
                if ok and restricted(file) then
                    finish(token,false,"NPC model is restricted by the game. Try outside combat; current mascot unchanged.");return
                end
                local verified=ok and validID(file)
                if verified then
                    local displayOK,display=call(probe,"GetDisplayInfo")
                    if displayOK and restricted(display) then
                        finish(token,false,"NPC appearance ID is restricted by the game. Try outside combat; current mascot unchanged.");return
                    end
                    if displayOK and validID(display) then
                        -- The same readable, explicitly selected NPC may use the provisional exception
                        -- even if only its verified default display loads. This is local-only, not a curated
                        -- discovery: check all known aliases now, pin the returned display, and reconcile
                        -- later when the catalogue resolves. Manual IDs still require a complete catalogue.
                        local allowed,reason,_,partial=ns.CustomModelAllowed({customModel=kind,modelID=id,liveTarget=targetGUID~=nil,verifiedDisplay=display},probe)
                        if not allowed then finish(token,false,reason.." Current mascot unchanged.");return end
                        local pinned=targetGUID~=nil or (old and old.liveTarget==true)
                        local name=pinned and old and old.liveTarget==true and cleanModelName(old.name) or nil
                        if targetGUID and type(UnitName)=="function" then
                            if not targetMatches() then finish(token,false,"Target changed during the model check. Select it and try again; current mascot unchanged.");return end
                            local okName,actualName=pcall(UnitName,"target")
                            if not targetMatches() then finish(token,false,"Target changed during the model check. Select it and try again; current mascot unchanged.");return end
                            if okName then name=cleanModelName(actualName) or name end
                        end
                        local chosen=addModel(kind,id,display,pinned,partial,name)
                        if not chosen then finish(token,false,"Could not add this model; current mascot unchanged.");return end
                        ns.db.customModels[chosen]={kind=kind,id=id,display=display,liveTarget=pinned or nil,partial=partial or nil,name=name}
                        local caveat=partial and " Catalogue alias check incomplete: provisional local creature only, no curated discovery." or ""
                        if fallback then caveat=caveat.." Saved the NPC's verified default appearance; the exact targeted variant was unavailable." end
                        if ns.profileRevision==token.revision and ns.Get("skin")==token.skin then
                            ns.Set("skin",chosen)
                            finish(token,true,"Custom mascot added. Set a nickname in main settings or /mascot name."..caveat)
                        else
                            if ns.UpdateOptions then ns.UpdateOptions() end
                            finish(token,true,"Custom mascot added to your collection; your current appearance was kept."..caveat)
                        end
                        return
                    end
                end
                if delay~=8 then return end
                if usedUnit then
                    -- One bounded retry through the documented default-appearance API, only
                    -- while the same readable target remains selected. Never use a model file ID
                    -- as a display ID; several appearances may share one model file.
                    usedUnit=false;fallback=true
                    call(probe,"ClearModel")
                    if call(probe,"SetCreature",id,0) then
                        notice("Exact target appearance unavailable. Checking its default NPC appearance; keep the target selected.")
                        poll();return
                    end
                end
                if verified then
                    finish(token,false,("Model loaded, but the game did not return a readable display ID (%s ID %d). Try outside combat or another NPC; current mascot unchanged."):format(kind=="creature" and "NPC" or "Display",id))
                else
                    finish(token,false,("Model did not load (%s ID %d). Keep the target selected, try outside combat, or verify the ID; current mascot unchanged."):format(kind=="creature" and "NPC" or "Display",id))
                end
            end)
        end
    end
    poll()
    return true
end

local function targetIdentity()
    if type(UnitGUID)~="function" then return nil,nil,"Target identity unavailable." end
    if UnitIsPlayer then
        local ok,isPlayer=pcall(UnitIsPlayer,"target")
        if not ok or not readable(isPlayer,"boolean") or isPlayer then
            return nil,nil,"Select a readable non-player creature target outside combat."
        end
    end
    local ok,guid=pcall(UnitGUID,"target")
    local id=ok and readable(guid,"string") and guid:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-%x+$")
    if not id or not parseID(id) then return nil,nil,"Select a readable creature NPC target (not a player, pet or vehicle)." end
    local reserved=reservedNPC(tonumber(id))
    if reserved then return nil,nil,reservedMessage(reserved) end
    return id,guid
end
function ns.CanAdoptTarget()
    local id=targetIdentity()
    return id~=nil and not attempt
end
function ns.AdoptTarget()
    local id,guid,reason=targetIdentity()
    if not id then notice(reason);return false end
    return ns.ImportModel("creature",id,guid)
end
