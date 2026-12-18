local _, A = ...
local L = A.L

-- "Close in combat": on by default when the game's controller support is on (a controller
-- can't close the window mid-fight), off otherwise. A choice made in the options wins.
function A.CombatHide()
    if not A.db then return false end
    if A.db.combatHide~=nil then return A.db.combatHide==true end
    if C_GamePad and C_GamePad.IsEnabled then return C_GamePad.IsEnabled() and true or false end
    return GetCVarBool and GetCVarBool("GamePadEnable") or false
end

function A.ToggleGuide()
    if not A.frame then return end
    if A.frame:IsShown() then A.frame:Hide() A.openAfterCombat=nil return end
    -- With "Close in combat" on, the guide waits until the fight is over.
    if InCombatLockdown() and A.CombatHide() then
        A.openAfterCombat=not A.openAfterCombat or nil
        A.Say(A.openAfterCombat and L["Opens after combat."] or L["Will not open after combat."])
        return
    end
    A.frame:Show()
    -- Just entered a dungeon: open its page once; after that the guide stays where you leave it.
    local area=A.pendingInstanceArea
    A.pendingInstanceArea=nil
    if area then A.OpenInstanceArea(area) else A.Refresh() end
end

BINDING_HEADER_FIVEEVER="Forever Dungeon Scout"
BINDING_NAME_FIVEEVER_TOGGLE_GUIDE="Toggle dungeon guide"
BINDING_NAME_FIVEEVER_TOGGLE_TRACKER="Toggle quest tracker"
BINDING_NAME_FIVEEVER_TRACKER_NAV="Navigate quest tracker (controller)"
BINDING_NAME_FIVEEVER_NEW_RUN="Start a new dungeon run"
function FiveeverGuideNewRun() if A.MeterNewRun then A.MeterNewRun() end end
function FiveeverGuideTrackerNav() if A.GamepadTrackerMode then A.GamepadTrackerMode(not A.GamepadTrackerActive()) end end
function FiveeverGuideToggle() A.ToggleGuide() end
function FiveeverGuideToggleTracker()
    if not A.db then return end
    A.db.trackerHidden=not A.db.trackerHidden
    A.RefreshTracker()
    if not A.TrackerArea() then A.Say(L["Tick \"Show in quest tracker\" on a dungeon to see its quests here."]) end
end

-- Minimap button: a round button on the minimap's edge, dragged around it by its angle.
-- Left-click opens the guide, right-click shows or hides the tracker. "On hover" keeps it
-- hidden until the mouse is over the minimap.
-- The game's addon compartment (the minimap's AddOns list): the toc's AddonCompartmentFunc*
-- name these globals. Same clicks as the minimap button.
function ForeverDungeonScout_OnAddonCompartmentClick(_,mouse)
    if mouse=="RightButton" then FiveeverGuideToggleTracker() else A.ToggleGuide() end
end
function ForeverDungeonScout_OnAddonCompartmentEnter(_,owner)
    GameTooltip:SetOwner(owner or UIParent,"ANCHOR_LEFT")
    GameTooltip:AddLine("Forever Dungeon Scout")
    GameTooltip:AddLine(L["Left-click: guide | Right-click: tracker"],1,1,1)
    GameTooltip:Show()
end
function ForeverDungeonScout_OnAddonCompartmentLeave() GameTooltip:Hide() end

local function PlaceOnMinimap(button,angle)
    local rad=math.rad(angle or 225)
    local radius=(Minimap:GetWidth() or 140)/2+5
    button:ClearAllPoints()
    button:SetPoint("CENTER",Minimap,"CENTER",math.cos(rad)*radius,math.sin(rad)*radius)
end

