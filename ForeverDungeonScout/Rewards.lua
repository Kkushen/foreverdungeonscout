local _, A = ...
local L = A.L

A.qualityColors={{0.62,0.62,0.62},{1,1,1},{0.12,1,0},{0,0.44,0.87},{0.64,0.21,0.93},{1,0.5,0}}
-- Buttons by item id, so item data arriving from the server repaints only its own buttons.
A.itemButtonsByID={}
local function IndexButton(button)
    local id=button.itemID
    if button.indexedID==id then return end
    if button.indexedID and A.itemButtonsByID[button.indexedID] then A.itemButtonsByID[button.indexedID][button]=nil end
    button.indexedID=id
    if id then
        local set=A.itemButtonsByID[id]
        if not set then set=setmetatable({},{__mode="k"}) A.itemButtonsByID[id]=set end
        set[button]=true
    end
end
function A.ItemInfo(id)
    if not id then return end
    if C_Item and C_Item.GetItemInfo then return C_Item.GetItemInfo(id) end
    if GetItemInfo then return GetItemInfo(id) end
end
-- Owned ticks --------------------------------------------------------------------------
-- A tick in the corner of an item icon: green when the item is in your bags, in your bank
-- or equipped; violet when you only have its appearance (transmog collection). Answers are
-- remembered until bags, equipment or the collection change.
local owned={}
local function Readable(value)
    if issecretvalue and issecretvalue(value) then return nil end
    return value
end
-- How many of an item you have (bank too when `bank`). The client has C_Item.GetItemCount;
-- the old global is only a fallback. Secret values count as none.
function A.ItemCount(id,bank)
    local count=C_Item and C_Item.GetItemCount or GetItemCount
    if not count or type(id)~="number" then return 0 end
    local ok,n=pcall(count,id,bank and true or false)
    n=ok and Readable(n)
    return type(n)=="number" and n or 0
end

function A.ItemOwned(id)
    if type(id)~="number" or (A.db and A.db.ownedMarks==false) then return nil end
    local state=owned[id]
    if state~=nil then return state or nil end
    state=false
    local count=C_Item and C_Item.GetItemCount or GetItemCount
    if count then
        local ok,n=pcall(count,id,true) -- true: the bank counts too
        n=ok and Readable(n)
        if type(n)=="number" and n>0 then state="item" end
    end
    if not state and C_TransmogCollection then
        local has=C_TransmogCollection.PlayerHasTransmogByItemInfo or C_TransmogCollection.PlayerHasTransmog
        if has then
            local ok,known=pcall(has,id)
            if ok and Readable(known)==true then state="look" end
        end
    end
    -- "No" is only final once the client has the item's data; before that it asks again.
    if state or A.ItemInfo(id) then owned[id]=state end
    return state or nil
end
function A.PaintOwnedMark(button)
    local mark=button.ownedMark
    if not mark then return end
    local state=button.forceDone and "item" or (not button.noOwnedMark and A.ItemOwned(button.itemID))
    if not state then mark:Hide() return end
    local size=math.max(10,math.floor((button:GetWidth() or 30)*0.45+0.5))
    mark:SetSize(size,size)
    if state=="look" then
        if mark.SetDesaturated then mark:SetDesaturated(true) end
        mark:SetVertexColor(0.78,0.55,1)
    else
        if mark.SetDesaturated then mark:SetDesaturated(false) end
        mark:SetVertexColor(1,1,1)
    end
    mark:Show()
end
-- Repaints the ticks of the icons on screen (the guide is open) a moment after a change.
local ownedQueued=false
function A.RefreshOwnedMarks()
    wipe(owned)
    if ownedQueued or not (A.frame and A.frame:IsShown()) then return end
    local function Run()
        ownedQueued=false
        if not (A.frame and A.frame:IsShown()) then return end
        for _,buttons in pairs(A.itemButtonsByID) do
            for button in pairs(buttons) do
                if button:IsVisible() then A.PaintOwnedMark(button) end
            end
        end
    end
    if C_Timer and C_Timer.After then ownedQueued=true C_Timer.After(0.5,Run) else Run() end
