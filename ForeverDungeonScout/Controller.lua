local _, A = ...
local L = A.L

local function Refresh()
    if A.RefreshTracker then A.RefreshTracker() end
    local f=A.frame
    if not f or not f:IsShown() then return end
    -- Raid quest rows open and close through here, like the dungeon ones.
    if f.section=="raids" then A.RefreshRaids() return end
    if f.section~="dungeons" and f.section~="elites" and f.section~="t05" then return end
    if not f.pageOpen then A.RefreshAreas() return end
    local area=A.CurrentArea()
    if not area then return end
    if area.kind=="outdoor" and A.view=="bosses" then A.view="quests" end
    -- A quest chain has no map or loot of its own.
    -- A quest chain has no map, loot or prep of its own; it has the Gear tab instead.
    if area.kind=="chain" and (A.view=="bosses" or A.view=="map" or A.view=="prep") then A.view="quests" end
    if area.kind~="chain" and A.view=="gear" then A.view="quests" end
    for key,tab in pairs(f.viewTabs) do tab:SetSelected(A.view==key) end
    f.bossesTab:SetShown(area.kind~="outdoor" and area.kind~="chain")
    f.mapTab:SetShown(area.kind~="chain")
    f.prepTab:SetShown(area.kind~="chain")
    f.viewTabs.gear:SetShown(area.kind=="chain")
    if f.UpdateExtrasTabs then f:UpdateExtrasTabs() end
    local needsPrep=area.specialPrep and (area.id~="lbrs" or UnitFactionGroup("player")=="Horde")
    f.prepTab:SetAlert(needsPrep and true or false,needsPrep and L["This dungeon needs special preparation."] or nil)
    f.mapPanel:SetShown(A.view=="map")
    f.questPanel:SetShown(A.view~="map")
    f.detail:SetShown(A.view~="map" and A.view~="quests" and A.view~="gear")
    f.horizontalDivider:SetShown(A.view=="prep")
    if f.layoutView~=A.view and f.ApplyPanelLayout then f.ApplyPanelLayout() f.questChild.mode=nil end
    f.empty:Hide()
    A.PaintDungeonHeader(area)
    local scrollKey=area.id..":"..A.view
    if f.scrollKey~=scrollKey then f.questScroll:SetVerticalScroll(0) f.scrollKey=scrollKey end
    if A.view=="map" then
        A.RefreshDungeonMap(area)
    elseif A.view=="prep" then
        if f.questChild.mode=="prep" and f.questChild.areaID==area.id then A.RefreshPrepSummary(area)
        else A.RefreshPrep(area) end
    elseif A.view=="bosses" then
        A.RefreshBosses(area)
    elseif A.view=="gear" then
        f.detailChild.prepArea=nil
        A.RenderChainGear(area)
    else
        f.detailChild.prepArea=nil
        A.RefreshQuests(area)
    end
    f.questScroll:UpdateScrollChildRect()
    f.detailScroll:UpdateScrollChildRect()
    f.questScroll:SyncScrollBar()
    f.detailScroll:SyncScrollBar()
end

A.Refresh=function()
    A.WithQuestSnapshot(Refresh)
end
