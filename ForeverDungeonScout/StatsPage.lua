local _, A = ...
local L = A.L
-- Stats tab.

local TILE_HEIGHT=46
local TABLE_ROW=20
local QUALITY_LABELS={[0]="Poor items","Common items","Uncommon items","Rare items","Epic items","Legendary items"}
local MOB_COLORS={{"gray",0.62,0.62,0.62,"Grey"},{"green",0.25,0.75,0.25,"Green"},{"yellow",1,0.82,0,"Yellow"},{"orange",1,0.5,0.25,"Orange"},{"red",1,0.12,0.12,"Red"}}

local function Hex(color)
    color=color or "d5b773"
    return tonumber(color:sub(1,2),16)/255,tonumber(color:sub(3,4),16)/255,tonumber(color:sub(5,6),16)/255
end

local function HideTip() GameTooltip:Hide() end
local function Tip(owner,title,lines)
    GameTooltip:SetOwner(owner,"ANCHOR_RIGHT")
    GameTooltip:SetText(title)
    for _,line in ipairs(lines or {}) do
        if type(line)=="table" then
            if GameTooltip.AddDoubleLine then GameTooltip:AddDoubleLine(tostring(line[1]),tostring(line[2]),1,0.82,0.25,1,1,1)
            else GameTooltip:AddLine(tostring(line[1])..": "..tostring(line[2]),1,1,1) end
        else GameTooltip:AddLine(line,1,1,1,true) end
    end
    GameTooltip:Show()
end

local function DateFn(...) return (date or os.date)(...) end
local function SameDay(a,b) return DateFn("%Y%m%d",a)==DateFn("%Y%m%d",b) end
local function Clock(t) return DateFn("%H:%M",t) end
local WEEKDAYS={"Sunday","Monday","Tuesday","Wednesday","Thursday","Friday","Saturday"}
local function DayText(t)
    local now=A.StatsNow()
    if SameDay(t,now) then return L["Today"] end
    if SameDay(t,now-86400) then return L["Yesterday"] end
    local d=DateFn("*t",t)
    return L[WEEKDAYS[d.wday] or "Sunday"]..", "..DateFn("%d.%m.",t)
end
local function DateText(t)
    if not t then return "" end
    return DayText(t).." "..Clock(t)
end
local function Ago(t)
    if not t or t<=0 then return "" end
    local now=A.StatsNow()
    if SameDay(t,now) then return L["today"] end
    if SameDay(t,now-86400) then return L["yesterday"] end
    return L["%d days ago"]:format(math.max(2,math.floor((now-t)/86400)))
end

local function ShortMoney(copper)
    copper=math.floor(copper or 0)
    if math.abs(copper)>=10000 then copper=copper-(copper%100) end
    return A.StatsMoney(copper)
end

-- Per-hour gold rounded to its largest coin: 5g 50s an hour reads 6g.
local function HourMoney(copper)
    copper=copper or 0
    local size=math.abs(copper)>=10000 and 10000 or math.abs(copper)>=100 and 100 or 1
    return A.StatsMoney(math.floor(copper/size+0.5)*size)
end

-- The period is not remembered: the page always opens on the last 7 days (on everything when
-- those are empty), so runs never seem to be gone. Whole hours keep the caches useful.
local function Since()
    local page=A.frame and A.frame.statsPage
    local period=page and page.period
    local now=A.StatsNow()
    if period=="today" then
        local d=DateFn("*t",now)
        return now-((d.hour or 0)*3600+(d.min or 0)*60+(d.sec or 0))
    elseif period=="week" then
        return math.floor(now/3600)*3600-7*86400
    end
end
-- Loot always counts all time.
local function Filter(area)
    return {area=area,char=A.db.statsChar,since=Since()}
end

local function Confirm(text,onAccept)
    if not (StaticPopup_Show and StaticPopupDialogs) then return end
    StaticPopupDialogs.FDS_STATS_CONFIRM=StaticPopupDialogs.FDS_STATS_CONFIRM or {
        text="%s",button1=YES or "Yes",button2=NO or "No",timeout=0,whileDead=true,hideOnEscape=true,preferredIndex=3,
        OnAccept=function(_,data) if type(data)=="function" then data() end end,
    }
    StaticPopup_Show("FDS_STATS_CONFIRM",text,nil,onAccept)
end

A.StatsConfirm=Confirm

local function RunCount(n) return n==1 and L["1 run"] or L["%d runs"]:format(n) end

local function CharInfo(key) return A.statsDB and A.statsDB.chars[key] or {} end
local function ClassColor(class)
    local color=class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if color then
        if color.colorStr then return "|c"..color.colorStr end
        return ("|cff%02x%02x%02x"):format(math.floor(color.r*255),math.floor(color.g*255),math.floor(color.b*255))
    end
    return "|cffe0e0e0"
end
-- Full name ("Kushen Moon") when known; characters that still share a name get their class.
local function CharName(key)
    local info=CharInfo(key)
    local name=info.fullName or info.name or "?"
    for other,data in pairs(A.statsDB and A.statsDB.chars or {}) do
        if other~=key and (data.fullName or data.name)==name then
            local class=info.class and LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[info.class] or info.class
            return class and (name.." ("..class..")") or name
        end
    end
    return name
end
A.StatsCharName=CharName
local function CharLabel(key,level)
    local info=CharInfo(key)
    level=level or info.level
    return ClassColor(info.class)..CharName(key).."|r"..(level and (" |cffb0b0b0"..level.."|r") or "")
end

-- Section headings in the same type as the quest titles on the dungeon pages.
local function Heading(content,y,width,text,note)
    A.PoolText(content,"GameFontNormal",10,y,width-20,text)
    if note then
        local right=A.PoolText(content,"GameFontHighlight",10,y,width-20,note,"RIGHT")
        right:SetWordWrap(false)
    end
    return y-24
end

local function ItemReward(id,link)
    local info=A.statsRuntime.itemBoss and A.statsRuntime.itemBoss[id]
    local reward=info and info.item or {id=id}
    if link then
        local copy={}
        for k,v in pairs(reward) do copy[k]=v end
        copy.link=link
        copy.name=nil
        return copy
    end
    return reward
end

local function ItemQuality(id,fallback)
    local _,_,q=A.ItemInfo(id)
    if type(q)~="number" then local info=ItemReward(id) q=info.quality end
    return type(q)=="number" and q or fallback or 1
end

local function Icon(content,x,y,size,item)
    local icon=A.RewardIcon(content,x,y,ItemReward(item.id,item.link),size)
    if not icon.statsCount then
        icon.statsCount=icon:CreateFontString(nil,"OVERLAY","NumberFontNormalSmall")
        icon.statsCount:SetPoint("BOTTOMRIGHT",icon,"BOTTOMRIGHT",-1,2)
        icon.statsCount:SetJustifyH("RIGHT")
    end
    icon.statsCount:SetText(item.count and item.count>1 and tostring(item.count) or "")
    icon.statsCount:Show()
    icon:SetAlpha(item.q==0 and 0.45 or 1)
    if icon.icon.SetDesaturated then icon.icon:SetDesaturated(item.q==0) end
    return icon
end