end
do
    local watch=CreateFrame("Frame")
    for _,event in ipairs({"BAG_UPDATE_DELAYED","PLAYER_EQUIPMENT_CHANGED","PLAYERBANKSLOTS_CHANGED","TRANSMOG_COLLECTION_UPDATED","TRANSMOG_COLLECTION_SOURCE_ADDED","TRANSMOG_COLLECTION_SOURCE_REMOVED"}) do
        pcall(watch.RegisterEvent,watch,event) -- not every client has the transmog events
    end
    watch:SetScript("OnEvent",function() A.RefreshOwnedMarks() end)
end

function A.PaintItemButton(button)
    IndexButton(button)
    local itemName,_,quality,_,_,_,_,_,_,icon=A.ItemInfo(button.itemLink or button.itemID)
    if not itemName and button.itemLink then itemName,_,quality,_,_,_,_,_,_,icon=A.ItemInfo(button.itemID) end
    if not quality and button.itemID and C_Item and C_Item.GetItemQualityByID then local ok,value=pcall(C_Item.GetItemQualityByID,button.itemID) if ok then quality=value end end
    quality=quality or button.fallbackQuality
    local rgb=A.qualityColors[(quality or 1)+1] or A.qualityColors[2]
    if button.border.solid or not button.border.SetVertexColor then button.border:SetColorTexture(rgb[1],rgb[2],rgb[3],1)
    else button.border:SetVertexColor(rgb[1],rgb[2],rgb[3],1) end
    if button.nameLabel then
        button.nameLabel:SetText(itemName or button.fallbackName or L["Item"])
        button.nameLabel:SetTextColor(rgb[1],rgb[2],rgb[3])
    end
    if icon==0 or icon=="" or icon==134400 then icon=nil end
    if not icon and button.itemID and C_Item and C_Item.GetItemIconByID then icon=C_Item.GetItemIconByID(button.itemID) end
    if not icon and button.itemID and GetItemIcon then icon=GetItemIcon(button.itemID) end
    if icon==0 or icon=="" or icon==134400 then icon=nil end
    local fallback=button.fallbackIcon
    if fallback=="" or fallback==0 then fallback=nil end
    if type(fallback)=="string" and fallback~="" and not fallback:find("[\\/]") then fallback="Interface\\Icons\\"..fallback end
    if not icon then icon=fallback end
    local loaded=button.icon:SetTexture(icon or 134400)
    if loaded==false then
        if not fallback or button.icon:SetTexture(fallback)==false then button.icon:SetTexture(134400) end
    end
    if button.questMark then button.questMark:SetShown(button.reward and button.reward.startsQuest~=nil) end
    A.PaintOwnedMark(button)
    if button.itemID and not itemName and not button.requested and C_Item and C_Item.RequestLoadItemDataByID then
        button.requested=true
        C_Item.RequestLoadItemDataByID(button.itemID)
    end
end
local function CreateRewardIcon(parent)
    local b=CreateFrame("Button",nil,parent)
    -- Dark slot, cropped icon and Blizzard's quality-tinted item frame on top.
    local slot=b:CreateTexture(nil,"BACKGROUND")
    slot:SetAllPoints(b)
    slot:SetColorTexture(0,0,0,0.75)
    local tex=b:CreateTexture(nil,"ARTWORK")
    tex:SetPoint("TOPLEFT",b,"TOPLEFT",1,-1)
    tex:SetPoint("BOTTOMRIGHT",b,"BOTTOMRIGHT",-1,1)
    tex:SetTexCoord(0.07,0.93,0.07,0.93)
    local border=b:CreateTexture(nil,"OVERLAY")
    border:SetAllPoints(b)
    if border:SetTexture("Interface\\Common\\WhiteIconFrame")==false then
        -- Fallback for clients without the item frame: quality-coloured slot behind the icon.
        border:SetDrawLayer("BACKGROUND",1)
        border.solid=true
    end
    b.border=border
    b.icon=tex
    -- Items that start a quest carry the quest "!" in the corner, as in the game's bags.
    b.questMark=b:CreateTexture(nil,"OVERLAY",nil,2)
    b.questMark:SetPoint("TOPRIGHT",b,"TOPRIGHT",3,3)
    b.questMark:SetSize(16,16)
    A.SetAtlasOr(b.questMark,"QuestNormal","Interface\\GossipFrame\\AvailableQuestIcon")
    b.questMark:Hide()
    -- Tick for items you already have (see A.ItemOwned).
    b.ownedMark=b:CreateTexture(nil,"OVERLAY",nil,3)
    b.ownedMark:SetPoint("BOTTOMRIGHT",b,"BOTTOMRIGHT",4,-4)
    b.ownedMark:SetSize(14,14)
    b.ownedMark:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
    b.ownedMark:Hide()
    return b
