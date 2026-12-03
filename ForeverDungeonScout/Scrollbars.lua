local _, A = ...

-- Scroll frame with Blizzard's own thin scroll bar: the bar offsets are set on the frame and
-- ScrollFrame_OnLoad builds and wires it, as the game's templates do. Clients without that
-- helper get a plain slider made of the same proportions.
function A.CreateScrollFrame(parent)
    local scroll=CreateFrame("ScrollFrame",nil,parent)
    scroll.scrollBarX,scroll.scrollBarTopY,scroll.scrollBarBottomY=6,0,0
    scroll.scrollBarHideIfUnscrollable=true
    scroll.scrollBarHideTrackIfThumbExceedsTrack=true
    if type(ScrollFrame_OnLoad)=="function" and pcall(ScrollFrame_OnLoad,scroll) and scroll.ScrollBar then
        scroll.bar=scroll.ScrollBar
        function scroll:SyncScrollBar()
            local range=math.max(0,self:GetVerticalScrollRange())
            local offset=math.min(range,math.max(0,self:GetVerticalScroll()))
            if self:GetVerticalScroll()~=offset then self:SetVerticalScroll(offset) end
        end
        return scroll
    end
    local slider=CreateFrame("Slider",nil,parent)
    slider:SetWidth(7)
    slider:SetPoint("TOPLEFT",scroll,"TOPRIGHT",6,-2)
    slider:SetPoint("BOTTOMLEFT",scroll,"BOTTOMRIGHT",6,2)
    slider:SetOrientation("VERTICAL")
    slider:SetMinMaxValues(0,0)
    slider:SetValueStep(1)
    local thumb=slider:CreateTexture(nil,"ARTWORK")
    thumb:SetSize(7,34)
    thumb:SetTexture("Interface\\Buttons\\UI-ScrollBar-Knob")
    thumb:SetTexCoord(0.2,0.8,0.125,0.875)
    slider:SetThumbTexture(thumb)
    local updating=false
    function scroll:SyncScrollBar()
        if updating then return end
        updating=true
        local range=math.max(0,self:GetVerticalScrollRange())
        local offset=math.min(range,math.max(0,self:GetVerticalScroll()))
        slider:SetMinMaxValues(0,range)
        slider:SetShown(range>1 and self:IsShown())
        slider:SetValue(offset)
        if self:GetVerticalScroll()~=offset then self:SetVerticalScroll(offset) end
        updating=false
    end
    slider:SetScript("OnValueChanged",function(_,value)
        if not updating then scroll:SetVerticalScroll(value) end
    end)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel",function(self,delta)
        self:SetVerticalScroll(math.max(0,math.min(self:GetVerticalScrollRange(),self:GetVerticalScroll()-delta*32)))
    end)
    scroll:SetScript("OnVerticalScroll",function(self) self:SyncScrollBar() end)
    scroll:SetScript("OnScrollRangeChanged",function(self) self:SyncScrollBar() end)
    scroll:SetScript("OnShow",function(self) self:SyncScrollBar() end)
    scroll:SetScript("OnHide",function() slider:Hide() end)
    scroll.bar=slider
    return scroll
end
