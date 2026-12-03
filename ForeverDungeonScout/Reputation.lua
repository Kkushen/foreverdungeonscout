local _, A = ...
local L = A.L

-- Reputation tab: every faction as a card with your standing, and a page per faction with
-- what it sells at each standing. Rewards: ReputationData.lua; factions you know that sell
-- nothing (cities, battlegrounds) come from your own reputation list.

-- Side tabs: every faction, your side, raids, the Steamwheedle Cartel, the world, PvP.
-- Tab pictures without an icon frame (gossip and minimap tracking art), like the skull.
local CATEGORIES={
    {key="all",label="All factions",icon="INV_Shirt_GuildTabard_01",files={"Interface\\GossipFrame\\TabardGossipIcon"}},
    {key="side",label="Your side",icon="side",files="side"},
    {key="raid",label="Raids and dungeons",icon="INV_Misc_Head_Dragon_01",piece="Tab-BossIcon",plain=true},
    {key="steam",label="Steamwheedle Cartel",icon="INV_Misc_Coin_02",files={"Interface\\Minimap\\Tracking\\Auctioneer","Interface\\GossipFrame\\BankerGossipIcon"}},
    {key="world",label="Other factions",icon="Ability_Mount_RidingHorse",files={"Interface\\Minimap\\Tracking\\StableMaster","Interface\\GossipFrame\\TaxiGossipIcon"}},
}
local SIDE_ICONS={
    Horde={"Interface\\WorldStateFrame\\HordeIcon","Interface\\TargetingFrame\\UI-PVP-Horde"},
    Alliance={"Interface\\WorldStateFrame\\AllianceIcon","Interface\\TargetingFrame\\UI-PVP-Alliance"},
}
local PVP_FACTIONS={[729]=true,[730]=true,[889]=true,[890]=true,[509]=true,[510]=true,[2798]=true,[2799]=true}

-- Standing colours: Blizzard's bar colours for hostile and neutral, then the colours of the
-- reputation handshake icons (green, blue, purple, orange) for the friendly standings.
local STANDING_COLORS={
    [1]={0.8,0.3,0.22},[2]={0.8,0.3,0.22},[3]={0.75,0.27,0},[4]={0.9,0.7,0},
    [5]={0.1,0.75,0.15},[6]={0.2,0.6,1},[7]={0.7,0.4,1},[8]={1,0.5,0.1},
}
function A.StandingLabel(reaction)
    return _G["FACTION_STANDING_LABEL"..tostring(reaction)] or ({"Hated","Hostile","Unfriendly","Neutral","Friendly","Honored","Revered","Exalted"})[reaction] or "?"
end

function A.StandingColor(reaction)
    local c=STANDING_COLORS[reaction] or {0.6,0.6,0.6}
    return c[1],c[2],c[3]
end

local function Hex(r,g,b) return ("|cff%02x%02x%02x"):format(math.floor(r*255),math.floor(g*255),math.floor(b*255)) end

-- Your standing: {reaction, value, max}, value and max inside the current standing; nil when
-- the client knows nothing about you and the faction.
function A.FactionStanding(id)
    if C_Reputation and C_Reputation.GetFactionDataByID then
        local ok,data=pcall(C_Reputation.GetFactionDataByID,id)
        if ok and type(data)=="table" and type(data.reaction)=="number" and data.reaction>0 then
            local low,high=data.currentReactionThreshold or 0,data.nextReactionThreshold or 0
            return {reaction=data.reaction,value=(data.currentStanding or low)-low,max=high-low,name=data.name}
        end
    end
    if GetFactionInfoByID then
        local ok,name,_,reaction,low,high,value=pcall(GetFactionInfoByID,id)
        if ok and name and type(reaction)=="number" and reaction>0 then
            return {reaction=reaction,value=(value or 0)-(low or 0),max=(high or 0)-(low or 0),name=name}
        end
    end
end

local function FactionName(faction)
    local standing=A.FactionStanding(faction.id)
    return standing and standing.name and standing.name~="" and standing.name or faction.name
end
A.FactionName=FactionName

local exists={}
local function IconExists(path)
    if exists[path]==nil then
        local probe=A.frame and A.frame.iconProbe
        if not probe and A.frame then
            probe=A.frame:CreateTexture(nil,"BACKGROUND")
            probe:Hide()
            A.frame.iconProbe=probe
        end
        exists[path]=not probe or probe:SetTexture(path)~=false
    end
    return exists[path]