end

-- Shift-compare follows the modifier live: pressing Shift over an item opens the
-- comparison, releasing it closes it (Core forwards MODIFIER_STATE_CHANGED).
local tipOwner
local otherRefresh
local function HideCompare()
    for _,tip in ipairs(GameTooltip.shoppingTooltips or {ShoppingTooltip1,ShoppingTooltip2}) do if tip then tip:Hide() end end
end
local function UpdateCompare(hasLink)
    if hasLink and IsShiftKeyDown() and GameTooltip_ShowCompareItem then
        pcall(GameTooltip_ShowCompareItem,GameTooltip)
    else
        HideCompare()
    end
end

local function ItemTooltip(self)
    local reward=self.reward
    tipOwner=self
    otherRefresh=nil
    GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
    local link=reward.link or select(2,A.ItemInfo(reward.id))
    if link then
        local ok=pcall(GameTooltip.SetHyperlink,GameTooltip,link)
        if not ok then link=nil end
    end
    if not link then
        local rgb=A.qualityColors[(reward.quality or 1)+1] or A.qualityColors[2]
        GameTooltip:SetText(reward.name or L["Item"],rgb[1],rgb[2],rgb[3])
        if reward.tags and #reward.tags>0 then GameTooltip:AddLine(table.concat(reward.tags," · "),0.82,0.82,0.82) end
    end
    if reward.choice then GameTooltip:AddLine(L["Choice reward"],1,0.82,0.25) end
    if self.source then GameTooltip:AddLine(L["Encounter: "]..self.source,1,0.82,0.25,true) end
    if reward.startsQuest then
        GameTooltip:AddLine(L["Starts a quest"]..": "..A.QuestName(reward.startsQuest),1,0.82,0,true)
        GameTooltip:AddLine(L["Click to open the quest."],0.6,0.8,1)
    end
    if A.TierTokenInfo and A.TierTokenInfo(reward) then GameTooltip:AddLine(L["Click to see what it turns into."],0.6,0.8,1) end
    if reward.tipCost then GameTooltip:AddLine(reward.tipCost,1,1,1) end
    local have=A.ItemOwned(reward.id)
    if have=="item" then GameTooltip:AddLine(L["You have this item."],0.35,0.9,0.4)
    elseif have=="look" then GameTooltip:AddLine(L["You have collected this appearance."],0.78,0.55,1) end
    local seen=reward.id and A.StatsDropText and A.db and A.db.statsTooltips~=false and A.StatsDropText(reward.id)
    if seen then GameTooltip:AddLine(seen,0.55,0.8,1,true) end
    GameTooltip:Show()
    UpdateCompare(link~=nil)
end
local function ItemTooltipHide()
    tipOwner=nil
    HideCompare()
    GameTooltip:Hide()
end

-- Any item tooltip the addon shows elsewhere (tracker loot, item links in the guide's text):
-- comparison with your gear only while Shift is held. `refresh` redraws the tooltip when
-- Shift is pressed or released.
function A.ShiftCompare(owner,refresh)
    tipOwner=owner
    otherRefresh=refresh
    UpdateCompare(true)
end
function A.ShiftCompareDone()
    tipOwner=nil
    otherRefresh=nil
    HideCompare()
end
function A.RefreshItemCompare()
    if not tipOwner then return end
    if not (tipOwner:IsVisible() and GameTooltip:IsOwned(tipOwner)) then tipOwner=nil otherRefresh=nil return end
    if otherRefresh then otherRefresh(tipOwner) else ItemTooltip(tipOwner) end
end

-- Item links the game returns are "secret" values; chat refuses them when an addon passes
-- them on. Build a plain link from the item id, its name and quality instead, in the
-- client's own format (|cnIQ<quality>: colour, 18 fields after the id, your level in the
-- 9th, like the links in the chat window). The server silently drops messages with links
-- in another format or with a name that isn't the item's, so the client's name wins over
-- the guide's.
local function Readable(value)
    if issecretvalue and issecretvalue(value) then return nil end
    return value
