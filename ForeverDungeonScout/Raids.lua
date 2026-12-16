local _, A = ...
local L = A.L

-- Raids page: raid cards; a raid opens like a dungeon (header and the journal's side tabs:
-- Quests, Guide, Map, Loot); "Your IDs" lists the lockouts of all your characters.
-- Client data comes first: saved instances (GetSavedInstanceInfo) for lockouts,
-- the Legacy achievements' criteria for localized encounter names and whether
-- each boss was ever defeated, GetRealZoneText for known raid map names.
-- Guide data only fills what the client does not know yet.

local lastRequest=0
local PaintEntrances

local function Normal(text)
    local value=(text or ""):lower():gsub("^the ",""):gsub("[%s%p]","")
    return value
end

local function Now() return GetServerTime and GetServerTime() or time() end

function A.RaidName(raid)
    if raid.mapId and GetRealZoneText then
        local name=A.PlainText(GetRealZoneText(raid.mapId))
        if name and name~="" then return name end
    end
    return raid.name
end

function A.RaidUnlocked(raid)
    return not raid.unlockTime or Now()>=raid.unlockTime
end

local function UnlockDate(raid)
    local y,m,d=(raid.unlock or ""):match("^(%d+)%-(%d+)%-(%d+)$")
    if y and FormatShortDate then
        local ok,text=pcall(FormatShortDate,tonumber(d),tonumber(m),tonumber(y))
        if ok and text then return text end
    end
    return raid.unlock or ""
end

local function ResetText(seconds)
    if SecondsToTime then return SecondsToTime(math.max(0,seconds or 0),true) end
    return math.floor((seconds or 0)/3600).."h"
end

