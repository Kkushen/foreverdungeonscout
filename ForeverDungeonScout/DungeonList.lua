local _, A = ...
local L = A.L

-- Home page: every dungeon (or elite zone) as a journal instance card.
-- Three cards per row at the default window width (was 164x96, four per row).
A.CARD_WIDTH,A.CARD_HEIGHT,A.CARD_GAP=216,126,12

function A.AreaInSection(area)
    local section=A.frame and A.frame.section
    -- Quest chains (Tier 0.5) have their own Extras page and are never in the card lists.
    if area.kind=="chain" then return section=="t05" end
    return (area.kind=="outdoor")==(section=="elites")
end

-- The tab an area opens in.
function A.SectionForArea(area)
    if area.kind=="chain" then return "t05" end
    return area.kind=="outdoor" and "elites" or "dungeons"
end

function A.SelectArea(area)
    A.selected=area.id
    A.selectedQuest=nil
    A.selectedBoss=nil
    A.searchItem=nil
    A.view="quests"
    A.db.selected=A.selected
    if A.db.wanted[area.id] then A.db.trackerArea=area.id end
    if A.frame and A.frame.OpenAreaPage then A.frame:OpenAreaPage() else A.Refresh() end
end

function A.BaseXP(area)
    local total,known,unknown=0,0,0
    for _,q in ipairs(area.quests or {}) do
        if A.Eligible(q) then
            if type(q.baseXP)=="number" then total=total+q.baseXP known=known+1 else unknown=unknown+1 end
            for _,follow in ipairs(q.followups or {}) do
                if A.Eligible(follow) and A.FollowupRequired(follow,area) then
                    if type(follow.baseXP)=="number" then total=total+follow.baseXP known=known+1 else unknown=unknown+1 end
                end
            end
        end
    end
    return total,known,unknown
end

function A.FormatXP(value)
    return (BreakUpLargeNumbers and BreakUpLargeNumbers(value) or tostring(value))
end

-- Search: the first thing in the area that matches, as a short hint; "" for the name itself.
local Lower=A.Lower
local function Has(text,search) return type(text)=="string" and Lower[text]:find(search,1,true)~=nil end
function A.AreaSearchHit(area,search)
    if not search or search=="" then return "" end
    if Has(area.name,search) or Has(A.AreaName(area),search) or Has(area.zone,search) then return "" end
    for _,q in ipairs(area.quests or {}) do
        if A.Eligible(q) then
            local name=A.QuestName(q)
            if Has(name,search) or Has(q.name,search) then return L["Quest"]..": "..name end
            if Has(q.giver,search) then return A.GiverLine(q.giver) end
            for _,item in ipairs(q.rewards or {}) do if Has(item.name,search) then return item.name end end
            for _,follow in ipairs(q.followups or {}) do
                if Has(follow.name,search) then return L["Quest"]..": "..A.QuestName(follow) end
                for _,item in ipairs(follow.rewards or {}) do if Has(item.name,search) then return item.name end end
            end
        end
    end
    for _,boss in ipairs(area.bosses or {}) do
        if Has(boss.name,search) or Has(A.BossName and A.BossName(boss),search) then return L["Boss"]..": "..(A.BossName and A.BossName(boss) or boss.name) end
        for _,item in ipairs(boss.loot or {}) do if Has(item.name,search) then return item.name end end
    end
end

local function CardTooltip(self)
    local area=self.area
    GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
    GameTooltip:SetText(A.AreaName(area))
    if area.zone and area.zone~="" then GameTooltip:AddLine(A.ZoneLine(area),0.8,0.8,0.8,true) end
    local low,high,source=A.DungeonLevelRange(area)
    if low and source=="guide" then GameTooltip:AddLine(L["Recommended %d–%d"]:format(low,high),1,1,1) end
    local browserLow,browserHigh=A.BrowserLevelRange(area)
    if browserLow then GameTooltip:AddLine(L["Group Finder %d–%d"]:format(browserLow,browserHigh),0.7,0.7,0.7) end
    local total,known=A.BaseXP(area)
    if known>0 then GameTooltip:AddLine(L["Quest XP: "]..A.FormatXP(total),1,0.82,0.25) end
    local prepared,count,phase=A.DungeonProgress(area)
    if count>0 then GameTooltip:AddLine(L["Quest progress"]..": "..A.ProgressColor(phase)..prepared.."/"..count.."|r",1,1,1) end
    if A.db.wanted[area.id] then GameTooltip:AddLine(L["Pinned to the quest tracker"],0.6,0.8,1) end
    GameTooltip:Show()
