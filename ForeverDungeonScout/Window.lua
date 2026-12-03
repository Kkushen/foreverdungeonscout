local _, A = ...
local L = A.L

-- Journal window: Blizzard's portrait frame with a breadcrumb bar and search box on top,
-- one inset holding the pages, and text tabs along the bottom. Its size is set in the options.
function A.ClampFrameHeight(height,scale)
    local screen=UIParent:GetHeight()/(scale or (A.frame and A.frame:GetScale()) or 1)*0.92
    return math.floor(math.max(A.FRAME_MIN_HEIGHT,math.min(math.max(A.FRAME_MIN_HEIGHT,screen),tonumber(height) or A.FRAME_HEIGHT))+0.5)
end

function A.ClampScale(scale)
    local fit=math.min(UIParent:GetWidth()/(A.FRAME_WIDTH+80),UIParent:GetHeight()/(A.FRAME_MIN_HEIGHT+40))
    return math.max(0.7,math.min(tonumber(scale) or 1,1.6,fit))
end

function A.Tip(owner,title,line)
    GameTooltip:SetOwner(owner,"ANCHOR_RIGHT")
    GameTooltip:SetText(title)
    if line and line~="" then GameTooltip:AddLine(line,1,1,1,true) end
    GameTooltip:Show()
end
function A.HideTip() GameTooltip:Hide() end

local function InnerEdges(frame)
    local left=A.TextureFromTemplate(frame,"BORDER","UI-Frame-InnerBotLeftCorner",-5)
    local right=A.TextureFromTemplate(frame,"BORDER","UI-Frame-InnerBotRight",-5)
    if not (left and right) then return end
    left:ClearAllPoints() left:SetPoint("BOTTOMLEFT",frame,"BOTTOMLEFT",-3,-3)
    right:ClearAllPoints() right:SetPoint("BOTTOMRIGHT",frame,"BOTTOMRIGHT",3,-3)
    local bottom=A.TextureFromTemplate(frame,"BORDER","_UI-Frame-InnerBotTile",-5)
    if bottom then bottom:ClearAllPoints() bottom:SetPoint("BOTTOMLEFT",left,"BOTTOMRIGHT") bottom:SetPoint("BOTTOMRIGHT",right,"BOTTOMLEFT") end
    local side=A.TextureFromTemplate(frame,"BORDER","!UI-Frame-InnerLeftTile",-5)
    if side then side:ClearAllPoints() side:SetPoint("TOPLEFT",frame,"TOPLEFT",-3,0) side:SetPoint("BOTTOMLEFT",left,"TOPLEFT") end
    side=A.TextureFromTemplate(frame,"BORDER","!UI-Frame-InnerRightTile",-5)
    if side then side:ClearAllPoints() side:SetPoint("TOPRIGHT",frame,"TOPRIGHT",3,0) side:SetPoint("BOTTOMRIGHT",right,"TOPRIGHT") end
end

local function CreateNavBar(f)
    local nav=A.CreateWithTemplate("Frame","ForeverDungeonScoutNavBar",f,"NavBarTemplate")
    nav:SetPoint("TOPLEFT",f,"TOPLEFT",61,-22)
    nav:SetPoint("TOPRIGHT",f,"TOPRIGHT",-232,-22)
    nav:SetHeight(34)
    InnerEdges(nav)
    if type(NavBar_Initialize)=="function" and nav.home then
        nav.ready=pcall(NavBar_Initialize,nav,"NavButtonTemplate",{name=L["Home"],OnClick=function() f:ShowHome() end},nav.home,nav.overflow)
    end
    if not nav.ready then
        -- Clients without the breadcrumb template: a Home button and the path as text.
        nav.homeButton=A.Button(nav,L["Home"],64,22)
        nav.homeButton:SetPoint("LEFT",nav,"LEFT",4,0)
        nav.homeButton:SetScript("OnClick",function() f:ShowHome() end)
        nav.path=nav:CreateFontString(nil,"OVERLAY","GameFontNormal")
        nav.path:SetPoint("LEFT",nav.homeButton,"RIGHT",8,0)
        nav.path:SetPoint("RIGHT",nav,"RIGHT",-6,0)
        nav.path:SetJustifyH("LEFT")
        nav.path:SetWordWrap(false)
    end
    nav.crumbs={}
    return nav
end