local function CreateButton()
    local button=CreateFrame("Button","ForeverDungeonScoutMinimapButton",Minimap)
    button:SetSize(31,31)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(8)
    button:RegisterForClicks("LeftButtonUp","RightButtonUp")
    button:RegisterForDrag("LeftButton")
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    local background=button:CreateTexture(nil,"BACKGROUND")
    background:SetSize(20,20)
    background:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    background:SetPoint("TOPLEFT",button,"TOPLEFT",7,-5)
    local icon=button:CreateTexture(nil,"ARTWORK")
    icon:SetSize(19,19)
    icon:SetPoint("TOPLEFT",button,"TOPLEFT",7,-6)
    icon:SetTexture(A.logoPath)
    if SetPortraitToTexture then pcall(SetPortraitToTexture,icon,A.logoPath) end
    button.icon=icon
    local border=button:CreateTexture(nil,"OVERLAY")
    border:SetSize(53,53)
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetPoint("TOPLEFT",button,"TOPLEFT")
    button:SetScript("OnClick",function(_,mouse)
        if mouse=="RightButton" then FiveeverGuideToggleTracker() else A.ToggleGuide() end
    end)
    button:SetScript("OnEnter",function(self)
        GameTooltip:SetOwner(self,"ANCHOR_LEFT")
        GameTooltip:AddLine("Forever Dungeon Scout")
        GameTooltip:AddLine(L["Left-click: guide | Right-click: tracker"],1,1,1)
        GameTooltip:AddLine(L["Drag to move the minimap button."],1,1,1)
        GameTooltip:Show()
        if A.minimapButton then A.minimapButton:UpdateVisibility() end
    end)
    button:SetScript("OnLeave",function()
        GameTooltip:Hide()
        if A.minimapButton then A.minimapButton:UpdateVisibility() end
    end)
    button:SetScript("OnDragStart",function(self)
        self:SetScript("OnUpdate",function(b)
            local mx,my=Minimap:GetCenter()
            local cx,cy=GetCursorPosition()
            local scale=Minimap:GetEffectiveScale()
            local angle=math.deg(math.atan2(cy/scale-my,cx/scale-mx))%360
            A.db.minimap.minimapPos=angle
            A.db.minimapAngle=angle
            PlaceOnMinimap(b,angle)
        end)
    end)
    button:SetScript("OnDragStop",function(self) self:SetScript("OnUpdate",nil) end)
    return button
end

function A.CreateMinimapButton()
    if not Minimap then return end
    A.db.minimap=A.db.minimap or {minimapPos=A.db.minimapAngle or 225}
    -- The minimap button shows by default, next to the addon compartment entry. 1.0.62 hid it
    -- once for accounts with the compartment; bring it back once for those (account-wide).
    if not A.db.minimapShownAgain then
        A.db.minimapShownAgain=true
        if A.db.compartmentMigrated and A.db.minimapButtonMode=="hide" then A.db.minimapButtonMode="show" end
    end
    local button=A.minimapFrame or CreateButton()
    A.minimapFrame=button
    PlaceOnMinimap(button,A.db.minimap.minimapPos)
    if not A.minimapHoverHooked and Minimap.HookScript then
        A.minimapHoverHooked=true
        Minimap:HookScript("OnEnter",function() if A.minimapButton then A.minimapButton:UpdateVisibility() end end)
        Minimap:HookScript("OnLeave",function() if A.minimapButton then A.minimapButton:UpdateVisibility() end end)
    end
    A.minimapButton={frame=button,UpdateVisibility=function()
        local mode=A.db.minimapButtonMode or "show"
        A.db.minimap.hide=mode=="hide"
        if mode=="hide" then button:Hide() return end
        button:Show()
        local over=(Minimap.IsMouseOver and Minimap:IsMouseOver()) or (button.IsMouseOver and button:IsMouseOver())
        button:SetAlpha((mode=="hover" and not over) and 0 or 1)
    end}
    A.minimapButton:UpdateVisibility()
end

-- LibDataBroker: Forever Dungeon Scout on display bars (Titan Panel, ChocolateBar, Bazooka,
-- ElvUI/EllesmereUI data texts). Same clicks as the minimap button; the text shows the
-- dungeon pinned to the tracker and how far its preparation is.
local broker
local function BrokerText()
    if not A.db or not A.data then return "FDS" end
    local area=A.TrackerArea and A.TrackerArea()
    if not area then return "FDS" end
    local prepared,total,phase=A.DungeonProgress(area)
    if total==0 then return A.AreaName(area) end
    return A.AreaName(area).." "..A.ProgressColor(phase)..prepared.."/"..total.."|r"
end
function A.UpdateBroker()
    if not broker then return end
    local ok,text=pcall(BrokerText)
    text=ok and text or "FDS"
    if broker.text~=text then broker.text=text end
end
local function BrokerTooltip(tooltip)
    tooltip:AddLine("Forever Dungeon Scout")
    local area=A.db and A.TrackerArea and A.TrackerArea()
    if area then
        local prepared,total,phase=A.DungeonProgress(area)
        tooltip:AddDoubleLine(A.AreaName(area),total>0 and (A.ProgressColor(phase)..L["%d/%d prepared"]:format(prepared,total).."|r") or "",1,0.82,0)
        local shown=0
        A.WithQuestSnapshot(function()
            for _,q in ipairs(area.quests or {}) do
                if A.Eligible(q) and not q.inlineOnly and not q.repeatable then
                    local status,color=A.QuestStatus(q)
                    if status~="Complete" and shown<10 then
                        shown=shown+1
                        tooltip:AddDoubleLine("  "..A.QuestName(q),(color or "")..A.StatusText(status,true).."|r",0.95,0.91,0.82)
                    end
                end
            end
        end)
    else
        tooltip:AddLine(L["Tick \"Show in quest tracker\" on a dungeon to see its quests here."],0.8,0.8,0.8,true)
    end
    tooltip:AddLine(" ")
    tooltip:AddLine(L["Left-click: guide | Right-click: tracker"],0.6,0.8,1)