end
local function PlainLink(reward)
    local id=reward.id
    if type(id)~="number" then return nil end
    local name
    if C_Item and C_Item.GetItemNameByID then
        local ok,value=pcall(C_Item.GetItemNameByID,id)
        name=ok and A.PlainText(value) or nil
    end
    local info,_,infoQuality=A.ItemInfo(id)
    name=name or A.PlainText(info) or reward.name
    if not name or name=="" then return nil end
    local quality
    if C_Item and C_Item.GetItemQualityByID then
        local ok,value=pcall(C_Item.GetItemQualityByID,id)
        quality=ok and Readable(value) or nil
    end
    quality=tonumber(quality or Readable(infoQuality) or reward.quality) or 1
    local level=Readable(UnitLevel and UnitLevel("player"))
    level=type(level)=="number" and level>0 and level or ""
    return ("|cnIQ%d:|Hitem:%d::::::::%s::::::::::|h[%s]|h|r"):format(quality,id,level,name)
end

A.PlainItemLink=PlainLink
-- Shift-click prints the link as its own line in your chat window ("FDS: [item]"); shift-
-- click that line to put it in the chat box. The addon never writes into the chat box
-- itself: text an addon puts there can fail to send, and opening the box from addon code
-- can block later messages until a reload. Clicking the printed line goes through the
-- game's own chat code.
function A.InsertChatLink(link)
    if not link then return end
    local frame=DEFAULT_CHAT_FRAME or ChatFrame1
    if frame then frame:AddMessage("|cffffd100FDS:|r "..link.."  |cffaaaaaa"..L["shift-click the link to post it"].."|r") end
end

local function ItemClick(self)
    if IsModifiedClick and IsModifiedClick("CHATLINK") then
        A.InsertChatLink(PlainLink(self.reward))
        return
    end
    if self.reward.startsQuest and A.OpenQuest then A.OpenQuest(self.reward.questArea,self.reward.startsQuest) return end
    -- A tier token: a menu of the pieces it turns into.
    if A.ShowTierTokenMenu and A.TierTokenInfo and A.TierTokenInfo(self.reward) then
        GameTooltip:Hide()
        A.ShowTierTokenMenu(self,self.reward)
        return
    end
    -- "All encounters": open the boss that drops the item, with the item lit up.
    local reward=self.reward
    if reward.raidBossIndex and A.OpenRaidBoss then
        A.OpenRaidBoss(nil,reward.raidBossIndex,reward.id or reward.name)
        return
    end
    if reward.openBoss and reward.openArea and A.OpenBoss then
        A.searchItem=reward.id or reward.name
        A.OpenBoss(reward.openArea,reward.openBoss)
    end
end

-- nameLabel: a font string that shows the item's name in its quality colour (loot rows).
function A.RewardIcon(parent,x,y,reward,size,nameLabel)
    local b=A.Acquire(parent,"rewardIcon",CreateRewardIcon)
    b:SetAlpha(1) -- pooled: a dimmed (optional) icon must not stay dimmed
    size=size or 30
    b:SetSize(size,size)
    b:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y)
    b.reward=reward
    b.itemID=reward.id
    b.itemLink=reward.link
    b.fallbackName=reward.name
    b.fallbackQuality=reward.quality
    b.fallbackIcon=reward.icon
    b.source=reward.source
    b.tags=reward.tags
    b.isChoice=reward.choice
    b.nameLabel=nameLabel
    b.noOwnedMark=reward.noOwnedMark
    b.forceDone=reward.forceDone
    b.requested=nil
    A.PaintItemButton(b)
    b:SetScript("OnShow",A.PaintItemButton)
    b:SetScript("OnEnter",ItemTooltip)
    b:SetScript("OnLeave",ItemTooltipHide)
    b:SetScript("OnClick",ItemClick)
    return b
