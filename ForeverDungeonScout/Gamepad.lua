local _, A = ...
local L = A.L

-- Controller navigation for the guide window and the quest tracker. Built only
-- on Blizzard's native gamepad input: Frame:EnableGamePadButton with
-- OnGamePadButtonDown/Up, the client's own button names (PAD1, PADDUP, ...) and
-- keyboard-input propagation to hand every unused button back to the game.
-- The guide is navigable while it is open; the tracker only after the player
-- asks for it (key binding or /fds nav), so gameplay buttons are never taken
-- while nothing of ours is being used. Both stop in combat.
-- Targets are found at press time from whatever buttons are visible, so new or
-- pooled widgets need no registration; set `noGamepad=true` to skip one and
-- `fdsRightClick=true` to let X send it a right-click.

local VIEWS={"quests","prep","map","bosses"}
local SECTIONS={"dungeons","raids","reputation","pvp","extras","stats","options"}
-- Side tabs that LB/RB step through on pages that have them.
local PAGE_TABS={reputation={"all","side","raid","steam","world","pvp"},stats={"dungeons","runs","loot"}}
local DIRECTIONS={
    PADDUP={0,1},PADDDOWN={0,-1},PADDLEFT={-1,0},PADDRIGHT={1,0},
    -- Only sent when the player maps sticks to buttons (GamePadStickAxisButtons).
    PADLSTICKUP={0,1},PADLSTICKDOWN={0,-1},PADLSTICKLEFT={-1,0},PADLSTICKRIGHT={1,0},
}
local focus,ring,lastX,lastY
local scope -- nil: guide, "tracker": tracker navigation mode

-- Pure picker, kept separate for tests. Items are {x,y} centres in one space.
-- Prefers targets straight ahead; sideways offset costs more than distance.
function A.GamepadPick(from,items,dx,dy)
    local best,bestScore
    for _,item in ipairs(items) do
        if item~=from and (item.frame==nil or item.frame~=from.frame) then
            local vx,vy=item.x-from.x,item.y-from.y
            local along=vx*dx+vy*dy
            local across=math.abs(vx*dy-vy*dx)
            if along>1 then
                local score=along+across*2.5
                if not bestScore or score<bestScore then best,bestScore=item,score end
            end
        end
    end
    return best
end

