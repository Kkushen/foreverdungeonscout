local _, A = ...
local L = A.L

-- Gear tab of the Tier 0.5 page (replaces Prep): for each part, the Dungeon Set 1 pieces it
-- takes and the Tier 0.5 pieces you can pick for them, for any class.
--
-- The Tier 0.5 versions are found in the client's item data: every class's Dungeon Set 2
-- pieces share one item set (outof.games item sets 1667-1778), with ids between 226740 and
-- 227040. Each set also holds eight placeholder pieces ("Soulforge Chest" and so on) that no
-- quest gives; those are left out.

local CLASSES={"WARRIOR","PALADIN","HUNTER","ROGUE","PRIEST","SHAMAN","MAGE","WARLOCK","DRUID"}
local SET_CLASS={[1667]="DRUID",[1669]="HUNTER",[1671]="MAGE",[1673]="PALADIN",[1675]="PRIEST",[1676]="ROGUE",
    [1679]="SHAMAN",[1681]="WARLOCK",[1778]="WARRIOR"}
-- Set names, for when the client does not report the item set.
local NAME_CLASS={{"Feralheart","DRUID"},{"Beastmaster","HUNTER"},{"Sorcerer","MAGE"},{"Soulforge","PALADIN"},
    {"Virtuous","PRIEST"},{"Darkmantle","ROGUE"},{"Five Thunders","SHAMAN"},{"Deathmist","WARLOCK"},{"Heroism","WARRIOR"}}
-- The placeholder pieces: first id of each block of eight.
local PLACEHOLDER_START={226815,226845,226873,226897,226921,226937,226961,226993,227033}
local FIRST_ID,LAST_ID=226740,227040
local LOCATIONS={INVTYPE_HEAD="head",INVTYPE_SHOULDER="shoulder",INVTYPE_CHEST="chest",INVTYPE_ROBE="chest",
    INVTYPE_WRIST="wrist",INVTYPE_WAIST="waist",INVTYPE_HAND="hands",INVTYPE_LEGS="legs",INVTYPE_FEET="feet"}
local SLOT_WORDS={head="Helm",shoulder="Shoulders",chest="Chest",wrist="Bracers",waist="Belt",hands="Gloves",legs="Legs",feet="Boots"}

local placeholder={}
for _,first in ipairs(PLACEHOLDER_START) do for id=first,first+7 do placeholder[id]=true end end

-- found[class][slot] = {ids}; pending: ids whose item data has not arrived yet.
local found,known,pending,scanned={},{},{},false
local function Sort(list) table.sort(list) end

local function Classify(id)
    if known[id] then return true end
    local info={pcall(C_Item and C_Item.GetItemInfo or GetItemInfo,id)}
    if not info[1] or not info[2] then return false end
    local name,equipLoc,setID=info[2],info[10],info[17]
    local slot=LOCATIONS[equipLoc or ""]
    known[id]=true
    if not slot then return true end
    local class=SET_CLASS[setID or 0]
    if not class and type(name)=="string" then
        for _,pair in ipairs(NAME_CLASS) do if name:find(pair[1],1,true) then class=pair[2] break end end
    end
    if not class then return true end
    found[class]=found[class] or {}
    found[class][slot]=found[class][slot] or {}
    table.insert(found[class][slot],id)
    Sort(found[class][slot])
    return true
end

local function Scan()
    if not scanned then
        scanned=true
        local instant=C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
        for id=FIRST_ID,LAST_ID do
            if not placeholder[id] then
                local ok,itemID,_,_,equipLoc=pcall(instant,id)
                if ok and itemID and LOCATIONS[equipLoc or ""] then pending[id]=true end
            end
        end
    end
    for id in pairs(pending) do
        if Classify(id) then pending[id]=nil
        elseif C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID,id) end
    end
    return next(pending)~=nil
end

-- Item data arrives a moment later: show it then.
local waiting=false
local watcher=CreateFrame("Frame")
watcher:RegisterEvent("GET_ITEM_INFO_RECEIVED")
watcher:SetScript("OnEvent",function(_,_,id)
    if not pending[id] or waiting then return end
    waiting=true
    local function Again()
        waiting=false
        local f=A.frame
        if f and f:IsShown() and A.view=="gear" and f.questChild.mode=="gear" then
            f.questChild.mode=nil
            A.Refresh()
        end
    end
    if C_Timer and C_Timer.After then C_Timer.After(0.4,Again) else Again() end
end)

