local _, A = ...
local L = A.L

-- Real loot reminder: a small Real icon in the middle of the screen shortly after you kill a
-- boss in a dungeon or raid, so you don't walk past the corpse. It goes away when you get a
-- Real or after a few seconds.
--
-- Which bosses drop a Real is fixed per dungeon (REAL_BOSSES below: Blizzard's list for the
-- level 55+ dungeons, plus Sunken Temple, Blackmaw Hold and Shaper's Terrace from recorded runs).
-- Only those bosses are announced; in any other dungeon there is no reminder at all. A boss
-- already looted for its Real today is skipped (Reals drop once a day per boss), and so is a
-- boss you already killed today. In raids (no list yet) the addon still learns: a boss after
-- whose kill you received a Real counts, one looted twice without a Real is no longer announced,
-- and only bosses of level 55 and up are announced.

local DELAY=2        -- seconds after the kill before the icon shows: loot quickly and it never does
local SHOW=10        -- seconds it stays when you don't loot
local WATCH=120      -- seconds after a kill in which a Real still counts for that boss
local MIN_LEVEL=55   -- Reals only drop from bosses of this level and up

local frame,pending,watch

local function Enabled() return A.db and A.db.realReminder~=false end
local function Now() return GetServerTime and GetServerTime() or time() end

local function Store()
    A.db.realBosses=A.db.realBosses or {}
    A.db.realToday=A.db.realToday or {}
    local key=A.charKey or "?"
    A.db.realToday[key]=A.db.realToday[key] or {}
    return A.db.realBosses,A.db.realToday[key]
end

local function ResetAt()
    local left=GetQuestResetTime and GetQuestResetTime()
    if type(left)=="number" and left>0 then return Now()+left end
    return Now()+86400
end

local function Build()
    if frame then return frame end
    frame=CreateFrame("Frame",nil,UIParent)
    frame:SetSize(46,46)
    frame:SetPoint("CENTER",UIParent,"CENTER",0,260)
    frame:SetFrameStrata("HIGH")
    frame:EnableMouse(false)
    frame:Hide()
    frame.icon=frame:CreateTexture(nil,"ARTWORK")
    frame.icon:SetAllPoints(frame)
    frame.icon:SetTexture(A.REAL_ICON or 133799)
    frame.icon:SetTexCoord(0.07,0.93,0.07,0.93)
    frame.glow=frame:CreateTexture(nil,"OVERLAY")
    frame.glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
    frame.glow:SetBlendMode("ADD")
    frame.glow:SetVertexColor(1,0.82,0.3,0.9)
    frame.glow:SetPoint("CENTER",frame,"CENTER",0,0)
    frame.glow:SetSize(84,84)
    -- "Real" across the lower part of the coin, outlined so it reads on any picture.
    frame.text=frame:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
    local face,size=frame.text:GetFont()
    frame.text:SetFont(face,(size or 10)+1,"OUTLINE")
    frame.text:SetPoint("BOTTOM",frame,"BOTTOM",0,3)
    frame.text:SetText(L["Real"])
    -- A soft pulse on the glow.
    local pulse=frame.glow:CreateAnimationGroup()
    pulse:SetLooping("BOUNCE")
    local fade=pulse:CreateAnimation("Alpha")
    fade:SetFromAlpha(1)
    fade:SetToAlpha(0.35)
    fade:SetDuration(0.6)
    frame.pulse=pulse
    frame:SetScript("OnUpdate",function(self,elapsed)
        if not self.counting then return end
        self.left=(self.left or 0)-elapsed
        if self.left<=0 then A.HideRealReminder() end
    end)
    return frame
end

function A.ShowRealReminder()
    local f=Build()
    f.left=SHOW
    f.counting=true
    f:SetAlpha(0)
    f:Show()
    if UIFrameFadeIn then UIFrameFadeIn(f,0.25,0,1) else f:SetAlpha(1) end
    if f.pulse then f.pulse:Play() end
end

function A.HideRealReminder()
    if not frame or not frame:IsShown() or not frame.counting then return end
    frame.counting=false
    if frame.pulse then frame.pulse:Stop() end
    if UIFrameFadeOut and C_Timer and C_Timer.After then
        UIFrameFadeOut(frame,0.3,frame:GetAlpha(),0)
        C_Timer.After(0.35,function() if not frame.counting then frame:Hide() end end)
    else
        frame:Hide()
    end
end

local function Reals() return A.RealsInBags and A.RealsInBags() or nil end

local function Readable(v) if v==nil or (issecretvalue and issecretvalue(v)) then return nil end return v end

-- Boss level for the kill. Boss frames are read during the fight (they are often gone by the
-- time the kill event arrives); without them, the last enemy you targeted, which is almost
-- always the boss itself. -1 is a skull level.
local bossLevel,targetLevel
local function LevelOf(unit)
    if not UnitExists or not UnitExists(unit) then return nil end
    if UnitIsPlayer and UnitIsPlayer(unit) then return nil end
    if UnitIsFriend and UnitIsFriend("player",unit) then return nil end
    local level=Readable(UnitLevel(unit))
    if type(level)~="number" or level==0 then return nil end
    return level<0 and 63 or level
end
local function NoteBossUnits()
    for i=1,5 do
        local level=LevelOf("boss"..i)
        if level then bossLevel=math.max(bossLevel or 0,level) end
    end
end
local function NoteTarget()
    local level=LevelOf("target")
    if level then targetLevel=level end
end

-- The highest boss level this dungeon can have, from the group finder data.
local function DungeonMaxLevel()
    if not (GetInstanceInfo and A.data and A.data.areas and A.browserDungeons) then return nil end
    local instanceID=Readable(select(8,GetInstanceInfo()))
    if not instanceID then return nil end
    for _,area in ipairs(A.data.areas) do
        if area.instanceMapId==instanceID then
            local top
            for _,record in ipairs(A.browserDungeons[area.id] or {}) do
                if record.max then top=math.max(top or 0,record.max) end
            end
            return top
        end
    end
    return nil
end

-- Could this boss drop a Real at all?
local function HighEnough()
    local top=DungeonMaxLevel()
    if top and top<MIN_LEVEL then return false end -- the whole dungeon is too low
    NoteBossUnits()
    NoteTarget()
    local level=bossLevel or targetLevel
    if level then return level>=MIN_LEVEL end
    return true
end

-- Bosses that never drop a Real: Quartermaster Zigris and the summoned Lord Valthalak and Lord Hel'nurath
-- (9 looted Valthalak kills without one). In raids, any boss the guide marks as summoned is
-- skipped as well, and so are rares.
local NO_REAL={[9736]=true,[16042]=true,[14506]=true}
-- Reals per boss, once a day. Source: method.gg's per-boss list (Nov 2026), which matches your
-- recorded runs: the last bosses give more (King Gordok, Wyrmthalak and Drakkisath 3, the
-- Emperor and Baron Rivendare 2). Sunken Temple pairs (Morphaz & Hazzas, Jammal'an & Ogom,
-- Dreamscythe & Weaver) give one per pair. Not confirmed yet, so left out: the Seven (BRD),
-- the DM North guards, Balnazzar (in, as the runs need him), Hearthsinger Forresten and
-- Crimson Hammersmith (out).
local REAL_BOSSES={
    brd={[9056]=1,[9016]=1,[9017]=1,[9537]=1,[9502]=1,[9033]=1,[8983]=1,[9156]=1,[9938]=1,[9019]=2},
    lbrs={[9196]=1,[9236]=1,[9237]=1,[10596]=1,[10584]=1,[10268]=1,[10220]=1,[9568]=3},
    ubrs={[9816]=1,[10429]=1,[10430]=1,[10363]=3},
    dm={[14327]=1,[13280]=1,[11490]=1,[11492]=1,[11501]=3,[11489]=1,[11487]=1,[11488]=1,[11496]=1,[11486]=1,[14354]=1},
    scholo={[10433]=1,[10432]=1,[11261]=1,[10505]=1,[10901]=1,[10504]=1,[10507]=1,[10502]=1,[10506]=1,[1853]=1,[10503]=1,[11622]=1,[10508]=1},
    strat={[11058]=1,[10516]=1,[11143]=1,[10808]=1,[11032]=1,[10997]=1,[10811]=1,[10813]=1,[10435]=1,[10437]=1,[10438]=1,[10436]=1,[10439]=1,[10440]=2},
    st={[8580]=1,[8443]=1,[5710]=1,[5721]=1,[5719]=1,[5709]=1},
    ["new-7"]={[247195]=1,[247206]=1,[247209]=1,[247198]=1,[247207]=1,[247231]=1,[247234]=1},
    -- Cinder, Bolt, Snowtalon and Vitrix (the console raptors) give Reals since the 15 Dec 2026 hotfix.
    ["new-8"]={[253201]=1,[261811]=1,[261813]=1,[261812]=1,[261809]=1,[262127]=1,[261974]=1,[262081]=1,[262297]=1,[272561]=1},
}
-- Lower and Upper Blackrock Spire are one instance: either list counts there.
local SPIRE={}
for id,n in pairs(REAL_BOSSES.lbrs) do SPIRE[id]=n end
for id,n in pairs(REAL_BOSSES.ubrs) do SPIRE[id]=n end
REAL_BOSSES.lbrs,REAL_BOSSES.ubrs=SPIRE,SPIRE
-- Encounter ID -> boss NPC for those dungeons, so the boss is known on the very first kill and
-- on clients in other languages (encounter names are localized; the guide's names are English).
local ENCOUNTER_NPC={[227]=9018,[228]=9025,[229]=9319,[230]=9031,[231]=9024,[232]=9017,[233]=9041,[234]=9056,[235]=9016,[236]=9033,[237]=8983,[238]=9537,[239]=9502,[241]=9499,[242]=9156,[243]=169243,[244]=9938,[267]=9196,[268]=9236,[269]=9237,[270]=10596,[271]=10584,[272]=9736,[273]=10268,[274]=10220,[275]=9568,[343]=11490,[344]=13280,[345]=14327,[346]=11492,[347]=11488,[348]=11487,[349]=11496,[350]=11489,[361]=11486,[362]=14326,[364]=14321,[365]=14323,[366]=14325,[368]=11501,[472]=10516,[473]=10558,[474]=10808,[475]=10997,[476]=11032,[477]=10811,[478]=10813,[479]=10436,[480]=10437,[481]=10438,[482]=10435,[483]=10439,[484]=10440,[2790]=9019,[2791]=161495,[2793]=14506,[2794]=11467,[2796]=11120,[2797]=11058,[2799]=10393,[2800]=10809,[2801]=1853,[2802]=11261,[2803]=10505,[2804]=10503,[2805]=10506,[2806]=10502,[2807]=10504,[2808]=10901,[2809]=10433,[2810]=10508,[2811]=11622,[2812]=10507,[2813]=10432,[3055]=16118,[3062]=9816,[3063]=10429,[3068]=10430,[3069]=10363,[3070]=16042,[3315]=247195,[3316]=247206,[3322]=247198,[3323]=247207,[3327]=247209,[3334]=247234,[3336]=247231,[3498]=253201,[3499]=261811,[3500]=261812,[3501]=261813,[3502]=261809,[3503]=261974,[3505]=262081,[3507]=262127,[3582]=8580,[3583]=8443,[3584]=5709,[3586]=5719,[3587]=5720,[3588]=5721,[3589]=5710,[3597]=262297,[3600]=272561}
A.REAL_BOSSES=REAL_BOSSES -- exposed for the addon tests
-- Has this character already had this boss's Real today? Its first kill of the day uses it
-- up, looted or not (OnKill marks the encounter until the daily reset).
function A.RealDoneToday(bossID)
    local today=A.db and A.db.realToday and A.db.realToday[A.charKey or "?"]
    if not today or bossID==nil then return false end
    local now=Now()
    local learned=A.statsDB and A.statsDB.encounters
    for key,until_ in pairs(today) do
        local enc=type(key)=="string" and tonumber(key:match("^e(%d+)$"))
        if enc and type(until_)=="number" and until_>now and ((learned and learned[enc]) or ENCOUNTER_NPC[enc])==bossID then return true end
    end
    return false
end

-- The small Real coin in the top-left corner of a boss picture: shown for the bosses that drop
-- one, grayed out once you had the boss's Real today.
function A.PaintRealBadge(holder,anchor,area,boss,size)
    local show=area and boss and A.BossDropsReal(area.id,boss.id)
    if not show then
        if holder.realBadge then holder.realBadge:Hide() holder.realRim:Hide() end
        if holder.realNumber then holder.realNumber:Hide() end
        return false
    end
    local badge=holder.realBadge
    if not badge then
        -- Thin round rim: a gold disc 2px larger, behind the coin.
        local rim=holder:CreateTexture(nil,"OVERLAY",nil,3)
        rim:SetColorTexture(0.80,0.64,0.30,1)
        if holder.CreateMaskTexture and rim.AddMaskTexture then
            local mask=holder:CreateMaskTexture()
            mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask","CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")
            mask:SetAllPoints(rim)
            rim:AddMaskTexture(mask)
        end
        holder.realRim=rim
        badge=holder:CreateTexture(nil,"OVERLAY",nil,4)
        badge:SetTexture(A.REAL_ICON or 133799)
        badge:SetTexCoord(0.07,0.93,0.07,0.93) -- set once, before the mask (masked textures refuse it)
        -- Round, like the portraits: cut with the portrait mask.
        if holder.CreateMaskTexture and badge.AddMaskTexture then
            local mask=holder:CreateMaskTexture()
            mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask","CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")
            mask:SetAllPoints(badge)
            badge:AddMaskTexture(mask)
        end
        holder.realBadge=badge
    end
    badge:SetSize(size or 14,size or 14)
    badge:ClearAllPoints()
    badge:SetPoint("TOPLEFT",anchor,"TOPLEFT",-4,4)
    local rim=holder.realRim
    rim:ClearAllPoints()
    rim:SetPoint("TOPLEFT",badge,"TOPLEFT",-1,1)
    rim:SetPoint("BOTTOMRIGHT",badge,"BOTTOMRIGHT",1,-1)
    local done=A.RealDoneToday(boss.id)
    badge:SetDesaturated(done)
    badge:SetAlpha(done and 0.55 or 1)
    if done then rim:SetColorTexture(0.45,0.45,0.45,1) else rim:SetColorTexture(0.80,0.64,0.30,1) end
    -- Bosses that give more than one: the number on the coin.
    local n=A.BossDropsReal(area.id,boss.id)
    if not holder.realNumber then
        holder.realNumber=holder:CreateFontString(nil,"OVERLAY","NumberFontNormalSmall")
        holder.realNumber:SetDrawLayer("OVERLAY",5)
    end
    holder.realNumber:ClearAllPoints()
    holder.realNumber:SetPoint("BOTTOMRIGHT",badge,"BOTTOMRIGHT",3,-2)
    holder.realNumber:SetText(type(n)=="number" and n>1 and n or "")
    holder.realNumber:SetShown(type(n)=="number" and n>1)
    holder.realNumber:SetAlpha(done and 0.55 or 1)
    rim:SetAlpha(done and 0.55 or 1)
    badge:Show()
    rim:Show()
    return true
end
-- Reals of a dungeon for today: how many Reals you can still loot there, and how many it has.
function A.RealCounts(area)
    if not (area and REAL_BOSSES[area.id]) then return 0,0 end
    local left,total,seen=0,0,{}
    for _,boss in ipairs(area.bosses or {}) do
        if not seen[boss.id] and A.BossDropsReal(area.id,boss.id) then
            seen[boss.id]=true
            local n=A.BossDropsReal(area.id,boss.id)
            total=total+n
            if not A.RealDoneToday(boss.id) then left=left+n end
        end
    end
    return left,total
end

-- "[coin] 5/10" for the dungeon cards at level 55 and up: what is left today in yellow (green when
-- untouched, red when used up) out of a green total. Empty below 55 or without Real bosses.
local function MaskedRound(texture,parent)
    if parent.CreateMaskTexture and texture.AddMaskTexture then
        local mask=parent:CreateMaskTexture()
        mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask","CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(texture)
        texture:AddMaskTexture(mask)
    end
end
function A.PaintRealCount(card,area,anchor)
    local level=UnitLevel and UnitLevel("player")
    local left,total=0,0
    if type(level)=="number" and level>=55 then left,total=A.RealCounts(area) end
    if total==0 then
        if card.realsText then card.realsText:Hide() card.realsIcon:Hide() end
        return
    end
    if not card.realsText then
        card.realsText=card:CreateFontString(nil,"OVERLAY","GameFontHighlight")
        card.realsText:SetJustifyH("RIGHT")
        card.realsIcon=card:CreateTexture(nil,"OVERLAY")
        card.realsIcon:SetSize(14,14)
        card.realsIcon:SetTexture(A.REAL_ICON or 133799)
        card.realsIcon:SetTexCoord(0.07,0.93,0.07,0.93)
        MaskedRound(card.realsIcon,card)
        card.realsIcon:SetPoint("RIGHT",card.realsText,"LEFT",-3,0)
    end
    card.realsText:ClearAllPoints()
    card.realsText:SetPoint("BOTTOMRIGHT",anchor,"TOPRIGHT",0,3)
    local color=left==total and "|cff33dd44" or left==0 and "|cffff3333" or "|cffffd200"
    card.realsText:SetText(color..left.."|r|cff33dd44/"..total.."|r")
    card.realsText:Show()
    card.realsIcon:Show()
end

-- The tooltip line for a Real boss.
function A.AddRealTooltipLine(area,boss)
    if not (area and boss and A.BossDropsReal(area.id,boss.id)) then return end
    local icon="|T"..(A.REAL_ICON or 133799)..":14:14|t "
    local n=A.BossDropsReal(area.id,boss.id)
    if A.RealDoneToday(boss.id) then GameTooltip:AddLine(icon..L["Real already had today"],0.6,0.6,0.6)
    elseif n>1 then GameTooltip:AddLine(icon..L["Drops %d Reals (once a day)"]:format(n),1,0.82,0.3)
    else GameTooltip:AddLine(icon..L["Drops a Real (once a day)"],1,0.82,0.3) end
    if A.RealSeenLine then local seen=A.RealSeenLine(boss.id) if seen then GameTooltip:AddLine(seen,0.7,0.7,0.7) end end
end
-- Does this boss of this dungeon drop a Real? false, or how many (the Real badge on boss icons)
function A.BossDropsReal(areaID,bossID)
    local list=REAL_BOSSES[areaID or ""]
    local n=list and list[bossID]
    if not n or NO_REAL[bossID] then return false end
    return n -- how many Reals
end

local function KilledBoss(encounterID,name)
    local npc=encounterID and ((A.statsDB and A.statsDB.encounters and A.statsDB.encounters[encounterID]) or ENCOUNTER_NPC[encounterID])
    local area=A.lastInstanceArea
    for _,a in ipairs(A.data and A.data.areas or {}) do
        if a.id==area or ((area=="lbrs" or area=="ubrs") and (a.id=="lbrs" or a.id=="ubrs")) then
            for _,boss in ipairs(a.bosses or {}) do
                if (npc and boss.id==npc) or (not npc and type(name)=="string" and boss.name==name) then return boss end
            end
        end
    end
    if npc then return {id=npc} end
end

-- The list for the dungeon you are in; `false` in a dungeon that has none (no Reals there),
-- nil in raids and places the guide does not know.
local function RealList()
    local list=REAL_BOSSES[A.lastInstanceArea or ""]
    if list then return list end
    local _,kind=IsInInstance()
    if kind=="party" then return false end
    return nil
end

local function DropsReal(encounterID,name,list)
    local boss=KilledBoss(encounterID,name)
    if list then return boss~=nil and (list[boss.id] or 0)>0 and not NO_REAL[boss.id] end
    if list==false then return false end
    if not boss then return true end
    if NO_REAL[boss.id] or boss.rare then return false end
    local mechanic=type(boss.mechanic)=="string" and boss.mechanic:lower() or ""
    if mechanic:find("^summoned") then return false end
    return true
end

-- Should this boss be announced? Not when it was already killed today; in raids (no list) also
-- not when your runs showed it gives no Real.
local function Wanted(key,listed)
    local bosses,today=Store()
    local until_=today[key]
    if until_ and until_>Now() then return false end
    if listed then return true end
    local known=bosses[key]
    if known and (known.yes or 0)==0 and (known.no or 0)>=2 then return false end
    return true
end

-- The day's kills are recorded even with the reminder switched off: the Real badges and the
-- Real count on the dungeon cards use them.
local function OnKill(key,encounterID,name)
    if not A.db or not key then return end
    -- (Not "IsInInstance and IsInInstance()": an "and" keeps only the first value.)
    if not IsInInstance then return end
    local _,kind=IsInInstance()
    if kind~="party" and kind~="raid" then return end
    if watch and watch.key==key and Now()-watch.at<10 then return end -- ENCOUNTER_END and BOSS_KILL both fire
    watch={key=key,at=Now(),start=Reals(),looted=false}
    local list=RealList()
    -- A dungeon with a list is decided by the list alone (Sunken Temple bosses are below 55 and
    -- still drop one); the level check is only for raids.
    local high=list~=nil or HighEnough()
    bossLevel,targetLevel=nil,nil
    if not high or not Wanted(key,list and true) or not DropsReal(Readable(encounterID),Readable(name),list) then return end
    -- A boss gives its Real on the first kill of the day only: after this one, no reminder for
    -- it until the daily reset, whether you looted the Real or not.
    local _,today=Store()
    today[key]=ResetAt()
    if not Enabled() then return end
    pending=key
    if C_Timer and C_Timer.After then
        C_Timer.After(DELAY,function() if pending==key then pending=nil A.ShowRealReminder() end end)
    else
        A.ShowRealReminder()
    end
end


-- A Real arrived (or lies in the loot window): remember the boss and take the icon away.
local function Gained()
    pending=nil
    A.HideRealReminder()
    if not watch then return end
    if Now()-watch.at<=WATCH then
        local bosses,today=Store()
        bosses[watch.key]=bosses[watch.key] or {}
        bosses[watch.key].yes=(bosses[watch.key].yes or 0)+1
        today[watch.key]=ResetAt()
    end
    watch=nil
end

-- Fallback: the Real count went up.
local function CheckReals()
    if not watch then return end
    local now=Reals()
    if now and not watch.start then watch.start=now return end
    if now and watch.start and now>watch.start then Gained() end
end

local function IsRealLink(text)
    text=Readable(text)
    return type(text)=="string" and (text:find("currency:3469",1,true) or text:find("item:226404",1,true)) and true or false
end

-- Is this loot slot a Real, and how many? Reals are a currency, and currency slots have no
-- item link in this client (GetLootSlotLink gives nil), so the slot's own info is read: its
-- currency ID, else its name; the item link is only the fallback for the old Real item.
local function SlotReals(slot)
    if GetLootSlotInfo then
        local ok,_,name,quantity,currencyID=pcall(GetLootSlotInfo,slot)
        if ok then
            name,quantity,currencyID=Readable(name),Readable(quantity),Readable(currencyID)
            local amount=type(quantity)=="number" and quantity>0 and quantity or 1
            if currencyID==3469 then return amount end
            if type(name)=="string" and name:find("Undermine Real",1,true) then return amount end
        end
    end
    local okL,link=pcall(GetLootSlotLink,slot)
    if okL and IsRealLink(link) then
        local okI,_,_,quantity=pcall(GetLootSlotInfo,slot)
        quantity=okI and Readable(quantity)
        return type(quantity)=="number" and quantity>0 and quantity or 1
    end
    return nil
end

-- The loot window has a Real in it.
local function LootHasReal()
    if not GetNumLootItems then return false end
    local ok,n=pcall(GetNumLootItems)
    n=ok and Readable(n)
    if type(n)~="number" then return false end
    for slot=1,n do
        if SlotReals(slot) then return true end
    end
    return false
end

-- Per-boss Real log, from the loot window itself: whose corpse a Real lies on (its loot
-- source), and how many times each boss's corpse was looted. Account-wide, in
-- FiveeverDungeonGuideDB.account.realLoot[npc ID] = {loots=n, reals=n}. Each corpse counts once.
local bossIDs
local function IsGuideBoss(id)
    if not bossIDs then
        bossIDs={}
        for _,area in ipairs(A.data and A.data.areas or {}) do
            for _,boss in ipairs(area.bosses or {}) do if type(boss.id)=="number" then bossIDs[boss.id]=true end end
        end
        for id in pairs(NO_REAL) do bossIDs[id]=true end
    end
    return bossIDs[id]==true
end
local lootedCorpse,realCounted={}, {}
local function SourceNpc(guid)
    guid=Readable(guid)
    if type(guid)~="string" then return nil end
    local kind,_,_,_,_,id=strsplit("-",guid)
    if kind=="Creature" or kind=="Vehicle" then return tonumber(id) end
end
local function LogBossLoot()
    if not (GetNumLootItems and GetLootSourceInfo and FiveeverDungeonGuideDB and FiveeverDungeonGuideDB.account) then return end
    -- The first version missed Reals (currency slots have no link): its counts start over once.
    if not FiveeverDungeonGuideDB.account.realLootV2 then
        FiveeverDungeonGuideDB.account.realLoot=nil
        FiveeverDungeonGuideDB.account.realLootV2=true
    end
    local log=FiveeverDungeonGuideDB.account.realLoot or {}
    FiveeverDungeonGuideDB.account.realLoot=log
    local okN,n=pcall(GetNumLootItems)
    n=okN and Readable(n)
    if type(n)~="number" then return end
    for slot=1,n do
        local amount=SlotReals(slot)
        local real=amount~=nil
        amount=amount or 1
        local sources={pcall(GetLootSourceInfo,slot)}
        if sources[1] then
            for k=2,#sources,2 do
                local guid=Readable(sources[k])
                local npc=SourceNpc(guid)
                if npc and IsGuideBoss(npc) then
                    local entry=log[npc] or {loots=0,reals=0}
                    log[npc]=entry
                    if not lootedCorpse[guid] then lootedCorpse[guid]=true entry.loots=entry.loots+1 end
                    -- A corpse opened again (Real not taken yet) adds nothing.
                    if real and not realCounted[guid] then realCounted[guid]=true entry.reals=entry.reals+(Readable(sources[k+1]) or amount) end
                end
            end
        end
    end
end

-- Reals often go straight into the currency tab, never into a loot window: a gain within
-- the watch time after a kill is credited to that boss in the per-boss log.
local function CreditKill(change)
    if not (watch and Now()-watch.at<=WATCH and FiveeverDungeonGuideDB and FiveeverDungeonGuideDB.account) then return end
    local enc=tonumber(tostring(watch.key or ""):match("^e(%d+)$"))
    local learned=A.statsDB and A.statsDB.encounters
    local npc=enc and ((learned and learned[enc]) or ENCOUNTER_NPC[enc])
    if not npc then return end
    local log=FiveeverDungeonGuideDB.account.realLoot or {}
    FiveeverDungeonGuideDB.account.realLoot=log
    local entry=log[npc] or {loots=0,reals=0}
    log[npc]=entry
    entry.reals=(entry.reals or 0)+change
    if (entry.loots or 0)<1 then entry.loots=1 end
end

-- "Your loot: 3 Reals in 1 looted kill" for a boss's tooltip.
function A.RealSeenLine(bossID)
    local log=FiveeverDungeonGuideDB and FiveeverDungeonGuideDB.account and FiveeverDungeonGuideDB.account.realLoot
    local entry=log and log[bossID]
    if not entry or (entry.loots or 0)==0 then return nil end
    return L["Your loot: %d Reals in %d looted kills"]:format(entry.reals or 0,entry.loots or 0)
end

-- Time is up for the last kill: a loot window was opened but no Real came.
local function Expire()
    if not watch or Now()-watch.at<=WATCH then return end
    if watch.looted then
        local bosses=Store()
        bosses[watch.key]=bosses[watch.key] or {}
        bosses[watch.key].no=(bosses[watch.key].no or 0)+1
    end
    watch=nil
end

local events=CreateFrame("Frame")
for _,event in ipairs({"ENCOUNTER_START","INSTANCE_ENCOUNTER_ENGAGE_UNIT","PLAYER_TARGET_CHANGED","ENCOUNTER_END","BOSS_KILL","LOOT_OPENED","CURRENCY_DISPLAY_UPDATE","BAG_UPDATE_DELAYED","CHAT_MSG_CURRENCY","CHAT_MSG_LOOT","PLAYER_ENTERING_WORLD"}) do
    pcall(events.RegisterEvent,events,event)
end
events:SetScript("OnEvent",function(_,event,a1,a2,a3,a4,a5)
    if event=="ENCOUNTER_START" then
        bossLevel,targetLevel=nil,nil
        NoteBossUnits()
    elseif event=="INSTANCE_ENCOUNTER_ENGAGE_UNIT" then
        NoteBossUnits()
    elseif event=="PLAYER_TARGET_CHANGED" then
        NoteTarget()
    elseif event=="ENCOUNTER_END" then
        if a5==1 or a5==true then OnKill("e"..tostring(a1),a1,a2) end
    elseif event=="BOSS_KILL" then
        OnKill(a1 and ("e"..tostring(a1)) or nil,a1,a2)
    elseif event=="LOOT_OPENED" then
        pcall(LogBossLoot)
        if watch then watch.looted=true end
        if LootHasReal() then Gained() end
        Expire()
    elseif event=="PLAYER_ENTERING_WORLD" then
        Expire()
        A.HideRealReminder()
    elseif event=="CURRENCY_DISPLAY_UPDATE" then
        local id,change=Readable(a1),Readable(a3)
        if id==3469 and type(change)=="number" and change>0 then CreditKill(change) Gained() else CheckReals() end
        Expire()
    elseif event=="CHAT_MSG_LOOT" or event=="CHAT_MSG_CURRENCY" then
        if IsRealLink(a1) then Gained() else CheckReals() end
        Expire()
    else
        CheckReals()
        Expire()
    end
end)

-- /fds testreal: the icon as it shows after a kill. Loot or receive a Real to see it go away,
-- or wait a few seconds.
function A.TestRealReminder()
    watch={key="test",at=Now(),start=Reals(),looted=false}
    A.ShowRealReminder()
    A.Say(L["Real reminder test: the icon goes away when you get a Real, or after %d seconds."]:format(SHOW))
end

for key,texts in pairs({
    ["Real"]={deDE="Real",frFR="Real",esES="Real",esMX="Real",itIT="Real",ptBR="Real",ruRU="Реал",koKR="리얼",zhCN="硬币",zhTW="硬幣"},
    ["Real loot reminder"]={deDE="Real-Erinnerung",frFR="Rappel de Real",esES="Aviso de Real",esMX="Aviso de Real",itIT="Promemoria Real",ptBR="Lembrete de Real",ruRU="Напоминание о Реалах",koKR="리얼 획득 알림",zhCN="硬币拾取提醒",zhTW="硬幣拾取提醒"},
    ["A small Real icon after a boss kill, until you loot the Real."]={deDE="Ein kleines Real-Symbol nach einem Bosskill, bis du den Real lootest.",frFR="Une petite icône de Real après un boss, jusqu'à ce que vous le ramassiez.",esES="Un pequeño icono de Real tras matar a un jefe, hasta que lo saquees.",esMX="Un pequeño icono de Real tras matar a un jefe, hasta que lo saquees.",itIT="Una piccola icona Real dopo un boss, finché non lo raccogli.",ptBR="Um pequeno ícone de Real após matar um chefe, até você saquear.",ruRU="Небольшой значок Реала после убийства босса, пока вы его не заберёте.",koKR="우두머리 처치 후 리얼을 획득할 때까지 작은 아이콘을 표시합니다.",zhCN="击杀首领后显示一个小硬币图标，直到你拾取。",zhTW="擊殺首領後顯示一個小硬幣圖示，直到你拾取。"},
    ["Real reminder test: the icon goes away when you get a Real, or after %d seconds."]={deDE="Real-Erinnerung (Test): Das Symbol verschwindet, sobald du einen Real bekommst, oder nach %d Sekunden."},
    ["Drops %d Reals (once a day)"]={deDE="Droppt %d Reals (einmal am Tag)",frFR="Donne %d Reals (une fois par jour)",esES="Suelta %d Reals (una vez al día)",esMX="Suelta %d Reals (una vez al día)",itIT="Rilascia %d Real (una volta al giorno)",ptBR="Deixa cair %d Reals (uma vez por dia)",ruRU="Даёт %d Реала (раз в день)",koKR="리얼 %d개 획득 (하루 한 번)",zhCN="掉落%d枚硬币（每天一次）",zhTW="掉落%d枚硬幣（每天一次）"},
    ["Your loot: %d Reals in %d looted kills"]={deDE="Dein Loot: %d Reals bei %d gelooteten Kills"},
    ["Real already had today"]={deDE="Real heute schon erhalten",frFR="Real déjà obtenu aujourd'hui",esES="Real ya obtenido hoy",esMX="Real ya obtenido hoy",itIT="Real già ottenuto oggi",ptBR="Real já obtido hoje",ruRU="Реал сегодня уже получен",koKR="오늘 이미 리얼 획득",zhCN="今天已获得硬币",zhTW="今天已獲得硬幣"},
    ["Drops a Real (once a day)"]={deDE="Droppt einen Real (einmal am Tag)",frFR="Donne un Real (une fois par jour)",esES="Suelta un Real (una vez al día)",esMX="Suelta un Real (una vez al día)",itIT="Rilascia un Real (una volta al giorno)",ptBR="Deixa cair um Real (uma vez por dia)",ruRU="Даёт Реал (раз в день)",koKR="리얼 획득 (하루 한 번)",zhCN="掉落硬币（每天一次）",zhTW="掉落硬幣（每天一次）"},
}) do
    for locale,text in pairs(texts) do
        A.locales[locale]=A.locales[locale] or {}
        A.locales[locale][key]=A.locales[locale][key] or text
    end
end
