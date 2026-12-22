local _, A = ...
local L = A.L
-- This client has no global GetItemInfo (only C_Item.GetItemInfo).
local GetItemInfo=function(id) if A.ItemInfo then return A.ItemInfo(id) end end

-- Lightweight dungeon tracker, styled after Blizzard's objective tracker:
-- header (collapse, dungeon, progress, close), a thin progress bar, then one
-- compact row per unfinished quest with its next step and a small map pin.

local WIDTH=254 -- room for 5 boss portraits a row
local QUEST_ICON={
    pickup="Interface\\GossipFrame\\AvailableQuestIcon",
    active="Interface\\GossipFrame\\ActiveQuestIcon",
}

-- The dungeon you are in (whatever the meter settings).
local function CurrentArea()
    if A.db.trackerMeter==false or not A.lastInstanceArea then return end
    for _,area in ipairs(A.data.areas) do if area.id==A.lastInstanceArea then return area end end
end
-- The open run of the dungeon you are in.
local function MeterRun(area)
    local run=A.StatsCurrent and A.StatsCurrent()
    if run and area and run.area==area.id and not run.left and not run.stop then return run end
end
-- The game's quest tracker steps aside while the run meter shows. It is only made invisible
-- and tiny, through plain frame methods: calling its own SetCollapsed (up to 1.12.45) ran
-- Blizzard's tracker code in the addon's name, and the tracker then failed with "Auras cannot
-- be accessed when secret" inside instances. Changes wait until combat is over.
local rawScale=UIParent.SetScale -- the frame method itself; Edit Mode replaces the tracker's own
local asideScale,asideWanted,asideWaiting
local function ApplyAside()
    local tracker=ObjectiveTrackerFrame
    if not tracker or not rawScale then return end
    if (asideScale~=nil)==(asideWanted==true) then return end
    if InCombatLockdown and InCombatLockdown() then
        if not asideWaiting then
            asideWaiting=CreateFrame("Frame")
            asideWaiting:SetScript("OnEvent",function(self) self:UnregisterAllEvents() ApplyAside() end)
        end
        asideWaiting:RegisterEvent("PLAYER_REGEN_ENABLED")
        return
    end
    if asideWanted then
        asideScale=tracker:GetScale() or 1
        tracker:SetAlpha(0)
        rawScale(tracker,0.01)
    else
        rawScale(tracker,asideScale)
        tracker:SetAlpha(1)
        asideScale=nil
    end
end
function A.QuestTrackerAside(aside)
    asideWanted=aside and A.db.meterHidesQuests~=false or false
    ApplyAside()
end

-- Right-click on the run meter: "New run" ends this run and starts a fresh one.
local function NewRunNow()
    if A.StatsStartNewRun and A.StatsStartNewRun() then
        A.Say(L["New run started."])
        A.RefreshTracker()
    else
        A.Say(L["A new run can only start inside a dungeon."])
    end
end
A.MeterNewRun=NewRunNow -- also /fds new and the "Start a new dungeon run" keybinding
function A.ShowMeterMenu(owner)
    if MenuUtil and MenuUtil.CreateContextMenu then
        MenuUtil.CreateContextMenu(owner,function(_,root)
            root:CreateTitle(L["Run meter"])
            root:CreateButton(L["New run"],NewRunNow)
            root:CreateCheckbox(L["Hide the game's quest tracker here"],function() return A.db.meterHidesQuests~=false end,function()
                A.db.meterHidesQuests=A.db.meterHidesQuests==false
                A.RefreshTracker()
            end)
            root:CreateCheckbox(L["Items at Auction House prices"],function() return A.AuctionValues() end,function()
                A.db.meterAuction=not A.AuctionValues()
                A.UpdateTrackerMeter()
                if A.StatsDataChanged then A.StatsDataChanged() end
            end)
            root:CreateCheckbox(L["Blues and purples at disenchant value"],function() return A.DisenchantValues() end,function()
                A.db.meterDisenchant=not A.DisenchantValues()
                A.UpdateTrackerMeter()
                if A.StatsDataChanged then A.StatsDataChanged() end -- the Stats tab values its loot the same way
            end)
        end)
        return
    end
    -- Older menu API: a plain confirmation instead.
    if StaticPopupDialogs and StaticPopup_Show then
        StaticPopupDialogs.FDS_NEW_RUN=StaticPopupDialogs.FDS_NEW_RUN or {text=L["Start a new run?"],button1=YES or "Yes",button2=NO or "No",
            OnAccept=NewRunNow,timeout=0,whileDead=true,hideOnEscape=true,preferredIndex=3}
        StaticPopup_Show("FDS_NEW_RUN")
    end
end