function A.GamepadAvailable()
    if not A.db or A.db.controller==false then return false end
    local loaded=(C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
    if loaded and loaded("ConsolePort") then return false end
    if C_GamePad and C_GamePad.IsEnabled then return C_GamePad.IsEnabled() and true or false end
    return GetCVarBool and GetCVarBool("GamePadEnable") or false
end

local function Root() return scope=="tracker" and A.tracker or A.frame end

local function Rect(frame)
    local left,bottom,width,height=frame:GetRect()
    if not left then return end
    local scale=frame:GetEffectiveScale()
    return left*scale,bottom*scale,width*scale,height*scale
end

local function Collect(root,out)
    for _,child in ipairs({root:GetChildren()}) do
        if child:IsVisible() and not child.noGamepad then
            if child:IsObjectType("Button") and child:IsMouseEnabled() then
                local left,bottom,width,height=Rect(child)
                if left and width>2 and height>2 then
                    out[#out+1]={frame=child,x=left+width/2,y=bottom+height/2}
                end
            end
            Collect(child,out)
        end
    end
    return out
end

local function ScrollIntoView(frame)
    local parent=frame:GetParent()
    while parent and parent~=UIParent do
        if parent:IsObjectType("ScrollFrame") then
            local top,bottom=frame:GetTop(),frame:GetBottom()
            local viewTop,viewBottom=parent:GetTop(),parent:GetBottom()
            if top and viewTop then
                local ratio=frame:GetEffectiveScale()/parent:GetEffectiveScale()
                top,bottom=top*ratio,bottom*ratio
                local offset=parent:GetVerticalScroll()
                if top>viewTop then offset=offset-(top-viewTop)-6
                elseif bottom<viewBottom then offset=offset+(viewBottom-bottom)+6 end
                parent:SetVerticalScroll(math.max(0,math.min(parent:GetVerticalScrollRange(),offset)))
                if parent.SyncScrollBar then parent:SyncScrollBar() end
            end
        end
        parent=parent:GetParent()
    end
end

local function Ring()
    if ring then return ring end
    ring=CreateFrame("Frame",nil,UIParent)
    ring:EnableMouse(false)
    local glow=ring:CreateTexture(nil,"OVERLAY")
    glow:SetAllPoints(ring)
    glow:SetColorTexture(1,0.82,0.3,0.14)
    glow:SetBlendMode("ADD")
    for _,edge in ipairs({{"TOPLEFT","TOPRIGHT",nil,2},{"BOTTOMLEFT","BOTTOMRIGHT",nil,2},{"TOPLEFT","BOTTOMLEFT",2},{"TOPRIGHT","BOTTOMRIGHT",2}}) do
        local line=ring:CreateTexture(nil,"OVERLAY",nil,1)
        line:SetColorTexture(1,0.82,0.25,0.95)
        line:SetPoint(edge[1],ring,edge[1])
        line:SetPoint(edge[2],ring,edge[2])
        if edge[3] then line:SetWidth(edge[3]) else line:SetHeight(edge[4]) end
    end
    return ring
end

local function SetFocus(target)
    if focus==target then return end
    local previous=focus
    focus=target
    if previous then
        local leave=previous:GetScript("OnLeave")
        if leave then leave(previous,true) end
    end
    if not target then
        if ring then ring:Hide() end
        return
    end
    ScrollIntoView(target)
    local r=Ring()
    r:SetParent(target)
    r:ClearAllPoints()
    r:SetPoint("TOPLEFT",target,"TOPLEFT",-2,2)
    r:SetPoint("BOTTOMRIGHT",target,"BOTTOMRIGHT",2,-2)
    r:SetFrameStrata(target:GetFrameStrata())
    r:SetFrameLevel(target:GetFrameLevel()+6)
    r:Show()
    local left,bottom,width,height=Rect(target)
    if left then lastX,lastY=left+width/2,bottom+height/2 end
    local enter=target:GetScript("OnEnter")
    if enter then enter(target,true) end
end

local function TopLeft(items,skip)
    local best,bestScore
    for _,item in ipairs(items) do
        if not (skip and skip[item.frame]) then
            local score=item.x-item.y*2
            if not bestScore or score<bestScore then best,bestScore=item.frame,score end
        end
    end
    return best
end

-- Starting point: the selected dungeon or the first tracker quest, else top-left.
local function DefaultFocus(items)
    if scope=="tracker" then
        local t=A.tracker
        local skip={}
        if t.collapse then skip[t.collapse]=true end
        if t.close then skip[t.close]=true end
        return TopLeft(items,skip) or TopLeft(items)
    end
    local f=A.frame
    if (f.section=="dungeons" or f.section=="elites") and not f.pageOpen and f.areaChild.rows then
        for _,row in ipairs(f.areaChild.rows) do
            if row.area.id==A.selected and row:IsVisible() then return row end
        end
    end
    return TopLeft(items)
end

local function Nearest(items,x,y)
    local best,bestDistance
    for _,item in ipairs(items) do
        local distance=(item.x-x)^2+(item.y-y)^2
        if not bestDistance or distance<bestDistance then best,bestDistance=item.frame,distance end
    end
    return best
end

-- After a click or view change the widgets may be rebuilt; keep the focus close.
local function Revalidate()
    if not focus then return end
    if focus:IsVisible() then local keep=focus SetFocus(nil) SetFocus(keep) return end
    local items=Collect(Root(),{})
    local target=lastX and Nearest(items,lastX,lastY) or DefaultFocus(items)
    focus=nil
    SetFocus(target)
end

local function Later(fn) if C_Timer and C_Timer.After then C_Timer.After(0,fn) else fn() end end

local function Move(dx,dy)
    local items=Collect(Root(),{})
    if not focus or not focus:IsVisible() then
        focus=nil
        SetFocus(lastX and Nearest(items,lastX,lastY) or DefaultFocus(items))
        return
    end
    local left,bottom,width,height=Rect(focus)
    if not left then return end
    local target=A.GamepadPick({frame=focus,x=left+width/2,y=bottom+height/2},items,dx,dy)
    if target then SetFocus(target.frame) end
end

local function Activate(mouse)
    if not focus or not focus:IsVisible() then Move(0,0) return end
    if focus.IsEnabled and not focus:IsEnabled() then return end
    focus:Click(mouse or "LeftButton")
    Later(Revalidate)
end

local function StepView(delta)
    local f=A.frame
    if f.section=="raids" then A.RaidToggleIDs() Later(Revalidate) return end
    local keys=PAGE_TABS[f.section]
    local page=f.section=="reputation" and f.reputationPage or f.section=="stats" and f.statsPage
    if keys and page and page.tabs then
        local current=f.section=="reputation" and (A.db.repCategory or "all") or (A.db.statsTab or "dungeons")
        local index=1
        for i,key in ipairs(keys) do if key==current then index=i end end
        local tab=page.tabs[keys[(index-1+delta)%#keys+1]]
        if tab then tab:Click("LeftButton") end
        Later(Revalidate)
        return
    end
    -- The Extras card page has no side tabs.
    if f.section=="extras" then return end
    -- Extras: LB/RB step through Reals, Situational and Elite Zones.
    if A.InExtras and A.InExtras[f.section] and not f.pageOpen then
        local index=1
        for i,key in ipairs(A.EXTRAS) do if key==f.section then index=i end end
        f:ShowSection(A.EXTRAS[(index-1+delta)%#A.EXTRAS+1])
        Later(Revalidate)
        return
    end
    if f.section~="dungeons" and f.section~="elites" and f.section~="t05" then f:ShowSection("dungeons") end
    if not f.pageOpen then
        local area=A.CurrentArea()
        if area then A.SelectArea(area) end
        Later(Revalidate)
        return
    end
    local area=A.CurrentArea()
    local views=(area and area.kind=="chain") and {"quests","gear"} or (area and area.kind=="outdoor") and {"quests","prep","map"} or VIEWS
    local index=1
    for i,view in ipairs(views) do if view==A.view then index=i end end
    local nextView=views[(index-1+delta)%#views+1]
    f.viewTabs[nextView]:Click("LeftButton")
    Later(Revalidate)
end

local function StepArea(delta)
    local f=A.frame
    if f.section=="raids" then A.RaidStep(delta) Later(Revalidate) return end
    if f.section~="dungeons" and f.section~="elites" then f:ShowSection("dungeons") end
    if not f.areaChild.order then A.RefreshAreas() end
    local cards=f.areaChild.order or {}
    if #cards==0 then return end
    -- Dungeon cards only; a search can also show faction and raid cards.
    local areas={}
    for _,card in ipairs(cards) do if card.area then areas[#areas+1]=card.area end end
    if #areas==0 then return end
    local index=0
    for i,area in ipairs(areas) do if area.id==A.selected then index=i end end
    A.SelectArea(areas[math.max(1,math.min(#areas,index+delta))])
    Later(Revalidate)
end

local function StepSection()
    local f=A.frame
    local keys={}
    for _,key in ipairs(SECTIONS) do if f.sideTabs[key] then keys[#keys+1]=key end end
    local index=0
    local current=A.InExtras and A.InExtras[f.section] and "extras" or f.section
    for i,key in ipairs(keys) do if key==current then index=i end end
    f.sideTabs[keys[index%#keys+1]]:Click("LeftButton")
    SetFocus(nil)
    lastX=nil
    Later(function() Move(0,0) end)
end

local function TrackerButton(button)
    local t=A.tracker
    local direction=DIRECTIONS[button]
    if direction then Move(direction[1],direction[2]) return true end
    if button=="PAD1" then Activate("LeftButton") return true end
    if button=="PAD3" then Activate("RightButton") return true end
    if button=="PAD4" then t.collapse:Click("LeftButton") Later(Revalidate) return true end
    if button=="PAD2" then A.GamepadTrackerMode(false) return true end
    return false
end

-- Returns true when the button was used, so it is not passed on to the game.
function A.GamepadButton(button)
    if A.BindingCaptureActive and A.BindingCaptureActive() then return true end
    if scope=="tracker" then return TrackerButton(button) end
    local f=A.frame
    if not f or not f:IsShown() then return false end
    local direction=DIRECTIONS[button]
    if direction then Move(direction[1],direction[2]) return true end
    if button=="PAD1" then Activate() return true end
    if button=="PAD2" then
        local sub=f.pageOpen or (f.section=="raids" and f.raidsPage.detailOpen) or (f.section=="reputation" and f.reputationPage.detailOpen)
            or (f.section=="stats" and (f.statsPage.selected or f.statsPage.selectedRun))
        if sub then f:ShowHome(true) SetFocus(nil)
        elseif f.section~="dungeons" then f:ShowSection("dungeons") SetFocus(nil)
        else f:Hide() end
        return true
    end
    if button=="PAD3" then
        if focus and focus.fdsRightClick and focus:IsVisible() then Activate("RightButton")
        elseif (f.section=="dungeons" or f.section=="elites") and f.wanted:IsVisible() then f.wanted:Click("LeftButton") end
        return true
    end
    if button=="PAD4" then StepSection() return true end
    if button=="PADLSHOULDER" then StepView(-1) return true end
    if button=="PADRSHOULDER" then StepView(1) return true end
    if button=="PADLTRIGGER" then StepArea(-1) return true end
    if button=="PADRTRIGGER" then StepArea(1) return true end
    return false
end

-- Native capture frame on `owner`; `wanted()` says whether it should listen.
local function CaptureFrame(owner,wanted)
    local pad=CreateFrame("Frame",nil,owner)
    pad:SetAllPoints(owner)
    if not (pad.EnableGamePadButton and pad.SetPropagateKeyboardInput) then return pad end
    function pad:Update()
        if InCombatLockdown() then return end
        self:SetPropagateKeyboardInput(true)
        self:EnableGamePadButton(wanted() and true or false)
    end
    pad:SetScript("OnGamePadButtonDown",function(self,button)
        if InCombatLockdown() then return end
        self:SetPropagateKeyboardInput(not A.GamepadButton(button))
    end)
    pad:SetScript("OnGamePadButtonUp",function(self)
        if not InCombatLockdown() then self:SetPropagateKeyboardInput(true) end
    end)
    return pad
end

local function UpdateAll()
    local f,t=A.frame,A.tracker
    if f and f.gamepad and f.gamepad.Update then f.gamepad:Update() end
    if t and t.gamepad and t.gamepad.Update then t.gamepad:Update() end
    if scope~="tracker" and not (f and f:IsShown() and A.GamepadAvailable()) then SetFocus(nil) end
end
A.UpdateGamepad=UpdateAll

function A.GamepadTrackerActive() return scope=="tracker" end

function A.GamepadTrackerMode(on)
    local t=A.tracker
    if on then
        if InCombatLockdown() then A.Say(L["Leave combat to navigate the tracker."]) return end
        if not t then return end
        if not t:IsShown() then
            A.db.trackerHidden=false
            A.RefreshTracker()
            if not t:IsShown() then A.Say(L["Tick \"Show in quest tracker\" on a dungeon to see its quests here."]) return end
        end
        A.CreateTrackerGamepad(t)
        SetFocus(nil)
        scope="tracker"
        lastX=nil
        UpdateAll()
        Move(0,0)
        A.Say(L["Tracker navigation: A opens in the guide, X sets the map pin, Y collapses, B exits."])
    elseif scope=="tracker" then
        SetFocus(nil)
        scope=nil
        lastX=nil
        UpdateAll()
    end
end

function A.CreateTrackerGamepad(t)
    if t.gamepad then return end
    t.gamepad=CaptureFrame(t,function() return scope=="tracker" and t:IsShown() and A.GamepadAvailable() end)
    t:HookScript("OnHide",function() A.GamepadTrackerMode(false) end)
end

function A.CreateGamepad(f)
    f.gamepad=CaptureFrame(f,function() return scope~="tracker" and f:IsShown() and A.GamepadAvailable() end)
    f:HookScript("OnShow",UpdateAll)
    f:HookScript("OnHide",UpdateAll)
    local events=f.gamepad
    for _,event in ipairs({"PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED","GAME_PAD_CONNECTED","GAME_PAD_DISCONNECTED","GAME_PAD_ACTIVE_CHANGED","CVAR_UPDATE"}) do
        pcall(events.RegisterEvent,events,event)
    end
    events:SetScript("OnEvent",function(_,event)
        if event=="PLAYER_REGEN_DISABLED" then
            SetFocus(nil)
            scope=nil
            if not InCombatLockdown() then
                for _,owner in ipairs({A.frame,A.tracker}) do
                    local pad=owner and owner.gamepad
                    if pad and pad.EnableGamePadButton then pad:SetPropagateKeyboardInput(true) pad:EnableGamePadButton(false) end
                end
            end
        else UpdateAll() end
    end)
    if A.tracker then A.CreateTrackerGamepad(A.tracker) end
    UpdateAll()
end

-- Native way onto the controller: two account macros the player places on a
-- controller action bar (Game Menu › Macros). Blizzard's Start ring has no
-- addon entry point; editing its tables would taint the controller UI.
local MACROS={
    {"FDS Guide","INV_Misc_Book_09","/fds"},
    {"FDS Tracker","INV_Misc_Map_01","/fds nav"},
}
function A.CreateControllerMacros()
    if InCombatLockdown() then A.Say(L["Leave combat to create macros."]) return end
    if not (CreateMacro and GetMacroIndexByName) then return end
    local missing=false
    for _,macro in ipairs(MACROS) do
        if GetMacroIndexByName(macro[1])==0 and not pcall(CreateMacro,macro[1],macro[2],macro[3],false) then missing=true end
    end
    if missing then A.Say(L["No free account macro slot. Free one in Game Menu › Macros and try again."]) return end
    A.Say(L["Macros ready: FDS Guide (/fds) and FDS Tracker (/fds nav). Place them on a controller action bar from Game Menu › Macros."])
end
