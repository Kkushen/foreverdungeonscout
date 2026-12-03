local _, A = ...

-- Client-first text. The guide data keeps English names only as a fallback:
-- the game client knows the current name in the player's language.
-- Server-side facts (givers, coordinates, drops) still come from the guide data.
-- Client text is used when it is in the chosen addon language (see Locale.lua).

local questRequested={}
local npcCache={}

function A.IsEnglishClient() return A.ClientLocale()=="enUS" end

local function ClientQuestTitle(id)
    if not id then return nil end
    if C_QuestLog and C_QuestLog.GetTitleForQuestID then
        local ok,title=pcall(C_QuestLog.GetTitleForQuestID,id)
        if ok and A.PlainText(title) and title~="" then return title end
    end
    if QuestUtils_GetQuestName then
        local ok,title=pcall(QuestUtils_GetQuestName,id)
        if ok and A.PlainText(title) and title~="" then return title end
    end
    if not questRequested[id] and C_QuestLog and C_QuestLog.RequestLoadQuestByID then
        questRequested[id]=true
        pcall(C_QuestLog.RequestLoadQuestByID,id)
    end
end

-- Server check. Every quest whose title the guide asks the server for comes back with
-- QUEST_DATA_LOAD_RESULT: success, or "no such quest" when Forever removed it. Removed
-- quests are hidden (A.Eligible). Guards against hiding a real quest: nothing is hidden
-- until the server has confirmed at least 10 quests this session, nothing is hidden when
-- more than a quarter of the answers are failures (server not answering properly), and a
-- quest you hold or have completed is never hidden. /fds removed lists what is hidden.
local verdict,confirmed,failed={},0,0
local function Trusted() return confirmed>=10 and failed<=confirmed*0.25 end
function A.QuestCheckResult(id,success)
    if issecretvalue and (issecretvalue(id) or issecretvalue(success)) then return false end
    if type(id)~="number" or not questRequested[id] or type(success)~="boolean" then return false end
    local before=Trusted()
    if verdict[id]==true then confirmed=confirmed-1 elseif verdict[id]==false then failed=failed-1 end
    verdict[id]=success
    if success then confirmed=confirmed+1 else failed=failed+1 end
    -- true when the set of hidden quests may have changed and open views must be rebuilt
    return failed>0 and (not success or before~=Trusted())
end
function A.QuestRemoved(id)
    if verdict[id]~=false or not Trusted() then return false end
    return not (A.QuestInLog(id) or A.QuestDone(id))
