local _, A = ...
local L = A.L

-- PvP page with three side tabs like a dungeon's: Gear, Ranks and How it works.

local CLASSES={"WARRIOR","PALADIN","HUNTER","ROGUE","PRIEST","SHAMAN","MAGE","WARLOCK","DRUID"}
local CLASS_ICONS="Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes"
local SLOT_NAMES={head="Head",shoulder="Shoulder",chest="Chest",wrist="Wrist",waist="Waist",hands="Hands",legs="Legs",feet="Feet"}
local WEAPON_TAGS={axe="axe",mace="mace",sword="sword",dagger="dagger",fist="fist weapon",staff="staff",polearm="polearm",
    bow="bow",gun="gun",crossbow="crossbow"}
local RANK_POINTS_ICON=2022762
-- Emboldened Seals by slot (head, shoulder, chest, wrist, waist, hands, legs, feet).
local SEALS={275241,275229,275238,275240,275244,275239,275242,275243}
-- The weekly "Field of Honor" quests (the season's journey) from Wizzik Dustfizz in Gadgetzan.
local JOURNEY_NPC={name="Wizzik Dustfizz",map={1446,51.9,27.2}}
local JOURNEY={
    {id=96912,week=1,goal="Win 10 duels."},
    {id=96913,week=2,goal="Play 3 Warsong Gulch battles."},
    {id=96914,week=3,goal="Kill 25 players in Warsong Gulch."},
    {id=96915,week=4,goal="Play 3 Arathi Basin battles."},
}
local TABS={
    {key="gear",label="Ranking gear",icon="INV_Chest_Plate04"},
    {key="ranks",label="Ranks",icon="Interface\\PvPRankBadges\\PvPRank14"},
    {key="info",label="How it works",icon="INV_Misc_Book_09"},
}

-- One side tab per battleground (A.pvpBattlegrounds in PvPData.lua), after the three above.
for _,bg in ipairs(A.pvpBattlegrounds or {}) do TABS[#TABS+1]={key=bg.key,label=bg.label,icon=bg.icon,bg=bg} end

local function Side() return UnitFactionGroup("player")=="Alliance" and "A" or "H" end
local function Plain(v) if type(v)=="number" then local ok=pcall(function() return v+0 end) if ok then return v end end end

local function CurrencyInfo(id)
    if not (C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo) then return nil end
    local ok,info=pcall(C_CurrencyInfo.GetCurrencyInfo,id)
    if ok and type(info)=="table" then return info end
end

-- Rank Points this season. Forever keeps the rank as a hidden reputation (faction 2800),
-- shows it like a Renown track and also has a "Rank Points" currency (3468). Which one a
-- build fills is not documented, so every source is read and the highest total wins.
-- A copy of what each source reported goes to A.db.pvpProbe, to check against the game.
local function Fields(t)
    local out={}
    if type(t)~="table" then return tostring(t) end
    for k,v in pairs(t) do
        if type(v)~="table" and type(v)~="function" then
            local ok,text=pcall(tostring,v)
            out[#out+1]=tostring(k).."="..(ok and text or "?")
        end
    end
    table.sort(out)
    return table.concat(out,",")
end

function A.PvPRankPoints()
    local best
    local probe={}
    local function Take(v,source)
        v=Plain(v)
        if v and v>=0 then
            probe[#probe+1]=source.."="..v
            if not best or v>best then best=v end
        end
    end
    local function Try(label,fn,...)
        local ok,a,b,c,d,e,f=pcall(fn,...)
        if ok then
            probe[#probe+1]=label..": "..(type(a)=="table" and Fields(a) or table.concat({tostring(a),tostring(b),tostring(c),tostring(d),tostring(e),tostring(f)},","))
            return a,b,c,d,e,f
        end
        probe[#probe+1]=label..": error"
    end
    -- 1. The currency.
    local info=CurrencyInfo(A.PVP_RANK_CURRENCY)
    if info then
        probe[#probe+1]="currency3468: "..Fields(info)
        Take(info.quantity,"currency") Take(info.totalEarned,"currencyTotal")
    end
    -- 2. The hidden reputation, as a plain reputation.
    if C_Reputation and C_Reputation.GetFactionDataByID then
        local data=Try("faction2800",C_Reputation.GetFactionDataByID,2800)
        if type(data)=="table" then Take(data.currentStanding,"factionStanding") end
    end
    if GetFactionInfoByID then
        local _,_,_,_,_,value=Try("factionInfo2800",GetFactionInfoByID,2800)
        Take(value,"factionValue")
    end
    -- 3. The same faction as a Renown track: rank = renown level, points earned inside it.
    if C_MajorFactions and C_MajorFactions.GetMajorFactionData then
        local data=Try("renown2800",C_MajorFactions.GetMajorFactionData,2800)
        if type(data)=="table" and Plain(data.renownLevel) then
            local level=data.renownLevel
            local base=(level>0 and A.pvpRanks[level]) and A.pvpRanks[level][4] or 0
            Take(base+(Plain(data.renownReputationEarned) or 0),"renown")
        end
    end
    -- 4. Any currency in the list called "Rank Points".
    if C_CurrencyInfo and C_CurrencyInfo.GetCurrencyListSize and C_CurrencyInfo.GetCurrencyListInfo then
        local ok,size=pcall(C_CurrencyInfo.GetCurrencyListSize)
        for i=1,(ok and Plain(size) or 0) do
            local okInfo,row=pcall(C_CurrencyInfo.GetCurrencyListInfo,i)
            local name=okInfo and type(row)=="table" and A.PlainText(row.name)
            if name and (name:find("Rank") or name:find("Honor")) then
                probe[#probe+1]="list: "..name.."="..tostring(row.quantity)
                if name:find("Rank") then Take(row.quantity,"list") end
            end
        end
    end
    -- 5. The old Classic rank functions, in case the client still answers them.
    if UnitPVPRank then Try("UnitPVPRank",UnitPVPRank,"player") end
    if GetPVPRankProgress then Try("GetPVPRankProgress",GetPVPRankProgress) end
    if A.db then A.db.pvpProbe={time=time and time() or 0,best=best,lines=probe} end
    return best
end

function A.PvPHonor()
    local info=CurrencyInfo(A.PVP_HONOR_CURRENCY)
    return info and Plain(info.quantity),info and info.iconFileID
end

function A.PvPRank(points)
    local rank=0
    for i,row in ipairs(A.pvpRanks) do if points>=row[4] then rank=i end end
    return rank
end

local function RankTitle(rank,side)
    if rank<1 then return L["Civilian"] end
    local row=A.pvpRanks[rank]
    return L[side=="A" and row[1] or row[2]]
end
local function RankIcon(rank) return ("Interface\\PvPRankBadges\\PvPRank%02d"):format(math.max(1,math.min(14,rank))) end
local function Icon(file,size) return ("|T%s:%d:%d|t"):format(tostring(file),size or 14,size or 14) end
local function HonorIcon()
    local _,icon=A.PvPHonor()
    return icon or (Side()=="A" and "Interface\\PVPFrame\\PVP-Currency-Alliance" or "Interface\\PVPFrame\\PVP-Currency-Horde")
end

local function MarkIcon(key)
    local id=A.PVP_MARKS[key]
    local icon=id and C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)
    return icon or "Interface\\Icons\\INV_Misc_QuestionMark"
end

-- "<honor> 9,000  <mark> 15"
local function Price(honor,mark,count)
    local text=Icon(HonorIcon()).." "..A.FormatXP(honor)
    if mark then text=text.."  "..Icon(MarkIcon(mark)).." "..count end
    return text
end

local function Request(id)
    if id and C_Item and C_Item.RequestLoadItemDataByID and not A.ItemInfo(id) then pcall(C_Item.RequestLoadItemDataByID,id) end
end

local function SetItems(set,tier)
    local items={}
    for i,id in ipairs(set[tier]) do
        local slot=A.PVP_SLOTS[i]
        Request(id)
        local cost
        if tier=="epic" then
            cost=Icon(RankIcon(A.PVP_SEAL_RANK[i])).." "..L["Rank %d"]:format(A.PVP_SEAL_RANK[i])
            local seal=A.PVP_SEAL_COST[i]
            if seal then cost=cost.."  "..Price(seal) end
        else
            local c=A.PVP_BLUE_COST[i]
            cost=Price(c[1],c[2],c[3])
        end
        items[#items+1]={id=id,quality=tier=="epic" and 4 or 3,tags={slot,"armor",set.armor},costText=cost.."  ·  "..L[SLOT_NAMES[slot]]}
    end
    return items
end

local function Section(content,y,width,title,icon)
    local text=A.PoolText(content,"GameFontNormalLarge",8,y,width-16,(icon and (Icon(icon,18).." ") or "")..title)
    local rule=A.PoolTexture(content,"ARTWORK")
    rule:SetColorTexture(0.85,0.68,0.3,0.35)
    rule:SetSize(width-16,1)
    rule:SetPoint("TOPLEFT",content,"TOPLEFT",8,y-22)
    return y-30
end

local function Paragraph(content,y,width,text,icon)
    local x=12
    if icon then
        local tex=A.PoolTexture(content,"ARTWORK")
        tex:SetSize(16,16)
        tex:SetTexture(icon)
        tex:SetTexCoord(0.07,0.93,0.07,0.93)
        tex:SetPoint("TOPLEFT",content,"TOPLEFT",12,y+1)
        x=34
    end
    local fs=A.PoolText(content,"GameFontHighlightSmall",x,y,width-x-12,text)
    return y-math.max(16,fs:GetStringHeight())-6
end

local function CreatePickButton(parent)
    local button=CreateFrame("Button",nil,parent,"BackdropTemplate")
    button:SetSize(28,28)
    button:SetBackdrop({edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",edgeSize=8})
    button.icon=button:CreateTexture(nil,"ARTWORK")
    button.icon:SetPoint("TOPLEFT",button,"TOPLEFT",3,-3)
    button.icon:SetPoint("BOTTOMRIGHT",button,"BOTTOMRIGHT",-3,3)
    button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square","ADD")
    return button
end

local function PickButton(content,x,y,active,setIcon,tip,onClick,size)
    local button=A.Acquire(content,"pvpPick",CreatePickButton)
    button:SetSize(size or 28,size or 28)
    button:SetPoint("TOPLEFT",content,"TOPLEFT",x,y)
    button.icon:SetTexCoord(0,1,0,1)
    setIcon(button.icon)
    button.icon:SetDesaturated(not active)
    button.icon:SetAlpha(active and 1 or 0.55)
    button:SetBackdropBorderColor(active and 1 or 0.4,active and 0.8 or 0.4,0.25,1)
    button:SetScript("OnClick",onClick)
    button:SetScript("OnEnter",function(self) GameTooltip:SetOwner(self,"ANCHOR_RIGHT") GameTooltip:SetText(tip) GameTooltip:Show() end)
    button:SetScript("OnLeave",function() GameTooltip:Hide() end)
    return button
end

-- Item icon with the item tooltip, for reward rows.
local function ItemIcon(content,x,y,id,size)
    Request(id)
    return A.RewardIcon(content,x,y,{id=id},size or 20)
end

-- Your season: rank, Rank Points and Honor, in the page's top-right corner (beside the
-- "Player vs. Player" heading, outside the scroll), on every tab.
local HEADER_WIDTH,BAR_WIDTH=390,220
local function RankHeader(page)
    if page.rankHeader then return page.rankHeader end
    local h=CreateFrame("Frame",nil,page)
    h:SetSize(HEADER_WIDTH,38)
    h:SetPoint("TOPRIGHT",page,"TOPRIGHT",-30,-6)
    h.badge=h:CreateTexture(nil,"ARTWORK")
    h.badge:SetSize(34,34)
    h.badge:SetPoint("TOPLEFT",h,"TOPLEFT",0,-2)
    h.title=h:CreateFontString(nil,"OVERLAY","GameFontNormal")
    h.title:SetPoint("TOPLEFT",h.badge,"TOPRIGHT",6,1)
    h.title:SetPoint("RIGHT",h,"RIGHT",0,0)
    h.title:SetJustifyH("LEFT")
    h.title:SetWordWrap(false)
    h.title:SetTextColor(1,0.82,0)
    h.line=h:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    h.line:SetPoint("TOPLEFT",h.title,"BOTTOMLEFT",0,-2)
    h.line:SetPoint("RIGHT",h,"RIGHT",0,0)
    h.line:SetJustifyH("LEFT")
    h.line:SetWordWrap(false)
    h.back=h:CreateTexture(nil,"BACKGROUND")
    h.back:SetColorTexture(0,0,0,0.6)
    h.back:SetSize(BAR_WIDTH,5)
    h.back:SetPoint("TOPLEFT",h.line,"BOTTOMLEFT",0,-3)
    h.fill=h:CreateTexture(nil,"ARTWORK")
    h.fill:SetColorTexture(0.85,0.6,0.15,0.9)
    h.fill:SetPoint("TOPLEFT",h.back,"TOPLEFT",0,0)
    h.fill:SetHeight(5)
    page.rankHeader=h
    return h
end
local function Progress(page,mySide)
    local points=A.PvPRankPoints()
    local honor=A.PvPHonor()
    local rank=points and A.PvPRank(points) or 0
    local h=RankHeader(page)
    h.badge:SetTexture(RankIcon(math.max(1,rank)))
    h.badge:SetDesaturated(rank==0)
    h.badge:SetAlpha(rank==0 and 0.4 or 1)
    h.title:SetText(rank>0 and L["Rank %d: %s"]:format(rank,RankTitle(rank,mySide)) or L["Civilian"])
    local nextRow=A.pvpRanks[rank+1]
    local line
    if points then
        line=Icon(RANK_POINTS_ICON).." "..A.FormatXP(points)..(nextRow and ("  ·  "..L["%s more for %s"]:format(A.FormatXP(nextRow[4]-points),RankTitle(rank+1,mySide))) or "")
    else
        line=L["Your Rank Points show here once the game reports them."]
    end
    if honor then line=line.."    "..Icon(HonorIcon()).." "..A.FormatXP(honor).." / "..A.FormatXP(A.PVP_HONOR_CAP) end
    h.line:SetText(line)
    h.back:SetShown(points~=nil)
    h.fill:SetShown(points~=nil)
    if points then
        local from=rank>0 and A.pvpRanks[rank][4] or 0
        local share=nextRow and math.max(0,math.min(1,(points-from)/(nextRow[4]-from))) or 1
        h.fill:SetWidth(math.max(1,BAR_WIDTH*share))
    end
    h:Show()
    return rank,points
end

local function RenderGear(content,y,width,mySide)
    local class=A.db.pvpClass or select(2,UnitClass("player")) or "WARRIOR"
    local side=A.db.pvpSide or mySide
    local x=8
    for _,key in ipairs(CLASSES) do
        PickButton(content,x,y,key==class,function(tex)
            tex:SetTexture(CLASS_ICONS)
            local c=CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[key]
            if c then tex:SetTexCoord(c[1]+0.015,c[2]-0.015,c[3]+0.015,c[4]-0.015) end
        end,(LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[key]) or key,function() A.db.pvpClass=key A.RefreshPvP() end)
        x=x+32
    end
    x=x+16
    for _,s in ipairs({"A","H"}) do
        PickButton(content,x,y,s==side,function(tex)
            tex:SetTexture(s=="A" and "Interface\\Icons\\INV_BannerPVP_02" or "Interface\\Icons\\INV_BannerPVP_01")
            tex:SetTexCoord(0.07,0.93,0.07,0.93)
        end,s=="A" and L["Alliance"] or L["Horde"],function() A.db.pvpSide=s A.RefreshPvP() end)
        x=x+32
    end
    y=y-38
    local found=false
    for _,set in ipairs(A.pvpSets) do
        if set.class==class and set.side==side then
            found=true
            local prefix=side=="A" and L["Field Marshal's"] or L["Warlord's"]
            local head=A.PoolText(content,"GameFontNormal",10,y,width-20,prefix.." "..set.set..(set.spec~="" and (" · "..L[set.spec]) or ""))
            head:SetTextColor(1,0.82,0)
            y=y-18
            y=A.LootGrid(content,4,y,width-8,SetItems(set,"blue"))-4
            A.PoolText(content,"GameFontDisableSmall",12,y,width-24,Icon(RankIcon(13)).." "..L["Epic: the blue piece plus the Emboldened Seal of the rank shown"])
            y=A.LootGrid(content,4,y-16,width-8,SetItems(set,"epic"))-10
        end
    end
    if not found then y=Paragraph(content,y,width,L["No PvP set known for this class yet."]) end
    y=Section(content,y,width,L["Rank 14 weapons"],RankIcon(14))
    local weapons={}
    for _,w in ipairs(A.pvpWeapons) do
        if w.side==side then
            local tags,price
            local loc=C_Item and C_Item.GetItemInfoInstant and select(4,C_Item.GetItemInfoInstant(w.id))
            if w.kind=="shield" then tags={"off hand","armor","shield"} price=A.PVP_WEAPON_COST.offhand
            elseif w.kind=="offhand" then tags={"held in off-hand","armor"} price=A.PVP_WEAPON_COST.offhand
            elseif loc=="INVTYPE_2HWEAPON" or w.kind=="staff" or w.kind=="polearm" then tags={"two-hand","weapon",WEAPON_TAGS[w.kind]} price=A.PVP_WEAPON_COST.twohand
            elseif w.kind=="bow" or w.kind=="gun" or w.kind=="crossbow" then tags={"ranged","weapon",WEAPON_TAGS[w.kind]} price=A.PVP_WEAPON_COST.onehand
            else tags={"one-hand","weapon",WEAPON_TAGS[w.kind]} price=A.PVP_WEAPON_COST.onehand end
            local item={id=w.id,quality=4,tags=tags,costText=Price(price[1],price[2],price[3])}
            local ok,can=pcall(A.ClassCanEquip,item,class)
            local caster=class=="MAGE" or class=="PRIEST" or class=="WARLOCK" or class=="DRUID" or class=="SHAMAN" or class=="PALADIN"
            if (ok and can) or (w.kind=="offhand" and caster) then Request(w.id) weapons[#weapons+1]=item end
        end
    end
    return A.LootGrid(content,4,y,width-8,weapons)-8
end

local function RenderRanks(content,y,width,mySide,rank,points)
    y=Section(content,y,width,L["Ranks"],RankIcon(14))
    -- Header icons: rank points for this rank, total, earliest week, what it unlocks.
    local heads={{40,""},{200,Icon(RANK_POINTS_ICON).." "..L["Rank"]},{262,Icon(RANK_POINTS_ICON).." "..L["Total"]},{330,Icon("Interface\\Icons\\INV_Misc_PocketWatch_01").." "..L["Week"]},{385,L["Unlocks"]}}
    for _,h in ipairs(heads) do local fs=A.PoolText(content,"GameFontDisableSmall",h[1],y,130,h[2]) fs:SetWordWrap(false) end
    y=y-18
    local side=A.db.pvpSide or mySide
    -- Item rewards per rank, shown as icons with their tooltips.
    local byRank={}
    for _,row in ipairs(A.pvpRankItems) do
        byRank[row[1]]=byRank[row[1]] or {}
        local id=side=="A" and row[2] or row[3]
        local dup=false
        for _,v in ipairs(byRank[row[1]]) do if v==id then dup=true end end
        if not dup then table.insert(byRank[row[1]],id) end
    end
    local sealRanks={}
    for i,r in ipairs(A.PVP_SEAL_RANK) do sealRanks[r]=sealRanks[r] or {} table.insert(sealRanks[r],SEALS[i]) end
    for i,row in ipairs(A.pvpRanks) do
        local reached=points and rank>=i
        local nextOne=points and rank+1==i
        local r,g,b
        if reached then r,g,b=0.55,0.55,0.55 elseif nextOne then r,g,b=1,0.82,0 else r,g,b=0.85,0.85,0.85 end
        local badge=A.PoolTexture(content,"ARTWORK")
        badge:SetSize(18,18)
        badge:SetTexture(RankIcon(i))
        badge:SetPoint("TOPLEFT",content,"TOPLEFT",14,y+3)
        badge:SetDesaturated(reached and true or false)
        if reached then
            local check=A.PoolTexture(content,"OVERLAY")
            check:SetSize(14,14)
            check:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
            check:SetPoint("TOPLEFT",content,"TOPLEFT",24,y-4)
        end
        for _,cell in ipairs({{40,RankTitle(i,side),155},{200,A.FormatXP(row[3]),58},{262,A.FormatXP(row[4]),64},{330,tostring(row[5]),50}}) do
            local fs=A.PoolText(content,"GameFontHighlightSmall",cell[1],y,cell[3],cell[2])
            fs:SetWordWrap(false)
            fs:SetTextColor(r,g,b)
        end
        local x=385
        local ids=byRank[i] or sealRanks[i]
        if i==14 then
            -- Rank 14: the weapons. One of them stands for the lot.
            for _,w in ipairs(A.pvpWeapons) do if w.side==side then ids={w.id} break end end
        end
        for _,id in ipairs(ids or {}) do ItemIcon(content,x,y+4,id,20) x=x+23 end
        if not ids then
            local fs=A.PoolText(content,"GameFontHighlightSmall",x,y,width-x-8,L[row[6]])
            fs:SetTextColor(r,g,b)
        end
        y=y-25
    end
    return Paragraph(content,y-4,width,L["Week: the earliest week of a season you can reach the rank, because of the weekly cap."],"Interface\\Icons\\INV_Misc_PocketWatch_01")
end

local function QuestState(id)
    local log=C_QuestLog
    if log and log.IsQuestFlaggedCompleted and log.IsQuestFlaggedCompleted(id) then return "done" end
    if log and log.IsOnQuest and log.IsOnQuest(id) then return "log" end
    return nil
end

local function RenderInfo(content,y,width)
    -- The season's weekly quests.
    y=Section(content,y,width,L["Weekly PvP quest: Field of Honor"],"Interface\\GossipFrame\\AvailableQuestIcon")
    local npc=A.PoolText(content,"GameFontHighlight",12,y,width-150,L["From %s in Gadgetzan, Tanaris. A new step every week of the season; it gives Honor and Rank Points."]:format(JOURNEY_NPC.name))
    local pin=A.Acquire(content,"pvpMapPin",function(parent)
        local b=CreateFrame("Button",nil,parent,"UIPanelButtonTemplate")
        b:SetSize(110,22)
        return b
    end)
    pin:SetPoint("TOPRIGHT",content,"TOPRIGHT",-10,y+2)
    pin:SetText(L["Show on map"])
    pin:SetScript("OnClick",function() A.ShowMap(JOURNEY_NPC.map,JOURNEY_NPC.name) end)
    y=y-math.max(16,npc:GetStringHeight())-8
    -- Steps we know, plus whatever Field of Honor step is in your quest log right now.
    local steps={}
    for _,step in ipairs(JOURNEY) do steps[#steps+1]={id=step.id,week=step.week,title=L["Week %d"]:format(step.week),goal=L[step.goal]} end
    if C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetInfo then
        for i=1,C_QuestLog.GetNumQuestLogEntries() or 0 do
            local info=C_QuestLog.GetInfo(i)
            local title=info and A.PlainText(info.title)
            if title and title:find("Field of Honor",1,true) then
                local known=false
                local week=tonumber(title:match("(%d+)%s*$"))
                for _,s in ipairs(steps) do
                    -- The quest in the log is the real step for its week, whatever id we guessed.
                    if s.id==info.questID or (week and s.week==week) then s.id=info.questID known=true end
                end
                if not known then steps[#steps+1]={id=info.questID,title=title:gsub("^Field of Honor:%s*",""),goal=""} end
            end
        end
    end
    for _,step in ipairs(steps) do
        local state=QuestState(step.id)
        local mark=state=="done" and Icon("Interface\\RaidFrame\\ReadyCheck-Ready",16)
            or state=="log" and Icon("Interface\\GossipFrame\\ActiveQuestIcon",16)
            or Icon("Interface\\GossipFrame\\AvailableQuestIcon",16)
        local head=A.PoolText(content,"GameFontNormal",14,y,width-28,mark.." "..step.title..(step.goal~="" and ("  ·  |cffffffff"..step.goal.."|r") or ""))
        if state=="done" then head:SetTextColor(0.55,0.55,0.55) end
        y=y-20
        if state=="log" and C_QuestLog.GetQuestObjectives then
            local ok,objectives=pcall(C_QuestLog.GetQuestObjectives,step.id)
            for _,o in ipairs(ok and objectives or {}) do
                local text=A.PlainText(o.text)
                if text then
                    local fs=A.PoolText(content,"GameFontHighlightSmall",38,y,width-50,(o.finished and Icon("Interface\\RaidFrame\\ReadyCheck-Ready",12).." " or "- ")..text)
                    if o.finished then fs:SetTextColor(0.55,0.55,0.55) end
                    y=y-16
                end
            end
            y=y-2
        end
    end
    y=y-6
    y=Section(content,y,width,L["How ranking works"],"Interface\\Icons\\INV_Misc_Book_09")
    for _,line in ipairs({
        {RANK_POINTS_ICON,L["PvP in Forever runs on two separate tracks. Rank Points move you up the ranks, from Private or Scout at rank 1 to Grand Marshal or High Warlord at rank 14. Honor is the money you spend at the PvP vendors. Buying gear with Honor never costs you rank, and ranking up never uses up your Honor."]},
        {"Interface\\Icons\\INV_Sword_27",L["You earn both by playing PvP: battlegrounds, PvP quests and the weekly Field of Honor quest further down. The battleground that has its holiday week gives extra. Killing enemy players also gives Honor, so world PvP is never wasted."]},
        {RankIcon(14),L["Unlike the old Classic system, this is not a ladder against other players. Every rank simply costs a fixed number of points, other people can't push you down, and you don't lose points if you take a week off. Rank 14 takes 24,750 Rank Points in total."]},
        {"Interface\\Icons\\INV_Misc_PocketWatch_01",L["There is a weekly limit, so nobody can race to the top in a few days: in the first week of a season you can reach rank 3, and rank 14 is possible from week 9. If you miss a week you can catch up, because the limit keeps growing. The Ranks tab shows the earliest week for every rank."]},
        {"Interface\\Icons\\Spell_Holy_SealOfMight",L["Ranks belong to a season. When a new season starts, everybody begins again at rank 1, with the same rewards to earn."]},
        {HonorIcon(),L["Gear works in two steps. First buy the blue set with Honor and Marks of Honor; anyone can do that, no rank needed. Every piece also takes the marks of one battleground: Warsong Gulch for wrists, gloves and legs, Arathi Basin for shoulders, chest and belt, Alterac Valley for the helm, Darkspear Islands for the boots. Then turn each piece into its epic version with an Emboldened Seal, and those seals need a rank: bracers and belt at rank 8, boots at 9, gloves at 10, legs and shoulders at 12, helm and chest at 13. The epic weapons come at rank 14. The Gear tab shows the sets for every class and spec."]},
        {"Interface\\Icons\\INV_Misc_Coin_01",L["Everything is sold by the PvP vendors in Orgrimmar, Stormwind and Dalaran. Reaching a rank doesn't hand you the items: it unlocks them at the vendor, and you pay with Honor, plus Marks of Honor for the blue pieces and the weapons. A battleground win gives 3 marks of that battleground and a loss gives 1. Honor stops at 25,000, so spend some before you hit the cap."]},
    }) do y=Paragraph(content,y,width,line[2],line[1]) end
    y=y-4

    return y-4
end

-- A battleground: what it is, your standing with its faction and what the faction sells.
local function FactionByID(id)
    for _,f in ipairs(A.factions or {}) do if f.id==id then return f end end
end
local function RenderBattleground(content,y,width,bg,mySide)
    local faction=FactionByID(bg[mySide])
    y=Section(content,y,width,L[bg.label],"Interface\\Icons\\"..bg.icon)
    y=Paragraph(content,y,width,Icon("Interface\\Icons\\INV_BannerPVP_0"..(mySide=="A" and "2" or "1")).." "..L[bg.size].."  ·  "..L[bg.goal])
    if not faction then return Paragraph(content,y,width,L["No reputation data for this battleground yet."]) end
    local standing=A.FactionStanding(faction.id)
    local name=faction.name and L[faction.name] or ""
    local line
    if standing then
        local r,g,b=A.StandingColor(standing.reaction)
        line=("%s  ·  |cff%02x%02x%02x%s|r"):format(name,r*255,g*255,b*255,A.StandingLabel(standing.reaction))
        if standing.max and standing.max>0 then line=line.."  "..A.FormatXP(standing.value).." / "..A.FormatXP(standing.max) end
    else
        line=name.."  ·  |cff999999"..L["Not met yet"].."|r"
    end
    local head=A.PoolText(content,"GameFontNormalLarge",12,y,width-24,line)
    y=y-26
    if standing and standing.max and standing.max>0 then
        local back=A.PoolTexture(content,"BACKGROUND")
        back:SetColorTexture(0,0,0,0.6)
        back:SetSize(260,7)
        back:SetPoint("TOPLEFT",content,"TOPLEFT",12,y+4)
        local r,g,b=A.StandingColor(standing.reaction)
        local fill=A.PoolTexture(content,"ARTWORK")
        fill:SetColorTexture(r,g,b,0.9)
        fill:SetSize(math.max(1,260*math.min(1,standing.value/standing.max)),7)
        fill:SetPoint("TOPLEFT",back,"TOPLEFT",0,0)
        y=y-12
    end
    if A.RenderFactionRewards then y=A.RenderFactionRewards(content,faction,y-4,width,true) end
    return y
end

local function RenderPvP(page)
    local content=page.content
    A.WipeChildren(content)
    local width=math.max(420,page.scroll:GetWidth()-4)
    content:SetWidth(width)
    local mySide=Side()
    local rank,points=Progress(page,mySide)
    local y=-6
    local tab=A.db.pvpTab or "gear"
    local bg
    for _,t in ipairs(TABS) do if t.key==tab then bg=t.bg end end
    if tab=="ranks" then y=RenderRanks(content,y,width,mySide,rank,points)
    elseif tab=="info" then y=RenderInfo(content,y,width)
    elseif bg then y=RenderBattleground(content,y,width,bg,mySide)
    else y=RenderGear(content,y,width,mySide) end
    content:SetHeight(math.max(1,-y+10))
    for key,t in pairs(page.tabs or {}) do t:SetSelected(key==tab) end
end

function A.RefreshPvP()
    local f=A.frame
    local page=f and f.pvpPage
    if not page or not page:IsShown() then return end
    RenderPvP(page)
    page.scroll:UpdateScrollChildRect()
    if page.scroll.SyncScrollBar then page.scroll:SyncScrollBar() end
end

function A.CreatePvPPage(f)
    local page=CreateFrame("Frame",nil,f.Inset)
    page:SetAllPoints(f.Inset)
    page:Hide()
    f.pvpPage=page
    local heading=page:CreateFontString(nil,"OVERLAY",A.FontObject("GameFontNormalLarge2","GameFontNormalLarge"))
    heading:SetPoint("TOPLEFT",page,"TOPLEFT",22,-16)
    heading:SetText(L["Player vs. Player"])
    page.scroll=A.CreateScrollFrame(page)
    page.scroll:SetPoint("TOPLEFT",page,"TOPLEFT",8,-46)
    page.scroll:SetPoint("BOTTOMRIGHT",page,"BOTTOMRIGHT",-26,6)
    local content=CreateFrame("Frame",nil,page.scroll)
    content:SetSize(600,1)
    page.scroll:SetScrollChild(content)
    page.content=content
    page.tabs={}
    for i,info in ipairs(TABS) do
        local tab=A.CreateSideTab(f,page,{label=info.label,icon=info.icon},i)
        tab:SetScript("OnClick",function()
            A.db.pvpTab=info.key~="gear" and info.key or nil
            page.scroll:SetVerticalScroll(0)
            A.RefreshPvP()
        end)
        page.tabs[info.key]=tab
    end
    page.ApplyLayout=function() if page:IsShown() then A.RefreshPvP() end end
    page:SetScript("OnShow",function() A.RefreshPvP() end)
    local watch=CreateFrame("Frame")
    watch:RegisterEvent("CURRENCY_DISPLAY_UPDATE")
    watch:RegisterEvent("UPDATE_FACTION")
    watch:RegisterEvent("QUEST_LOG_UPDATE")
    -- Quest and currency events come in bursts: redraw once, a moment later.
    watch:RegisterEvent("PLAYER_ENTERING_WORLD")
    watch:SetScript("OnEvent",function(_,event)
        if event=="PLAYER_ENTERING_WORLD" then
            -- Record what the game reports for the rank, a moment after login.
            if C_Timer and C_Timer.After then C_Timer.After(5,function() pcall(A.PvPRankPoints) end) end
            return
        end
        if not page:IsShown() or page.pending then return end
        page.pending=true
        local function Run() page.pending=nil A.RefreshPvP() end
        if C_Timer and C_Timer.After then C_Timer.After(0.3,Run) else Run() end
    end)
end

-- The weekly goals in the other languages (the quest titles come from the client).
for key,texts in pairs({
    ["Win 10 duels."]={deDE="Gewinne 10 Duelle.",frFR="Gagnez 10 duels.",esES="Gana 10 duelos.",esMX="Gana 10 duelos.",itIT="Vinci 10 duelli.",ptBR="Vença 10 duelos.",ruRU="Победите в 10 дуэлях.",koKR="결투에서 10번 승리하세요.",zhCN="赢得10场决斗。",zhTW="贏得10場決鬥。"},
    ["Play 3 Warsong Gulch battles."]={deDE="Spiele 3 Schlachten in der Kriegshymnenschlucht.",frFR="Jouez 3 batailles au goulet des Chanteguerres.",esES="Juega 3 batallas en la Garganta Grito de Guerra.",esMX="Juega 3 batallas en la Garganta Grito de Guerra.",itIT="Gioca 3 battaglie nella Forra dei Cantaguerra.",ptBR="Jogue 3 batalhas na Ravina Brado Guerreiro.",ruRU="Сыграйте 3 битвы в Ущелье Песни Войны.",koKR="전쟁노래 협곡 전투를 3번 하세요.",zhCN="参加3场战歌峡谷战斗。",zhTW="參加3場戰歌峽谷戰鬥。"},
    ["Play 3 Arathi Basin battles."]={deDE="Spiele 3 Schlachten im Arathibecken.",frFR="Jouez 3 batailles au bassin Arathi.",esES="Juega 3 batallas en la Cuenca de Arathi.",esMX="Juega 3 batallas en la Cuenca de Arathi.",itIT="Gioca 3 battaglie nel Bacino di Arathi.",ptBR="Jogue 3 batalhas na Bacia Arathi.",ruRU="Сыграйте 3 битвы в Низине Арати.",koKR="아라시 분지 전투를 3번 하세요.",zhCN="参加3场阿拉希盆地战斗。",zhTW="參加3場阿拉希盆地戰鬥。"},
    ["Kill 25 players in Warsong Gulch."]={deDE="Töte 25 Spieler in der Kriegshymnenschlucht.",frFR="Tuez 25 joueurs au goulet des Chanteguerres.",esES="Mata a 25 jugadores en la Garganta Grito de Guerra.",esMX="Mata a 25 jugadores en la Garganta Grito de Guerra.",itIT="Uccidi 25 giocatori nella Forra dei Cantaguerra.",ptBR="Mate 25 jogadores na Ravina Brado Guerreiro.",ruRU="Убейте 25 игроков в Ущелье Песни Войны.",koKR="전쟁노래 협곡에서 플레이어 25명을 처치하세요.",zhCN="在战歌峡谷击杀25名玩家。",zhTW="在戰歌峽谷擊殺25名玩家。"},
}) do
    for locale,text in pairs(texts) do
        A.locales[locale]=A.locales[locale] or {}
        A.locales[locale][key]=A.locales[locale][key] or text
    end
end
