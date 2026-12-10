local _, A = ...
local L = A.L
-- Clicking a Corrupted tier token (Helm, Pauldrons, Boots ... of the Warden, Sentinel or Harbinger)
-- opens a menu of the pieces it turns into for its three classes, yours first. Hover a piece for
-- its tooltip, shift-click it for a chat link. Data: TierTokens.lua.

-- Slot and group of a token, from its English name in the data.
function A.TierTokenInfo(reward)
    local name=reward and reward.name
    if type(name)~="string" or not A.TIER_TOKEN_GROUPS then return end
    local slot,group=name:match("^Corrupted (%a+) of the (%a+)$")
    slot=slot and A.TIER_TOKEN_SLOTS[slot]
    if slot and A.TIER_TOKEN_GROUPS[group] then return slot,group end
end

local function ClassName(cls)
    local names=LOCALIZED_CLASS_NAMES_MALE
    return names and names[cls] or (cls:sub(1,1)..cls:sub(2):lower())
end
local function ClassColor(cls)
    local c=(CUSTOM_CLASS_COLORS or RAID_CLASS_COLORS or {})[cls]
    if c then return ("|cff%02x%02x%02x"):format(math.floor(c.r*255),math.floor(c.g*255),math.floor(c.b*255)) end
    return "|cffffffff"
end
local function ItemIcon(id)
    if C_Item and C_Item.GetItemIconByID then
        local ok,icon=pcall(C_Item.GetItemIconByID,id)
        if ok and icon then return icon end
    end
    return GetItemIcon and GetItemIcon(id) or 134400
end
local function PieceText(id,fallback,spec)
    local name=A.ItemInfo(id)
    name=A.PlainText and A.PlainText(name) or name
    local text=("|T%s:16:16:0:0|t |cffa335ee%s|r"):format(ItemIcon(id),(name and name~="") and name or fallback)
    if spec and spec~="" then text=text.." |cffaaaaaa("..L[spec]..")|r" end
    return text
end
local function ExchangeText(slot)
    local quest=A.TIER_TOKEN_QUESTS[slot]
    if not quest then return end
    local zone=L["Mount Hyjal"]
    if C_Map and C_Map.GetMapInfo then
        local ok,info=pcall(C_Map.GetMapInfo,2482)
        if ok and info and info.name and info.name~="" then zone=info.name end
    end
    local dungeon=quest[2]
    for _,area in ipairs(A.data.areas or {}) do if area.id==quest[2] then dungeon=A.AreaName(area) break end end
    return L["Loren Ravenlock (%s) turns it in with the quest %s (%s)."]:format(zone,quest[1],dungeon)
end

-- The classes and pieces for a token: { {cls=, sets={ {id,name,spec}, ... }}, ... }, your class first.
function A.TierTokenPieces(reward)
    local slot,group=A.TierTokenInfo(reward)
    if not slot then return end
    local mine=select(2,UnitClass("player"))
    local classes={}
    for _,cls in ipairs(A.TIER_TOKEN_GROUPS[group]) do
        local entry={cls=cls,sets={}}
        for _,set in ipairs(A.TIER_SETS) do
            local piece=set.cls==cls and set.pieces[slot]
            if piece then entry.sets[#entry.sets+1]={piece[1],piece[2],set.spec} end
        end
        if cls==mine then table.insert(classes,1,entry) else classes[#classes+1]=entry end
    end
    return classes,slot
end

function A.ShowTierTokenMenu(owner,reward)
    local classes,slot=A.TierTokenPieces(reward)
    if not classes then return false end
    local title=reward.name
    local info=A.ItemInfo(reward.id)
    if info and info~="" then title=A.PlainText and A.PlainText(info) or info end
    if MenuUtil and MenuUtil.CreateContextMenu then
        MenuUtil.CreateContextMenu(owner,function(_,root)
            root:CreateTitle(title)
            for _,entry in ipairs(classes) do
                root:CreateTitle(ClassColor(entry.cls)..ClassName(entry.cls).."|r")
                for _,piece in ipairs(entry.sets) do
                    local id,name=piece[1],piece[2]
                    local button=root:CreateButton(PieceText(id,name,piece[3]),function()
                        if IsModifiedClick and IsModifiedClick("CHATLINK") and A.PlainItemLink then
                            A.InsertChatLink(A.PlainItemLink({id=id,name=name,quality=4}))
                        end
                    end)
                    if button and button.SetTooltip then
                        button:SetTooltip(function(tooltip)
                            if tooltip.SetItemByID then pcall(tooltip.SetItemByID,tooltip,id) else tooltip:SetText(name) end
                        end)
                    end
                end
            end
            local exchange=ExchangeText(slot)
            if exchange then
                root:CreateDivider()
                local note=root:CreateTitle(exchange)
                if note and note.AddInitializer then
                    note:AddInitializer(function(frame)
                        local text=frame.fontString or (frame.GetFontString and frame:GetFontString())
                        if text and text.SetWidth then text:SetWidth(320) text:SetWordWrap(true) end
                    end)
                end
            end
        end)
        return true
    end
    -- Older clients without the menu system: list the pieces in chat.
    local frame=DEFAULT_CHAT_FRAME or ChatFrame1
    if not frame then return false end
    frame:AddMessage("|cffffd100FDS:|r "..title)
    for _,entry in ipairs(classes) do
        local parts={}
        for _,piece in ipairs(entry.sets) do parts[#parts+1]=(A.PlainItemLink and A.PlainItemLink({id=piece[1],name=piece[2],quality=4})) or piece[2] end
        frame:AddMessage("  "..ClassColor(entry.cls)..ClassName(entry.cls).."|r: "..table.concat(parts,", "))
    end
    local exchange=ExchangeText(slot)
    if exchange then frame:AddMessage("  |cffaaaaaa"..exchange.."|r") end
    return true
end
