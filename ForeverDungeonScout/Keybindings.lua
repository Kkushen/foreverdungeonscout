local _, A = ...
local L = A.L
local capturing

-- Controller navigation leaves the pad alone while a binding waits for input.
function A.BindingCaptureActive() return capturing~=nil end

function A.ConfigureBindingButton(button,action,label)
    local function Update()
        local key=GetBindingKey(action)
        button:SetText(label..": "..(key or L["None"]))
    end
    local function Stop()
        if capturing==button then capturing=nil end
        button:EnableKeyboard(false)
        -- Protected in combat (closing the window mid-fight raised a blocked-action error).
        -- With the keyboard off the setting has no effect until the next capture resets it.
        if not (InCombatLockdown and InCombatLockdown()) then button:SetPropagateKeyboardInput(true) end
        if button.EnableGamePadButton then button:EnableGamePadButton(false) end
        Update()
    end
    button.CancelCapture=Stop
    button.fdsRightClick=true
    button:RegisterForClicks("LeftButtonUp","RightButtonUp")
    button:SetScript("OnShow",Update)
    button:SetScript("OnHide",Stop)
    button:SetScript("OnClick",function(_,mouse)
        if InCombatLockdown() then A.Say(L["Change keybindings after combat."]) return end
        if mouse=="RightButton" then
            local keys={GetBindingKey(action)}
            for _,key in ipairs(keys) do SetBinding(key) end
            SaveBindings(GetCurrentBindingSet())
            Stop()
        else
            if capturing and capturing~=button then capturing.CancelCapture() end
            capturing=button
            button:SetText(L["Press key (Esc cancels)"])
            button:EnableKeyboard(true)
            button:SetPropagateKeyboardInput(false)
            -- Controller buttons bind natively too (PADBACK, SHIFT-PAD4, ...).
            if button.EnableGamePadButton then button:EnableGamePadButton(true) end
        end
    end)
    local function Assign(key)
        if InCombatLockdown() or key=="ESCAPE" or key=="PAD2" then Stop() return end
        if key=="LSHIFT" or key=="RSHIFT" or key=="LCTRL" or key=="RCTRL" or key=="LALT" or key=="RALT" then return end
        key=(IsControlKeyDown() and "CTRL-" or "")..(IsAltKeyDown() and "ALT-" or "")..(IsShiftKeyDown() and "SHIFT-" or "")..key
        local current=GetBindingAction(key)
        if current and current~="" and current~=action then
            A.Say(key.." is already assigned. Choose another key or change it in WoW Key Bindings.")
            Stop() return
        end
        local old={GetBindingKey(action)}
        if SetBinding(key,action) then
            for _,previous in ipairs(old) do if previous~=key then SetBinding(previous) end end
            SaveBindings(GetCurrentBindingSet())
        else A.Say(L["That key could not be assigned."]) end
        Stop()
    end
    button:SetScript("OnKeyDown",function(_,key) Assign(key) end)
    if button.EnableGamePadButton then
        button:SetScript("OnGamePadButtonDown",function(_,key) if capturing==button then Assign(key) end end)
    end
    button:SetScript("OnEnter",function(self)
        GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
        GameTooltip:SetText(L["Left-click to assign; right-click to clear."])
        GameTooltip:AddLine(L["Also available in WoW Key Bindings under Forever Dungeon Scout."],1,1,1,true)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave",function() GameTooltip:Hide() end)
    button:EnableKeyboard(false)
    Update()
end
