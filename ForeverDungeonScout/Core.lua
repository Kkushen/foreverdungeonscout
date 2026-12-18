local _, A = ...
local L = A.L

-- Items the guide reacts to: alert items and items that count as a pre-quest step.
local watched
local function WatchedItems()
    if watched then return watched end
    watched={}
    local function Walk(list,depth)
        for _,q in ipairs(list or {}) do
            if type(q.itemID)=="number" then watched[q.itemID]=true end
            if depth<4 then Walk(q.prequests,depth+1) Walk(q.followups,depth+1) end
        end
    end
    for _,area in ipairs(A.data.areas or {}) do Walk(area.quests,1) end
    for _,notice in ipairs(A.data.alerts or {}) do if notice.id then watched[notice.id]=true end end
    return watched
end

function A.ScanBags(initial)
    local current={}
    local maxBag=NUM_BAG_SLOTS or 4
    for bag=0,maxBag do
        local count
        if C_Container and C_Container.GetContainerNumSlots then count=C_Container.GetContainerNumSlots(bag)
        elseif GetContainerNumSlots then count=GetContainerNumSlots(bag) end
        for slot=1,(count or 0) do
            local id
            if C_Container and C_Container.GetContainerItemID then id=C_Container.GetContainerItemID(bag,slot)
            elseif GetContainerItemID then id=GetContainerItemID(bag,slot) end
            if id then current[id]=true end
        end
    end
    if not initial then
        for _, notice in ipairs(A.data.alerts or {}) do
            if current[notice.id] and not A.lastBagItems[notice.id] then
                A.Say(notice.name..": "..notice.message)
                if UIErrorsFrame then UIErrorsFrame:AddMessage("FDS: "..notice.name,1,0.82,0.25) end
            end
        end
    end
    -- Bags change on every loot; the guide only cares when a watched item comes or goes.
    local changed=initial
    if not changed then
        for id in pairs(WatchedItems()) do
            if (current[id] or false)~=(A.lastBagItems[id] or false) then changed=true break end
        end
    end
    A.lastBagItems=current
    if not changed then return end
    if not initial and A.frame and A.frame:IsShown() then A.QueueRefresh() -- redraws the tracker too
    elseif A.RefreshTracker then A.WithQuestSnapshot(A.RefreshTracker) end
end

-- Per-character data is keyed by the character GUID: several characters can share a
-- name on one realm list (copied characters), and realm:name keys made them share progress.
-- An old realm:name entry is claimed by the first character that logs in with it; later
-- characters with the same name only inherit its window and tracker settings.
local SHARED_SETTINGS={"scale","minimap","minimapAngle","minimapButtonMode","nativeNavigation","language","controller",
    "trackerX","trackerY","trackerScale","trackerLocked","trackerTransparent","trackerCollapsed","topHeight","bossTopHeight","lootCategory","classLootOnly","lootRole","lootSub"}
function A.CharacterDB(characters)
    local name=UnitName("player") or "Unknown"
    local realm=GetRealmName and GetRealmName() or "Realm"
    local guid=UnitGUID and UnitGUID("player")
    local legacyKey=realm..":"..name
    local key=guid and guid~="" and guid or legacyKey
    local db=characters[key]
    if not db then
        db={}
        local legacy=key~=legacyKey and characters[legacyKey]
        if type(legacy)=="table" then
            if not legacy.claimedBy then
                for field,value in pairs(legacy) do db[field]=value end
                legacy.claimedBy=key
                characters[legacyKey]={claimedBy=key}
            else
                for _,field in ipairs(SHARED_SETTINGS) do
                    local value=characters[legacy.claimedBy] and characters[legacy.claimedBy][field]
                    if type(value)=="table" then local copy={} for k,v in pairs(value) do copy[k]=v end value=copy end
                    db[field]=value
                end
            end
        end
        characters[key]=db
    end
    A.charKey=key
    db.charName=name
    db.charRealm=realm
    db.claimedBy=nil
    return db
end

-- Account-wide settings: theme, language, minimap button and the quest tracker's
-- background and position are the same on every character. They live in
-- FiveeverDungeonGuideDB.account; the character table forwards those keys there, so
-- the rest of the addon keeps reading and writing A.db.<key>. On first use the
-- current character's values become the account values.
A.ACCOUNT_SETTINGS={language=true,minimap=true,minimapAngle=true,minimapButtonMode=true,compartmentMigrated=true,minimapShownAgain=true,
    trackerTransparent=true,trackerX=true,trackerY=true,trackerScale=true,trackerLocked=true,bossLevels=true}
function A.UseAccountSettings(db,account)
    for key in pairs(A.ACCOUNT_SETTINGS) do
        local own=rawget(db,key)
        if own~=nil then
            if account[key]==nil then account[key]=own end
            rawset(db,key,nil)
        end
    end
    return setmetatable(db,{
        __index=function(_,key) if A.ACCOUNT_SETTINGS[key] then return account[key] end end,
        __newindex=function(t,key,value) if A.ACCOUNT_SETTINGS[key] then account[key]=value else rawset(t,key,value) end end,
    })
