local _, A = ...
local L = A.L

-- Quest page of a quest chain (kind "chain", Tier 0.5): numbered parts done one after the
-- other. Each part shows what it upgrades, the gold it costs, everything to bring and where
-- your Dungeon Set 1 pieces drop; opened, it lists every step with its full description,
-- items, gold and a map pin. Finished steps fold to one line.

-- Dungeon Set 1 by class and slot (Wildheart, Beaststalker, Magister, Lightforge, Devout,
-- Shadowcraft, The Elements, Dreadmist, Valor).
local DUNGEON_SET1={
    DRUID={wrist=16714,legs=16719,hands=16717,waist=16716,shoulder=16718,feet=16715,head=16720,chest=16706},
    HUNTER={wrist=16681,legs=16678,feet=16675,waist=16680,hands=16676,shoulder=16679,head=16677,chest=16674},
    MAGE={waist=16685,legs=16687,feet=16682,wrist=16683,hands=16684,head=16686,shoulder=16689,chest=16688},
    PALADIN={hands=16724,waist=16723,legs=16728,feet=16725,wrist=16722,head=16727,chest=16726,shoulder=16729},
    PRIEST={wrist=16697,legs=16694,feet=16691,hands=16692,waist=16696,head=16693,shoulder=16695,chest=16690},
    ROGUE={legs=16709,shoulder=16708,waist=16713,hands=16712,head=16707,wrist=16710,feet=16711,chest=16721},
    SHAMAN={wrist=16671,legs=16668,waist=16673,feet=16670,head=16667,hands=16672,shoulder=16669,chest=16666},
    WARLOCK={waist=16702,legs=16699,feet=16704,wrist=16703,hands=16705,head=16698,shoulder=16701,chest=16700},
    WARRIOR={waist=16736,legs=16732,hands=16737,wrist=16735,head=16731,feet=16734,chest=16730,shoulder=16733},
}
A.DUNGEON_SET1=DUNGEON_SET1

local DoneSteps
local SLOT_WORDS={head="Helm",shoulder="Shoulders",chest="Chest",wrist="Bracers",waist="Belt",hands="Gloves",legs="Legs",feet="Boots"}
local GOLD_ICON="|TInterface\\MoneyFrame\\UI-GoldIcon:12:12:2:0|t"
local function Gold(amount) return A.FormatXP(amount)..GOLD_ICON end

local function PlayerClass() local _,class=UnitClass("player") return class and class:upper() or "WARRIOR" end