-- Your answer to "Track this dungeon?" for this visit: true, false or nil (not asked yet).
local function Decision(area)
    local run=MeterRun(area)
    -- Your answer holds for every visit of that dungeon this session (farming doesn't ask again).
    local choice=A.meterSession and A.meterSession[area.id]
    if run then
        if run.meterOK==nil and choice~=nil then run.meterOK=choice end
        if run.meterOK~=nil then return run.meterOK end
    end
    if choice~=nil then return choice end
    -- The dungeon you already track in the guide: no need to ask.
    if A.db.wanted[area.id] then return true end
end
-- The dungeon you are in, while the run meter shows it.
local function InsideArea()
    local area=CurrentArea()
    if not area then return end
    if A.db.trackerAsk~=false and Decision(area)~=true then return end
    return area
end

-- Wings: Dire Maul, Stratholme and Scarlet Monastery are run in parts, and each part is its
-- own instance. The meter shows the wing you are in: the last boss you killed that only one
-- wing has, else the wing you picked, else the room you are standing in.
local ROOMS={
    ["warpwood quarter"]={"dm","east"},["the hidden reach"]={"dm","east"},["the conservatory"]={"dm","east"},["the shrine of eldretharr"]={"dm","east"},
    ["capital gardens"]={"dm","west"},["court of the highborne"]={"dm","west"},["prison of immol'thar"]={"dm","west"},["the athenaeum"]={"dm","west"},
    ["gordok commons"]={"dm","north"},["the gordok commons"]={"dm","north"},["halls of destruction"]={"dm","north"},
    ["king's square"]={"strat","living"},["market row"]={"strat","living"},["crusaders' square"]={"strat","living"},["festival lane"]={"strat","living"},
    ["the scarlet bastion"]={"strat","living"},["the hall of lights"]={"strat","living"},["the hoard"]={"strat","living"},["the crimson throne"]={"strat","living"},
    ["elders' square"]={"strat","undead"},["the gauntlet"]={"strat","undead"},["slaughter square"]={"strat","undead"},["the slaughter house"]={"strat","undead"},
}
local function WingByKey(area,key)
    for _,wing in ipairs(A.bossWings[area.id] or {}) do if wing.key==key then return wing end end
end
-- The one wing a boss belongs to (nil when it is in none or in several).
local function UniqueWing(area,id)
    local found
    for _,wing in ipairs(A.bossWings[area.id] or {}) do
        for _,boss in ipairs(wing.bosses) do
            if boss==id then
                if found then return nil end
                found=wing
            end
        end
    end
    return found
end
local function RoomWing(area)
    local texts={GetSubZoneText and GetSubZoneText(),GetMinimapZoneText and GetMinimapZoneText(),GetInstanceInfo and (GetInstanceInfo())}
    for _,text in ipairs(texts) do
        if type(text)=="string" and text~="" then
            local low=text:lower()
            local room=ROOMS[low]
            if room and room[1]==area.id then return WingByKey(area,room[2]) end
            -- Instance names that carry the wing ("Dire Maul - North").
            for _,wing in ipairs(A.bossWings[area.id] or {}) do
                local label=L[wing.label]
                if low:find(wing.label:lower(),1,true) or (type(label)=="string" and label~="" and low:find(label:lower(),1,true) and low~=label:lower()) then
                    if low~=wing.label:lower() then return wing end
                end
            end
        end
    end
end
local function KillWing(area,run)
    for i=#(run.bosses or {}),1,-1 do
        local id=tonumber(tostring(run.bosses[i].key or ""):match("^npc:(%d+)$"))
        local wing=id and UniqueWing(area,id)
        if wing then return wing,i end
    end
end
function A.TrackerWing(area,run)
    if not (area and run and A.bossWings[area.id]) then return nil end
    local killWing,index=KillWing(area,run)
    if run.trackerWing and (not killWing or (run.trackerWingAt or 0)>=index) then
        local wing=WingByKey(area,run.trackerWing)
        if wing then return wing,"pick" end
    end
    if killWing then return killWing,"kill" end
    local room=RoomWing(area)
    if room then run.trackerWingRoom=room.key end
    -- No named room yet: the door you came through, or the wing the reset put you back into.
    local key=run.trackerWingRoom or A.StatsDoorWing(run) or run.wingHint
    local wing=key and WingByKey(area,key)
    if wing then return wing,"room" end
end
local function PickWing(key)
    local t=A.tracker
    local run=t and t.run
    if not run then return end
    run.trackerWing=key
    run.trackerWingAt=#(run.bosses or {})
    A.RefreshTracker()
end
-- The wing's bosses in route order: real creatures only (no chests, books or events).
local function MeterBosses(area,wing)
    local rank,inWing={},nil
    for i,id in ipairs(A.bossOrder[area.id] or {}) do rank[id]=rank[id] or i end
    if wing then inWing={} for _,id in ipairs(wing.bosses) do inWing[id]=true end end
    local list,original={},{}
    for i,boss in ipairs(area.bosses or {}) do
        if type(boss.id)=="number" and not boss.iconItem and not (A.OBJECT_ICONS and A.OBJECT_ICONS[boss.id]) and (not inWing or inWing[boss.id]) then
            list[#list+1]=boss original[boss]=i
        end
    end
    table.sort(list,function(a,b)
        local ra,rb=rank[a.id] or 1000+original[a],rank[b.id] or 1000+original[b]
        if ra~=rb then return ra<rb end
        return original[a]<original[b]
    end)
    return list
end
-- Rares, summons and event bosses: shown, but not counted and never "next".
local METER_OPTIONAL={
    [16097]=true,[14349]=true,[14506]=true,[11467]=true,             -- Isalien, Pimgib, Lord Hel'nurath, Tsu'zee
    [10393]=true,[10558]=true,[10809]=true,[11120]=true,[11058]=true,[181083]=true, -- Skul, Forresten, Stonespine, Hammersmith, Ezra Grimm, Jarien & Sothos
    [6489]=true,[6490]=true,[6488]=true,                             -- Ironspine, Azshir, Fallen Champion
    [14324]=true,                                                    -- Cho'Rush fights beside King Gordok
}
local function Required(boss) return A.StatsRequiredBoss(boss) and not METER_OPTIONAL[boss.id] end
A.WingRequired=Required
-- Dire Maul North: King Gordok down with his guards alive is the tribute run.
local GORDOK,GORDOK_GUARDS=11501,{14326,14322,14321,14323,14325}
local GUARD={} for _,id in ipairs(GORDOK_GUARDS) do GUARD[id]=true end
-- Were your recent North runs tribute runs (Gordok killed, a guard left alive)? Then this
-- one is planned as one too, until you kill a guard.
local function TributeHabit(current)
    local runs=A.statsDB and A.statsDB.runs
    if not runs then return false end
    for i=#runs,math.max(1,#runs-60),-1 do
        local run=runs[i]
        if run~=current and run.area=="dm" then
            local killed={}
            for _,kill in ipairs(run.bosses or {}) do killed[kill.key]=true end
            if killed["npc:"..GORDOK] then
                for _,id in ipairs(GORDOK_GUARDS) do if not killed["npc:"..id] then return true end end
                return false
            end
        end
    end
    return false
end

-- Ticking another dungeon while you are inside one shows that dungeon instead, until you
-- leave (or click the run line to go back). Set by the guide's "Show in quest tracker".
function A.TrackerOverride(areaID)
    if areaID and areaID~=A.lastInstanceArea and A.lastInstanceArea then
        A.trackerOverride={area=areaID,inside=A.lastInstanceArea}
    else
        A.trackerOverride=nil
        -- Ticking the dungeon you are in is a yes to "Track this dungeon?".
        if areaID and areaID==A.lastInstanceArea then
            A.meterSession=A.meterSession or {}
            A.meterSession[areaID]=true
            local run=A.StatsCurrent and A.StatsCurrent()
            if run and run.area==areaID then run.meterOK=true end
            if A.trackerPrompt then A.trackerPrompt:Hide() end
        end
    end
end
local function Override()
    local o=A.trackerOverride
    if not o then return end
    if o.inside~=A.lastInstanceArea or not A.db.wanted[o.area] then A.trackerOverride=nil return end
    for _,area in ipairs(A.data.areas) do if area.id==o.area then return area end end
end

function A.TrackerArea()
    if A.trackerDemo then
        for _,area in ipairs(A.data.areas) do if area.id==A.trackerDemo.area then return area end end
    end
    local override=Override()
    if override then return override end
    local inside=InsideArea()
    if inside then return inside end
    local fallback
    for _,area in ipairs(A.data.areas) do
        if A.db.wanted[area.id] and (area.faction=="Both" or area.faction==UnitFactionGroup("player")) then
            fallback=fallback or area
            if area.id==A.db.trackerArea then return area end
        end
    end
    if fallback then A.db.trackerArea=fallback.id end
    return fallback
end

local function PaintTracker()
    local t=A.tracker
    if A.db.trackerTransparent then
        t:SetBackdropColor(0,0,0,0)
        t:SetBackdropBorderColor(0,0,0,0)
        t.headerBg:Hide()
    else
        t:SetBackdropColor(0.03,0.03,0.03,0.62)
        if A.DarkSkin() then t:SetBackdropBorderColor(0.18,0.18,0.20,0.9) else t:SetBackdropBorderColor(0.55,0.44,0.24,0.75) end
        t.headerBg:Show()
    end
end

-- Open the main guide on this quest's dungeon and select it.
local function OpenInGuide(area,q)
    if not A.frame then return end
    if A.frame.ShowSection then A.frame:ShowSection(A.SectionForArea(area)) end
    A.selected=area.id
    A.db.selected=area.id
    A.view="quests"
    A.selectedQuest=q
    local prefix=area.id..":"
    for key in pairs(A.expandedQuests) do if key:sub(1,#prefix)==prefix then A.expandedQuests[key]=nil end end
    A.expandedQuests[area.id..":"..q.id]=true
    A.frame.questChild.mode=nil
    if not A.frame:IsShown() then A.frame:Show() end
    if A.frame.OpenAreaPage then A.frame:OpenAreaPage() else A.Refresh() end
end

-- The guide's Loot tab of a dungeon, on one boss (or the Trash entry).
local function OpenBossLoot(area,boss)
    if not (A.frame and area and boss) then return end
    local index
    for i,entry in ipairs(A.BossEntries and A.BossEntries(area) or area.bosses or {}) do
        if entry==boss or (boss.id and tostring(entry.id)==tostring(boss.id)) then index=i break end
    end
    if A.frame.ShowSection then A.frame:ShowSection(A.SectionForArea(area)) end
    A.selected=area.id
    A.db.selected=area.id
    A.view="bosses"
    A.selectedBoss=index or 1
    A.selectedBossKey=boss.id and tostring(boss.id) or nil
    if not A.frame:IsShown() then A.frame:Show() end
    if A.frame.questChild then A.frame.questChild.mode=nil end
    if A.frame.detailScroll then A.frame.detailScroll:SetVerticalScroll(0) end
    if A.frame.OpenAreaPage then A.frame:OpenAreaPage() else A.Refresh() end
end

local function CreateRow(parent)
    local row=CreateFrame("Button",nil,parent)
    row:SetWidth(WIDTH-20)
    row:RegisterForClicks("LeftButtonUp","RightButtonUp")
    row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight","ADD")
    row.icon=row:CreateTexture(nil,"ARTWORK")
    row.icon:SetSize(14,14)
    row.icon:SetPoint("TOPLEFT",row,"TOPLEFT",0,-1)
    row.toggle=CreateFrame("Button",nil,row)
    row.toggle:SetSize(14,14)
    row.toggle:SetPoint("TOPLEFT",row,"TOPLEFT",0,-1)
    row.toggle.label=A.Text(row.toggle,"GameFontNormal",0,1,14,"+","CENTER")
    row.toggle.SetText=function(self,text) self.label:SetText(text) end
    row.toggle:SetScript("OnClick",function(self)
        A.trackerExpanded[self.key]=not A.trackerExpanded[self.key]
        A.RefreshTracker()
    end)
    row.name=A.Text(row,"GameFontHighlight",18,-1,190,"")
    row.name:SetWordWrap(true)
    row.next=A.Text(row,"GameFontDisableSmall",18,-16,230,"")
    row.status=A.Text(row,"GameFontHighlightSmall",0,-2,90,"","RIGHT")
    row.status:SetWordWrap(false)
    row.status:ClearAllPoints()
    row.status:SetPoint("TOPRIGHT",row,"TOPRIGHT",-20,-2)
    row.map=CreateFrame("Button",nil,row)
    row.map:SetSize(16,16)
    row.map:SetPoint("TOPRIGHT",row,"TOPRIGHT",0,0)
    row.map.icon=row.map:CreateTexture(nil,"ARTWORK")
    row.map.icon:SetAllPoints(row.map)
    row.map.icon:SetTexture("Interface\\Icons\\INV_Misc_Map_01")
    row.map.icon:SetTexCoord(0.08,0.92,0.08,0.92)
    row.map:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square","ADD")
    row.map:SetScript("OnClick",function(self) if self.pin then A.ShowMap(self.pin,self.pinLabel) end end)
    row.map:SetScript("OnEnter",function(self)
        GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
        GameTooltip:SetText(self.pin and (L["Show on map"]..": "..self.pinLabel) or L["Pin unavailable"])
        GameTooltip:Show()
    end)
    row.map:SetScript("OnLeave",function() GameTooltip:Hide() end)
    row:SetScript("OnLeave",function() GameTooltip:Hide() end)
    return row
end

-- Loot of this run, rare and epic only ------------------------------------------------
local function ItemQuality(id,run)
    local q=select(3,A.ItemInfo(id))
    if type(q)~="number" then
        local got=run.got and (run.got[id] or run.got[tostring(id)])
        q=got and got.q
    end
    return q
end
local function SortLoot(list) table.sort(list,function(a,b) if a[2]~=b[2] then return a[2]>b[2] end return a[1]<b[1] end) return list end
-- What a boss (or chest) dropped: {itemID, quality, count}.
local function RareDrops(run,key)
    local list={}
    for k,n in pairs(run.drops and run.drops[key] or {}) do
        local id=tonumber(k)
        local q=id and ItemQuality(id,run)
        if q and q>=3 then list[#list+1]={id,q,n} end
    end
    return SortLoot(list)
end
-- Rare and epic gear you looted that no boss dropped (BoEs from trash): weapons and armour
-- only, no books, librams, recipes or quest items.
local function TrashGear(run)
    local fromBoss={}
    for _,drops in pairs(run.drops or {}) do for k in pairs(drops) do fromBoss[tonumber(k)]=true end end
    local list={}
    for k,entry in pairs(run.got or {}) do
        local id=tonumber(k)
        if id and not fromBoss[id] then
            local q=ItemQuality(id,run)
            local info=(C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
            local class,equip
            if info then local _,_,_,loc,_,c=info(id) class,equip=c,loc end
            if q and q>=3 and (class==2 or class==4) and equip and equip~="" and equip~="INVTYPE_NON_EQUIP_IGNORE" then
                list[#list+1]={id,q,entry.count or 1}
            end
        end
    end
    return SortLoot(list)
end
local TRASH={id="trash",name="Trash",trash=true}

-- The loot lines of a boss's tooltip: each item, icon and name in its quality colour.
local function LootLines(run,list)
    for _,entry in ipairs(list) do
        local _,link,_,_,_,_,_,_,_,icon=A.ItemInfo(entry[1])
        icon=icon or (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(entry[1]))
        local text=(icon and ("|T"..icon..":16:16:0:0|t ") or "")..(link or ("item "..entry[1]))..((entry[3] or 1)>1 and (" x"..entry[3]) or "")
        GameTooltip:AddLine(text,1,1,1)
    end
end

A.RefreshTracker=function()
    if not A.tracker or not A.db then return end
    local t=A.tracker
    local area=A.TrackerArea()
    if not area or A.db.trackerHidden then t:Hide() A.QuestTrackerAside(false) return end
    PaintTracker()
    t.title:SetText(A.AreaName(area))
    local prepared,total,phase=A.DungeonProgress(area)
    t.progress:SetText(total>0 and (A.ProgressColor(phase)..prepared.."/"..total.."|r") or "")
    t.bar:SetMinMaxValues(0,math.max(1,total))
    t.bar:SetValue(prepared)
    if phase=="green" then t.bar:SetStatusBarColor(0.34,0.78,0.48,1)
    elseif phase=="yellow" then t.bar:SetStatusBarColor(1,0.82,0.25,1)
    else t.bar:SetStatusBarColor(0.82,0.32,0.28,1) end
    t.bar:SetShown(total>0)
    t.collapse.label:SetText(A.db.trackerCollapsed and "+" or "−")
    if t.areaID~=area.id then t.scroll:SetVerticalScroll(0) t.areaID=area.id end
    local insideArea=InsideArea()
    local away=insideArea and insideArea~=area and MeterRun(insideArea) or nil
    local run
    if A.trackerDemo then
        insideArea,away,run=area,nil,A.trackerDemo.run
    elseif insideArea==area then
        run=MeterRun(area)
        -- Before the stats have a run (nothing killed yet, or stats off) the meter still
        -- shows the bosses, on a stand-in that hands its wing choice over later.
        local stand=t.standIn
        if not run then
            if not stand or stand.area~=area.id then stand={area=area.id,bosses={},standIn=true} t.standIn=stand end
            run=stand
        elseif stand and stand.area==area.id then
            if run.trackerWing==nil then run.trackerWing,run.trackerWingAt=stand.trackerWing,stand.trackerWing and 0 or nil end
            if run.trackerWingRoom==nil then run.trackerWingRoom=stand.trackerWingRoom end
            t.standIn=nil
        end
    end
    t.run=run or away
    t.away=away and insideArea or nil
    local wings=run and A.bossWings[area.id]
    local wing,source
    if wings then wing,source=A.TrackerWing(area,run) end
    t.wing,t.wingSource=wing,source
    if wing then t.title:SetText(A.AreaName(area).." · "..L[wing.label]) end
    t.meter:SetShown(t.run~=nil)
    -- The meter just came up for a run inside the dungeon: fold the game's quest tracker away
    -- once, to make room for it (you can open it again; it stays as you leave it this run).
    A.QuestTrackerAside(t.run~=nil and insideArea~=nil and not A.trackerDemo)
    -- Wing tabs under the time and gold, for dungeons run in parts.
    local tabs=0
    if wings and not A.db.trackerCollapsed and (not wing or t.showTabs) then
        local gap=4
        local each=math.floor((WIDTH-20-(#wings-1)*gap)/#wings)
        for i,w in ipairs(wings) do
            tabs=i
            local tab=t.meter.tabs[i]
            if not tab then
                tab=CreateFrame("Button",nil,t.meter,"BackdropTemplate")
                tab:SetHeight(16)
                tab:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1})
                tab.text=tab:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
                tab.text:SetPoint("CENTER",tab,"CENTER",0,0)
                tab:SetScript("OnClick",function(self) t.showTabs=nil PickWing(self.key) end)
                tab:SetScript("OnEnter",function(self)
                    GameTooltip:SetOwner(self,"ANCHOR_BOTTOM")
                    GameTooltip:SetText(self.label)
                    GameTooltip:AddLine(L["Click if this is the wing you are running. A boss kill switches it by itself."],1,1,1,true)
                    GameTooltip:Show()
                end)
                tab:SetScript("OnLeave",function() GameTooltip:Hide() end)
                t.meter.tabs[i]=tab
            end
            tab.key,tab.label=w.key,L[w.label]
            tab:ClearAllPoints()
            tab:SetPoint("TOPLEFT",t.meter,"TOPLEFT",(i-1)*(each+gap),-(((t.meter.lines or 1)-1)*19+20))
            tab:SetWidth(each)
            local active=wing==w
            tab:SetBackdropColor(active and 0.42 or 0.08,active and 0.30 or 0.07,active and 0.06 or 0.05,active and 0.95 or 0.75)
            tab:SetBackdropBorderColor(active and 1 or 0.40,active and 0.80 or 0.36,active and 0.25 or 0.30,active and 1 or 0.8)
            tab.text:SetText(L[w.label])
            tab.text:SetTextColor(active and 1 or 0.72,active and 0.86 or 0.70,active and 0.30 or 0.64)
            tab:Show()
        end
    end
    for i=tabs+1,#t.meter.tabs do t.meter.tabs[i]:Hide() end
    local top=t.run and ((tabs>0 and 72 or 54)+((t.meter.lines or 1)-1)*19) or 34 -- the meter takes one line, or two when full
    t.scroll:SetPoint("TOPLEFT",t,"TOPLEFT",10,-top)
    if t.run then A.UpdateTrackerMeter() end
    local count,y=0,0
    local labels,bosses=0,0
    local function AddLabel(text,key,right)
        labels=labels+1
        local l=t.labels[labels]
        if not l then
            l=CreateFrame("Button",nil,t.child)
            l:SetHeight(18)
            l.mark=A.Text(l,"GameFontNormal",0,1,14,"","CENTER")
            l.text=A.Text(l,"GameFontNormal",16,-2,110,"")
            l.text:SetWordWrap(false)
            l.right=A.Text(l,"GameFontHighlight",0,-2,WIDTH-150,"","RIGHT")
            l.right:SetWordWrap(false)
            l.right:ClearAllPoints()
            l.right:SetPoint("TOPRIGHT",l,"TOPRIGHT",-2,-3)
            l.line=l:CreateTexture(nil,"BACKGROUND")
            l.line:SetHeight(1)
            l.line:SetPoint("BOTTOMLEFT",l,"BOTTOMLEFT",0,0)
            l.line:SetPoint("BOTTOMRIGHT",l,"BOTTOMRIGHT",0,0)
            l.line:SetColorTexture(0.80,0.64,0.30,0.35)
            l:SetScript("OnClick",function(self) if self.key then A.db[self.key]=not A.db[self.key] A.RefreshTracker() end end)
            t.labels[labels]=l
        end
        l.key=key
        l:ClearAllPoints()
        l:SetPoint("TOPLEFT",t.child,"TOPLEFT",0,y)
        l:SetWidth(WIDTH-20)
        l.mark:SetText(key and (A.db[key] and "+" or "−") or "")
        l.text:SetText(text)
        l.right:SetText(right or "")
        l.line:SetShown(key~=nil)
        l:Show()
        y=y-21
        return not (key and A.db[key])
    end
    -- Bosses as a grid of portraits: grey with a tick once killed, a gold glow on the next one,
    -- faded for optional bosses (and the guards a tribute run leaves alive).
    local SIZE,GAP=40,6
    local BOSS_ROWS=2 -- rows a page; more bosses go on further pages
    local pagerShown=false
    local COLS=math.max(1,math.floor((WIDTH-20+GAP)/(SIZE+GAP)))
    local function AddBoss(boss,kill,isNext,spare)
        bosses=bosses+1
        local b=t.bossRows[bosses]
        if not b then
            b=CreateFrame("Frame",nil,t.child)
            b:SetSize(SIZE,SIZE)
            b:EnableMouse(true)
            b.glow=b:CreateTexture(nil,"BACKGROUND")
            b.glow:SetPoint("CENTER",b,"CENTER",0,0)
            b.glow:SetSize(SIZE*1.75,SIZE*1.75)
            b.glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
            b.glow:SetBlendMode("ADD")
            b.glow:SetVertexColor(1,0.80,0.25,1)
            b.portrait=b:CreateTexture(nil,"ARTWORK")
            b.portrait:SetAllPoints(b)
            b.icon=b:CreateTexture(nil,"ARTWORK")
            b.icon:SetPoint("TOPLEFT",b,"TOPLEFT",2,-2)
            b.icon:SetPoint("BOTTOMRIGHT",b,"BOTTOMRIGHT",-2,2)
            b.icon:SetTexCoord(0.08,0.92,0.08,0.92)
            b.veil=b:CreateTexture(nil,"OVERLAY")
            b.veil:SetAllPoints(b)
            b.veil:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
            b.veil:SetVertexColor(0,0,0,0.55)
            b.check=b:CreateTexture(nil,"OVERLAY",nil,2)
            b.check:SetSize(18,18)
            b.check:SetPoint("CENTER",b,"CENTER",0,0)
            b.check:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
            -- Hover: the name, and once killed, the kill time and what it dropped.
            b:SetScript("OnEnter",function(self)
                local boss=self.boss
                if not boss then return end
                GameTooltip:SetOwner(self,"ANCHOR_LEFT")
                if boss.trash then
                    GameTooltip:SetText(L["Trash"])
                    LootLines(t.run,TrashGear(t.run))
                else
                    GameTooltip:SetText(A.BossName and A.BossName(boss) or boss.name)
                    if self.kill then
                        if not (A.OBJECT_ICONS and A.OBJECT_ICONS[boss.id]) then GameTooltip:AddLine(L["Killed at %s"]:format(A.StatsDuration(self.kill.at or 0)),0.35,0.85,0.45) end
                        LootLines(t.run,t.run and RareDrops(t.run,"npc:"..boss.id) or {})
                    end
                end
                GameTooltip:Show()
            end)
            b:SetScript("OnLeave",function() GameTooltip:Hide() end)
            -- A click opens the boss's loot in the guide; Shift-click its spot on the guide's map.
            b:SetScript("OnMouseUp",function(self,button)
                if button~="LeftButton" or not (self.boss and self.area) then return end
                if IsShiftKeyDown and IsShiftKeyDown() and not self.boss.trash then
                    if A.FocusBossOnMap then A.FocusBossOnMap(self.area,self.boss) end
                else
                    OpenBossLoot(self.area,self.boss)
                end
            end)
            t.bossRows[bosses]=b
        end
        b.boss,b.kill,b.isNext,b.spare,b.area=boss,kill,isNext,spare,area
        local col,row=(bosses-1)%COLS,math.floor((bosses-1)/COLS)
        b:ClearAllPoints()
        -- 5 px in from the left: room for the Real coin on the top-left edge (the scroll clips).
        b:SetPoint("TOPLEFT",t.child,"TOPLEFT",col*(SIZE+GAP)+5,y-row*(SIZE+GAP)-4)
        if b.bossID~=boss.id then
            b.bossID=boss.id
            local display=not boss.trash and A.BossDisplayID and A.BossDisplayID(boss)
            local shown=false
            b.portrait:SetTexture(nil)
            if display and SetPortraitTextureFromCreatureDisplayID then shown=pcall(SetPortraitTextureFromCreatureDisplayID,b.portrait,display) end
            b.portrait:SetShown(shown)
            b.icon:SetShown(not shown)
            if not shown then b.icon:SetTexture(boss.trash and "Interface\\Icons\\INV_Misc_Bag_10_Blue" or (A.BossIcon and A.BossIcon(boss)) or "Interface\\TargetingFrame\\UI-TargetingFrame-Skull") end
        end
        local faded=not kill and (spare or not Required(boss))
        b.portrait:SetDesaturated((kill or faded) and true or false)
        b.icon:SetDesaturated((kill or faded) and true or false)
        b:SetAlpha(faded and 0.4 or 1)
        b.veil:SetShown(kill and not boss.trash and true or false)
        b.check:SetShown(kill and not boss.trash and true or false)
        b.glow:SetShown(isNext and true or false)
        if A.PaintRealBadge then A.PaintRealBadge(b,b,area,boss,14) end
        b:Show()
    end
    if run and not A.db.trackerCollapsed then
        local kills={}
        for _,kill in ipairs(run.bosses or {}) do if kill.key then kills[kill.key]=kill end end
        if wings and not wing then
            AddLabel("|cffffd24a"..L["Which wing are you running? Pick it above."].."|r",nil)
        else
            local list=MeterBosses(area,wing)
            if #list>0 then
                -- Dire Maul North tribute: Gordok down with a guard alive, or planned from your
                -- last North runs while no guard has died yet.
                local tribute=false
                if area.id=="dm" and wing and wing.key=="north" then
                    local guardDead,guardAlive=false,false
                    for _,id in ipairs(GORDOK_GUARDS) do if kills["npc:"..id] then guardDead=true else guardAlive=true end end
                    if kills["npc:"..GORDOK] then tribute=guardAlive
                    elseif not guardDead then
                        if t.tributeRun~=run then t.tributeRun,t.tributeHabit=run,TributeHabit(run) end
                        tribute=t.tributeHabit
                    end
                end
                local function Counts(boss) return Required(boss) and not (tribute and GUARD[boss.id]) end
                local killed,total,last=0,0,nil
                for _,boss in ipairs(list) do
                    if Counts(boss) then
                        total=total+1
                        local kill=kills["npc:"..boss.id]
                        if kill then killed=killed+1 last=math.max(last or 0,kill.at or 0) end
                    end
                end
                -- Next boss: the first one still up after the boss you killed last (in route
                -- order), so a boss you skipped stays behind you; none left after it, then the
                -- first one still up.
                local nextBoss,lastIndex,lastAt
                for i,boss in ipairs(list) do
                    local kill=Counts(boss) and kills["npc:"..boss.id]
                    if kill and (not lastAt or (kill.at or 0)>=lastAt) then lastIndex,lastAt=i,kill.at or 0 end
                end
                for i=(lastIndex or 0)+1,#list do
                    local boss=list[i]
                    if Counts(boss) and not kills["npc:"..boss.id] then nextBoss=boss break end
                end
                if not nextBoss then
                    for _,boss in ipairs(list) do
                        if Counts(boss) and not kills["npc:"..boss.id] then nextBoss=boss break end
                    end
                end
                -- One line: count on the left, the next boss (or the clear time) on the right.
                local right
                if total>0 and killed>=total then right=A.C.green..L["Cleared"].." "..A.StatsDuration(last or 0).."|r"
                elseif nextBoss then right="|cffffd24a"..(A.BossName and A.BossName(nextBoss) or nextBoss.name).."|r" end
                local count=(killed>=total and total>0 and A.C.green or "|cffffd24a")..killed.."/"..total.."|r"
                if AddLabel((tribute and L["Tribute run"] or L["Bosses"]).."  "..count,"trackerBossesHidden",right) then
                    -- The bosses that count first (in route order), then the faded ones.
                    local entries={}
                    for pass=1,2 do
                        for _,boss in ipairs(list) do
                            if Counts(boss)==(pass==1) then entries[#entries+1]={boss,kills["npc:"..boss.id],boss==nextBoss,tribute and GUARD[boss.id]} end
                        end
                    end
                    -- Then the chests you opened (the Gordok Tribute) and the trash, when they gave
                    -- rare or epic loot: hover them for it.
                    for _,boss in ipairs(area.bosses or {}) do
                        local kill=type(boss.id)=="number" and A.OBJECT_ICONS and A.OBJECT_ICONS[boss.id] and kills["npc:"..boss.id]
                        if kill and #RareDrops(run,"npc:"..boss.id)>0 then entries[#entries+1]={boss,kill,false,false} end
                    end
                    if #TrashGear(run)>0 then entries[#entries+1]={TRASH,true,false,false} end
                    -- Two rows a page. The page follows the next boss (or your last kill once
                    -- cleared); the arrows flip pages until the next boss changes.
                    local perPage=COLS*BOSS_ROWS
                    local pages=math.max(1,math.ceil(#entries/perPage))
                    local focusIndex,focusKey
                    for i,e in ipairs(entries) do
                        if e[3] then focusIndex,focusKey=i,"next:"..e[1].id break end
                    end
                    if not focusIndex then
                        local at
                        for i,e in ipairs(entries) do
                            local kill=type(e[2])=="table" and e[2]
                            if kill and e[1]~=TRASH and (not at or (kill.at or 0)>=at) then focusIndex,at=i,kill.at or 0 end
                        end
                        focusKey="done:"..(focusIndex or 0)
                    end
                    local pageKey=tostring(run)..":"..area.id..":"..tostring(wing and wing.key)..":"..focusKey
                    if t.bossPageKey~=pageKey then
                        t.bossPageKey=pageKey
                        t.bossPage=math.ceil((focusIndex or 1)/perPage)
                    end
                    t.bossPage=math.min(math.max(1,t.bossPage or 1),pages)
                    t.bossPages=pages
                    for i=(t.bossPage-1)*perPage+1,math.min(#entries,t.bossPage*perPage) do
                        local e=entries[i]
                        AddBoss(e[1],e[2],e[3],e[4])
                    end
                    local rows=math.ceil(bosses/COLS)
                    y=y-rows*(SIZE+GAP)-6
                    if pages>1 then
                        local pager=t.bossPager
                        if not pager then
                            pager=CreateFrame("Frame",nil,t.child)
                            pager:SetSize(WIDTH-20,16)
                            local function Arrow(dir)
                                local b=CreateFrame("Button",nil,pager)
                                b:SetSize(16,16)
                                local tex=dir<0 and "Interface\\Buttons\\UI-SpellbookIcon-PrevPage-" or "Interface\\Buttons\\UI-SpellbookIcon-NextPage-"
                                b:SetNormalTexture(tex.."Up")
                                b:SetPushedTexture(tex.."Down")
                                b:SetDisabledTexture(tex.."Disabled")
                                b:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight","ADD")
                                b:SetScript("OnClick",function()
                                    t.bossPage=math.min(math.max(1,(t.bossPage or 1)+dir),t.bossPages or 1)
                                    A.RefreshTracker()
                                end)
                                return b
                            end
                            pager.text=pager:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
                            pager.text:SetPoint("CENTER",pager,"CENTER",0,0)
                            pager.prev=Arrow(-1)
                            pager.prev:SetPoint("RIGHT",pager.text,"LEFT",-4,0)
                            pager.next=Arrow(1)
                            pager.next:SetPoint("LEFT",pager.text,"RIGHT",4,0)
                            t.bossPager=pager
                        end
                        pager:ClearAllPoints()
                        pager:SetPoint("TOPLEFT",t.child,"TOPLEFT",0,y+2)
                        pager.text:SetText(t.bossPage.."/"..pages)
                        pager.prev:SetEnabled(t.bossPage>1)
                        pager.next:SetEnabled(t.bossPage<pages)
                        pager:Show()
                        y=y-18
                        pagerShown=true
                    end
                end
            end
        end
    end
    -- Inside the dungeon, a quest whose objectives are all done (ready to turn in, outside)
    -- has nothing left to do here, so the run's tracker leaves it out.
    local function Finished(id) return run~=nil and A.QuestReady(id) end
    local function HasQuests()
        for _,q in ipairs(area.quests or {}) do
            if A.Eligible(q) and not q.inlineOnly and not q.repeatable then
                if not A.QuestDone(q.id) and not Finished(q.id) then return true end
                for _,follow in ipairs(q.followups or {}) do
                    if A.Eligible(follow) and not follow.repeatable and A.FollowupRequired(follow,area) and not A.QuestDone(follow.id) and not Finished(follow.id) then return true end
                end
            end
        end
        return false
    end
    local hasQuests=run==nil or HasQuests()
    local questLabel=run~=nil and hasQuests and not A.db.trackerCollapsed
    local questsOpen=hasQuests
    if questLabel then questsOpen=AddLabel(L["Quests"],"trackerQuestsHidden") end
    local function AddRow(q,isStep,key,expandable,indent,parent)
        count=count+1
        local row=t.rows[count]
        if not row then row=CreateRow(t.child) t.rows[count]=row end
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT",t.child,"TOPLEFT",indent and 14 or 0,y)
        row:SetWidth(WIDTH-20-(indent and 14 or 0))
        local status,color
        if isStep then status,color=A.PrereqState(q) else status,color=A.QuestStatus(q) end
        row.status:SetText(color..A.StatusText(status,true).."|r")
        local statusWidth=math.min(90,math.ceil(row.status:GetStringWidth())+8)
        row.name:SetWidth(WIDTH-20-(indent and 14 or 0)-18-20-statusWidth)
        local nameColor=isStep and "|cffbdb6a6" or (status=="Turn in" and A.C.green or "|cfff1e9d2")
        row.name:SetText(nameColor..A.QuestName(q).."|r")
        -- Left marker: +/- for quests with prerequisite steps, otherwise a quest-state icon.
        row.toggle.key=key
        row.toggle:SetText(A.trackerExpanded[key] and "−" or "+")
        row.toggle:SetShown(expandable)
        row.icon:SetShown(not expandable and not isStep)
        if not expandable and not isStep then
            local turnIn=status=="Turn in"
            local inLog=status=="In log" or status=="Follow-up in log"
            row.icon:SetTexture((turnIn or inLog) and QUEST_ICON.active or QUEST_ICON.pickup)
            row.icon:SetDesaturated(inLog)
        end
        local target=q
        local nextStep
        if not isStep and not A.QuestInLog(q.id) and not A.QuestDone(q.id) then
            nextStep=A.PendingPrereq(q)
            target=nextStep or q
        end
        row.map.pin=target.map or (target.id and A.data.starts[tostring(target.id)])
        row.map.pinLabel=A.QuestName(target)
        row.map:SetEnabled(row.map.pin~=nil)
        row.map:SetAlpha(row.map.pin and 1 or 0.25)
        local nextText=""
        if nextStep and not A.trackerExpanded[key] then
            local stepState,stepColor=A.PrereqState(nextStep)
            nextText=L["Next"]..": "..A.QuestName(nextStep).." · "..stepColor..A.StatusText(stepState).."|r"
        elseif not isStep and (status=="Pick up" or status=="Accept inside" or status=="Loot inside") and q.giver and q.giver~="" then
            nextText=A.GiverLine(q.giver)
        end
        row.next:SetWidth(WIDTH-20-(indent and 14 or 0)-18-20)
        row.next:SetText(nextText)
        row.next:SetShown(nextText~="")
        row.next:ClearAllPoints()
        row.next:SetPoint("TOPLEFT",row.name,"BOTTOMLEFT",0,-1)
        local height=math.max(18,row.name:GetStringHeight()+4)+(nextText~="" and (row.next:GetStringHeight()+2) or 0)
        row:SetHeight(height)
        row:SetScript("OnClick",function(_,button)
            if button=="RightButton" then
                if row.map.pin then A.ShowMap(row.map.pin,row.map.pinLabel) end
            else OpenInGuide(area,parent or q) end
        end)
        row:SetScript("OnEnter",function(self)
            GameTooltip:SetOwner(self,"ANCHOR_LEFT")
            GameTooltip:SetText(A.QuestName(q))
            if q.objective and q.objective~="" then GameTooltip:AddLine(A.QuestObjective(q),1,1,1,true) end
            if q.giver and q.giver~="" then GameTooltip:AddLine(L["Starts"]..": "..A.GiverLine(q.giver),0.8,0.8,0.8,true) end
            GameTooltip:AddLine(L["Left-click: open in guide · Right-click: map pin"],0.6,0.8,1,true)
            GameTooltip:Show()
        end)
        row:Show()
        y=y-height-4
    end
    if not A.db.trackerCollapsed and questsOpen then
        for _,q in ipairs(area.quests or {}) do
            -- Repeatable turn-ins (Librams, A Broken Trap, the Ogre Suit…) never end, so they stay out.
            if A.Eligible(q) and not q.inlineOnly and not q.repeatable then
                local steps={}
                for _,step in ipairs(A.AllPrereqs(q)) do if A.Eligible(step) and not A.PrereqDone(step) then table.insert(steps,step) end end
                local key=area.id..":"..q.id
                if not A.QuestDone(q.id) and not Finished(q.id) then
                    AddRow(q,false,key,#steps>0,false)
                    if A.trackerExpanded[key] then
                        for i,step in ipairs(steps) do AddRow(step,true,key..":"..i,false,true,q) end
                    end
                end
                for i,follow in ipairs(q.followups or {}) do
                    if A.Eligible(follow) and not follow.repeatable and A.FollowupRequired(follow,area) and not A.QuestDone(follow.id) and not Finished(follow.id) then AddRow(follow,false,key..":follow:"..i,false,true) end
                end
            end
        end
    end
    for i=count+1,#t.rows do t.rows[i]:Hide() end
    for i=labels+1,#t.labels do t.labels[i]:Hide() end
    for i=bosses+1,#t.bossRows do t.bossRows[i]:Hide() end
    if t.bossPager and not pagerShown then t.bossPager:Hide() end
    t.empty:ClearAllPoints()
    t.empty:SetPoint("TOPLEFT",t.child,"TOPLEFT",2,y-2)
    local noQuests=run==nil and count==0 and not A.db.trackerCollapsed
    t.empty:SetShown(noQuests)
    if noQuests then y=y-18 end
    t.child:SetHeight(math.max(18,-y))
    local body=A.db.trackerCollapsed and 0 or math.max(22,-y)
    t:SetHeight(math.min(top+body+8,math.max(60,math.min(480,UIParent:GetHeight()*0.6/(t:GetScale() or 1)))))
    t.scroll:SetShown(not A.db.trackerCollapsed)
    t:Show()
    t.scroll:UpdateScrollChildRect()
    t.scroll:SetVerticalScroll(math.min(t.scroll:GetVerticalScroll(),math.max(0,t.scroll:GetVerticalScrollRange())))
end

A.TRACKER_SCALE_STEPS={0.6,0.7,0.8,0.9,1,1.1,1.2}
function A.ClampTrackerScale(scale)
    return math.max(0.6,math.min(tonumber(scale) or 1,1.2))
end
function A.SetTrackerScale(value)
    value=A.ClampTrackerScale(value)
    A.db.trackerScale=value
    local t=A.tracker
    if not t then return end
    local old=t:GetScale() or 1
    t:SetScale(value)
    -- Positions are stored in the tracker's own scale; keep its top-left corner in place.
    if type(A.db.trackerX)=="number" and type(A.db.trackerY)=="number" then
        A.db.trackerX=A.db.trackerX*old/value A.db.trackerY=A.db.trackerY*old/value
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",A.db.trackerX,A.db.trackerY)
    end
    A.RefreshTracker()
end

function A.CreateTracker()
    local t=CreateFrame("Frame","ForeverDungeonScoutTracker",UIParent,"BackdropTemplate")
    A.tracker=t
    t:SetSize(WIDTH,120)
    t:SetScale(A.ClampTrackerScale(A.db.trackerScale))
    t:SetFrameStrata("MEDIUM")
    t:SetClampedToScreen(true)
    t:SetMovable(true)
    if type(A.db.trackerX)=="number" and type(A.db.trackerY)=="number" then
        t:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",A.db.trackerX,A.db.trackerY)
    else t:SetPoint("TOPRIGHT",UIParent,"RIGHT",-60,200) end
    t:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1})
    t.rows={}
    t.headerBg=t:CreateTexture(nil,"BACKGROUND",nil,1)
    t.headerBg:SetPoint("TOPLEFT",t,"TOPLEFT",1,-1)
    t.headerBg:SetPoint("TOPRIGHT",t,"TOPRIGHT",-1,-1)
    t.headerBg:SetHeight(24)
    t.headerBg:SetColorTexture(0.35,0.26,0.10,0.35)
    local drag=CreateFrame("Frame",nil,t)
    drag:SetPoint("TOPLEFT",t,"TOPLEFT",22,-2)
    drag:SetPoint("TOPRIGHT",t,"TOPRIGHT",-22,-2)
    drag:SetHeight(22)
    drag:EnableMouse(true)
    drag:RegisterForDrag("LeftButton")
    drag:SetScript("OnDragStart",function() if not A.db.trackerLocked then t.dragged=true t:StartMoving() end end)
    drag:SetScript("OnMouseUp",function(_,button)
        if t.dragged then t.dragged=nil return end
        -- A click on the title shows the wing tabs, to change the wing by hand.
        if button=="LeftButton" and t.run and A.bossWings[t.run.area] then t.showTabs=not t.showTabs A.RefreshTracker() end
    end)
    drag:SetScript("OnDragStop",function()
        t:StopMovingOrSizing()
        A.db.trackerX=t:GetLeft() A.db.trackerY=t:GetTop()
        -- Re-anchor by the top-left corner so collapsing only shrinks the frame downward.
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",A.db.trackerX,A.db.trackerY)
    end)
    drag:SetScript("OnHide",function() t:StopMovingOrSizing() end)
    t.drag=drag
    t.collapse=CreateFrame("Button",nil,t)
    t.collapse:SetSize(18,18)
    t.collapse:SetPoint("TOPLEFT",t,"TOPLEFT",4,-4)
    t.collapse.label=A.Text(t.collapse,"GameFontNormalLarge",0,1,18,"−","CENTER")
    t.collapse:SetScript("OnClick",function() A.db.trackerCollapsed=not A.db.trackerCollapsed A.RefreshTracker() end)
    t.title=A.Text(drag,"GameFontNormal",0,-5,200,"")
    t.title:SetWordWrap(false)
    t.progress=A.Text(drag,"GameFontHighlightSmall",0,-6,40,"","RIGHT")
    t.progress:ClearAllPoints()
    t.progress:SetPoint("TOPRIGHT",drag,"TOPRIGHT",-2,-6)
    local close=CreateFrame("Button",nil,t)
    close:SetSize(18,18)
    close:SetPoint("TOPRIGHT",t,"TOPRIGHT",-4,-4)
    close.label=A.Text(close,"GameFontNormal",0,-1,18,"×","CENTER")
    close.label:SetTextColor(0.75,0.7,0.6)
    close:SetScript("OnEnter",function(self) self.label:SetTextColor(1,0.3,0.25) GameTooltip:SetOwner(self,"ANCHOR_RIGHT") GameTooltip:SetText(L["Hide tracker"]) GameTooltip:Show() end)
    close:SetScript("OnLeave",function(self) self.label:SetTextColor(0.75,0.7,0.6) GameTooltip:Hide() end)
    close:SetScript("OnClick",function() A.db.trackerHidden=true t:Hide() GameTooltip:Hide() end)
    t.close=close
    t.bar=A.CreateProgressBar(t,WIDTH-12,2)
    t.bar:SetPoint("TOPLEFT",t,"TOPLEFT",6,-26)
    t.bar.label:Hide()
    t.scroll=CreateFrame("ScrollFrame",nil,t)
    t.scroll:EnableMouseWheel(true)
    t.scroll:SetScript("OnMouseWheel",function(self,delta)
        self:SetVerticalScroll(math.max(0,math.min(self:GetVerticalScrollRange(),self:GetVerticalScroll()-delta*32)))
    end)
    t.scroll:SetPoint("TOPLEFT",t,"TOPLEFT",10,-34)
    t.scroll:SetPoint("BOTTOMRIGHT",t,"BOTTOMRIGHT",-10,6)
    t.child=CreateFrame("Frame",nil,t.scroll)
    t.child:SetSize(WIDTH-20,1)
    t.scroll:SetScrollChild(t.child)
    t.empty=A.Text(t.child,"GameFontDisableSmall",2,-2,WIDTH-24,L["No unfinished quests for this dungeon."])
    t.labels,t.bossRows,t.lootRows={}, {}, {}
    -- Run meter: time in the dungeon and gold so far, under the header.
    local meter=CreateFrame("Frame",nil,t)
    meter:SetPoint("TOPLEFT",t,"TOPLEFT",10,-31)
    meter:SetPoint("TOPRIGHT",t,"TOPRIGHT",-10,-31)
    meter:SetHeight(18)
    meter:EnableMouse(true)
    meter.time=A.Text(meter,"GameFontHighlight",0,-2,145,"") -- time and gold and silver of the run
    meter.time:SetWordWrap(false)
    meter.gold=A.Text(meter,"GameFontHighlight",0,-2,135,"","RIGHT") -- gold per hour, reputation and Reals
    meter.gold:ClearAllPoints()
    meter.gold:SetPoint("TOPRIGHT",meter,"TOPRIGHT",0,-2)
    meter.gold:SetWordWrap(false)
    -- Second line, right-aligned: what does not fit next to the time (gold/h, rep, Reals).
    meter.gold2=A.Text(meter,"GameFontHighlight",0,-16,280,"","RIGHT")
    meter.gold2:ClearAllPoints()
    meter.gold2:SetPoint("TOPRIGHT",meter,"TOPRIGHT",0,-16)
    meter.gold2:SetWordWrap(false)
    meter.measure=meter:CreateFontString(nil,"OVERLAY","GameFontHighlight")
    meter.measure:Hide()
    meter:SetScript("OnEnter",function(self)
        local run=t.run
        if not run then return end
        GameTooltip:SetOwner(self,"ANCHOR_LEFT")
        GameTooltip:SetText(t.away and A.AreaName(t.away) or L["This run"])
        GameTooltip:AddDoubleLine(L["Time in the dungeon"],A.StatsDuration(A.RunSeconds(run)),1,1,1,1,1,1)
        GameTooltip:AddDoubleLine(L["Coin looted"],A.StatsMoney(run.money or 0),1,1,1,1,1,1)
        local loot,parts=A.RunLootValue(run)
        GameTooltip:AddDoubleLine(L["Loot value"],A.StatsMoney(loot),1,1,1,1,1,1)
        if parts.ah>0 then GameTooltip:AddDoubleLine("   "..L["at Auction House prices"],A.StatsMoney(parts.ah),0.75,0.75,0.75,0.75,0.75,0.75) end
        if parts.de>0 then GameTooltip:AddDoubleLine("   "..L["as disenchant shards"],A.StatsMoney(parts.de),0.75,0.75,0.75,0.75,0.75,0.75) end
        if parts.vendor>0 then GameTooltip:AddDoubleLine("   "..L["at vendor prices"],A.StatsMoney(parts.vendor),0.75,0.75,0.75,0.75,0.75,0.75) end
        GameTooltip:AddDoubleLine(L["Vendor value of the loot"],A.StatsMoney(A.RunVendor(run)),0.6,0.6,0.6,0.6,0.6,0.6)
        local used,limit,nextFree=A.StatsInstanceLimit()
        GameTooltip:AddDoubleLine(L["Instances this hour"],used.."/"..limit..(nextFree and ("  ·  "..L["next free in %s"]:format(A.StatsDuration(math.max(0,nextFree-(GetServerTime and GetServerTime() or time()))))) or ""),1,1,1,1,1,1)
        local reals=A.RunReals and A.RunReals(run) or 0
        if reals>0 then GameTooltip:AddDoubleLine(L["Reals"],reals,1,1,1,1,1,1) end
        if (run.xp or 0)>0 then GameTooltip:AddDoubleLine(XP or "XP",A.StatsNumber(run.xp),1,1,1,1,1,1) end
        local factions={}
        for faction,amount in pairs(run.rep or {}) do if type(amount)=="number" and amount~=0 then factions[#factions+1]=faction end end
        table.sort(factions)
        for _,faction in ipairs(factions) do GameTooltip:AddDoubleLine(faction,"+"..A.StatsNumber(run.rep[faction]),1,1,1,0.4,0.8,1) end
        if t.away then GameTooltip:AddLine(L["Click to show this run again."],0.6,0.8,1,true) end
        GameTooltip:AddLine(L["Right-click: new run"],0.6,0.8,1)
        GameTooltip:Show()
    end)
    meter:SetScript("OnLeave",function() GameTooltip:Hide() end)
    meter:SetScript("OnMouseUp",function(self,button)
        if button=="RightButton" then A.ShowMeterMenu(self) return end
        if t.away then A.trackerOverride=nil A.RefreshTracker() end
    end)
    meter.tabs={}
    meter:Hide()
    t.meter=meter
    local elapsed=0
    t:SetScript("OnUpdate",function(_,dt)
        elapsed=elapsed+dt
        if elapsed<1 then return end
        elapsed=0
        if not t.run then return end
        if t.run.standIn and A.StatsCurrent and A.StatsCurrent() and A.StatsCurrent().area==t.run.area then A.RefreshTracker() return end
        -- New loot (a boss's or a trash BoE) redraws the loot lines.
        local sig=0
        for _,entry in pairs(t.run.got or {}) do sig=sig+(entry.count or 1) end
        for _,drops in pairs(t.run.drops or {}) do for _,n in pairs(drops) do sig=sig+(n or 1) end end
        if t.lootSig~=sig then t.lootSig=sig A.RefreshTracker() return end
        if (t.bossCount or 0)~=#(t.run.bosses or {}) then t.bossCount=#(t.run.bosses or {}) A.RefreshTracker() return end
        -- Walked into a room of another wing (before any kill decided it).
        if t.wingSource~="kill" and t.wingSource~="pick" and A.bossWings[t.run.area] then
            local area=A.TrackerArea()
            local room=area and RoomWing(area)
            if room and room~=t.wing then A.RefreshTracker() return end
        end
        A.UpdateTrackerMeter()
    end)
    t:Hide()
end

-- Gold and silver only (copper rounded off): the meter is read at a glance.
local GOLD_ICON="|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t"
local SILVER_ICON="|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:2:0|t"
local function GoldSilver(copper)
    copper=math.max(0,math.floor(tonumber(copper) or 0))
    local g,s=math.floor(copper/10000),math.floor(copper/100)%100
    if g>0 then return (BreakUpLargeNumbers and BreakUpLargeNumbers(g) or g)..GOLD_ICON.." "..s..SILVER_ICON end
    return s..SILVER_ICON
end
local ROW=19 -- height of one meter row (16 px icons in a 14 pt line)
local SEP=" |cff666666|||r "  -- a gray | between the meter's parts
local MIN_RATE_TIME=60 -- seconds in the dungeon before gold per hour is shown (it jumps around before)

-- Run meter: gold and silver of the run (coin plus vendor value of the loot), gold per hour
-- the reputation and the Reals gained this run, after the time in the dungeon. The rep per
-- faction is in its tooltip.
function A.UpdateTrackerMeter()
    local t=A.tracker
    local run=t and t.run
    if not run then return end
    t.bossCount=#(run.bosses or {})
    local value=(run.money or 0)+A.RunLootValue(run)
    local seconds=A.RunSeconds(run)
    -- Two rows. Top: the time, your instances this hour (key, used/5 coloured, gray countdown
    -- to the next free one) and the rep of the run. Bottom: the gold, gold/h and the Reals.
    local used,limit,nextFree=A.StatsInstanceLimit()
    local color=used>=limit and "|cffff5555" or used>=limit-1 and "|cffffd24a" or "|cff55dd55"
    local inst="|TInterface\\Icons\\INV_Misc_Key_14:14:14:0:0:64:64:5:59:5:59|t"..color..used.."/"..limit.."|r"
    if nextFree then inst=inst.." |cff999999"..A.StatsDuration(math.max(0,nextFree-(GetServerTime and GetServerTime() or time()))).."|r" end
    local top={"|TInterface\\Icons\\INV_Misc_PocketWatch_01:13:13:0:0:64:64:5:59:5:59|t "..A.StatsDuration(seconds),inst}
    local rep=0
    for _,amount in pairs(run.rep or {}) do if type(amount)=="number" then rep=rep+amount end end
    if rep>0 then top[#top+1]="|cff66ccff+"..A.StatsNumber(rep).." "..L["rep"].."|r" end
    local line1=table.concat(top,SEP)
    -- Showing another dungeon: the line is your run's, and a click goes back to it.
    if t.away then line1="|cffffd24a<|r "..line1 end
    local bottom={GoldSilver(value)}
    if seconds>=MIN_RATE_TIME then
        local rate=math.floor(value/seconds*3600/10000)
        bottom[#bottom+1]="|cffffd24a"..(BreakUpLargeNumbers and BreakUpLargeNumbers(rate) or rate)..GOLD_ICON.."/h|r"
    end
    local reals=A.RunReals and A.RunReals(run) or 0
    if reals>0 then bottom[#bottom+1]="|T"..(A.REAL_ICON or 133799)..":14:14:0:0:64:64:5:59:5:59|t "..reals end
    local m=t.meter
    local width=m:GetWidth()
    if not width or width<50 then width=WIDTH-20 end
    m.time:SetWidth(width)
    m.time:SetText(line1)
    m.gold:SetText("")
    -- The second row sits a full row (icons included) below the first.
    m.gold2:ClearAllPoints()
    m.gold2:SetPoint("TOPLEFT",m,"TOPLEFT",0,-2-ROW)
    m.gold2:SetWidth(width)
    m.gold2:SetJustifyH("LEFT")
    m.gold2:SetText(table.concat(bottom,SEP))
    local lines=2
    if lines~=m.lines then
        m.lines=lines
        m:SetHeight(lines==2 and 18+ROW or 18)
        if not t.refreshing then t.refreshing=true A.RefreshTracker() t.refreshing=nil end
    end
end

-- "Track this dungeon?" when you walk into a dungeon. Track shows the run meter (and the
-- tracker) for this visit; "Don't ask again" makes the answer stick (Options › Quest tracker).
local function Answer(ok,remember)
    local area=CurrentArea()
    if area then
        A.meterSession=A.meterSession or {}
        A.meterSession[area.id]=ok
        local run=MeterRun(area)
        if run then run.meterOK=ok end
    end
    if remember then
        if ok then A.db.trackerAsk=false else A.db.trackerMeter=false end
    end
    if ok then A.db.trackerHidden=false end
    if A.trackerPrompt then A.trackerPrompt:Hide() end
    A.RefreshTracker()
end
local function Prompt(area)
    local p=A.trackerPrompt
    if not p then
        p=CreateFrame("Frame","ForeverDungeonScoutTrackPrompt",UIParent,"BackdropTemplate")
        p:SetSize(300,112)
        p:SetFrameStrata("DIALOG")
        p:SetClampedToScreen(true)
        p:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1})
        p:SetBackdropColor(0.04,0.04,0.04,0.92)
        p:SetBackdropBorderColor(0.80,0.64,0.30,0.9)
        p.icon=p:CreateTexture(nil,"ARTWORK")
        p.icon:SetSize(30,30)
        p.icon:SetPoint("TOPLEFT",p,"TOPLEFT",10,-10)
        p.icon:SetTexture(A.logoPath or "Interface\\Icons\\INV_Misc_Book_09")
        p.title=p:CreateFontString(nil,"OVERLAY","GameFontNormalLarge")
        p.title:SetPoint("TOPLEFT",p.icon,"TOPRIGHT",8,-1)
        p.title:SetPoint("RIGHT",p,"RIGHT",-10,0)
        p.title:SetJustifyH("LEFT")
        p.title:SetWordWrap(false)
        p.body=p:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
        p.body:SetPoint("TOPLEFT",p.title,"BOTTOMLEFT",0,-3)
        p.body:SetPoint("RIGHT",p,"RIGHT",-10,0)
        p.body:SetJustifyH("LEFT")
        p.body:SetText(L["Bosses, time and gold of this run on your screen."])
        p.yes=CreateFrame("Button",nil,p,"UIPanelButtonTemplate")
        p.yes:SetSize(120,22)
        p.yes:SetPoint("BOTTOMLEFT",p,"BOTTOMLEFT",12,30)
        p.yes:SetText(L["Track"])
        p.no=CreateFrame("Button",nil,p,"UIPanelButtonTemplate")
        p.no:SetSize(120,22)
        p.no:SetPoint("BOTTOMRIGHT",p,"BOTTOMRIGHT",-12,30)
        p.no:SetText(L["Not now"])
        p.never=CreateFrame("CheckButton",nil,p,"UICheckButtonTemplate")
        p.never:SetSize(22,22)
        p.never:SetPoint("BOTTOMLEFT",p,"BOTTOMLEFT",10,5)
        p.neverText=p:CreateFontString(nil,"OVERLAY","GameFontDisableSmall")
        p.neverText:SetPoint("LEFT",p.never,"RIGHT",2,0)
        p.neverText:SetText(L["Don't ask again"])
        p.yes:SetScript("OnClick",function() Answer(true,p.never:GetChecked()) end)
        p.no:SetScript("OnClick",function() Answer(false,p.never:GetChecked()) end)
        A.trackerPrompt=p
    end
    p.never:SetChecked(false)
    p.title:SetText(L["Track %s?"]:format(A.AreaName(area)))
    p:ClearAllPoints()
    local t=A.tracker
    if type(A.db.trackerX)=="number" and type(A.db.trackerY)=="number" then
        local scale=(t and t:GetScale() or 1)/(p:GetScale() or 1)
        p:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",A.db.trackerX*scale,A.db.trackerY*scale)
    else p:SetPoint("TOPRIGHT",UIParent,"RIGHT",-60,200) end
    p:Show()
end
do
    local watch=CreateFrame("Frame")
    watch:RegisterEvent("PLAYER_ENTERING_WORLD")
    watch:RegisterEvent("ZONE_CHANGED_NEW_AREA")
    local function Check()
        if not (A.db and A.data) then return end
        local area=CurrentArea()
        if not area then
            if A.trackerPrompt then A.trackerPrompt:Hide() end
            A.RefreshTracker()
            return
        end
        if A.db.trackerAsk~=false and Decision(area)==nil then Prompt(area) end
        A.RefreshTracker()
    end
    -- The dungeon is known a moment after the loading screen (Maps sets it on the same events).
    watch:SetScript("OnEvent",function() if C_Timer and C_Timer.After then C_Timer.After(1.5,Check) else Check() end end)
end

-- /fds demo: the run meter with a made-up Dire Maul North tribute run (portraits and
-- loot), to see how it looks without being in a dungeon. Again to turn it off. Nothing of
-- it is saved to your stats.
function A.TrackerDemo()
    if A.trackerDemo then
        A.trackerDemo=nil
        A.RefreshTracker()
        A.Say(L["Run meter preview off."])
        return
    end
    local me=UnitName and UnitName("player") or "You"
    local run={
        area="dm",active=581,money=2242,trackerWing="north",trackerWingAt=0,
        bosses={{key="npc:11501",at=492},{key="npc:179564",at=541}},
        drops={["npc:11501"]={[18520]=1,[18526]=1},["npc:179564"]={[18499]=1,[18528]=1,[18482]=1}},
        got={[18520]={count=1,q=3,price=71978},[18526]={count=1,q=3,price=18000},[18499]={count=1,q=3,price=35098},
             [18528]={count=1,q=3,price=19638},[18482]={count=1,q=3,price=20000},[811]={count=1,q=4,price=40000}},
    }
    A.trackerDemo={area="dm",run=run}
    A.db.trackerHidden=false
    for id in pairs(run.got) do if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID,id) end end
    A.RefreshTracker()
    -- Item names and icons arrive a moment later the first time.
    if C_Timer and C_Timer.After then C_Timer.After(1,function() if A.trackerDemo then A.RefreshTracker() end end) end
    A.Say(L["Run meter preview: a made-up tribute run. /fds demo again to turn it off."])
end

local TRACKER_KEYS={"Bosses","Quests","This run","Time in the dungeon","Coin looted","Vendor value of the loot","Reals","Run meter","Shows time, gold and bosses of your dungeon run at the top of the tracker while you are inside.","Next","Next boss","Cleared","Tribute run","Killed at %s","Not killed yet","No loot recorded.","Which wing are you running? Pick it above.","Click if this is the wing you are running. A boss kill switches it by itself.","Leave alive","Click to show this run again.","Won by","Click: show on the map","Trash","No rare loot.","Run meter preview off.","Run meter preview: a made-up tribute run. /fds demo again to turn it off.","Track %s?","Bosses, time and gold of this run on your screen.","Track","Not now","Don't ask again","Ask before tracking a dungeon","When you enter a dungeon, asks whether to show the run meter. Off: it shows by itself.","East","West","North","Living","Undead","Graveyard","Library","Armory","Cathedral"}
for locale,t in pairs({
    deDE={"Bosse","Quests","Dieser Lauf","Zeit im Dungeon","Gefundenes Gold","Händlerwert der Beute","Reals","Lauf-Anzeige","Zeigt im Dungeon oben im Tracker Zeit, Gold und Bosse des aktuellen Laufs.","Nächster","Nächster Boss","Geschafft","Tribut-Lauf","Getötet nach %s","Noch nicht getötet","Keine Beute erfasst.","Welchen Flügel spielst du? Wähle ihn oben.","Klicke, wenn du diesen Flügel spielst. Ein Bosskill wechselt von selbst.","Am Leben lassen","Klicken, um diesen Lauf wieder anzuzeigen.","Gewonnen von","Klick: auf der Karte zeigen","Trash","Keine seltene Beute.","Vorschau der Lauf-Anzeige aus.","Vorschau der Lauf-Anzeige: ein erfundener Tribut-Lauf. /fds demo nochmal zum Ausschalten.","%s verfolgen?","Bosse, Zeit und Gold dieses Laufs auf dem Bildschirm.","Verfolgen","Nicht jetzt","Nicht mehr fragen","Vor dem Verfolgen fragen","Fragt beim Betreten eines Dungeons, ob die Lauf-Anzeige erscheinen soll. Aus: sie erscheint von selbst.","Ost","West","Nord","Lebend","Untot","Friedhof","Bibliothek","Waffenkammer","Kathedrale"},
    frFR={"Boss","Quêtes","Cette course","Temps dans le donjon","Pièces ramassées","Valeur marchande du butin","Reals","Compteur de course","Affiche en haut du suivi le temps, l’or et les boss de la course en cours dans le donjon.","Suivant","Boss suivant","Terminé","Course du tribut","Tué à %s","Pas encore tué","Aucun butin noté.","Quelle aile faites-vous ? Choisissez-la ci-dessus.","Cliquez si c’est l’aile que vous faites. Un boss tué la change tout seul.","Laisser en vie","Cliquez pour réafficher cette course.","Gagné par","Clic : voir sur la carte","Trash","Aucun butin rare.","Aperçu du compteur désactivé.","Aperçu du compteur : une course du tribut inventée. /fds demo à nouveau pour l’arrêter.","Suivre %s ?","Boss, temps et or de cette course à l’écran.","Suivre","Pas maintenant","Ne plus demander","Demander avant de suivre un donjon","À l’entrée d’un donjon, demande s’il faut afficher le compteur. Désactivé : il s’affiche tout seul.","Est","Ouest","Nord","Vivante","Morte-vivante","Cimetière","Bibliothèque","Armurerie","Cathédrale"},
    esES={"Jefes","Misiones","Esta partida","Tiempo en la mazmorra","Monedas recogidas","Valor de venta del botín","Reals","Medidor de partida","Muestra arriba del seguimiento el tiempo, el oro y los jefes de la partida en la mazmorra.","Siguiente","Siguiente jefe","Completada","Tributo","Muerto a los %s","Aún vivo","Sin botín registrado.","¿Qué ala estás haciendo? Elígela arriba.","Pulsa si es el ala que estás haciendo. Matar un jefe la cambia sola.","Dejar vivo","Pulsa para volver a mostrar esta partida.","Ganado por","Clic: ver en el mapa","Basura","Sin botín raro.","Vista previa del medidor desactivada.","Vista previa del medidor: una partida de tributo inventada. /fds demo otra vez para quitarla.","¿Seguir %s?","Jefes, tiempo y oro de esta partida en pantalla.","Seguir","Ahora no","No volver a preguntar","Preguntar antes de seguir una mazmorra","Al entrar en una mazmorra pregunta si mostrar el medidor. Desactivado: aparece solo.","Este","Oeste","Norte","Viva","No-muerta","Cementerio","Biblioteca","Armería","Catedral"},
    itIT={"Boss","Missioni","Questa run","Tempo nella spedizione","Monete raccolte","Valore di vendita del bottino","Reals","Contatore run","Mostra in cima al tracciatore tempo, oro e boss della run nella spedizione.","Prossimo","Prossimo boss","Completata","Tributo","Ucciso a %s","Non ancora ucciso","Nessun bottino registrato.","Quale ala stai facendo? Sceglila sopra.","Clicca se è l’ala che stai facendo. Un boss ucciso la cambia da solo.","Lasciare vivo","Clicca per mostrare di nuovo questa run.","Vinto da","Clic: mostra sulla mappa","Trash","Nessun bottino raro.","Anteprima del contatore disattivata.","Anteprima del contatore: una run del tributo inventata. /fds demo di nuovo per spegnerla.","Seguire %s?","Boss, tempo e oro di questa run sullo schermo.","Segui","Non ora","Non chiedere più","Chiedi prima di seguire una spedizione","Entrando in una spedizione chiede se mostrare il contatore. Spento: appare da solo.","Est","Ovest","Nord","Viva","Non morta","Cimitero","Biblioteca","Armeria","Cattedrale"},
    ptBR={"Chefes","Missões","Esta corrida","Tempo na masmorra","Moedas saqueadas","Valor de venda do saque","Reals","Medidor da corrida","Mostra no topo do rastreador o tempo, o ouro e os chefes da corrida na masmorra.","Próximo","Próximo chefe","Concluída","Tributo","Morto em %s","Ainda vivo","Nenhum saque registrado.","Que ala você está fazendo? Escolha acima.","Clique se esta é a ala que você está fazendo. Matar um chefe troca sozinho.","Deixar vivo","Clique para mostrar esta corrida de novo.","Ganho por","Clique: ver no mapa","Lixo","Nenhum saque raro.","Prévia do medidor desligada.","Prévia do medidor: uma corrida de tributo inventada. /fds demo de novo para desligar.","Acompanhar %s?","Chefes, tempo e ouro desta corrida na tela.","Acompanhar","Agora não","Não perguntar de novo","Perguntar antes de acompanhar","Ao entrar numa masmorra, pergunta se mostra o medidor. Desligado: aparece sozinho.","Leste","Oeste","Norte","Viva","Morta-viva","Cemitério","Biblioteca","Arsenal","Catedral"},
    ruRU={"Боссы","Задания","Этот забег","Время в подземелье","Собрано монет","Цена добычи у торговца","Реалы","Счётчик забега","Показывает вверху списка время, золото и боссов текущего забега в подземелье.","Далее","Следующий босс","Пройдено","Забег за данью","Убит на %s","Ещё жив","Добыча не записана.","Какое крыло вы проходите? Выберите выше.","Нажмите, если вы проходите это крыло. Убийство босса переключит само.","Не убивать","Нажмите, чтобы снова показать этот забег.","Выиграл","Щелчок: показать на карте","Мусор","Нет редкой добычи.","Предпросмотр счётчика выключен.","Предпросмотр счётчика: вымышленный забег за данью. /fds demo ещё раз, чтобы выключить.","Отслеживать %s?","Боссы, время и золото этого забега на экране.","Отслеживать","Не сейчас","Больше не спрашивать","Спрашивать перед отслеживанием","При входе в подземелье спрашивает, показывать ли счётчик. Выкл.: показывается сам.","Восток","Запад","Север","Живые","Нежить","Кладбище","Библиотека","Оружейная","Собор"},
    koKR={"우두머리","퀘스트","이번 런","던전 시간","획득한 골드","전리품 상점 가치","Reals","런 미터","던전 안에서 추적기 위쪽에 이번 런의 시간, 골드, 우두머리를 보여줍니다.","다음","다음 우두머리","완료","공물 런","%s에 처치","아직 처치 안 함","기록된 전리품 없음.","어느 구역을 진행하나요? 위에서 고르세요.","진행 중인 구역이면 클릭하세요. 우두머리를 처치하면 자동으로 바뀝니다.","살려 두기","클릭하면 이번 런을 다시 표시합니다.","획득:","클릭: 지도에서 보기","일반 몹","희귀 전리품 없음.","런 미터 미리보기 꺼짐.","런 미터 미리보기: 가상의 공물 런. 끄려면 /fds demo를 다시 입력하세요.","%s 추적할까요?","이번 런의 우두머리, 시간, 골드를 화면에 표시합니다.","추적","나중에","다시 묻지 않기","던전 추적 전에 묻기","던전에 들어가면 런 미터를 표시할지 묻습니다. 끄면 자동으로 표시됩니다.","동쪽","서쪽","북쪽","산 자","언데드","묘지","도서관","무기고","대성당"},
    zhCN={"首领","任务","本次","副本内时间","拾取金币","战利品商店价值","Reals","副本计时","在副本中于追踪器顶部显示本次的时间、金币和首领。","下一个","下一个首领","已通关","贡品","%s 击杀","尚未击杀","没有记录战利品。","你在打哪个区域？在上方选择。","如果这是你在打的区域请点击。击杀首领会自动切换。","留活口","点击重新显示本次。","获得者","点击：在地图上显示","小怪","没有稀有战利品。","副本计时预览已关闭。","副本计时预览：虚构的贡品流程。再次输入 /fds demo 关闭。","追踪%s？","在屏幕上显示本次的首领、时间和金币。","追踪","暂不","不再询问","追踪副本前询问","进入副本时询问是否显示副本计时。关闭：自动显示。","东","西","北","活人区","亡灵区","墓地","图书馆","军械库","大教堂"},
    zhTW={"首領","任務","本次","副本內時間","拾取金幣","戰利品商店價值","Reals","副本計時","在副本中於追蹤器頂部顯示本次的時間、金幣和首領。","下一個","下一個首領","已通關","貢品","%s 擊殺","尚未擊殺","沒有記錄戰利品。","你在打哪個區域？在上方選擇。","如果這是你在打的區域請點擊。擊殺首領會自動切換。","留活口","點擊重新顯示本次。","獲得者","點擊：在地圖上顯示","小怪","沒有稀有戰利品。","副本計時預覽已關閉。","副本計時預覽：虛構的貢品流程。再次輸入 /fds demo 關閉。","追蹤%s？","在螢幕上顯示本次的首領、時間和金幣。","追蹤","暫不","不再詢問","追蹤副本前詢問","進入副本時詢問是否顯示副本計時。關閉：自動顯示。","東","西","北","活人區","亡靈區","墓地","圖書館","軍械庫","大教堂"},
}) do
    A.locales[locale]=A.locales[locale] or {}
    for i,key in ipairs(TRACKER_KEYS) do
        -- "Next" already has its own translation (a quest's next step): keep it.
        if A.locales[locale][key]==nil then A.locales[locale][key]=t[i] end
    end
end

for locale,text in pairs({deDE="Ruf",frFR="réput.",esES="rep.",esMX="rep.",itIT="rep.",ptBR="rep.",ruRU="реп.",koKR="평판",zhCN="声望",zhTW="聲望"}) do
    A.locales[locale]=A.locales[locale] or {}
    if A.locales[locale]["rep"]==nil then A.locales[locale]["rep"]=text end
end

for key,texts in pairs({
    ["New run"]={deDE="Neuer Run",frFR="Nouvelle course",esES="Nueva partida",esMX="Nueva partida",itIT="Nuova run",ptBR="Nova corrida",ruRU="Новый забег",koKR="새 런",zhCN="新的一轮",zhTW="新的一輪"},
    ["New run started."]={deDE="Neuer Run gestartet.",frFR="Nouvelle course commencée.",esES="Nueva partida iniciada.",esMX="Nueva partida iniciada.",itIT="Nuova run iniziata.",ptBR="Nova corrida iniciada.",ruRU="Новый забег начат.",koKR="새 런을 시작했습니다.",zhCN="已开始新的一轮。",zhTW="已開始新的一輪。"},
    ["A new run can only start inside a dungeon."]={deDE="Ein neuer Run startet nur in einem Dungeon."},
    ["Start a new run?"]={deDE="Neuen Run starten?"},
    ["Run meter"]={deDE="Run-Anzeige"},
    ["Right-click: new run"]={deDE="Rechtsklick: neuer Run"},
    ["Hide the game's quest tracker here"]={deDE="Questverfolgung des Spiels hier ausblenden"},
    ["Loot value"]={deDE="Wert der Beute"},
    ["at Auction House prices"]={deDE="zu Auktionshauspreisen"},
    ["as disenchant shards"]={deDE="als Entzauberungs-Splitter"},
    ["at vendor prices"]={deDE="zu Händlerpreisen"},
    ["Instances this hour"]={deDE="Instanzen diese Stunde"},
    ["Instances"]={deDE="Instanzen"},
    ["next free in %s"]={deDE="nächste frei in %s"},
    ["Blues and purples at disenchant value"]={deDE="Blaue und lila Items als Entzauberungswert"},
    ["Items at Auction House prices"]={deDE="Items zu Auktionshauspreisen"},
}) do
    for locale,text in pairs(texts) do
        A.locales[locale]=A.locales[locale] or {}
        if A.locales[locale][key]==nil then A.locales[locale][key]=text end
    end
end
