local _, A = ...

-- One look now: the retail journal. The old Dark theme setting is ignored.
function A.DarkSkin() return false end
function A.RowTint()
    if A.DarkSkin() then return 0.17,0.24,0.32 end
    return 0.30,0.23,0.12
end
function A.QuestTint()
    if A.DarkSkin() then return 0.16,0.22,0.30 end
    return 0.25,0.20,0.10
end
function A.PaintTint(texture,kind,alpha)
    local r,g,b
    if kind=="row" then r,g,b=A.RowTint() else r,g,b=A.QuestTint() end
    texture:SetColorTexture(r,g,b,alpha)
end

function A.Say(message)
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage(A.C.gold .. "FDS:|r " .. message) end
end

-- Alternating rows: a very light stripe (weaker than the prerequisite stripes)
-- so it is clear where one clickable row ends and the next begins.
function A.StripeAlpha(index,selected,selectedAlpha)
    if selected then return selectedAlpha end
    return (index or 1)%2==0 and 0.11 or 0.05
end