end

SLASH_FIVEEVERGUIDE1="/fds"
SLASH_FIVEEVERGUIDE3="/5ever"
SLASH_FIVEEVERGUIDE2="/fiveever"
SlashCmdList.FIVEEVERGUIDE=function(message)
    if not A.frame then return end
    local search=(message or ""):lower():gsub("^%s+",""):gsub("%s+$","")
    if search=="nav" then FiveeverGuideTrackerNav() return end
    if search=="new" or search=="newrun" or search=="new run" then if A.MeterNewRun then A.MeterNewRun() end return end
    if search=="removed" then
        local list,trusted,confirmed=A.RemovedQuests()
        local names={}
        local function Walk(quests,depth)
            for _,q in ipairs(quests or {}) do
                if q.id and q.name and not names[q.id] then names[q.id]=q.name end
                if depth<4 then Walk(q.prequests,depth+1) Walk(q.followups,depth+1) end
            end
        end
        for _,area in ipairs(A.data.areas) do Walk(area.quests,1) end
        for _,id in ipairs(list) do A.Say(id.." "..(names[id] or "?")) end
        A.Say(("Server check: %d quests confirmed, %d not known to the server%s."):format(confirmed,#list,(#list>0 and not trusted) and " (not hidden: too few confirmations or too many failures)" or ""))
        return
    end
    if search=="id" or search=="instance" then
        if A.StatsInstanceInfo then A.StatsInstanceInfo() end
        return
    end
    if search=="demo" or search=="meter" then
        if A.TrackerDemo then A.TrackerDemo() end
        return
    end
    if search=="pins clear" then
        A.db.mapSpots=nil
        A.Say("Map spots cleared.")
        return
    end
    if search=="pins" then
        A.mapCoords=not A.mapCoords
        A.Say(A.mapCoords and "Shift-click the dungeon map to print a spot." or "Map spots off.")
        return
    end
    if search=="testaqua" then
        if A.PlayAquamarineSound then A.PlayAquamarineSound() end
        return
    end
    if search=="testreal" then
        if A.TestRealReminder then A.TestRealReminder() end
        return
    end
    if search=="maptest" then
        if A.MapTileReport then A.MapTileReport() end
        return
    end
    if search=="stats" then
        if not A.frame:IsShown() then A.ToggleGuide() end
        A.frame:ShowSection("stats")
        return
    end
    if search=="tracker" then
        A.db.trackerHidden=not A.db.trackerHidden
        A.RefreshTracker()
        if not A.TrackerArea() then A.Say(L["Tick \"Show in quest tracker\" on a dungeon to see its quests here."]) end
        return
    end
    if search~="" then
        local found
        for _,area in ipairs(A.data.areas) do
            if area.name:lower():find(search,1,true) or A.AreaName(area):lower():find(search,1,true) or area.id==search then found=area break end
        end
        if not A.frame:IsShown() then A.ToggleGuide() end
        if found then
            local section=A.SectionForArea(found)
            if section=="elites" then A.db.eliteSelected=found.id else A.db.dungeonSelected=found.id end
            A.selected=found.id A.db.selected=found.id
            A.frame:ShowSection(section)
            A.SelectArea(found)
        else
            A.frame:ShowSection("dungeons")
            A.frame.searchBox:SetText(search)
        end
    else
        A.ToggleGuide()
    end
    local edit=ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow()
    if edit and ChatEdit_DeactivateChat then ChatEdit_DeactivateChat(edit) end
end

-- Quest-log and item events arrive in bursts; one refresh per burst is enough.
local refreshQueued=false
function A.QueueRefresh()
    if not (C_Timer and C_Timer.After) then A.Refresh() return end
    if refreshQueued then return end
    refreshQueued=true
    C_Timer.After(0.25,function() refreshQueued=false A.Refresh() end)
end

-- What the addon shows of the quest log: which quests are in it and which are ready to turn in.
-- The game sends QUEST_LOG_UPDATE for every kill or item counted; most change neither, and
-- then nothing is redrawn.
local lastLog
local function QuestLogSignature()
    local parts={}
    if C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetInfo then
        for index=1,C_QuestLog.GetNumQuestLogEntries() or 0 do
            local info=C_QuestLog.GetInfo(index)
            if info and not info.isHeader and info.questID then
                local ready=C_QuestLog.ReadyForTurnIn and C_QuestLog.ReadyForTurnIn(info.questID)
                parts[#parts+1]=info.questID..(ready and "+" or "")
            end
        end
    elseif GetNumQuestLogEntries and GetQuestLogTitle then
        for index=1,(GetNumQuestLogEntries()) or 0 do
            local _,_,_,isHeader,_,isComplete,_,questID=GetQuestLogTitle(index)
            if not isHeader and questID then parts[#parts+1]=questID..(isComplete==1 and "+" or "") end
        end
    else
        return nil
    end
    table.sort(parts)
    return table.concat(parts,",")
end

A.eventFrame=CreateFrame("Frame")
A.eventFrame:RegisterEvent("PLAYER_LOGIN")
A.eventFrame:RegisterEvent("QUEST_LOG_UPDATE")
A.eventFrame:RegisterEvent("QUEST_TURNED_IN")
A.eventFrame:RegisterEvent("QUEST_ACCEPTED")
A.eventFrame:RegisterEvent("QUEST_REMOVED")
A.eventFrame:RegisterEvent("PLAYER_LEVEL_UP")
A.eventFrame:RegisterEvent("BAG_UPDATE_DELAYED")
A.eventFrame:RegisterEvent("GET_ITEM_INFO_RECEIVED")
A.eventFrame:RegisterEvent("MODIFIER_STATE_CHANGED")
A.eventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
-- Quest titles arrive asynchronously after C_QuestLog.RequestLoadQuestByID; not every client has the event.
pcall(A.eventFrame.RegisterEvent,A.eventFrame,"QUEST_DATA_LOAD_RESULT")
A.eventFrame:SetScript("OnEvent",function(_,event,itemID,detail)
    if event=="PLAYER_LOGIN" then
        FiveeverDungeonGuideDB=FiveeverDungeonGuideDB or {}
        FiveeverDungeonGuideDB.characters=FiveeverDungeonGuideDB.characters or {}
        FiveeverDungeonGuideDB.account=FiveeverDungeonGuideDB.account or {}
        A.db=A.CharacterDB(FiveeverDungeonGuideDB.characters)
        A.UseAccountSettings(A.db,FiveeverDungeonGuideDB.account)
        A.db.lastBlockedAction=nil
        A.db.wanted=A.db.wanted or {}
        -- One tracked dungeon: older saves could hold several.
        local keep=A.db.wanted[A.db.trackerArea or ""] and A.db.trackerArea or next(A.db.wanted)
        for id in pairs(A.db.wanted) do if id~=keep then A.db.wanted[id]=nil end end
        A.db.completed=A.db.completed or {}
        A.db.repDone=A.db.repDone or {}
        A.db.prep=A.db.prep or {}
        A.db.guideDone=A.db.guideDone or {} -- guide steps ticked off by hand
        A.db.bossSpells=nil -- data from the removed combat-log recorder
        A.db.lootCategory=nil -- the loot-type filter starts at "All loot" every session, so it can't silently hide items
        A.db.lootWeapon=nil
        A.db.lootSub=nil
        A.ApplyLanguage()
        A.DropUnusableLocales()
        if A.InitStats then A.InitStats() end
        A.selected=A.db.selected or (UnitFactionGroup("player")=="Alliance" and "new-0" or "rfc")
        A.CreateUI()
        A.CreateTracker()
        A.CreateMinimapButton()
        if A.SetupDungeonWorldMap then A.SetupDungeonWorldMap() end
        A.ScanBags(true)
        A.Say(L["loaded. Type /fds to open."])
    elseif event=="PLAYER_REGEN_ENABLED" then
        if A.OpenPendingMap then A.OpenPendingMap() end
    elseif event=="MODIFIER_STATE_CHANGED" then
        if A.RefreshItemCompare then A.RefreshItemCompare() end
    elseif event=="BAG_UPDATE_DELAYED" then
        if A.db then A.ScanBags(false) end
    elseif event=="GET_ITEM_INFO_RECEIVED" then
        for button in pairs(A.itemButtonsByID[itemID] or {}) do
            if button.itemID==itemID and button:IsShown() then A.PaintItemButton(button) end
        end
        if A.pendingLootInfo[itemID] then
            A.pendingLootInfo[itemID]=nil
            if A.db and A.LootFiltersActive() and A.view=="bosses" and A.frame and A.frame:IsShown() then
                A.frame.questChild.mode=nil
                A.QueueRefresh()
            end
            -- The Raids loot list filters too: redraw it once the late items have arrived.
            if A.db and A.LootFiltersActive() and A.frame and A.frame:IsShown() and A.frame.section=="raids" and A.RefreshRaids and not A.raidLootRefreshQueued then
                A.raidLootRefreshQueued=true
                C_Timer.After(0.3,function()
                    A.raidLootRefreshQueued=nil
                    if A.frame and A.frame:IsShown() and A.frame.section=="raids" then A.RefreshRaids() end
                end)
            end
        end
    elseif A.db then
        if event=="QUEST_LOG_UPDATE" then
            local ok,signature=pcall(QuestLogSignature)
            if ok and signature and signature==lastLog then return end
            lastLog=ok and signature or nil
        else
            lastLog=nil
        end
        if event=="PLAYER_LEVEL_UP" and type(itemID)=="number" then A.playerLevel=itemID end
        if event=="QUEST_DATA_LOAD_RESULT" and A.QuestCheckResult(itemID,detail) and A.frame and A.frame.questChild then
            A.frame.questChild.mode=nil -- a quest was hidden or shown again: rebuild the open list
        end
        A.QueueRefresh()
    end
end)
