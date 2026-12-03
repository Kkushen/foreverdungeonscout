local _, A = ...
local L = A.L

-- Preparation count stays full during the run and turn-ins; color describes the phase.
function A.DungeonProgress(area)
    local steps,mainIDs={},{}
    local allObjectives,allTurnedIn=true,true
    local mainCount=0
    for _,q in ipairs(area.quests or {}) do
        if A.Eligible(q) and not q.inlineOnly then mainIDs[q.id]=true end
    end
    local function Add(key,finished)
        steps[key]=steps[key] or finished or false
    end
    local function FollowupsDone(quest)
        for _,follow in ipairs(quest.followups or {}) do
            if A.Eligible(follow) and A.FollowupRequired(follow,area) then
                if not A.QuestDone(follow.id) or not FollowupsDone(follow) then return false end
            end
        end
        return true
    end
    for _,q in ipairs(area.quests or {}) do
        -- Repeatable quests are never "done", so they do not count toward preparation.
        if A.Eligible(q) and not q.inlineOnly and not q.repeatable then
            mainCount=mainCount+1
            local turnedIn=A.QuestDone(q.id)
            local objectives=turnedIn or A.QuestReady(q.id)
            local accepted=turnedIn or objectives or A.QuestInLog(q.id)
            Add("quest:"..q.id,accepted)
            if not objectives then allObjectives=false end
            if not turnedIn or not FollowupsDone(q) then allTurnedIn=false end
            for _,step in ipairs(q.prequests or {}) do
                if A.Eligible(step) and not step.manual then
                    local key=step.id and ("quest:"..step.id) or step.itemID and ("item:"..step.itemID)
                    if key then
                        local complete=accepted or A.PrereqDone(step)
                        if step.id and mainIDs[step.id] then
                            complete=A.QuestDone(step.id) or A.QuestInLog(step.id) or A.QuestReady(step.id)
                        end
                        Add(key,complete)
                    end
                end
            end
        end
    end
    local completed,total=0,0
    for _,finished in pairs(steps) do total=total+1 if finished then completed=completed+1 end end
    local phase="red"
    if mainCount>0 and completed==total then
        if allTurnedIn then phase="green"
        elseif allObjectives then phase="yellow" end
    end
    return completed,total,phase
end

function A.ProgressColor(phase)
    if phase=="green" then return A.C.green end
    if phase=="yellow" then return A.C.gold end
    return A.C.red
end

function A.CreateProgressBar(parent,width,height)
    local bar=CreateFrame("StatusBar",nil,parent)
    bar:SetSize(width,height)
    bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    bar:SetStatusBarColor(0.55,0.43,0.19,1)
    local bg=bar:CreateTexture(nil,"BACKGROUND")
    bg:SetAllPoints(bar)
    bg:SetColorTexture(0.16,0.15,0.13,0.9)
    bar.label=A.Text(bar,"GameFontHighlightSmall",0,0,width,"","CENTER")
    bar.label:ClearAllPoints()
    bar.label:SetPoint("CENTER")
    bar:EnableMouse(true)
    bar:SetScript("OnEnter",function(self)
        GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
        GameTooltip:SetText(L["Dungeon preparation"])
        GameTooltip:AddLine(L["One step for each main quest accepted and each prerequisite completed. Shared steps count once. Follow-ups do not increase the total."],1,1,1,true)
        GameTooltip:AddLine(L["Red: preparing or unfinished dungeon objectives. Yellow: objectives finished; turn-ins or follow-ups remain. Green: all turned in, including follow-ups for this dungeon."],1,1,1,true)
        GameTooltip:Show()
    end)
    bar:SetScript("OnLeave",function() GameTooltip:Hide() end)
    function bar:Update(area,completed,total,phase)
        if not total then completed,total,phase=A.DungeonProgress(area) end
        self:SetMinMaxValues(0,math.max(1,total))
        self:SetValue(completed)
        if phase=="green" then self:SetStatusBarColor(0.34,0.78,0.48,1)
        elseif phase=="yellow" then self:SetStatusBarColor(1,0.82,0.25,1)
        else self:SetStatusBarColor(0.82,0.32,0.28,1) end
        self.label:SetText(total>0 and (A.ProgressColor(phase)..L["%d/%d prepared"]:format(completed,total).."|r") or L["No tracked quest steps"])
    end
    return bar
end