end

-- Compact item labels. The client's own item data wins (current build, localized);
-- guide tags are only a fallback while item data is not cached yet.
local HAND={INVTYPE_WEAPONMAINHAND="MH",INVTYPE_WEAPONOFFHAND="OH",INVTYPE_HOLDABLE="OH",INVTYPE_WEAPON="1H",INVTYPE_2HWEAPON="2H"}
local WEAPON_SHORT={
    enUS={[0]="Axe",[1]="Axe",[2]="Bow",[3]="Gun",[4]="Mace",[5]="Mace",[6]="Polearm",[7]="Sword",[8]="Sword",[10]="Staff",[13]="Fist",[15]="Dagger",[16]="Thrown",[18]="Crossbow",[19]="Wand",[20]="Fishing pole"},
    deDE={[0]="Axt",[1]="Axt",[2]="Bogen",[3]="Gewehr",[4]="Kolben",[5]="Kolben",[6]="Stange",[7]="Schwert",[8]="Schwert",[10]="Stab",[13]="Faust",[15]="Dolch",[16]="Wurfw.",[18]="Armbrust",[19]="Wand",[20]="Angel"},
    frFR={[0]="Hache",[1]="Hache",[2]="Arc",[3]="Fusil",[4]="Masse",[5]="Masse",[6]="Hast",[7]="Épée",[8]="Épée",[10]="Bâton",[13]="Poing",[15]="Dague",[16]="Jet",[18]="Arbalète",[19]="Wand",[20]="Canne"},
    esES={[0]="Hacha",[1]="Hacha",[2]="Arco",[3]="Fusil",[4]="Maza",[5]="Maza",[6]="Asta",[7]="Espada",[8]="Espada",[10]="Bastón",[13]="Puño",[15]="Daga",[16]="Arrojad.",[18]="Ballesta",[19]="Varita",[20]="Caña"},
}
WEAPON_SHORT.esMX=WEAPON_SHORT.esES
local SLOT_EN={INVTYPE_HEAD="Head",INVTYPE_NECK="Neck",INVTYPE_SHOULDER="Shoulder",INVTYPE_BODY="Shirt",INVTYPE_CHEST="Chest",INVTYPE_ROBE="Chest",INVTYPE_WAIST="Waist",INVTYPE_LEGS="Legs",INVTYPE_FEET="Feet",INVTYPE_WRIST="Wrist",INVTYPE_HAND="Hands",INVTYPE_FINGER="Ring",INVTYPE_TRINKET="Trinket",INVTYPE_CLOAK="Back",INVTYPE_RANGED="Ranged",INVTYPE_RANGEDRIGHT="Ranged",INVTYPE_THROWN="Thrown",INVTYPE_RELIC="Relic",INVTYPE_TABARD="Tabard"}
local ARMOR_EN={[1]="Cloth",[2]="Leather",[3]="Mail",[4]="Plate"}
local ARMOR_KEEP={[1]=true,[2]=true,[3]=true,[4]=true}
local TAG_HAND={["main hand"]="MH",["main-hand"]="MH",["off hand"]="OH",["off-hand"]="OH",["one-hand"]="1H",["two-hand"]="2H"}
local TAG_SLOTS={"head","shoulder","chest","wrist","hands","waist","legs","feet","back","ring","finger","neck","trinket","shield","ranged"}
local TAG_KINDS={"cloth","leather","mail","plate","sword","axe","mace","dagger","staff","polearm","wand","bow","gun","crossbow","thrown","fist weapon","relic"}
local function Capital(text) return (text:gsub("^%l",string.upper)) end
-- Recipe subclasses, for when the addon language is not the client's.
local RECIPE_EN={[1]="Leatherworking",[2]="Tailoring",[3]="Engineering",[4]="Blacksmithing",[5]="Cooking",[6]="Alchemy",[7]="First Aid",[8]="Enchanting",[9]="Fishing"}
-- Without item data: the kinds of recipe only one profession uses.
local RECIPE_PREFIX={Plans="Blacksmithing",Schematic="Engineering",Formula="Enchanting"}

