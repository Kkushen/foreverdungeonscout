local _, A = ...
-- Developer data recorder (off unless you run /fds audit on; silent): /fds audit on|off|report|clear|lfg
-- While on, it saves what the live client says about quests into
-- FiveeverDungeonGuideDB.audit: reward XP (offer, log, turn-in), the player level a
-- quest was first seen offered at, the quest's own level, and group-finder ranges.
-- It only writes to SavedVariables and prints nothing; every handler is pcall-guarded.
-- After a session, /reload (or log out) and read WTF/Account/<ACCOUNT>/SavedVariables/ForeverDungeonScout.lua.

local index
local function BuildIndex()
    index={}
    local function add(q,area)
        if type(q)=="table" and type(q.id)=="number" and not index[q.id] then index[q.id]={q=q,area=area.id} end
    end
    for _,area in ipairs(A.data and A.data.areas or {}) do
        for _,q in ipairs(area.quests or {}) do
            add(q,area)
            for _,f in ipairs(q.followups or {}) do add(f,area) end
            for _,p in ipairs(q.prequests or {}) do add(p,area) end
        end
    end
end

local function Store()
    FiveeverDungeonGuideDB=FiveeverDungeonGuideDB or {}
    local s=FiveeverDungeonGuideDB.audit or {}
    FiveeverDungeonGuideDB.audit=s
    s.quests=s.quests or {}
    return s
end

local function Enabled()
    local s=FiveeverDungeonGuideDB and FiveeverDungeonGuideDB.audit
    return s~=nil and s.on==true
end

local function Record(id,field,value,extra)
    if type(id)~="number" or id<=0 then return end
    if not index then BuildIndex() end
    local s=Store()
    local r=s.quests[id] or {}
    s.quests[id]=r
    local level=UnitLevel("player")
    r.known=index[id] and index[id].area or false
    if index[id] then r.dataMin=index[id].q.min r.dataXP=index[id].q.baseXP end
    if field=="seenAt" then
        if not r.seenAt or level<r.seenAt then r.seenAt=level end
    elseif value~=nil then
        r[field]=value
        r[field.."Lvl"]=level -- XP shrinks once you outlevel a quest, so keep the level it was read at
    end
    for k,v in pairs(extra or {}) do r[k]=v end
    if not s.build and GetBuildInfo then local v,b=GetBuildInfo() s.build=tostring(v).."."..tostring(b) end
end


-- Where the player stands: uiMapID and x/y in percent (nil inside instances without a map).
local function Pos()
    if not (C_Map and C_Map.GetBestMapForUnit) then return end
    local map=C_Map.GetBestMapForUnit("player")
    local p=map and C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(map,"player")
    if not p then return map end
    local x,y=p:GetXY()
    return map,math.floor(x*1000+0.5)/10,math.floor(y*1000+0.5)/10
end
-- GUIDs can be secret values inside instances; then this returns nil instead of erroring.
local function NpcID(unit)
    local ok,id,kind=pcall(function()
        local guid=UnitGUID and UnitGUID(unit)
        if type(guid)~="string" then return end
        local k,_,_,_,_,n=strsplit("-",guid)
        if k=="Creature" or k=="Vehicle" or k=="GameObject" then return tonumber(n),k end
    end)
    if ok then return id,kind end
end
local function InstanceName()
    local inInst=IsInInstance and IsInInstance()
    if not inInst then return end
    local name,_,_,_,_,_,_,mapID=GetInstanceInfo()
    return name,mapID
end
local lastOutside
local function ScanLog()
    if not (C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetInfo) then return end
    for i=1,C_QuestLog.GetNumQuestLogEntries() or 0 do
        local info=C_QuestLog.GetInfo(i)
        if info and not info.isHeader and info.questID then
            local xp=GetQuestLogRewardXP and GetQuestLogRewardXP(info.questID)
            Record(info.questID,"logXP",xp,{name=info.title,qLevel=info.level})
        end
    end
end

local function ScanGossip()
    if C_GossipInfo and C_GossipInfo.GetAvailableQuests then
        for _,q in ipairs(C_GossipInfo.GetAvailableQuests() or {}) do
            Record(q.questID,"seenAt",nil,{name=q.title,qLevel=q.questLevel,npc=UnitName("npc")})
        end
    end
end

