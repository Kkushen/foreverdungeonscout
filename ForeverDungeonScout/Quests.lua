local _, A = ...
local L = A.L

-- Views rebuild through pools (Widgets.lua): WipeChildren releases the previous
-- rows and every A.Pool*/Acquire call reuses them, so refreshes allocate nothing
-- once each pool has warmed up.

local function Tip(owner,title,line)
    GameTooltip:SetOwner(owner,"ANCHOR_RIGHT")
    GameTooltip:SetText(title)
    if line and line~="" then GameTooltip:AddLine(line,1,1,1,true) end
    GameTooltip:Show()
end
local function HideTip() GameTooltip:Hide() end
local StepStatus -- defined below, next to the step-list helpers
local EFFORT_NAME_WIDTH=276 -- room for the name when an [E]/[M]/[H] tag follows it

local function CreateQuestRow(parent)
    local row=CreateFrame("Button",nil,parent)
    A.EnableLinks(row)
    row.shade=row:CreateTexture(nil,"BACKGROUND")
    row.shade:SetAllPoints(row)
    row.questName=A.Text(row,"GameFontHighlightSmall",7,-7,302,"")
    local face,size,flags=row.questName:GetFont()
    row.questName:SetFont(face,size+2,flags)
    row.questName:SetWordWrap(false)
    row.effort=A.Text(row,"GameFontHighlightSmall",0,0,67,"")
    row.effort:ClearAllPoints()
    row.effort:SetPoint("LEFT",row.questName,"RIGHT",5,0)
    row.effort:SetWordWrap(false)
    row.sub=A.Text(row,"GameFontHighlightSmall",7,-24,302,"")
    local subFace,subSize,subFlags=row.sub:GetFont()
    row.sub:SetFont(subFace,subSize-1,subFlags)
    row.sub:SetTextColor(0.78,0.72,0.6)
    row.sub:SetWordWrap(false)
    row.status=A.Text(row,"GameFontHighlightSmall",0,-15,64,"","RIGHT")
    return row
end

local function UpdateQuestRow(self)
    local q=self.quest
    local status,color=A.QuestStatus(q)
    self.questName:SetText((status=="Complete" and A.C.green or A.C.gold)..A.QuestName(q).."|r")
    if self.hasEffort then self.questName:SetWidth(math.min(EFFORT_NAME_WIDTH,self.questName:GetStringWidth()+1)) end
    self.sub:SetText((q.attune=="ony" and ("|cffff9a2e"..L["Onyxia attunement"].."|r  ") or "")..A.GiverLine(q.giver,true))
    self.status:SetText(color..A.StatusText(status,true).."|r")
    for _,entry in ipairs(self.stepStatuses) do
        local state,stateColor=StepStatus(entry)
        entry.font:SetText(stateColor..A.StatusText(state).."|r")
    end
end

-- What the player should do next for this quest: the first unfinished prerequisite,
-- then a pending follow-up, otherwise the quest itself.
function A.CurrentQuestStep(q,area)
    local step,index,total,state,color=A.PendingPrereq(q)
    if step then return step,index,total,A.StatusText(state),color,true end
    if A.QuestDone(q.id) then
        for _,follow in ipairs(q.followups or {}) do
            if A.Eligible(follow) and A.FollowupRequired(follow,area) and not A.QuestDone(follow.id) then
                local status,c=A.QuestStatus(follow)
                return follow,nil,nil,A.StatusText(status),c,false
            end
        end
    end
    local status,c=A.QuestStatus(q)
    return q,nil,nil,A.StatusText(status),c,false
end

-- Sort weight: open prerequisites first, then pick-ups and turn-ins, then quests
-- that need a higher level, quests already in the log (only the dungeon run left),
-- and fully completed quests at the very bottom, under a thin divider.
function A.QuestAttention(q)
    -- Quests you can repeat on every run (Free Knot!, the Gordok Ogre Suit) get their own
    -- section above the completed ones.
    if q.repeatable then return 6 end
    local status=A.QuestStatus(q)
    if status=="Complete" then return 7 end
    if status=="In log" or status=="Follow-up in log" then return 5 end
    if status:find("^Level") or status:find("^Rep ") then return 3 end
    if status:find("^Prereq") then return 1 end
    return 2
