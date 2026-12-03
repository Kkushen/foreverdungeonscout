local _, A = ...
local L = A.L

-- Quest progress summary: the same quests the dungeon card counts, grouped by what
-- to do next (turn in, in log, still to pick up). Follow-ups appear once their
-- parent is turned in.
local GROUPS={
    {key="turnin",title="Ready to turn in",color={0.35,0.85,0.45}},
    {key="inlog",title="In your quest log",color={1,0.82,0.25}},
    {key="pickup",title="Still to pick up",color={1,0.45,0.4}},
}

local function Classify(q)
    local status=A.QuestStatus(q)
    if status=="Complete" then return "done",status end
    if status=="Turn in" then return "turnin",status end
    if status=="In log" or status=="Follow-up in log" then return "inlog",status end
    return "pickup",status
end

local function SummaryEntries(area)
    local groups={turnin={},inlog={},pickup={},done={}}
    for _,q in ipairs(area.quests or {}) do
        if A.Eligible(q) and not q.inlineOnly and not q.repeatable then
            local key,status=Classify(q)
            if key=="done" or status=="Follow-up needed" then
                if key=="done" then table.insert(groups.done,q) end
                for _,follow in ipairs(q.followups or {}) do
                    if A.Eligible(follow) and A.FollowupRequired(follow,area) and A.QuestDone(q.id) then
                        local followKey,followStatus=Classify(follow)
                        table.insert(groups[followKey],{quest=follow,status=followStatus})
                    end
                end
            else
                table.insert(groups[key],{quest=q,status=status})
            end
        end
    end
    return groups
end

