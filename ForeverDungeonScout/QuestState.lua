local _, A = ...
local L = A.L

function A.QuestDone(id)
    if not id then return false end
    if C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted then
        local ok, done = pcall(C_QuestLog.IsQuestFlaggedCompleted, id)
        if ok and done == true then return true end
    end
    if IsQuestFlaggedCompleted then
        local ok, done = pcall(IsQuestFlaggedCompleted, id)
        if ok and done == true then return true end
    end
    return false
end

function A.QuestInLog(id)
    if C_QuestLog and C_QuestLog.GetLogIndexForQuestID then
        local ok, index = pcall(C_QuestLog.GetLogIndexForQuestID, id)
        if ok and type(index) == "number" and index > 0 then return true end
    end
    if GetQuestLogIndexByID then
        local ok, index = pcall(GetQuestLogIndexByID, id)
        if ok and type(index) == "number" and index > 0 then return true end
    end
    return false
end

function A.QuestReady(id)
    if C_QuestLog and C_QuestLog.ReadyForTurnIn then
        local ok, ready = pcall(C_QuestLog.ReadyForTurnIn, id)
        return ok and ready == true
    end
    return false
end

-- Only cache during a synchronous render; events and later calls see fresh state.
local snapshot
function A.WithQuestSnapshot(render)
    if snapshot then return render() end
    snapshot={done={},log={},ready={}}
    local ok,err=pcall(render)
    snapshot=nil
    if not ok then error(err,0) end
end
local function CachedQuestState(key,read)
    return function(id)
        if not id then return false end
        if not snapshot then return read(id) end
        local cache=snapshot[key]
        if cache[id]==nil then cache[id]=read(id) end
        return cache[id]
    end
end
A.QuestDone=CachedQuestState("done",A.QuestDone)
A.QuestInLog=CachedQuestState("log",A.QuestInLog)
A.QuestReady=CachedQuestState("ready",A.QuestReady)

-- Quests that stand in for each other: doing either counts as the step. State Secrets takes
-- the one Document Box to your faction's contact or to Rix Xizzix in Booty Bay (Alcaz Prison).
A.QUEST_ALTS={[96376]={96379},[96377]={96379},[96379]={96376,96377}}
local function WithAlts(check)
    return function(id)
        if check(id) then return true end
        for _,alt in ipairs(id and A.QUEST_ALTS[id] or {}) do
            if check(alt) then return true end
        end
        return false
    end
end
A.QuestDone=WithAlts(A.QuestDone)
A.QuestInLog=WithAlts(A.QuestInLog)
A.QuestReady=WithAlts(A.QuestReady)

function A.PrereqDone(step)
    -- A guide step has no quest behind it: it is done when the player ticked it.
    if step.manual then return step.guideKey~=nil and A.db~=nil and A.db.guideDone~=nil and A.db.guideDone[step.guideKey]==true end
    if step.acceptOnly then return A.QuestInLog(step.id) or A.QuestDone(step.id) end
    if step.itemID then
        return A.lastBagItems[step.itemID]==true or (step.completeQuest and (A.QuestInLog(step.completeQuest) or A.QuestDone(step.completeQuest)))
    end
    return A.QuestDone(step.id)
end

-- Quests that start inside the instance: an NPC or object in there, or an item that
-- drops in there. Their status says so, because "Pick up"/"Drop" alone reads like a
-- town errand. Listed here (not in Data.lua) so a data rebuild keeps them; the "Inside"
-- flag in the data counts too.
A.INSIDE_STARTS={
    -- accept from an NPC or object inside
    [5724]=true,[96395]=true,[98423]=true,[95250]=true,[6561]=true,[1200]=true,[96987]=true,
    [1144]=true,[1142]=true,[2904]=true,[2951]=true,[3523]=true,[3525]=true,[7046]=true,
    [4004]=true,[7463]=true,[5122]=true,[4982]=true,[4983]=true,[4867]=true,[4742]=true,
    -- item that drops or is looted inside
    [97288]=true,[95204]=true,[95195]=true,[92415]=true,[95189]=true,[373]=true,[6981]=true,
    [6922]=true,[95810]=true,[95664]=true,[6522]=true,[2945]=true,[3373]=true,[5262]=true,
    [5582]=true,[6564]=true,[2279]=true,[2280]=true,
}
function A.StartsInside(q)
    if not q then return false end
    if q.id and A.INSIDE_STARTS[q.id] then return true end
    for _,flag in ipairs(q.flags or {}) do if flag=="Inside" then return true end end
    return false
