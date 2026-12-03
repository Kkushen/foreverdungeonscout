local _, A = ...
local L = A.L

-- Rare spotter: a small pop-up when a rare shows up inside a dungeon, plus the player macro
-- "FDS Rares" with /targetexact lines for the current dungeon's rares.
-- Event-driven only (nameplates, mouseover, your and your group's targets) and only registered
-- inside dungeons and raids, so it adds no per-frame work.
-- Forever's client hides unit GUIDs/names from addons inside instances and blocks addon
-- targeting and raid markers, so the addon never targets or sets markers: it draws its own skull
-- above the rare's nameplate, and the macro is pressed by you.

local MACRO_NAME,MACRO_ICON="FDS Rares","INV_Misc_Spyglass_03"
local SOUND=880 -- party-invite chime: short and soft
local DETECT={"NAME_PLATE_UNIT_ADDED","NAME_PLATE_UNIT_REMOVED","UPDATE_MOUSEOVER_UNIT","PLAYER_TARGET_CHANGED","UNIT_TARGET"}
local events=CreateFrame("Frame")
A.__rareEvents=events -- exposed for the addon tests
local rares,rareNames,seen={}, {}, {}
-- Bosses the game labels "rare" but that are always up (Stratholme): never announced. Inside
-- dungeons the game hides names and ids, so they are also told apart by level, as long as no
-- real rare of that dungeon has the same level.
local NOT_RARE={[10558]=true,[10808]=true} -- Hearthsinger Forresten, Timmy the Cruel
local quiet,quietNames,quietLevels={}, {}, {}
local active,macroPending=false,false
local toast

local function Secret(value) return issecretvalue and issecretvalue(value) end
local function Option(key) return A.db and A.db[key]~=false end

local function NpcID(guid)
    if not guid or Secret(guid) or type(guid)~="string" then return nil end
    local kind,_,_,_,_,id=strsplit("-",guid)
    if kind=="Creature" or kind=="Vehicle" then return tonumber(id) end
end

local function PlainName(name)
    if not name or Secret(name) or type(name)~="string" then return nil end
    return (name:gsub("%s*·.*$",""))
end

-- English guide names and the client's own (localized) names are both indexed.
local function BuildList()
    wipe(rares) wipe(rareNames) wipe(quiet) wipe(quietNames) wipe(quietLevels)
    local instanceID=select(8,GetInstanceInfo())
    for _,area in ipairs(A.data and A.data.areas or {}) do
        local here=area.instanceMapId==instanceID
        local rareLevel={}
        for _,boss in ipairs(area.bosses or {}) do if boss.rare and tonumber(boss.level) then rareLevel[tonumber(boss.level)]=true end end
        for _,boss in ipairs(area.bosses or {}) do
            if NOT_RARE[boss.id] then
                quiet[boss.id]=true
                local name=PlainName(boss.name)
                if name then quietNames[name:lower()]=true end
                local level=tonumber(boss.level)
                if here and level and not rareLevel[level] then quietLevels[level]=true end
            end
        end
        for _,boss in ipairs(area.bosses or {}) do
            if boss.rare and boss.id then
                local entry={boss=boss,area=area,here=area.instanceMapId==instanceID}
                rares[boss.id]=entry
                for _,name in ipairs({PlainName(boss.name),PlainName(A.BossName and A.BossName(boss))}) do
                    if name and name~="" and (entry.here or not rareNames[name:lower()]) then rareNames[name:lower()]=entry end
                end
            end
        end
    end
end

-- "FDS Rares" macro ----------------------------------------------------------------------
local function MacroBody()
    local lines,names={},{}
    for _,entry in pairs(rares) do
        if entry.here then
            local name=PlainName(A.BossName and A.BossName(entry.boss)) or PlainName(entry.boss.name)
            if name and not names[name] then names[name]=true lines[#lines+1]="/targetexact "..name end
        end
    end
    table.sort(lines)
    if #lines==0 then return "/run print(\"FDS: no known rares in this dungeon.\")" end
    local body=table.concat(lines,"\n")
    while #body>255 do table.remove(lines) body=table.concat(lines,"\n") end
    return body
end

-- create=true from the settings button; entering a dungeon only refreshes an existing macro.
function A.UpdateRareMacro(create)
    if not (GetMacroIndexByName and EditMacro) then return end
    if InCombatLockdown() then macroPending=true if create then A.Say(L["Leave combat to create macros."]) end return end
    macroPending=false
    local inInstance,kind=IsInInstance()
    if inInstance and (kind=="party" or kind=="raid") then BuildList() end
    local body=MacroBody()
    local index=GetMacroIndexByName(MACRO_NAME)
    if index and index>0 then
        pcall(EditMacro,index,MACRO_NAME,MACRO_ICON,body)
    elseif create then
        if not (CreateMacro and pcall(CreateMacro,MACRO_NAME,MACRO_ICON,body,false)) then
            A.Say(L["No free account macro slot. Free one in Game Menu › Macros and try again."]) return
        end
    else return end
    if create then A.Say(L["Macro \"FDS Rares\" ready. Put it on a bar and press it while you run: it targets this dungeon's rares when they are around, and updates itself in every dungeon."]) end
end

-- Skull above the rare's nameplate (drawn by the addon; raid markers are blocked for addons) --
local function PlateFor(unit)
    if not (C_NamePlate and C_NamePlate.GetNamePlateForUnit) then return nil end
    local token=unit
    if not (type(unit)=="string" and unit:match("^nameplate%d+$")) then
        token=nil
        for _,plate in ipairs(C_NamePlate.GetNamePlates and C_NamePlate.GetNamePlates() or {}) do
            local t=plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
            local same=t and UnitIsUnit(t,unit)
            if t and not Secret(same) and same then token=t break end
        end
    end
    local plate=token and C_NamePlate.GetNamePlateForUnit(token)
    if plate and not (plate.IsForbidden and plate:IsForbidden()) then return plate end
end

local function AttachSkull(unit)
    if not Option("rareMarker") then return end
    local plate=PlateFor(unit)
    if not plate then return end
    if not plate.fdsRareSkull then
        local mark=plate:CreateTexture(nil,"OVERLAY",nil,7)
        mark:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_8")
        mark:SetSize(30,30)
        mark:SetPoint("BOTTOM",plate,"TOP",0,4)
        plate.fdsRareSkull=mark
    end
    plate.fdsRareSkull:Show()
end

local function DetachSkull(token)
    local plate=token and C_NamePlate and C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit(token)
    if plate and plate.fdsRareSkull then plate.fdsRareSkull:Hide() end
end

-- Pop-up: closes after 20 seconds, or with its X ------------------------------------------
local function HideToast() if toast then toast:Hide() end end

local function CreateToast()
    toast=CreateFrame("Frame",nil,UIParent,"BackdropTemplate")
    toast:SetSize(230,46)
    toast:SetPoint("TOP",UIParent,"TOP",0,-150)
    toast:SetFrameStrata("HIGH")
    A.StylePanel(toast)
    toast.portrait=toast:CreateTexture(nil,"ARTWORK")
    toast.portrait:SetSize(34,34)
    toast.portrait:SetPoint("LEFT",toast,"LEFT",6,0)
    toast.title=A.Text(toast,"GameFontNormalSmall",46,-7,160,"")
    toast.title:SetWordWrap(false)
    -- Own line: a name the game keeps secret can be shown here but not read by the addon.
    toast.name=A.Text(toast,"GameFontHighlight",46,-22,160,"")
    toast.name:SetWordWrap(false)
    local close=CreateFrame("Button",nil,toast,"UIPanelCloseButton")
    close:SetSize(22,22)
    close:SetPoint("TOPRIGHT",toast,"TOPRIGHT",0,0)
    close:SetScript("OnClick",HideToast)
    toast.close=close
    toast:Hide()
end

-- displayName may be secret (shown, never read); plainName is readable or nil.
function A.ShowRareAlert(displayName,plainName,where,unit,displayId)
    if not toast then CreateToast() end
    toast.title:SetText((A.C and A.C.gold or "")..L["Rare spotted"]..(A.C and A.C.gold and "|r" or ""))
    toast.name:SetText(displayName or plainName or L["Unknown rare"])
    local portrait=false
    if unit and UnitExists(unit) and SetPortraitTexture then portrait=pcall(SetPortraitTexture,toast.portrait,unit) end
    if not portrait and displayId and SetPortraitTextureFromCreatureDisplayID then portrait=pcall(SetPortraitTextureFromCreatureDisplayID,toast.portrait,displayId) end
    if not portrait then toast.portrait:SetTexture("Interface\\TargetingFrame\\UI-TargetingFrame-Skull") end
    toast:Show()
    toast.shownAt=GetTime and GetTime() or 0
    local shownAt=toast.shownAt
    if C_Timer and C_Timer.After then C_Timer.After(20,function() if toast.shownAt==shownAt then HideToast() end end) end
    if Option("rareSound") then PlaySound(SOUND,"Master") end
    A.Say(plainName and L["Rare spotted: %s"]:format(plainName)..(where and where~="" and (" · "..where) or "") or (L["Rare spotted"]..(where and where~="" and (" · "..where) or "")))
end

-- Detection ------------------------------------------------------------------------------
-- Reads a unit without ever comparing a hidden ("secret") value.
local function Inspect(unit)
    local info={}
    local guid=UnitGUID(unit)
    info.guidHidden=guid~=nil and Secret(guid)
    if guid and not info.guidHidden then info.guid=guid info.id=NpcID(guid) end
    local name=UnitName(unit)
    info.nameHidden=name~=nil and Secret(name)
    info.displayName=name
    if name and not info.nameHidden then info.name=name end
    local class=UnitClassification(unit)
    info.classHidden=class~=nil and Secret(class)
    if not info.classHidden then info.class=class end
    local dead,player=UnitIsDead(unit),UnitIsPlayer(unit)
    info.dead=not Secret(dead) and dead and true or false
    info.player=not Secret(player) and player and true or false
    info.known=(info.id and rares[info.id]) or (info.name and rareNames[info.name:lower()]) or nil
    info.rare=info.known~=nil or info.class=="rare" or info.class=="rareelite"
    -- Always-up bosses the game calls rare: skip by id, by name, or by level inside dungeons.
    if info.rare and not info.known then
        if (info.id and quiet[info.id]) or (info.name and quietNames[PlainName(info.name):lower()]) then info.rare=false
        elseif info.id==nil and info.name==nil and UnitLevel then
            local level=UnitLevel(unit)
            if level and not Secret(level) and quietLevels[level] then info.rare=false end
        end
    end
    return info
end

local function CheckUnit(unit)
    if not active or not Option("rareAlerts") or not unit or not UnitExists(unit) then return end
    local info=Inspect(unit)
    if info.dead or info.player or not info.rare then return end
    AttachSkull(unit)
    -- No pop-up in combat: the rare is not marked as seen, so it is announced once you are
    -- out of combat and see it again.
    if (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player")==true) then return end
    -- "Only once": GUID when readable, else the name, else a cooldown per visit.
    local nameKey=info.name and "name:"..info.name
    if (info.guid and seen[info.guid]) or (nameKey and seen[nameKey]) then return end
    local key=info.guid or nameKey
    if not key then
        local now=GetTime and GetTime() or 0
        if seen.anonymous and now-seen.anonymous<60 then return end
        seen.anonymous=now
        key="anonymous:"..now
    end
    seen[key]=true
    if nameKey then seen[nameKey]=true end
    local known=info.known
    local where=(known and A.AreaName and A.AreaName(known.area)) or PlainName((GetInstanceInfo()))
    local plain=info.name and PlainName(info.name) or (known and PlainName(A.BossName and A.BossName(known.boss) or known.boss.name)) or nil
    A.ShowRareAlert(info.nameHidden and info.displayName or plain,plain,where,unit,known and A.BossDisplayID(known.boss))
end
A.CheckRareUnit=CheckUnit

local lastInstance
local function UpdateActive()
    if not A.db then return end
    -- A new dungeon (or a new visit) starts with a fresh "already shown" state.
    local instanceID=select(8,GetInstanceInfo())
    if instanceID~=lastInstance then lastInstance=instanceID wipe(seen) end
    local inInstance,kind=IsInInstance()
    local dungeon=inInstance and (kind=="party" or kind=="raid")
    local want=Option("rareAlerts") and dungeon
    if want then BuildList() end
    if dungeon then A.UpdateRareMacro(false) end
    if want==active then return end
    active=want and true or false
    for _,event in ipairs(DETECT) do
        if active then pcall(events.RegisterEvent,events,event) else events:UnregisterEvent(event) end
    end
    if not active then wipe(seen) HideToast() end
end
A.UpdateRareSpotter=UpdateActive

events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("ZONE_CHANGED_NEW_AREA")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:SetScript("OnEvent",function(_,event,arg)
    if event=="PLAYER_REGEN_DISABLED" then HideToast() return end -- a pull hides the pop-up
    if event=="NAME_PLATE_UNIT_ADDED" then CheckUnit(arg)
    elseif event=="NAME_PLATE_UNIT_REMOVED" then DetachSkull(arg)
    elseif event=="UPDATE_MOUSEOVER_UNIT" then CheckUnit("mouseover")
    elseif event=="PLAYER_TARGET_CHANGED" then CheckUnit("target")
    elseif event=="UNIT_TARGET" then if arg and arg~="player" and (arg:match("^party%d$") or arg:match("^raid%d+$")) then CheckUnit(arg.."target") end
    elseif event=="PLAYER_REGEN_ENABLED" then if macroPending then A.UpdateRareMacro(false) end
    else UpdateActive() end
end)