end

local function CreateCard(holder)
    local card=CreateFrame("Button",nil,holder)
    card:SetSize(A.CARD_WIDTH,A.CARD_HEIGHT)
    card.art=card:CreateTexture(nil,"BACKGROUND")
    card.art:SetPoint("TOPLEFT",card,"TOPLEFT",3,-3)
    card.art:SetPoint("BOTTOMRIGHT",card,"BOTTOMRIGHT",-3,3)
    A.ButtonArt(card,"DungeonButton-Up","DungeonButton-Down","DungeonButton-Highlight")
    card.label=card:CreateFontString(nil,"OVERLAY",A.FontObject("QuestTitleFontBlackShadow","GameFontNormalLarge"))
    card.label:SetPoint("TOP",card,"TOP",0,-12)
    card.label:SetWidth(A.CARD_WIDTH-44)
    card.label:SetJustifyH("CENTER")
    if card.label.SetMaxLines then card.label:SetMaxLines(2) end
    card.hint=card:CreateFontString(nil,"OVERLAY","GameFontHighlight")
    card.hint:SetPoint("TOP",card.label,"BOTTOM",0,-3)
    card.hint:SetWidth(A.CARD_WIDTH-20)
    card.hint:SetWordWrap(false)
    card.level=card:CreateFontString(nil,"OVERLAY","GameFontNormal")
    card.level:SetPoint("BOTTOMLEFT",card,"BOTTOMLEFT",8,10)
    card.level:SetJustifyH("LEFT")
    card.xp=card:CreateFontString(nil,"OVERLAY","GameFontHighlight")
    card.xp:SetPoint("BOTTOMRIGHT",card,"BOTTOMRIGHT",-8,11)
    card.xp:SetJustifyH("RIGHT")
    card.progress=card:CreateFontString(nil,"OVERLAY","GameFontHighlight")
    -- Above the XP, so the corners stay free for the name.
    card.progress:SetPoint("BOTTOMRIGHT",card.xp,"TOPRIGHT",0,3)
    card.progress:SetJustifyH("RIGHT")
    card.check=CreateFrame("CheckButton",nil,card,"UICheckButtonTemplate")
    card.check:SetSize(20,20)
    card.check:SetPoint("TOPLEFT",card,"TOPLEFT",3,-3)
    card.check:SetScript("OnEnter",function(self) A.Tip(self,L["Mark dungeon complete"],L["Completed dungeons are greyed out and move to the end."]) end)
    card.check:SetScript("OnLeave",A.HideTip)
    card.pin=card:CreateTexture(nil,"OVERLAY")
    card.pin:SetSize(16,16)
    card.pin:SetPoint("TOP",card.check,"BOTTOM",0,1)
    A.SetAtlasOr(card.pin,"Waypoint-MapPin-Tracked","Interface\\Minimap\\Tracking\\None")
    card:SetScript("OnClick",function(self)
        if PlaySound and SOUNDKIT and SOUNDKIT.IG_SPELLBOOK_OPEN then PlaySound(SOUNDKIT.IG_SPELLBOOK_OPEN) end
        A.SelectArea(self.area)
    end)
    card:SetScript("OnEnter",CardTooltip)
    card:SetScript("OnLeave",A.HideTip)
    return card
end