local function ScanLFG()
    if not (C_LFGList and C_LFGList.GetActivityInfoTable and A.browserDungeons) then return end
    local s=Store()
    s.lfg={}
    for id,records in pairs(A.browserDungeons) do
        for _,rec in ipairs(records) do
            local ok,info=pcall(C_LFGList.GetActivityInfoTable,rec.activity)
            if ok and info then
                s.lfg[rec.activity]={area=id,name=info.fullName,min=info.minLevel,max=info.maxLevelSuggestion,snapMin=rec.min,snapMax=rec.max}
            end
        end
    end
end

local throttle=0
local lootedOnce={} -- corpses and chests already counted this session; re-opening one adds nothing
local f=CreateFrame("Frame")
-- The recorder is a developer tool: its events and its position ticker only exist while it
-- is on (checked at login, and when /fds audit on|off is typed).
local AUDIT_EVENTS={"PLAYER_ENTERING_WORLD","ENCOUNTER_END","LOOT_OPENED","PLAYER_TARGET_CHANGED","QUEST_DETAIL","QUEST_COMPLETE","QUEST_LOG_UPDATE","GOSSIP_SHOW","QUEST_GREETING","QUEST_TURNED_IN"}
local listening,ticker=false,nil
local StartTicker
local function SetListening(on)
    on=on and true or false
    if on==listening then return end
    listening=on
    for _,e in ipairs(AUDIT_EVENTS) do
        if on then pcall(f.RegisterEvent,f,e) else pcall(f.UnregisterEvent,f,e) end
    end
    if on then StartTicker() elseif ticker then ticker:Cancel() ticker=nil end
end
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent",function(_,event,a1,a2,...)
    if event=="PLAYER_LOGIN" then SetListening(Enabled()) end
    if not Enabled() then return end
    local rest={...}
    pcall(function(...)
        if event=="PLAYER_LOGIN" then
            if C_Timer and C_Timer.After then C_Timer.After(10,function() pcall(ScanLFG) pcall(ScanLog) end) end
        elseif event=="QUEST_DETAIL" then
            local id=GetQuestID and GetQuestID()
            local map,x,y=Pos()
            Record(id,"seenAt")
            Record(id,"offerXP",GetRewardXP and GetRewardXP(),{name=GetTitleText and GetTitleText(),npc=UnitName("npc"),npcID=NpcID("npc"),giverMap=map,giverX=x,giverY=y,inside=InstanceName()})
        elseif event=="QUEST_COMPLETE" then
            local map,x,y=Pos()
            Record(GetQuestID and GetQuestID(),"turninXP",GetRewardXP and GetRewardXP(),{turninNpc=UnitName("npc"),turninNpcID=NpcID("npc"),turninMap=map,turninX=x,turninY=y})
        elseif event=="PLAYER_ENTERING_WORLD" then
            local inst,mapID=InstanceName()
            if inst then
                local st=Store(); st.instances=st.instances or {}
                local r=st.instances[inst] or {}; st.instances[inst]=r
                r.instanceMapId=mapID
                if lastOutside then r.entrance=lastOutside end
            end
        elseif event=="ENCOUNTER_END" then
            local inst=InstanceName()
            if inst and a2 then
                local st=Store(); st.instances=st.instances or {}
                local r=st.instances[inst] or {}; st.instances[inst]=r
                r.encounters=r.encounters or {}
                local found
                for _,e in ipairs(r.encounters) do if e.id==a1 then found=e end end
                if not found then found={id=a1,name=a2} table.insert(r.encounters,found) end
                found.kills=(found.kills or 0)+(select(3,...)==1 and 1 or 0)
            end
        elseif event=="PLAYER_TARGET_CHANGED" then
            local inst=InstanceName()
            if inst and UnitExists("target") and not UnitIsPlayer("target") then
                local id=NpcID("target")
                local okc,class=pcall(UnitClassification,"target")
                if not okc then class=nil end
                if id and class and class~="normal" and class~="trivial" and class~="minus" then
                    local st=Store(); st.npcs=st.npcs or {}
                    st.npcs[id]={name=UnitName("target"),level=UnitLevel("target"),class=class,instance=inst}
                end
            end
        elseif event=="LOOT_OPENED" then
            local inst=InstanceName()
            if inst and GetNumLootItems then
                local st=Store(); st.loot=st.loot or {}
                local L=st.loot[inst] or {}; st.loot[inst]=L
                -- m.n counts looted corpses/chests of a source, so item count / n is a drop rate.
                -- (A corpse with nothing on it never opens a loot window and is not counted.)
                local fresh={}
                for slot=1,GetNumLootItems() do
                    local link=GetLootSlotLink and GetLootSlotLink(slot)
                    local item=link and tonumber(link:match("item:(%d+)"))
                    if item then
                        local guid=GetLootSourceInfo and GetLootSourceInfo(slot)
                        local src=0
                        if type(guid)=="string" then local _,_,_,_,_,id=strsplit("-",guid) src=tonumber(id) or 0 else guid=nil end
                        if not (guid and lootedOnce[guid]) then
                            local m=L[src] or {}; L[src]=m
                            m[item]=(m[item] or 0)+1
                            if guid and not fresh[guid] then fresh[guid]=true m.n=(m.n or 0)+1 end
                            if not m.name then pcall(function() if UnitExists("target") and NpcID("target")==src then m.name=UnitName("target") end end) end
                        end
                    end
                end
                for guid in pairs(fresh) do lootedOnce[guid]=true end
            end
        elseif event=="QUEST_TURNED_IN" then
            Record(a1,"gainedXP",a2)
        elseif event=="GOSSIP_SHOW" then
            ScanGossip()
        elseif event=="QUEST_GREETING" then
            for i=1,(GetNumAvailableQuests and GetNumAvailableQuests() or 0) do
                local title=GetAvailableTitle(i)
                -- no quest id here; the QUEST_DETAIL that follows a click records it
                if title then Store().greetings=Store().greetings or {} Store().greetings[title]=UnitLevel("player") end
            end
        elseif event=="QUEST_LOG_UPDATE" then
            local now=GetTime() if now-throttle<5 then return end throttle=now
            ScanLog()
        end
    end,unpack(rest))
