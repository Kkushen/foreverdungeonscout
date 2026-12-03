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

local function Since()
    local period=A.db.statsPeriod
    local now=A.StatsNow()
    if period=="today" then
        local d=DateFn("*t",now)
        return now-((d.hour or 0)*3600+(d.min or 0)*60+(d.sec or 0))
    elseif period=="reset" then
        return A.StatsWeekStart()
    end
end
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

-- Each tile gets a picture that fits what it counts, drawn at its own size on the right and
-- fading into the tile (never stretched), inside the same frame as the dungeon cards.
local TILE_ICONS
local function TileIcon(label)
    if not TILE_ICONS then
        local I="Interface\\Icons\\"
        TILE_ICONS={
            [L["Runs"]]=I.."Ability_Rogue_Sprint",[L["Avg. run time"]]=I.."INV_Misc_PocketWatch_01",
            [L["Fastest clear"]]=I.."INV_Misc_PocketWatch_02",[L["Time inside"]]=I.."INV_Misc_PocketWatch_01",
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

local function TableRow(content,kind,columns,y,width,index,selected)
    local row=A.PoolFrame(content,kind,"Button",nil,function(b)
        b.bg=b:CreateTexture(nil,"BACKGROUND")
        b.bg:SetAllPoints(b)
        b.icon=b:CreateTexture(nil,"ARTWORK")
        b.icon:SetSize(14,14)
        b.icon:SetPoint("TOPLEFT",b,"TOPLEFT",6,-4)
        b.cells={}
        for c=1,#columns do
            b.cells[c]=A.Text(b,c==1 and "GameFontHighlight" or "GameFontHighlightSmall",columns[c][1],-4,columns[c][2],"",columns[c][3])
            b.cells[c]:SetWordWrap(false)
        end
        b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight","ADD")
    end)
    row:SetPoint("TOPLEFT",content,"TOPLEFT",4,y)
    row:SetSize(width-8,TABLE_ROW+2)
    row.icon:Hide()
    if selected then row.bg:SetColorTexture(0.75,0.55,0.16,0.34) else A.PaintTint(row.bg,"row",A.StripeAlpha(index,false)*2) end
    for c=1,#columns do row.cells[c]:SetText("") row.cells[c]:SetTextColor(1,1,1) end
    return row
end

local function TableHeader(content,y,columns,headers)
    for i,col in ipairs(columns) do
        local text=A.PoolText(content,"GameFontNormalSmall",col[1]+4,y,col[2],headers[i],col[3])
        text:SetWordWrap(false)
    end
    return y-16
end

-- Column layouts were drawn for 560 px; the page is now full width.
local CONTENT_WIDTH=A.FRAME_WIDTH-10-16-24
-- Molten Core's loading screen (LoadingScreens 192).
local STATS_ART=131851
local function Widen(columns)
    local k=(CONTENT_WIDTH-20)/560
    for _,col in ipairs(columns) do col[1]=math.floor(col[1]*k) col[2]=math.floor(col[2]*k) end
    return columns
end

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


-- One card per dungeon, like the Dungeons tab: picture and name, then runs and average time,
-- XP and gold per hour, and when you last ran it. A click opens the dungeon.
local AREA_CARD_HEIGHT=112
local function CreateAreaCard(card)
    card.art=card:CreateTexture(nil,"BACKGROUND")
    card.art:SetPoint("TOPLEFT",card,"TOPLEFT",3,-3)
    card.art:SetPoint("BOTTOMRIGHT",card,"BOTTOMRIGHT",-3,3)
    -- Darker towards the bottom, so the numbers read on any picture.
    card.shade=card:CreateTexture(nil,"BACKGROUND",nil,1)
    card.shade:SetPoint("BOTTOMLEFT",card,"BOTTOMLEFT",3,3)
    card.shade:SetPoint("BOTTOMRIGHT",card,"BOTTOMRIGHT",-3,3)
    card.shade:SetHeight(60)
    card.shade:SetColorTexture(1,1,1,1)
    if not (card.shade.SetGradient and CreateColor and pcall(card.shade.SetGradient,card.shade,"VERTICAL",CreateColor(0,0,0,0.85),CreateColor(0,0,0,0))) then card.shade:SetColorTexture(0,0,0,0.5) end
    A.ButtonArt(card,"DungeonButton-Up","DungeonButton-Down","DungeonButton-Highlight")
    card.label=card:CreateFontString(nil,"OVERLAY",A.FontObject("QuestTitleFontBlackShadow","GameFontNormalLarge"))
    card.label:SetPoint("TOP",card,"TOP",0,-10)
    card.label:SetWidth(A.CARD_WIDTH-24)
    card.label:SetJustifyH("CENTER")
    if card.label.SetMaxLines then card.label:SetMaxLines(2) end
    card.cells={}
    for i=1,5 do
        local cell=card:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
        cell:SetWordWrap(false)
        card.cells[i]=cell
    end
    local c=card.cells
    c[5]:SetPoint("BOTTOMLEFT",card,"BOTTOMLEFT",9,9)
    c[5]:SetTextColor(0.75,0.7,0.6)
    c[3]:SetPoint("BOTTOMLEFT",c[5],"TOPLEFT",0,3)
    c[1]:SetPoint("BOTTOMLEFT",c[3],"TOPLEFT",0,3)
    c[2]:SetPoint("BOTTOMRIGHT",card,"BOTTOMRIGHT",-9,9+2*15)
    c[4]:SetPoint("BOTTOMRIGHT",card,"BOTTOMRIGHT",-9,9+15)
    for _,i in ipairs({2,4}) do c[i]:SetJustifyH("RIGHT") end
end

local function AreaCards(page,content,y,width,s)
    local list={}
    for _,area in pairs(s.areas) do list[#list+1]=area end
    if #list==0 then return y end
    -- Most recently run dungeon first.
    table.sort(list,function(a,b) if (a.last or 0)~=(b.last or 0) then return (a.last or 0)>(b.last or 0) end return a.key<b.key end)
    y=Heading(content,y,width,L["Dungeons"])
    local gap=A.CARD_GAP
    local columns=math.max(1,math.floor((width+gap)/(A.CARD_WIDTH+gap)))
    local left=math.floor((width-(columns*A.CARD_WIDTH+(columns-1)*gap))/2)
    for i,area in ipairs(list) do
        local card=A.PoolFrame(content,"statsAreaCard","Button",nil,CreateAreaCard)
        card:SetSize(A.CARD_WIDTH,AREA_CARD_HEIGHT)
        local column,line=(i-1)%columns,math.floor((i-1)/columns)
        card:SetPoint("TOPLEFT",content,"TOPLEFT",left+column*(A.CARD_WIDTH+gap),y-2-line*(AREA_CARD_HEIGHT+gap))
        local name,_,info=A.StatsAreaName(area.key,area.run)
        if info then A.SetCardArt(card.art,info,A.CARD_WIDTH-6,AREA_CARD_HEIGHT-6)
        else A.CropArt(card.art,A.DEFAULT_ART.file,A.DEFAULT_ART.aspect,A.CARD_WIDTH-6,AREA_CARD_HEIGHT-6,0.45) end
        card.label:SetText(name)
        local done=(area.doneRuns or 0)>0
        local hours=area.time/3600
        local c=card.cells
        c[1]:SetText(L["%d runs"]:format(area.runs))
        c[2]:SetText(A.StatsDuration(done and area.doneTime/area.doneRuns or area.time/math.max(1,area.runs)))
        -- Without the rested bonus, like the XP per hour tile above.
        c[3]:SetText(area.time>=60 and (A.StatsNumber((area.xp-(area.rested or 0))/hours).." "..L["XP/h"]) or "—")
        c[4]:SetText(area.time>=60 and (HourMoney((area.money or 0)/hours)..L["/h"]) or "")
        c[5]:SetText(L["Last"]..": "..Ago(area.last))
        card:SetScript("OnClick",function()
            page.selected=area.key
            page.selectedRun=nil
            A.db.statsTab=nil
            page.scroll:SetVerticalScroll(0)
            A.RefreshStats()
        end)
        card:SetScript("OnEnter",function(self)
            GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
            GameTooltip:SetText(name)
            GameTooltip:AddDoubleLine(L["Runs"],area.runs,1,0.82,0,1,1,1)
            GameTooltip:AddDoubleLine(L["Avg. time"],c[2]:GetText(),1,0.82,0,1,1,1)
            GameTooltip:AddDoubleLine(L["XP per hour"],c[3]:GetText(),1,0.82,0,1,1,1)
            GameTooltip:AddDoubleLine(L["Gold per hour"],c[4]:GetText(),1,0.82,0,1,1,1)
            GameTooltip:AddDoubleLine(L["Last run"],Ago(area.last),1,0.82,0,1,1,1)
            GameTooltip:Show()
        end)
        card:SetScript("OnLeave",A.HideTip)
    end
    return y-2-math.ceil(#list/columns)*(AREA_CARD_HEIGHT+gap)-4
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
    local killedCount=0
    local function Add(boss,data)
        local killed=data and data.kills>0
        if killed then killedCount=killedCount+1 end
        local name=boss and A.BossName(boss) or (data and data.name) or L["Unknown boss"]
        if boss and boss.rare then name=name.." |cff9fb4c9("..L["Rare"]..")|r" end
        local meta=L["Not killed yet"]
        if killed then
            meta=L["%d kills"]:format(data.kills)
            if data.wipes>0 then meta=meta.." · "..L["%d wipes"]:format(data.wipes) end
            if data.best then meta=meta.." · "..L["best %s"]:format(A.StatsDuration(data.best)) end
        elseif data and data.wipes>0 then meta=L["%d wipes"]:format(data.wipes) end
        cells[#cells+1]={boss=boss,name=name,meta=meta,killed=killed,items=data and SortedItems(data.drops,0,data.links) or nil}
    end
    for _,boss in ipairs(area and area.bosses or {}) do
        seen["npc:"..boss.id]=true
        Add(boss,s.bosses["npc:"..boss.id])
    end
    for bossKey,data in pairs(s.bosses) do
        if not seen[bossKey] and data.kills+data.wipes>0 then Add(nil,data) end
    end
    if #cells==0 then return y end
    y=Heading(content,y,width,L["Bosses and their drops"],L["%d of %d killed"]:format(killedCount,#cells))
    return BossGrid(content,y,width,cells)
end

local SLOT_COLUMNS=Widen({{8,200,"LEFT"},{212,150,"LEFT"},{364,186,"RIGHT"}})
local function InstanceLimit(content,y,width)
    local used,limit,nextFree,slots=A.StatsInstanceLimit()
    if used==0 then return y end
    local note=used>=limit and ("|cffff7777"..L["Full · next instance at %s"]:format(nextFree and Clock(nextFree) or "?").."|r")
        or ("|cff58c77b"..L["%d more now"]:format(limit-used).."|r")
    y=Heading(content,y,width,L["Instances this hour"].."  "..used.."/"..limit,note)
    local now=A.StatsNow()
    for i,slot in ipairs(slots) do
        local run=slot.run
        local row=TableRow(content,"statsSlotRow",SLOT_COLUMNS,y,width,i)
        local name,color=A.StatsAreaName(run.area,run)
        -- The limit counts every character on the account: name the other characters.
        row.cells[1]:SetText(run.char~=A.charKey and (name.."|cff9b9b9b · "..CharName(run.char).."|r") or name)
        row.cells[1]:SetTextColor(1,1,1)
        local inside=run==A.StatsCurrent() and not run.left
        local exit=run.left or run.stop
        row.cells[2]:SetText(Clock(run.start).." – "..(inside and L["inside"] or (exit and Clock(exit) or "?")))
        -- Counts until one hour after the instance ended (the last time you left it).
        local status=inside and L["still counting"] or slot.free and L["frees %s (in %s)"]:format(Clock(slot.free),A.StatsDuration(slot.free-now)) or ""

        row.cells[3]:SetText(status or "")
        -- A short visit has no run page of its own: it only counts toward the limit.
        if run.entry then row:SetScript("OnClick",nil) else row:SetScript("OnClick",function()
            local page=A.frame.statsPage
            A.db.statsTab=nil
            page.selected=run.area
            page.selectedRun=run.id
            page.scroll:SetVerticalScroll(0)
            A.RefreshStats()
        end) end
        y=y-TABLE_ROW-4
    end
    return y-8
end

local RUN_COLUMNS=Widen({{8,150,"LEFT"},{160,56,"RIGHT"},{232,150,"LEFT"},{384,52,"RIGHT"},{438,52,"RIGHT"},{492,68,"RIGHT"}})
-- A dungeon's runs as a table, newest first; a click opens the run.
-- Date always day.month (23.11.), the run's start – end, then its duration.
local function RunsTable(page,content,y,width,runs,limit)
    if #runs==0 then
        local empty=A.PoolText(content,"GameFontHighlight",14,y-6,width-28,L["No runs recorded here yet. Enter a dungeon and the run is tracked by itself."])
        return y-empty:GetStringHeight()-16
    end
    local one=page.selected~=nil
    y=TableHeader(content,y,RUN_COLUMNS,{L["Time"],L["Duration"],L["Character"],L["Bosses"],L["XP"],L["Gold"]})
    local cap=limit or page.listLimit or (one and 5 or 100)
    for i=1,math.min(#runs,cap) do
        local run=runs[i]
        local row=TableRow(content,"statsRunRow6",RUN_COLUMNS,y,width,i,false)
        local open=run==A.StatsCurrent()
        local stop=open and run.left or run.stop
        local span=DateFn("%d.%m. ",run.start)..Clock(run.start).." – "..(stop and Clock(stop) or "…")
        row.cells[1]:SetText((open and A.C.green or "")..span..(open and "|r" or ""))
        row.cells[2]:SetText(A.StatsDuration(A.RunSeconds(run)))
        row.cells[3]:SetText(CharLabel(run.char,run.level))
        local killed,total,all=A.RunBossCount(run)
        row.cells[4]:SetText(total>0 and ((killed>=total and A.C.green or "")..killed.."/"..total..(killed>=total and "|r" or "")) or tostring(all))
        local s=A.StatsRunSummary(run)
        row.cells[5]:SetText(A.StatsNumber(s.xp+s.outsideQuestXP))
        row.cells[6]:SetText(ShortMoney(s.money-s.spent+(s.worth or s.vendor)))
        -- A run opens on the Dungeons tab, under its dungeon, so going back shows that dungeon.
        row:SetScript("OnClick",function()
            page.selected=page.selected or run.area
            page.selectedRun=run.id
            A.db.statsTab=nil
            page.scroll:SetVerticalScroll(0)
            A.RefreshStats()
        end)
        y=y-TABLE_ROW-4
    end
    if not limit and #runs>cap then
        local more=A.PoolButton(content,L["Show more (%d)"]:format(#runs-cap),170,22)
        more:SetPoint("TOPLEFT",content,"TOPLEFT",12,y-2)
        more:SetScript("OnClick",function() page.listLimit=cap+(one and 10 or 100) A.RefreshStats() end)
        y=y-30
    end
    return y-8
end

-- All dungeons: what is left this hour, the totals, and one card per dungeon.
-- One dungeon: its totals, its runs (newest first), then its bosses with their drops.
local function OverviewView(page,content,y,width,runs,s)
    local selected=page.selected
    if not selected then y=InstanceLimit(content,y,width) end
    local hours=s.time/3600
    local tiles={
        {L["Runs"],A.StatsNumber(s.runs),{{L["Full clears"],s.clears},{L["Time inside"],A.StatsDuration(s.time)},{L["Avg. run time"],A.StatsDuration(s.avgTime)}}},
        selected and {L["Fastest clear"],s.fastest and A.StatsDuration(s.fastest) or "—",s.fastestRun and {{DateText(s.fastestRun.start),CharName(s.fastestRun.char)}} or nil}
            or {L["Avg. run time"],A.StatsDuration(s.avgTime),{{L["Time inside"],A.StatsDuration(s.time)}}},
        XPTile(s,true),
        {L["XP per hour"],A.StatsNumber(s.xpHour),{L["Without rested bonus."],s.rested>0 and {L["With rested"],A.StatsNumber(s.xpHourAll)} or nil}},
        GoldTile(s),
        {L["Gold per hour"],HourMoney(hours>0.0167 and (s.money-s.spent+(s.worth or s.vendor))/hours or 0),nil},
        MobsTile(s),
        {L["Deaths"],A.StatsNumber(s.deaths),{{L["Wipes"],s.wipes},{L["Boss kills"],s.bossKills}}},
    }
    y=TileGrid(content,y,width,tiles)-6
    if selected then
        y=Heading(content,y,width,L["Runs"],L["%d runs"]:format(#runs))
        y=RunsTable(page,content,y,width,runs)
        y=BossBlocks(content,y,width,s,selected)
    else
        y=AreaCards(page,content,y,width,s)
    end
    -- Everything shown, or only runs older than 30 days (same character and dungeon filter).
    local filter=Filter(selected)
    -- Named after what it removes: a dungeon, a character, both, or everything.
    local what
    if filter.since then what=L["Delete these stats"]
    elseif filter.area and filter.char then what=L["Delete stats for %s"]:format(CharName(filter.char).." · "..A.StatsAreaShort(filter.area))
    elseif filter.area then what=L["Delete stats for %s"]:format(A.StatsAreaName(filter.area))
    elseif filter.char then what=L["Delete stats for %s"]:format(CharName(filter.char))
    else what=L["Delete all stats"] end
    local reset=A.PoolButton(content,what,150,22)
    local label=reset.GetFontString and reset:GetFontString()
    reset:SetWidth(math.max(150,math.min(320,(label and label:GetStringWidth() or 120)+32)))
    reset:SetPoint("TOPRIGHT",content,"TOPRIGHT",-12,y-4)
    reset:SetScript("OnClick",function()
        local count=#runs
        Confirm(L["Delete the %d runs shown (%s)? This cannot be undone."]:format(count,selected and A.StatsAreaName(selected) or L["All dungeons"]),
            function() A.StatsDeleteRuns(filter) A.RefreshStats() end)
    end)
    local old=A.PoolButton(content,L["Delete older than 30 days"],180,22)
    old:SetPoint("RIGHT",reset,"LEFT",-8,0)
    local cutoff=A.StatsNow()-30*86400
    local older=0
    for _,run in ipairs(A.StatsRuns({char=filter.char,area=filter.area})) do if (run.start or 0)<cutoff then older=older+1 end end
    old:SetEnabled(older>0)
    old:SetScript("OnClick",function()
        local keepFilter={char=filter.char,area=filter.area,before=cutoff}
        Confirm(L["Delete the %d runs older than 30 days? Newer runs stay. This cannot be undone."]:format(older),
            function() A.StatsDeleteRuns(keepFilter) A.RefreshStats() end)
    end)
    return y-34
end

local function LootView(page,content,y,width,s)
    local items=SortedItems(s.loot,0)
    if #items==0 then
        local empty=A.PoolText(content,"GameFontHighlight",14,y-6,width-28,L["No loot recorded here yet."])
        return y-empty:GetStringHeight()-16
    end
    local tiles={GoldTile(s),ItemsTile(s),
        {L["Deleted items"],A.StatsNumber(s.deleted),{{L["Vendor value"],A.StatsMoney(s.deletedValue)}}},
        {L["Used items"],A.StatsNumber(s.used),{{L["Vendor value"],A.StatsMoney(s.usedValue)}}}}
    y=TileGrid(content,y,width,tiles)-6
    for quality=5,0,-1 do
        local group={}
        for _,item in ipairs(items) do if item.q==quality then group[#group+1]=item end end
        if #group>0 then
            local value=s.vendorQuality[quality] or 0
            y=LootSection(content,y,width,group,L[QUALITY_LABELS[quality]],value>0 and L["Vendor value %s"]:format(A.StatsMoney(value)) or nil)
        end
    end
    return y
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
    local name,color,area=A.StatsAreaName(run.area,run)
    page.title:SetText(name)
    page.title:SetTextColor(Hex(color))
    page.runCrumb=Clock(run.start).." · "..name
    local open=run==A.StatsCurrent()
    local level=run.level and tostring(run.level) or nil
    if level and (run.levelEnd or 0)>run.level then level=level.."→"..run.levelEnd end
    local left=open and (run.left and Clock(run.left) or L["in progress"]) or (run.stop and Clock(run.stop) or "?")
    page.zone:SetText(CharLabel(run.char,level).."|cff9b9b9b · "..DateText(run.start).." – "..left.."|r")
    local killed,total,all=A.RunBossCount(run)
    local full=total>0 and killed>=total
    local wipes=0
    for _,n in pairs(run.wipes or {}) do wipes=wipes+n end
    local tiles={
        {L["Time inside"],A.StatsDuration(A.RunSeconds(run)),{{L["Entered"],DateText(run.start)},{L["Left"],open and L["in progress"] or DateText(run.stop)},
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
        if #items==0 then meta=meta..(meta~="" and " · " or "")..L["no drops recorded"] end
        cells[#cells+1]={boss=boss,time=A.StatsDuration(kill.at),name=boss and A.BossName(boss) or kill.name or L["Unknown boss"],meta=meta,killed=true,items=items}
    end
    for _,boss in ipairs(area and area.bosses or {}) do
        if not done["npc:"..boss.id] and A.StatsRequiredBoss(boss) then cells[#cells+1]={boss=boss,time="—",name=A.BossName(boss),meta=L["Not killed"]} end
    end
    if #cells>0 then
        y=Heading(content,y,width,L["Bosses"],total>0 and L["%d of %d killed"]:format(killed,total) or nil)
        y=BossGrid(content,y,width,cells)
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

-- Two views: dungeons (totals, one dungeon with its runs, one run) and the loot.
local TABS={
    {key="overview",label="Dungeons",icon="INV_Misc_Bone_HumanSkull_01",piece="Tab-BossIcon"},
    {key="loot",label="Loot",icon="INV_Box_02",piece="Tab-LootIcon"},
}
local TAB_TITLES={overview="Dungeons",loot="Loot"}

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

local function FindRun(id)
    if not id then return end
    local current=A.StatsCurrent()
    if current and current.id==id then return current end
    for _,run in ipairs(A.statsDB.runs) do if run.id==id then return run end end
end

-- Every dungeon with runs in the current character and period filter, by name.
function A.StatsDungeonList()
    local page=A.frame.statsPage
    local seen,list={},{}
    for _,run in ipairs(A.StatsRuns(Filter(nil))) do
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

function A.RefreshStats()
    local f=A.frame
    local page=f and f.statsPage
    if not page or not page:IsShown() or not A.statsDB then return end
    if A.db.statsChar and not A.statsDB.chars[A.db.statsChar] then A.db.statsChar=nil end
    A.db.statsMode=nil
    if A.db.statsPeriod=="week" then A.db.statsPeriod="reset" end
    if A.db.statsPeriod~="reset" and A.db.statsPeriod~="today" then A.db.statsPeriod=nil end
    local tab=A.db.statsTab
    if tab~="loot" then tab="overview" A.db.statsTab=nil end
    page.charDropdown:Update()
    page.periodDropdown:Update()
    for key,sideTab in pairs(page.tabs) do sideTab:SetSelected(key==tab) end
    local selected=page.selected
    local runs=A.StatsRuns(Filter(selected))
    local run=FindRun(page.selectedRun)
    if page.selectedRun and not run then page.selectedRun=nil end
    page.runCrumb=nil
    -- "Show more" lasts while you stay with the same dungeon (and its runs).
    if page.listFor~=tostring(selected) then page.listLimit=nil page.listFor=tostring(selected) end
    local content=page.content
    A.WipeChildren(content)
    page.liveRun,page.liveTile=nil,nil
    local width=math.max(300,page.scroll:GetWidth()-4)
    content:SetWidth(width)
    local key=tab..":"..tostring(page.selectedRun)..":"..tostring(selected)..":"..tostring(A.db.statsChar)..":"..(A.db.statsPeriod or "all")
    if page.contentKey~=key then
        page.scroll:SetVerticalScroll(0)
        page.contentKey=key
    end
    local scope=(A.db.statsChar and CharLabel(A.db.statsChar) or L["All characters"])
    local periodName=A.db.statsPeriod=="today" and L["Today"] or A.db.statsPeriod=="reset" and L["This reset"] or L["All time"]
    local artArea
    if selected then
        local name,color,area=A.StatsAreaName(selected,runs[1])
        page.title:SetText(name)
        page.title:SetTextColor(Hex(color))
        artArea=area
    else
        page.title:SetText(L["Dungeon stats"])
        page.title:SetTextColor(1,0.82,0)
    end
    page.zone:SetText(scope.."  ·  "..periodName.."  ·  "..L["%d runs"]:format(#runs))
    local y=-8
    local s
    if run then
        y=RunView(page,content,y,width,run,page.selected and runs or A.StatsRuns(Filter(run.area)))
        local _,_,area=A.StatsAreaName(run.area,run)
        artArea=area or artArea
    else
        s=A.StatsSummaryFor(Filter(selected))
        if tab=="loot" then
            y=LootView(page,content,y,width,s)
        elseif #runs==0 then
            local empty=A.PoolText(content,"GameFontHighlight",14,y-6,width-28,L["No runs recorded here yet. Enter a dungeon and the run is tracked by itself."])
            y=y-empty:GetStringHeight()-16
        else
            y=OverviewView(page,content,y,width,runs,s)
        end
    end
    if artArea then
        A.SetAreaArt(page.header.art,artArea,math.max(300,page.header:GetWidth()),64,0.42)
        page.header.art:Show()
    else
        -- No dungeon picked: Molten Core's loading screen, like the art on a dungeon's header.
        local w=math.max(300,page.header:GetWidth())
        if page.header.art:SetTexture(STATS_ART)~=false then A.CropArt(page.header.art,STATS_ART,4/3,w,64,0.55)
        else A.CropArt(page.header.art,A.DEFAULT_ART.file,A.DEFAULT_ART.aspect,w,64,0.45) end
        page.header.art:Show()
    end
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
    page.zone:SetWidth(440)
    page.zone:SetJustifyH("LEFT")
    page.zone:SetWordWrap(false)
    page.zone:SetTextColor(0.85,0.8,0.7)
    page.periodDropdown=A.Dropdown(header,130,
        function() return {{nil,L["All time"]},{"reset",L["This reset"]},{"today",L["Today"]}} end,
        function() return A.db.statsPeriod end,
        function(value) A.db.statsPeriod=value A.RefreshStats() end)
    A.PlaceDropdown(page.periodDropdown,"RIGHT",header,"RIGHT",-14,0)
    page.charDropdown=A.Dropdown(header,180,CharacterEntries,
        function() return A.db.statsChar end,
        function(value) A.db.statsChar=value page.selectedRun=nil A.RefreshStats() end)
    A.PlaceDropdown(page.charDropdown,"RIGHT",page.periodDropdown,"LEFT",-8,0)

    page.scroll=A.CreateScrollFrame(page)
    page.scroll:SetPoint("TOPLEFT",page,"TOPLEFT",8,-76)
    page.scroll:SetPoint("BOTTOMRIGHT",page,"BOTTOMRIGHT",-24,6)
    local content=CreateFrame("Frame",nil,page.scroll)
    content:SetSize(CONTENT_WIDTH,1)
    page.scroll:SetScrollChild(content)
    page.content=content

    page.tabs={}
    for i,info in ipairs(TABS) do
        local tab=A.CreateSideTab(f,page,{label=TAB_TITLES[info.key],round=info.round,atlas=info.atlas,file=info.file,piece=info.piece,icon=info.icon},i)
        tab:SetScript("OnClick",function()
            A.db.statsTab=info.key~="overview" and info.key or nil
            page.selectedRun=nil
            page.scroll:SetVerticalScroll(0)
            A.RefreshStats()
        end)
        page.tabs[info.key]=tab
    end
    page.ApplyLayout=function()
        page.scroll:UpdateScrollChildRect()
        page.scroll:SetVerticalScroll(math.min(page.scroll:GetVerticalScroll(),math.max(0,page.scroll:GetVerticalScrollRange())))
    end
    page:SetScript("OnShow",function() A.RefreshStats() end)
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