-- Current character's raid lockouts, straight from the client.
function A.RaidLockouts()
    local list={}
    if not (GetNumSavedInstances and GetSavedInstanceInfo) then return list end
    for i=1,GetNumSavedInstances() do
        local name,id,reset,_,locked,extended,_,isRaid,maxPlayers,difficultyName,numEncounters,progress,_,instanceId=GetSavedInstanceInfo(i)
        name=A.PlainText(name)
        if name and isRaid and (locked or extended) then
            local lock={name=name,id=id,reset=reset or 0,extended=extended,maxPlayers=maxPlayers,difficultyName=difficultyName,
                total=numEncounters or 0,killed=progress or 0,mapId=instanceId,bosses={}}
            if GetSavedInstanceEncounterInfo then
                for e=1,lock.total do
                    local boss,_,dead=GetSavedInstanceEncounterInfo(i,e)
                    boss=A.PlainText(boss)
                    if boss then lock.bosses[#lock.bosses+1]={name=boss,killed=dead and true or false} end
                end
            end
            list[#list+1]=lock
        end
    end
    return list
end

function A.RaidLockout(raid,lockouts)
    local names={[Normal(raid.name)]=true,[Normal(A.RaidName(raid))]=true}
    for _,lock in ipairs(lockouts or A.RaidLockouts()) do
        if (raid.mapId and lock.mapId==raid.mapId) or names[Normal(lock.name)] then return lock end
    end
end

-- Legacy achievement for the raid; its criteria are the encounters (first entry
-- is the "complete the raid" summary when there is one more criterion than bosses).
function A.RaidAchievement(raid)
    if not GetAchievementInfo then return end
    for _,id in ipairs(raid.achievements or {}) do
        local ok,achievementID,name,_,completed=pcall(GetAchievementInfo,id)
        if ok and achievementID then
            local criteria={}
            local count=GetAchievementNumCriteria and GetAchievementNumCriteria(id) or 0
            for i=1,count do
                local text,_,done=GetAchievementCriteriaInfo(id,i)
                text=A.PlainText(text)
                if text then criteria[#criteria+1]={name=text,done=done and true or false} end
            end
            return {id=id,name=name,completed=completed and true or false,criteria=criteria}
        end
    end
end

function A.RaidEncounters(raid,lock,achievement)
    local bosses=raid.bosses or {}
    -- The Trash entry (loot only) is not an encounter and has no criterion; optional bosses
    -- (Umbrinoth) are encounters outside the achievement.
    local count=0
    for _,boss in ipairs(bosses) do if not boss.trash and not boss.optional then count=count+1 end end
    local criteria=achievement and achievement.criteria or {}
    local offset=#criteria==count+1 and 1 or 0
    local killed={}
    for _,boss in ipairs(lock and lock.bosses or {}) do if boss.killed then killed[Normal(boss.name)]=true end end
    -- A criterion with the boss's own name wins (English clients); otherwise by position.
    local byName={}
    for _,criterion in ipairs(criteria) do if criterion.name and criterion.name~="" then byName[Normal(criterion.name)]=criterion end end
    local list={}
    for i,boss in ipairs(bosses) do
        local criterion=not boss.trash and (byName[Normal(boss.name)] or (not boss.optional and #criteria>=count and criteria[i+offset])) or nil
        local name=boss.trash and L["Trash"] or criterion and criterion.name~="" and criterion.name or boss.name
        list[i]={name=name,trash=boss.trash,ever=criterion and criterion.done or false,
            thisID=killed[Normal(name)] or killed[Normal(boss.name)] or false}
    end
    return list
end

-- Snapshot per character so "Your IDs" can list alts; entries expire at reset.
local function SaveSnapshot()
    if not A.db then return end
    local now=Now()
    local saved={}
    for _,lock in ipairs(A.RaidLockouts()) do
        saved[#saved+1]={name=lock.name,id=lock.id,killed=lock.killed,total=lock.total,maxPlayers=lock.maxPlayers,expires=now+lock.reset,extended=lock.extended}
    end
    A.db.raidLocks=saved
    A.db.raidLocksClass=select(2,UnitClass("player"))
end

local function OtherCharacters()
    local out={}
    local all=FiveeverDungeonGuideDB and FiveeverDungeonGuideDB.characters
    if not all then return out end
    local now=Now()
    for key,db in pairs(all) do
        if db~=A.db and type(db)=="table" and type(db.raidLocks)=="table" then
            local locks={}
            for _,lock in ipairs(db.raidLocks) do if (lock.expires or 0)>now then locks[#locks+1]=lock end end
            if #locks>0 then out[#out+1]={key=db.charName or key:match(":(.+)$") or key,class=db.raidLocksClass,locks=locks} end
        end
    end
    table.sort(out,function(a,b) return a.key<b.key end)
    return out
end

function A.RequestRaidLockouts()
    local now=GetTime and GetTime() or 0
    if RequestRaidInfo and now-lastRequest>10 then lastRequest=now RequestRaidInfo() end
end

function A.CurrentRaid()
    local raids=A.data.raids or {}
    for _,raid in ipairs(raids) do if raid.id==A.db.raidSelected then return raid end end
    return raids[1]
end

local function Heading(content,y,text)
    local title=A.PoolText(content,"GameFontNormal",10,y,content:GetWidth()-20,text)
    local rule=A.PoolTexture(content,"ARTWORK")
    rule:SetColorTexture(1,0.82,0.3,0.25)
    rule:SetPoint("TOPLEFT",content,"TOPLEFT",10,y-17)
    rule:SetSize(content:GetWidth()-20,1)
    return title
end

local function Paragraph(content,y,text,template)
    local line=A.PoolText(content,template or "GameFontHighlightSmall",12,y,content:GetWidth()-24,text)
    return y-math.max(14,line:GetStringHeight())-6
end

local function StatusIcon(content,x,y,texture)
    local icon=A.PoolTexture(content,"ARTWORK")
    icon:SetTexture(texture)
    icon:SetSize(14,14)
    icon:SetPoint("TOPLEFT",content,"TOPLEFT",x,y)
    return icon
end

local function RaidColor(raid)
    local color=raid.color or "d5b773"
    return tonumber(color:sub(1,2),16)/255,tonumber(color:sub(3,4),16)/255,tonumber(color:sub(5,6),16)/255
end

-- A raid as the dungeon code sees an area, so quest rows and map drawing work on it too.
local raidAreas={}
function A.RaidArea(raid)
    local area=raidAreas[raid.id]
    if not area then
        area={id="raid-"..raid.id,kind="raid",raid=raid}
        raidAreas[raid.id]=area
    end
    area.name,area.color,area.entrance=raid.name,raid.color,raid.entrance
    area.quests,area.bosses=raid.quests or {},raid.bosses or {}
    return area
end

local function RaidQuests(raid)
    local list={}
    for _,q in ipairs(raid.quests or {}) do
        if A.Eligible(q) and not q.inlineOnly then list[#list+1]=q end
    end
    for _,q in ipairs(raid.lootQuests or {}) do
        if A.Eligible(q) then list[#list+1]=q end
    end
    return list
end

local function LootQuests(raid)
    local list={}
    for _,q in ipairs(raid.lootQuests or {}) do if A.Eligible(q) then list[#list+1]=q end end
    return list
end

-- Quest items in the loot: the quest they start, so a click opens it.
local function FindQuest(raid,id)
    for _,q in ipairs(raid.lootQuests or {}) do if q.id==id then return q end end
    for _,q in ipairs(raid.quests or {}) do if q.id==id then return q end end
end
local function RaidLoot(raid,boss)
    local faction=UnitFactionGroup and UnitFactionGroup("player")
    local list={}
    for _,item in ipairs(boss.loot or {}) do
        if not (item.side and faction and item.side~=faction) then
            if item.quest and not item.startsQuest then
                local q=FindQuest(raid,item.quest)
                if q then item.startsQuest,item.questArea=q,A.RaidArea(raid) end
            end
            list[#list+1]=item
        end
    end
    return list
end
A.RaidLoot=RaidLoot

-- Side tabs, in the same places as on a dungeon page (the guide sits where Prep is).
local VIEWS={
    {key="quests",label="Quests",icon="INV_Misc_Book_09",atlas="QuestNormal",file="Interface\\GossipFrame\\AvailableQuestIcon"},
    {key="guide",label="Guide",icon="INV_Misc_Book_11",atlas="Dungeon",file="Interface\\GossipFrame\\PetitionGossipIcon"},
    {key="map",label="Map",icon="INV_Misc_Map_01",atlas="Waypoint-MapPin-Tracked",file="Interface\\Icons\\INV_Misc_Map_01"},
    {key="bosses",label="Loot",icon="INV_Box_02",piece="Tab-LootIcon"},
}

-- Side tabs of the Raid crafting card: the recipes, and a guide to how it works.
local CRAFT_VIEWS={
    {key="recipes",label="Recipes",file="Interface\\Minimap\\Tracking\\Repair"},
    {key="guide",label="Guide",icon="INV_Misc_Book_11",atlas="Dungeon",file="Interface\\GossipFrame\\PetitionGossipIcon"},
}

local function RenderQuests(page,raid)
    local content=page.content
    local area=A.RaidArea(raid)
    -- A raid whose quests are an attunement chain (Onyxia) shows it like the Tier 0.5 page.
    if raid.chain and A.RenderChain then
        local y=A.RenderChain(area,content)
        content.rowCount=0
        local extra=LootQuests(raid)
        if #extra>0 then
            y=y-10
            for _,q in ipairs(extra) do
                local row=A.QuestRow(content,y,q,area)
                y=y-row:GetHeight()-2
            end
        end
        content:SetHeight(math.max(1,-y+8))
        return
    end
    content.rowCount=0
    local y=0
    for _,q in ipairs(RaidQuests(raid)) do
        local row=A.QuestRow(content,y,q,area)
        y=y-row:GetHeight()-2
    end
    if y==0 then y=Paragraph(content,-12,L["No quests are listed for this raid yet."],"GameFontDisable") end
    content:SetHeight(math.max(1,-y+8))
end

local function RenderGuide(page,raid)
    local content=page.content
    local width=content:GetWidth()
    local lock=A.RaidLockout(raid)
    local achievement=A.RaidAchievement(raid)
    local y=-8
    if raid.intro and raid.intro~="" then y=Paragraph(content,y,A.GuideText(raid.intro),"GameFontHighlight")-4 end
    for _,line in ipairs(raid.guide or {}) do y=Paragraph(content,y,"· "..A.RichText(A.RaidArea(raid),A.GuideText(line))) end

    -- Boss cards: portrait, name and wing; a click opens the boss's loot, the tooltip has the tactics.
    local all=A.RaidEncounters(raid,lock,achievement)
    local cards={}
    for i,boss in ipairs(raid.bosses or {}) do
        if not boss.trash then cards[#cards+1]={boss=boss,index=i,encounter=all[i] or {}} end
    end
    if #cards>0 then
        Heading(content,y,L["Encounters (%d)"]:format(#cards))
        y=y-24
        local columns=width>=520 and 2 or 1
        local gap=8
        local cardWidth=math.floor((width-16-(columns-1)*gap)/columns)
        local rows=math.ceil(#cards/columns)
        for n,card in ipairs(cards) do
            local column,line=(n-1)%columns,math.floor((n-1)/columns)
            local row=A.Acquire(content,"raidGuideBoss",A.CreateJournalRow)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT",content,"TOPLEFT",8+column*(cardWidth+gap),y-line*48)
            A.LayoutJournalRow(row,cardWidth,44,30)
            local boss,encounter=card.boss,card.encounter
            local display=A.BossDisplayID and A.BossDisplayID(boss)
            local portrait=display and SetPortraitTextureFromCreatureDisplayID and pcall(SetPortraitTextureFromCreatureDisplayID,row.portrait,display)
            if not portrait and A.BossIcon and A.BossIcon(boss) then row.portrait:SetTexture(A.BossIcon(boss)) portrait=true end
            row.portrait:SetShown(portrait and true or false)
            row.portrait:SetDesaturated(encounter.thisID and true or false)
            row.number:SetText(portrait and "" or card.index)
            local name=encounter.name or boss.name
            row.label:SetText((encounter.thisID and A.C.gray or "")..n..". "..name..(encounter.thisID and "|r" or ""))
            row.sub:SetText(boss.wing and L[boss.wing] or "")
            if not row.status then
                row.status=row:CreateTexture(nil,"OVERLAY")
                row.status:SetSize(14,14)
                row.status:SetPoint("RIGHT",row,"RIGHT",-10,0)
            end
            if encounter.thisID then row.status:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_8") row.status:Show()
            elseif encounter.ever then row.status:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready") row.status:Show()
            else row.status:Hide() end
            row.right:SetText("")
            A.PaintJournalRow(row,false)
            row:SetScript("OnEnter",function(self)
                self.hover:Show()
                GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
                GameTooltip:SetText(name,RaidColor(raid))
                if boss.wing then GameTooltip:AddLine(L[boss.wing],0.85,0.78,0.65) end
                if boss.mechanic and boss.mechanic~="" then GameTooltip:AddLine(A.GuideText(boss.mechanic),1,1,1,true) end
                GameTooltip:AddLine(L["Click for loot and notes."],1,0.82,0.25)
                GameTooltip:Show()
            end)
            row:SetScript("OnLeave",function(self) self.hover:Hide() GameTooltip:Hide() end)
            row:SetScript("OnClick",function()
                A.raidView="bosses"
                A.OpenRaidBoss(raid.id,card.index)
            end)
        end
        y=y-rows*48-2
        y=Paragraph(content,y,A.C.gray..L["Skull: defeated this ID · Check: defeated before"].."|r")-4
    end

    -- How each fight works, in boss order.
    local tactics={}
    for i,boss in ipairs(raid.bosses or {}) do
        if not boss.trash and boss.mechanic and boss.mechanic~="" then tactics[#tactics+1]={boss=boss,index=i} end
    end
    if #tactics>0 then
        Heading(content,y,L["Boss tactics"])
        y=y-24
        for _,entry in ipairs(tactics) do
            local name=(all[entry.index] or {}).name or entry.boss.name
            local label=A.PoolText(content,"GameFontNormal",12,y,width-24,name)
            label:SetTextColor(RaidColor(raid))
            y=y-16
            y=Paragraph(content,y,A.GuideText(entry.boss.mechanic))-4
        end
    end

    if achievement then
        Heading(content,y,L["Legacy challenge"])
        y=y-24
        local done=0
        for _,criterion in ipairs(achievement.criteria) do if criterion.done then done=done+1 end end
        local line=achievement.name
        if #achievement.criteria>0 then line=line.." · "..done.."/"..#achievement.criteria end
        if achievement.completed then line=A.C.green..line.."|r" end
        y=Paragraph(content,y,line)-4
    end
    content:SetHeight(math.max(1,-y+8))
end

-- Loot: the journal's boss list on the left, the chosen boss's drops on the right.
-- Every boss's loot in one list (plus trash), each item marked with where it drops; a click
-- opens that boss.
local function AllRaidLoot(raid,encounters)
    local list,seen={},{}
    for i,boss in ipairs(raid.bosses or {}) do
        local name=(encounters[i] or {}).name or boss.name
        for _,item in ipairs(RaidLoot(raid,boss)) do
            local key=item.id or item.name
            if not seen[key] then
                local copy={}
                for k,v in pairs(item) do copy[k]=v end
                copy.source=name
                copy.raidBossIndex=i
                seen[key]=copy
                list[#list+1]=copy
            elseif not seen[key].source:find(name,1,true) then
                seen[key].source=seen[key].source..", "..name
            end
        end
    end
    return list
end
function A.OpenRaidBoss(raidID,index,itemKey)
    local page=A.frame and A.frame.raidsPage
    if not page then return end
    page.bossIndex=index
    A.searchItem=itemKey
    if page.lootScroll then page.lootScroll:SetVerticalScroll(0) end
    A.RefreshRaids()
end

local function RenderBosses(page,raid)
    local list,content=page.content,page.lootContent
    local encounters=A.RaidEncounters(raid,A.RaidLockout(raid),A.RaidAchievement(raid))
    local bosses=raid.bosses or {}
    -- 0 is "All encounters", above the bosses.
    page.bossIndex=math.max(0,math.min(page.bossIndex or 1,#bosses))
    local rowWidth=math.max(180,list:GetWidth()-6)
    local function Row(i,y)
        local row=A.Acquire(list,"raidBoss",A.CreateJournalRow)
        row:SetPoint("TOPLEFT",list,"TOPLEFT",2,y)
        A.LayoutJournalRow(row,rowWidth,46,40)
        if not row.allIcon then
            row.allIcon=row:CreateTexture(nil,"ARTWORK")
            row.allIcon:SetAllPoints(row.portrait)
            A.Art(row.allIcon,"Tab-LootIcon-Selected",true)
        end
        row.allIcon:Hide()
        A.PaintJournalRow(row,i==page.bossIndex)
        row:SetScript("OnClick",function()
            page.bossIndex=i
            A.searchItem=nil
            page.lootScroll:SetVerticalScroll(0)
            A.RefreshRaids()
        end)
        return row
    end
    local allLoot=AllRaidLoot(raid,encounters)
    do
        local row=Row(0,-2)
        row.portrait:Hide()
        row.allIcon:Show()
        row.number:SetText("")
        row.label:SetText(L["All encounters"])
        row.label:ClearAllPoints()
        row.label:SetPoint("TOPLEFT",row,"TOPLEFT",50,-9)
        row.label:SetPoint("RIGHT",row,"RIGHT",-40,0)
        row.sub:SetText(L["Every boss"])
        local count=#A.FilterLoot(allLoot)
        row.right:SetText(count>0 and count or "")
    end
    for i,boss in ipairs(bosses) do
        local row=Row(i,-2-i*50)
        local display=not boss.trash and A.BossDisplayID and A.BossDisplayID(boss)
        local portrait=display and SetPortraitTextureFromCreatureDisplayID and pcall(SetPortraitTextureFromCreatureDisplayID,row.portrait,display)
        row.portrait:SetShown(portrait and true or false)
        row.number:SetText((portrait or boss.trash) and "" or i)
        local encounter=encounters[i] or {}
        row.label:SetText(encounter.name or boss.name)
        row.label:ClearAllPoints()
        row.label:SetPoint("LEFT",row,"LEFT",50,0)
        row.label:SetPoint("RIGHT",row,"RIGHT",-40,0)
        row.sub:SetText("")
        local count=#A.FilterLoot(RaidLoot(raid,boss))
        row.right:SetText(count>0 and count or "")
    end
    list:SetHeight(math.max(1,4+(#bosses+1)*50))

    local index=page.bossIndex
    local boss=index>0 and bosses[index] or nil
    local width=content:GetWidth()
    local y=-8
    local all=index==0 and allLoot or (boss and RaidLoot(raid,boss)) or {}
    local filtersWidth=A.DrawLootFilters(content,all,function()
        page.lootScroll:SetVerticalScroll(0)
        A.RefreshRaids()
    end)
    local name=index==0 and L["All encounters"] or (encounters[index] or {}).name or (boss and boss.name) or ""
    local heading=A.PoolText(content,"GameFontNormal",8,y,math.max(80,width-16-filtersWidth),name)
    heading:SetTextColor(RaidColor(raid))
    heading:SetWordWrap(false)
    y=-54
    local loot=A.FilterLoot(all)
    if #loot>0 then
        y=A.LootGrid(content,4,y,width-8,loot)
    else
        y=Paragraph(content,y,A.LootFiltersActive() and L["No items match these filters."] or L["No equipment listed."],"GameFontDisable")
    end
    local hidden=#all-#loot
    if hidden>0 then
        local note=A.PoolText(content,"GameFontDisableSmall",8,y-6,width-16,L["%d more hidden by the loot filters."]:format(hidden),"CENTER")
        y=y-6-math.max(12,note:GetStringHeight())-4
    end
    content:SetHeight(math.max(1,-y+4))
end

-- Map: the client's own floor art when it has the raid, with boss pins once they are known.
local function RenderMap(page,raid)
    local map=page.map
    local area=A.RaidArea(raid)
    if map.raidID~=raid.id then map.raidID=raid.id map.floor=1 map.zoom=1 end
    local floors=A.DungeonFloors(area)
    map.floor=math.max(1,math.min(map.floor,#floors))
    local floor=floors[map.floor]
    map.empty:SetShown(not floor)
    A.UpdateFloorBar(map.floorBar,area,floors,map.floor,map.canvas.onFloor)
    local floorName=floor and floor.label and #floors>1 and (" · "..A.GuideText(floor.label)) or ""
    map.label:SetText(floor and (A.RaidName(raid)..floorName) or "")
    local zoom=map.zoom or 1
    local w,h=map:GetWidth()*zoom,map:GetHeight()*zoom
    map.canvas:SetSize(math.max(1,w),math.max(1,h))
    A.DrawDungeonFloor(map.canvas,area,floor,map.floor,{0,0,w,h},false)
    if zoom<=1 and map.view then map.view:SetHorizontalScroll(0) map.view:SetVerticalScroll(0) end
end

local function LockLine(lock,remaining)
    local line=L["%d/%d defeated · resets in %s"]:format(lock.killed or 0,lock.total or 0,ResetText(remaining))
    if lock.extended then line=line.." · "..L["Extended"] end
    return line
end

-- One line per raid: progress and reset on the right, the raid ID below the name.
local function IDRow(content,y,width,name,sub,right,onClick)
    local row=A.Acquire(content,"raidIdRow",A.CreateJournalRow)
    row:SetPoint("TOPLEFT",content,"TOPLEFT",4,y)
    A.LayoutJournalRow(row,width-8,40,170)
    row.portrait:Hide()
    row.number:SetText("")
    row.label:SetText(name)
    row.sub:SetText(sub or "")
    row.right:SetText(right or "")
    A.PaintJournalRow(row,false)
    row:SetScript("OnClick",onClick)
    return y-44
end

local function RenderIDs(page)
    local content=page.content
    local width=content:GetWidth()
    local y=-6
    local now=Now()
    local name=UnitName("player") or ""
    local _,class=UnitClass("player")
    local color=class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    Heading(content,y,color and color.colorStr and ("|c"..color.colorStr..name.."|r") or name)
    y=y-26
    local locks=A.RaidLockouts()
    local matched={}
    for _,raid in ipairs(A.data.raids or {}) do
        local lock=A.RaidLockout(raid,locks)
        local sub,right
        if lock then
            matched[lock]=true
            sub=L["Raid ID %s"]:format(tostring(lock.id))
            right=A.C.red..LockLine(lock,lock.reset).."|r"
        elseif not A.RaidUnlocked(raid) then
            right=A.C.gray..L["Unlocks %s"]:format(UnlockDate(raid)).."|r"
        else
            right=A.C.green..L["Not saved"].."|r"
        end
        y=IDRow(content,y,width,A.RaidName(raid),sub,right,function()
            A.db.raidSelected=raid.id
            A.raidMode="guide"
            A.RefreshRaids()
        end)
    end
    -- Lockouts for raids the guide does not list.
    for _,lock in ipairs(locks) do
        if not matched[lock] then y=IDRow(content,y,width,lock.name,L["Raid ID %s"]:format(tostring(lock.id)),A.C.red..LockLine(lock,lock.reset).."|r") end
    end
    for _,other in ipairs(OtherCharacters()) do
        y=y-8
        local otherName=other.key
        local otherColor=other.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[other.class]
        if otherColor and otherColor.colorStr then otherName="|c"..otherColor.colorStr..otherName.."|r" end
        Heading(content,y,otherName)
        y=y-26
        for _,lock in ipairs(other.locks) do
            y=IDRow(content,y,width,lock.name,lock.id and L["Raid ID %s"]:format(tostring(lock.id)) or nil,A.C.red..LockLine(lock,(lock.expires or now)-now).."|r")
        end
    end
    content:SetHeight(math.max(1,-y+8))
end

local function RaidStatus(raid,lockouts)
    local lock=A.RaidLockout(raid,lockouts)
    if lock then return A.C.red..lock.killed.."/"..lock.total.."|r" end
    if not A.RaidUnlocked(raid) then return A.C.gray..UnlockDate(raid).."|r" end
    return ""
end

-- Loading screens from the client's own tables (Map → LoadingScreens, build 1.60.1.70009).
local RAID_ART={ony={file=131863,aspect=4/3},hyjal={file=7963779,aspect=16/9},
    -- Raid crafting card: the Blackrock Depths screen, forge fires and anvils.
    crafting={file=131824,aspect=4/3},
    -- Legendary card: the Hyjal Summit screen (Taldramir comes from Nordrassil).
    legendary={file=7963779,aspect=16/9}}

local function MakeCard(parent,raid)
    local card=CreateFrame("Button",nil,parent)
    card:SetSize(A.CARD_WIDTH,A.CARD_HEIGHT)
    card.art=card:CreateTexture(nil,"BACKGROUND")
    card.art:SetPoint("TOPLEFT",card,"TOPLEFT",3,-3)
    card.art:SetPoint("BOTTOMRIGHT",card,"BOTTOMRIGHT",-3,3)
    local art=RAID_ART[raid.id] or A.DEFAULT_ART
    A.CropArt(card.art,art.file,art.aspect,A.CARD_WIDTH-6,A.CARD_HEIGHT-6,0.45)
    A.ButtonArt(card,"DungeonButton-Up","DungeonButton-Down","DungeonButton-Highlight")
    card.label=card:CreateFontString(nil,"OVERLAY",A.FontObject("QuestTitleFontBlackShadow","GameFontNormalLarge"))
    card.label:SetPoint("TOP",card,"TOP",0,-12)
    card.label:SetWidth(150)
    card.info=card:CreateFontString(nil,"OVERLAY","GameFontNormal")
    card.info:SetPoint("BOTTOMLEFT",card,"BOTTOMLEFT",8,10)
    card.status=card:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    card.status:SetPoint("BOTTOMRIGHT",card,"BOTTOMRIGHT",-8,11)
    card:SetScript("OnClick",function()
        if A.frame.section~="raids" then A.frame:ShowSection("raids") end
        A.db.raidSelected=raid.id
        A.raidMode="guide"
        A.frame.raidsPage.detailOpen=true
        A.RefreshRaids()
    end)
    card:SetScript("OnEnter",function(self)
        GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
        GameTooltip:SetText(A.RaidName(raid))
        GameTooltip:AddLine(A.GuideText(raid.zone),1,1,1,true)
        GameTooltip:Show()
    end)
    card:SetScript("OnLeave",function() GameTooltip:Hide() end)
    card.raid=raid
    return card
end

-- The "Raid crafting" card after the raids: recipes that need Malleable Essence of Nature.
local function MakeCraftingCard(parent)
    local card=MakeCard(parent,{id="crafting",name="",zone=""})
    card.crafting=true
    card.raid=nil
    card:SetScript("OnClick",function()
        if A.frame.section~="raids" then A.frame:ShowSection("raids") end
        A.raidMode="crafting"
        A.frame.raidsPage.detailOpen=true
        A.RefreshRaids()
    end)
    card:SetScript("OnEnter",function(self)
        GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
        GameTooltip:SetText(L["Raid crafting"])
        GameTooltip:AddLine(L["Recipes that need Malleable Essence of Nature, the item each makes and its materials."],1,1,1,true)
        GameTooltip:Show()
    end)
    return card
end

-- The "Legendary" card after Raid crafting: what is known about Taldramir.
local function MakeLegendaryCard(parent)
    local card=MakeCard(parent,{id="legendary",name="",zone=""})
    card.raid=nil
    card.label:SetTextColor(1,0.5,0)
    card:SetScript("OnClick",function()
        if A.frame.section~="raids" then A.frame:ShowSection("raids") end
        A.raidMode="legendary"
        A.frame.raidsPage.detailOpen=true
        A.RefreshRaids()
    end)
    card:SetScript("OnEnter",function(self)
        GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
        GameTooltip:SetText(L["Legendary"],1,0.5,0)
        GameTooltip:AddLine(L["Everything known about Taldramir, the Whispering Wood, Forever's first legendary."],1,1,1,true)
        GameTooltip:Show()
    end)
    return card
end

-- Raid card for the search results on the home page.
function A.RaidCard(parent,raid)
    parent.raidCards=parent.raidCards or {}
    local card=parent.raidCards[raid.id] or MakeCard(parent,raid)
    parent.raidCards[raid.id]=card
    card.label:SetText(A.RaidName(raid))
    card.info:SetText(L["%d players"]:format(raid.size))
    card.status:SetText(RaidStatus(raid,A.RaidLockouts()))
    return card
end

function A.RaidShowHome()
    local page=A.frame and A.frame.raidsPage
    if not page then return end
    page.detailOpen=false
    A.RefreshRaids()
end

-- Entrance buttons right of the zone line: one per way in (the Barrow Deeps has three).
local function EntranceLabel(raid,entrance)
    local place
    local area
    if entrance[4] then for _,a in ipairs(A.data.areas or {}) do if a.id==entrance[4] then area=a break end end end
    if area then place=A.AreaName(area)
    elseif C_Map and C_Map.GetMapInfo then
        local ok,info=pcall(C_Map.GetMapInfo,entrance[1])
        place=ok and info and info.name or nil
    end
    local label=L["%s entrance"]:format(A.RaidName(raid))
    return place and place~="" and (label.." · "..place) or label,place
end
PaintEntrances=function(page,raid)
    page.entranceButtons=page.entranceButtons or {}
    local list=raid and (raid.entrances or (raid.entrance and {raid.entrance})) or {}
    for i,entrance in ipairs(list) do
        local button=page.entranceButtons[i]
        if not button then
            button=A.MapButton(page.header,22)
            button:SetScript("OnClick",function(self) if self.position then A.ShowMap(self.position,self.label) end end)
            button:SetScript("OnEnter",function(self) A.Tip(self,self.place or self.label,self.place and self.label or nil) end)
            button:SetScript("OnLeave",A.HideTip)
            page.entranceButtons[i]=button
        end
        button.position={entrance[1],entrance[2],entrance[3]}
        button.label,button.place=EntranceLabel(raid,entrance)
        button:ClearAllPoints()
        if i==1 then button:SetPoint("LEFT",page.zone,"RIGHT",6,0)
        else button:SetPoint("LEFT",page.entranceButtons[i-1],"RIGHT",3,0) end
        button:Show()
    end
    for i=#list+1,#page.entranceButtons do page.entranceButtons[i]:Hide() end
end

local function PaintHeader(page,raid,lockouts,crafting,legendary)
    local header=page.header
    local art=raid and RAID_ART[raid.id] or crafting and RAID_ART.crafting or legendary and RAID_ART.legendary or A.DEFAULT_ART
    A.CropArt(header.art,art.file,art.aspect,math.max(300,header:GetWidth()),66,0.42)
    header.art:SetAlpha(0.75)
    if legendary then
        page.title:SetText(L["Legendary"])
        page.title:SetTextColor(1,0.5,0)
        page.zone:SetText(A.LegendaryName and A.LegendaryName() or "")
        page.badges:SetText(L["Healer staff · questline in the Spring 2027 update"])
        page.status:SetText("")
        PaintEntrances(page,nil)
        return
    end
    if crafting then
        page.title:SetText(L["Raid crafting"])
        page.title:SetTextColor(1,0.82,0)
        page.zone:SetText(L["Hyjal Summit · Barrow Deeps"])
        page.badges:SetText(L["%d recipes"]:format(A.RaidCraftCount and A.RaidCraftCount() or 0))
        page.status:SetText("")
        PaintEntrances(page,nil)
        return
    end
    if not raid then
        page.title:SetText(L["Your raid IDs"])
        page.title:SetTextColor(1,0.82,0)
        page.zone:SetText("")
        page.badges:SetText("")
        page.status:SetText("")
        PaintEntrances(page,nil)
        return
    end
    page.title:SetText(A.RaidName(raid))
    page.title:SetTextColor(RaidColor(raid))
    page.zone:SetText(A.GuideText(raid.zone))
    PaintEntrances(page,raid)
    page.badges:SetText(L["%d players"]:format(raid.size))
    local lock=A.RaidLockout(raid,lockouts)
    if lock then page.status:SetText(A.C.red..LockLine(lock,lock.reset).."|r")
    elseif not A.RaidUnlocked(raid) then page.status:SetText(A.C.gray..L["Unlocks %s"]:format(UnlockDate(raid)).."|r")
    else page.status:SetText("") end
end

-- Lays the panes out for the open view: one wide pane, the loot split, or the map.
local function ApplyViewLayout(page,view)
    local detail=page.detail
    local top=-77
    page.scroll:ClearAllPoints()
    page.lootPane:SetShown(view=="bosses")
    page.map:SetShown(view=="map")
    page.scroll:SetShown(view~="map")
    if view=="bosses" then
        page.scroll:SetPoint("TOPLEFT",detail,"TOPLEFT",8,top)
        page.scroll:SetPoint("BOTTOMLEFT",detail,"BOTTOMLEFT",8,6)
        -- Its scroll bar sits in the gap before the loot.
        page.scroll:SetWidth(258)
        page.content:SetWidth(252)
    else
        page.scroll:SetPoint("TOPLEFT",detail,"TOPLEFT",8,top)
        page.scroll:SetPoint("BOTTOMRIGHT",detail,"BOTTOMRIGHT",-26,6)
        page.content:SetWidth(math.max(300,page.scroll:GetWidth()-4))
    end
    page.lootContent:SetWidth(math.max(200,page.lootScroll:GetWidth()-4))
end

function A.RefreshRaids()
    local f=A.frame
    local page=f and f.raidsPage
    if not page or not page:IsShown() then return end
    local raids=A.data.raids or {}
    local current=A.CurrentRaid()
    local lockouts=A.RaidLockouts()
    local ids=A.raidMode=="ids"
    local crafting=A.raidMode=="crafting"
    local legendary=A.raidMode=="legendary"
    page.home:SetShown(not page.detailOpen)
    page.detail:SetShown(page.detailOpen==true)
    local holder=page.listChild
    if not holder.rows or #holder.rows~=#raids then
        for _,old in ipairs(holder.rows or {}) do old:Hide() end
        holder.rows={}
        for i,raid in ipairs(raids) do holder.rows[i]=MakeCard(holder,raid) end
        holder.craftCard=holder.craftCard or MakeCraftingCard(holder)
        holder.legendaryCard=holder.legendaryCard or MakeLegendaryCard(holder)
    end
    local width=math.max(A.CARD_WIDTH,page.listScroll:GetWidth())
    local columns=math.max(1,math.floor((width+A.CARD_GAP)/(A.CARD_WIDTH+A.CARD_GAP)))
    local left=math.floor((width-(columns*A.CARD_WIDTH+(columns-1)*A.CARD_GAP))/2)
    for i,card in ipairs(holder.rows) do
        local raid=card.raid
        local column,line=(i-1)%columns,math.floor((i-1)/columns)
        card:ClearAllPoints()
        card:SetPoint("TOPLEFT",holder,"TOPLEFT",left+column*(A.CARD_WIDTH+A.CARD_GAP),-4-line*(A.CARD_HEIGHT+A.CARD_GAP))
        card.label:SetText(A.RaidName(raid))
        card.info:SetText(L["%d players"]:format(raid.size))
        card.status:SetText(RaidStatus(raid,lockouts))
    end
    do
        local card,i=holder.craftCard,#raids+1
        local column,line=(i-1)%columns,math.floor((i-1)/columns)
        card:ClearAllPoints()
        card:SetPoint("TOPLEFT",holder,"TOPLEFT",left+column*(A.CARD_WIDTH+A.CARD_GAP),-4-line*(A.CARD_HEIGHT+A.CARD_GAP))
        card.label:SetText(L["Raid crafting"])
        card.info:SetText(L["%d recipes"]:format(A.RaidCraftCount and A.RaidCraftCount() or 0))
        card.status:SetText("")
    end
    do
        local card,i=holder.legendaryCard,#raids+2
        local column,line=(i-1)%columns,math.floor((i-1)/columns)
        card:ClearAllPoints()
        card:SetPoint("TOPLEFT",holder,"TOPLEFT",left+column*(A.CARD_WIDTH+A.CARD_GAP),-4-line*(A.CARD_HEIGHT+A.CARD_GAP))
        card.label:SetText(L["Legendary"])
        card.info:SetText("Taldramir")
        card.status:SetText(A.C.gray..L["Spring 2027"].."|r")
    end
    holder:SetHeight(math.max(1,8+math.ceil((#raids+2)/columns)*(A.CARD_HEIGHT+A.CARD_GAP)))
    page.listScroll:UpdateScrollChildRect()
    page.idsButton:SetText(#lockouts>0 and (L["Your IDs"].." ("..#lockouts..")") or L["Your IDs"])
    if page.detailOpen then
        local raid=not ids and not crafting and not legendary and current or nil
        -- A raid opens on its quests once it has any, otherwise on the guide.
        if raid and page.viewRaid~=raid.id then
            page.viewRaid=raid.id
            page.bossIndex=1
            A.raidView=#RaidQuests(raid)>0 and "quests" or "guide"
        end
        local view=ids and "ids" or crafting and "crafting" or legendary and "legendary" or A.raidView or "guide"
        for key,tab in pairs(page.tabs) do
            tab:SetShown(raid~=nil)
            tab:SetSelected(key==view)
        end
        local craftView=A.raidCraftView or "recipes"
        for key,tab in pairs(page.craftTabs) do
            tab:SetShown(crafting)
            tab:SetSelected(key==craftView)
        end
        ApplyViewLayout(page,view)
        A.WipeChildren(page.content)
        A.WipeChildren(page.lootContent)
        local key=(raid and raid.id or crafting and "crafting" or legendary and "legendary" or "ids")..":"..(crafting and craftView or view)
        if page.contentKey~=key then page.scroll:SetVerticalScroll(0) page.contentKey=key end
        PaintHeader(page,raid,lockouts,crafting,legendary)
        if legendary then
            page.crumb=L["Legendary"]
            A.RenderRaidLegendary(page)
        elseif crafting then
            page.crumb=L["Raid crafting"]
            A.RenderRaidCrafting(page,craftView)
        elseif not raid then
            page.crumb=L["Your raid IDs"]
            RenderIDs(page)
        else
            page.crumb=A.RaidName(raid)
            if view=="quests" then RenderQuests(page,raid)
            elseif view=="map" then RenderMap(page,raid)
            elseif view=="bosses" then RenderBosses(page,raid)
            else RenderGuide(page,raid) end
        end
        for _,scroll in ipairs({page.scroll,page.lootScroll}) do
            scroll:UpdateScrollChildRect()
            if scroll.SyncScrollBar then scroll:SyncScrollBar() end
        end
    end
    if A.UpdateCrumbs then A.UpdateCrumbs() end
end

function A.RaidToggleIDs()
    local page=A.frame.raidsPage
    A.raidMode=(page.detailOpen and A.raidMode=="ids") and "guide" or "ids"
    page.detailOpen=true
    A.RequestRaidLockouts()
    A.RefreshRaids()
end

function A.RaidStep(delta)
    local raids=A.data.raids or {}
    if #raids==0 then return end
    local index=1
    local current=A.CurrentRaid()
    for i,raid in ipairs(raids) do if raid==current then index=i end end
    A.db.raidSelected=raids[math.max(1,math.min(#raids,index+delta))].id
    A.raidMode="guide"
    A.frame.raidsPage.detailOpen=true
    A.RefreshRaids()
end

local function ScrollPane(parent)
    local scroll=A.CreateScrollFrame(parent)
    local content=CreateFrame("Frame",nil,scroll)
    content:SetSize(560,1)
    scroll:SetScrollChild(content)
    return scroll,content
end

function A.CreateRaidPage(f)
    local page=CreateFrame("Frame",nil,f.Inset)
    page:SetAllPoints(f.Inset)
    page:Hide()
    f.raidsPage=page

    local home=CreateFrame("Frame",nil,page)
    home:SetAllPoints(page)
    page.home=home
    page.heading=home:CreateFontString(nil,"OVERLAY",A.FontObject("GameFontNormalLarge2","GameFontNormalLarge"))
    page.heading:SetPoint("TOPLEFT",home,"TOPLEFT",22,-16)
    page.heading:SetText(L["Raids"])
    page.idsButton=A.Button(home,L["Your IDs"],110,22)
    page.idsButton:SetPoint("TOPRIGHT",home,"TOPRIGHT",-22,-18)
    page.idsButton:SetScript("OnClick",function() A.raidMode="ids" page.detailOpen=true A.RequestRaidLockouts() A.RefreshRaids() end)
    page.idsButton:SetScript("OnEnter",function(self) A.Tip(self,L["Your raid IDs"],L["Lockouts for this character and your other characters."]) end)
    page.idsButton:SetScript("OnLeave",A.HideTip)
    local list=A.CreateScrollFrame(home)
    list:SetPoint("TOPLEFT",home,"TOPLEFT",8,-52)
    list:SetPoint("BOTTOMRIGHT",home,"BOTTOMRIGHT",-26,6)
    local holder=CreateFrame("Frame",nil,list)
    holder:SetSize(760,1)
    list:SetScrollChild(holder)
    page.listChild=holder
    page.listScroll=list

    local detail=CreateFrame("Frame",nil,page)
    detail:SetAllPoints(page)
    detail:Hide()
    page.detail=detail
    -- Header like a dungeon's: loading screen, name and zone on the left, size and lockout right.
    local header=CreateFrame("Frame",nil,detail)
    header:SetPoint("TOPLEFT",detail,"TOPLEFT",3,-3)
    header:SetPoint("TOPRIGHT",detail,"TOPRIGHT",-3,-3)
    header:SetHeight(66)
    page.header=header
    header.art=header:CreateTexture(nil,"BACKGROUND",nil,1)
    header.art:SetAllPoints(header)
    header.shade=header:CreateTexture(nil,"BACKGROUND",nil,2)
    header.shade:SetAllPoints(header)
    A.ShadeLeft(header.shade,0.92,0.45)
    local rule=A.GoldRule(detail)
    rule:SetPoint("TOPLEFT",header,"BOTTOMLEFT",0,1)
    rule:SetPoint("TOPRIGHT",header,"BOTTOMRIGHT",0,1)
    page.title=header:CreateFontString(nil,"OVERLAY",A.FontObject("GameFontNormalHuge","GameFontNormalLarge"))
    page.title:SetPoint("TOPLEFT",header,"TOPLEFT",16,-9)
    page.title:SetWidth(380)
    page.title:SetJustifyH("LEFT")
    page.title:SetWordWrap(false)
    page.zone=header:CreateFontString(nil,"OVERLAY","GameFontHighlight")
    page.zone:SetPoint("BOTTOMLEFT",header,"BOTTOMLEFT",17,11)
    page.zone:SetJustifyH("LEFT")
    page.zone:SetWordWrap(false)
    page.zone:SetTextColor(0.85,0.8,0.7)
    page.badges=header:CreateFontString(nil,"OVERLAY","GameFontNormalLarge")
    page.badges:SetPoint("TOPRIGHT",header,"TOPRIGHT",-14,-13)
    page.badges:SetJustifyH("RIGHT")
    page.status=header:CreateFontString(nil,"OVERLAY","GameFontHighlight")
    page.status:SetPoint("TOPRIGHT",page.badges,"BOTTOMRIGHT",0,-6)
    page.status:SetJustifyH("RIGHT")

    page.scroll,page.content=ScrollPane(detail)
    -- Loot of the chosen boss, right of the boss list.
    local lootPane=CreateFrame("Frame",nil,detail)
    lootPane:SetPoint("TOPLEFT",detail,"TOPLEFT",8+272+12,-77)
    lootPane:SetPoint("BOTTOMRIGHT",detail,"BOTTOMRIGHT",-26,6)
    lootPane:Hide()
    page.lootPane=lootPane
    page.lootScroll,page.lootContent=ScrollPane(lootPane)
    page.lootScroll:SetPoint("TOPLEFT",lootPane,"TOPLEFT",0,0)
    page.lootScroll:SetPoint("BOTTOMRIGHT",lootPane,"BOTTOMRIGHT",0,0)

    local map=CreateFrame("Frame",nil,detail)
    map:SetPoint("TOPLEFT",detail,"TOPLEFT",8,-77)
    map:SetPoint("BOTTOMRIGHT",detail,"BOTTOMRIGHT",-8,6)
    map:Hide()
    map.floor=1
    map.zoom=1
    -- Like the dungeon map: the wheel zooms around the cursor, dragging moves the map,
    -- right-click shows the whole map again.
    local view=CreateFrame("ScrollFrame",nil,map)
    view:SetAllPoints(map)
    map.view=view
    map.canvas=CreateFrame("Frame",nil,view)
    map.canvas:SetSize(1,1)
    view:SetScrollChild(map.canvas)
    local function Clamp(value,range) return math.max(0,math.min(range or 0,value)) end
    local function CursorInView()
        local x,y=GetCursorPosition()
        local scale=view:GetEffectiveScale()
        return x/scale-(view:GetLeft() or 0),(view:GetTop() or 0)-y/scale
    end
    function map:SetZoom(zoom,cx,cy)
        local old=self.zoom
        zoom=math.max(1,math.min(6,zoom))
        if math.abs(zoom-old)<0.01 then return end
        cx=cx or view:GetWidth()/2
        cy=cy or view:GetHeight()/2
        local px,py=(view:GetHorizontalScroll()+cx)/old,(view:GetVerticalScroll()+cy)/old
        self.zoom=zoom
        A.RefreshRaids()
        view:UpdateScrollChildRect()
        view:SetHorizontalScroll(Clamp(px*zoom-cx,view:GetHorizontalScrollRange()))
        view:SetVerticalScroll(Clamp(py*zoom-cy,view:GetVerticalScrollRange()))
    end
    view:EnableMouse(true)
    view:EnableMouseWheel(true)
    view:SetScript("OnMouseWheel",function(_,delta)
        local cx,cy=CursorInView()
        map:SetZoom(map.zoom*(delta>0 and 1.25 or 0.8),cx,cy)
    end)
    view:SetScript("OnMouseDown",function(self,button)
        if button=="RightButton" then map:SetZoom(1) return end
        if button~="LeftButton" or map.zoom<=1 then return end
        local x,y=GetCursorPosition()
        self.dragX,self.dragY=x,y
        self.startH,self.startV=self:GetHorizontalScroll(),self:GetVerticalScroll()
        self:SetScript("OnUpdate",function(v)
            if not IsMouseButtonDown("LeftButton") then v:SetScript("OnUpdate",nil) return end
            local nx,ny=GetCursorPosition()
            local scale=v:GetEffectiveScale()
            v:SetHorizontalScroll(Clamp(v.startH-(nx-v.dragX)/scale,v:GetHorizontalScrollRange()))
            v:SetVerticalScroll(Clamp(v.startV+(ny-v.dragY)/scale,v:GetVerticalScrollRange()))
        end)
    end)
    view:SetScript("OnMouseUp",function(self) self:SetScript("OnUpdate",nil) end)
    view:SetScript("OnEnter",function(self) A.Tip(self,L["Map"],L["Mouse wheel zooms, drag to move, right-click shows the whole floor."]) end)
    view:SetScript("OnLeave",A.HideTip)
    local top=CreateFrame("Frame",nil,map)
    top:SetAllPoints(map)
    top:SetFrameLevel(map.canvas:GetFrameLevel()+10)
    map.label=top:CreateFontString(nil,"OVERLAY","GameFontNormalLarge")
    map.label:SetPoint("TOP",map,"TOP",0,-8)
    map.label:SetShadowColor(0,0,0,1)
    map.label:SetShadowOffset(1,-1)
    map.floorBar=CreateFrame("Frame",nil,top)
    map.floorBar:SetPoint("TOPLEFT",map,"TOPLEFT",8,-6)
    map.floorBar:SetSize(1,22)
    map.canvas.onFloor=function(floor) map.floor=floor map.zoom=1 A.RefreshRaids() end
    map.empty=A.Text(top,"GameFontDisable",12,-14,500,L["No map is available for this raid yet."])
    map:SetScript("OnSizeChanged",function() if map:IsShown() then A.RefreshRaids() end end)
    page.map=map

    page.tabs={}
    for i,info in ipairs(VIEWS) do
        local tab=A.CreateSideTab(f,detail,info,i)
        tab:SetScript("OnClick",function()
            A.raidView=info.key
            A.RefreshRaids()
        end)
        page.tabs[info.key]=tab
    end
    page.craftTabs={}
    for i,info in ipairs(CRAFT_VIEWS) do
        local tab=A.CreateSideTab(f,detail,info,i)
        tab:SetScript("OnClick",function()
            A.raidCraftView=info.key
            A.RefreshRaids()
        end)
        tab:Hide()
        page.craftTabs[info.key]=tab
    end

    page.ApplyLayout=function()
        for _,scroll in ipairs({page.listScroll,page.scroll,page.lootScroll}) do
            scroll:UpdateScrollChildRect()
            scroll:SetVerticalScroll(math.min(scroll:GetVerticalScroll(),math.max(0,scroll:GetVerticalScrollRange())))
        end
        if page:IsShown() and page.detailOpen then A.RefreshRaids() end
    end

    -- Achievement progress only matters while the page is open, and is redrawn at most once
    -- a second (criteria updates come in bursts).
    local LIVE={"ACHIEVEMENT_EARNED","CRITERIA_UPDATE"}
    page:SetScript("OnShow",function()
        for _,event in ipairs(LIVE) do pcall(page.RegisterEvent,page,event) end
        A.RequestRaidLockouts()
        A.RefreshRaids()
    end)
    page:SetScript("OnHide",function()
        for _,event in ipairs(LIVE) do pcall(page.UnregisterEvent,page,event) end
    end)
    for _,event in ipairs({"UPDATE_INSTANCE_INFO","BOSS_KILL","ENCOUNTER_END","PLAYER_ENTERING_WORLD"}) do
        pcall(page.RegisterEvent,page,event)
    end
    local queued=false
    page:SetScript("OnEvent",function(_,event)
        if event=="UPDATE_INSTANCE_INFO" then
            SaveSnapshot()
            A.RefreshRaids()
        elseif event=="BOSS_KILL" or event=="ENCOUNTER_END" or event=="PLAYER_ENTERING_WORLD" then
            A.RequestRaidLockouts()
        elseif page:IsShown() and not queued then
            if C_Timer and C_Timer.After then
                queued=true
                C_Timer.After(1,function() queued=false A.RefreshRaids() end)
            else
                A.RefreshRaids()
            end
        end
    end)
    return page
end