end

-- Inline icon: an atlas when the client has it, else a file.
local function InlineIcon(atlas,file,size)
    if atlas and C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas) then return ("|A:%s:%d:%d|a"):format(atlas,size,size) end
    if file then return ("|T%s:%d:%d|t"):format(file,size,size) end
    return ""
end

local function LevelColor(level)
    if level and GetQuestDifficultyColor then
        local ok,c=pcall(GetQuestDifficultyColor,level)
        if ok and c and c.r then return ("|cff%02x%02x%02x"):format(math.floor(c.r*255),math.floor(c.g*255),math.floor(c.b*255)) end
    end
    return "|cffffd100"
end

-- Who, level, XP and sharing as coloured pieces on one line instead of a grey sentence.
local function QuestFacts(q,noGiver,noLevel)
    local parts={}
    if q.manual then return "" end
    if not noGiver and q.giver and q.giver~="" then parts[#parts+1]=InlineIcon("QuestNormal","Interface\\GossipFrame\\AvailableQuestIcon",14).." |cffffffff"..A.GiverLine(q.giver).."|r" end
    if not noLevel and q.min and q.min>0 then parts[#parts+1]=LevelColor(q.min)..L["Lv. "]..q.min.."|r" end
    -- Reputation the giver or turn-in needs: green once you have it, red until then.
    if type(q.rep)=="table" and q.rep.faction then
        local standing=A.FactionStanding and A.FactionStanding(q.rep.faction)
        local name=standing and standing.name or (A.GuideText and A.GuideText(q.rep.name)) or q.rep.name or "?"
        local label=A.StandingLabel and A.StandingLabel(q.rep.standing or 4) or ""
        parts[#parts+1]=(A.RepNeeded(q) and "|cffff7777" or "|cff58c77b")..name..": "..label.."|r"
    end
    local xp=q.baseXP
    if A.QuestInLog(q.id) and GetQuestLogRewardXP then
        local ok,live=pcall(GetQuestLogRewardXP,q.id)
        if ok and type(live)=="number" and live>0 then xp=live end
    end
    if xp then parts[#parts+1]="|cffffd100"..A.FormatXP(xp).." XP|r" end
    if q.shareable==true then parts[#parts+1]="|cff58c77b"..L["Shareable"].."|r" elseif q.shareable==false then parts[#parts+1]="|cffff7777"..L["Not shareable"].."|r" end
    return table.concat(parts,noGiver and "   " or "     ")
end

local function Tip(owner,title,line)
    GameTooltip:SetOwner(owner,"ANCHOR_RIGHT")
    GameTooltip:SetText(title)
    if line and line~="" then GameTooltip:AddLine(line,1,1,1,true) end
    GameTooltip:Show()
end

-- Notes read as tips: an info icon and warm text.
local function NoteLine(row,x,y,width,text)
    local line=A.PoolText(row,"GameFontHighlightSmall",x,y,width,InlineIcon(nil,"Interface\\Common\\help-i",16).." "..text)
    line:SetTextColor(0.93,0.86,0.68)
    return y-math.max(16,line:GetStringHeight())-6
end

-- +/− toggle in Blizzard's tree style.
local function ToggleButton(row,x,y,open,label,onClick)
    local button=A.PoolFrame(row,"treeToggle","Button",nil,function(b)
        b.icon=b:CreateTexture(nil,"ARTWORK")
        b.icon:SetSize(14,14)
        b.icon:SetPoint("LEFT",b,"LEFT",0,0)
        b.text=b:CreateFontString(nil,"OVERLAY","GameFontNormal")
        b.text:SetPoint("LEFT",b.icon,"RIGHT",5,0)
        b:SetHighlightTexture("Interface\\Buttons\\UI-PlusButton-Hilight","ADD")
        local glow=b:GetHighlightTexture()
        glow:ClearAllPoints()
        glow:SetAllPoints(b.icon)
    end)
    button.icon:SetTexture(open and "Interface\\Buttons\\UI-MinusButton-Up" or "Interface\\Buttons\\UI-PlusButton-Up")
    button.text:SetText(label)
    button:SetSize(math.max(60,button.text:GetStringWidth()+24),18)
    button:SetPoint("TOPLEFT",row,"TOPLEFT",x,y)
    button:SetScript("OnClick",onClick)
    return button
end


local DONE_STATES={["Complete"]=true,["Done"]=true}
local DETAIL_INDENT=30 -- text under the open quest's heading
local STEP_TINTS={pre={0.3,0.42,0.62,0.042},final={0.7,0.58,0.3,0.045},follow={0.32,0.6,0.34,0.046}}
local WAIT_STATES={["In log"]=true,["Turn in"]=true,["Follow-up in log"]=true}
local function StateIcon(state)
    if DONE_STATES[state] then return "Interface\\RaidFrame\\ReadyCheck-Ready" end
    if WAIT_STATES[state] then return "Interface\\RaidFrame\\ReadyCheck-Waiting" end
end

-- A lead-in step is complete once it is done, or once anything after it in the chain is done
-- or in the log. Steps without a quest id ("Guide") can only be known that way.
StepStatus=function(entry)
    if entry.follow then return A.QuestStatus(entry.step) end
    if entry.quest and entry.index and entry.index<A.ChainReached(entry.quest,entry.steps) then return "Complete",A.C.green end
    local state,color=A.PrereqState(entry.step)
    if state=="Done" then return "Complete",A.C.green end
    return state,color
end

function A.QuestRow(parent,y,q,area)
    local steps=A.AllPrereqs(q)
    local follows={}
    for _,follow in ipairs(q.followups or {}) do
        if A.Eligible(follow) and A.FollowupApplies(follow,area) then table.insert(follows,follow) end
    end
    local key=area.id..":"..q.id
    local expanded=A.expandedQuests[key]==true
    local row=A.Acquire(parent,"questRow",CreateQuestRow)
    local W=math.max(550,math.floor(parent:GetWidth()-6))
    row:SetPoint("TOPLEFT",parent,"TOPLEFT",3,y)
    row.stripe=(parent.rowCount or 0)+1
    parent.rowCount=row.stripe
    A.PaintTint(row.shade,"quest",A.StripeAlpha(row.stripe,expanded,0.21))
    row.quest=q
    row.stepStatuses={}
    row.hasEffort=A.EffortLabel(q)~=nil
    row.questName:SetWidth(row.hasEffort and EFFORT_NAME_WIDTH or 302)
    row.effort:SetText(row.hasEffort and ("["..A.EffortLabel(q,true).."]") or "")
    row.status:ClearAllPoints()
    row.status:SetPoint("TOPLEFT",row,"TOPLEFT",W-86,-15)
    local marker=A.PoolTexture(row,"ARTWORK")
    marker:SetTexture(expanded and "Interface\\Buttons\\UI-MinusButton-Up" or "Interface\\Buttons\\UI-PlusButton-Up")
    marker:SetSize(14,14)
    marker:SetPoint("TOPLEFT",row,"TOPLEFT",W-16,-14)
    -- The row shows the quest's own rewards and, when the chain's best loot comes at the end
    -- (a follow-up after the dungeon), that loot too: the end rewards always get a slot.
    local rowRewards=q.rewards or {}
    local finalRewards
    for i=#follows,1,-1 do
        if follows[i].rewards and #follows[i].rewards>0 then finalRewards=follows[i].rewards break end
    end
    if finalRewards then
        local merged={}
        local room=math.max(0,5-math.min(#finalRewards,5))
        for i=1,math.min(#rowRewards,room) do merged[#merged+1]=rowRewards[i] end
        for i=1,math.min(#finalRewards,5) do merged[#merged+1]=finalRewards[i] end
        rowRewards=merged
    end
    for i,item in ipairs(rowRewards) do
        if i<=5 then A.RewardIcon(row,W-233+(i-1)*31,-7,item,28) end
    end
    -- The item that starts this quest sits in front of the rewards.
    local starter=q.drop and A.QuestStarterFor and A.QuestStarterFor(area,q)
    if starter then A.RewardIcon(row,W-233-40,-7,starter,28) end
    local height=42
    if expanded then
        -- Current step only: what to do now, where, and a map pin.
        local current,index,total,state,color,isPrereq=A.CurrentQuestStep(q,area)
        local currentName=A.QuestName(current)
        -- The step counter is orange so the next action stands out from the quest name.
        -- It counts the whole chain (lead-ins, the dungeon quest, follow-ups), like "All steps".
        local chainTotal=#steps+#follows+1
        local prefix=""
        if isPrereq then prefix=L["Step %d/%d: "]:format(index,chainTotal)
        elseif current~=q then prefix=L["Follow-up: "]
        elseif chainTotal>1 then prefix=L["Step %d/%d: "]:format(#steps+1,chainTotal) end
        local heading=(prefix~="" and ("|cffff9a2e"..prefix.."|r") or "")..currentName
        -- A guide step: the full text is the line below, so the heading only names what it is.
        if current.manual then heading=(prefix~="" and ("|cffff9a2e"..prefix.."|r") or "")..L["Guide step"] state="" end
        local band=A.PoolTexture(row,"BACKGROUND")
        band:SetPoint("TOPLEFT",row,"TOPLEFT",8,-42)
        A.PaintTint(band,"row",0.08)
        local now=A.PoolText(row,"GameFontNormal",16,-48,W-200,heading.."   "..(color or "")..(state or "").."|r")
        now:SetWordWrap(false)
        local map=current.map or A.data.starts[tostring(current.id)] or (current==q and (q.map or area.entrance)) or nil
        local entrance=map==area.entrance and current==q and not q.map and not A.data.starts[tostring(q.id)]
        -- Final quest in the log and not done yet: the next stop is the dungeon itself.
        if current==q and area.entrance and A.QuestInLog(q.id) and not A.QuestReady(q.id) then map,entrance=area.entrance,true end
        if current.manual and current.guideKey then
            -- Nothing in the game reports a guide step: the player says when it is done.
            local done=A.PoolButton(row,L["Done"],70,20)
            done:SetPoint("TOPRIGHT",row,"TOPRIGHT",-12,-44)
            done:SetScript("OnClick",function()
                A.db.guideDone[current.guideKey]=true
                parent.mode=nil
                A.Refresh()
            end)
            done:SetScript("OnEnter",function(self) Tip(self,L["Guide step"],L["The game does not tell the addon when this step is finished. Tick it when you have done it."]) end)
            done:SetScript("OnLeave",HideTip)
        elseif map then
            local title=entrance and L["Show entrance"] or ((current.itemID or current.drop) and L["Show drop on map"] or L["Show giver on map"])
            local mapButton=A.PoolMapButton(row,22,title,entrance and L["%s entrance"]:format(A.AreaName(area)) or currentName,map)
            mapButton:SetPoint("TOPRIGHT",row,"TOPRIGHT",-12,-44)
        end
        local offset=-70
        if q.attune=="ony" then
            local line=A.PoolText(row,"GameFontNormal",DETAIL_INDENT,offset,W-190-(DETAIL_INDENT-16),InlineIcon(nil,"Interface\\Icons\\INV_Misc_Head_Dragon_Black",16).." |cffff9a2e"..L["Part of the Onyxia attunement: the chain ends with the Drakefire Amulet, which you need to enter Onyxia's Lair."].."|r")
            offset=offset-math.max(16,line:GetStringHeight())-6
        end
        local objective=current==q and A.QuestObjective(q) or (current.objective or "")
        if objective~="" then
            local text=A.PoolText(row,"GameFontHighlight",DETAIL_INDENT,offset,W-190-(DETAIL_INDENT-16),A.RichText(area,objective))
            offset=offset-math.max(15,text:GetStringHeight())-6
        end
        -- Materials the quest asks for, with how many you have (bags and bank).
        if current.items and #current.items>0 then
            local x=DETAIL_INDENT
            for _,item in ipairs(current.items) do
                if x+100>W-40 then x=DETAIL_INDENT offset=offset-30 end
                A.RewardIcon(row,x,offset,item,24)
                local have=A.ItemCount and A.ItemCount(item.id,true) or 0
                local color=have>=(item.count or 1) and A.C.green or "|cffffffff"
                local count=A.PoolText(row,"GameFontHighlightSmall",x+28,offset-6,48,color..math.min(have,item.count or 1).."/"..(item.count or 1).."|r")
                count:SetWordWrap(false)
                x=x+82
            end
            offset=offset-32
        end
        local facts=QuestFacts(current)
        if facts~="" then
            local text=A.PoolText(row,"GameFontHighlightSmall",DETAIL_INDENT,offset,W-32-(DETAIL_INDENT-16),facts)
            text:SetWordWrap(false)
            offset=offset-20
        end
        if current==q and q.note and q.note~="" then offset=NoteLine(row,DETAIL_INDENT,offset,W-32-(DETAIL_INDENT-16),A.RichText(area,q.note)) end
        -- The whole chain in order: pre-quests, the dungeon quest, then its follow-ups.
        if #steps+#follows>0 then
            local chainOpen=A.expandedChains[key]==true
            ToggleButton(row,16,offset-2,chainOpen,L["All steps (%d)"]:format(#steps+#follows+1),function()
                A.expandedChains[key]=not chainOpen or nil
                parent.mode=nil
                A.Refresh()
            end)
            offset=offset-26
            if chainOpen then
                local entries={}
                for i,step in ipairs(steps) do entries[#entries+1]={step=step,kind="pre",quest=q,steps=steps,index=i,label=i..".  "..A.QuestName(step)} end
                entries[#entries+1]={step=q,kind="final",label=(area.kind=="chain" and L["Hand-in"] or area.kind=="outdoor" and L["Elite quest"] or L["Dungeon quest"])..":  "..A.QuestName(q)}
                for i,follow in ipairs(follows) do entries[#entries+1]={step=follow,kind="follow",follow=true,label=(#steps+i)..".  "..A.QuestName(follow):gsub("^Unending Torment · ","")..(follow.optional and ("  |cff999999("..L["optional"]..")|r") or "")} end
                -- The level is on the first step; later steps show one only when they need a
                -- higher level than any step before them.
                local levelShown=0
                local reached=A.ChainReached(q,steps)
                for n,entry in ipairs(entries) do
                    entry.follow=entry.kind~="pre"
                    local stepLevel=type(entry.step.min)=="number" and entry.step.min or 0
                    local showLevel=n==1 or stepLevel>levelShown
                    if stepLevel>levelShown then levelShown=stepLevel end
                    -- The step to do now: quest "!" in front and a stronger band.
                    local isNow=entry.step==current
                    local state,stateColor=StepStatus(entry)
                    local lineHeight=22
                    local objectiveText
                    if entry.kind=="final" and current~=q then
                        local text=A.QuestObjective(q)
                        if text~="" then objectiveText=text end
                    end
                    -- Faint tints: pre-quests blue, the dungeon quest gold, follow-ups green.
                    local band=A.PoolTexture(row,"BACKGROUND")
                    local tint=STEP_TINTS[entry.kind]
                    band:SetColorTexture(tint[1],tint[2],tint[3],tint[4]+(isNow and 0.09 or 0))
                    band:SetPoint("TOPLEFT",row,"TOPLEFT",26,offset+3)
                    -- A tick on finished steps, a "?" on the step you are on; the only "!" is the quest giver's.
                    local iconFile=StateIcon(state) or (isNow and "Interface\\RaidFrame\\ReadyCheck-Waiting") or nil
                    if iconFile then
                        local icon=A.PoolTexture(row,"ARTWORK")
                        icon:SetTexture(iconFile)
                        icon:SetSize(16,16)
                        icon:SetPoint("TOPLEFT",row,"TOPLEFT",32,offset)
                    end
                    local line=A.PoolText(row,entry.kind=="final" and "GameFontNormal" or "GameFontHighlight",54,offset,W-250,entry.label)
                    line:SetWordWrap(false)
                    if DONE_STATES[state] then line:SetTextColor(0.7,0.7,0.7) end
                    local status=A.PoolText(row,"GameFontHighlight",W-190,offset,130,"","RIGHT")
                    table.insert(row.stepStatuses,{font=status,step=entry.step,follow=entry.follow,quest=entry.quest,steps=entry.steps,index=entry.index})
                    local stepMap=entry.step.map or A.data.starts[tostring(entry.step.id)]
                    if entry.kind=="pre" and entry.step.manual and entry.step.guideKey and entry.index>=reached then
                        -- A guide step that is not behind you yet: a box to tick it (or untick it).
                        local step=entry.step
                        local box=A.PoolFrame(row,"guideCheck","CheckButton","UICheckButtonTemplate")
                        box:SetSize(20,20)
                        box:SetPoint("TOPLEFT",row,"TOPLEFT",W-50,offset+3)
                        box:SetChecked(A.PrereqDone(step))
                        box:SetScript("OnClick",function(self)
                            A.db.guideDone[step.guideKey]=self:GetChecked() and true or nil
                            parent.mode=nil
                            A.Refresh()
                        end)
                        box:SetScript("OnEnter",function(self) Tip(self,L["Guide step"],L["The game does not tell the addon when this step is finished. Tick it when you have done it."]) end)
                        box:SetScript("OnLeave",HideTip)
                    elseif stepMap then
                        local pin=A.PoolMapButton(row,20,L["Show on map"],A.QuestName(entry.step),stepMap)
                        pin:SetPoint("TOPLEFT",row,"TOPLEFT",W-50,offset+3)
                    end
                    -- Level, XP and shareable for every step that is a quest of its own.
                    local facts=QuestFacts(entry.step,true,not showLevel)
                    if facts~="" then
                        local text=A.PoolText(row,"GameFontHighlightSmall",54,offset-19,W-250,facts)
                        text:SetWordWrap(false)
                        lineHeight=lineHeight+16
                    end
                    if objectiveText then
                        local text=A.PoolText(row,"GameFontHighlightSmall",54,offset-lineHeight+3,W-250,objectiveText)
                        lineHeight=lineHeight+math.max(14,text:GetStringHeight())+2
                    end
                    band:SetSize(W-42,lineHeight)
                    offset=offset-lineHeight-2
                end
            end
        end
        height=-offset+4
        band:SetSize(W-16,height-44)
    end
    row:SetSize(W,height)
    row.UpdateStatus=UpdateQuestRow
    row:UpdateStatus()
    row:SetScript("OnEnter",function(self)
        GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
        GameTooltip:SetText(A.QuestName(q))
        if q.giver and q.giver~="" then GameTooltip:AddLine(A.GiverLine(q.giver),1,1,1,true) end
        if A.EffortLabel(q) then GameTooltip:AddLine(L["Effort: "]..A.EffortLabel(q),1,1,1,true) end
        GameTooltip:AddLine(expanded and L["Click to close"] or L["Click for the next step"],0.6,0.8,1)
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave",HideTip)
    row:SetScript("OnClick",function(self)
        if A.LinkJustClicked(self) then return end
        -- One quest open at a time keeps the list readable.
        local open=not expanded
        local prefix=area.id..":"
        for other in pairs(A.expandedQuests) do if other:sub(1,#prefix)==prefix then A.expandedQuests[other]=nil end end
        A.expandedQuests[key]=open or nil
        A.selectedQuest=open and q or nil
        parent.mode=nil
        A.Refresh()
    end)
    return row
end

-- Opens a quest of the current dungeon from anywhere (a quest item, a link in the prep text).
function A.OpenQuest(area,q)
    if not (area and q) then return end
    -- A raid's quest: the Raids page, Quests tab, with the quest open.
    if area.kind=="raid" and area.raid then
        local f=A.frame
        if f.section~="raids" then f:ShowSection("raids") end
        A.db.raidSelected=area.raid.id
        A.raidMode="guide"
        f.raidsPage.detailOpen=true
        f.raidsPage.viewRaid=area.raid.id
        A.raidView="quests"
        A.expandedQuests[area.id..":"..q.id]=true
        if A.RefreshRaids then A.RefreshRaids() end
        return
    end
    if A.selected~=area.id then A.SelectArea(area) end
    local prefix=area.id..":"
    for key in pairs(A.expandedQuests) do if key:sub(1,#prefix)==prefix then A.expandedQuests[key]=nil end end
    A.expandedQuests[area.id..":"..q.id]=true
    A.selectedQuest=q
    A.view="quests"
    A.frame.questChild.mode=nil
    A.Refresh()
end

function A.RefreshQuests(area)
    -- A quest chain (Tier 0.5) has its own page: numbered parts with every step spelled out.
    if area.kind=="chain" and A.RenderChain then return A.RenderChain(area) end
    local holder=A.frame.questChild
    -- Needs-attention quests first, "just run the dungeon" next, finished last.
    local ordered,keys={},{}
    for index,q in ipairs(area.quests or {}) do
        if A.Eligible(q) and not q.inlineOnly then
            local weight=A.QuestAttention(q)
            -- A quest chain keeps its own order; only finished steps move down.
            if area.kind=="chain" and weight~=7 then weight=0 end
            ordered[#ordered+1]={q=q,index=index,weight=weight}
        end
    end
    table.sort(ordered,function(a,b) if a.weight~=b.weight then return a.weight<b.weight end return a.index<b.index end)
    for n,entry in ipairs(ordered) do
        local q=entry.q
        ordered[n]=q
        keys[n]=tostring(q.id)..(entry.weight==7 and "=done" or entry.weight==6 and "=again" or "")
        -- An open quest shows its current step: rebuild the row when that step or its state changes.
        if A.expandedQuests[area.id..":"..q.id] then
            local step,_,_,state=A.CurrentQuestStep(q,area)
            keys[n]=keys[n]..">"..tostring(step.id or step.itemID or step.name)..":"..tostring(state)
            -- Material counts on the open row: rebuild when your bags change them.
            for _,item in ipairs(step.items or {}) do keys[n]=keys[n]..":"..(A.ItemCount and A.ItemCount(item.id,true) or 0) end
        end
    end
    local orderKey=table.concat(keys,",")
    if holder.mode=="quests" and holder.areaID==area.id and holder.orderKey==orderKey then
        for _,row in ipairs(holder.children or {}) do if row.UpdateStatus then row:UpdateStatus() end end
    else
        A.WipeChildren(holder)
        holder.rowCount=0
        local y=0
        local section=nil
        for n,q in ipairs(ordered) do
            -- A thin gold line with a small caption sets completed and repeatable quests apart.
            local weight=A.QuestAttention(q)
            local caption=weight==7 and L["Completed"] or weight==6 and L["Repeatable"] or nil
            if caption and section~=caption then
                section=caption
                if n>1 then
                    local width=math.max(550,math.floor(holder:GetWidth()-6))
                    local label=A.PoolText(holder,"GameFontDisableSmall",3,y-7,width,caption,"CENTER")
                    label:SetWordWrap(false)
                    local half=math.max(20,(width-label:GetStringWidth())/2-14)
                    for side=1,2 do
                        local line=A.PoolTexture(holder,"ARTWORK")
                        line:SetColorTexture(0.85,0.68,0.3,0.35)
                        line:SetSize(half,1)
                        line:SetPoint("TOPLEFT",holder,"TOPLEFT",side==1 and 3 or 3+width-half,y-13)
                    end
                    y=y-26
                end
            end
            local row=A.QuestRow(holder,y,q,area)
            y=y-row:GetHeight()-2
        end
        holder:SetHeight(math.max(1,-y))
        holder.mode="quests"
        holder.areaID=area.id
        holder.orderKey=orderKey
    end
    A.frame.empty:SetText(area.id=="deadmines" and UnitFactionGroup("player")=="Horde" and L["No Horde quest listed. Clear Deadmines for the Novice Spelunker challenge."] or L["No quests are listed for this dungeon yet."])
    A.frame.empty:SetShown(#(holder.children or {})==0)
    if A.selectedQuest and not A.Eligible(A.selectedQuest) then A.selectedQuest=nil end
end

for locale,text in pairs({deDE="Abgeschlossen",frFR="Terminées",esES="Completadas",esMX="Completadas",itIT="Completate",ptBR="Concluídas",ruRU="Завершено",koKR="완료",zhCN="已完成",zhTW="已完成"}) do
    A.locales[locale]=A.locales[locale] or {}
    A.locales[locale]["Completed"]=A.locales[locale]["Completed"] or text
end
for locale,text in pairs({deDE="Wiederholbar",frFR="Répétables",esES="Repetibles",esMX="Repetibles",itIT="Ripetibili",ptBR="Repetíveis",ruRU="Повторяемые",koKR="반복 가능",zhCN="可重复",zhTW="可重複"}) do
    A.locales[locale]=A.locales[locale] or {}
    A.locales[locale]["Repeatable"]=A.locales[locale]["Repeatable"] or text
end
for locale,text in pairs({deDE="Das Spiel meldet dem Addon nicht, wann dieser Schritt erledigt ist. Hake ihn ab, wenn du ihn gemacht hast.",frFR="Le jeu n'indique pas à l'addon quand cette étape est terminée. Cochez-la quand vous l'avez faite.",esES="El juego no indica al addon cuándo se ha terminado este paso. Márcalo cuando lo hayas hecho.",esMX="El juego no indica al addon cuándo se ha terminado este paso. Márcalo cuando lo hayas hecho.",itIT="Il gioco non dice all'addon quando questo passo è finito. Spuntalo quando l'hai fatto.",ptBR="O jogo não informa ao addon quando esta etapa termina. Marque-a quando a tiver feito.",ruRU="Игра не сообщает аддону, когда этот шаг выполнен. Отметьте его, когда сделаете.",koKR="게임은 이 단계가 끝났는지 애드온에 알려 주지 않습니다. 끝냈으면 체크하세요.",zhCN="游戏不会告诉插件这一步何时完成。完成后请勾选。",zhTW="遊戲不會告訴插件這一步何時完成。完成後請勾選。"}) do
    A.locales[locale]=A.locales[locale] or {}
    A.locales[locale]["The game does not tell the addon when this step is finished. Tick it when you have done it."]=A.locales[locale]["The game does not tell the addon when this step is finished. Tick it when you have done it."] or text
end

for locale,texts in pairs({
    deDE={"Onyxia-Zugang","Teil des Onyxia-Zugangs: Die Kette endet mit dem Drachenfeueramulett, das du brauchst, um Onyxias Hort zu betreten."},
    frFR={"Accès à Onyxia","Fait partie de l’accès à Onyxia : la chaîne se termine par l’Amulette de Pyrodrake, nécessaire pour entrer dans le repaire d’Onyxia."},
    esES={"Acceso a Onyxia","Parte del acceso a Onyxia: la cadena termina con el Amuleto de dragontina, necesario para entrar en la Guarida de Onyxia."},
    itIT={"Accesso a Onyxia","Parte dell'accesso a Onyxia: la catena termina con l'Amuleto Dragofuoco, necessario per entrare nella Tana di Onyxia."},
    ptBR={"Acesso a Onyxia","Parte do acesso a Onyxia: a cadeia termina com o Amuleto de Draconígneo, necessário para entrar no Covil da Onyxia."},
    ruRU={"Допуск к Ониксии","Часть допуска к Ониксии: цепочка заканчивается Амулетом драконьего огня, без которого не войти в логово Ониксии."},
    koKR={"오닉시아 입장 퀘스트","오닉시아 입장 퀘스트의 일부: 마지막에 오닉시아의 둥지에 들어가는 데 필요한 용화염 목걸이를 받습니다."},
    zhCN={"奥妮克希亚钥匙任务","奥妮克希亚钥匙任务的一部分：任务链最终奖励龙火护符，进入奥妮克希亚的巢穴需要它。"},
    zhTW={"奧妮克希亞鑰匙任務","奧妮克希亞鑰匙任務的一部分：任務鏈最終獎勵龍火護符，進入奧妮克希亞的巢穴需要它。"},
}) do
    A.locales[locale]=A.locales[locale] or {}
    A.locales[locale]["Onyxia attunement"]=texts[1]
    A.locales[locale]["Part of the Onyxia attunement: the chain ends with the Drakefire Amulet, which you need to enter Onyxia's Lair."]=texts[2]
end

-- The chain's main quest in an elite zone (not a dungeon).
for locale,text in pairs({deDE="Elitequest",frFR="Quête élite",esES="Misión de élite",esMX="Misión de élite",itIT="Missione élite",ptBR="Missão de elite",ruRU="Элитное задание",koKR="정예 퀘스트",zhCN="精英任务",zhTW="精英任務"}) do
    A.locales[locale]=A.locales[locale] or {}
    if A.locales[locale]["Elite quest"]==nil then A.locales[locale]["Elite quest"]=text end
end
for locale,text in pairs({deDE="optional",frFR="facultatif",esES="opcional",esMX="opcional",itIT="facoltativo",ptBR="opcional",ruRU="необязательно",koKR="선택",zhCN="可选",zhTW="可選"}) do
    A.locales[locale]=A.locales[locale] or {}
    if A.locales[locale]["optional"]==nil then A.locales[locale]["optional"]=text end
end