end)

StartTicker=function()
    if ticker or not (C_Timer and C_Timer.NewTicker) then return end
    ticker=C_Timer.NewTicker(2,function()
        if not Enabled() then return end
        pcall(function()
            if IsInInstance and IsInInstance() then return end
            local map,x,y=Pos()
            if map and x then lastOutside={map,x,y} end
        end)
    end)
end

local function Report()
    if not index then BuildIndex() end
    local s=Store()
    local xpDiff,minDiff,unknown=0,0,0
    for id,r in pairs(s.quests) do
        local entry=index[id]
        if not entry then unknown=unknown+1
        else
            local live=r.offerXP or r.logXP or r.turninXP
            local lvl=r.offerXPLvl or r.logXPLvl or r.turninXPLvl
            -- only compare while the quest isn't grey/reduced (player <= quest level + 5)
            if live and entry.q.baseXP and live~=entry.q.baseXP and (not r.qLevel or (lvl or 0)<=r.qLevel+5) then
                xpDiff=xpDiff+1
                A.Say(("XP %d %s: data %d, live %d (lvl %s)"):format(id,r.name or entry.q.name or "?",entry.q.baseXP,live,tostring(lvl)))
            end
            if r.seenAt and type(entry.q.min)=="number" and r.seenAt<entry.q.min then
                minDiff=minDiff+1
                A.Say(("MIN %d %s: data %d, offered at %d"):format(id,r.name or entry.q.name or "?",entry.q.min,r.seenAt))
            end
        end
    end
    A.Say(("Audit: %d XP mismatches, %d lower min levels, %d quests not in the guide data. Saved on /reload."):format(xpDiff,minDiff,unknown))
end

local base=SlashCmdList.FIVEEVERGUIDE
SlashCmdList.FIVEEVERGUIDE=function(message)
    local cmd,arg=(message or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
    if cmd=="audit" then
        local s=Store()
        if arg=="on" then s.on=true SetListening(true) pcall(ScanLog) pcall(ScanLFG) A.Say("Data audit ON. Play normally; /fds audit report to compare, /reload to save.")
        elseif arg=="off" then s.on=false SetListening(false) A.Say("Data audit OFF.")
        elseif arg=="clear" then FiveeverDungeonGuideDB.audit={on=s.on,quests={}} A.Say("Data audit cleared.")
        elseif arg=="lfg" then pcall(ScanLFG) A.Say("Group-finder ranges saved.")
        else pcall(Report) end
        return
    end
    return base(message)
end