local function PaintCard(card,hint)
    local area=card.area
    local done=A.db.completed[area.id]==true
    A.SetCardArt(card.art,area,A.CARD_WIDTH-6,A.CARD_HEIGHT-6)
    card.art:SetDesaturated(done)
    card.art:SetVertexColor(done and 0.55 or 1,done and 0.55 or 1,done and 0.55 or 1)
    card.check:SetChecked(done)
    card.check:SetScript("OnClick",function(self)
        A.db.completed[area.id]=self:GetChecked() and true or nil
        A.RefreshAreas()
    end)
    card:SetScript("OnEnter",CardTooltip)
    card:SetScript("OnLeave",A.HideTip)
    card.label:SetText(A.AreaName(area))
    if done then card.label:SetTextColor(0.6,0.6,0.6) else card.label:SetTextColor(1,0.82,0) end
    card.hint:SetText(hint and hint~="" and (A.C.gold..hint.."|r") or "")
    card.hint:SetShown(hint~=nil and hint~="")
    local low,high=A.DungeonLevelRange(area)
    card.level:SetText(low and (low.."-"..high) or "")
    card.level:SetTextColor(done and 0.6 or 1,done and 0.6 or 0.82,done and 0.6 or 0)
    local total,known=A.BaseXP(area)
    card.xp:SetText(known>0 and ((done and A.C.gray or "")..A.FormatXP(total).." XP"..(done and "|r" or "")) or "")
    local prepared,count,phase=A.DungeonProgress(area)
    card.progress:SetText(count>0 and ((done and A.C.gray or A.ProgressColor(phase))..prepared.."/"..count.."|r") or "")
    card.pin:SetShown(A.db.wanted[area.id]==true)
    -- Reals left today, above the quest progress (level 55 and up).
    if A.PaintRealCount then A.PaintRealCount(card,area,card.progress) end
end

local function Layout(page)
    local holder=A.frame.areaChild
    local width=math.max(A.CARD_WIDTH,page.scroll:GetWidth())
    local columns=math.max(1,math.floor((width+A.CARD_GAP)/(A.CARD_WIDTH+A.CARD_GAP)))
    local used=columns*A.CARD_WIDTH+(columns-1)*A.CARD_GAP
    local left=math.floor((width-used)/2)
    holder:SetWidth(width)
    local n=0
    for _,card in ipairs(holder.order or {}) do
        local column,line=n%columns,math.floor(n/columns)
        card:ClearAllPoints()
        card:SetPoint("TOPLEFT",holder,"TOPLEFT",left+column*(A.CARD_WIDTH+A.CARD_GAP),-4-line*(A.CARD_HEIGHT+A.CARD_GAP))
        n=n+1
    end
    local bottom=-(8+math.ceil(n/columns)*(A.CARD_HEIGHT+A.CARD_GAP))
    if A.PlaceSearchResults then bottom=A.PlaceSearchResults(holder,left,used,bottom) end
    holder:SetHeight(math.max(1,-bottom))
    page.scroll:UpdateScrollChildRect()
    if page.scroll.SyncScrollBar then page.scroll:SyncScrollBar() end
end

A.CreateAreaCard,A.PaintAreaCard=CreateCard,PaintCard

