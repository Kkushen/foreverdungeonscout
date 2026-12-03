local _, A = ...
local L = A.L

function A.MapCanvas()
    if not WorldMapFrame or not WorldMapFrame.ScrollContainer then return nil end
    return WorldMapFrame.ScrollContainer.Child or WorldMapFrame.ScrollContainer
end

function A.UpdateMapMarker()
    if not A.mapTarget or not WorldMapFrame or not WorldMapFrame:IsShown() then
        if A.mapMarker then A.mapMarker:Hide() end
        return
    end
    local parent=A.MapCanvas()
    if not parent then return end
    local mapID
    if WorldMapFrame.GetMapID then
        local ok, value=pcall(WorldMapFrame.GetMapID,WorldMapFrame)
        if ok then mapID=value end
    end
    if mapID and mapID ~= A.mapTarget[1] then
        if A.mapMarker then A.mapMarker:Hide() end
        return
    end
    if not A.mapMarker then
        A.mapMarker=CreateFrame("Button",nil,parent)
        A.mapMarker:SetSize(30,30)
        A.mapMarker:SetFrameLevel((parent:GetFrameLevel() or 1)+40)
        local ring=A.mapMarker:CreateTexture(nil,"OVERLAY")
        ring:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
        ring:SetAllPoints(A.mapMarker)
        A.mapMarker.ring=ring
        A.mapMarker:SetScript("OnEnter",function(self)
            GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
            GameTooltip:SetText(A.mapTarget.label or L["Dungeon Scout location"])
            GameTooltip:AddLine(string.format("%.1f, %.1f",A.mapTarget[2],A.mapTarget[3]),1,0.82,0.25)
            GameTooltip:Show()
        end)
        A.mapMarker:SetScript("OnLeave",function() GameTooltip:Hide() end)
    end
    if A.mapMarker:GetParent() ~= parent then A.mapMarker:SetParent(parent) end
    local w,h=parent:GetWidth(),parent:GetHeight()
    if not w or not h or w<1 or h<1 then return end
    A.mapMarker:ClearAllPoints()
    A.mapMarker:SetPoint("CENTER",parent,"TOPLEFT",w*A.mapTarget[2]/100,-h*A.mapTarget[3]/100)
    A.mapMarker.ring:SetVertexColor(1,0.82,0.14,1)
    A.mapMarker.ring:SetAlpha(0.65+0.35*math.sin((GetTime() or 0)*4)^2)
    A.mapMarker:Show()
end

function A.PulseMapMarker(self,elapsed)
    if not A.mapTarget or not WorldMapFrame or not WorldMapFrame:IsShown() then
        self:SetScript("OnUpdate",nil)
        return
    end
    self.elapsed=(self.elapsed or 0)+elapsed
    if self.elapsed>0.08 then self.elapsed=0 A.UpdateMapMarker() end
end

function A.ShowMap(position,label)
    if not position then return end
    A.mapTarget={position[1],position[2],position[3],label=label}
    local native=false
    if C_Map and C_Map.SetUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates then
        local allowed=true
        if C_Map.CanSetUserWaypointOnMap then
            local ok,value=pcall(C_Map.CanSetUserWaypointOnMap,position[1])
            allowed=ok and value==true
        end
        if allowed then
            local ok,value=pcall(function()
                return C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(position[1],position[2]/100,position[3]/100))
            end)
            native=ok and value==true
            if ok and not native and C_Map.GetUserWaypoint then
                local got,pin=pcall(C_Map.GetUserWaypoint)
                if got and pin and pin.uiMapID==position[1] and pin.position and pin.position.GetXY then
                    local x,y=pin.position:GetXY()
                    native=math.abs(x-position[2]/100)<0.0001 and math.abs(y-position[3]/100)<0.0001
                end
            end
            if native and C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
                pcall(C_SuperTrack.SetSuperTrackedUserWaypoint,true)
            end
        end
    end
    -- With a real waypoint the addon never opens the world map itself: opening it from
    -- addon code taints the map, and the game then blocks its own pin actions
    -- (SetPassThroughButtons in combat, CopyToClipboard when you click the pin).
    if native then
        A.mapTarget=nil
        A.pendingMap=nil
        if A.mapTicker then A.mapTicker:SetScript("OnUpdate",nil) end
        if A.mapMarker then A.mapMarker:Hide() end
        -- Out of combat the map opens on the pin's zone, through the game's own function.
        -- In combat the game blocks that, so the pin is set and the map stays closed.
        local opened=false
        if not (InCombatLockdown and InCombatLockdown()) and (not A.db or A.db.openMapOnPin~=false) then
            if OpenWorldMap then opened=pcall(OpenWorldMap,position[1])
            elseif C_Map and C_Map.OpenWorldMap then opened=pcall(C_Map.OpenWorldMap,position[1]) end
        end
        A.Say((opened and L["Set a map pin for %s."] or L["Map pin set for %s. Open your map (M) to see it."]):format(label))
        return
    end
    -- No waypoint support: fall back to our own marker, which needs the map open.
    if InCombatLockdown and InCombatLockdown() then
        A.pendingMap={position,label}
        if native then A.mapTarget=nil end
        A.Say((native and L["Set a map pin for %s; the map opens after combat."] or L["The map for %s opens after combat."]):format(label))
        return
    end
    A.pendingMap=nil
    if C_Map and C_Map.OpenWorldMap then pcall(C_Map.OpenWorldMap,position[1])
    elseif OpenWorldMap then pcall(OpenWorldMap) end
    if WorldMapFrame then
        WorldMapFrame:Show()
        if WorldMapFrame.SetMapID then pcall(WorldMapFrame.SetMapID,WorldMapFrame,position[1]) end
    end
    if native then
        A.mapTarget=nil
        if A.mapTicker then A.mapTicker:SetScript("OnUpdate",nil) end
        if A.mapMarker then A.mapMarker:Hide() end
        A.Say(L["Set a map pin for %s."]:format(label))
        return
    end
    if not A.mapTicker then
        A.mapTicker=CreateFrame("Frame")
        A.mapTicker.elapsed=0
        if WorldMapFrame and WorldMapFrame.HookScript then
            WorldMapFrame:HookScript("OnShow",function()
                if A.mapTarget then A.mapTicker:SetScript("OnUpdate",A.PulseMapMarker) end
            end)
        end
    end
    A.mapTicker:SetScript("OnUpdate",A.PulseMapMarker)
    A.UpdateMapMarker()
    A.Say(L["Showing an approximate map marker for %s; this client did not accept a native pin."]:format(label))
end

-- Called by Core on PLAYER_REGEN_ENABLED.
function A.OpenPendingMap()
    local pending=A.pendingMap
    if not pending then return end
    A.pendingMap=nil
    A.ShowMap(pending[1],pending[2])
end

-- Puts the current map waypoint into the chat box as a clickable map link.
function A.ShareWaypoint()
    if not (C_Map and C_Map.GetUserWaypointHyperlink and C_Map.HasUserWaypoint and C_Map.HasUserWaypoint()) then
        A.Say(L["This client cannot link map pins in chat."])
        return
    end
    local ok,link=pcall(C_Map.GetUserWaypointHyperlink)
    if not ok or not link then return end
    if ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow() and ChatEdit_InsertLink then ChatEdit_InsertLink(link)
    elseif ChatFrame_OpenChat then ChatFrame_OpenChat(link) end
end