end
-- "Pick up" for a quest from town; inside the dungeon it is looted or accepted in there.
function A.PickupStatus(q)
    if A.StartsInside(q) then return (q.drop or q.itemID) and "Loot inside" or "Accept inside" end
    return q.drop and "Drop" or "Pick up"
end

-- A quest whose giver or turn-in only talks to you from a standing with a faction:
-- q.rep={faction=<id>,standing=<reaction 1-8>,name=<English name>}. Returns q.rep while your
-- standing is below it (or the faction is still unknown to you), else nil.
function A.RepNeeded(q)
    local need=q and q.rep
    if type(need)~="table" or not need.faction then return nil end
    local standing=A.FactionStanding and A.FactionStanding(need.faction)
    if standing and standing.reaction>=(need.standing or 4) then return nil end
    return need
end

function A.PrereqState(step)
    if step.manual then
        if A.PrereqDone(step) then return "Done",A.C.green end
        return "Guide",A.C.gray
    end
    if A.PrereqDone(step) then return "Done",A.C.green end
    if step.itemID then return "Loot here",A.C.red end
    if A.QuestReady(step.id) then return "Turn in",A.C.green end
    if A.QuestInLog(step.id) then return "In log",A.C.gold end
    if A.RepNeeded(step) then return "Rep "..(step.rep.standing or 4),A.C.red end
    return A.PickupStatus(step),A.C.red
end

function A.AllPrereqs(q)
    local result={}
    for _,step in ipairs(q.prequests or {}) do
        if A.Eligible(step) then table.insert(result,step) end
    end
    return result
end

-- How far along a chain you are: holding or having done the dungeon quest puts every lead-in
-- behind you; otherwise the last lead-in that is done, ticked or in the log.
function A.ChainReached(q,steps)
    if q.id and (A.QuestInLog(q.id) or A.QuestDone(q.id)) then return #steps+1 end
    local reached=0
    for i,step in ipairs(steps) do
        if A.PrereqDone(step) or (not step.manual and step.id and A.QuestInLog(step.id)) then reached=i end
    end
    return reached
end

function A.PendingPrereq(q)
    -- Holding or having finished the quest itself means every earlier step is behind
    -- you, even when a step's item was handed in and left the bags.
    if q.id and (A.QuestInLog(q.id) or A.QuestDone(q.id)) then return nil end
    local steps=A.AllPrereqs(q)
    local reached=A.ChainReached(q,steps)
    for i,step in ipairs(steps) do
        if step.manual then
            -- A guide step is next until it is ticked, or until a later step shows it is behind you.
            if i>reached and not A.PrereqDone(step) then return step,i,#steps,"Guide",A.C.red end
        elseif not A.PrereqDone(step) then
            local state,color=A.PrereqState(step)
            return step,i,#steps,state,color
        end
    end
end

-- Quests a race is never offered, by the race's file name ("Scourge" is Undead). Listed
-- here (not in Data.lua) so a data rebuild keeps them. Hidden for those characters, so
-- they do not count as unprepared either.
A.RACE_BLOCKED={
    [1049]={Scourge=true}, -- Compendium of the Fallen: Sage Truthseeker does not offer it to Undead
}