local function RefreshAreas()
    local f=A.frame
    local holder=f.areaChild
    local faction=UnitFactionGroup("player")
    if not holder.rows then
        holder.rows={}
        for _,area in ipairs(A.data.areas) do
            local card=CreateCard(holder)
            card.area=area
            card.row=card
            holder.rows[#holder.rows+1]=card
        end
    end
    local planned,others,completed={},{},{}
    local level=A.playerLevel or UnitLevel("player")
    for _,card in ipairs(holder.rows) do
        local area=card.area
        -- A search looks through every level range, like the journal's.
        local visible=A.AreaInSection(area) and (A.searchText or not A.db.forYou or A.DungeonInLevelRange(area,level))
        if area.kind=="outdoor" then visible=visible and (area.faction=="Both" or area.faction==faction) end
        local hint
        if visible and A.searchText then
            hint=A.AreaSearchHit(area,A.searchText)
            visible=hint~=nil
        end
        card:SetShown(visible)
        if visible then
            PaintCard(card,hint)
            if A.db.completed[area.id] then completed[#completed+1]=card
            elseif A.db.wanted[area.id] then planned[#planned+1]=card
            else others[#others+1]=card end
        end
    end
    holder.order={}
    for _,group in ipairs({planned,others,completed}) do
        for _,card in ipairs(group) do holder.order[#holder.order+1]=card end
    end
    -- A search also shows matching factions and raids as cards, after the dungeons.
    holder.factionCards=holder.factionCards or {}
    local used=0
    for _,card in pairs(holder.raidCards or {}) do card:Hide() end
    if A.searchText then
        local search=A.searchText
        for _,faction in ipairs(A.VisibleFactions and A.VisibleFactions() or {}) do
            local name=A.FactionName(faction)
            if name:lower():find(search,1,true) or faction.name:lower():find(search,1,true) then
                used=used+1
                local card=holder.factionCards[used] or A.CreateFactionCard(holder)
                holder.factionCards[used]=card
                A.PaintFactionCard(card,faction)
                card:Show()
                holder.order[#holder.order+1]=card
            end
        end
        for _,raid in ipairs(A.data.raids or {}) do
            local name=A.RaidName(raid)
            if name:lower():find(search,1,true) or raid.name:lower():find(search,1,true) then
                local card=A.RaidCard(holder,raid)
                card:Show()
                holder.order[#holder.order+1]=card
            end
        end
    end
    for i=used+1,#holder.factionCards do holder.factionCards[i]:Hide() end
    local page=f.homePage
    Layout(page)
    local elites=f.section=="elites"
    page.title:SetText(A.searchText and L["Search results"] or elites and L["Elite Zones"] or L["Dungeons"])
    page.subtitle:SetText(A.searchText and L["Results for \"%s\""]:format(A.searchText) or "")
    if page.levelFilter then page.levelFilter:Update() end
    holder.noMatches:SetText(A.searchText and L["Nothing matches your search."] or elites and L["No elite zones for this faction or level."] or L["No dungeons in your level range."])
    holder.noMatches:SetShown(#holder.order==0 and not (holder.searchList and holder.searchList:IsShown()))
end

function A.RefreshAreas()
    if not A.frame or not A.frame.areaChild then return end
    A.WithQuestSnapshot(RefreshAreas)
end

local function SetForYou(value)
    A.db.forYou=value or nil
    if A.frame.homePage.scroll then A.frame.homePage.scroll:SetVerticalScroll(0) end
    A.RefreshAreas()
end

-- "For you": one toggle button, lit while only your level range is shown.
local function LevelFilter(page)
    -- Blizzard's red panel button, held lit while the filter is on.
    local button=A.Button(page,L["For you"],104,22)
    button:SetPoint("TOPRIGHT",page,"TOPRIGHT",-26,-18)
    button:SetScript("OnClick",function() SetForYou(not A.db.forYou) end)
    button:SetScript("OnEnter",function(self) A.Tip(self,L["Recommended level ranges"],L["Shows dungeons whose range includes your level: 4 below to 2 above the last boss; whole-dungeon spans for wing dungeons. Quest faction requirements are separate."]) end)
    button:SetScript("OnLeave",A.HideTip)
    function button:Update()
        local on=A.db.forYou==true
        if on then self:LockHighlight() else self:UnlockHighlight() end
    end
    return button
end

function A.CreateHomePage(f)
    local page=CreateFrame("Frame",nil,f.Inset)
    page:SetAllPoints(f.Inset)
    f.homePage=page
    page.title=page:CreateFontString(nil,"OVERLAY",A.FontObject("GameFontNormalLarge2","GameFontNormalLarge"))
    page.title:SetPoint("TOPLEFT",page,"TOPLEFT",22,-16)
    page.subtitle=page:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    page.subtitle:SetPoint("LEFT",page.title,"RIGHT",14,-1)
    page.subtitle:SetTextColor(0.8,0.75,0.65)
    page.levelFilter=LevelFilter(page)
    f.forYou=page.levelFilter
    local scroll=A.CreateScrollFrame(page)
    scroll:SetPoint("TOPLEFT",page,"TOPLEFT",8,-52)
    scroll:SetPoint("BOTTOMRIGHT",page,"BOTTOMRIGHT",-26,6)
    page.scroll=scroll
    local holder=CreateFrame("Frame",nil,scroll)
    holder:SetSize(math.max(1,scroll:GetWidth()),1)
    scroll:SetScrollChild(holder)
    holder.noMatches=holder:CreateFontString(nil,"OVERLAY","GameFontDisableLarge")
    holder.noMatches:SetPoint("TOP",holder,"TOP",0,-40)
    holder.noMatches:Hide()
    f.areaChild=holder
    f.areaScroll=scroll
    page.ApplyLayout=function() if holder.order then Layout(page) end end
    page:SetScript("OnSizeChanged",page.ApplyLayout)
    return page
end