local function SummaryKey(groups)
    local parts={}
    for _,name in ipairs({"turnin","inlog","pickup","done"}) do
        for _,entry in ipairs(groups[name]) do parts[#parts+1]=name..":"..tostring((entry.quest or entry).id)..":"..tostring(entry.status) end
    end
    return table.concat(parts,"|")
end

function A.RefreshPrepSummary(area)
    local detail=A.frame.detailChild
    local groups=SummaryEntries(area)
    local key=area.id.."#"..SummaryKey(groups)
    if detail.prepArea==area.id and detail.prepKey==key then return end
    A.WipeChildren(detail)
    A.frame.detailQuest=nil
    if detail.prepArea~=area.id then A.frame.detailScroll:SetVerticalScroll(0) end
    detail.prepArea=area.id
    detail.prepKey=key
    local prepared,total,phase=A.DungeonProgress(area)
    local heading=L["Your quest progress"]
    if total>0 then heading=heading.."  "..A.ProgressColor(phase)..prepared.."/"..total.."|r" end
    A.PoolText(detail,"GameFontNormal",10,-8,360,heading)
    local width=detail:GetWidth()-20
    local y=-30
    local open=#groups.turnin+#groups.inlog+#groups.pickup
    if open==0 then
        A.PoolText(detail,"GameFontHighlightSmall",10,y,width,#groups.done>0 and L["All quests for this dungeon are turned in."] or L["No quests for your character here."])
        y=y-20
    end
    for _,group in ipairs(GROUPS) do
        local list=groups[group.key]
        if #list>0 then
            local title=A.PoolText(detail,"GameFontNormalSmall",10,y,width,L[group.title].." ("..#list..")")
            title:SetTextColor(group.color[1],group.color[2],group.color[3])
            y=y-16
            for _,entry in ipairs(list) do
                local q=entry.quest
                local line=A.PoolText(detail,"GameFontHighlightSmall",22,y,width-150,"· "..A.QuestName(q))
                line:SetWordWrap(false)
                local _,color=A.QuestStatus(q)
                A.PoolText(detail,"GameFontHighlightSmall",width-120,y,120,color..A.StatusText(entry.status,true).."|r","RIGHT")
                y=y-15
            end
            y=y-5
        end
    end
    if #groups.done>0 then
        A.PoolText(detail,"GameFontDisableSmall",10,y,width,L["Turned in: %d"]:format(#groups.done))
        y=y-18
    end
    if area.prepItems and #area.prepItems>0 then
        y=y-4
        A.PoolText(detail,"GameFontNormalSmall",10,y,520,L["Quest items to watch"])
        y=y-20
        -- Two per row; items with a count show how many you carry against how many you need.
        local rowY=y
        local faction=UnitFactionGroup("player")
        local items={}
        for _,item in ipairs(area.prepItems) do if not item.faction or item.faction==faction then items[#items+1]=item end end
        for i,item in ipairs(items) do
            local col=(i-1)%2
            if col==0 and i>1 then rowY=rowY-32 end
            local x=12+col*260
            A.RewardIcon(detail,x,rowY,item,27)
            local label=item.name
            if item.count and item.count>0 then
                local have=0
                have=A.ItemCount(item.id)
                local color=have>=item.count and A.C.green or A.C.gray
                label=label.."  "..color..have.."/"..item.count.."|r"
            end
            A.PoolText(detail,"GameFontHighlightSmall",x+34,rowY-4,220,label)
        end
        y=rowY-32
    end
    detail:SetHeight(math.max(150,-y+6))
end

-- Prep notes written for one faction ("Horde: ...", "Alliance: ...") only show to that faction.
local function PrepLineVisible(line)
    local faction=UnitFactionGroup("player")
    local prefix=line:match("^(%a+)[,:]")
    if prefix=="Horde" or prefix=="Alliance" then return prefix==faction end
    return true
end

local function CreateCheckRow(parent)
    local row=CreateFrame("Button",nil,parent)
    row.box=CreateFrame("CheckButton",nil,row,"UICheckButtonTemplate")
    row.box:SetSize(24,24)
    row.box:SetPoint("TOPLEFT",row,"TOPLEFT",2,-4)
    row.label=A.Text(row,"GameFontHighlightSmall",31,-6,506,"")
    A.EnableLinks(row)
    return row
end

function A.RefreshPrep(area)
    local holder=A.frame.questChild
    A.WipeChildren(holder)
    holder.mode="prep"
    holder.areaID=area.id
    A.frame.detailChild.prepArea=nil
    local y=0
    local W=math.max(550,math.floor(holder:GetWidth()-6))
    A.db.prep=A.db.prep or {}
    A.db.prep[area.id]=A.db.prep[area.id] or {}
    local visibleAccess={}
    for _,step in ipairs(area.access or {}) do
        if not step.faction or step.faction==UnitFactionGroup("player") then table.insert(visibleAccess,step) end
    end
    if #visibleAccess>0 then
        A.PoolText(holder,"GameFontNormal",12,y-4,W-15,L["Important preparation"])
        y=y-27
        for _,step in ipairs(visibleAccess) do
            local row=A.PoolFrame(holder,"accessRow","Frame",nil,A.EnableLinks)
            row:SetPoint("TOPLEFT",holder,"TOPLEFT",3,y)
            row:SetSize(W,54)
            local x=9
            if step.itemID then
                A.RewardIcon(row,7,-5,{id=step.itemID,name=step.name},26)
                x=41
            end
            A.PoolText(row,"GameFontNormalSmall",x,-4,W-x-90,A.GuideText(step.name))
            local info=A.PoolText(row,"GameFontHighlightSmall",x,-21,W-x-54,A.RichText(area,A.GuideText(step.objective)))
            if step.map then
                local map=A.PoolMapButton(row,22,L["Show on map"],A.GuideText(step.name),step.map)
                map:SetPoint("TOPRIGHT",row,"TOPRIGHT",-6,-3)
            end
            row:SetHeight(math.max(51,math.ceil(info:GetStringHeight())+29))
            y=y-row:GetHeight()-4
        end
        y=y-8
    end
    for i,step in ipairs(area.prep or {}) do
      if PrepLineVisible(step) then
        local checked=A.db.prep[area.id][i] == true
        local row=A.Acquire(holder,"prepRow",CreateCheckRow)
        row:SetPoint("TOPLEFT",holder,"TOPLEFT",3,y)
        row:SetSize(W,32)
        row.label:SetWidth(W-44)
        row.box:SetChecked(checked)
        row.label:SetText(checked and (A.C.gray..A.GuideText(step).."|r") or ("|cffe8e2d3"..A.RichText(area,A.GuideText(step)).."|r"))
        row:SetHeight(math.max(32,math.ceil(row.label:GetStringHeight())+10))
        local function Toggle(value) A.db.prep[area.id][i]=value holder.mode=nil A.Refresh() end
        row.box:SetScript("OnClick",function(self) Toggle(self:GetChecked()) end)
        row:SetScript("OnClick",function(self) if A.LinkJustClicked(self) then return end Toggle(not A.db.prep[area.id][i]) end)
        y=y-row:GetHeight()-2
      end
    end
    if y==0 then A.PoolText(holder,"GameFontHighlightSmall",10,-10,W-20,L["Nothing to prepare for this dungeon."]) end
    holder:SetHeight(math.max(1,-y))
    A.frame.empty:Hide()
    A.RefreshPrepSummary(area)
end