function A.LootType(item)
    local instant=C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
    if instant and item.id then
        local ok,_,_,subType,equipLoc,_,classID,subClassID=pcall(instant,item.id)
        -- Recipes (patterns, plans, formulas, the camp blueprints): the profession they belong to.
        if ok and classID==9 then
            local profession=(not A.UseClientNames() and RECIPE_EN[subClassID]) or subType or RECIPE_EN[subClassID]
            if type(profession)=="string" and profession~="" then return profession end
        end
        if ok and equipLoc and equipLoc~="" then
            -- Client names when they are in the chosen language, English tables otherwise.
            local clientText=A.UseClientNames()
            local language=A.UILanguage()
            local slot=HAND[equipLoc]
            if not slot and equipLoc~="INVTYPE_SHIELD" then slot=clientText and _G[equipLoc] or SLOT_EN[equipLoc] end
            local kind
            if classID==2 then
                local short=WEAPON_SHORT[language] or (not clientText and WEAPON_SHORT.enUS)
                kind=short and short[subClassID] or subType
            elseif classID==4 and (ARMOR_KEEP[subClassID] or equipLoc=="INVTYPE_SHIELD") then
                kind=clientText and subType or ARMOR_EN[subClassID] or "Shield"
            end
            if equipLoc=="INVTYPE_CLOAK" or equipLoc=="INVTYPE_ROBE" then kind=nil end
            if slot and kind then return slot.." · "..kind end
            if slot or kind then return slot or kind end
        end
    end
    local tags={}
    for _,tag in ipairs(item.tags or {}) do tags[tag]=true end
    local slot
    for tag,short in pairs(TAG_HAND) do if tags[tag] then slot=short break end end
    if not slot then
        for _,tag in ipairs(TAG_SLOTS) do if tags[tag] then slot=L[Capital(tag=="finger" and "ring" or tag)] break end end
    end
    local kind
    for _,tag in ipairs(TAG_KINDS) do if tags[tag] then kind=L[Capital(tag=="fist weapon" and "fist" or tag)] break end end
    if slot and kind then return slot.." · "..kind end
    if not slot and not kind and item.name then
        local profession=RECIPE_PREFIX[item.name:match("^(%a+): ") or ""]
        if profession then return profession end
    end
    return slot or kind or ""
end

-- Recipe item id -> the item it makes (warcraftdb: recipe "teaches" spell, spell "creates").
-- Covers the recipes in the guide's loot and the ones behind situational items.
A.RECIPE_MAKES={
    [6476]=6468,[11610]=11608,[11813]=11811,[12713]=12420,
    [12833]=12796,[12834]=12790,[12835]=12798,[12837]=12794,[12838]=12784,[12839]=12783,
    [14512]=14154,[14514]=14153,[15730]=15047,[18653]=18587,[18655]=18637,
    [249520]=249470,[249521]=249473,[250185]=250077,
    [251340]=250488,[251345]=250493,[251350]=250498,[251354]=250502,[251382]=250530,[251398]=250546,[251406]=250554,
    [252773]=252434,[252779]=252496,[252794]=252445,[252816]=252455,[252818]=252514,[252823]=252458,
    [252825]=252519,[252867]=252547,[252896]=252562,[252897]=252563,[252938]=252604,
    [253976]=253975,[253982]=253981,[253984]=253983,[253986]=253985,
    [254040]=254039,[254042]=254041,[254098]=254097,[254102]=254101,[254106]=254105,
    [264231]=260821,[273957]=273889,[273958]=273890,[273959]=273891,
}
-- The small second icon on a loot row: the item a recipe makes, or the recipe of a crafted item.
local pairs_cache={}
function A.RecipePair(id,name,kind)
    local key=id..kind
    local reward=pairs_cache[key]
    if not reward then
        reward={id=id,name=name,tipCost=kind=="recipe" and L["The recipe for this item."] or L["Made with this recipe."]}
        pairs_cache[key]=reward
    end
    return reward