-- Where an item drops, from the guide's own loot tables: {text, boss, area} per source.
local dropCache={}
function A.ItemDropSources(id)
    if dropCache[id] then return dropCache[id] end
    local list,seen={},{}
    for _,area in ipairs(A.data.areas or {}) do
        if area.kind~="outdoor" and area.kind~="chain" then
            for _,boss in ipairs(area.bosses or {}) do
                for _,item in ipairs(boss.loot or {}) do
                    if item.id==id then
                        local key=tostring(boss.id or boss.name)
                        if not seen[key] then
                            seen[key]=true
                            list[#list+1]={boss=boss,area=area,text=(A.BossName and A.BossName(boss) or boss.name)..", "..A.AreaName(area)}
                        end
                    end
                end
            end
            for _,item in ipairs(area.trashLoot or {}) do
                if item.id==id and not seen["trash"..area.id] then
                    seen["trash"..area.id]=true
                    list[#list+1]={area=area,trash=true,text=L["Trash in %s"]:format(A.AreaName(area))}
                end
            end
        end
    end
    dropCache[id]=list
    return list
end

local function SourceText(id)
    local list=A.ItemDropSources(id)
    if #list==0 then return L["World drop"] end
    local bosses,trash={},{}
    for _,source in ipairs(list) do
        if source.trash then trash[#trash+1]=A.AreaName(source.area) else bosses[#bosses+1]=source.text end
    end
    local parts={}
    if #bosses>0 then parts[#parts+1]=table.concat(bosses,"; ") end
    if #trash>0 then parts[#parts+1]=L["Trash in %s"]:format(table.concat(trash,", ")) end
    return table.concat(parts,"; ")
end

-- Your Dungeon Set 1 pieces for one part, as reward-icon tables.
local function SetPieces(q)
    local set=DUNGEON_SET1[PlayerClass()] or {}
    local pieces={}
    for _,slot in ipairs(q.slots or {}) do
        local id=set[slot]
        if id then
            local first=A.ItemDropSources(id)[1]
            local piece={id=id,quality=3,count=1,source=SourceText(id),setPiece=true}
            if first and first.boss then piece.openBoss,piece.openArea=first.boss.id,first.area end
            pieces[#pieces+1]=piece
        end
    end
    return pieces
end

-- Everything a part needs, counted once: your set pieces, then the steps' items in order.
-- doneSteps: the steps already behind you; an item only those steps needed counts as done.
local function PartItems(q,steps,doneSteps)
    local list,byID={},{}
    doneSteps=doneSteps or {}
    local function Add(item,step)
        local have=byID[item.id]
        if not have then
            have={}
            for k,v in pairs(item) do have[k]=v end
            have.count=nil
            have.done=true
            byID[item.id]=have
            list[#list+1]=have
        end
        if item.count then have.count=(have.count or 0)+item.count end
        if not doneSteps[step] then have.done=false end
    end
    for _,piece in ipairs(SetPieces(q)) do Add(piece,q) end
    -- Keys are optional (one in the group opens the door) and stay under their step only.
    for _,step in ipairs(steps) do for _,item in ipairs(step.items or {}) do if not item.optional then Add(item,step) end end end
    for _,item in ipairs(q.items or {}) do if not item.optional then Add(item,q) end end
    -- Keys and tools without a count stay counted as nil.
    for _,item in ipairs(list) do if item.done then item.count=nil end end
    return list
end

-- Auction House price of one item, in copper, from a price addon you have. TradeSkillMaster
-- first (market value, kept current by the TSM app; its latest minimum buyout when there's no
-- market value), then Auctionator (its last scan). nil when none of them knows it.
function A.AuctionPrice(id)
    if TSM_API and TSM_API.GetCustomPriceValue then
        for _,source in ipairs({"dbmarket","dbminbuyout"}) do
            local ok,price=pcall(TSM_API.GetCustomPriceValue,source,"i:"..id)
            if ok and type(price)=="number" and price>0 then return price,"TradeSkillMaster" end
        end
    end
    local api=Auctionator and Auctionator.API and Auctionator.API.v1
    if api and api.GetAuctionPriceByItemID then
        local ok,price=pcall(api.GetAuctionPriceByItemID,"ForeverDungeonScout",id)
        if ok and type(price)=="number" and price>0 then return price,"Auctionator" end
    end
end

-- Estimated Auction House price per item, in gold: the highest daily price of the last five
-- days in an Auctionator scan of the Forever realm (November 2026), so the estimate leans high.
-- Quest drops and farmed items (Volcanic Ash, Warbeads, Bloodkelp, Blackrock Bracers) are not
-- sold and are left out.
local ESTIMATE={[16006]=68,[16203]=4.4,[13423]=0.04,[11371]=7,[12810]=1.8,[14342]=44.5,[15407]=35,
    [20520]=3.9,[14344]=4.4,[13512]=60}

-- Estimate for a list of items, rounded up to `step` gold; nil when nothing in it is bought.
local function Estimate(items,step)
    local total=0
    for _,item in ipairs(items) do
        local price=item.count and ESTIMATE[item.id]
        if price then total=total+price*item.count end
    end
    if total<=0 then return nil end
    step=step or 10
    return math.ceil(total/step)*step
end

-- What the items you still need would cost on the Auction House: {gold, source} or nil.
-- Quest drops and your old set pieces have no price and are left out.
local function AuctionCost(items)
    local total,source=0,nil
    for _,item in ipairs(items) do
        if item.count and not item.done and not item.setPiece then
            local price,from=A.AuctionPrice(item.id)
            local missing=item.count-math.min(item.count,A.ItemCount(item.id,true))
            if price and missing>0 then total=total+price*missing source=source or from end
        end
    end
    if total<=0 then return nil end
    return math.floor(total/10000+0.5),source
end

local function PartGold(q,steps)
    local total,about,parts=q.gold or 0,false,{}
    if q.gold then parts[#parts+1]=Gold(q.gold).." "..A.QuestName(q) end
    for _,step in ipairs(steps) do
        if step.gold then
            total=total+step.gold
            about=about or step.goldAbout
            parts[#parts+1]=(step.goldAbout and L["about"].." " or "")..Gold(step.gold).." "..A.QuestName(step)
        end
    end
    return total,about,parts
end

local function Count(id)
    return A.ItemCount(id,true)
end

-- "have/need", green once you have enough; keys and tools only show a tick when you have one.
local function CountText(item)
    if item.done then return "" end
    local have=Count(item.id)
    -- Tools without a count (rocket fuel): the icon's own tick shows that you have one.
    if not item.count then return "" end
    local color=have>=item.count and A.C.green or "|cffffffff"
    return color..math.min(have,item.count).."/"..item.count.."|r"
end

-- A row of item icons, each with its count beside it. Returns the y below the row.
local function ItemRow(row,x,y,width,items,size)
    size=size or 26
    local startX=x
    for _,item in ipairs(items) do
        if item.done then item.forceDone=true end
        local text=CountText(item)
        local step=size+8+(text~="" and 38 or 0)
        if x+step>startX+width then x=startX y=y-size-6 end
        A.RewardIcon(row,x,y,item,size)
        if text~="" then
            local label=A.PoolText(row,"GameFontHighlightSmall",x+size+4,y-(size-12)/2,40,text)
            label:SetWordWrap(false)
        end
        x=x+step
    end
    return y-size-6
end

-- Which part is the one to work on: the first whose hand-in is not done.
local function PartState(q,previous)
    if A.QuestDone(q.id) then return "done" end
    if previous and not A.QuestDone(previous.id) then return "locked" end
    return "now"
end

function A.ChainProgress(areaID)
    local done,total=0,0
    for _,area in ipairs(A.data.areas or {}) do
        if area.id==areaID then
            for _,q in ipairs(area.quests or {}) do
                if A.Eligible(q) then
                    total=total+1
                    if A.QuestDone(q.id) then done=done+1 end
                end
            end
        end
    end
    return done,total
end

local STATE_ICONS={done="Interface\\RaidFrame\\ReadyCheck-Ready",now="Interface\\RaidFrame\\ReadyCheck-Waiting"}

local function StepState(q,steps,i,reached)
    local step=steps[i]
    if step==q then
        local status,color=A.QuestStatus(q)
        if status=="Complete" then return "Complete",A.C.green,true end
        return status,color,false
    end
    -- Steps you hold at the same time (step.parallel) are only done when they are done themselves.
    if i<reached and not step.parallel then return "Complete",A.C.green,true end
    local state,color=A.PrereqState(step)
    if state=="Done" then return "Complete",A.C.green,true end
    return state,color,false
end

-- The steps of a part that are behind you.
function DoneSteps(q,steps)
    local all={}
    for _,step in ipairs(steps) do all[#all+1]=step end
    all[#all+1]=q
    local reached=A.ChainReached(q,steps)
    local done={}
    for i,step in ipairs(all) do
        local _,_,isDone=StepState(q,all,i,reached)
        if isDone then done[step]=true end
    end
    return done
end

-- One step: its line, and unless finished, where to go, what to do and what to bring.
local function StepBlock(row,area,q,step,i,total,state,color,done,isNow,y,W)
    if isNow then
        local band=A.PoolTexture(row,"BACKGROUND")
        band:SetPoint("TOPLEFT",row,"TOPLEFT",22,y+4)
        A.PaintTint(band,"row",0.12)
        row.nowBand=band
    end
    local icon=STATE_ICONS[done and "done" or isNow and "now" or ""]
    if icon then
        local tex=A.PoolTexture(row,"ARTWORK")
        tex:SetTexture(icon)
        tex:SetSize(16,16)
        tex:SetPoint("TOPLEFT",row,"TOPLEFT",28,y)
    end
    local final=step==q
    local label=(final and (L["Hand-in"]..": ") or (L["Step %d"]:format(i)..": "))..A.QuestName(step)
    local name=A.PoolText(row,final and "GameFontNormal" or "GameFontHighlight",50,y,W-260,label)
    name:SetWordWrap(false)
    if done then name:SetTextColor(0.6,0.6,0.6) else name:SetTextColor(1,0.82,0) end
    local status=A.PoolText(row,"GameFontHighlightSmall",W-200,y,140,(color or "")..A.StatusText(state).."|r","RIGHT")
    status:SetWordWrap(false)
    local map=step.map or (A.data.starts and A.data.starts[tostring(step.id)])
    if map and not done then
        local pin=A.PoolMapButton(row,20,L["Show on map"],A.QuestName(step),map)
        pin:SetPoint("TOPLEFT",row,"TOPLEFT",W-52,y+3)
    end
    y=y-20
    if done then return y-2 end
    if step.giver and step.giver~="" then
        local giver=A.PoolText(row,"GameFontHighlightSmall",50,y,W-120,"|TInterface\\GossipFrame\\AvailableQuestIcon:12:12|t "..A.GiverLine(step.giver,true))
        giver:SetTextColor(0.78,0.72,0.6)
        y=y-math.max(14,giver:GetStringHeight())-3
    end
    local objective=final and A.QuestObjective(q) or step.objective
    if objective and objective~="" then
        local text=A.PoolText(row,"GameFontHighlight",50,y,W-120,A.RichText(area,objective))
        y=y-math.max(14,text:GetStringHeight())-5
    end
    local items,optional={},{}
    if final then for _,piece in ipairs(SetPieces(q)) do items[#items+1]=piece end end
    for _,item in ipairs(step.items or {}) do
        if item.optional then optional[#optional+1]=item else items[#items+1]=item end
    end
    if #items>0 then y=ItemRow(row,50,y,W-120,items,24) end
    -- Optional: a key someone in the group can bring; small and grey, no count.
    if #optional>0 then
        local label=A.PoolText(row,"GameFontDisableSmall",50,y-4,80,L["Optional:"])
        label:SetWordWrap(false)
        local x=50+math.min(80,math.ceil(label:GetStringWidth())+8)
        for _,item in ipairs(optional) do
            local name=A.PoolText(row,"GameFontDisableSmall",x+22,y-4,180,"")
            name:SetWordWrap(false)
            local icon=A.RewardIcon(row,x,y,item,18,name)
            icon:SetAlpha(0.75)
            x=x+210
        end
        y=y-24
    end
    local gold=step.gold
    local ah=not done and AuctionCost(step.items or {})
    local estimate=Estimate(step.items or {},5)
    if gold or estimate or ah then
        local parts={}
        local cost={}
        if gold then cost[#cost+1]=(step.goldAbout and (L["about"].." ") or "")..Gold(gold) end
        if estimate then cost[#cost+1]="~"..Gold(estimate).." "..L["estimate"] end
        if #cost>0 then parts[#parts+1]=L["Gold"]..": "..table.concat(cost," + ") end
        if ah then parts[#parts+1]=L["your prices"]..": ~"..Gold(ah) end
        local text=A.PoolText(row,"GameFontHighlightSmall",50,y,W-120,table.concat(parts,"   ·   "))
        text:SetTextColor(1,0.82,0)
        y=y-18
    end
    -- Rewards are listed once, in the part's "Rewards on the way".
    if step.note and step.note~="" then
        local note=A.PoolText(row,"GameFontHighlightSmall",50,y,W-120,"|TInterface\\Common\\help-i:16:16|t "..A.RichText(area,step.note))
        note:SetTextColor(0.93,0.86,0.68)
        y=y-math.max(16,note:GetStringHeight())-4
    end
    return y-6
end

local function CreatePart(parent)
    local row=CreateFrame("Frame",nil,parent)
    row.shade=row:CreateTexture(nil,"BACKGROUND")
    row.shade:SetAllPoints(row)
    row.edge=row:CreateTexture(nil,"BORDER")
    row.edge:SetPoint("TOPLEFT",row,"TOPLEFT",0,0)
    row.edge:SetPoint("BOTTOMLEFT",row,"BOTTOMLEFT",0,0)
    row.edge:SetWidth(3)
    row.header=CreateFrame("Button",nil,row)
    row.header:SetPoint("TOPLEFT",row,"TOPLEFT",0,0)
    row.header:SetPoint("TOPRIGHT",row,"TOPRIGHT",0,0)
    row.header:SetHeight(46)
    row.header:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight","ADD")
    row.header:GetHighlightTexture():SetAlpha(0.25)
    row.number=row:CreateFontString(nil,"OVERLAY",A.FontObject("QuestTitleFontBlackShadow","GameFontNormalHuge"))
    row.number:SetPoint("TOPLEFT",row,"TOPLEFT",12,-9)
    row.title=row:CreateFontString(nil,"OVERLAY","GameFontNormalLarge")
    row.title:SetPoint("TOPLEFT",row,"TOPLEFT",44,-8)
    row.title:SetJustifyH("LEFT")
    row.title:SetWordWrap(false)
    row.sub=row:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    row.sub:SetPoint("TOPLEFT",row,"TOPLEFT",44,-28)
    row.sub:SetJustifyH("LEFT")
    row.sub:SetWordWrap(false)
    row.status=row:CreateFontString(nil,"OVERLAY","GameFontHighlight")
    row.status:SetJustifyH("RIGHT")
    row.marker=row:CreateTexture(nil,"OVERLAY")
    row.marker:SetSize(14,14)
    return row
end

local function PartPanel(holder,area,q,previous,y,W)
    local steps=A.AllPrereqs(q)
    local all={}
    for _,step in ipairs(steps) do all[#all+1]=step end
    all[#all+1]=q
    local state=PartState(q,previous)
    local key=area.id..":part"..(q.part or 0)
    local open
    if A.chainOpen[key]==nil then open=state=="now" else open=A.chainOpen[key] end
    local row=A.Acquire(holder,"chainPart",CreatePart)
    row:SetPoint("TOPLEFT",holder,"TOPLEFT",3,y)
    row:SetWidth(W)
    A.PaintTint(row.shade,"quest",state=="now" and 0.2 or 0.09)
    if state=="done" then row.edge:SetColorTexture(0.35,0.78,0.48,0.9)
    elseif state=="now" then row.edge:SetColorTexture(1,0.6,0.18,0.9)
    else row.edge:SetColorTexture(0.5,0.5,0.5,0.6) end
    row.number:SetText(tostring(q.part or ""))
    row.number:SetTextColor(state=="locked" and 0.55 or 1,state=="locked" and 0.55 or 0.82,state=="locked" and 0.55 or 0)
    row.title:SetWidth(W-280)
    row.title:SetText((state=="locked" and A.C.gray or state=="done" and A.C.green or A.C.gold)..A.QuestName(q).."|r")
    local total,about=PartGold(q,steps)
    local slotNames={}
    for _,slot in ipairs(q.slots or {}) do slotNames[#slotNames+1]=L[SLOT_WORDS[slot] or slot] end
    local sub={}
    if #slotNames>0 then sub[1]=L["Upgrades"]..": |cffffffff"..table.concat(slotNames,", ").."|r" end
    local cost={}
    if total>0 then cost[#cost+1]=(about and (L["about"].." ") or "")..Gold(total) end
    local estimate=Estimate(PartItems(q,steps),10)
    if estimate then cost[#cost+1]="~"..Gold(estimate).." "..L["estimate"] end
    if #cost>0 then sub[#sub+1]=L["Gold"]..": "..table.concat(cost," + ") end
    row.sub:SetWidth(W-260)
    row.sub:SetText(table.concat(sub,"   ·   "))
    local statusText
    if state=="done" then statusText=A.C.green..A.StatusText("Complete").."|r"
    elseif state=="locked" then statusText=A.C.gray..L["After part %d"]:format(previous.part or 0).."|r"
    else
        local status,color=A.QuestStatus(q)
        statusText=(color or "")..A.StatusText(status,true).."|r"
    end
    row.status:ClearAllPoints()
    row.status:SetPoint("TOPRIGHT",row,"TOPRIGHT",-34,-15)
    row.status:SetText(statusText)
    -- The pieces this part takes, at a glance.
    local pieces=SetPieces(q)
    -- The chain's goal (the Drakefire Amulet) on its last part, where the pieces would be.
    if q.goal then
        local goal={}
        for k,v in pairs(q.goal) do goal[k]=v end
        pieces={goal}
    end
    local px=W-176-#pieces*30
    for _,piece in ipairs(pieces) do
        piece.done=state=="done"
        piece.forceDone=piece.done
        A.RewardIcon(row,px,-9,piece,26)
        px=px+30
    end
    row.marker:ClearAllPoints()
    row.marker:SetPoint("TOPRIGHT",row,"TOPRIGHT",-12,-15)
    row.marker:SetTexture(open and "Interface\\Buttons\\UI-MinusButton-Up" or "Interface\\Buttons\\UI-PlusButton-Up")
    row.header:SetScript("OnClick",function()
        A.chainOpen[key]=not open
        holder.mode=nil
        A.Refresh()
    end)
    local cy=-48
    if open then
        if state=="locked" then
            local warn=A.PoolText(row,"GameFontHighlight",44,cy,W-90,"|TInterface\\DialogFrame\\UI-Dialog-Icon-AlertNew:14:14|t "..L["Finish part %d first: this part opens after its hand-in."]:format(previous.part or 0))
            warn:SetTextColor(1,0.6,0.3)
            cy=cy-warn:GetStringHeight()-10
        end
        -- What to bring for the whole part; what finished steps took is ticked off.
        local reached=A.ChainReached(q,steps)
        local doneSteps={}
        for i,step in ipairs(all) do
            local _,_,done=StepState(q,all,i,reached)
            if done then doneSteps[step]=true end
        end
        -- A part that is only its hand-in lists the items under that step alone.
        local need=#steps>0 and PartItems(q,steps,doneSteps) or {}
        if #need>0 then
            A.PoolText(row,"GameFontNormal",44,cy,W-90,L["You need for this part"])
            cy=cy-20
            cy=ItemRow(row,44,cy,W-90,need,28)
        end
        -- Where your old pieces drop.
        for _,piece in ipairs(SetPieces(q)) do
            A.RewardIcon(row,44,cy,piece,18)
            local name=A.ItemInfo and A.ItemInfo(piece.id)
            local line=A.PoolText(row,"GameFontHighlightSmall",68,cy-2,W-120,(name and (name..": ") or "")..A.C.gold..piece.source.."|r")
            cy=cy-math.max(20,line:GetStringHeight()+6)
        end
        -- What the part's steps give you on the way: one line per step, the step named after it.
        local anyReward=false
        for _,step in ipairs(all) do
            if step.rewards and #step.rewards>0 then
                if not anyReward then
                    anyReward=true
                    cy=cy-4
                    A.PoolText(row,"GameFontNormal",44,cy,W-90,L["Rewards on the way"])
                    cy=cy-20
                end
                local x=44
                for _,reward in ipairs(step.rewards) do
                    local name=A.PoolText(row,"GameFontHighlightSmall",x+26,cy-5,150,"")
                    name:SetWordWrap(false)
                    A.RewardIcon(row,x,cy,reward,22,name)
                    x=x+182
                end
                local from=A.PoolText(row,"GameFontDisableSmall",x,cy-5,math.max(80,W-x-40),(step.rewards[1].choice and (L["Choose one:"].." ") or "")..A.QuestName(step))
                from:SetWordWrap(false)
                cy=cy-26
            end
        end
        if anyReward then cy=cy-4 end
        local _,_,goldParts=PartGold(q,steps)
        if #goldParts>0 then
            local line=A.PoolText(row,"GameFontHighlightSmall",44,cy,W-90,L["Gold"]..": "..table.concat(goldParts,"  +  "))
            line:SetTextColor(1,0.82,0)
            cy=cy-math.max(16,line:GetStringHeight())-2
        end
        local estimate=Estimate(PartItems(q,steps),10)
        if estimate then
            local line=A.PoolText(row,"GameFontHighlightSmall",44,cy,W-90,"~"..Gold(estimate).." "..L["estimate"].."  |cff9b9b9b"..L["for the items you buy at the Auction House, at recent high prices"].."|r")
            line:SetTextColor(1,0.82,0)
            cy=cy-math.max(16,line:GetStringHeight())-2
        end
        local ah,source=AuctionCost(PartItems(q,steps,doneSteps))
        if ah then
            local line=A.PoolText(row,"GameFontHighlightSmall",44,cy,W-90,L["your prices"]..": ~"..Gold(ah).."  |cff9b9b9b"..L["for the items you still need (%s prices)"]:format(source).."|r")
            line:SetTextColor(1,0.82,0)
            cy=cy-math.max(16,line:GetStringHeight())-2
        end
        cy=cy-6
        -- Every step in order.
        local nowFound=state~="now"
        local nowParallel=false
        for i,step in ipairs(all) do
            local stepState,color,done=StepState(q,all,i,reached)
            -- The step to do now; steps held together (parallel) are all "now" at once.
            local isNow=not done and (not nowFound or (nowParallel and step.parallel))
            if isNow and not nowFound then nowFound=true nowParallel=step.parallel and true or false end
            if not step.parallel then nowParallel=false end
            local top=cy
            cy=StepBlock(row,area,q,step,i,#all,stepState,color,done,isNow,cy,W)
            if isNow and row.nowBand then row.nowBand:SetSize(W-30,top-cy+2) row.nowBand=nil end
        end
    end
    row:SetHeight(-cy+6)
    return y+cy-14
end

-- Replaces the quest list for a chain area. Rebuilt only when something it shows changed.
-- holder: where to draw (the raid page's content); default the dungeon page's quest list.
function A.RenderChain(area,holder)
    local own=holder~=nil
    holder=holder or A.frame.questChild
    A.chainOpen=A.chainOpen or {}
    local parts={}
    for _,q in ipairs(area.quests or {}) do if A.Eligible(q) then parts[#parts+1]=q end end
    table.sort(parts,function(a,b) return (a.part or 0)<(b.part or 0) end)
    -- Change key: quest states, item counts and open parts.
    local keys={}
    for _,q in ipairs(parts) do
        local steps=A.AllPrereqs(q)
        keys[#keys+1]=tostring(A.QuestStatus(q))..A.ChainReached(q,steps)..tostring(A.chainOpen[area.id..":part"..(q.part or 0)])
        for _,step in ipairs(steps) do
            keys[#keys+1]=tostring(A.PrereqState(step))
            for _,item in ipairs(step.items or {}) do keys[#keys+1]=Count(item.id) end
        end
        for _,item in ipairs(PartItems(q,{})) do keys[#keys+1]=Count(item.id) end
    end
    local orderKey=table.concat(keys,",")
    if not own and holder.mode=="chain" and holder.areaID==area.id and holder.orderKey==orderKey then return end
    if not own then A.WipeChildren(holder) end
    local W=math.max(550,math.floor(holder:GetWidth()-6))
    local y=-2
    -- What the whole chain is for, above the parts.
    for _,q in ipairs(parts) do
        if q.goal then
            local name=A.PoolText(holder,"GameFontNormalLarge",44,y-8,260,"")
            name:SetWordWrap(false)
            A.RewardIcon(holder,8,y-2,q.goal,30,name)
            local why=A.PoolText(holder,"GameFontHighlightSmall",44,y-26,W-60,L["Final reward. Every raider needs it in their bags to enter %s."]:format(area.name or ""))
            why:SetTextColor(0.85,0.78,0.65)
            y=y-46
        end
    end
    local previous
    for _,q in ipairs(parts) do
        y=PartPanel(holder,area,q,previous,y,W)
        previous=q
    end
    holder:SetHeight(math.max(1,-y))
    holder.mode="chain"
    holder.areaID=area.id
    holder.orderKey=orderKey
    if not own then A.frame.empty:SetShown(#parts==0) end
    return y
end

for key,texts in pairs({
    ["Part %d of %d"]={deDE="Teil %d von %d",frFR="Partie %d sur %d",esES="Parte %d de %d",esMX="Parte %d de %d",itIT="Parte %d di %d",ptBR="Parte %d de %d",ruRU="Часть %d из %d",koKR="%d/%d 부분",zhCN="第%d部分，共%d部分",zhTW="第%d部分，共%d部分"},
    ["After part %d"]={deDE="Nach Teil %d",frFR="Après la partie %d",esES="Tras la parte %d",esMX="Tras la parte %d",itIT="Dopo la parte %d",ptBR="Após a parte %d",ruRU="После части %d",koKR="%d부분 다음",zhCN="第%d部分之后",zhTW="第%d部分之後"},
    ["Finish part %d first: this part opens after its hand-in."]={deDE="Erst Teil %d abschließen: dieser Teil beginnt nach dessen Abgabe.",frFR="Terminez d'abord la partie %d : cette partie commence après sa remise.",esES="Termina antes la parte %d: esta parte empieza tras su entrega.",esMX="Termina antes la parte %d: esta parte empieza tras su entrega.",itIT="Finisci prima la parte %d: questa parte inizia dopo la sua consegna.",ptBR="Termine antes a parte %d: esta parte começa após a entrega dela.",ruRU="Сначала завершите часть %d: эта часть начинается после её сдачи.",koKR="먼저 %d부분을 끝내세요. 이 부분은 그 반납 후에 시작됩니다.",zhCN="先完成第%d部分：上交后才开始这一部分。",zhTW="先完成第%d部分：上交後才開始這一部分。"},
    ["You need for this part"]={deDE="Für diesen Teil brauchst du",frFR="Il vous faut pour cette partie",esES="Necesitas para esta parte",esMX="Necesitas para esta parte",itIT="Ti serve per questa parte",ptBR="Você precisa para esta parte",ruRU="Для этой части нужно",koKR="이 부분에 필요한 것",zhCN="这一部分需要",zhTW="這一部分需要"},
    ["Upgrades"]={deDE="Verbessert",frFR="Améliore",esES="Mejora",esMX="Mejora",itIT="Migliora",ptBR="Melhora",ruRU="Улучшает",koKR="강화",zhCN="升级",zhTW="升級"},
    ["Gold"]={deDE="Gold",frFR="Or",esES="Oro",esMX="Oro",itIT="Oro",ptBR="Ouro",ruRU="Золото",koKR="골드",zhCN="金币",zhTW="金幣"},
    ["Final reward. Every raider needs it in their bags to enter %s."]={deDE="Endbelohnung. Jeder im Schlachtzug braucht sie in der Tasche, um %s zu betreten.",frFR="Récompense finale. Chaque membre du raid doit l'avoir dans ses sacs pour entrer dans %s.",esES="Recompensa final. Cada miembro de la banda la necesita en la bolsa para entrar en %s.",esMX="Recompensa final. Cada miembro de la banda la necesita en la bolsa para entrar en %s.",itIT="Ricompensa finale. Ogni membro dell'incursione deve averla nelle borse per entrare in %s.",ptBR="Recompensa final. Cada membro da raide precisa dela na bolsa para entrar em %s.",ruRU="Итоговая награда. Она нужна в сумках каждому участнику рейда, чтобы войти в %s.",koKR="최종 보상. 공격대원 모두 %s에 들어가려면 가방에 있어야 합니다.",zhCN="最终奖励。每位团队成员都需要把它放在包里才能进入%s。",zhTW="最終獎勵。每位團隊成員都需要把它放在背包裡才能進入%s。"},
    ["Optional:"]={deDE="Optional:",frFR="Facultatif :",esES="Opcional:",esMX="Opcional:",itIT="Facoltativo:",ptBR="Opcional:",ruRU="Необязательно:",koKR="선택:",zhCN="可选：",zhTW="可選："},
    ["Rewards on the way"]={deDE="Belohnungen unterwegs",frFR="Récompenses en chemin",esES="Recompensas por el camino",esMX="Recompensas por el camino",itIT="Ricompense lungo la via",ptBR="Recompensas no caminho",ruRU="Награды по пути",koKR="진행 중 보상",zhCN="途中奖励",zhTW="途中獎勵"},
    ["Choose one:"]={deDE="Wähle eins:",frFR="Choisissez :",esES="Elige uno:",esMX="Elige uno:",itIT="Scegli uno:",ptBR="Escolha um:",ruRU="Выберите одно:",koKR="하나 선택:",zhCN="选择一项：",zhTW="選擇一項："},
    ["Reward:"]={deDE="Belohnung:",frFR="Récompense :",esES="Recompensa:",esMX="Recompensa:",itIT="Ricompensa:",ptBR="Recompensa:",ruRU="Награда:",koKR="보상:",zhCN="奖励：",zhTW="獎勵："},
    ["estimate"]={deDE="geschätzt",frFR="estimation",esES="estimado",esMX="estimado",itIT="stima",ptBR="estimativa",ruRU="примерно",koKR="추정",zhCN="估计",zhTW="估計"},
    ["your prices"]={deDE="deine Preise",frFR="vos prix",esES="tus precios",esMX="tus precios",itIT="i tuoi prezzi",ptBR="seus preços",ruRU="ваши цены",koKR="내 가격",zhCN="你的价格",zhTW="你的價格"},
    ["for the items you buy at the Auction House, at recent high prices"]={deDE="für die Gegenstände aus dem Auktionshaus, zu hohen Preisen der letzten Tage",frFR="pour les objets achetés à l'hôtel des ventes, aux prix hauts récents",esES="por los objetos de la casa de subastas, a precios altos recientes",esMX="por los objetos de la casa de subastas, a precios altos recientes",itIT="per gli oggetti della casa d'aste, ai prezzi alti recenti",ptBR="pelos itens da casa de leilões, a preços altos recentes",ruRU="за предметы с аукциона по недавним высоким ценам",koKR="경매장에서 사는 아이템, 최근 높은 가격 기준",zhCN="拍卖行购买的物品，按近期高价计算",zhTW="拍賣場購買的物品，按近期高價計算"},
    ["Gold needed"]={deDE="Benötigtes Gold",frFR="Or nécessaire",esES="Oro necesario",esMX="Oro necesario",itIT="Oro necessario",ptBR="Ouro necessário",ruRU="Нужно золота",koKR="필요 골드",zhCN="所需金币",zhTW="所需金幣"},
    ["Auction House"]={deDE="Auktionshaus",frFR="Hôtel des ventes",esES="Casa de subastas",esMX="Casa de subastas",itIT="Casa d'aste",ptBR="Casa de leilões",ruRU="Аукцион",koKR="경매장",zhCN="拍卖行",zhTW="拍賣場"},
    ["for the items you still need (%s prices)"]={deDE="für die Gegenstände, die dir noch fehlen (Preise von %s)",frFR="pour les objets qu'il vous manque (prix %s)",esES="por los objetos que aún te faltan (precios de %s)",esMX="por los objetos que aún te faltan (precios de %s)",itIT="per gli oggetti che ti mancano (prezzi di %s)",ptBR="pelos itens que ainda faltam (preços do %s)",ruRU="за недостающие предметы (цены %s)",koKR="아직 필요한 아이템 (%s 가격)",zhCN="仍缺少的物品（%s价格）",zhTW="仍缺少的物品（%s價格）"},
    ["about"]={deDE="ca.",frFR="env.",esES="aprox.",esMX="aprox.",itIT="circa",ptBR="aprox.",ruRU="около",koKR="약",zhCN="约",zhTW="約"},
    ["Steps: %d"]={deDE="Schritte: %d",frFR="Étapes : %d",esES="Pasos: %d",esMX="Pasos: %d",itIT="Passi: %d",ptBR="Etapas: %d",ruRU="Шагов: %d",koKR="단계: %d",zhCN="步骤：%d",zhTW="步驟：%d"},
    ["Step %d"]={deDE="Schritt %d",frFR="Étape %d",esES="Paso %d",esMX="Paso %d",itIT="Passo %d",ptBR="Etapa %d",ruRU="Шаг %d",koKR="%d단계",zhCN="第%d步",zhTW="第%d步"},
    ["Trash in %s"]={deDE="Trash in %s",frFR="Monstres de %s",esES="Bichos de %s",esMX="Bichos de %s",itIT="Mostri di %s",ptBR="Monstros de %s",ruRU="Обычные противники: %s",koKR="%s 일반 몹",zhCN="%s的小怪",zhTW="%s的小怪"},
    ["World drop"]={deDE="Weltdrop",frFR="Butin du monde",esES="Botín del mundo",esMX="Botín del mundo",itIT="Bottino del mondo",ptBR="Saque do mundo",ruRU="Добыча в мире",koKR="필드 드롭",zhCN="世界掉落",zhTW="世界掉落"},
    ["Helm"]={deDE="Kopf",frFR="Tête",esES="Cabeza",esMX="Cabeza",itIT="Testa",ptBR="Cabeça",ruRU="Голова",koKR="머리",zhCN="头部",zhTW="頭部"},
    ["Shoulders"]={deDE="Schultern",frFR="Épaules",esES="Hombros",esMX="Hombros",itIT="Spalle",ptBR="Ombros",ruRU="Плечи",koKR="어깨",zhCN="肩部",zhTW="肩部"},
    ["Chest"]={deDE="Brust",frFR="Torse",esES="Pecho",esMX="Pecho",itIT="Torso",ptBR="Peito",ruRU="Грудь",koKR="가슴",zhCN="胸部",zhTW="胸部"},
    ["Bracers"]={deDE="Handgelenke",frFR="Poignets",esES="Muñecas",esMX="Muñecas",itIT="Polsi",ptBR="Pulsos",ruRU="Запястья",koKR="손목",zhCN="手腕",zhTW="手腕"},
    ["Belt"]={deDE="Taille",frFR="Taille",esES="Cintura",esMX="Cintura",itIT="Vita",ptBR="Cintura",ruRU="Пояс",koKR="허리",zhCN="腰部",zhTW="腰部"},
    ["Gloves"]={deDE="Hände",frFR="Mains",esES="Manos",esMX="Manos",itIT="Mani",ptBR="Mãos",ruRU="Кисти рук",koKR="손",zhCN="手",zhTW="手"},
    ["Legs"]={deDE="Beine",frFR="Jambes",esES="Piernas",esMX="Piernas",itIT="Gambe",ptBR="Pernas",ruRU="Ноги",koKR="다리",zhCN="腿部",zhTW="腿部"},
    ["Boots"]={deDE="Füße",frFR="Pieds",esES="Pies",esMX="Pies",itIT="Piedi",ptBR="Pés",ruRU="Ступни",koKR="발",zhCN="脚",zhTW="腳"},
}) do
    for locale,text in pairs(texts) do
        A.locales[locale]=A.locales[locale] or {}
        A.locales[locale][key]=A.locales[locale][key] or text
    end
end
