local _, A = ...
local L = A.L

-- Reals vendor: what Pix Xizzix in Booty Bay sells for Tarnished Undermine Reals.
-- The list comes from Wowhead's Forever data. When you open her window the addon
-- reads her real stock and prices (A.db.realsStock) and shows that instead.

local REAL_CURRENCY=3469
local REAL_CAP=165
local VENDOR={name="Pix Xizzix",npc=227853,where="Booty Bay, Stranglethorn Vale",map={1434,28.4,75.8}}

-- id, cost in Reals, quality, category, class (for class items), slot/kind tag
local ITEMS={
    -- Epic belts, one per class and spec
    {272393,100,4,"belts","MAGE","cloth"},
    {272394,100,4,"belts","PRIEST","cloth"},
    {272395,100,4,"belts","ROGUE","leather"},
    {272396,100,4,"belts","DRUID","leather"},
    {272398,100,4,"belts","DRUID","leather"},
    {272401,100,4,"belts","DRUID","leather"},
    {272397,100,4,"belts","HUNTER","mail"},
    {272399,100,4,"belts","SHAMAN","mail"},
    {272402,100,4,"belts","SHAMAN","mail"},
    {272410,100,4,"belts","SHAMAN","mail"},
    {272403,100,4,"belts","WARRIOR","plate"},
    {272404,100,4,"belts","PALADIN","plate"},
    {272405,100,4,"belts","PALADIN","plate"},
    -- Engineering-style trinkets
    {272437,125,3,"trinkets",nil,"trinket"},
    {272438,125,3,"trinkets",nil,"trinket"},
    {272439,125,3,"trinkets",nil,"trinket"},
    {272440,125,3,"trinkets",nil,"trinket"},
    -- Relics
    {272434,50,3,"relics","PALADIN","libram"},
    {272435,50,3,"relics","PALADIN","libram"},
    {272436,50,3,"relics","PALADIN","libram"},
    {272431,50,3,"relics","SHAMAN","totem"},
    {272432,50,3,"relics","SHAMAN","totem"},
    {272433,50,3,"relics","SHAMAN","totem"},
    {272427,50,3,"relics","DRUID","idol"},
    {272428,50,3,"relics","DRUID","idol"},
    {272429,50,3,"relics","DRUID","idol"},
    {272430,50,3,"relics","DRUID","idol"},
    -- Rings and cloaks
    {272406,75,3,"jewelry",nil,"finger"},
    {272407,75,3,"jewelry",nil,"finger"},
    {272408,75,3,"jewelry",nil,"finger"},
    {272409,75,3,"jewelry",nil,"finger"},
    {272411,75,3,"jewelry",nil,"back"},
    {272413,75,3,"jewelry",nil,"back"},
    {272414,75,3,"jewelry",nil,"back"},
    {272415,75,3,"jewelry",nil,"back"},
    -- Supplies
    {272151,5,2,"supplies",nil,"container"},
}
A.realsItems=ITEMS

-- Item types: the filter buttons in the page.
local TYPES={
    {key="belts",label="Epic belts",icon="INV_Belt_13"},
    {key="trinkets",label="Trinkets",icon="INV_Gizmo_02"},
    {key="jewelry",label="Rings and cloaks",icon="INV_Jewelry_Ring_15"},
    {key="relics",label="Relics",icon="INV_Relics_IdolofRejuvenation"},
    {key="supplies",label="Supplies",icon="INV_Box_02"},
}
-- Classes: the side tabs on the right.
local CLASSES={"WARRIOR","PALADIN","HUNTER","ROGUE","PRIEST","SHAMAN","MAGE","WARLOCK","DRUID"}
local function ClassName(key) return (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[key]) or (key:sub(1,1)..key:sub(2):lower()) end
local function ClassIcon(key) return "Interface\\Icons\\ClassIcon_"..key:sub(1,1)..key:sub(2):lower() end
local BY_ID={}
for _,row in ipairs(ITEMS) do BY_ID[row[1]]=row end

local function Icon(file,size) return ("|T%s:%d:%d|t"):format(tostring(file),size or 14,size or 14) end

function A.RealsOwned()
    if A.RealsInBags then
        local ok,n=pcall(A.RealsInBags)
        if ok and type(n)=="number" then return n end
    end
    if C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo then
        local ok,info=pcall(C_CurrencyInfo.GetCurrencyInfo,REAL_CURRENCY)
        if ok and type(info)=="table" and type(info.quantity)=="number" then return info.quantity end
    end
    return 0
