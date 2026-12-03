local _, A = ...
local L = A.L

local function AreaSection(section) return section=="dungeons" or section=="elites" or section=="t05" end

-- One bottom tab, "Extras": a page of cards for the smaller pages (Reals, Situational, Elite
-- Zones, Tier 0.5). Each card opens its page, which keeps only its own side tabs.
A.EXTRAS={"reals","situational","elites","t05"}
local InExtras={reals=true,situational=true,elites=true,t05=true}
local SectionName
A.InExtras=InExtras
-- Card pictures: loading screens from the client (see DungeonArt.lua).
local EXTRAS_CARDS={
    reals={art={file=131833,aspect=4/3},info="Pix Xizzix, Booty Bay"},
    situational={art={file=131835,aspect=4/3},info="Gear for special fights"},
    elites={art={file=131871,aspect=4/3},info="Outdoor elite areas"},
    t05={art={file=131825,aspect=4/3},info="Dungeon Set 2"},
}

-- Status in the corner of an Extras card.
local function ExtrasStatus(key)
    if key=="reals" and A.RealsOwned then return "|cffffffff"..A.RealsOwned().."|r / 165" end
    if key=="t05" and A.ChainProgress then
        local done,total=A.ChainProgress("t05")
        if total>0 then return (done>=total and A.C.green or "|cffffffff")..done.."/"..total.."|r" end
    end
    return ""
end