local function PickButton(parent,x,y,active,class,onClick)
    local button=A.PoolFrame(parent,"gearClassPick","Button","BackdropTemplate",function(b)
        b:SetSize(28,28)
        b:SetBackdrop({edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",edgeSize=8})
        b.icon=b:CreateTexture(nil,"ARTWORK")
        b.icon:SetPoint("TOPLEFT",b,"TOPLEFT",3,-3)
        b.icon:SetPoint("BOTTOMRIGHT",b,"BOTTOMRIGHT",-3,3)
        b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square","ADD")
    end)
    button:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y)
    button.icon:SetTexture("Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes")
    local c=CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
    if c then button.icon:SetTexCoord(c[1]+0.015,c[2]-0.015,c[3]+0.015,c[4]-0.015) end
    button.icon:SetDesaturated(not active)
    button.icon:SetAlpha(active and 1 or 0.55)
    button:SetBackdropBorderColor(active and 1 or 0.4,active and 0.8 or 0.4,0.25,1)
    button:SetScript("OnClick",onClick)
    local name=(LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class]) or class
    button:SetScript("OnEnter",function(self) GameTooltip:SetOwner(self,"ANCHOR_RIGHT") GameTooltip:SetText(name) GameTooltip:Show() end)
    button:SetScript("OnLeave",function() GameTooltip:Hide() end)
    return button
end

function A.RenderChainGear(area)
    local holder=A.frame.questChild
    local mine=select(2,UnitClass("player"))
    local class=A.db.t05Class or mine or "WARRIOR"
    local loading=Scan()
    local key=class..":"..tostring(loading)
    if holder.mode=="gear" and holder.areaID==area.id and holder.gearKey==key then return end
    A.WipeChildren(holder)
    local W=math.max(550,math.floor(holder:GetWidth()-6))
    local x=10
    for _,c in ipairs(CLASSES) do
        local pick=c
        PickButton(holder,x,-4,c==class,c,function()
            A.db.t05Class=pick~=mine and pick or nil
            holder.mode=nil
            A.Refresh()
        end)
        x=x+32
    end
    local y=-42
    -- One section per part, in the order of the parts.
    local parts={}
    for _,q in ipairs(area.quests or {}) do
        if q.part and q.slots and (not parts[q.part] or A.Eligible(q)) then parts[q.part]=q end
    end
    local set1=A.DUNGEON_SET1 and A.DUNGEON_SET1[class] or {}
    local options=found[class] or {}
    for part=1,#parts do
        local q=parts[part]
        local title=A.PoolText(holder,"GameFontNormalLarge",10,y,W-20,"|cffff9a2e"..part.."|r  "..(A.QuestName and A.QuestName(q) or q.name))
        title:SetWordWrap(false)
        local rule=A.PoolTexture(holder,"ARTWORK")
        rule:SetColorTexture(0.85,0.68,0.3,0.35)
        rule:SetSize(W-20,1)
        rule:SetPoint("TOPLEFT",holder,"TOPLEFT",10,y-22)
        y=y-32
        for _,slot in ipairs(q.slots) do
            local label=A.PoolText(holder,"GameFontHighlight",14,y-8,80,L[SLOT_WORDS[slot]])
            label:SetWordWrap(false)
            local before=set1[slot]
            if before then
                local name=A.PoolText(holder,"GameFontHighlightSmall",130,y-2,170,"")
                name:SetWordWrap(false)
                local sources=A.ItemDropSources and A.ItemDropSources(before) or {}
                local piece={id=before,quality=3}
                if sources[1] and sources[1].boss then piece.openBoss,piece.openArea=sources[1].boss.id,sources[1].area end
                A.RewardIcon(holder,96,y,piece,30,name)
                local where=sources[1] and (sources[1].trash and L["Trash in %s"]:format(A.AreaName(sources[1].area)) or sources[1].text) or ""
                local from=A.PoolText(holder,"GameFontDisableSmall",130,y-16,170,where)
                from:SetWordWrap(false)
            end
            local arrow=A.PoolTexture(holder,"ARTWORK")
            arrow:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")
            arrow:SetSize(16,16)
            arrow:SetPoint("TOPLEFT",holder,"TOPLEFT",308,y-7)
            local ox=332
            local list=options[slot] or {}
            for _,id in ipairs(list) do
                A.RewardIcon(holder,ox,y,{id=id,quality=3},30)
                ox=ox+36
            end
            if #list==0 then
                local wait=A.PoolText(holder,"GameFontDisableSmall",ox,y-9,W-ox-10,loading and L["Loading..."] or "")
                wait:SetWordWrap(false)
            end
            y=y-38
        end
        y=y-10
    end
    holder:SetHeight(math.max(1,-y))
    holder.mode="gear"
    holder.areaID=area.id
    holder.gearKey=key
    A.frame.empty:Hide()
end

for key,texts in pairs({
    ["Gear"]={deDE="Ausrüstung",frFR="Équipement",esES="Equipo",esMX="Equipo",itIT="Equipaggiamento",ptBR="Equipamento",ruRU="Снаряжение",koKR="장비",zhCN="装备",zhTW="裝備"},
    ["Loading..."]={deDE="Wird geladen...",frFR="Chargement...",esES="Cargando...",esMX="Cargando...",itIT="Caricamento...",ptBR="Carregando...",ruRU="Загрузка...",koKR="불러오는 중...",zhCN="正在加载……",zhTW="正在載入……"},
}) do
    for locale,text in pairs(texts) do
        A.locales[locale]=A.locales[locale] or {}
        A.locales[locale][key]=A.locales[locale][key] or text
    end
end