local function IconFlow(content,x,y,right,size,items)
    local step=size+4
    local perRow=math.max(1,math.floor((right-x+4)/step))
    for i,item in ipairs(items) do
        Icon(content,x+((i-1)%perRow)*step,y-math.floor((i-1)/perRow)*step,size,item)
    end
    if #items==0 then return y end
    return y-math.ceil(#items/perRow)*step
end

local function SortedItems(map,minQuality,links)
    local list={}
    for id,value in pairs(map) do
        local count=type(value)=="table" and value.count or value
        local q=ItemQuality(id,type(value)=="table" and value.q or nil)
        if q>=(minQuality or 0) then
            local rest=count
            for _,variant in pairs(type(value)=="table" and value.links or {}) do
                list[#list+1]={id=id,count=variant.count,q=q,link=variant.link}
                rest=rest-(variant.count or 0)
            end
            if rest>0 then list[#list+1]={id=id,count=rest,q=q,link=links and links[id]} end
        end
    end
    table.sort(list,function(a,b)
        if a.q~=b.q then return a.q>b.q end
        if a.count~=b.count then return a.count>b.count end
        return a.id<b.id
    end)
    return list
end

-- Column layouts were drawn for 560 px; the page is now full width.
local CONTENT_WIDTH=A.FRAME_WIDTH-10-16-24
-- Molten Core's loading screen (LoadingScreens 192).
local STATS_ART=131851
local function QualityLine(quality,value)
    local rgb=A.qualityColors[quality+1] or A.qualityColors[2]
    return {("|cff%02x%02x%02x%s|r"):format(math.floor(rgb[1]*255),math.floor(rgb[2]*255),math.floor(rgb[3]*255),L[QUALITY_LABELS[quality]]),value}
end
local function GoldTile(s)
    local net=s.money-s.spent
    local parts=s.worthParts or {}
    local tip={{L["Looted and received"],A.StatsMoney(s.money)},{L["Spent"],A.StatsMoney(-s.spent)},{L["Loot value"],A.StatsMoney(s.worth or s.vendor)}}
    if (parts.ah or 0)>0 then tip[#tip+1]={"  "..L["at Auction House prices"],A.StatsMoney(parts.ah)} end
    if (parts.de or 0)>0 then tip[#tip+1]={"  "..L["as disenchant shards"],A.StatsMoney(parts.de)} end
    if (parts.vendor or 0)>0 then tip[#tip+1]={"  "..L["at vendor prices"],A.StatsMoney(parts.vendor)} end
    tip[#tip+1]={L["Items at vendor price"],A.StatsMoney(s.vendor)}
    for quality=5,0,-1 do
        if (s.vendorQuality[quality] or 0)>0 then tip[#tip+1]=QualityLine(quality,"  "..A.StatsMoney(s.vendorQuality[quality])) end
    end
    if s.unpriced>0 then tip[#tip+1]=L["%d items without a known vendor price are not included."]:format(s.unpriced) end
    if s.deleted>0 then tip[#tip+1]={"|cffff7777"..L["Deleted items"].."|r",s.deleted.." · "..A.StatsMoney(s.deletedValue)} end
    if s.used>0 then tip[#tip+1]={"|cffffd36b"..L["Used items"].."|r",s.used.." · "..A.StatsMoney(s.usedValue)} end
    return {L["Gold"],ShortMoney(net+(s.worth or s.vendor)),tip}
end
-- Consumables used in the run (food, drink, potions, elixirs...) and what they cost: the
-- Auction House price, else about what a vendor charges.
local function ConsumablesTile(run)
    local cost,items,unpriced=0,0,0
    if A.RunConsumedCost then cost,items,unpriced=A.RunConsumedCost(run) end
    local tip={}
    local list={}
    for id,entry in pairs(run.consumed or {}) do list[#list+1]={id=tonumber(id),count=entry.count or 0} end
    table.sort(list,function(a,b) return a.count>b.count end)
    for n,e in ipairs(list) do
        if n>12 then break end
        local info=(C_Item and C_Item.GetItemInfo) or GetItemInfo
        local name,_,_,_,_,_,_,_,_,icon
        if info then name,_,_,_,_,_,_,_,_,icon=info(e.id) end
        icon=icon or (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(e.id))
        tip[#tip+1]={(icon and ("|T"..icon..":14:14|t ") or "")..(name or ("item "..e.id)),"x"..e.count}
    end
    if #list==0 then tip[#tip+1]=L["Nothing used yet."] end
    if unpriced>0 then tip[#tip+1]=L["%d without a known price are not included."]:format(unpriced) end
    return {L["Consumables"],items>0 and (cost>0 and ShortMoney(cost) or tostring(items)) or "0",tip}
end
local function ItemsTile(s)
    local items,tip=0,{}
    for quality=5,0,-1 do
        if (s.quality[quality] or 0)>0 then items=items+s.quality[quality] tip[#tip+1]=QualityLine(quality,A.StatsNumber(s.quality[quality])) end
    end
    if s.deleted>0 then tip[#tip+1]={"|cffff7777"..L["Deleted"].."|r",s.deleted.." · "..A.StatsMoney(s.deletedValue)} end
    if s.used>0 then tip[#tip+1]={"|cffffd36b"..L["Used"].."|r",s.used.." · "..A.StatsMoney(s.usedValue)} end
    return {L["Items looted"],A.StatsNumber(items),tip}
end
local function MobsTile(s)
    local tip,bar,colored={}, {},0
    for _,entry in ipairs(MOB_COLORS) do colored=colored+(s.mobs.colors[entry[1]] or 0) end
    for _,entry in ipairs(MOB_COLORS) do
        local n=s.mobs.colors[entry[1]]
        if n then
            tip[#tip+1]={("|cff%02x%02x%02x%s|r"):format(math.floor(entry[2]*255),math.floor(entry[3]*255),math.floor(entry[4]*255),L[entry[5]]),("%d (%d%%)"):format(n,math.floor(n/colored*100+0.5))}
            bar[#bar+1]={entry[2],entry[3],entry[4],n}
        end
    end
    local low,high,common,most
    for level,n in pairs(s.mobs.levels or {}) do
        local lv=tonumber(level)
        if lv then
            low,high=math.min(low or lv,lv),math.max(high or lv,lv)
            if not most or n>most then common,most=lv,n end
        end
    end
    if low then tip[#tip+1]={L["Levels"],(low==high and tostring(low) or (low.."–"..high))..(common and low~=high and ("  ("..L["mostly %d"]:format(common)..")") or "")} end
    if s.mobs.elite>0 then tip[#tip+1]={L["Elites"],s.mobs.elite} end
    if (s.mobs.rare or 0)>0 then tip[#tip+1]={L["Rare"],s.mobs.rare} end
    tip[#tip+1]={L["Gave you XP"],s.mobs.xp}
    return {L["Mobs killed"],A.StatsNumber(s.mobs.n),tip,bar}
end
local function XPTile(s,runs,run)
    local tip={}
    local share,perLevel
    if run then share,perLevel=A.RunLevelShare(run) end
    if share then tip[#tip+1]={L["Share of the level"],("%.1f%%"):format(share)} if perLevel then tip[#tip+1]={L["Runs per level"],perLevel} end end
    tip[#tip+1]={L["From kills"],A.StatsNumber(math.max(0,s.xp-s.questXP))}
    if s.rested>0 then tip[#tip+1]={"|cffb48cff"..L["Rested bonus"].."|r",A.StatsNumber(s.rested)} tip[#tip+1]={L["Without rested"],A.StatsNumber(s.xp-s.rested)} end
    tip[#tip+1]={L["From quests"],A.StatsNumber(s.questXP+s.outsideQuestXP)}
    if s.outsideQuestXP>0 then tip[#tip+1]={L["  turned in outside"],A.StatsNumber(s.outsideQuestXP)} end
    if runs and s.runs>1 then tip[#tip+1]={L["Per run"],A.StatsNumber(s.avgXP)} end
    if s.levels>0 then tip[#tip+1]={L["Levels gained"],s.levels} end
    return {L["XP"],A.StatsNumber(s.xp+s.outsideQuestXP),tip}
end

local function PartyLine(content,y,width,members,withRuns)
    if #members==0 then return y end
    y=Heading(content,y,width,withRuns and L["Grouped with"] or L["Group"],L["%d players"]:format(#members))
    local names={}
    for i=1,math.min(#members,40) do
        local m=members[i]
        names[i]=ClassColor(m.class)..m.name.."|r"..(m.level and (" |cffb0b0b0"..m.level.."|r") or "")..(withRuns and m.runs>1 and (" |cff9b9b9b×"..m.runs.."|r") or "")
    end
    local text=A.PoolText(content,"GameFontHighlightSmall",12,y,width-24,table.concat(names,",  "))
    text:SetSpacing(3)
    return y-text:GetStringHeight()-12
end

local function LootSection(content,y,width,items,title,note)
    if #items==0 then return y end
    y=Heading(content,y,width,title,note)
    local shown={}
    for i=1,math.min(#items,60) do shown[i]=items[i] end
    y=IconFlow(content,12,y,width-10,28,shown)
    if #items>60 then
        A.PoolText(content,"GameFontDisableSmall",12,y-2,width-24,L["%d more items"]:format(#items-60))
        y=y-16
    end
    return y-8
end


local function BossPortrait(content,boss,x,y,killed)
    if not (boss and A.BossDisplayID(boss) and SetPortraitTextureFromCreatureDisplayID) then return false end
    local portrait=A.PoolTexture(content,"ARTWORK")
    portrait:SetSize(30,30)
    portrait:SetPoint("TOPLEFT",content,"TOPLEFT",x,y)
    if pcall(SetPortraitTextureFromCreatureDisplayID,portrait,A.BossDisplayID(boss)) then portrait:SetDesaturated(not killed) return true end
    portrait:Hide()
    return false
end

-- Drops: the first row beside the boss name, then the rest under the name and its kill
-- line, using the full width from the name's left edge (no empty space under the boss).
local function BossFlow(content,top,narrowX,wideX,right,size,items)
    local step=size+4
    local y,x,i=top-2,narrowX,1
    while i<=#items do
        local perRow=math.max(1,math.floor((right-x+4)/step))
        for c=0,perRow-1 do
            local item=items[i]
            if not item then break end
            Icon(content,x+c*step,y,size,item)
            i=i+1
        end
        if i<=#items then
            if x==narrowX and narrowX~=wideX then y=math.min(y-step,top-34) x=wideX else y=y-step end
        end
    end
    return y-step
end

local function BossGrid(content,y,width,cells)
    local gap=10
    local colW=math.floor((width-20-gap)/2)
    local rowTop,rowBottom=y,y
    for i,cell in ipairs(cells) do
        local col=(i-1)%2
        if col==0 and i>1 then rowTop=rowBottom-6 rowBottom=rowTop end
        local x=10+col*(colW+gap)
        local tx=x
        if cell.time then
            local t=A.PoolText(content,"GameFontHighlightSmall",x,rowTop-9,34,cell.time,"RIGHT")
            t:SetWordWrap(false)
            tx=x+40
        end
        if BossPortrait(content,cell.boss,tx,rowTop,cell.killed) then tx=tx+34 end
        local items=cell.items or {}
        local iconX=#items>0 and math.max(tx+110,x+colW-4*26) or x+colW
        local title=A.PoolText(content,"GameFontNormal",tx,rowTop-1,iconX-tx-4,cell.name)
        title:SetWordWrap(false)
        if not cell.killed then title:SetTextColor(0.62,0.62,0.62) end
        local meta=A.PoolText(content,"GameFontDisableSmall",tx,rowTop-17,iconX-tx-4,cell.meta or "")
        meta:SetWordWrap(false)
        local bottom=BossFlow(content,rowTop,iconX,tx,x+colW,22,items)
        rowBottom=math.min(rowBottom,rowTop-32,bottom-4)
    end
    return rowBottom-8
end

local function BossBlocks(content,y,width,s,key)
    local _,_,area=A.StatsAreaName(key)
    local cells,seen={}, {}
    local killedCount,total=0,0
    local function Add(boss,data)
        local killed=data and data.kills>0
        if killed then killedCount=killedCount+1 end
        local name=boss and A.BossName(boss) or (data and data.name) or L["Unknown boss"]
        if boss and boss.rare then name=name.." |cff9fb4c9("..L["Rare"]..")|r" end
        local meta=""
        if killed then
            meta=L["%d kills"]:format(data.kills)
            if data.wipes>0 then meta=meta.." · "..L["%d wipes"]:format(data.wipes) end
            if data.best then meta=meta.." · "..L["best %s"]:format(A.StatsDuration(data.best)) end
        elseif data and data.wipes>0 then meta=L["%d wipes"]:format(data.wipes) end
        cells[#cells+1]={boss=boss,name=name,meta=meta,killed=killed,items=data and SortedItems(data.drops,0,data.links) or nil}
    end
    for _,boss in ipairs(area and area.bosses or {}) do
        seen["npc:"..boss.id]=true
        total=total+1
        -- Only bosses you met: this is about what they gave you, not a checklist.
        local data=s.bosses["npc:"..boss.id]
        if data and data.kills+data.wipes>0 then Add(boss,data) end
    end
    for bossKey,data in pairs(s.bosses) do
        if not seen[bossKey] and data.kills+data.wipes>0 then total=total+1 Add(nil,data) end
    end
    if #cells==0 then return y end
    y=Heading(content,y,width,L["What the bosses gave you"],L["%d of %d killed"]:format(killedCount,total))
    return BossGrid(content,y,width,cells)
end

-- The start page ------------------------------------------------------------------------
-- Built around what people ask: how was my last run (header), which dungeon is worth it
-- (Dungeons), when did I run what (Latest runs), did this item ever drop (Loot). A dungeon
-- and a run are pages of their own, never more than two clicks away.

-- "1 h 8 min", "10 min": easier to read at a glance than 1:08:15.
local function Dur(seconds)
    local minutes=math.floor((seconds or 0)/60+0.5)
    if minutes>=60 then return L["%d h %d min"]:format(math.floor(minutes/60),minutes%60) end
    return L["%d min"]:format(minutes)
end
-- Leveling characters (the one picked, else the one you play) see XP next to the gold.
local function ShowXP()
    local level=CharInfo(A.db.statsChar or A.charKey).level
    if not A.db.statsChar and UnitLevel then level=UnitLevel("player") end
    return type(level)=="number" and level<60
end
local function RunGold(s) return s.money-s.spent+(s.worth or s.vendor) end
local function BossText(run)
    local killed,total,all=A.StatsBossCount(run)
    if total>0 then return (killed>=total and A.C.green or "")..killed.."/"..total..(killed>=total and "|r" or "") end
    return tostring(all)
end
local function Go(page,area,runID)
    page.selected=area
    page.selectedRun=runID
    page.scroll:SetVerticalScroll(0)
    if page.search and page.search.ClearFocus then page.search:ClearFocus() end
    A.RefreshStats()
end

-- One wing's name, "All" for a run through several, a dash when nothing was killed.
local function WingText(run)
    local wing,several=A.StatsRunWing(run)
    return several and L["All"] or A.StatsWingLabel(run.area,wing) or "—"
end
local LINE=26
-- One table row: striped like the other lists, with a picture or bar where a table has one.
-- cells: {x,width,text,align}
local function Line(content,y,width,index,cells,onClick)
    local row=A.PoolFrame(content,"statsLine","Button",nil,function(b)
        b.bg=b:CreateTexture(nil,"BACKGROUND")
        b.bg:SetAllPoints(b)
        b.art=b:CreateTexture(nil,"BORDER")
        b.track=b:CreateTexture(nil,"BORDER")
        b.track:SetColorTexture(0,0,0,0.45)
        b.bar=b:CreateTexture(nil,"ARTWORK")
        b.bar:SetColorTexture(0.85,0.64,0.25,0.95)
        b.mark=b:CreateTexture(nil,"ARTWORK")
        b.mark:SetPoint("TOPLEFT",b,"TOPLEFT",0,0)
        b.mark:SetPoint("BOTTOMLEFT",b,"BOTTOMLEFT",0,0)
        b.mark:SetWidth(5)
        b.cells={}
        for c=1,7 do
            b.cells[c]=A.Text(b,c==1 and "GameFontNormal" or "GameFontHighlightSmall",0,-6,60,"")
            b.cells[c]:SetWordWrap(false)
        end
        b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight","ADD")
    end)
    row:SetPoint("TOPLEFT",content,"TOPLEFT",4,y)
    row:SetSize(width-8,LINE)
    A.PaintTint(row.bg,"row",A.StripeAlpha(index,false)*2)
    row.art:Hide() row.track:Hide() row.bar:Hide() row.mark:Hide()
    for c=1,7 do
        local cell,text=cells[c],row.cells[c]
        text:ClearAllPoints()
        text:SetText("")
        if cell then
            text:SetPoint("TOPLEFT",row,"TOPLEFT",cell[1],-6)
            text:SetWidth(cell[2])
            text:SetJustifyH(cell[4] or "LEFT")
            text:SetText(cell[3] or "")
        end
    end
    row:SetScript("OnClick",onClick)
    row:EnableMouse(onClick~=nil)
    return row
end
-- Column titles; with `sort` a click sorts by that column.
local function Heads(content,y,columns,page)
    for _,col in ipairs(columns) do
        local head=A.PoolFrame(content,"statsHead","Button",nil,function(b)
            b.text=b:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
            b.text:SetWordWrap(false)
            b.arrow=b:CreateTexture(nil,"OVERLAY")
            b.arrow:SetTexture("Interface\\Buttons\\UI-SortArrow")
            b.arrow:SetSize(9,8)
        end)
        head:SetPoint("TOPLEFT",content,"TOPLEFT",col.x+4,y)
        head:SetSize(col.w,18)
        head.text:ClearAllPoints()
        head.text:SetPoint(col.align=="RIGHT" and "RIGHT" or "LEFT",head,col.align=="RIGHT" and "RIGHT" or "LEFT",0,0)
        head.text:SetText(col.label)
        local active=page and page.sort==col.key
        head.text:SetTextColor(active and 1 or 0.85,active and 0.82 or 0.78,active and 0 or 0.65)
        head.arrow:SetShown(active and true or false)
        head.arrow:ClearAllPoints()
        head.arrow:SetPoint(col.align=="RIGHT" and "RIGHT" or "LEFT",head.text,col.align=="RIGHT" and "LEFT" or "RIGHT",col.align=="RIGHT" and -2 or 3,-1)
        -- The arrow texture points down on its own: largest first.
        if page and page.sortUp then head.arrow:SetTexCoord(0,0.5625,1,0) else head.arrow:SetTexCoord(0,0.5625,0,1) end
        head:EnableMouse(page~=nil)
        if page then
            head:SetScript("OnClick",function()
                if page.sort==col.key then page.sortUp=not page.sortUp or nil else page.sort,page.sortUp=col.key,col.key=="name" or nil end
                A.RefreshStats()
            end)
            head:SetScript("OnEnter",function(self) self.text:SetTextColor(1,1,1) Tip(self,L["Click to sort"]) end)
            head:SetScript("OnLeave",function(self)
                HideTip()
                self.text:SetTextColor(active and 1 or 0.85,active and 0.82 or 0.78,active and 0 or 0.65)
            end)
        end
    end
    return y-20
end
local function Empty(content,y,width,text)
    local line=A.PoolText(content,"GameFontHighlight",14,y-8,width-28,text)
    return y-line:GetStringHeight()-20
end
local function MoreButton(content,y,left,onClick)
    local more=A.PoolButton(content,L["Show more (%d)"]:format(left),170,22)
    more:SetPoint("TOPLEFT",content,"TOPLEFT",12,y-4)
    more:SetScript("OnClick",onClick)
    return y-32
end
local function Matches(text,query) return not query or (text or ""):lower():find(query,1,true)~=nil end

local function DungeonsTab(page,content,y,width,s,query)
    local list,best={},0
    for _,area in pairs(s.areas) do
        local hours=area.time/3600
        local done=(area.doneRuns or 0)>0
        local entry={key=area.key,run=area.run,name=(A.StatsAreaName(area.key,area.run)),runs=area.runs,last=area.last or 0,
            time=done and area.doneTime/area.doneRuns or area.time/math.max(1,area.runs),
            gold=area.time>=60 and (area.money or 0)/hours or 0,xp=area.time>=60 and (area.xp-(area.rested or 0))/hours or 0}
        best=math.max(best,entry.gold)
        if Matches(entry.name,query) then list[#list+1]=entry end
    end
    if #list==0 then return Empty(content,y,width,L["Nothing found here. Try another tab or \"All time\"."]) end
    local key,up=page.sort or "runs",page.sortUp
    table.sort(list,function(a,b)
        if a[key]~=b[key] then if up then return a[key]<b[key] end return a[key]>b[key] end
        if a.last~=b.last then return a.last>b.last end
        return a.key<b.key
    end)
    local xp=ShowXP()
    local w=width-8
    local columns=xp and {
        {key="name",label=L["Dungeon"],x=58,w=w*0.27},{key="runs",label=L["Runs"],x=w*0.36,w=w*0.07,align="RIGHT"},
        {key="time",label=L["Average run"],x=w*0.44,w=w*0.14,align="RIGHT"},{key="xp",label=L["XP per hour"],x=w*0.59,w=w*0.13,align="RIGHT"},
        {key="gold",label=L["Gold per hour"],x=w*0.73,w=w*0.13,align="RIGHT"},{key="last",label=L["Last"],x=w*0.87,w=w*0.12,align="RIGHT"}}
      or {
        {key="name",label=L["Dungeon"],x=58,w=w*0.27},{key="runs",label=L["Runs"],x=w*0.36,w=w*0.07,align="RIGHT"},
        {key="time",label=L["Average run"],x=w*0.44,w=w*0.14,align="RIGHT"},{key="gold",label=L["Gold per hour"],x=w*0.62,w=w*0.22,align="RIGHT"},
        {key="last",label=L["Last"],x=w*0.86,w=w*0.13,align="RIGHT"}}
    page.sort=key
    y=Heads(content,y,columns,page)
    for i,e in ipairs(list) do
        local text={name=e.name,runs=A.StatsNumber(e.runs),time=Dur(e.time),xp=e.xp>0 and A.StatsNumber(e.xp) or "—",
            gold=HourMoney(e.gold),last=Ago(e.last)}
        local cells={}
        for c,col in ipairs(columns) do cells[c]={col.x,col.w,text[col.key],col.align} end
        local row=Line(content,y,width,i,cells,function() Go(page,e.key) end)
        local _,_,info=A.StatsAreaName(e.key,e.run)
        row.art:ClearAllPoints()
        row.art:SetPoint("TOPLEFT",row,"TOPLEFT",4,-2)
        row.art:SetSize(46,LINE-4)
        if info then A.SetCardArt(row.art,info,46,LINE-4) else A.CropArt(row.art,A.DEFAULT_ART.file,A.DEFAULT_ART.aspect,46,LINE-4,0.45) end
        row.art:Show()
        if not xp and best>0 then
            local full=w*0.13
            row.track:ClearAllPoints()
            row.track:SetPoint("LEFT",row,"LEFT",w*0.62,0)
            row.track:SetSize(full,8)
            row.track:Show()
            if e.gold>0 then
                row.bar:ClearAllPoints()
                row.bar:SetPoint("LEFT",row.track,"LEFT",0,0)
                row.bar:SetSize(math.max(2,full*e.gold/best),8)
                row.bar:Show()
            end
        end
        y=y-LINE-2
    end
    return y-6
end

-- Compare ---------------------------------------------------------------------------------
-- Put runs into groups (before and after a buff, two setups, two characters) and read each
-- group as one statistic, side by side. Groups are saved per dungeon.
local GROUP_COLORS={{0.36,0.60,0.85},{1,0.82,0.35},{0.35,0.78,0.48},{0.74,0.52,0.92}}
local function FindRun(id)
    if not id then return end
    local current=A.StatsCurrent()
    if current and current.id==id then return current end
    for _,run in ipairs(A.statsDB.runs) do if run.id==id then return run end end
end
local function Finished(run) return run~=A.StatsCurrent() and #(run.bosses or {})>0 and A.RunSeconds(run)>=60 end
local function ComparePool(area)
    local list={}
    for _,run in ipairs(A.StatsRuns({area=area,char=A.db.statsChar})) do if Finished(run) then list[#list+1]=run end end
    return list -- newest first
end
local function Groups(area)
    A.db.statsGroups=A.db.statsGroups or {}
    local groups=A.db.statsGroups[area]
    if not groups then
        groups={{runs={}},{runs={}}}
        A.db.statsGroups[area]=groups
    end
    return groups
end
local function GroupName(groups,i) return groups[i].name or L["Group %d"]:format(i) end
local function GroupOf(groups,id) for i,group in ipairs(groups) do if group.runs[id] then return i end end end
local function Comparing(page,area) return area and page.comparing==area and Groups(area) or nil end
-- A click puts the run into the chosen group (again: takes it out); with Shift every run
-- between the last click and this one.
local function PickRun(page,area,id)
    local groups=Groups(area)
    local active=math.min(page.activeGroup or 1,#groups)
    local ids={id}
    local remove=groups[active].runs[id]==true
    if page.lastPick and IsShiftKeyDown and IsShiftKeyDown() then
        local from,to
        local pool=ComparePool(area)
        for i,run in ipairs(pool) do if run.id==page.lastPick then from=i end if run.id==id then to=i end end
        if from and to then
            remove=false
            for i=math.min(from,to),math.max(from,to) do ids[#ids+1]=pool[i].id end
        end
    end
    for _,one in ipairs(ids) do
        for _,group in ipairs(groups) do group.runs[one]=nil end
        if not remove then groups[active].runs[one]=true end
    end
    page.lastPick=id
    A.RefreshStats()
end

-- Runs, newest first. `one`: on a dungeon's page, so without its name.
local function RunLines(page,content,y,width,runs,query,one)
    local list={}
    for _,run in ipairs(runs) do
        if not query or Matches((A.StatsRunName(run)),query) or Matches(CharName(run.char),query) then list[#list+1]=run end
    end
    if #list==0 then return Empty(content,y,width,L["Nothing found here. Try another tab or \"All time\"."]) end
    local w=width-8
    local xp=ShowXP()
    local columns={{label=L["When"],x=10,w=w*0.20}}
    if not one then columns[2]={label=L["Dungeon"],x=w*0.22,w=w*0.24} end
    columns[#columns+1]={label=L["Character"],x=one and w*0.26 or w*0.47,w=w*0.17}
    columns[#columns+1]={label=L["Time"],x=w*0.65,w=w*0.10,align="RIGHT"}
    columns[#columns+1]={label=L["Bosses"],x=w*0.76,w=w*0.08,align="RIGHT"}
    columns[#columns+1]={label=L["Gold"],x=w*0.85,w=w*0.14,align="RIGHT"}
    local wings=one and A.bossWings[page.selected]
    if wings then
        columns[2].w=w*0.16
        table.insert(columns,3,{label=L["Wing"],x=w*0.43,w=w*0.12})
    end
    if one and xp then table.insert(columns,wings and 4 or 3,{label=L["XP"],x=w*0.54,w=w*0.10,align="RIGHT"}) end
    y=Heads(content,y,columns)
    local cap=page.listLimit or (one and 5 or 40)
    for i=1,math.min(#list,cap) do
        local run=list[i]
        local open=run==A.StatsCurrent()
        local s=A.StatsRunSummary(run)
        local texts={(open and A.C.green or "")..DateText(run.start):gsub("^[^%d]+, ","")..(open and "|r" or "")}
        if not one then texts[2]=(A.StatsRunName(run)) end
        texts[#texts+1]=CharLabel(run.char)
        if wings then texts[#texts+1]=WingText(run) end
        if one and xp then texts[#texts+1]=A.StatsNumber(s.xp+s.outsideQuestXP) end
        texts[#texts+1]=A.StatsDuration(A.RunSeconds(run))
        texts[#texts+1]=BossText(run)
        texts[#texts+1]=ShortMoney(RunGold(s))
        local cells={}
        for c,col in ipairs(columns) do cells[c]={col.x,col.w,texts[c],col.align} end
        local groups=one and Comparing(page,run.area)
        local row=Line(content,y,width,i,cells,function(_,mouse)
            if groups and mouse~="RightButton" then
                if Finished(run) then PickRun(page,run.area,run.id) end
            else Go(page,run.area,run.id) end
        end)
        row:RegisterForClicks("LeftButtonUp","RightButtonUp")
        local color=groups and GROUP_COLORS[GroupOf(groups,run.id) or 0]
        if color then
            row.mark:SetColorTexture(color[1],color[2],color[3],1)
            row.mark:Show()
        end
        y=y-LINE-2
    end
    if #list>cap then y=MoreButton(content,y,#list-cap,function() page.listLimit=cap+(one and 10 or 100) A.RefreshStats() end) end
    return y-6
end

-- Every item a boss dropped in your runs: from whom, how often, how many you took.
local function DropList(page,runs)
    local current=A.StatsCurrent()
    local open=0
    for _,items in pairs(current and current.drops or {}) do for _,n in pairs(items) do open=open+n end end
    local key=tostring(A.db.statsChar)..":"..#runs..":"..open..":"..tostring(current and #(current.bosses or {}))..":"..tostring(runs[#runs] and runs[#runs].id)
    if page.dropKey==key then return page.drops end
    local items,names,kills={}, {}, {}
    for _,run in ipairs(runs) do
        local area
        for _,kill in ipairs(run.bosses or {}) do
            kills[kill.key]=(kills[kill.key] or 0)+1
            if not names[kill.key] then
                if area==nil then area=select(3,A.StatsAreaName(run.area,run)) or false end
                for _,boss in ipairs(area and area.bosses or {}) do if "npc:"..tostring(boss.id)==kill.key then names[kill.key]=A.BossName(boss) end end
                names[kill.key]=names[kill.key] or kill.name or L["Unknown boss"]
            end
        end
        for bossKey,drops in pairs(run.drops or {}) do
            for id,n in pairs(drops) do
                local item=items[id]
                -- Runs come newest first: the first one seen is the last drop.
                if not item then item={id=id,count=0,from={},last=run.start or 0,area=run.area} items[id]=item end
                item.count=item.count+n
                item.from[bossKey]=(item.from[bossKey] or 0)+n
            end
        end
    end
    local list={}
    for id,item in pairs(items) do
        local keys={}
        for bossKey in pairs(item.from) do keys[#keys+1]=bossKey end
        table.sort(keys,function(a,b) if item.from[a]~=item.from[b] then return item.from[a]>item.from[b] end return a<b end)
        -- Two sources are mostly one event (King Gordok and his chest): count it once. An item
        -- from many bosses counts every one of them.
        item.kills=0
        for _,bossKey in ipairs(keys) do
            local n=kills[bossKey] or 0
            item.kills=#keys>2 and item.kills+n or math.max(item.kills,n)
        end
        item.boss=(names[keys[1]] or L["Unknown boss"])..(keys[2] and (#keys==2 and (", "..(names[keys[2]] or L["Unknown boss"])) or (" "..L["and %d more"]:format(#keys-1))) or "")
        item.q=ItemQuality(id)
        list[#list+1]=item
    end
    page.dropKey,page.drops=key,list
    return list
end
local function ItemName(id)
    local name=A.ItemInfo(id)
    if type(name)=="string" and not (issecretvalue and issecretvalue(name)) then return name end
    local known=ItemReward(id).name
    if known then return known end
    -- Not in the client's cache yet: the page redraws when the answer comes.
    local page=A.frame and A.frame.statsPage
    if page then page.waitingNames=true end
    return L["Item"].." "..tostring(id)
end
local function Colored(id,q,text)
    local rgb=A.qualityColors[(q or 1)+1] or A.qualityColors[2]
    return ("|cff%02x%02x%02x%s|r"):format(math.floor(rgb[1]*255),math.floor(rgb[2]*255),math.floor(rgb[3]*255),text)
end

local function LootTab(page,content,y,width,runs,s,query)
    local list={}
    for _,item in ipairs(DropList(page,runs)) do
        item.name=ItemName(item.id)
        -- Greys and whites only when you search for them.
        if query and (Matches(item.name,query) or Matches(item.boss,query)) or not query and item.q>=2 then list[#list+1]=item end
    end
    if #list==0 then return Empty(content,y,width,query and L["That never dropped in your runs."] or L["No loot recorded here yet."]) end
    local key,up=page.lootSort or "count",page.lootUp
    table.sort(list,function(a,b)
        if a[key]~=b[key] then if up then return a[key]<b[key] end return a[key]>b[key] end
        if a.count~=b.count then return a.count>b.count end
        return a.id<b.id
    end)
    local w=width-8
    local columns={{key="name",label=L["Item"],x=32,w=w*0.33},{key="boss",label=L["Dropped by"],x=w*0.39,w=w*0.28},
        {key="count",label=L["How often"],x=w*0.67,w=w*0.18,align="RIGHT"},{key="last",label=L["Last"],x=w*0.86,w=w*0.13,align="RIGHT"}}
    local sorter={sort=key,sortUp=up}
    y=Heads(content,y,columns,setmetatable({},{__index=sorter,__newindex=function(_,k,v)
        sorter[k]=v
        page[k=="sort" and "lootSort" or "lootUp"]=v
    end}))
    local cap=page.listLimit or 40
    for i=1,math.min(#list,cap) do
        local item=list[i]
        Line(content,y,width,i,{{32,w*0.33,Colored(item.id,item.q,item.name)},{w*0.39,w*0.28,item.boss},
            {w*0.67,w*0.18,item.count<=item.kills and L["%d in %d kills"]:format(item.count,item.kills) or L["%d times"]:format(item.count),"RIGHT"},{w*0.86,w*0.13,Ago(item.last),"RIGHT"}},
            function() Go(page,item.area) end)
        Icon(content,9,y-2,22,{id=item.id,q=item.q})
        y=y-LINE-2
    end
    if #list>cap then y=MoreButton(content,y,#list-cap,function() page.listLimit=cap+60 A.RefreshStats() end) end
    return y-6
end

-- Each tile gets a picture that fits what it counts, drawn at its own size on the right and
-- fading into the tile (never stretched), inside the same frame as the dungeon cards.
local TILE_ICONS
local function TileIcon(label)
    if not TILE_ICONS then
        local I="Interface\\Icons\\"
        TILE_ICONS={
            [L["Runs"]]=I.."Ability_Rogue_Sprint",[L["Avg. run time"]]=I.."INV_Misc_PocketWatch_01",
            [L["Average run"]]=I.."INV_Misc_PocketWatch_01",[L["Time"]]=I.."INV_Misc_PocketWatch_01",[L["Consumables"]]=I.."INV_Potion_51",
            [L["Fastest run"]]=I.."INV_Misc_PocketWatch_02",[L["Fastest clear"]]=I.."INV_Misc_PocketWatch_02",[L["Time inside"]]=I.."INV_Misc_PocketWatch_01",
            [L["XP"]]=7808144,[L["XP per hour"]]=I.."Spell_Nature_TimeStop",
            [L["Gold"]]=I.."INV_Misc_Coin_01",[L["Gold per hour"]]=I.."INV_Misc_Coin_02",
            [L["Mobs killed"]]=I.."Ability_Warrior_Cleave",[L["Deaths"]]=I.."Ability_Rogue_FeignDeath",
            [L["Items looted"]]=I.."INV_Misc_Bag_08",[L["Deleted items"]]=I.."INV_Misc_Bag_10",
            [L["Used items"]]=I.."INV_Potion_51",[L["Bosses"]]=I.."INV_Misc_Bone_HumanSkull_01",
            [L["Group"]]=I.."Ability_Warrior_BattleShout",
        }
    end
    return TILE_ICONS[label]
end

local function Tile(content,x,y,width,label,value,tip,bar)
    local tile=A.PoolFrame(content,"statsTile","Button",nil,function(b)
        b.bg=b:CreateTexture(nil,"BACKGROUND")
        b.bg:SetPoint("TOPLEFT",b,"TOPLEFT",3,-3)
        b.bg:SetPoint("BOTTOMRIGHT",b,"BOTTOMRIGHT",-3,3)
        b.art=b:CreateTexture(nil,"BACKGROUND",nil,1)
        b.art:SetPoint("TOPRIGHT",b,"TOPRIGHT",-3,-3)
        b.art:SetPoint("BOTTOMRIGHT",b,"BOTTOMRIGHT",-3,3)
        b.art:SetWidth(64)
        -- Transparent on the left, so the picture melts into the tile behind the label.
        if not (b.art.SetGradient and CreateColor and pcall(b.art.SetGradient,b.art,"HORIZONTAL",CreateColor(1,1,1,0),CreateColor(1,1,1,0.75))) then b.art:SetAlpha(0.45) end
        -- Label like the sub lines elsewhere, value like the level in the dungeon header.
        b.label=A.Text(b,"GameFontHighlightSmall",8,-5,100,"")
        b.label:SetTextColor(0.85,0.78,0.65)
        b.label:SetWordWrap(false)
        b.value=A.Text(b,"GameFontNormalLarge",8,-21,100,"")
        b.value:SetFontObject("GameFontNormalLarge")
        b.value:SetWordWrap(false)
        b.segs={}
        for i=1,5 do b.segs[i]=b:CreateTexture(nil,"ARTWORK") end
        A.ButtonArt(b,"DungeonButton-Up",nil,"DungeonButton-Highlight")
        local frame=b:GetNormalTexture()
        if frame then frame:SetDrawLayer("BORDER") end
    end)
    tile:SetPoint("TOPLEFT",content,"TOPLEFT",x,y)
    tile:SetSize(width,TILE_HEIGHT)
    local total=0
    for _,seg in ipairs(bar or {}) do total=total+seg[4] end
    local sx=8
    for i,texture in ipairs(tile.segs) do
        local seg=bar and bar[i]
        if seg and total>0 and seg[4]>0 then
            local w=math.max(1,math.floor((width-16)*seg[4]/total+0.5))
            texture:SetColorTexture(seg[1],seg[2],seg[3],0.9)
            texture:ClearAllPoints()
            texture:SetPoint("BOTTOMLEFT",tile,"BOTTOMLEFT",sx,4)
            texture:SetSize(w,3)
            texture:Show()
            sx=sx+w
        else
            texture:Hide()
        end
    end
    tile.bg:SetColorTexture(0.05,0.035,0.02,1)
    local icon=TileIcon(label)
    tile.art:SetShown(icon~=nil)
    if icon then
        tile.art:SetTexture(icon)
        -- The middle band of the icon at its own scale (64 px wide, as tall as the tile).
        local band=(TILE_HEIGHT-6)/64*0.86
        tile.art:SetTexCoord(0.07,0.93,0.5-band/2,0.5+band/2)
    end
    tile.label:SetWidth(width-14)
    tile.label:SetText(label)
    tile.value:SetWidth(width-14)
    tile.value:SetText(value)
    if tip and #tip>0 then
        tile:SetScript("OnEnter",function(self) Tip(self,label,tip) end)
        tile:SetScript("OnLeave",HideTip)
    end
    return tile
end

local function TileGrid(content,y,width,tiles)
    local gap=6
    local tileW=math.floor((width-20-3*gap)/4)
    local frames={}
    for i,t in ipairs(tiles) do
        local tip={}
        for n=1,20 do local line=t[3] and t[3][n] if line then tip[#tip+1]=line end end
        frames[i]=Tile(content,10+((i-1)%4)*(tileW+gap),y-math.floor((i-1)/4)*(TILE_HEIGHT+gap),tileW,t[1],t[2],tip,t[4])
    end
    return y-math.ceil(#tiles/4)*(TILE_HEIGHT+gap)-6,frames
end

local function Spread(values)
    local n,sum=#values,0
    if n==0 then return 0,0 end
    for _,v in ipairs(values) do sum=sum+v end
    local mean,var=sum/n,0
    for _,v in ipairs(values) do var=var+(v-mean)^2 end
    return mean,n>1 and var/(n-1)/n or 0
end
-- One column per group with runs; every other group is measured against the first one.
local function CompareTable(content,y,width,area,groups)
    local columnsOf={}
    local byId={}
    for _,run in ipairs(A.StatsRuns({area=area})) do byId[run.id]=run end
    for i,group in ipairs(groups) do
        local runs={}
        for id in pairs(group.runs) do if byId[id] and Finished(byId[id]) then runs[#runs+1]=byId[id] end end
        if #runs>0 then columnsOf[#columnsOf+1]={index=i,runs=runs} end
    end
    if #columnsOf==0 then return y end
    local w=width-8
    local first,each=w*0.24,w*0.75/#columnsOf
    local heads={{label="",x=10,w=first-14}}
    for i,column in ipairs(columnsOf) do
        local c=GROUP_COLORS[column.index]
        heads[i+1]={x=first+(i-1)*each,w=each-6,align="RIGHT",label=("|cff%02x%02x%02x%s|r  |cff9b9b9b%s|r"):format(c[1]*255,c[2]*255,c[3]*255,GroupName(groups,column.index),RunCount(#column.runs))}
    end
    y=Heads(content,y,heads)
    local index=0
    -- `less`: a smaller number is the better one.
    local function Row(label,Value,Text,less,Diff)
        local cells={{10,first-14,label}}
        local base,baseVar
        for i,column in ipairs(columnsOf) do
            local values={}
            for _,run in ipairs(column.runs) do values[#values+1]=Value(run) or 0 end
            local mean,var=Spread(values)
            local text=Text(mean)
            if i==1 then base,baseVar=mean,var
            elseif text~=Text(base) then
                local diff=mean-base
                -- Gray when the runs themselves go up and down more than that.
                local close=math.abs(diff)<2*math.sqrt(var+baseVar)
                local percent=base>0 and math.floor(math.abs(diff)/base*100+0.5).."%" or ""
                local change
                if less=="time" then change=(diff<0 and L["%s faster"] or L["%s slower"]):format(#columnsOf==2 and (A.StatsDuration(math.abs(diff)).." ("..percent..")") or percent)
                else change=(diff<0 and "-" or "+")..(percent~="" and percent or Text(math.abs(diff))) end
                text=(close and "|cff9b9b9b" or (diff<0)==(less~=nil) and "|cff58c77b" or "|cffff7777")..change.."|r   "..text
            end
            cells[i+1]={first+(i-1)*each,each-6,text,"RIGHT"}
        end
        index=index+1
        Line(content,y,width,index,cells)
        y=y-LINE-2
    end
    -- To the last boss or the chest: without the looting and standing around afterwards.
    local kind
    local xp=false
    for _,column in ipairs(columnsOf) do
        for _,run in ipairs(column.runs) do
            local _,k=A.StatsClearTime(run)
            if kind==nil then kind=k or false elseif kind~=(k or false) then kind=false end
            if (run.xp or 0)>0 then xp=true end
        end
    end
    local sums={}
    local function Gold(run) sums[run]=sums[run] or RunGold(A.StatsRunSummary(run)) return sums[run] end
    local function Hours(run) return A.RunSeconds(run)/3600 end
    local function One(v) return (("%.1f"):format(v):gsub("%.0$","")) end
    if kind then Row(kind=="tribute" and L["Time to the chest"] or L["Time to the last boss"],function(run) return (A.StatsClearTime(run)) end,A.StatsDuration,"time") end
    Row(L["Whole run"],A.RunSeconds,A.StatsDuration,"time")
    Row(L["Gold per run"],Gold,ShortMoney)
    Row(L["Gold per hour"],function(run) return Gold(run)/Hours(run) end,HourMoney)
    if xp then Row(L["XP per hour"],function(run) return ((run.xp or 0)-(run.restedXP or 0))/Hours(run) end,A.StatsNumber) end
    Row(L["Deaths per run"],function(run) return run.deaths or 0 end,One,"count")
    return y-4
end
local function RenameGroup(area,i)
    if not (StaticPopup_Show and StaticPopupDialogs) then return end
    local function Box(popup) return popup.editBox or popup.EditBox end
    local function Save(popup,data)
        local box=Box(popup)
        local text=box and box:GetText():gsub("|",""):gsub("^%s+",""):gsub("%s+$","") or ""
        local groups=data and Groups(data[1])
        if groups and groups[data[2]] then groups[data[2]].name=text~="" and text or nil A.RefreshStats() end
    end
    StaticPopupDialogs.FDS_STATS_GROUP=StaticPopupDialogs.FDS_STATS_GROUP or {
        text=L["Name of the group:"],button1=ACCEPT or "OK",button2=CANCEL or "Cancel",hasEditBox=true,maxLetters=18,timeout=0,whileDead=true,hideOnEscape=true,preferredIndex=3,
        OnShow=function(self,data)
            data=data or self.data
            local box=Box(self)
            if box and data then box:SetText(Groups(data[1])[data[2]].name or "") box:SetFocus() end
        end,
        OnAccept=function(self,data) Save(self,data or self.data) end,
        EditBoxOnEnterPressed=function(self) local popup=self:GetParent() Save(popup,popup.data) popup:Hide() end,
        EditBoxOnEscapePressed=function(self) self:GetParent():Hide() end,
    }
    StaticPopup_Show("FDS_STATS_GROUP",nil,nil,{area,i})
end
local function CompareBlock(page,content,y,width,area)
    local groups=Comparing(page,area)
    if not groups then
        local open=A.PoolButton(content,L["Compare runs"],150,22)
        open:SetPoint("TOPLEFT",content,"TOPLEFT",12,y)
        open:SetScript("OnClick",function() page.comparing=area page.chartBack=0 page.activeGroup=1 page.lastPick=nil A.RefreshStats() end)
        return y-36
    end
    y=Heading(content,y,width,L["Compare runs"])
    local close=A.PoolButton(content,L["Close"],80,20)
    close:SetPoint("TOPRIGHT",content,"TOPRIGHT",-12,y+26)
    close:SetScript("OnClick",function() page.comparing=nil A.RefreshStats() end)
    local active=math.min(page.activeGroup or 1,#groups)
    local x=12
    local each=math.min(130,math.floor((width-24-112-(#groups)*4)/#groups))
    for i,group in ipairs(groups) do
        local count=0
        for id in pairs(group.runs) do
            -- Runs deleted since then leave the group.
            if FindRun(id) then count=count+1 else group.runs[id]=nil end
        end
        local button=A.Acquire(content,"groupButton",function(parent)
            local b=A.CreateWingButton(parent)
            b.swatch=b:CreateTexture(nil,"ARTWORK")
            b.swatch:SetSize(8,8)
            b.swatch:SetPoint("LEFT",b,"LEFT",8,0)
            b.text:ClearAllPoints()
            b.text:SetPoint("LEFT",b,"LEFT",21,0)
            b.text:SetPoint("RIGHT",b,"RIGHT",-6,0)
            b.text:SetJustifyH("LEFT")
            b.text:SetWordWrap(false)
            b:RegisterForClicks("LeftButtonUp","RightButtonUp")
            return b
        end)
        button:SetSize(each,22)
        button:SetPoint("TOPLEFT",content,"TOPLEFT",x,y)
        button.swatch:SetColorTexture(GROUP_COLORS[i][1],GROUP_COLORS[i][2],GROUP_COLORS[i][3],1)
        button.text:SetText(GroupName(groups,i).." ("..count..")")
        A.PaintWingButton(button,i==active)
        button:SetScript("OnClick",function(_,mouse)
            if mouse=="RightButton" then RenameGroup(area,i) else page.activeGroup=i page.lastPick=nil A.RefreshStats() end
        end)
        button:SetScript("OnEnter",function(self) Tip(self,GroupName(groups,i),{L["Click, then click runs to put them into this group."],L["Right-click: rename."]}) end)
        button:SetScript("OnLeave",HideTip)
        x=x+each+4
    end
    if #groups<#GROUP_COLORS then
        local add=A.PoolButton(content,L["New group"],104,22)
        add:SetPoint("TOPRIGHT",content,"TOPRIGHT",-12,y)
        add:SetScript("OnClick",function() groups[#groups+1]={runs={}} page.activeGroup=#groups page.lastPick=nil A.RefreshStats() end)
    end
    y=y-28
    local help=A.PoolText(content,"GameFontHighlightSmall",12,y-2,width-160,L["Click Group 1, then click the runs you want in it. Then click Group 2 and click those runs."])
    local extra=#groups>2
    local clear=A.PoolButton(content,extra and L["Remove group"] or L["Empty group"],120,20)
    clear:SetPoint("TOPRIGHT",content,"TOPRIGHT",-12,y)
    clear:SetScript("OnClick",function()
        if extra then table.remove(groups,active) page.activeGroup=math.min(active,#groups) else groups[active].runs={} end
        page.lastPick=nil
        A.RefreshStats()
    end)
    y=y-math.max(28,help:GetStringHeight()+12)
    y=CompareTable(content,y,width,area,groups)
    local hint=A.PoolText(content,"GameFontDisableSmall",12,y,width-24,L["Shift-click takes all runs in between. Right-click opens a run. Gray: too small to mean anything."])
    return y-hint:GetStringHeight()-16
end

-- How long your last runs took, as bars; a click opens the run.
local function SpeedChart(page,content,y,width,runs,groups)
    local list={}
    -- While comparing: every run of the dungeon, 40 at a time, whatever time is picked.
    local back,pool=0
    if groups then
        pool=ComparePool(page.selected)
        back=math.max(0,math.min(page.chartBack or 0,math.max(0,#pool-40)))
        page.chartBack=back
        runs={}
        for k=back+1,math.min(#pool,back+40) do runs[#runs+1]=pool[k] end
    end
    for _,run in ipairs(runs) do
        if Finished(run) then table.insert(list,1,run) end
        if #list>=40 then break end
    end
    if #list<(groups and 1 or 3) then return y end
    local most,least=0
    for _,run in ipairs(list) do local t=A.RunSeconds(run) most=math.max(most,t) if not least or t<least then least=t end end
    -- One very long run must not flatten all the others.
    local total=0
    for _,run in ipairs(list) do total=total+A.RunSeconds(run) end
    most=math.min(most,2*total/#list)
    local height=64
    local step=(width-24)/#list
    step=math.min(step,40)
    for i,run in ipairs(list) do
        local t=A.RunSeconds(run)
        local bar=A.PoolFrame(content,"statsBar","Button",nil,function(b)
            b.fill=b:CreateTexture(nil,"ARTWORK")
            b.fill:SetPoint("BOTTOMLEFT",b,"BOTTOMLEFT",0,0)
            b.fill:SetPoint("BOTTOMRIGHT",b,"BOTTOMRIGHT",0,0)
            b.glow=b:CreateTexture(nil,"HIGHLIGHT")
            b.glow:SetAllPoints(b)
            b.glow:SetColorTexture(1,1,1,0.12)
        end)
        bar:SetPoint("TOPLEFT",content,"TOPLEFT",12+(i-1)*step,y)
        bar:SetSize(math.max(2,step-3),height)
        bar.fill:SetHeight(math.max(2,math.min(1,t/most)*height))
        local color=groups and GROUP_COLORS[GroupOf(groups,run.id) or 0]
        if color then bar.fill:SetColorTexture(color[1],color[2],color[3],1)
        elseif groups then bar.fill:SetColorTexture(0.38,0.33,0.27,0.85)
        elseif t==least then bar.fill:SetColorTexture(0.35,0.78,0.48,0.95)
        else bar.fill:SetColorTexture(0.85,0.64,0.25,0.95) end
        bar:RegisterForClicks("LeftButtonUp","RightButtonUp")
        bar:SetScript("OnClick",function(_,mouse)
            if groups and mouse~="RightButton" then PickRun(page,run.area,run.id) else Go(page,run.area,run.id) end
        end)
        bar:SetScript("OnEnter",function(self)
            local gold=RunGold(A.StatsRunSummary(run))/(t/3600)
            GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
            GameTooltip:ClearLines()
            GameTooltip:AddDoubleLine(DateText(run.start),L["%s per hour"]:format(HourMoney(gold)),1,0.82,0,1,0.82,0)
            GameTooltip:AddDoubleLine(L["Whole run"],A.StatsDuration(t),0.85,0.8,0.7,1,1,1)
            GameTooltip:AddLine(CharLabel(run.char),1,1,1)
            GameTooltip:AddLine(groups and L["Click: into the lit group. Right-click: open the run."] or L["Click to open this run."],0.6,0.6,0.6)
            GameTooltip:Show()
        end)
        bar:SetScript("OnLeave",HideTip)
    end
    y=y-height
    local rule=A.PoolTexture(content,"ARTWORK")
    rule:SetColorTexture(0.62,0.48,0.2,0.8)
    rule:SetPoint("TOPLEFT",content,"TOPLEFT",12,y)
    rule:SetSize(math.max(1,step*#list-3),1)
    if groups then
        local function Page(text,point,x,target)
            local button=A.PoolButton(content,text,90,20)
            button:SetPoint(point,content,point,x,y-6)
            button:SetEnabled(target~=nil)
            button:SetScript("OnClick",function() page.chartBack=target A.RefreshStats() end)
        end
        Page("‹ "..L["Older"],"TOPLEFT",12,back+40<#pool and back+40 or nil)
        Page(L["Newer"].." ›","TOPRIGHT",-12,back>0 and math.max(0,back-40) or nil)
        return y-36
    end
    local note=A.PoolText(content,"GameFontDisableSmall",12,y-4,width-24,L["Oldest on the left. Green: the shortest, %s."]:format(A.StatsDuration(least)))
    return y-note:GetStringHeight()-16
end

local function AreaView(page,content,y,width,runs,s)
    local selected=page.selected
    local hours=s.time/3600
    -- Fastest: the whole dungeon if you ever did it, else the quickest wing or tribute, else
    -- simply the shortest run. Hovering lists every kind.
    -- A run that was joined or split halfway looks impossibly quick: anything far under
    -- the usual time of its kind doesn't count.
    local best,order,kinds={}, {}, {}
    for _,run in ipairs(runs) do
        if run~=A.StatsCurrent() and #(run.bosses or {})>0 then
            local seconds,kind=A.StatsClearTime(run)
            local function Note(key,time)
                if not time or time<=0 then return end
                kinds[key]=kinds[key] or {}
                table.insert(kinds[key],{time=time,run=run})
            end
            if kind then Note(kind,seconds) end
            Note("any",A.RunSeconds(run))
        end
    end
    for kind,times in pairs(kinds) do
        table.sort(times,function(a,b) return a.time<b.time end)
        local usual=times[math.floor(#times/2)+1].time
        for _,entry in ipairs(times) do if entry.time>=usual*(entry.run.split and 0.75 or 0.5) then best[kind]=entry break end end
        if kind~="any" then order[#order+1]=kind end
    end
    local shortest=best.any
    table.sort(order,function(a,b) if (a=="full")~=(b=="full") then return a=="full" end return best[a].time<best[b].time end)
    local fastTip={}
    for _,kind in ipairs(order) do
        local label=kind=="full" and L["Full clear"] or kind=="tribute" and L["Tribute run"] or A.StatsWingLabel(selected,kind) or kind
        fastTip[#fastTip+1]={label.."  |cff9b9b9b"..DateText(best[kind].run.start).."|r",A.StatsDuration(best[kind].time)}
    end
    local fast=order[1] and best[order[1]] or shortest
    if not order[1] and shortest then fastTip[1]={DateText(shortest.run.start),CharName(shortest.run.char)} end
    local fourth=MobsTile(s)
    if s.xp>0 then
        fourth=XPTile(s,true)
        table.insert(fourth[3],1,{L["XP"],fourth[2]})
        if s.rested>0 then table.insert(fourth[3],{L["Per hour with rested"],A.StatsNumber(s.xpHourAll)}) end
        fourth[1],fourth[2]=L["XP per hour"],A.StatsNumber(s.xpHour)
    end
    local list={
        {L["Runs"],A.StatsNumber(s.runs),{{L["Full clears"],s.clears},{L["Time inside"],A.StatsDuration(s.time)}}},
        {L["Average run"],Dur(s.avgTime),{{L["Time inside"],A.StatsDuration(s.time)}}},
        {order[1] and L["Fastest clear"] or L["Fastest run"],fast and A.StatsDuration(fast.time) or "—",fastTip},
        fourth,
        GoldTile(s),
        {L["Gold per hour"],HourMoney(hours>0.0167 and RunGold(s)/hours or 0)},
        ItemsTile(s),
        {L["Deaths"],A.StatsNumber(s.deaths),{{L["Wipes"],s.wipes},{L["Boss kills"],s.bossKills}}},
    }
    -- Comparing needs the room: the bars, the groups and their table in one view.
    local groups=Comparing(page,selected)
    if not groups then y=TileGrid(content,y,width,list) end
    y=SpeedChart(page,content,y,width,runs,groups)
    if groups or #ComparePool(selected)>=2 then y=CompareBlock(page,content,y,width,selected) end
    y=Heading(content,y,width,L["Runs"],RunCount(#runs))
    y=RunLines(page,content,y,width,runs,nil,true)
    y=BossBlocks(content,y,width,s,selected)
    -- Quiet on purpose; deleting everything is in Options.
    local filter=Filter(selected) -- exactly the runs shown, never more
    local what=L["Delete these runs (%d)"]:format(#runs)
    local reset=A.PoolButton(content,what,220,20)
    reset:SetPoint("TOPRIGHT",content,"TOPRIGHT",-12,y-4)
    reset:SetScript("OnClick",function()
        Confirm(L["Delete the %d runs shown (%s)? This cannot be undone."]:format(#runs,A.StatsAreaName(selected)),
            function() A.StatsDeleteRuns(filter) page.selected=nil A.RefreshStats() end)
    end)
    return y-30
end

-- A run as a timeline: when each boss died and what it dropped.
local function Timeline(content,y,width,cells)
    local top=y
    for i,cell in ipairs(cells) do
        local when=A.PoolText(content,"GameFontHighlightSmall",10,y-9,46,cell.time,"RIGHT")
        when:SetTextColor(0.85,0.78,0.65)
        when:SetWordWrap(false)
        local dot=A.PoolTexture(content,"OVERLAY")
        dot:SetTexture("Interface\\COMMON\\Indicator-Yellow")
        dot:SetSize(14,14)
        dot:SetPoint("CENTER",content,"TOPLEFT",70,y-16)
        local x=84
        if BossPortrait(content,cell.boss,x,y-1,true) then x=x+36 end
        local name=A.PoolText(content,"GameFontNormal",x,cell.meta~="" and y-3 or y-9,width*0.36-x+84,cell.name)
        name:SetWordWrap(false)
        if cell.meta~="" then
            local meta=A.PoolText(content,"GameFontDisableSmall",x,y-18,width*0.36-x+84,cell.meta)
            meta:SetWordWrap(false)
        end
        local ix=math.floor(width*0.36)+90
        local items=cell.items or {}
        if #items==0 then
            A.PoolText(content,"GameFontDisableSmall",ix,y-9,200,L["no drops recorded"])
        else
            local room=math.max(1,math.floor((width-ix-10)/26))
            local names=#items<=2
            for n=1,math.min(#items,room) do Icon(content,ix+(n-1)*26,y-4,22,items[n]) end
            if names then
                local texts={}
                for n,item in ipairs(items) do texts[n]=Colored(item.id,item.q,ItemName(item.id)) end
                local text=A.PoolText(content,"GameFontHighlightSmall",ix+#items*26+4,y-9,width-ix-#items*26-14,table.concat(texts,", "))
                text:SetWordWrap(false)
            end
        end
        y=y-34
    end
    -- The line behind the dots.
    local line=A.PoolTexture(content,"BORDER")
    line:SetColorTexture(0.62,0.48,0.2,0.7)
    line:SetPoint("TOPLEFT",content,"TOPLEFT",69,top-16)
    line:SetSize(2,math.max(1,(#cells-1)*34))
    return y-8
end

-- Newer / older run of the same list (the dungeon's runs, newest first).
local function RunSteps(page,content,y,width,run,runs)
    local index
    for i,r in ipairs(runs or {}) do if r==run then index=i break end end
    if not index or #runs<2 then return y end
    local function Open(other)
        page.selectedRun=other.id
        page.scroll:SetVerticalScroll(0)
        A.RefreshStats()
    end
    local newer=A.PoolButton(content,"‹ "..L["Newer run"],120,20)
    newer:SetPoint("TOPLEFT",content,"TOPLEFT",10,y-2)
    newer:SetEnabled(index>1)
    newer:SetScript("OnClick",function() if runs[index-1] then Open(runs[index-1]) end end)
    local older=A.PoolButton(content,L["Older run"].." ›",120,20)
    older:SetPoint("TOPRIGHT",content,"TOPRIGHT",-12,y-2)
    older:SetEnabled(index<#runs)
    older:SetScript("OnClick",function() if runs[index+1] then Open(runs[index+1]) end end)
    local text=A.PoolText(content,"GameFontHighlightSmall",140,y-6,width-280,L["Run %d of %d"]:format(#runs-index+1,#runs),"CENTER")
    text:SetTextColor(0.85,0.8,0.7)
    return y-30
end

local function RunView(page,content,y,width,run,runs)
    y=RunSteps(page,content,y,width,run,runs)
    local s=A.StatsSummary({run},{runOnly=true})
    local name,color,area=A.StatsRunName(run)
    page.title:SetText(name)
    page.title:SetTextColor(Hex(color))
    page.runCrumb=Clock(run.start).." · "..name
    local open=run==A.StatsCurrent()
    local level=run.level and tostring(run.level) or nil
    if level and (run.levelEnd or 0)>run.level then level=level.."→"..run.levelEnd end
    local left=open and (run.left and Clock(run.left) or L["in progress"]) or (run.stop and Clock(run.stop) or "?")
    page.zone:SetText(CharLabel(run.char,level).."|cff9b9b9b · "..DateText(run.start).." – "..left.."|r")
    local killed,total,all=A.StatsBossCount(run)
    local full=total>0 and killed>=total
    local wipes=0
    for _,n in pairs(run.wipes or {}) do wipes=wipes+n end
    local tiles={
        {L["Time"],A.StatsDuration(A.RunSeconds(run)),{{L["Entered"],DateText(run.start)},{L["Left"],open and L["in progress"] or DateText(run.stop)},
            run.stop and {L["Entered to left"],A.StatsDuration(run.stop-run.start)} or nil,(run.exits or 0)>0 and {L["Left and came back"],run.exits} or nil,
            nil}},
        XPTile(s,false,run),
        GoldTile(s),
        MobsTile(s),
        {L["Bosses"],total>0 and ((full and A.C.green or "")..killed.."/"..total..(full and "|r" or "")) or tostring(all),{full and L["Full clear"] or nil}},
        {L["Deaths"],A.StatsNumber(run.deaths),{{L["Wipes"],wipes}}},
        ItemsTile(s),
        ConsumablesTile(run),
    }
    local frames
    y,frames=TileGrid(content,y,width,tiles)
    page.liveRun=open and not run.left and run or nil
    page.liveTile=frames[1]
    local done,cells={}, {}
    local kills={}
    for _,kill in ipairs(run.bosses or {}) do kills[#kills+1]=kill done[kill.key]=true end
    table.sort(kills,function(a,b) return a.at<b.at end)
    for _,kill in ipairs(kills) do
        local boss
        local bossID=kill.key:match("^npc:(%d+)$")
        for _,candidate in ipairs(area and area.bosses or {}) do if tostring(candidate.id)==bossID then boss=candidate end end
        local meta=kill.fight and L["fight %s"]:format(A.StatsDuration(kill.fight)) or ""
        local w=run.wipes and run.wipes[kill.key]
        if w then meta=meta..(meta~="" and " · " or "")..L["%d wipes"]:format(w) end
        local items=SortedItems(run.drops and run.drops[kill.key] or {},0,run.dropLinks and run.dropLinks[kill.key])
        cells[#cells+1]={boss=boss,time=A.StatsDuration(kill.at),name=boss and A.BossName(boss) or kill.name or L["Unknown boss"],meta=meta,killed=true,items=items}
    end
    if #cells>0 then
        y=Heading(content,y,width,L["Bosses"],total>0 and L["%d of %d killed"]:format(killed,total) or nil)
        y=Timeline(content,y,width,cells)
    end
    y=PartyLine(content,y,width,run.party or {},false)
    y=LootSection(content,y,width,SortedItems(run.got or {},0),L["Your loot"],L["Vendor value %s"]:format(A.StatsMoney(s.vendor))
        ..(s.deleted>0 and ("  |cffff7777"..L["deleted %d (%s)"]:format(s.deleted,A.StatsMoney(s.deletedValue)).."|r") or "")
        ..(s.used>0 and ("  |cffffd36b"..L["used %d (%s)"]:format(s.used,A.StatsMoney(s.usedValue)).."|r") or ""))
    local rep={}
    for faction,amount in pairs(run.rep or {}) do rep[#rep+1]=faction.." +"..A.StatsNumber(amount) end
    if #rep>0 then
        table.sort(rep)
        y=Heading(content,y,width,L["Reputation"])
        local text=A.PoolText(content,"GameFontHighlightSmall",12,y,width-24,table.concat(rep,"   "))
        y=y-text:GetStringHeight()-10
    end
    local button=A.PoolButton(content,L["Delete run"],110,20)
    button:SetPoint("TOPRIGHT",content,"TOPRIGHT",-12,y-4)
    button:SetScript("OnClick",function()
        Confirm(L["Delete this run from your stats?"],function() A.StatsDeleteRuns({id=run.id}) page.selectedRun=nil A.RefreshStats() end)
    end)
    if open then
        local finish=A.PoolButton(content,L["End run"],110,20)
        finish:SetPoint("RIGHT",button,"LEFT",-8,0)
        finish:SetScript("OnClick",function() A.StatsFinishRun(run) A.RefreshStats() end)
    end
    return y-30
end

local TABS={{key="dungeons",label="Dungeons"},{key="runs",label="Latest runs"},{key="loot",label="Loot"}}
local PERIODS={{key="today",label="Today"},{key="week",label="Last 7 days"},{key="all",label="All time"}}

local function CharacterEntries()
    local chars={}
    for key,info in pairs(A.statsDB and A.statsDB.chars or {}) do chars[#chars+1]={key=key,info=info} end
    table.sort(chars,function(a,b)
        if a.key==A.charKey then return true end
        if b.key==A.charKey then return false end
        return (a.info.name or "")<(b.info.name or "")
    end)
    local list={{nil,L["All characters"]}}
    for _,char in ipairs(chars) do list[#list+1]={char.key,CharLabel(char.key)} end
    return list
end


-- Every dungeon with runs in the current character and period filter, by name.
function A.StatsDungeonList()
    local page=A.frame.statsPage
    local seen,list={},{}
    for _,run in ipairs(A.StatsRuns({char=A.db.statsChar})) do
        if run.area and not seen[run.area] and not run.entry then
            seen[run.area]=true
            list[#list+1]={key=run.area,name=(A.StatsAreaName(run.area,run))}
        end
    end
    table.sort(list,function(a,b) return a.name<b.name end)
    for i,entry in ipairs(list) do
        list[i]={text=entry.name,id=i,func=function()
            page.selected=entry.key
            page.selectedRun=nil
            A.db.statsTab=nil
            page.scroll:SetVerticalScroll(0)
            A.RefreshStats()
        end}
    end
    return list
end

function A.StatsCrumbs()
    local page=A.frame and A.frame.statsPage
    local crumbs={}
    if not page then return crumbs end
    if page.selected then
        -- The dungeon crumb goes back to that dungeon; its arrow lists the other dungeons.
        crumbs[#crumbs+1]={name=(A.StatsAreaName(page.selected)),OnClick=function()
            page.selectedRun=nil
            A.db.statsTab=nil
            A.RefreshStats()
        end,listFunc=A.StatsDungeonList}
    end
    if page.selectedRun and page.runCrumb then crumbs[#crumbs+1]={name=page.runCrumb,OnClick=function() end} end
    return crumbs
end

-- The header of the start page: your last run (a click opens it) and the instance limit.
local function StartHeader(page)
    local run=A.StatsRuns({char=A.db.statsChar})[1]
    local header=page.header
    header.last:SetShown(run~=nil)
    header.slots:Show()
    page.lastRun=run
    local area
    if run then
        local name,color
        name,color,area=A.StatsRunName(run)
        page.title:SetText(name)
        page.title:SetTextColor(Hex(color))
        local s=A.StatsRunSummary(run)
        local inside=run==A.StatsCurrent() and not run.left
        local _,_,all=A.RunBossCount(run)
        page.zone:SetText((inside and (A.C.green..L["You are in here now"].."|r") or (L["Your last run"]..": "..DateText(run.start)))
            .."  ·  "..Dur(A.RunSeconds(run)).."  ·  "..L["%d bosses"]:format(all).."  ·  "..ShortMoney(RunGold(s)))
    else
        page.title:SetText(L["Dungeon stats"])
        page.title:SetTextColor(1,0.82,0)
        page.zone:SetText(L["Every dungeon run is recorded by itself."])
    end
    local used,limit,nextFree=A.StatsInstanceLimit()
    header.slots.value:SetText(used>=limit and ("|cffff7777"..L["Full until %s"]:format(nextFree and Clock(nextFree) or "?").."|r")
        or ("|cff58c77b"..L["%d of %d free"]:format(limit-used,limit).."|r"))
    return area
end

function A.RefreshStats()
    local f=A.frame
    local page=f and f.statsPage
    if not page or not page:IsShown() or not A.statsDB then return end
    if A.db.statsChar and not A.statsDB.chars[A.db.statsChar] then A.db.statsChar=nil end
    A.db.statsMode,A.db.statsPeriod=nil,nil
    local run=FindRun(page.selectedRun)
    if page.selectedRun and not run then page.selectedRun=nil end
    local selected=page.selected
    local start=not selected and not run
    local query=start and page.query or nil
    local allRuns=A.StatsRuns({char=A.db.statsChar})
    -- Nothing in the last 7 days but older runs: show those instead of an empty page.
    if page.period=="week" and page.autoPeriod and #allRuns>0 and #A.StatsRuns(Filter(nil))==0 then page.period="all" end
    page.autoPeriod=nil
    -- The same when you open a dungeon you did not run in the chosen time.
    if start then page.arrived,page.comparing=nil,nil
    elseif selected and page.arrived~=selected then
        page.arrived=selected
        if #A.StatsRuns(Filter(selected))==0 then page.period="all" end
    end
    local tab=A.db.statsTab
    if tab~="loot" and tab~="runs" then tab="dungeons" A.db.statsTab=nil end
    local runs=A.StatsRuns(Filter(selected))
    page.runCrumb=nil
    -- "Show more" lasts while you stay on the same list.
    local listFor=tostring(selected)..":"..tab..":"..tostring(query)..":"..tostring(page.period)
    if page.listFor~=listFor then page.listLimit=nil page.listFor=listFor end
    local content=page.content
    A.WipeChildren(content)
    page.liveRun,page.liveTile=nil,nil
    local width=math.max(300,page.scroll:GetWidth()-4)
    content:SetWidth(width)
    local key=tab..":"..tostring(page.selectedRun)..":"..tostring(selected)..":"..tostring(A.db.statsChar)..":"..tostring(page.period)..":"..tostring(query)
    if page.contentKey~=key then
        page.scroll:SetVerticalScroll(0)
        page.contentKey=key
    end
    -- The start page has both rows, a dungeon's page only the one with period and character
    -- (moved up into the place of the tabs), a run neither.
    page.bar:SetShown(not run)
    page.bar:SetPoint("TOPLEFT",page.header,"BOTTOMLEFT",6,start and -6 or 26)
    page.bar:SetPoint("TOPRIGHT",page.header,"BOTTOMRIGHT",-6,start and -6 or 26)
    for _,button in pairs(page.tabs) do button:SetShown(start) end
    page.search:SetShown(start)
    page.sum:SetShown(start)
    page.scroll:SetPoint("TOPLEFT",page,"TOPLEFT",8,start and -140 or run and -76 or -108)
    page.header.last:Hide()
    page.header.slots:Hide()
    local fixed=start and tab=="loot"
    if not run then
        page.charDropdown:Update()
        for periodKey,button in pairs(page.periods) do
            A.PaintWingButton(button,not fixed and periodKey==page.period)
            button:SetEnabled(not fixed)
            button:SetAlpha(fixed and 0.4 or 1)
        end
    end
    local artArea
    local y=start and -4 or -8
    if start then
        artArea=StartHeader(page)
        for tabKey,button in pairs(page.tabs) do A.PaintWingButton(button,tabKey==tab) end
        local s=A.StatsSummaryFor(tab=="loot" and {char=A.db.statsChar} or Filter(nil))
        page.sum:SetText(tab=="loot" and L["All time"] or (RunCount(s.runs).."  ·  "..Dur(s.time).."  ·  "..HourMoney(RunGold(s)).."  ·  "..L["%d deaths"]:format(s.deaths)))
        if #allRuns==0 then y=Empty(content,y,width,L["No runs recorded here yet. Enter a dungeon and the run is tracked by itself."])
        elseif tab=="loot" then y=LootTab(page,content,y,width,allRuns,s,query)
        elseif tab=="runs" then y=RunLines(page,content,y,width,runs,query)
        else y=DungeonsTab(page,content,y,width,s,query) end
    elseif run then
        y=RunView(page,content,y,width,run,A.StatsRuns({area=run.area,char=A.db.statsChar}))
        artArea=select(3,A.StatsAreaName(run.area,run))
    else
        local name,color,area=A.StatsAreaName(selected,runs[1])
        page.title:SetText(name)
        page.title:SetTextColor(Hex(color))
        artArea=area
        page.zone:SetText(L[page.period=="today" and "Today" or page.period=="week" and "Last 7 days" or "All time"].."  ·  "..(A.db.statsChar and CharLabel(A.db.statsChar) or L["All characters"]).."  ·  "..RunCount(#runs))
        if #runs==0 then y=Empty(content,y,width,L["No runs here in this time."])
        else y=AreaView(page,content,y,width,runs,A.StatsSummaryFor(Filter(selected))) end
    end
    local w=math.max(300,page.header:GetWidth())
    if artArea then
        A.SetAreaArt(page.header.art,artArea,w,64,0.42)
    elseif page.header.art:SetTexture(STATS_ART)~=false then A.CropArt(page.header.art,STATS_ART,4/3,w,64,0.55)
    else A.CropArt(page.header.art,A.DEFAULT_ART.file,A.DEFAULT_ART.aspect,w,64,0.45) end
    page.header.art:Show()
    content:SetHeight(math.max(1,-y+8))
    page.scroll:UpdateScrollChildRect()
    page.scroll:SyncScrollBar()
    if page.liveRun and not page.ticker and C_Timer and C_Timer.NewTicker then page.ticker=C_Timer.NewTicker(1,page.Tick)
    elseif not page.liveRun and page.ticker then page.ticker:Cancel() page.ticker=nil end
    if A.UpdateCrumbs then A.UpdateCrumbs() end
end

function A.CreateStatsPage(f)
    local page=CreateFrame("Frame",nil,f.Inset)
    page:SetAllPoints(f.Inset)
    page:Hide()
    f.statsPage=page

    local header=CreateFrame("Frame",nil,page)
    header:SetPoint("TOPLEFT",page,"TOPLEFT",3,-3)
    header:SetPoint("TOPRIGHT",page,"TOPRIGHT",-3,-3)
    header:SetHeight(64)
    page.header=header
    header.art=header:CreateTexture(nil,"BACKGROUND",nil,1)
    header.art:SetAllPoints(header)
    header.shade=header:CreateTexture(nil,"BACKGROUND",nil,2)
    header.shade:SetAllPoints(header)
    A.ShadeLeft(header.shade,0.92,0.45)
    local rule=A.GoldRule(page)
    rule:SetPoint("TOPLEFT",header,"BOTTOMLEFT",0,1)
    rule:SetPoint("TOPRIGHT",header,"BOTTOMRIGHT",0,1)
    page.title=header:CreateFontString(nil,"OVERLAY",A.FontObject("GameFontNormalLarge2","GameFontNormalLarge"))
    page.title:SetPoint("TOPLEFT",header,"TOPLEFT",16,-10)
    page.title:SetWidth(420)
    page.title:SetJustifyH("LEFT")
    page.title:SetWordWrap(false)
    page.zone=header:CreateFontString(nil,"OVERLAY","GameFontHighlight")
    page.zone:SetPoint("TOPLEFT",page.title,"BOTTOMLEFT",1,-5)
    page.zone:SetWidth(500)
    page.zone:SetJustifyH("LEFT")
    page.zone:SetWordWrap(false)
    page.zone:SetTextColor(0.85,0.8,0.7)
    -- The last run: the whole left part of the header is the button.
    local last=CreateFrame("Button",nil,header)
    last:SetPoint("TOPLEFT",header,"TOPLEFT",0,0)
    last:SetPoint("BOTTOMRIGHT",header,"BOTTOMRIGHT",-170,0)
    last.glow=last:CreateTexture(nil,"HIGHLIGHT")
    last.glow:SetAllPoints(last)
    last.glow:SetColorTexture(1,0.82,0.3,0.08)
    last:SetScript("OnClick",function() if page.lastRun then Go(page,page.lastRun.area,page.lastRun.id) end end)
    last:SetScript("OnEnter",function(self) Tip(self,L["Your last run"],{L["Click to open this run."]}) end)
    last:SetScript("OnLeave",HideTip)
    header.last=last
    local slots=CreateFrame("Frame",nil,header)
    slots:SetPoint("TOPRIGHT",header,"TOPRIGHT",-14,-10)
    slots:SetSize(150,46)
    slots.label=slots:CreateFontString(nil,"OVERLAY","GameFontHighlight")
    slots.label:SetPoint("TOPRIGHT",slots,"TOPRIGHT",0,0)
    slots.label:SetText(L["Instances this hour"])
    slots.label:SetTextColor(0.85,0.8,0.7)
    slots.value=slots:CreateFontString(nil,"OVERLAY","GameFontNormalLarge")
    slots.value:SetPoint("TOPRIGHT",slots.label,"BOTTOMRIGHT",0,-5)
    slots:EnableMouse(true)
    slots:SetScript("OnEnter",function(self)
        local _,_,_,list=A.StatsInstanceLimit()
        local lines={}
        for _,slot in ipairs(list or {}) do
            local run=slot.run
            local inside=run==A.StatsCurrent() and not run.left
            lines[#lines+1]={(A.StatsAreaName(run.area,run))..(run.char~=A.charKey and (" · "..CharName(run.char)) or ""),
                inside and L["still counting"] or slot.free and L["free again at %s"]:format(Clock(slot.free)) or ""}
        end
        if #lines==0 then lines[1]=L["You have not entered an instance in the last hour."] end
        lines[#lines+1]=L["All your characters on this account count together."]
        Tip(self,L["Instances this hour"],lines)
    end)
    slots:SetScript("OnLeave",HideTip)
    header.slots=slots

    -- Row 1: what to look at, and the search. Row 2: when and who, and the totals.
    local bar=CreateFrame("Frame",nil,page)
    bar:SetPoint("TOPLEFT",header,"BOTTOMLEFT",6,-6)
    bar:SetPoint("TOPRIGHT",header,"BOTTOMRIGHT",-6,-6)
    bar:SetHeight(58)
    page.bar=bar
    page.tabs,page.periods={},{}
    for i,info in ipairs(TABS) do
        local tab=A.CreateWingButton(bar)
        tab:SetSize(118,24)
        tab:SetPoint("TOPLEFT",bar,"TOPLEFT",(i-1)*122,0)
        tab.text:SetFontObject("GameFontNormal")
        tab.text:SetText(L[info.label])
        tab:SetScript("OnClick",function()
            A.db.statsTab=info.key~="dungeons" and info.key or nil
            page.selected,page.selectedRun=nil,nil
            page.scroll:SetVerticalScroll(0)
            A.RefreshStats()
        end)
        page.tabs[info.key]=tab
    end
    for i,info in ipairs(PERIODS) do
        local button=A.CreateWingButton(bar)
        button:SetSize(84,20)
        button:SetPoint("TOPLEFT",bar,"TOPLEFT",(i-1)*87,-34)
        button.text:SetText(L[info.label])
        button:SetScript("OnClick",function() page.period=info.key A.RefreshStats() end)
        page.periods[info.key]=button
    end
    page.charDropdown=A.Dropdown(bar,170,CharacterEntries,
        function() return A.db.statsChar end,
        function(value) A.db.statsChar=value page.selectedRun=nil A.RefreshStats() end)
    page.charDropdown:SetPoint("LEFT",page.periods.all,"RIGHT",page.charDropdown.classic and -8 or 10,0)
    page.sum=bar:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    page.sum:SetPoint("RIGHT",bar,"TOPRIGHT",-4,-44)
    page.sum:SetPoint("LEFT",page.charDropdown,"RIGHT",6,0)
    page.sum:SetJustifyH("RIGHT")
    page.sum:SetWordWrap(false)
    local search=A.CreateWithTemplate("EditBox",nil,bar,"SearchBoxTemplate","InputBoxTemplate")
    search:SetSize(220,20)
    search:SetPoint("TOPRIGHT",bar,"TOPRIGHT",-4,-2)
    search:SetAutoFocus(false)
    search:SetMaxLetters(60)
    if search.Instructions then search.Instructions:SetText(L["Find an item, boss or dungeon"]) end
    search:HookScript("OnTextChanged",function(self)
        local text=(self:GetText() or ""):lower():gsub("^%s+",""):gsub("%s+$","")
        local query=text~="" and text or nil
        if query==page.query then return end
        page.query=query
        local generation=(self.generation or 0)+1
        self.generation=generation
        local function Apply()
            if self.generation~=generation then return end
            if query then
                -- Stay on the tab when it has a match, else go to the one that does.
                local all=A.StatsRuns({char=A.db.statsChar})
                local inDungeons,inLoot=false,false
                for _,run in ipairs(A.StatsRuns(Filter(nil))) do if Matches((A.StatsAreaName(run.area,run)),query) then inDungeons=true break end end
                for _,item in ipairs(DropList(page,all)) do if Matches(ItemName(item.id),query) or Matches(item.boss,query) then inLoot=true break end end
                local tab=A.db.statsTab or "dungeons"
                if tab=="loot" and not inLoot and inDungeons then A.db.statsTab=nil
                elseif tab~="loot" and not inDungeons and inLoot then A.db.statsTab="loot" end
            end
            A.RefreshStats()
        end
        if C_Timer and C_Timer.After and query then C_Timer.After(0.15,Apply) else Apply() end
    end)
    search:HookScript("OnEnterPressed",function(self) self:ClearFocus() end)
    search:HookScript("OnEscapePressed",function(self) self:SetText("") self:ClearFocus() end)
    page.search=search

    page.scroll=A.CreateScrollFrame(page)
    page.scroll:SetPoint("TOPLEFT",page,"TOPLEFT",8,-76)
    page.scroll:SetPoint("BOTTOMRIGHT",page,"BOTTOMRIGHT",-24,6)
    local content=CreateFrame("Frame",nil,page.scroll)
    content:SetSize(CONTENT_WIDTH,1)
    page.scroll:SetScrollChild(content)
    page.content=content

    page.ApplyLayout=function()
        page.scroll:UpdateScrollChildRect()
        page.scroll:SetVerticalScroll(math.min(page.scroll:GetVerticalScroll(),math.max(0,page.scroll:GetVerticalScrollRange())))
    end
    local names=CreateFrame("Frame")
    names:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    names:SetScript("OnEvent",function()
        if not page.waitingNames or names.queued or not page:IsShown() then return end
        names.queued=true
        C_Timer.After(0.4,function() names.queued=nil page.waitingNames=nil A.RefreshStats() end)
    end)
    page:SetScript("OnShow",function() page.period="week" page.autoPeriod=true A.RefreshStats() end)
    page.period="week"
    page:SetScript("OnHide",function()
        if page.ticker then page.ticker:Cancel() page.ticker=nil end
    end)
    page.Tick=function()
        if page.liveRun and page.liveRun==A.StatsCurrent() and page.liveTile then page.liveTile.value:SetText(A.StatsDuration(A.RunSeconds(page.liveRun))) end
    end
    return page
end

for key,text in pairs({["Consumables"]="Verbrauchsgüter",["Nothing used yet."]="Noch nichts verbraucht.",
    ["%d without a known price are not included."]="%d ohne bekannten Preis sind nicht enthalten."}) do
    A.locales.deDE=A.locales.deDE or {}
    if A.locales.deDE[key]==nil then A.locales.deDE[key]=text end
end

for key,text in pairs({
    ["%d h %d min"]="%d Std. %d Min.",
    ["%d min"]="%d Min.",
    ["Click to sort"]="Klicken zum Sortieren",
    ["Average run"]="Durchschnittlicher Run",
    ["Dungeon"]="Dungeon",
    ["Wing"]="Flügel",["Tribute run"]="Tribut-Run",["Fastest run"]="Schnellster Run",["Per hour with rested"]="Pro Stunde mit Erholt-Bonus",
    ["No runs here in this time."]="Keine Runs in dieser Zeit.",["Delete these runs (%d)"]="Diese Runs löschen (%d)",
    ["Compare runs"]="Runs vergleichen",
    ["Group %d"]="Gruppe %d",
    ["New group"]="Neue Gruppe",
    ["Remove group"]="Gruppe entfernen",
    ["Empty group"]="Gruppe leeren",
    ["Name of the group:"]="Name der Gruppe:",
    ["Click, then click runs to put them into this group."]="Klicken, dann Runs anklicken, um sie in diese Gruppe zu legen.",
    ["Right-click: rename."]="Rechtsklick: umbenennen.",
    ["%s faster"]="%s schneller",
    ["%s slower"]="%s langsamer",
    ["Time to the chest"]="Zeit bis zur Truhe",
    ["Time to the last boss"]="Zeit bis zum letzten Boss",
    ["Whole run"]="Ganzer Run",
    ["Gold per run"]="Gold pro Run",
    ["Deaths per run"]="Tode pro Run",
    ["Close"]="Schließen",
    ["Older"]="Ältere",
    ["Newer"]="Neuere",
    ["Click: into the lit group. Right-click: open the run."]="Klick: in die leuchtende Gruppe. Rechtsklick: Run öffnen.",
    ["Click Group 1, then click the runs you want in it. Then click Group 2 and click those runs."]="Klicke auf Gruppe 1 und dann auf die Runs, die hinein sollen. Dann auf Gruppe 2 und auf deren Runs.",
    ["Shift-click takes all runs in between. Right-click opens a run. Gray: too small to mean anything."]="Umschalt-Klick nimmt alle Runs dazwischen. Rechtsklick öffnet einen Run. Grau: zu klein, um etwas zu bedeuten.",
    ["%s per hour"]="%s pro Stunde",
    ["Latest runs"]="Letzte Runs",
    ["Last 7 days"]="Letzte 7 Tage",
    ["When"]="Wann",
    ["Dropped by"]="Fallen gelassen von",
    ["How often"]="Wie oft",
    ["%d in %d kills"]="%d in %d Kills",
    ["%d times"]="%d-mal",["1 run"]="1 Run",
    ["and %d more"]="und %d weitere",
    ["Item"]="Gegenstand",
    ["That never dropped in your runs."]="Das ist in deinen Runs nie gefallen.",
    ["Nothing found here. Try another tab or \"All time\"."]="Hier nichts gefunden. Versuch einen anderen Reiter oder die gesamte Zeit.",
    ["Click to open this run."]="Klicken, um diesen Run zu öffnen.",
    ["Oldest on the left. Green: the shortest, %s."]="Links der älteste. Grün: der kürzeste, %s.",
    ["What the bosses gave you"]="Was die Bosse fallen ließen",
    ["You are in here now"]="Du bist gerade hier drin",
    ["Your last run"]="Dein letzter Run",
    ["%d bosses"]="%d Bosse",
    ["Every dungeon run is recorded by itself."]="Jeder Dungeon-Run wird von selbst aufgezeichnet.",
    ["Full until %s"]="Voll bis %s",
    ["%d of %d free"]="%d von %d frei",
    ["%d deaths"]="%d Tode",
    ["free again at %s"]="wieder frei um %s",
    ["You have not entered an instance in the last hour."]="Du warst in der letzten Stunde in keiner Instanz.",
    ["All your characters on this account count together."]="Alle deine Charaktere auf diesem Account zählen zusammen.",
    ["Find an item, boss or dungeon"]="Item, Boss oder Dungeon finden",
    ["Delete all stats"]="Alle Statistiken löschen",
    ["Delete"]="Löschen",
    ["Old stats"]="Alte Statistiken",
    ["Deletes the runs older than 30 days. Newer runs stay."]="Löscht die Runs, die älter als 30 Tage sind. Neuere bleiben.",
    ["All stats"]="Alle Statistiken",
    ["Deletes every recorded run of all characters."]="Löscht alle aufgezeichneten Runs aller Charaktere.",
}) do
    if A.locales.deDE[key]==nil then A.locales.deDE[key]=text end
end