end
local brokerLib=LibStub and LibStub("LibDataBroker-1.1",true)
if brokerLib then
    broker=brokerLib:NewDataObject("ForeverDungeonScout",{
        type="data source",
        label="Forever Dungeon Scout",
        text="FDS",
        icon=A.logoPath,
        OnClick=function(_,mouse)
            if mouse=="RightButton" then FiveeverGuideToggleTracker() else A.ToggleGuide() end
            A.UpdateBroker()
        end,
        OnTooltipShow=function(tooltip) if tooltip and tooltip.AddLine then pcall(BrokerTooltip,tooltip) end end,
    })
    A.broker=broker
    -- The tracker redraws whenever quests, bags or the pinned dungeon change: follow it.
    if A.RefreshTracker then
        local refresh=A.RefreshTracker
        A.RefreshTracker=function(...)
            refresh(...)
            A.UpdateBroker()
        end
    end
end

-- The window steps aside for combat and comes back when the fight is over.
do
    local watch=CreateFrame("Frame")
    watch:RegisterEvent("PLAYER_REGEN_DISABLED")
    watch:RegisterEvent("PLAYER_REGEN_ENABLED")
    watch:SetScript("OnEvent",function(_,event)
        if not A.frame or not A.CombatHide() then A.openAfterCombat=nil return end
        if event=="PLAYER_REGEN_DISABLED" then
            if A.frame:IsShown() then A.frame:Hide() A.openAfterCombat=true end
        elseif A.openAfterCombat then
            A.openAfterCombat=nil
            if not A.frame:IsShown() then A.ToggleGuide() end
        end
    end)
end

for locale,t in pairs({
    deDE={"Im Kampf schließen","Blendet den Guide aus, wenn ein Kampf beginnt, und öffnet ihn danach wieder. Im Kampf öffnet er sich erst, wenn der Kampf vorbei ist.","Öffnet sich nach dem Kampf.","Öffnet sich nicht nach dem Kampf."},
    frFR={"Fermer en combat","Masque le guide au début d’un combat et le rouvre ensuite. En combat, il s’ouvre seulement à la fin du combat.","S’ouvrira après le combat.","Ne s’ouvrira pas après le combat."},
    esES={"Cerrar en combate","Oculta la guía al empezar un combate y la vuelve a abrir al terminar. En combate solo se abre cuando termina.","Se abrirá tras el combate.","No se abrirá tras el combate."},
    itIT={"Chiudi in combattimento","Nasconde la guida quando inizia un combattimento e la riapre alla fine. In combattimento si apre solo a fine scontro.","Si aprirà dopo il combattimento.","Non si aprirà dopo il combattimento."},
    ptBR={"Fechar em combate","Oculta o guia quando um combate começa e o reabre depois. Em combate, ele só abre quando o combate termina.","Abre depois do combate.","Não abrirá depois do combate."},
    ruRU={"Закрывать в бою","Скрывает гид в начале боя и снова открывает после. В бою гид откроется только после окончания боя.","Откроется после боя.","Не откроется после боя."},
    koKR={"전투 중 닫기","전투가 시작되면 가이드를 숨기고 끝나면 다시 엽니다. 전투 중에는 전투가 끝난 뒤에 열립니다.","전투가 끝나면 열립니다.","전투 후에 열리지 않습니다."},
    zhCN={"战斗中关闭","战斗开始时隐藏指南，战斗结束后重新打开。战斗中只会在战斗结束后打开。","战斗结束后打开。","战斗结束后不会打开。"},
    zhTW={"戰鬥中關閉","戰鬥開始時隱藏指南，戰鬥結束後重新打開。戰鬥中只會在戰鬥結束後打開。","戰鬥結束後打開。","戰鬥結束後不會打開。"},
}) do
    A.locales[locale]=A.locales[locale] or {}
    A.locales[locale]["Close in combat"]=t[1]
    A.locales[locale]["Hides the guide when combat starts and opens it again afterwards. In combat it opens once the fight is over."]=t[2]
    A.locales[locale]["Opens after combat."]=t[3]
    A.locales[locale]["Will not open after combat."]=t[4]
end