-- The data writes a quest's start as "Giver · Place". Shown the other way round, so the
-- first thing you read is where to go. `bright` writes the place in white (quest list).
function A.GiverLine(giver,bright)
    if not giver or giver=="" then return "" end
    local who,where=giver:match("^(.-)%s*·%s*(.+)$")
    if not who or who=="" or where=="" then return giver end
    if bright then return "|cffffffff"..where.."|r · "..who end
    return where.." · "..who
end

-- Faction, class and race are fixed for the session; read them once they are known.
local myFaction,myClass,myRace
function A.Eligible(q)
    if q.id and A.QuestRemoved(q.id) then return false end -- the server no longer has this quest
    local blocked=q.id and A.RACE_BLOCKED[q.id]
    if blocked then
        if myRace==nil then myRace=UnitRace and select(2,UnitRace("player")) or false end
        if myRace and blocked[myRace] then return false end
    end
    if not myFaction then myFaction = UnitFactionGroup("player") end
    if q.faction and q.faction ~= "Both" and q.faction ~= "Neutral" and q.faction ~= (myFaction or "") then return false end
    if q.cls and q.cls ~= "" then
        if not myClass then local _, class = UnitClass("player") myClass = class and class:upper() end
        -- One class, or several separated by commas ("PALADIN,PRIEST,SHAMAN").
        if not (","..q.cls:upper()..","):find(","..(myClass or "?")..",",1,true) then return false end
    end
    return true
end

function A.FollowupApplies(follow,area)
    return not follow.nextDungeon or (area and follow.nextDungeon==area.id)
end
-- Optional follow-ups (the rest of a chain that leads away from the dungeon, e.g. into Molten
-- Core or to a crafter) show in the chain's steps but never hold the quest or the dungeon back.
function A.FollowupRequired(follow,area)
    return not follow.optional and A.FollowupApplies(follow,area)
end

-- short: only the first letter (E, M, H; the first character in other languages), for the list.
function A.EffortLabel(q,short)
    local word,color
    if q.effort=="Low" then word,color=L["Easy"],A.C.green
    elseif q.effort=="Medium" then word,color=L["Medium"],A.C.gold
    elseif q.effort=="Long" then word,color=L["Hard"],A.C.red
    else return nil end
    if short then word=(word:match("^[%z\1-\127\194-\244][\128-\191]*") or word):upper() end
    return color..word.."|r"
end

function A.QuestStatus(q)
    if q.manual then return "Guide step",A.C.gray end
    if A.QuestDone(q.id) then
        for _, follow in ipairs(q.followups or {}) do
            if A.Eligible(follow) and A.FollowupRequired(follow) and not A.QuestDone(follow.id) then
                return A.QuestInLog(follow.id) and "Follow-up in log" or "Follow-up needed", A.C.gold
            end
        end
        return "Complete", A.C.green
    end
    if A.QuestReady(q.id) then return "Turn in", A.C.green end
    if A.QuestInLog(q.id) then return "In log", A.C.gold end
    if q.min and UnitLevel("player") < q.min then return "Level " .. q.min, A.C.red end
    local step,_,_,state,color=A.PendingPrereq(q)
    if step then return "Prereq: "..state,color end
    if A.RepNeeded(q) then return "Rep "..(q.rep.standing or 4),A.C.red end
    return A.PickupStatus(q), A.C.gray
end

function A.CurrentArea()
    local faction=UnitFactionGroup("player")
    for _, area in ipairs(A.data.areas) do
        if area.id==A.selected and (not A.AreaInSection or A.AreaInSection(area)) and
            (area.kind~="outdoor" or area.faction==faction or area.faction=="Both") then return area end
    end
    for _, area in ipairs(A.data.areas) do
        if (not A.AreaInSection or A.AreaInSection(area)) and (area.faction==faction or area.faction=="Both") then
            A.selected=area.id
            if A.db then A.db.selected=A.selected end
            return area
        end
    end
    return nil
end
