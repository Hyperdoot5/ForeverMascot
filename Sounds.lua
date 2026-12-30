-- Original local mascot effects. No sound hooks, game volume changes, or network traffic.
local _,ns=...
local SOUND_PATH="Interface\\AddOns\\ForeverMascot\\sounds\\"
local kinds={
    pet={setting="soundPet",seconds=.28,cooldown=2.5},
    wake={setting="soundWake",seconds=.34,cooldown=5},
    discovery={setting="soundDiscovery",seconds=.44,cooldown=5},
    level={setting="soundLevel",seconds=.50,cooldown=5},
}
local last,lastAny={},nil
local ownHandle,ownUntil,ownKind
function ns.SoundKindEnabled(kind)
    local effect=kinds[kind]
    return effect~=nil and ns.db~=nil and ns.db.soundEnabled==true and ns.db[effect.setting]==true
end
function ns.StopMascotSound()
    if ownHandle and ownUntil and GetTime()<ownUntil and type(StopSound)=="function" then
        pcall(StopSound,ownHandle)
    end
    ownHandle,ownUntil,ownKind=nil,nil,nil
end
function ns.SoundSettingChanged(key,value)
    if value~=false then return end
    if key=="soundEnabled" or (ownKind and kinds[ownKind].setting==key) then ns.StopMascotSound() end
end
local function play(kind,test)
    local effect=kinds[kind]
    if not effect or not ns.SoundKindEnabled(kind) or not ns.soundReady or ns.db.hidden
        or ns.fighting or (InCombatLockdown and InCombatLockdown())
        or (ns.CataloguePreviewActive and ns.CataloguePreviewActive())
        or (ns.WardrobePreviewActive and ns.WardrobePreviewActive())
        or (not test and ns.note and ns.note.preview)
        or type(PlaySoundFile)~="function" then return false end
    if not test and (kind=="discovery" or kind=="level") and ns.MascotMode()=="free" then return false end
    local now=GetTime()
    if lastAny and now-lastAny<.85 or last[kind] and now-last[kind]<effect.cooldown then return false end
    -- Never queue sounds. Reserve cooldown even on a muted or refused API to avoid retries.
    lastAny,last[kind]=now,now
    local ok,willPlay,handle=pcall(PlaySoundFile,SOUND_PATH..kind..".ogg","SFX")
    if not ok or not ns.Readable(willPlay) or willPlay~=true then return false end
    if ns.Readable(handle) and type(handle)=="number" and handle>0 then
        ownHandle,ownUntil,ownKind=handle,now+effect.seconds,kind
    end
    return true
end
function ns.PlayMascotSound(kind) return play(kind,false) end
function ns.TestMascotSound(kind) return play(kind,true) end