end

local function PlayerClass() local _,class=UnitClass("player") return class end

-- The list to show: her scanned stock if we have it, else the web list.
local function Stock()
    local scan=A.db and A.db.realsStock
    if type(scan)=="table" and type(scan.items)=="table" and #scan.items>0 then
        local list={}
        for _,entry in ipairs(scan.items) do
            local known=BY_ID[entry.id]
            list[#list+1]={entry.id,entry.cost or (known and known[2]) or 0,(known and known[3]) or entry.quality or 1,
                (known and known[4]) or "supplies",known and known[5],known and known[6],stock=entry.stock}
        end
        -- The vendor only shows you the class items of your own class: keep the other classes'
        -- items from the full list.
        local have={}
        for _,row in ipairs(list) do have[row[1]]=true end
        for _,row in ipairs(ITEMS) do
            if row[5] and not have[row[1]] then list[#list+1]=row end
        end
        return list,scan
    end
    return ITEMS,nil
end

-- Read Pix Xizzix's window (or any vendor that takes Reals) into A.db.realsStock.
function A.ScanRealsVendor()
    if not (GetMerchantNumItems and GetMerchantItemCostInfo and GetMerchantItemCostItem) then return end
    local count=GetMerchantNumItems() or 0
    local items={}
    for i=1,count do
        local link=GetMerchantItemLink and GetMerchantItemLink(i)
        local id=link and tonumber(link:match("item:(%d+)"))
        local stock
        if GetMerchantItemInfo then
            local _,_,_,_,numAvailable=GetMerchantItemInfo(i)
            if type(numAvailable)=="number" and numAvailable>=0 then stock=numAvailable end
        end
        local cost
        for c=1,(GetMerchantItemCostInfo(i) or 0) do
            local _,value,costLink,currencyName=GetMerchantItemCostItem(i,c)
            local currencyID=costLink and tonumber(costLink:match("currency:(%d+)"))
            if currencyID==REAL_CURRENCY or (currencyName and tostring(currencyName):find("Undermine Real",1,true)) then cost=value end
        end
        if id and cost then items[#items+1]={id=id,cost=cost,stock=stock} end
    end
    if #items==0 then return end
    A.db.realsStock={time=time and time() or 0,npc=UnitName and UnitName("npc") or nil,items=items}
    A.RefreshReals()
end

local function Section(content,y,width,title,icon)
    A.PoolText(content,"GameFontNormalLarge",8,y,width-16,(icon and (Icon(icon,18).." ") or "")..title)
    local rule=A.PoolTexture(content,"ARTWORK")
    rule:SetColorTexture(0.85,0.68,0.3,0.35)
    rule:SetSize(width-16,1)
    rule:SetPoint("TOPLEFT",content,"TOPLEFT",8,y-22)
    return y-30
end

local function Header(content,y,width)
    local owned=A.RealsOwned()
    local amount=A.PoolText(content,"GameFontNormalLarge",12,y,260,Icon(A.REAL_ICON,20).." "..L["Reals"]..":  |cffffffff"..owned.."|r / "..REAL_CAP)
    amount:SetWordWrap(false)
    local amountWidth=math.min(260,math.ceil(amount:GetStringWidth() or 150))
    local pin=A.PoolMapButton(content,22,VENDOR.name,L[VENDOR.where],VENDOR.map)
    pin:ClearAllPoints()
    pin:SetPoint("TOPRIGHT",content,"TOPRIGHT",-10,y+1)
    -- Smaller text on the same row: who sells it and where.
    local x=12+amountWidth+14
    local sold=A.PoolText(content,"GameFontHighlightSmall",x,y-5,math.max(60,width-x-44),L["Sold by %s in %s (%.1f, %.1f)."]:format(VENDOR.name,L[VENDOR.where],VENDOR.map[2],VENDOR.map[3]))
    y=y-math.max(26,(sold:GetStringHeight() or 12)+10)
    if owned>=REAL_CAP then
        local warn=A.PoolText(content,"GameFontNormal",12,y,width-24,Icon("Interface\\DialogFrame\\UI-Dialog-Icon-AlertNew",14).." "..L["You are at the cap: new Reals are lost until you spend some."])
        warn:SetTextColor(1,0.35,0.25)
        y=y-20
    end
    return y-4,owned
end

local function CreateTypeButton(parent)
    local button=CreateFrame("Button",nil,parent,"BackdropTemplate")
    button:SetSize(28,28)
    button:SetBackdrop({edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",edgeSize=8})
    button.icon=button:CreateTexture(nil,"ARTWORK")
    button.icon:SetPoint("TOPLEFT",button,"TOPLEFT",3,-3)
    button.icon:SetPoint("BOTTOMRIGHT",button,"BOTTOMRIGHT",-3,3)
    button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square","ADD")
    return button
end

local function TypeButton(content,x,y,active,icon,tip,onClick)
    local button=A.Acquire(content,"realsType",CreateTypeButton)
    button:SetPoint("TOPLEFT",content,"TOPLEFT",x,y)
    button.icon:SetTexture(icon)
    button.icon:SetTexCoord(0.07,0.93,0.07,0.93)
    button.icon:SetDesaturated(not active)
    button.icon:SetAlpha(active and 1 or 0.55)
    button:SetBackdropBorderColor(active and 1 or 0.4,active and 0.8 or 0.4,0.25,1)
    button:SetScript("OnClick",onClick)
    button:SetScript("OnEnter",function(self) GameTooltip:SetOwner(self,"ANCHOR_RIGHT") GameTooltip:SetText(tip) GameTooltip:Show() end)
    button:SetScript("OnLeave",function() GameTooltip:Hide() end)
    return button
end

-- "ALL" or a class key; nil in the saved setting means your own class.
local function CurrentClass()
    local class=A.db.realsClass or PlayerClass()
    if class=="ALL" then return class end
    for _,c in ipairs(CLASSES) do if c==class then return class end end
    return "ALL"
end

-- What a Damaged Undermine Supply Crate can hold: random crafting materials.
local CRATE_EXAMPLES={12363,13468,7076,7078,7080,7082,12808,12803,14047,12359,8831,8838,4304,14344}
local function CrateContents(content,y,width)
    local fs=A.PoolText(content,"GameFontHighlightSmall",12,y,width-24,L["Each crate holds a random handful of crafting materials: ore and bars, herbs, leather, cloth, elemental essences and enchanting materials. The rare finds are Arcane Crystal and Black Lotus."])
    fs:SetTextColor(0.85,0.78,0.65)
    y=y-fs:GetStringHeight()-6
    local x=12
    for _,id in ipairs(CRATE_EXAMPLES) do
        if A.ItemInfo and not A.ItemInfo(id) and C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID,id) end
        if x+24>width-8 then x=12 y=y-24 end
        A.RewardIcon(content,x,y,{id=id},20)
        x=x+24
    end
    return y-30
end

local function RenderReals(page)
    local content=page.content
    A.WipeChildren(content)
    local width=math.max(420,page.scroll:GetWidth()-4)
    content:SetWidth(width)
    local y,owned=Header(content,-6,width)
    local class=CurrentClass()
    local list=Stock()
    -- Everything this class can buy: its own class items plus the items for everyone.
    local byType={}
    for _,row in ipairs(list) do
        if not row[5] or class=="ALL" or row[5]==class then
            local cost=row[2] or 0
            local color=owned>=cost and "|cff40ff40" or "|cffff6060"
            local text=Icon(A.REAL_ICON).." "..color..cost.."|r"
            if row[5] and class=="ALL" then text=text.."  ·  "..ClassName(row[5]) end
            if row.stock and row.stock>0 then text=text.."  ·  "..L["%d in stock"]:format(row.stock) end
            if A.ItemInfo and not A.ItemInfo(row[1]) and C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID,row[1]) end
            local key=row[4] or "supplies"
            byType[key]=byType[key] or {}
            table.insert(byType[key],{id=row[1],quality=row[3],tags={row[6]},costText=text,_cost=cost})
        end
    end
    -- Type filter row: All, then each type this class has items in.
    local pick=A.db.realsType
    if pick and not byType[pick] then pick=nil end
    -- Class row: All classes, then the nine classes.
    local x=12
    TypeButton(content,x,y,class=="ALL","Interface\\Icons\\INV_Misc_GroupNeedMore",L["All classes"],function() A.db.realsClass="ALL" A.RefreshReals() end)
    x=x+40
    for _,c in ipairs(CLASSES) do
        local key=c
        local button=TypeButton(content,x,y,class==key,ClassIcon(key),ClassName(key),function()
            A.db.realsClass=key~=PlayerClass() and key or nil
            A.RefreshReals()
        end)
        -- Same class pictures as the PvP class picker.
        local c=CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[key]
        if c then
            button.icon:SetTexture("Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes")
            button.icon:SetTexCoord(c[1]+0.015,c[2]-0.015,c[3]+0.015,c[4]-0.015)
        end
        x=x+32
    end
    -- Types on the same row, after a thin divider.
    local bar=A.PoolTexture(content,"ARTWORK")
    bar:SetColorTexture(0.85,0.68,0.3,0.45)
    bar:SetSize(1,24)
    bar:SetPoint("TOPLEFT",content,"TOPLEFT",x+5,y-2)
    x=x+14
    TypeButton(content,x,y,pick==nil,"Interface\\Icons\\INV_Misc_Bag_10",L["All types"],function() A.db.realsType=nil A.RefreshReals() end)
    x=x+40
    for _,t in ipairs(TYPES) do
        if byType[t.key] then
            local key=t.key
            TypeButton(content,x,y,pick==key,"Interface\\Icons\\"..t.icon,L[t.label].." ("..#byType[key]..")",function() A.db.realsType=key A.RefreshReals() end)
            x=x+32
        end
    end
    y=y-38
    local shown=0
    for _,t in ipairs(TYPES) do
        local items=byType[t.key]
        if items and (pick==nil or pick==t.key) then
            table.sort(items,function(a,b) if a._cost~=b._cost then return a._cost>b._cost end return a.id>b.id end)
            y=Section(content,y,width,L[t.label],"Interface\\Icons\\"..t.icon)
            y=A.LootGrid(content,4,y,width-8,items)-10
            if t.key=="supplies" then y=CrateContents(content,y,width) end
            shown=shown+#items
        end
    end
    if shown==0 then
        A.PoolText(content,"GameFontDisable",12,y,width-24,L["Nothing here for this class."])
        y=y-20
    end
    content:SetHeight(math.max(1,-y+10))
end

function A.RefreshReals()
    local f=A.frame
    local page=f and f.realsPage
    if not page or not page:IsShown() then return end
    RenderReals(page)
    page.scroll:UpdateScrollChildRect()
    if page.scroll.SyncScrollBar then page.scroll:SyncScrollBar() end
end

function A.CreateRealsPage(f)
    local page=CreateFrame("Frame",nil,f.Inset)
    page:SetAllPoints(f.Inset)
    page:Hide()
    f.realsPage=page
    local heading=page:CreateFontString(nil,"OVERLAY",A.FontObject("GameFontNormalLarge2","GameFontNormalLarge"))
    heading:SetPoint("TOPLEFT",page,"TOPLEFT",22,-16)
    heading:SetText(L["Reals vendor"])
    page.scroll=A.CreateScrollFrame(page)
    page.scroll:SetPoint("TOPLEFT",page,"TOPLEFT",8,-46)
    page.scroll:SetPoint("BOTTOMRIGHT",page,"BOTTOMRIGHT",-26,6)
    local content=CreateFrame("Frame",nil,page.scroll)
    content:SetSize(600,1)
    page.scroll:SetScrollChild(content)
    page.content=content
    page.ApplyLayout=function() if page:IsShown() then A.RefreshReals() end end
    page:SetScript("OnShow",function() A.RefreshReals() end)
end

-- Vendor scan and live Reals count.
local watch=CreateFrame("Frame")
watch:RegisterEvent("MERCHANT_SHOW")
watch:RegisterEvent("MERCHANT_UPDATE")
watch:RegisterEvent("CURRENCY_DISPLAY_UPDATE")
local scanQueued=false
watch:SetScript("OnEvent",function(_,event)
    if event=="MERCHANT_SHOW" or event=="MERCHANT_UPDATE" then
        -- Item links can arrive a moment after the window opens. Buying and selling send an
        -- update each time: one scan per burst is enough.
        if not (C_Timer and C_Timer.After) then pcall(A.ScanRealsVendor) return end
        if scanQueued then return end
        scanQueued=true
        C_Timer.After(0.5,function() scanQueued=false pcall(A.ScanRealsVendor) end)
        return
    end
    local page=A.frame and A.frame.realsPage
    if not page or not page:IsShown() or page.pending then return end
    page.pending=true
    local function Run() page.pending=nil A.RefreshReals() end
    if C_Timer and C_Timer.After then C_Timer.After(0.3,Run) else Run() end
end)