-- Breadcrumbs after Home: {name=, OnClick=, listFunc=}.
function A.SetCrumbs(crumbs)
    local nav=A.frame and A.frame.navBar
    if not nav then return end
    nav.crumbs=crumbs
    if nav.ready then
        pcall(NavBar_Reset,nav)
        for i,crumb in ipairs(crumbs) do
            pcall(NavBar_AddButton,nav,{id="fds"..i..(crumb.name or ""),name=crumb.name,OnClick=crumb.OnClick,listFunc=crumb.listFunc})
        end
    else
        local names={}
        for _,crumb in ipairs(crumbs) do names[#names+1]=crumb.name end
        nav.path:SetText(table.concat(names,"  ›  "))
    end
end

local function CreateSearchBox(f)
    local box=A.CreateWithTemplate("EditBox","ForeverDungeonScoutSearchBox",f,"SearchBoxTemplate","InputBoxTemplate")
    box:SetSize(206,20)
    box:SetPoint("TOPRIGHT",f,"TOPRIGHT",-16,-31)
    box:SetAutoFocus(false)
    box:SetMaxLetters(60)
    if box.Instructions then box.Instructions:SetText(L["Search dungeons, quests, items"]) end
    box:HookScript("OnTextChanged",function(self,user)
        local text=(self:GetText() or ""):lower():gsub("^%s+",""):gsub("%s+$","")
        if text==(A.searchText or "") then return end
        A.searchText=text~="" and text or nil
        if not A.searchText and A.ClearSearchCache then A.ClearSearchCache() end
        if A.searchText and f.section~="dungeons" and f.section~="elites" then f:ShowSection("dungeons") end
        if A.searchText and f.pageOpen then f:ShowHome(true) end
        -- Redraw once typing pauses for a moment, not on every key.
        local generation=(self.searchGeneration or 0)+1
        self.searchGeneration=generation
        local function Apply()
            if self.searchGeneration~=generation then return end
            if A.RefreshAreas then A.RefreshAreas() end
            if A.UpdateSearchPreview then A.UpdateSearchPreview() end
        end
        if C_Timer and C_Timer.After and A.searchText then C_Timer.After(0.12,Apply) else Apply() end
    end)
    -- Enter shows every result on the home page: the matching dungeons, then the items,
    -- quests and bosses with where they come from.
    box:HookScript("OnEnterPressed",function(self)
        self:ClearFocus()
        if A.HideSearchPreview then A.HideSearchPreview() end
        if A.searchText and f.pageOpen then f:ShowHome(true) end
    end)
    box:HookScript("OnEscapePressed",function(self) self:ClearFocus() if A.HideSearchPreview then A.HideSearchPreview() end end)
    box:HookScript("OnEditFocusGained",function() if A.UpdateSearchPreview then A.UpdateSearchPreview() end end)
    box:HookScript("OnEditFocusLost",function()
        local preview=f.searchPreview
        if preview and not (preview.IsMouseOver and preview:IsMouseOver()) then preview:Hide() end
    end)
    return box
end

-- Window size, from the options only: the new size is saved and applied after a reload, so
-- every page is laid out once at that size.
A.SCALE_STEPS={0.9,1,1.1,1.2,1.3}

-- Added to the game's popup table only as one new entry, never by replacing the table.
local RELOAD_DIALOG={
    text="Forever Dungeon Scout: %s",
    button1=ACCEPT or "Reload",button2=CANCEL or "Later",
    OnAccept=function() ReloadUI() end,
    timeout=0,whileDead=true,hideOnEscape=true,preferredIndex=3,
}

function A.SetWindowScale(value)
    value=A.ClampScale(value)
    if math.abs(value-(A.db.scale or 1))<0.001 then return end
    A.db.scale=value
    A.db.frameHeight=nil
    if A.frame and A.frame.UpdateOptions then A.frame.UpdateOptions() end
    if StaticPopupDialogs and not StaticPopupDialogs.FOREVER_DUNGEON_SCOUT_RELOAD then StaticPopupDialogs.FOREVER_DUNGEON_SCOUT_RELOAD=RELOAD_DIALOG end
    if StaticPopup_Show then StaticPopup_Show("FOREVER_DUNGEON_SCOUT_RELOAD",L["Reload the interface now to use the new window size?"]) end
end

function A.CreateUI()
    local f=A.CreateWithTemplate("Frame","ForeverDungeonScoutFrame",UIParent,"ButtonFrameTemplate","PortraitFrameTemplate")
    if ButtonFrameTemplate_HideButtonBar and f.Inset then pcall(ButtonFrameTemplate_HideButtonBar,f) end
    if f.SetTitle then f:SetTitle("Forever Dungeon Scout")
    elseif f.TitleText then f.TitleText:SetText("Forever Dungeon Scout")
    elseif f.TitleContainer and f.TitleContainer.TitleText then f.TitleContainer.TitleText:SetText("Forever Dungeon Scout") end
    local portrait=f.portrait or (f.PortraitContainer and f.PortraitContainer.portrait)
    if portrait then
        portrait:SetTexture(A.logoPath)
        -- Blizzard's portraits sit a little above the ring's centre.
        local point,relative,relativePoint,x,y=portrait:GetPoint(1)
        if point then portrait:ClearAllPoints() portrait:SetPoint(point,relative,relativePoint,(x or 0)-2,(y or 0)+4) end
    end
    local scale=A.ClampScale(A.db.scale)
    f:SetSize(A.FRAME_WIDTH,A.ClampFrameHeight(A.FRAME_HEIGHT,scale))
    f:SetPoint("CENTER")
    f:SetScale(scale)
    f:SetFrameStrata("DIALOG")
    if f.SetToplevel then f:SetToplevel(true) end
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart",f.StartMoving)
    f:SetScript("OnDragStop",f.StopMovingOrSizing)
    f:Hide()
    A.frame=f
    local close=f.CloseButton or CreateFrame("Button",nil,f,"UIPanelCloseButton")
    if not f.CloseButton then close:SetPoint("TOPRIGHT",f,"TOPRIGHT",4,5) end
    close:SetScript("OnClick",function() f:Hide() end)
    close:Show()
    f.close=close

    local inset=f.Inset or A.CreateWithTemplate("Frame",nil,f,"InsetFrameTemplate")
    inset:ClearAllPoints()
    inset:SetPoint("TOPLEFT",f,"TOPLEFT",4,-60)
    inset:SetPoint("BOTTOMRIGHT",f,"BOTTOMRIGHT",-6,5)
    inset:Show()
    f.Inset=inset
    f.background,f.backgroundLift,f.backgroundTone=A.PageBackground(inset)

    f.navBar=CreateNavBar(f)
    f.searchBox=CreateSearchBox(f)
    A.CreateHomePage(f)
    A.CreateDungeonPage(f)
    A.CreateOptions(f)
    f:HookScript("OnSizeChanged",function()
        if f.ApplyPanelLayout then f.ApplyPanelLayout() end
        if f.homePage and f.homePage.ApplyLayout then f.homePage.ApplyLayout() end
        if f.raidsPage and f.raidsPage.ApplyLayout then f.raidsPage.ApplyLayout() end
        if f.statsPage and f.statsPage.ApplyLayout then f.statsPage.ApplyLayout() end
    end)
    A.CreateNavigation(f)
    f:HookScript("OnHide",function() if A.HideSearchPreview then A.HideSearchPreview() end end)
    -- Escape closes the window. Out of combat not through UISpecialFrames: Blizzard's Escape
    -- handler would hide the window and run its OnHide scripts in the game's own code path,
    -- which taints the game menu that Escape opens next ("blocked by an AddOn" pop-up, which
    -- a controller can't dismiss). The window takes Escape itself and lets every other key
    -- through to the game. In combat the game won't let it hold keys back, so for the fight
    -- it joins UISpecialFrames like other addon windows and Escape closes it the usual way.
    if f.EnableKeyboard and f.SetPropagateKeyboardInput then
        f:EnableKeyboard(true)
        if not InCombatLockdown() then f:SetPropagateKeyboardInput(true) end
        f:SetScript("OnKeyDown",function(self,key)
            if InCombatLockdown() then return end
            if key=="ESCAPE" then
                self:SetPropagateKeyboardInput(false)
                self:Hide()
                return
            end
            self:SetPropagateKeyboardInput(true)
        end)
        f:HookScript("OnShow",function(self) if not InCombatLockdown() then self:SetPropagateKeyboardInput(true) end end)
    end
    local name=f:GetName()
    local function Listed() for i,v in ipairs(UISpecialFrames or {}) do if v==name then return i end end end
    local combat=CreateFrame("Frame")
    combat:RegisterEvent("PLAYER_REGEN_DISABLED")
    combat:RegisterEvent("PLAYER_REGEN_ENABLED")
    combat:SetScript("OnEvent",function(_,event)
        if event=="PLAYER_REGEN_DISABLED" then
            -- Still allowed here, just before the lockdown starts: hand every key to the game.
            if f.SetPropagateKeyboardInput then pcall(f.SetPropagateKeyboardInput,f,true) end
            if f.EnableKeyboard then pcall(f.EnableKeyboard,f,false) end
            if name and UISpecialFrames and not Listed() then tinsert(UISpecialFrames,name) end
        else
            local i=name and Listed() if i then table.remove(UISpecialFrames,i) end
            if f.EnableKeyboard then f:EnableKeyboard(true) end
            if f.SetPropagateKeyboardInput then f:SetPropagateKeyboardInput(true) end
        end
    end)
    A.CreateGamepad(f)
end
