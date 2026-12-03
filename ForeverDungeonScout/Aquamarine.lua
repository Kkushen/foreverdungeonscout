local _, A = ...
local L = A.L

-- A little sound (a clip from jokerdtv, used with his permission), now and then when an
-- Aquamarine drops in a dungeon, whoever gets it. Played on the effects channel, and the file
-- itself is quiet.

local AQUAMARINE=7909
local SOUND="Interface\\AddOns\\ForeverDungeonScout\\Media\\Sounds\\Aquamarine.ogg"

local played,lastInstance=false,nil

local function Readable(v) if v==nil or (issecretvalue and issecretvalue(v)) then return nil end return v end
local function Enabled() return A.db and A.db.aquamarineSound~=false end

local function IsAquamarine(link)
    link=Readable(link)
    return type(link)=="string" and link:find("item:"..AQUAMARINE..":",1,true)~=nil
end

function A.PlayAquamarineSound()
    if PlaySoundFile then pcall(PlaySoundFile,SOUND,"SFX") end
end

-- Each Aquamarine that drops in a dungeon has a 1 in 10 chance to play the sound; once it has
-- played, not again in the same dungeon visit. The loot window, a roll and the chat line can all
-- report the same Aquamarine, so reports within a few seconds count as one drop.
local CHANCE=10
local lastRoll=0
local function Dropped()
    if played or not Enabled() then return end
    if not IsInInstance then return end
    local _,kind=IsInInstance()
    if kind~="party" then return end
    local now=GetTime and GetTime() or 0
    if now-lastRoll<4 then return end
    lastRoll=now
    if math.random(CHANCE)~=1 then return end
    played=true
    A.PlayAquamarineSound()
end

local function ScanLootWindow()
    if not GetNumLootItems then return end
    local ok,n=pcall(GetNumLootItems)
    n=ok and Readable(n)
    if type(n)~="number" then return end
    for slot=1,n do
        local okLink,link=pcall(GetLootSlotLink,slot)
        if okLink and IsAquamarine(link) then Dropped() return end
    end
end

local events=CreateFrame("Frame")
for _,event in ipairs({"LOOT_OPENED","CHAT_MSG_LOOT","START_LOOT_ROLL","PLAYER_ENTERING_WORLD"}) do
    pcall(events.RegisterEvent,events,event)
end
events:SetScript("OnEvent",function(_,event,a1)
    if event=="PLAYER_ENTERING_WORLD" then
        -- A new dungeon visit can play it again.
        local inside=IsInInstance and IsInInstance()
        local instance=inside and GetInstanceInfo and select(8,GetInstanceInfo()) or nil
        if instance~=lastInstance then lastInstance=instance played=false end
    elseif event=="LOOT_OPENED" then ScanLootWindow()
    elseif event=="CHAT_MSG_LOOT" then if IsAquamarine(a1) then Dropped() end
    elseif event=="START_LOOT_ROLL" then
        local ok,link=pcall(GetLootRollItemLink,a1)
        if ok and IsAquamarine(link) then Dropped() end
    end
end)

for key,texts in pairs({
    ["Aquamarine sound"]={deDE="Aquamarin-Sound",frFR="Son d'aigue-marine",esES="Sonido de aguamarina",esMX="Sonido de aguamarina",itIT="Suono acquamarina",ptBR="Som de água-marinha",ruRU="Звук аквамарина",koKR="아쿠아마린 소리",zhCN="海蓝宝石音效",zhTW="海藍寶石音效"},
    ["Sometimes plays a short sound when an Aquamarine drops in a dungeon."]={deDE="Spielt manchmal einen kurzen Sound, wenn im Dungeon ein Aquamarin droppt.",frFR="Joue parfois un court son quand une aigue-marine tombe dans un donjon.",esES="A veces reproduce un sonido corto cuando cae una aguamarina en una mazmorra.",esMX="A veces reproduce un sonido corto cuando cae una aguamarina en un calabozo.",itIT="A volte riproduce un breve suono quando cade un'acquamarina in una spedizione.",ptBR="Às vezes toca um som curto quando cai uma água-marinha numa masmorra.",ruRU="Иногда звучит короткий звук, когда в подземелье выпадает аквамарин.",koKR="던전에서 아쿠아마린이 나오면 가끔 짧은 소리를 재생합니다.",zhCN="地下城中掉落海蓝宝石时有时播放短音效。",zhTW="地城中掉落海藍寶石時有時播放短音效。"},
}) do
    for locale,text in pairs(texts) do
        A.locales[locale]=A.locales[locale] or {}
        A.locales[locale][key]=A.locales[locale][key] or text
    end
end