local function CreateExtrasPage(f)
    local page=CreateFrame("Frame",nil,f.Inset)
    page:SetAllPoints(f.Inset)
    page:Hide()
    f.extrasPage=page
    page.title=page:CreateFontString(nil,"OVERLAY",A.FontObject("GameFontNormalLarge2","GameFontNormalLarge"))
    page.title:SetPoint("TOPLEFT",page,"TOPLEFT",22,-16)
    page.title:SetText(L["Extras"])
    page.cards={}
    for _,key in ipairs(A.EXTRAS) do
        local info=EXTRAS_CARDS[key]
        local card=CreateFrame("Button",nil,page)
        card:SetSize(A.CARD_WIDTH,A.CARD_HEIGHT)
        card.art=card:CreateTexture(nil,"BACKGROUND")
        card.art:SetPoint("TOPLEFT",card,"TOPLEFT",3,-3)
        card.art:SetPoint("BOTTOMRIGHT",card,"BOTTOMRIGHT",-3,3)
        A.CropArt(card.art,info.art.file,info.art.aspect,A.CARD_WIDTH-6,A.CARD_HEIGHT-6,0.45)
        A.ButtonArt(card,"DungeonButton-Up","DungeonButton-Down","DungeonButton-Highlight")
        card.label=card:CreateFontString(nil,"OVERLAY",A.FontObject("QuestTitleFontBlackShadow","GameFontNormalLarge"))
        card.label:SetPoint("TOP",card,"TOP",0,-12)
        card.label:SetWidth(A.CARD_WIDTH-24)
        card.info=card:CreateFontString(nil,"OVERLAY","GameFontNormal")
        card.info:SetPoint("BOTTOMLEFT",card,"BOTTOMLEFT",8,10)
        card.info:SetWidth(A.CARD_WIDTH-70)
        card.info:SetJustifyH("LEFT")
        card.info:SetWordWrap(false)
        card.status=card:CreateFontString(nil,"OVERLAY","GameFontHighlight")
        card.status:SetPoint("BOTTOMRIGHT",card,"BOTTOMRIGHT",-8,11)
        card:SetScript("OnClick",function()
            if PlaySound and SOUNDKIT and SOUNDKIT.IG_SPELLBOOK_OPEN then PlaySound(SOUNDKIT.IG_SPELLBOOK_OPEN) end
            f:ShowSection(key)
        end)
        card.key=key
        page.cards[#page.cards+1]=card
    end
    function page:Refresh()
        local width=math.max(A.CARD_WIDTH,self:GetWidth()-34)
        local columns=math.max(1,math.floor((width+A.CARD_GAP)/(A.CARD_WIDTH+A.CARD_GAP)))
        local used=columns*A.CARD_WIDTH+(columns-1)*A.CARD_GAP
        local left=8+math.floor((width-used)/2)
        for n,card in ipairs(self.cards) do
            local column,line=(n-1)%columns,math.floor((n-1)/columns)
            card:ClearAllPoints()
            card:SetPoint("TOPLEFT",self,"TOPLEFT",left+column*(A.CARD_WIDTH+A.CARD_GAP),-52-line*(A.CARD_HEIGHT+A.CARD_GAP))
            card.label:SetText(SectionName(card.key))
            card.info:SetText(L[EXTRAS_CARDS[card.key].info])
            card.status:SetText(ExtrasStatus(card.key))
        end
    end
    page:SetScript("OnSizeChanged",function(self) if self:IsShown() then self:Refresh() end end)
end

function SectionName(section)
    return ({extras=L["Extras"],t05=L["Tier 0.5"],dungeons=L["Dungeons"],elites=L["Elite Zones"],raids=L["Raids"],reputation=L["Reputation"],pvp=L["PvP"],reals=L["Reals"],situational=L["Situational"],stats=L["Stats"],route=L["Leveling route"],options=L["Options"]})[section] or ""
end

-- Breadcrumb dropdown on an open dungeon: every other card of the same tab.
local function AreaList()
    local list={}
    for _,row in ipairs(A.frame.areaChild.rows or {}) do
        if A.AreaInSection(row.area) and row:IsShown() then
            local area=row.area
            list[#list+1]={text=A.AreaName(area),id=#list+1,func=function() A.SelectArea(area) end}
        end
    end
    return list
end

function A.UpdateCrumbs()
    local f=A.frame
    if not f or not f.section then return end
    local crumbs={}
    local section=f.section
    -- Opened from another page (an item on the Tier 0.5 page): that page first, to go back.
    local from=f.cameFrom
    if from and from~=section and f.pageOpen then
        if InExtras[from] then crumbs[#crumbs+1]={name=SectionName("extras"),OnClick=function() f:ShowSection("extras") end} end
        crumbs[#crumbs+1]={name=SectionName(from),OnClick=function() f:ShowSection(from) end}
    end
    if InExtras[section] then
        crumbs[#crumbs+1]={name=SectionName("extras"),OnClick=function() f:ShowSection("extras") end}
    end
    if section~="dungeons" then
        crumbs[#crumbs+1]={name=SectionName(section),OnClick=function() f:ShowSection(section) f:ShowHome(true) end}
    end
    if AreaSection(section) and f.pageOpen and section~="t05" then
        local area=A.CurrentArea()
        if area then crumbs[#crumbs+1]={name=A.AreaName(area),OnClick=function() end,listFunc=AreaList} end
    elseif section=="raids" and f.raidsPage and f.raidsPage.detailOpen then
        crumbs[#crumbs+1]={name=f.raidsPage.crumb or "",OnClick=function() end}
    elseif section=="reputation" and f.reputationPage and f.reputationPage.detailOpen then
        crumbs[#crumbs+1]={name=f.reputationPage.crumb or "",OnClick=function() end,listFunc=A.FactionList}
    elseif section=="stats" and A.StatsCrumbs then
        for _,crumb in ipairs(A.StatsCrumbs()) do crumbs[#crumbs+1]=crumb end
    end
    A.SetCrumbs(crumbs)
end

function A.CreateNavigation(f)
    f.sideTabs={}
    f.Tabs={}
    f.openPages={}
    A.CreateRaidPage(f)
    A.CreateStatsPage(f)
    A.CreateReputationPage(f)
    A.CreatePvPPage(f)
    A.CreateRealsPage(f)
    A.CreateSituationalPage(f)
    CreateExtrasPage(f)

    -- Journal tabs on the left, your own pages (stats, options) on the right.
    local entries={"dungeons","raids","reputation","pvp","extras","stats"}
    entries[#entries+1]="options"
    local firstRight=6
    for i,key in ipairs(entries) do
        local tab=A.CreateWithTemplate("Button","ForeverDungeonScoutFrameTab"..i,f,"PanelTabButtonTemplate","CharacterFrameTabButtonTemplate")
        tab:SetID(i)
        tab:SetText(SectionName(key))
        tab:SetScript("OnClick",function()
            if PlaySound and SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_TAB then PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB) end
            f:ShowSection(key)
        end)
        tab.key=key
        f.Tabs[i]=tab
        f.sideTabs[key]=tab
    end
    -- The right-hand group sits against the window's right edge. Blizzard's tab code chains
    -- every tab to the one before it, so the group is anchored again after each change.
    function f:AnchorTabs()
        for i=1,#self.Tabs do
            local tab=self.Tabs[i]
            tab:ClearAllPoints()
            if PanelTemplates_TabResize then pcall(PanelTemplates_TabResize,tab,0) end
            if i==1 then tab:SetPoint("TOPLEFT",self,"BOTTOMLEFT",11,2)
            elseif i<firstRight then tab:SetPoint("TOPLEFT",self.Tabs[i-1],"TOPRIGHT",3,0) end
        end
        for i=#self.Tabs,firstRight,-1 do
            local tab=self.Tabs[i]
            if i==#self.Tabs then tab:SetPoint("TOPRIGHT",self,"BOTTOMRIGHT",-11,2)
            else tab:SetPoint("TOPRIGHT",self.Tabs[i+1],"TOPLEFT",-3,0) end
        end
    end
    if PanelTemplates_SetNumTabs then pcall(PanelTemplates_SetNumTabs,f,#entries) end
    f:AnchorTabs()

    -- The open area's view tabs (Quests, Prep, Map, Loot) sit at the top of the right edge.
    function f:UpdateExtrasTabs()
        if not self.viewTabs then return end
        local i=0
        for _,key in ipairs({"quests","gear","prep","map","bosses"}) do
            local tab=self.viewTabs[key]
            if tab and tab:IsShown() then
                tab:ClearAllPoints()
                tab:SetPoint("TOPLEFT",self,"TOPRIGHT",-18,-64-i*55)
                i=i+1
            end
        end
    end

    function f:ShowSection(section)
        if not self.jumping then self.cameFrom=nil end
        local old=self.section
        if old=="elites" then A.db.eliteSelected=A.selected
        elseif old=="dungeons" then A.db.dungeonSelected=A.selected end
        if section=="t05" then self.openPages.t05=true end
        if section~=old and AreaSection(section) then
            A.selected=section=="t05" and "t05" or section=="elites" and A.db.eliteSelected or (A.db.dungeonSelected or A.db.selected)
            A.selectedQuest=nil A.selectedBoss=nil A.view="quests"
            self.questChild.mode=nil
            self.areaChild.mode=nil
        end
        self.section=section
        if self.backgroundTone then
            local quiet=section=="options" or section=="route" or section=="stats"
            self.backgroundTone:SetAlpha(quiet and A.BACKGROUND_TONE_QUIET or A.BACKGROUND_TONE)
        end
        self.pageOpen=AreaSection(section) and self.openPages[section]==true
        if self.mapPanel then self.mapPanel:Hide() end
        self.homePage:SetShown(AreaSection(section) and not self.pageOpen)
        self.dungeonPage:SetShown(self.pageOpen)
        self.optionsPanel:SetShown(section=="options")
        self.raidsPage:SetShown(section=="raids")
        self.reputationPage:SetShown(section=="reputation")
        self.pvpPage:SetShown(section=="pvp")
        self.realsPage:SetShown(section=="reals")
        self.situationalPage:SetShown(section=="situational")
        self.extrasPage:SetShown(section=="extras")
        self.statsPage:SetShown(section=="stats")
        for i,tab in ipairs(self.Tabs) do
            local mine=tab.key==section or (tab.key=="extras" and InExtras[section]==true)
            tab.selected=mine
            if mine then
                if PanelTemplates_SetTab then pcall(PanelTemplates_SetTab,self,i) end
                self:AnchorTabs()
                self.selectedTab=i
            end
        end
        if AreaSection(section) then
            A.RefreshAreas()
            if self.pageOpen then A.Refresh() end
        elseif section=="stats" then A.RefreshStats()
        elseif section=="options" then self.UpdateOptions()
        elseif section=="reputation" then A.RefreshReputation()
        elseif section=="pvp" then A.RefreshPvP()
        elseif section=="reals" then A.RefreshReals()
        elseif section=="situational" then A.RefreshSituational()
        elseif section=="extras" then self.extrasPage:Refresh()
        else A.RefreshRaids() end
        self:UpdateExtrasTabs()
        A.UpdateCrumbs()
    end

    -- Home: the dungeon overview. `stay` keeps the current tab and only closes its open page.
    function f:ShowHome(stay)
        self.cameFrom=nil
        if not stay and self.section~="dungeons" then self.openPages.dungeons=nil self:ShowSection("dungeons") return end
        if self.section=="t05" then
            -- The chain has no list page: "home" is the chain itself.
            A.view="quests"
            A.Refresh()
        elseif AreaSection(self.section) then
            self.openPages[self.section]=nil
            self.pageOpen=false
            self.homePage:Show()
            self.dungeonPage:Hide()
            self:UpdateExtrasTabs()
            A.RefreshAreas()
        elseif self.section=="raids" then
            A.RaidShowHome()
        elseif self.section=="reputation" then
            A.ReputationShowHome()
        elseif self.section=="stats" then
            self.statsPage.selected=nil
            self.statsPage.selectedRun=nil
            A.db.statsTab=nil
            A.RefreshStats()
        end
        A.UpdateCrumbs()
    end

    function f:OpenAreaPage()
        if not AreaSection(self.section) then return end
        self.openPages[self.section]=true
        self.pageOpen=true
        self.homePage:Hide()
        self.dungeonPage:Show()
        self:UpdateExtrasTabs()
        A.Refresh()
        A.UpdateCrumbs()
    end

    f:ShowSection("dungeons")
end

for locale,text in pairs({deDE="Extras",frFR="Extras",esES="Extras",esMX="Extras",itIT="Extra",ptBR="Extras",ruRU="Дополнительно",koKR="기타",zhCN="其他",zhTW="其他"}) do
    A.locales[locale]=A.locales[locale] or {}
    A.locales[locale]["Extras"]=A.locales[locale]["Extras"] or text
end

for key,texts in pairs({
    ["Pix Xizzix, Booty Bay"]={deDE="Pix Xizzix, Beutebucht",frFR="Pix Xizzix, Baie-du-Butin",esES="Pix Xizzix, Bahía del Botín",esMX="Pix Xizzix, Bahía del Botín",itIT="Pix Xizzix, Baia del Bottino",ptBR="Pix Xizzix, Angra do Butim",ruRU="Пикс Хиззикс, Пиратская Бухта",koKR="픽스 시직스, 무법항",zhCN="皮克斯·希兹克斯，藏宝海湾",zhTW="皮克斯·希茲克斯，藏寶海灣"},
    ["Gear for special fights"]={deDE="Ausrüstung für besondere Kämpfe",frFR="Équipement pour combats particuliers",esES="Equipo para combates especiales",esMX="Equipo para combates especiales",itIT="Equipaggiamento per scontri speciali",ptBR="Equipamento para lutas especiais",ruRU="Снаряжение для особых боёв",koKR="특수 전투용 장비",zhCN="特殊战斗的装备",zhTW="特殊戰鬥的裝備"},
    ["Outdoor elite areas"]={deDE="Elitegebiete im Freien",frFR="Zones élites extérieures",esES="Zonas élite al aire libre",esMX="Zonas élite al aire libre",itIT="Zone élite all'aperto",ptBR="Áreas de elite ao ar livre",ruRU="Элитные зоны под открытым небом",koKR="야외 정예 지역",zhCN="野外精英区域",zhTW="野外精英區域"},
    ["Dungeon Set 2"]={deDE="Dungeon-Set 2",frFR="Ensemble de donjon 2",esES="Conjunto de mazmorra 2",esMX="Conjunto de calabozo 2",itIT="Set da spedizione 2",ptBR="Conjunto de masmorra 2",ruRU="Комплект подземелий 2",koKR="던전 세트 2",zhCN="地下城套装2",zhTW="地城套裝2"},
}) do
    for locale,text in pairs(texts) do
        A.locales[locale]=A.locales[locale] or {}
        A.locales[locale][key]=A.locales[locale][key] or text
    end
end