end

-- The faction's crest: its first icon the client has, else its best reward's icon.
function A.FactionCrest(faction)
    if faction.crest then return faction.crest end
    if faction.icon and IconExists(faction.icon) then faction.crest=faction.icon return faction.icon end
    for reaction=8,4,-1 do
        for _,item in ipairs((faction.rewards or {})[reaction] or {}) do
            local icon=C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(item.id)
            if icon then faction.crest=icon return icon end
        end
    end
    return "Interface\\Icons\\INV_Misc_QuestionMark"
end

function A.FactionRewardCount(faction)
    local count=0
    for _,items in pairs(faction.rewards or {}) do count=count+#items end
    return count
end

-- Factions in your own reputation list that sell nothing (cities, battlegrounds), sorted in
-- by the header they sit under there.
local clientFactions={}
local function ClientFactions()
    local list,header={},nil
    local count=0
    if C_Reputation and C_Reputation.GetNumFactions then count=C_Reputation.GetNumFactions() or 0
    elseif GetNumFactions then count=GetNumFactions() or 0 end
    for index=1,count do
        local name,isHeader,id,hasRep
        if C_Reputation and C_Reputation.GetFactionDataByIndex then
            local ok,data=pcall(C_Reputation.GetFactionDataByIndex,index)
            if ok and type(data)=="table" then name,isHeader,id,hasRep=data.name,data.isHeader,data.factionID,data.isHeaderWithRep end
        elseif GetFactionInfo then
            local ok,n,_,_,_,_,_,_,_,header2,_,rep,_,_,factionID=pcall(GetFactionInfo,index)
            if ok then name,isHeader,id,hasRep=n,header2,factionID,rep end
        end
        if isHeader then header=name end
        if id and name and (not isHeader or hasRep) then list[#list+1]={id=id,name=name,header=header} end
    end
    return list
end

local function ClientCategory(entry,side)
    if PVP_FACTIONS[entry.id] then return "pvp" end
    local header=entry.header or ""
    if header==side or header==_G["FACTION_"..side:upper()] then return "side" end
    if header:find("Steamwheedle",1,true) then return "steam" end
    return "world"
end

function A.VisibleFactions(category)
    local side=UnitFactionGroup("player") or "Horde"
    local seen,list={},{}
    -- Battleground factions live on the PvP tab.
    for _,faction in ipairs(A.factions or {}) do
        seen[faction.id]=true
        if (not faction.side or faction.side==side) and faction.category~="pvp" then list[#list+1]=faction end
    end
    for id in pairs(PVP_FACTIONS) do seen[id]=true end
    for _,entry in ipairs(ClientFactions()) do
        if not seen[entry.id] then
            seen[entry.id]=true
            local faction=clientFactions[entry.id]
            if not faction then
                faction={id=entry.id,name=entry.name,rewards={},client=true}
                clientFactions[entry.id]=faction
            end
            faction.category=ClientCategory(entry,side)
            faction.icon=faction.category=="side" and ("Interface\\Icons\\"..(side=="Horde" and "INV_BannerPVP_01" or "INV_BannerPVP_02"))
                or faction.category=="pvp" and "Interface\\Icons\\Ability_DualWield" or "Interface\\Icons\\INV_Misc_Book_09"
            list[#list+1]=faction
        end
    end
    local shown,other={},{}
    for _,faction in ipairs(list) do
        if not category or category=="all" or faction.category==category then
            if A.FactionStanding(faction.id) then shown[#shown+1]=faction else other[#other+1]=faction end
        end
    end
    -- Sorted by name ("The" ignored).
    local keys={}
    for _,faction in ipairs(list) do keys[faction]=(FactionName(faction):gsub("^The ","")) end
    local met={}
    for _,faction in ipairs(shown) do met[faction]=true end
    for _,faction in ipairs(other) do shown[#shown+1]=faction end
    -- A to Z; ticked factions after the others, and factions you haven't met yet always last.
    local done=A.db.repDone or {}
    table.sort(shown,function(a,b)
        local ma,mb=met[a]==true,met[b]==true
        if ma~=mb then return ma end
        local da,db=done[a.id]==true,done[b.id]==true
        if da~=db then return db end
        return keys[a]<keys[b]
    end)
    return shown
end

local function CurrentFaction()
    for _,faction in ipairs(A.VisibleFactions()) do
        if faction.id==A.db.factionSelected then return faction end
    end
end

local function StandingText(standing)
    if not standing then return A.C.gray..L["Not met yet"].."|r" end
    local r,g,b=A.StandingColor(standing.reaction)
    local text=Hex(r,g,b)..A.StandingLabel(standing.reaction).."|r"
    if standing.max and standing.max>0 then text=text.."  "..A.FormatXP(standing.value).." / "..A.FormatXP(standing.max) end
    return text
end
A.FactionStandingText=StandingText

-- Cards -----------------------------------------------------------------------------------
-- Like the stats tiles: a dark card with the faction's picture on the right, fading out to
-- the left behind the name.
local CARD_ART=A.CARD_HEIGHT-6
local function FadeIn(texture,alpha)
    if not (texture.SetGradient and CreateColor and pcall(texture.SetGradient,texture,"HORIZONTAL",CreateColor(1,1,1,0),CreateColor(1,1,1,alpha))) then texture:SetAlpha(alpha*0.6) end
end

local function CreateCard(parent)
    local card=CreateFrame("Button",nil,parent)
    card:SetSize(A.CARD_WIDTH,A.CARD_HEIGHT)
    card.bg=card:CreateTexture(nil,"BACKGROUND")
    card.bg:SetPoint("TOPLEFT",card,"TOPLEFT",3,-3)
    card.bg:SetPoint("BOTTOMRIGHT",card,"BOTTOMRIGHT",-3,3)
    card.bg:SetColorTexture(0.05,0.035,0.02,1)
    card.art=card:CreateTexture(nil,"BACKGROUND",nil,1)
    card.art:SetPoint("TOPRIGHT",card,"TOPRIGHT",-3,-3)
    card.art:SetSize(CARD_ART,CARD_ART)
    card.art:SetTexCoord(0.07,0.93,0.07,0.93)
    FadeIn(card.art,0.8)
    A.ButtonArt(card,"DungeonButton-Up","DungeonButton-Down","DungeonButton-Highlight")
    local frame=card:GetNormalTexture()
    if frame then frame:SetDrawLayer("BORDER") end
    card.label=card:CreateFontString(nil,"OVERLAY",A.FontObject("QuestTitleFontBlackShadow","GameFontNormalLarge"))
    card.label:SetPoint("TOP",card,"TOP",0,-12)
    card.label:SetWidth(120)
    card.label:SetJustifyH("CENTER")
    card.label:SetJustifyV("TOP")
    if card.label.SetMaxLines then card.label:SetMaxLines(2) end
    card.labelColor={card.label:GetTextColor()}
    card.standing=card:CreateFontString(nil,"OVERLAY","GameFontNormal")
    card.standing:SetPoint("BOTTOMLEFT",card,"BOTTOMLEFT",9,10)
    card.standing:SetJustifyH("LEFT")
    card.count=card:CreateFontString(nil,"OVERLAY","GameFontHighlight")
    card.count:SetPoint("BOTTOMRIGHT",card,"BOTTOMRIGHT",-8,11)
    card.count:SetJustifyH("RIGHT")
    card.progress=card:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    card.progress:SetPoint("BOTTOMLEFT",card.standing,"TOPLEFT",0,2)
    card.progress:SetJustifyH("LEFT")
    card.progress:SetTextColor(0.85,0.78,0.65)
    card.check=CreateFrame("CheckButton",nil,card,"UICheckButtonTemplate")
    -- Same box and name layout as the dungeon cards.
    card.check:SetSize(20,20)
    card.check:SetPoint("TOPLEFT",card,"TOPLEFT",3,-3)
    card.check:SetFrameLevel(card:GetFrameLevel()+3)
    card.check:SetScript("OnEnter",function(self) A.Tip(self,L["Mark faction done"],L["Factions you are done with or don't care about are greyed out and move to the end."]) end)
    card.check:SetScript("OnLeave",A.HideTip)
    card.check:SetScript("OnClick",function(self)
        local faction=self:GetParent().faction
        if not faction then return end
        A.db.repDone=A.db.repDone or {}
        A.db.repDone[faction.id]=self:GetChecked() and true or nil
        A.RefreshReputation()
    end)
    card:SetScript("OnClick",function(self)
        if PlaySound and SOUNDKIT and SOUNDKIT.IG_SPELLBOOK_OPEN then PlaySound(SOUNDKIT.IG_SPELLBOOK_OPEN) end
        A.OpenFaction(self.faction)
    end)
    card:SetScript("OnEnter",function(self)
        local faction=self.faction
        GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
        GameTooltip:SetText(FactionName(faction))
        GameTooltip:AddLine(StandingText(A.FactionStanding(faction.id)),1,1,1)
        GameTooltip:AddLine(L["%d rewards"]:format(A.FactionRewardCount(faction)),0.85,0.78,0.65)
        GameTooltip:Show()
    end)
    card:SetScript("OnLeave",A.HideTip)
    return card
end

local function PaintCard(card,faction)
    card.faction=faction
    card.art:SetTexture(A.FactionCrest(faction))
    card.label:SetText(FactionName(faction))
    local standing=A.FactionStanding(faction.id)
    if standing then
        local r,g,b=A.StandingColor(standing.reaction)
        card.standing:SetText(A.StandingLabel(standing.reaction))
        card.standing:SetTextColor(r,g,b)
        card.progress:SetText(standing.max and standing.max>0 and (A.FormatXP(standing.value).." / "..A.FormatXP(standing.max)) or "")
        card.art:SetDesaturated(false)
    else
        card.standing:SetText(L["Not met yet"])
        card.standing:SetTextColor(0.6,0.6,0.6)
        card.progress:SetText("")
        card.art:SetDesaturated(true)
    end
    local count=A.FactionRewardCount(faction)
    card.count:SetText(count>0 and L["%d rewards"]:format(count) or "")
    local done=(A.db.repDone or {})[faction.id]==true
    if card.check then card.check:SetChecked(done) end
    if done then
        card.art:SetDesaturated(true)
        FadeIn(card.art,0.35)
        card.label:SetTextColor(0.6,0.6,0.6)
        card.standing:SetTextColor(0.5,0.5,0.5)
        card.count:SetTextColor(0.5,0.5,0.5)
        card.progress:SetTextColor(0.5,0.5,0.5)
    else
        FadeIn(card.art,0.8)
        card.label:SetTextColor(unpack(card.labelColor or {1,0.82,0}))
        card.count:SetTextColor(1,1,1)
        card.progress:SetTextColor(0.85,0.78,0.65)
    end
end

A.CreateFactionCard,A.PaintFactionCard=CreateCard,PaintCard

-- Faction page ----------------------------------------------------------------------------
local function CostText(item)
    local parts={}
    if item.price and item.price>0 then
        parts[#parts+1]=GetCoinTextureString and GetCoinTextureString(item.price) or (math.floor(item.price/10000).."g")
    end
    if item.cost and item.cost~="" then parts[#parts+1]=item.cost end
    return #parts>0 and table.concat(parts," + ") or nil
end

-- Profession filter for factions that sell recipes (Durotar Supply and Logistics,
-- Azeroth Commerce Authority). "All" shows everything; a profession shows its recipes only.
local PROF_ICONS={Alchemy="Trade_Alchemy",Blacksmithing="Trade_BlackSmithing",Cooking="INV_Misc_Food_15",
    Enchanting="Trade_Engraving",Engineering="Trade_Engineering",Leatherworking="INV_Misc_ArmorKit_17",Tailoring="Trade_Tailoring"}
local function CreateProfButton(parent)
    local button=CreateFrame("Button",nil,parent,"BackdropTemplate")
    button:SetSize(26,26)
    button:SetBackdrop({edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",edgeSize=8})
    button.icon=button:CreateTexture(nil,"ARTWORK")
    button.icon:SetPoint("TOPLEFT",button,"TOPLEFT",3,-3)
    button.icon:SetPoint("BOTTOMRIGHT",button,"BOTTOMRIGHT",-3,3)
    button.icon:SetTexCoord(0.07,0.93,0.07,0.93)
    button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square","ADD")
    return button
end
local function ProfessionBar(page,content,y,width)
    local choices={{key=nil,label=L["All"],icon="INV_Misc_Bag_10"}}
    for _,prof in ipairs(A.RECIPE_PROFESSIONS or {}) do choices[#choices+1]={key=prof,label=L[prof],icon=PROF_ICONS[prof]} end
    local label=A.PoolText(content,"GameFontNormal",10,y-6,90,L["Profession"]..":")
    label:SetWordWrap(false)
    for i,choice in ipairs(choices) do
        local button=A.Acquire(content,"profButton",CreateProfButton)
        button:SetPoint("TOPLEFT",content,"TOPLEFT",100+(i-1)*30,y)
        local active=A.db.repProfession==choice.key
        button:SetBackdropBorderColor(active and 1 or 0.4,active and 0.8 or 0.4,0.25,1)
        button.icon:SetTexture("Interface\\Icons\\"..choice.icon)
        button.icon:SetDesaturated(not active)
        button.icon:SetAlpha(active and 1 or 0.55)
        button:SetScript("OnClick",function()
            A.db.repProfession=choice.key
            page.scroll:SetVerticalScroll(0)
            A.RefreshReputation()
        end)
        button:SetScript("OnEnter",function(self) GameTooltip:SetOwner(self,"ANCHOR_RIGHT") GameTooltip:SetText(choice.label) GameTooltip:Show() end)
        button:SetScript("OnLeave",function() GameTooltip:Hide() end)
    end
    return y-36
end

local function RenderFaction(page,faction)
    local content=page.content
    local width=content:GetWidth()
    local standing=A.FactionStanding(faction.id)
    local y=-6
    local any=false
    local prof=faction.hasProfessions and A.db.repProfession or nil
    if faction.note then
        local note=A.PoolText(content,"GameFontHighlightSmall",10,y,width-20,A.GuideText and A.GuideText(faction.note) or faction.note)
        note:SetTextColor(0.85,0.78,0.65)
        y=y-note:GetStringHeight()-12
    end
    if faction.hasProfessions then y=ProfessionBar(page,content,y,width) end
    -- Exalted first: the best rewards are at the top.
    for reaction=8,1,-1 do
        local items=faction.rewards[reaction]
        if items and prof then
            local only={}
            for _,item in ipairs(items) do if item.prof==prof then only[#only+1]=item end end
            items=only
        end
        if items and #items>0 then
            any=true
            local r,g,b=A.StandingColor(reaction)
            local reached=standing and standing.reaction>=reaction
            local heading=A.PoolText(content,"GameFontNormal",10,y,width-20,Hex(r,g,b)..A.StandingLabel(reaction).."|r  "..(reached and ("|cff7fe07f"..L["reached"].."|r") or ("|cffd9c7a6"..L["%d items"]:format(#items).."|r")))
            heading:SetWordWrap(false)
            if reached then
                local tick=A.PoolTexture(content,"OVERLAY")
                tick:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
                tick:SetSize(16,16)
                tick:SetPoint("LEFT",heading,"LEFT",heading:GetStringWidth()+4,0)
                tick:SetPoint("TOP",heading,"TOP",0,1)
            end
            local list={}
            for _,item in ipairs(items) do
                local copy={id=item.id,name=item.name,quality=item.quality,price=item.price,cost=item.cost,costText=CostText(item)}
                list[#list+1]=copy
            end
            y=A.LootGrid(content,4,y-22,width-8,list)-12
        end
    end
    if not any then
        local empty=A.PoolText(content,"GameFontHighlight",12,y-4,width-24,L["No items need a standing with this faction."])
        y=y-empty:GetStringHeight()-12
    end
    content:SetHeight(math.max(1,-y+8))
end

-- The rewards of a faction, by standing, into any scroll content (the PvP tab uses it).
-- showSlots: the second line of an item is its slot and type (price in the tooltip) instead of the price.
function A.RenderFactionRewards(content,faction,y,width,showSlots)
    local standing=A.FactionStanding(faction.id)
    local any=false
    for reaction=8,1,-1 do
        local items=faction.rewards and faction.rewards[reaction]
        if items and #items>0 then
            any=true
            local r,g,b=A.StandingColor(reaction)
            local reached=standing and standing.reaction>=reaction
            local heading=A.PoolText(content,"GameFontNormal",10,y,width-20,Hex(r,g,b)..A.StandingLabel(reaction).."|r  "..(reached and ("|cff7fe07f"..L["reached"].."|r") or ("|cffd9c7a6"..L["%d items"]:format(#items).."|r")))
            heading:SetWordWrap(false)
            if reached then
                local tick=A.PoolTexture(content,"OVERLAY")
                tick:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
                tick:SetSize(16,16)
                tick:SetPoint("LEFT",heading,"LEFT",heading:GetStringWidth()+4,0)
                tick:SetPoint("TOP",heading,"TOP",0,1)
            end
            local list={}
            for _,item in ipairs(items) do
                if C_Item and C_Item.RequestLoadItemDataByID and item.id and not A.ItemInfo(item.id) then pcall(C_Item.RequestLoadItemDataByID,item.id) end
                local cost=CostText(item)
                list[#list+1]={id=item.id,name=item.name,quality=item.quality,price=item.price,cost=item.cost,costText=not showSlots and cost or nil,tipCost=showSlots and cost or nil}
            end
            y=A.LootGrid(content,4,y-22,width-8,list)-12
        end
    end
    if not any then
        local empty=A.PoolText(content,"GameFontHighlight",12,y-4,width-24,L["No items need a standing with this faction."])
        y=y-empty:GetStringHeight()-12
    end
    return y
end

local function PaintHeader(page,faction)
    page.header.picture:SetTexture(A.FactionCrest(faction))
    page.title:SetText(FactionName(faction))
    local standing=A.FactionStanding(faction.id)
    if standing then
        local r,g,b=A.StandingColor(standing.reaction)
        page.standing:SetText(A.StandingLabel(standing.reaction))
        page.standing:SetTextColor(r,g,b)
        page.progress:SetText(standing.max and standing.max>0 and (A.FormatXP(standing.value).." / "..A.FormatXP(standing.max)) or "")
    else
        page.standing:SetText(L["Not met yet"])
        page.standing:SetTextColor(0.6,0.6,0.6)
        page.progress:SetText("")
    end
    local count=A.FactionRewardCount(faction)
    page.zone:SetText(count>0 and L["%d rewards"]:format(count) or "")
end

-- Refresh ---------------------------------------------------------------------------------
function A.RefreshReputation()
    local f=A.frame
    local page=f and f.reputationPage
    if not page or not page:IsShown() then return end
    local faction=page.detailOpen and CurrentFaction()
    if page.detailOpen and not faction then page.detailOpen=false end
    page.home:SetShown(not page.detailOpen)
    page.detail:SetShown(page.detailOpen==true)
    if page.detailOpen then
        page.content:SetWidth(math.max(300,page.scroll:GetWidth()-4))
        A.WipeChildren(page.content)
        if page.contentKey~=faction.id then page.scroll:SetVerticalScroll(0) page.contentKey=faction.id end
        PaintHeader(page,faction)
        RenderFaction(page,faction)
        page.crumb=FactionName(faction)
        page.scroll:UpdateScrollChildRect()
        if page.scroll.SyncScrollBar then page.scroll:SyncScrollBar() end
    else
        local holder=page.listChild
        holder.cards=holder.cards or {}
        if A.db.repCategory=="pvp" then A.db.repCategory=nil end
        local category=A.db.repCategory or "all"
        local factions=A.VisibleFactions(category)
        local width=math.max(A.CARD_WIDTH,page.listScroll:GetWidth())
        holder:SetWidth(width)
        local columns=math.max(1,math.floor((width+A.CARD_GAP)/(A.CARD_WIDTH+A.CARD_GAP)))
        local left=math.floor((width-(columns*A.CARD_WIDTH+(columns-1)*A.CARD_GAP))/2)
        for i,faction in ipairs(factions) do
            local card=holder.cards[i] or CreateCard(holder)
            holder.cards[i]=card
            local column,line=(i-1)%columns,math.floor((i-1)/columns)
            card:ClearAllPoints()
            card:SetPoint("TOPLEFT",holder,"TOPLEFT",left+column*(A.CARD_WIDTH+A.CARD_GAP),-4-line*(A.CARD_HEIGHT+A.CARD_GAP))
            PaintCard(card,faction)
            card:Show()
        end
        for i=#factions+1,#holder.cards do holder.cards[i]:Hide() end
        holder:SetHeight(math.max(1,8+math.ceil(#factions/columns)*(A.CARD_HEIGHT+A.CARD_GAP)))
        page.listScroll:UpdateScrollChildRect()
        if page.listScroll.SyncScrollBar then page.listScroll:SyncScrollBar() end
        local met=0
        for _,faction in ipairs(factions) do if A.FactionStanding(faction.id) then met=met+1 end end
        page.subtitle:SetText(L["%d of %d factions met"]:format(met,#factions))
        local tab=page.tabs and page.tabs[category]
        page.heading:SetText(category~="all" and tab and tab:GetText() or L["Reputation"])
    end
    for key,tab in pairs(page.tabs or {}) do tab:SetSelected(key==(A.db.repCategory or "all")) end
    if A.UpdateCrumbs then A.UpdateCrumbs() end
end

function A.OpenFaction(faction)
    local f=A.frame
    A.db.factionSelected=faction.id
    if f.section~="reputation" then f:ShowSection("reputation") end
    f.reputationPage.detailOpen=true
    A.RefreshReputation()
end

function A.ReputationShowHome()
    local page=A.frame and A.frame.reputationPage
    if not page then return end
    page.detailOpen=false
    A.RefreshReputation()
end

-- Breadcrumb dropdown on a faction page: the other factions.
function A.FactionList()
    local list={}
    for _,faction in ipairs(A.VisibleFactions()) do
        list[#list+1]={text=FactionName(faction),id=#list+1,func=function() A.OpenFaction(faction) end}
    end
    return list
end

function A.CreateReputationPage(f)
    local page=CreateFrame("Frame",nil,f.Inset)
    page:SetAllPoints(f.Inset)
    page:Hide()
    f.reputationPage=page

    local home=CreateFrame("Frame",nil,page)
    home:SetAllPoints(page)
    page.home=home
    local heading=home:CreateFontString(nil,"OVERLAY",A.FontObject("GameFontNormalLarge2","GameFontNormalLarge"))
    page.heading=heading
    heading:SetPoint("TOPLEFT",home,"TOPLEFT",22,-16)
    heading:SetText(L["Reputation"])
    page.subtitle=home:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    page.subtitle:SetPoint("LEFT",heading,"RIGHT",14,-1)
    page.subtitle:SetTextColor(0.8,0.75,0.65)
    local list=A.CreateScrollFrame(home)
    list:SetPoint("TOPLEFT",home,"TOPLEFT",8,-52)
    list:SetPoint("BOTTOMRIGHT",home,"BOTTOMRIGHT",-26,6)
    local holder=CreateFrame("Frame",nil,list)
    holder:SetSize(600,1)
    list:SetScrollChild(holder)
    page.listChild=holder
    page.listScroll=list

    local detail=CreateFrame("Frame",nil,page)
    detail:SetAllPoints(page)
    detail:Hide()
    page.detail=detail
    -- Header like a dungeon's: faction colours instead of a loading screen.
    local header=CreateFrame("Frame",nil,detail)
    header:SetPoint("TOPLEFT",detail,"TOPLEFT",3,-3)
    header:SetPoint("TOPRIGHT",detail,"TOPRIGHT",-3,-3)
    header:SetHeight(66)
    page.header=header
    header.art=header:CreateTexture(nil,"BACKGROUND",nil,1)
    header.art:SetAllPoints(header)
    header.art:SetColorTexture(0.05,0.035,0.02,1)
    -- The faction's picture across the right half, fading out towards the name.
    header.picture=header:CreateTexture(nil,"BACKGROUND",nil,2)
    header.picture:SetPoint("TOPRIGHT",header,"TOPRIGHT",0,0)
    header.picture:SetPoint("BOTTOMRIGHT",header,"BOTTOMRIGHT",0,0)
    header.picture:SetWidth(300)
    local band=66/300*0.86
    header.picture:SetTexCoord(0.07,0.93,0.5-band/2,0.5+band/2)
    FadeIn(header.picture,0.55)
    local rule=A.GoldRule(detail)
    rule:SetPoint("TOPLEFT",header,"BOTTOMLEFT",0,1)
    rule:SetPoint("TOPRIGHT",header,"BOTTOMRIGHT",0,1)
    page.title=header:CreateFontString(nil,"OVERLAY",A.FontObject("GameFontNormalHuge","GameFontNormalLarge"))
    page.title:SetPoint("TOPLEFT",header,"TOPLEFT",16,-9)
    page.title:SetWidth(330)
    page.title:SetJustifyH("LEFT")
    page.title:SetWordWrap(false)
    page.zone=header:CreateFontString(nil,"OVERLAY","GameFontHighlight")
    page.zone:SetPoint("BOTTOMLEFT",header,"BOTTOMLEFT",17,11)
    page.zone:SetJustifyH("LEFT")
    page.zone:SetWordWrap(false)
    page.zone:SetTextColor(0.85,0.8,0.7)
    -- Right: your standing on top, how far into it below.
    page.standing=header:CreateFontString(nil,"OVERLAY","GameFontNormalLarge")
    page.standing:SetPoint("TOPRIGHT",header,"TOPRIGHT",-16,-13)
    page.standing:SetJustifyH("RIGHT")
    page.progress=header:CreateFontString(nil,"OVERLAY","GameFontHighlight")
    page.progress:SetPoint("TOPRIGHT",page.standing,"BOTTOMRIGHT",0,-6)
    page.progress:SetJustifyH("RIGHT")

    page.scroll=A.CreateScrollFrame(detail)
    page.scroll:SetPoint("TOPLEFT",detail,"TOPLEFT",10,-78)
    page.scroll:SetPoint("BOTTOMRIGHT",detail,"BOTTOMRIGHT",-26,6)
    local content=CreateFrame("Frame",nil,page.scroll)
    content:SetSize(600,1)
    page.scroll:SetScrollChild(content)
    page.content=content
    page.tabs={}
    local side=UnitFactionGroup("player")=="Alliance" and "Alliance" or "Horde"
    for i,info in ipairs(CATEGORIES) do
        local files=info.files=="side" and SIDE_ICONS[side] or info.files
        local label=info.key=="side" and (side=="Horde" and (FACTION_HORDE or "Horde") or (FACTION_ALLIANCE or "Alliance")) or info.label
        local tab=A.CreateSideTab(f,page,{label=label,files=files,piece=info.piece,plain=info.plain,icon=info.icon=="side" and (side=="Horde" and "INV_BannerPVP_01" or "INV_BannerPVP_02") or info.icon},i)
        tab:SetScript("OnClick",function()
            A.db.repCategory=info.key~="all" and info.key or nil
            page.detailOpen=false
            page.listScroll:SetVerticalScroll(0)
            A.RefreshReputation()
        end)
        page.tabs[info.key]=tab
    end
    page.ApplyLayout=function() if page:IsShown() then A.RefreshReputation() end end
    page:SetScript("OnShow",function() A.RefreshReputation() end)
    return page
end

for locale,t in pairs({
    deDE={All="Alle",Profession="Beruf",Alchemy="Alchimie",Blacksmithing="Schmiedekunst",Cooking="Kochkunst",Enchanting="Verzauberkunst",Engineering="Ingenieurskunst",Leatherworking="Lederverarbeitung",Tailoring="Schneiderei"},
    frFR={All="Tout",Profession="Métier",Alchemy="Alchimie",Blacksmithing="Forge",Cooking="Cuisine",Enchanting="Enchantement",Engineering="Ingénierie",Leatherworking="Travail du cuir",Tailoring="Couture"},
    esES={All="Todo",Profession="Profesión",Alchemy="Alquimia",Blacksmithing="Herrería",Cooking="Cocina",Enchanting="Encantamiento",Engineering="Ingeniería",Leatherworking="Peletería",Tailoring="Sastrería"},
}) do
    A.locales[locale]=A.locales[locale] or {}
    for k,v in pairs(t) do A.locales[locale][k]=A.locales[locale][k] or v end
end

for key,texts in pairs({
    ["Mark faction done"]={deDE="Fraktion erledigt",frFR="Faction terminée",esES="Facción terminada",esMX="Facción terminada",itIT="Fazione completata",ptBR="Facção concluída",ruRU="Отметить фракцию",koKR="진영 완료로 표시",zhCN="标记阵营为已完成",zhTW="標記陣營為已完成"},
    ["Factions you are done with or don't care about are greyed out and move to the end."]={deDE="Erledigte oder uninteressante Fraktionen werden ausgegraut und ans Ende verschoben.",frFR="Les factions terminées ou ignorées sont grisées et placées à la fin.",esES="Las facciones terminadas o que no te interesan se atenúan y pasan al final.",esMX="Las facciones terminadas o que no te interesan se atenúan y pasan al final.",itIT="Le fazioni completate o che non ti interessano diventano grigie e vanno in fondo.",ptBR="Facções concluídas ou que não interessam ficam cinza e vão para o fim.",ruRU="Завершённые или неинтересные фракции становятся серыми и уходят в конец.",koKR="완료했거나 관심 없는 진영은 회색으로 표시되고 맨 뒤로 이동합니다.",zhCN="已完成或不关心的阵营会变灰并移到最后。",zhTW="已完成或不在意的陣營會變灰並移到最後。"},
}) do
    for locale,text in pairs(texts) do
        A.locales[locale]=A.locales[locale] or {}
        A.locales[locale][key]=A.locales[locale][key] or text
    end
end
