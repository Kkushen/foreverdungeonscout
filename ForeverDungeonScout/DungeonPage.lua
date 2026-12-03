local _, A = ...
local L = A.L

-- One dungeon (or elite zone): a header band with its picture, name and numbers, a gold
-- rule, a section bar, and the journal's side tabs (Quests, Prep, Map, Loot) on the right.
local HEADER_HEIGHT=66
local PANES_TOP=3+HEADER_HEIGHT+8

function A.ShadeLeft(texture,left,right)
    texture:SetColorTexture(1,1,1,1)
    if texture.SetGradient and CreateColor and pcall(texture.SetGradient,texture,"HORIZONTAL",CreateColor(0,0,0,left),CreateColor(0,0,0,right)) then return end
    if texture.SetGradientAlpha and pcall(texture.SetGradientAlpha,texture,"HORIZONTAL",0,0,0,left,0,0,0,right) then return end
    texture:SetColorTexture(0,0,0,(left+right)/2)
end

-- Square button with a map on it (the dungeon header's entrance button); pooled when `kind`.
local function SetupMapButton(button,size)
    button:SetSize(size,size)
    if button.icon then button.icon:Hide() end
    button.map=button:CreateTexture(nil,"OVERLAY")
    button.map:SetTexture("Interface\\Icons\\INV_Misc_Map_01")
    button.map:SetTexCoord(0.08,0.92,0.08,0.92)
    local inset=math.floor(size/6)
    button.map:SetPoint("TOPLEFT",button,"TOPLEFT",inset,-inset)
    button.map:SetPoint("BOTTOMRIGHT",button,"BOTTOMRIGHT",-inset,inset)
    return button
end
function A.MapButton(parent,size)
    return SetupMapButton(A.CreateWithTemplate("Button",nil,parent,"UIPanelSquareButton","UIPanelButtonTemplate"),size or 24)
end
-- Pooled map button for rebuilt content: clicking shows `position` labelled `label`.
function A.PoolMapButton(parent,size,title,label,position)
    size=size or 22
    local button=A.Acquire(parent,"mapButton"..size,function(p) return A.MapButton(p,size) end)
    button.tipTitle=title
    button:SetScript("OnClick",function() A.ShowMap(position,label) end)
    button:SetScript("OnEnter",function(self) A.Tip(self,title,label) end)
    button:SetScript("OnLeave",A.HideTip)
    return button
end

local TABS={
    {key="quests",label="Quests",icon="INV_Misc_Book_09",atlas="QuestNormal",file="Interface\\GossipFrame\\AvailableQuestIcon"},
    {key="prep",label="Prep",icon="Trade_Engineering",atlas="Dungeon",file="Interface\\GossipFrame\\PetitionGossipIcon"},
    {key="map",label="Map",icon="INV_Misc_Map_01",atlas="Waypoint-MapPin-Tracked",file="Interface\\Icons\\INV_Misc_Map_01"},
    {key="bosses",label="Loot",icon="INV_Box_02",piece="Tab-LootIcon"},
    -- Only on the Tier 0.5 page, in place of Prep.
    {key="gear",label="Gear",icon="INV_Chest_Plate04"},
}

-- Journal side tab on the right edge of the window; info={label,atlas,file,files,piece,round}.
function A.CreateSideTab(f,parent,info,index)
    local tab=CreateFrame("Button",nil,parent)
    tab:SetSize(63,57)
    -- The tab picture is transparent for its first 11 px; this puts its edge on the window border.
    tab:SetPoint("TOPLEFT",f,"TOPRIGHT",-18,-64-(index-1)*55)
    A.ButtonArt(tab,"Tab-UnSelected","Tab-Selected","Tab-Highlight")
    tab.title=L[info.label]
    if info.icon then
        -- A large, colourful icon that fills the tab, as Blizzard's own side tabs do.
        tab.iconOff=tab:CreateTexture(nil,"OVERLAY")
        tab.iconOff:SetSize(40,40)
        tab.iconOff:SetPoint("RIGHT",tab,"RIGHT",-9,1)
        tab.iconOff:SetTexture((type(info.icon)=="number" or info.icon:find("[\\/]")) and info.icon or ("Interface\\Icons\\"..info.icon))
        tab.iconOff:SetTexCoord(0.07,0.93,0.07,0.93)
        tab.big=true
        tab.iconGlow=tab:CreateTexture(nil,"OVERLAY",nil,1)
        tab.iconGlow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
        tab.iconGlow:SetBlendMode("ADD")
        tab.iconGlow:SetVertexColor(1,0.82,0.3,0.9)
        tab.iconGlow:SetSize(70,70)
        tab.iconGlow:SetPoint("CENTER",tab.iconOff,"CENTER",0,0)
        tab.iconGlow:Hide()
    elseif info.piece and info.plain then
        -- One picture at the size of the others, greyed out like them when not selected.
        tab.iconOff=tab:CreateTexture(nil,"OVERLAY")
        A.Art(tab.iconOff,info.piece.."-Selected")
        tab.iconOff:SetSize(30,27)
        tab.iconOff:SetPoint("RIGHT",tab,"RIGHT",-15,1)
    elseif info.piece then
        tab.iconOff=tab:CreateTexture(nil,"OVERLAY")
        A.Art(tab.iconOff,info.piece.."-UnSelected")
        tab.iconOff:SetPoint("RIGHT",tab,"RIGHT",-6,0)
        tab.iconOn=tab:CreateTexture(nil,"OVERLAY")
        A.Art(tab.iconOn,info.piece.."-Selected")
        tab.iconOn:SetPoint("CENTER",tab.iconOff,"CENTER")
    else
        tab.iconOff=tab:CreateTexture(nil,"OVERLAY")
        tab.iconOff:SetSize(28,28)
        tab.iconOff:SetPoint("RIGHT",tab,"RIGHT",-16,1)
        if info.files then
            -- The first picture this client has.
            for _,file in ipairs(info.files) do
                if tab.iconOff:SetTexture(file)~=false then break end
            end
        elseif info.round and SetPortraitToTexture and pcall(SetPortraitToTexture,tab.iconOff,info.round) then
            tab.iconOff:SetSize(30,30)
        else
            A.SetAtlasOr(tab.iconOff,info.atlas,info.file or info.round)
        end
    end
    tab.alert=tab:CreateTexture(nil,"OVERLAY",nil,2)
    tab.alert:SetSize(14,14)
    tab.alert:SetPoint("TOPRIGHT",tab,"TOPRIGHT",-6,-6)
    A.SetAtlasOr(tab.alert,"QuestNormal","Interface\\GossipFrame\\AvailableQuestIcon")
    tab.alert:Hide()
    function tab:SetSelected(selected)
        self.isSelected=selected
        A.Art(self:GetNormalTexture(),selected and "Tab-Selected" or "Tab-UnSelected",true)
        if self.big then
            -- Always in colour; the open tab is brighter and wears a gold edge.
            self.iconOff:SetVertexColor(selected and 1 or 0.62,selected and 1 or 0.62,selected and 1 or 0.62)
            self.iconGlow:SetShown(selected and true or false)
        elseif self.iconOn then
            self.iconOn:SetShown(selected)
            self.iconOff:SetShown(not selected)
        else
            self.iconOff:SetDesaturated(not selected)
            self.iconOff:SetAlpha(selected and 1 or 0.8)
        end
    end
    function tab:SetAlert(on,line) self.alert:SetShown(on) self.alertLine=line end
    -- Older callers set a label; the tab keeps it for its tooltip.
    function tab:SetText(text) self.title=text end
    function tab:GetText() return self.title end
    tab:SetScript("OnEnter",function(self) A.Tip(self,self.title,self.alertLine) end)
    tab:SetScript("OnLeave",A.HideTip)
    tab:SetSelected(false)
    return tab
end

local function ConfigureDivider(f,handle,apply,splitKey,maxTop)
    handle.noGamepad=true
    handle:SetFrameLevel(f.dungeonPage:GetFrameLevel()+5)
    local rule=A.GoldRule(handle)
    rule:SetPoint("LEFT",handle,"LEFT",40,0)
    rule:SetPoint("RIGHT",handle,"RIGHT",-40,0)
    handle:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight","ADD")
    handle:SetScript("OnEnter",function(self) A.Tip(self,L["Drag to resize the upper and lower panels"],L["Right-click to restore the default split."]) end)
    handle:SetScript("OnLeave",A.HideTip)
    local function Stop(self) self:SetScript("OnUpdate",nil) self.dragging=nil end
    handle:SetScript("OnMouseDown",function(self,button)
        if button=="RightButton" then Stop(self) A.db[splitKey()]=nil apply() return end
        if button~="LeftButton" then return end
        GameTooltip:Hide()
        self.dragging=true
        local _,startY=GetCursorPosition()
        local initial=f.questPanel:GetHeight()
        self:SetScript("OnUpdate",function(h)
            if not IsMouseButtonDown("LeftButton") then Stop(h) return end
            local _,y=GetCursorPosition()
            A.db[splitKey()]=math.max(80,math.min(maxTop(),initial+(startY-y)/f:GetEffectiveScale()))
            apply()
        end)
    end)
    handle:SetScript("OnMouseUp",Stop)
    handle:SetScript("OnHide",Stop)
end

local function Pane(f,parent)
    local panel=CreateFrame("Frame",nil,parent)
    panel.flat=true
    local scroll=A.CreateScrollFrame(panel)
    scroll:SetPoint("TOPLEFT",panel,"TOPLEFT",2,-2)
    scroll:SetPoint("BOTTOMRIGHT",panel,"BOTTOMRIGHT",-16,2)
    local child=CreateFrame("Frame",nil,scroll)
    child:SetSize(560,1)
    scroll:SetScrollChild(child)
    return panel,scroll,child
end

function A.CreateDungeonPage(f)
    local page=CreateFrame("Frame",nil,f.Inset)
    page:SetAllPoints(f.Inset)
    page:Hide()
    f.dungeonPage=page

    local header=CreateFrame("Frame",nil,page)
    header:SetPoint("TOPLEFT",page,"TOPLEFT",3,-3)
    header:SetPoint("TOPRIGHT",page,"TOPRIGHT",-3,-3)
    header:SetHeight(HEADER_HEIGHT)
    f.header=header
    header.art=header:CreateTexture(nil,"BACKGROUND",nil,1)
    header.art:SetAllPoints(header)
    header.shade=header:CreateTexture(nil,"BACKGROUND",nil,2)
    header.shade:SetAllPoints(header)
    A.ShadeLeft(header.shade,0.92,0.45)
    f.headerRule=A.GoldRule(page)
    f.headerRule:SetPoint("TOPLEFT",header,"BOTTOMLEFT",0,1)
    f.headerRule:SetPoint("TOPRIGHT",header,"BOTTOMRIGHT",0,1)

    f.title=header:CreateFontString(nil,"OVERLAY",A.FontObject("GameFontNormalHuge","GameFontNormalLarge"))
    f.title:SetPoint("TOPLEFT",header,"TOPLEFT",16,-9)
    f.title:SetWidth(330)
    f.title:SetJustifyH("LEFT")
    f.title:SetWordWrap(false)
    -- Second row: where it is (with the map button), level and XP in the middle, progress
    -- and the tracker box on the right.
    f.zone=header:CreateFontString(nil,"OVERLAY","GameFontHighlight")
    f.zone:SetPoint("BOTTOMLEFT",header,"BOTTOMLEFT",17,11)
    f.zone:SetJustifyH("LEFT")
    f.zone:SetWordWrap(false)
    f.zone:SetTextColor(0.85,0.8,0.7)
    f.entrance=A.MapButton(header,24)
    f.entrance:SetPoint("LEFT",f.zone,"RIGHT",6,0)
    f.entrance:SetScript("OnEnter",function(self) A.Tip(self,A.frame.section=="elites" and L["Show elite area on map"] or L["Show dungeon entrance on map"],L["Shift-click to post the location in chat."]) end)
    f.entrance:SetScript("OnLeave",A.HideTip)
    f.entrance:SetScript("OnClick",function()
        local area=A.CurrentArea()
        if not area then return end
        if area.entrance then
            A.ShowMap(area.entrance,area.kind=="outdoor" and A.AreaName(area) or L["%s entrance"]:format(A.AreaName(area)))
            if IsShiftKeyDown() then A.ShareWaypoint() end
        elseif area.kind=="outdoor" and area.uiMapId then
            -- A pin in the middle of the zone; the addon never opens the world map itself.
            A.ShowMap({area.uiMapId,50,50},A.AreaName(area))
        end
    end)

    -- Middle: level on top, quest XP below.
    f.levelText=header:CreateFontString(nil,"OVERLAY","GameFontNormalLarge")
    f.levelText:SetPoint("TOP",header,"TOP",70,-11)
    f.xp=header:CreateFontString(nil,"OVERLAY","GameFontHighlight")
    f.xp:SetPoint("TOP",f.levelText,"BOTTOM",0,-5)
    f.xp:SetWordWrap(false)

    -- Right: the tracker box on top, the preparation count below.
    f.wantedLabel=header:CreateFontString(nil,"OVERLAY","GameFontHighlight")
    f.wantedLabel:SetPoint("TOPRIGHT",header,"TOPRIGHT",-14,-14)
    f.wantedLabel:SetJustifyH("RIGHT")
    f.wanted=CreateFrame("CheckButton",nil,header,"UICheckButtonTemplate")
    f.wanted:SetSize(26,26)
    f.wanted:SetPoint("RIGHT",f.wantedLabel,"LEFT",-1,0)
    f.wanted:SetScript("OnClick",function(self)
        local area=A.CurrentArea()
        if area then
            -- One dungeon in the tracker at a time.
            if self:GetChecked() then
                wipe(A.db.wanted)
                A.db.wanted[area.id]=true
                A.db.trackerArea=area.id
                A.db.trackerHidden=false
                -- Inside another dungeon: show this one now; the run comes back when you leave.
                if A.TrackerOverride then A.TrackerOverride(area.id) end
            else
                A.db.wanted[area.id]=nil
            end
            A.Refresh()
        end
    end)
    f.wanted:SetScript("OnEnter",function(self) A.Tip(self,L["Show in quest tracker"],L["Adds a small quest tracker on the right side of your screen with this dungeon's quests and their next steps. Only one dungeon is tracked at a time."]) end)
    f.wanted:SetScript("OnLeave",A.HideTip)
    f.progressText=header:CreateFontString(nil,"OVERLAY","GameFontHighlight")
    f.progressText:SetPoint("TOPRIGHT",f.wantedLabel,"BOTTOMRIGHT",0,-10)
    f.progressText:SetJustifyH("RIGHT")

    local panel,scroll,child=Pane(f,page)
    f.questPanel,f.questScroll,f.questChild=panel,scroll,child
    f.empty=panel:CreateFontString(nil,"OVERLAY","GameFontDisable")
    f.empty:SetPoint("TOPLEFT",panel,"TOPLEFT",15,-20)
    f.empty:SetWidth(540)
    f.empty:SetJustifyH("LEFT")
    local detail,detailScroll,detailChild=Pane(f,page)
    f.detail,f.detailScroll,f.detailChild=detail,detailScroll,detailChild
    detailChild:SetHeight(150)
    A.CreateDungeonMapUI(f)

    f.viewTabs={}
    for i,info in ipairs(TABS) do
        local tab=A.CreateSideTab(f,page,info,i)
        f.viewTabs[info.key]=tab
        tab:SetScript("OnClick",function()
            if info.key=="bosses" then A.selectedBoss=1 f.detailScroll:SetVerticalScroll(0) end
            A.view=info.key
            A.Refresh()
        end)
    end
    f.questsTab,f.prepTab,f.mapTab,f.bossesTab=f.viewTabs.quests,f.viewTabs.prep,f.viewTabs.map,f.viewTabs.bosses

    local divider=CreateFrame("Button",nil,page)
    f.horizontalDivider=divider
    local function SplitKey() return "topHeight" end
    local function ContentHeight() return math.max(160,page:GetHeight()-PANES_TOP-6) end
    local function SplitDefault() return math.floor(ContentHeight()*0.58) end
    local function MaxTop() return math.max(80,ContentHeight()-90) end
    local function ApplyPanelLayout()
        local width=math.max(300,page:GetWidth()-16)
        local topHeight=math.max(80,math.min(MaxTop(),tonumber(A.db[SplitKey()]) or SplitDefault()))
        f.layoutView=A.view
        panel:ClearAllPoints()
        detail:ClearAllPoints()
        divider:ClearAllPoints()
        if A.view=="bosses" then
            -- Journal layout: boss buttons on the left, the selected boss's loot on the right.
            local listWidth=272
            panel:SetPoint("TOPLEFT",page,"TOPLEFT",8,-PANES_TOP)
            panel:SetPoint("BOTTOMLEFT",page,"BOTTOMLEFT",8,6)
            panel:SetWidth(listWidth)
            detail:SetPoint("TOPLEFT",page,"TOPLEFT",8+listWidth+12,-PANES_TOP)
            detail:SetPoint("BOTTOMRIGHT",page,"BOTTOMRIGHT",-8,6)
            child:SetWidth(listWidth-20)
            detailChild:SetWidth(width-listWidth-12-20)
            divider:SetPoint("TOPLEFT",page,"TOPLEFT",8,-PANES_TOP)
            divider:SetSize(1,1)
        else
            panel:SetPoint("TOPLEFT",page,"TOPLEFT",8,-PANES_TOP)
            panel:SetWidth(width)
            if A.view=="quests" or A.view=="gear" then panel:SetPoint("BOTTOMLEFT",page,"BOTTOMLEFT",8,6) else panel:SetHeight(topHeight) end
            detail:SetPoint("TOPLEFT",page,"TOPLEFT",8,-PANES_TOP-topHeight-10)
            detail:SetPoint("BOTTOMLEFT",page,"BOTTOMLEFT",8,6)
            detail:SetWidth(width)
            child:SetWidth(width-20)
            detailChild:SetWidth(width-20)
            divider:SetPoint("TOPLEFT",page,"TOPLEFT",8,-PANES_TOP-topHeight-1)
            divider:SetSize(width,8)
        end
        for _,s in ipairs({scroll,detailScroll}) do
            s:UpdateScrollChildRect()
            s:SetVerticalScroll(math.min(s:GetVerticalScroll(),math.max(0,s:GetVerticalScrollRange())))
        end
    end
    ConfigureDivider(f,divider,ApplyPanelLayout,SplitKey,MaxTop)
    f.ApplyPanelLayout=ApplyPanelLayout
    ApplyPanelLayout()
    return page
end


-- Header and section bar for the open area.
function A.PaintDungeonHeader(area)
    local f=A.frame
    local header=f.header
    A.SetAreaArt(header.art,area,math.max(300,header:GetWidth()),HEADER_HEIGHT,0.42)
    header.art:SetAlpha(0.75)
    f.title:SetText(A.AreaName(area))
    local color=area.color or "d5b773"
    f.title:SetTextColor(tonumber(color:sub(1,2),16)/255,tonumber(color:sub(3,4),16)/255,tonumber(color:sub(5,6),16)/255)
    f.zone:SetText(A.ZoneLine(area))
    local low,high=A.DungeonLevelRange(area)
    f.levelText:SetText(low and (L["Level"].." "..low.."–"..high) or "")
    local total,known=A.BaseXP(area)
    f.xp:SetText(known>0 and (L["Quest XP: "]..A.FormatXP(total)) or L["Quest XP: —"])
    local prepared,count,phase=A.DungeonProgress(area)
    f.progressText:SetText(count>0 and (A.ProgressColor(phase)..L["%d/%d prepared"]:format(prepared,count).."|r") or "")
    f.wanted:SetChecked(A.db.wanted[area.id]==true)
    f.wantedLabel:SetText(L["Show in quest tracker"])
    f.entrance:SetEnabled(area.entrance~=nil or (area.kind=="outdoor" and area.uiMapId~=nil))
    f.zone:SetWidth(math.min(300,f.zone:GetStringWidth()+2))
end