end
function A.RemovedQuests()
    local list={}
    for id,known in pairs(verdict) do if known==false then list[#list+1]=id end end
    table.sort(list)
    return list,Trusted(),confirmed
end

-- Guide names such as "Hidden Enemies · return to Neeru" keep their step suffix
-- (translated through the guide-text table).
function A.QuestName(q)
    if not q then return "" end
    local fallback=q.name or ""
    if not q.id or q.manual then return A.GuideText(fallback) end
    local title=A.UseClientNames() and ClientQuestTitle(q.id)
    local suffix=fallback:match("^[^·]-%s(·%s.+)$") or fallback:match("^[^:]-(:%s.+)$")
    if not title then
        if suffix and A.UILanguage()~="enUS" then return (fallback:sub(1,#fallback-#suffix):gsub("%s+$",""))..(suffix:sub(1,1)==":" and "" or " ")..A.GuideText(suffix) end
        return fallback
    end
    if suffix then return title..(suffix:sub(1,1)==":" and "" or " ")..A.GuideText(suffix) end
    return title
end

-- Guide text (route, prep notes, step names) in the addon language. Translations
-- may contain tokens the game fills in with its own names:
-- {q:ID:fallback} quest title, {z:uiMapID:fallback} zone, {d:areaId} dungeon.
local function ZoneName(id,fallback)
    if A.UseClientNames() and C_Map and C_Map.GetMapInfo then
        local ok,info=pcall(C_Map.GetMapInfo,tonumber(id))
        if ok and info and A.PlainText(info.name) and info.name~="" then return info.name end
    end
    return fallback
end
local function DungeonName(id)
    for _,area in ipairs(A.data.areas) do if area.id==id then return A.AreaName(area) end end
    return id
end
function A.GuideText(text)
    if type(text)~="string" or text=="" then return text or "" end
    local tables=A.data.text
    local translated=tables and tables[A.UILanguage()] and tables[A.UILanguage()][text] or text
    if translated:find("{",1,true) then
        translated=translated:gsub("{q:(%d+):([^}]*)}",function(id,fallback) return A.QuestName({id=tonumber(id),name=fallback}) end)
        translated=translated:gsub("{z:(%d+):([^}]*)}",ZoneName)
        translated=translated:gsub("{d:([%w%-]+)}",DungeonName)
    end
    return translated
end

-- Tooltip text can come back as a "secret" value (restricted while in combat or an
-- instance): such values must not be compared or parsed, so they count as unknown.
function A.PlainText(value)
    if issecretvalue and issecretvalue(value) then return nil end
    if type(value)~="string" then return nil end
    return value
end

local function TooltipLines(link)
    if not (C_TooltipInfo and C_TooltipInfo.GetHyperlink) then return nil end
    local ok,data=pcall(C_TooltipInfo.GetHyperlink,link)
    if ok and data and type(data.lines)=="table" and #data.lines>0 then return data.lines end
end

-- Objective text: the client's quest tooltip (localized) for non-English clients,
-- otherwise the guide's curated English objective.
function A.QuestObjective(q)
    local fallback=q.objective or ""
    if not q.id or q.manual or A.IsEnglishClient() or not A.UseClientNames() then return fallback end
    local lines=TooltipLines("quest:"..q.id)
    if not lines then return fallback end
    for i=2,#lines do
        local text=A.PlainText(lines[i].leftText)
        if text and #text>12 and not text:find("%d+%s*$") then return text end
    end
    return fallback
end

-- Creature name and level from the client's unit tooltip, cached once known.
local npcMiss={}
local function NpcInfo(id)
    if type(id)~="number" then return nil end
    local cached=npcCache[id]
    if cached then return cached end
    -- Not loaded yet: ask again in 30 seconds, not on every redraw.
    local now=GetTime and GetTime() or 0
    if npcMiss[id] and now-npcMiss[id]<30 then return nil end
    local lines=TooltipLines("unit:Creature-0-0-0-0-"..id.."-0000000000")
    local name=lines and lines[1] and A.PlainText(lines[1].leftText)
    if not name or name=="" or name==RETRIEVING_DATA or name==UNKNOWN then npcMiss[id]=now return nil end
    local info={name=name}
    local levelWord=LEVEL or "Level"
    for i=2,math.min(#lines,4) do
        local text=A.PlainText(lines[i].leftText) or ""
        if text:find(levelWord,1,true) then
            -- A hyperlink tooltip has no real unit behind it and often shows "??";
            -- only a real number overrides the guide level.
            info.level=tonumber(text:match("(%d+)"))
            break
        end
    end
    npcCache[id]=info
    return info
end

function A.NpcName(id,fallback)
    if not A.UseClientNames() then return fallback end
    local info=NpcInfo(id)
    return info and info.name or fallback
end

function A.BossName(boss)
    return A.NpcName(boss.id,boss.name) or boss.name or ""
end

-- The live client level wins; then a level seen on the boss itself; guide levels last.
function A.BossLevel(boss)
    local info=NpcInfo(boss.id)
    if info and info.level then return info.level end
    local seen=A.db and A.db.bossLevels and A.db.bossLevels[boss.id]
    if seen then return seen end
    if type(boss.level)=="number" then return boss.level end
end

-- Boss portraits for bosses the guide has no display ID for (the newer Forever dungeons).
-- A hidden model frame turns a creature ID into its display ID once the client knows the
-- creature; targeting or mousing over a boss teaches it as well. Learned IDs are kept for
-- the account (FiveeverDungeonGuideDB.account.bossDisplays).
local displayModel
local function DisplayFromModel(setup)
    if displayModel==false or not CreateFrame then return nil end
    if not displayModel then
        local ok,model=pcall(CreateFrame,"PlayerModel",nil,UIParent)
        if not (ok and model and model.GetDisplayInfo and model.SetCreature) then displayModel=false return nil end
        model:SetSize(4,4)
        model:SetPoint("TOPLEFT",UIParent,"TOPLEFT",-100,100)
        model:SetAlpha(0)
        displayModel=model
    end
    local ok,id=pcall(function()
        displayModel:ClearModel()
        setup(displayModel)
        return displayModel:GetDisplayInfo()
    end)
    if not ok or (issecretvalue and issecretvalue(id)) or type(id)~="number" or id<=0 then return nil end
    return id
end
local function DisplayStore(create)
    local account=FiveeverDungeonGuideDB and FiveeverDungeonGuideDB.account
    if not account then return nil end
    if create then account.bossDisplays=account.bossDisplays or {} end
    return account.bossDisplays
end
local displayMiss={}
function A.BossDisplayID(boss)
    if not boss or boss.id=="all" or boss.icon or boss.iconItem then return nil end
    if boss.displayId then return boss.displayId end
    -- Chests, a safe and events have an object ID, not a creature ID: no model lookup.
    if A.OBJECT_ICONS and A.OBJECT_ICONS[boss.id] then return nil end
    local store=DisplayStore()
    if store and store[boss.id] then return store[boss.id] end
    -- Not known yet: ask the model frame, at most every 30 seconds per boss.
    if type(boss.id)=="number" then
        local now=GetTime and GetTime() or 0
        if displayMiss[boss.id] and now-displayMiss[boss.id]<30 then return nil end
        local id=DisplayFromModel(function(model) model:SetCreature(boss.id) end)
        if id then DisplayStore(true)[boss.id]=id return id end
        displayMiss[boss.id]=now
    end
end

-- Boss levels the game's data does not list are learned when you mouse over, target or see
-- the nameplate of the boss (saved for the account). Skull-level bosses stay unknown.
local bossIDs,bossNames
local function LearnLevel(unit)
    if not (A.db and UnitExists and UnitExists(unit)) then return end
    if not bossIDs then
        bossIDs,bossNames={},{}
        for _,area in ipairs(A.data.areas or {}) do
            for _,boss in ipairs(area.bosses or {}) do
                if type(boss.id)=="number" then bossIDs[boss.id]=boss
                elseif type(boss.id)=="string" and boss.id~="all" then
                    -- Bosses without a known creature ID are recognised by name.
                    bossNames[(boss.name:match("^(.-)%s*·") or boss.name):lower()]=boss
                end
            end
        end
    end
    local guid=A.PlainText(UnitGUID(unit))
    local id=guid and tonumber(guid:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)"))
    local boss=id and bossIDs[id]
    if not boss then
        local name=A.PlainText(UnitName(unit))
        boss=name and bossNames[name:lower()]
    end
    if not boss then return end
    local changed=false
    if not A.BossDisplayID(boss) then
        local display=DisplayFromModel(function(model) model:SetUnit(unit) end)
        if display then DisplayStore(true)[boss.id]=display changed=true end
    end
    local level=UnitLevel(unit)
    if type(level)=="number" and level>=1 then
        A.db.bossLevels=A.db.bossLevels or {}
        if A.db.bossLevels[boss.id]~=level then A.db.bossLevels[boss.id]=level changed=true end
    end
    if changed and A.frame and A.frame:IsShown() and A.view=="bosses" then A.frame.questChild.mode=nil A.Refresh() end
end
local levelWatcher=CreateFrame("Frame")
for _,event in ipairs({"UPDATE_MOUSEOVER_UNIT","PLAYER_TARGET_CHANGED","PLAYER_ENTERING_WORLD"}) do pcall(levelWatcher.RegisterEvent,levelWatcher,event) end
levelWatcher:SetScript("OnEvent",function(self,event,unit)
    if event=="PLAYER_ENTERING_WORLD" then
        -- Nameplates come and go all the time in cities; only watch them inside instances.
        local inside=IsInInstance and IsInInstance()
        if inside then pcall(self.RegisterEvent,self,"NAME_PLATE_UNIT_ADDED") else pcall(self.UnregisterEvent,self,"NAME_PLATE_UNIT_ADDED") end
        return
    end
    pcall(LearnLevel,event=="UPDATE_MOUSEOVER_UNIT" and "mouseover" or event=="PLAYER_TARGET_CHANGED" and "target" or unit)
end)

-- Dungeon names: curated English names stay; other languages use the dungeon browser.
function A.AreaName(area)
    if A.IsEnglishClient() or not A.UseClientNames() or not A.browserDungeons then return area.name end
    for _,record in ipairs(A.browserDungeons[area.id] or {}) do
        if record.lfg and GetLFGDungeonInfo then
            local ok,name=pcall(GetLFGDungeonInfo,record.lfg)
            if ok and A.PlainText(name) and name~="" then return name end
        end
    end
    return area.name
end

-- "Silverpine Forest · above Pyrewood Village": localize the zone part from the entrance map.
function A.ZoneLine(area)
    local zone=area.zone or ""
    if A.IsEnglishClient() or not A.UseClientNames() or not area.entrance or not (C_Map and C_Map.GetMapInfo) then return zone end
    local ok,info=pcall(C_Map.GetMapInfo,area.entrance[1])
    if not ok or not info or not A.PlainText(info.name) or info.name=="" then return zone end
    local detail=zone:match("·%s*(.+)$")
    return detail and (info.name.." · "..detail) or info.name
end