end

local function CreateLootRow(parent)
    local row=CreateFrame("Button",nil,parent)
    row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight","ADD")
    row.label=A.Text(row,"GameFontHighlightSmall",40,-3,100,"")
    row.label:SetWordWrap(false)
    row.kind=A.Text(row,"GameFontHighlightSmall",40,-19,100,"")
    row.kind:SetTextColor(0.8,0.75,0.65)
    local face,size,flags=row.kind:GetFont()
    if face and size then row.kind:SetFont(face,size-1,flags) end
    row.kind:SetWordWrap(false)
    row.drop=row:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    row.drop:SetJustifyH("RIGHT")
    row.drop:SetTextColor(0.6,0.6,0.6,0.75)
    if face and size then row.drop:SetFont(face,size-1,flags) end
    -- Lit when the row is the item a search result pointed at.
    row.found=row:CreateTexture(nil,"BACKGROUND")
    row.found:SetAllPoints(row)
    row.found:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
    row.found:SetBlendMode("ADD")
    row.found:SetVertexColor(1,0.8,0.3)
    row.found:Hide()
    return row
end

-- Compact 30 px item rows: 26 px icon, name (truncated, full name in the tooltip)
-- and a short type line such as "MH · Fist" or "Shoulder · Leather".
function A.LootItemRow(parent,x,y,width,item)
    local row=A.Acquire(parent,"lootRow",CreateLootRow)
    row:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y)
    row:SetSize(width,36)
    local pair=item.pair
    if not pair and item.id and A.RECIPE_MAKES[item.id] then
        pair=A.RecipePair(A.RECIPE_MAKES[item.id],item.name and item.name:match("^[^:]+: (.+)$"),"made")
    end
    local textWidth=pair and width-70 or width-42
    row.label:SetWidth(textWidth)
    row.label:SetText(item.name or L["Item"])
    local icon=A.RewardIcon(row,1,-2,item,32,row.label) -- paints the name and its colour too
    if pair then A.RewardIcon(row,width-26,-6,pair,24) end
    local drop=type(item.drop)=="number" and item.drop>0 and A.DropText(item.drop) or nil
    row.drop:ClearAllPoints()
    row.drop:SetPoint("TOPRIGHT",row,"TOPRIGHT",pair and -30 or -2,-19)
    row.drop:SetText(drop or "")
    row.kind:SetWidth(drop and textWidth-38 or textWidth)
    local kind=item.startsQuest and ("|cffffd100"..L["Starts a quest"].."|r") or item.costText or A.LootType(item)
    -- tipCost: a price kept for the tooltip so the line can show the slot; shown here only
    -- when the item has no slot or type to show.
    if kind=="" and item.tipCost then kind=item.tipCost end
    row.kind:SetText(kind)
    row.found:SetShown(A.searchItem~=nil and (item.id or item.name)==A.searchItem)
    row:SetScript("OnEnter",function() ItemTooltip(icon) end)
    row:SetScript("OnLeave",ItemTooltipHide)
    row:SetScript("OnClick",function() ItemClick(icon) end)
    return row
end

-- 25 -> "25%", 2.5 -> "2.5%", 0.04 -> "0.04%".
function A.DropText(percent)
    if percent>=10 then return ("%d%%"):format(math.floor(percent+0.5)) end
    if percent>=1 then return (("%.1f"):format(percent):gsub("%.0$",""))..'%' end
    return (("%.2f"):format(percent):gsub("0$",""))..'%'
end

A.LOOT_ROW_STEP=40
-- Up to three columns; a column needs about 160 px to keep names readable.
function A.LootGrid(parent,x,y,width,items)
    local columns=math.max(1,math.min(3,math.floor((width+8)/190)))
    local cellWidth=(width-(columns-1)*8)/columns
    for i,item in ipairs(items) do
        A.LootItemRow(parent,x+((i-1)%columns)*(cellWidth+8),y-math.floor((i-1)/columns)*A.LOOT_ROW_STEP,cellWidth,item)
    end
    return y-math.ceil(#items/columns)*A.LOOT_ROW_STEP
end

for key,texts in pairs({
    ["Made with this recipe."]={deDE="Wird mit diesem Rezept hergestellt.",frFR="Fabriqué avec cette recette.",esES="Se fabrica con esta receta.",esMX="Se fabrica con esta receta.",itIT="Si crea con questa ricetta.",ptBR="Fabricado com esta receita.",ruRU="Создаётся по этому рецепту.",koKR="이 도안으로 제작합니다.",zhCN="用此配方制造。",zhTW="用此配方製造。"},
    ["The recipe for this item."]={deDE="Das Rezept für diesen Gegenstand.",frFR="La recette de cet objet.",esES="La receta de este objeto.",esMX="La receta de este objeto.",itIT="La ricetta di questo oggetto.",ptBR="A receita deste item.",ruRU="Рецепт этого предмета.",koKR="이 아이템의 도안입니다.",zhCN="此物品的配方。",zhTW="此物品的配方。"},
    ["You have this item."]={deDE="Du besitzt diesen Gegenstand.",frFR="Vous possédez cet objet.",esES="Tienes este objeto.",esMX="Tienes este objeto.",itIT="Possiedi questo oggetto.",ptBR="Você tem este item.",ruRU="У вас есть этот предмет.",koKR="이 아이템을 가지고 있습니다.",zhCN="你拥有此物品。",zhTW="你擁有此物品。"},
    ["You have collected this appearance."]={deDE="Du hast diese Vorlage gesammelt.",frFR="Vous avez collecté cette apparence.",esES="Has conseguido esta apariencia.",esMX="Has conseguido esta apariencia.",itIT="Hai collezionato questo aspetto.",ptBR="Você coletou esta aparência.",ruRU="Вы собрали этот облик.",koKR="이 형상을 수집했습니다.",zhCN="你已收集此外观。",zhTW="你已收集此外觀。"},
    ["Ticks on items you have"]={deDE="Haken bei eigenen Gegenständen",frFR="Coches des objets possédés",esES="Marcas en objetos que tienes",esMX="Marcas en objetos que tienes",itIT="Spunte sugli oggetti posseduti",ptBR="Marcas em itens que você tem",ruRU="Отметки имеющихся предметов",koKR="보유 아이템 표시",zhCN="已拥有物品标记",zhTW="已擁有物品標記"},
    ["A tick on item icons: green when the item is in your bags, in your bank or equipped, violet when you have only collected its appearance."]={deDE="Ein Haken auf Gegenstandssymbolen: grün, wenn der Gegenstand in deinen Taschen, auf der Bank oder angelegt ist, violett, wenn du nur seine Vorlage gesammelt hast.",frFR="Une coche sur les icônes d'objets : verte si l'objet est dans vos sacs, à la banque ou équipé, violette si vous n'avez collecté que son apparence.",esES="Una marca en los iconos de objetos: verde si el objeto está en tus bolsas, en el banco o equipado; violeta si solo has conseguido su apariencia.",esMX="Una marca en los iconos de objetos: verde si el objeto está en tus bolsas, en el banco o equipado; violeta si solo has conseguido su apariencia.",itIT="Una spunta sulle icone degli oggetti: verde se l'oggetto è nelle borse, in banca o equipaggiato, viola se hai collezionato solo il suo aspetto.",ptBR="Uma marca nos ícones de itens: verde se o item está nas bolsas, no banco ou equipado; violeta se você coletou apenas a aparência.",ruRU="Галочка на значках предметов: зелёная, если предмет в сумках, в банке или надет; фиолетовая, если собран только его облик.",koKR="아이템 아이콘의 체크 표시: 가방이나 은행에 있거나 착용 중이면 녹색, 형상만 수집했으면 보라색입니다.",zhCN="物品图标上的对勾：物品在背包、银行或已装备时为绿色，仅收集了外观时为紫色。",zhTW="物品圖示上的勾選：物品在背包、銀行或已裝備時為綠色，僅收集了外觀時為紫色。"},
}) do
    for locale,text in pairs(texts) do
        A.locales[locale]=A.locales[locale] or {}
        A.locales[locale][key]=A.locales[locale][key] or text
    end
end
