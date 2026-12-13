local _, A = ...
local L = A.L

-- Raid crafting: everything crafted with Malleable Essence of Nature, the material that
-- comes only from disenchanting Hyjal Summit and Barrow Deeps loot. Recipe, the item it
-- makes and the materials, side by side.
-- Data: forever.warcraftdb.com (Essence "reagent for" tab, each item's "created by" tab,
-- each spell's "taught by" tab). Recipe vendor: conquestcapped.com "New Recipes" guide
-- (Aisarra Nightmeadow sells the 72 tier recipes for Essence).

local ESSENCE=274030
-- Material sets: {item id, count} per craft; "legs" for the leg pieces of the tier sets.
local MATS={
    LW={{ESSENCE,3},{15407,2},{248825,18},{14341,8}},
    LWlegs={{ESSENCE,5},{15407,4},{248825,24},{14341,8}},
    BS={{ESSENCE,3},{12360,2},{251291,12},{18567,1}},
    BSlegs={{ESSENCE,5},{12360,4},{251291,18},{18567,1}},
    TA={{ESSENCE,3},{14342,2},{14048,16},{14341,8}},
    TAlegs={{ESSENCE,5},{14342,3},{14048,22},{14341,8}},
}
-- Names for the materials while the client has no item data yet.
local MAT_NAMES={
    [ESSENCE]="Malleable Essence of Nature",[15407]="Cured Rugged Hide",[248825]="Fel Leather",[248824]="Fel Hide",
    [14341]="Rune Thread",[12360]="Arcanite Bar",[251291]="Heavy Thorium Bar",[251290]="Legionite Bar",
    [18567]="Elemental Flux",[14342]="Mooncloth",[14048]="Bolt of Runecloth",[20725]="Nexus Crystal",
    [14344]="Large Brilliant Shard",[16202]="Lesser Eternal Essence",[16203]="Greater Eternal Essence",
    [16204]="Illusion Dust",[12800]="Azerothian Diamond",
}
local PREFIX={Leatherworking="Pattern: ",Tailoring="Pattern: ",Blacksmithing="Plans: ",Enchanting="Formula: ",Engineering="Schematic: "}

-- Tier sets: name, class, profession, material key, recipe offset, pieces {item id, name, legs}.
local SETS={
    {name="Grovekeeper",class="DRUID",profession="Leatherworking",mats="LW",offset=68,pieces={
        {273884,"Grovekeeper Trousers",true},{273885,"Grovekeeper Grips"},{273886,"Grovekeeper Shoulderpads"},{273887,"Grovekeeper Stompers"},
        {273888,"Grovekeeper Kilt",true},{273889,"Grovekeeper Mitts"},{273890,"Grovekeeper Mantle"},{273891,"Grovekeeper Sandals"},
        {273892,"Grovekeeper Legguards",true},{273893,"Grovekeeper Handguards"},{273894,"Grovekeeper Pauldrons"},{273895,"Grovekeeper Boots"},
        {273896,"Grovekeeper Leggings",true},{273897,"Grovekeeper Gauntlets"},{273898,"Grovekeeper Spaulders"},{273899,"Grovekeeper Treads"}}},
    {name="Wildstalker Armor",class="HUNTER",profession="Leatherworking",mats="LW",offset=68,pieces={
        {273900,"Wildstalker's Legguards",true},{273901,"Wildstalker's Gauntlets"},{273902,"Wildstalker's Spaulders"},{273903,"Wildstalker's Greaves"}}},
    {name="Manaflare Regalia",class="MAGE",profession="Tailoring",mats="TA",offset=68,pieces={
        {273904,"Manaflare Pants",true},{273905,"Manaflare Gloves"},{273906,"Manaflare Mantle"},{273907,"Manaflare Boots"}}},
    {name="Justice",class="PALADIN",profession="Blacksmithing",mats="BS",offset=68,pieces={
        {273908,"Justice Leggings",true},{273909,"Justice Gauntlets"},{273910,"Justice Spaulders"},{273911,"Justice Greaves"},
        {273912,"Justice Legplates",true},{273913,"Justice Gloves"},{273914,"Justice Epaulets"},{273915,"Justice Treads"},
        {273916,"Justice Legguards",true},{273917,"Justice Handguards"},{273918,"Justice Pauldrons"},{273919,"Justice Sabatons"}}},
    {name="Conviction",class="PRIEST",profession="Tailoring",mats="TA",offset=68,pieces={
        {273920,"Pants of Conviction",true},{273921,"Gloves of Conviction"},{273922,"Mantle of Conviction"},{273923,"Treads of Conviction"},
        {273924,"Leggings of Conviction",true},{273925,"Handguards of Conviction"},{273926,"Pauldrons of Conviction"},{273927,"Boots of Conviction"}}},
    {name="Grimstitch Armor",class="ROGUE",profession="Leatherworking",mats="LW",offset=68,pieces={
        {273928,"Grimstitch Pants",true},{273929,"Grimstitch Gloves"},{273930,"Grimstitch Spaulders"},{273931,"Grimstitch Boots"}}},
    {name="Spiritcaller",class="SHAMAN",profession="Leatherworking",mats="LW",offset=68,pieces={
        {273932,"Spiritcaller Leggings",true},{273933,"Spiritcaller Grips"},{273934,"Spiritcaller Spaulders"},{273935,"Spiritcaller Treads"},
        {273936,"Spiritcaller Pants",true},{273937,"Spiritcaller Gauntlets"},{273938,"Spiritcaller Epaulets"},{273939,"Spiritcaller Greaves"},
        {276538,"Spiritcaller Kilt",true,4},{276539,"Spiritcaller Gloves",nil,4},{276540,"Spiritcaller Mantle",nil,4},{276541,"Spiritcaller Boots",nil,4}}},
    {name="Demonheart Raiment",class="WARLOCK",profession="Tailoring",mats="TA",offset=68,pieces={
        {273940,"Demonheart Leggings",true},{273941,"Demonheart Gloves"},{273942,"Demonheart Spaulders"},{273943,"Demonheart Boots"}}},
    {name="Glory",class="WARRIOR",profession="Blacksmithing",mats="BS",offset=68,pieces={
        {273944,"Legplates of Glory",true},{273945,"Gauntlets of Glory"},{273946,"Shoulders of Glory"},{273947,"Greaves of Glory"},
        {273948,"Legguards of Glory",true},{273949,"Handguards of Glory"},{273950,"Pauldrons of Glory"},{273951,"Sabatons of Glory"}}},
}
-- Where the other recipes drop (Wowhead Forever zone item lists and "dropped by", 11 Dec):
-- B = Barrow Deeps trash, H = Hyjal Summit trash, BH = both. The rest: not known yet.
local DROPS={
    [279295]="B",[279298]="B",[279299]="B",[279301]="B",[279303]="B",[279304]="B",[279305]="B",[279306]="B",
    [279308]="B",[279309]="B",[279310]="B",[279311]="B",[279313]="B",[279314]="B",[279316]="B",[279318]="B",
    [279319]="B",[279322]="B",[279296]="H",[279297]="BH",[279312]="BH",
}
local DROP_TEXT={B="Drops from Barrow Deeps trash.",H="Drops from Hyjal Summit trash.",BH="Drops from Barrow Deeps and Hyjal Summit trash."}
-- Other crafts with the Essence (recipe = item + 49).
local OTHERS={
    {279246,"Torch of Light","Enchanting",{{ESSENCE,2},{20725,1},{14344,6},{16202,5}}},
    {279247,"Steadfast Libram","Enchanting",{{ESSENCE,1},{20725,1},{16203,2},{16204,12}}},
    {279248,"Libram of Infusion","Enchanting",{{ESSENCE,1},{20725,1},{16203,2},{16204,12}}},
    {279249,"Totem of Urgency","Enchanting",{{ESSENCE,1},{20725,1},{16203,2},{16204,12}}},
    {279250,"Idol of Swiftness","Enchanting",{{ESSENCE,1},{20725,1},{16203,2},{16204,12}}},
    {279251,"Idol of the Ursine Twins","Enchanting",{{ESSENCE,1},{20725,1},{16203,2},{16204,12}}},
    {279252,"Elderwild Waistcord","Leatherworking",{{ESSENCE,2},{248824,1},{248825,12}}},
    {279253,"Outlaw's Collar","Leatherworking",{{ESSENCE,3},{248824,2},{248825,22}}},
    {279254,"Elderwild Pants","Leatherworking",{{ESSENCE,3},{248824,2},{248825,18}}},
    {279255,"Eternity Pauldrons","Leatherworking",{{ESSENCE,2},{248824,1},{248825,12}}},
    {279256,"Tranquil Wristguards","Leatherworking",{{ESSENCE,1},{248824,1},{248825,10}}},
    {279257,"Mourning Handguards","Leatherworking",{{ESSENCE,2},{248824,1},{248825,12}}},
    {279259,"Ironwood Blade","Blacksmithing",{{ESSENCE,2},{251290,1},{251291,14}}},
    {279260,"Forest Defender's Axe","Blacksmithing",{{ESSENCE,4},{251290,1},{251291,20}}},
    {279261,"Greenhammer","Blacksmithing",{{ESSENCE,2},{251290,1},{251291,16}}},
    {279262,"Evergreen Shield","Blacksmithing",{{ESSENCE,2},{251290,1},{251291,10}}},
    {279263,"Depleted Thorium Sabatons","Blacksmithing",{{ESSENCE,2},{251290,1},{251291,12}}},
    {279264,"Heavy Thorium Gauntlets","Blacksmithing",{{ESSENCE,2},{251290,1},{251291,14}}},
    {279265,"Azerothium Legplates","Blacksmithing",{{ESSENCE,3},{251290,1},{251291,18}}},
    {279266,"Robes of Fiery Devastation","Tailoring",{{ESSENCE,3},{14342,3},{14048,9}}},
    {279267,"Mana-infused Cord","Tailoring",{{ESSENCE,2},{14342,2},{14048,7}}},
    {279268,"Rime-encrusted Boots","Tailoring",{{ESSENCE,2},{14342,2},{14048,7}}},
    {279269,"Fel Cape","Tailoring",{{ESSENCE,1},{14342,1},{14048,5}}},
    {279270,"Cloak of Earth and Sky","Tailoring",{{ESSENCE,1},{14342,1},{14048,5}}},
    {279273,"Hyper Deluxe Sniper Rifle Mk XVII","Engineering",{{ESSENCE,4},{251290,2},{251291,10},{12800,1}}},
}

-- One list of crafts: {item, name, recipe, recipeName, profession, mats, set}.
local crafts
local function Crafts()
    if crafts then return crafts end
    crafts={}
    for _,set in ipairs(SETS) do
        for _,p in ipairs(set.pieces) do
            local recipe=p[1]+(p[4] or set.offset)
            crafts[#crafts+1]={item=p[1],name=p[2],recipe=recipe,recipeName=PREFIX[set.profession]..p[2],
                profession=set.profession,mats=MATS[set.mats..(p[3] and "legs" or "")],set=set}
            A.RECIPE_MAKES[recipe]=p[1]
        end
    end
    for _,o in ipairs(OTHERS) do
        local recipe=o[1]+49
        crafts[#crafts+1]={item=o[1],name=o[2],recipe=recipe,recipeName=PREFIX[o[3]]..o[2],profession=o[3],mats=o[4]}
        A.RECIPE_MAKES[recipe]=o[1]
    end
    return crafts
end
A.RaidCraftCount=function() return #Crafts() end
A.RAID_CRAFT_ESSENCE=ESSENCE
Crafts() -- fills A.RECIPE_MAKES, so recipe rows elsewhere show the item too

local CLASSES={"DRUID","HUNTER","MAGE","PALADIN","PRIEST","ROGUE","SHAMAN","WARLOCK","WARRIOR"}
local PROFESSIONS={
    {key="Blacksmithing",icon="Trade_BlackSmithing"},
    {key="Leatherworking",icon="Trade_LeatherWorking"},
    {key="Tailoring",icon="Trade_Tailoring"},
    {key="Enchanting",icon="Trade_Engraving"},
    {key="Engineering",icon="Trade_Engineering"},
}

local function CreateFilterButton(parent)
    local button=CreateFrame("Button",nil,parent,"BackdropTemplate")
    button:SetSize(28,28)
    button:SetBackdrop({edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",edgeSize=8})
    button.icon=button:CreateTexture(nil,"ARTWORK")
    button.icon:SetPoint("TOPLEFT",button,"TOPLEFT",3,-3)
    button.icon:SetPoint("BOTTOMRIGHT",button,"BOTTOMRIGHT",-3,3)
    button.icon:SetTexCoord(0.07,0.93,0.07,0.93)
    button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square","ADD")
    return button
end

local function FilterButton(content,x,y,active,icon,tip,count,onClick)
    local button=A.Acquire(content,"raidCraftFilter",CreateFilterButton)
    button:SetPoint("TOPLEFT",content,"TOPLEFT",x,y)
    button.icon:SetTexCoord(0.07,0.93,0.07,0.93)
    if type(icon)=="table" then
        -- Class picture from the character-creation sheet.
        button.icon:SetTexture("Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes")
        button.icon:SetTexCoord(icon[1]+0.015,icon[2]-0.015,icon[3]+0.015,icon[4]-0.015)
    elseif button.icon:SetTexture("Interface\\Icons\\"..icon)==false then button.icon:SetTexture(134400) end
    local shade=active and 1 or 0.62
    button.icon:SetVertexColor(shade,shade,shade)
    button:SetBackdropBorderColor(active and 1 or 0.45,active and 0.8 or 0.42,active and 0.25 or 0.35,1)
    button:SetScript("OnClick",onClick)
    button:SetScript("OnEnter",function(self)
        GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
        GameTooltip:SetText(tip)
        GameTooltip:AddLine(L["%d recipes"]:format(count),1,1,1)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave",function() GameTooltip:Hide() end)
end

local function HaveCount(id)
    local count=C_Item and C_Item.GetItemCount or GetItemCount
    if not count then return 0 end
    local ok,n=pcall(count,id,true)
    return ok and type(n)=="number" and n or 0
end

local function CreateCraftRow(parent)
    local row=CreateFrame("Frame",nil,parent)
    row.recipeName=A.Text(row,"GameFontHighlightSmall",36,-3,100,"")
    row.recipeName:SetWordWrap(false)
    row.recipeSub=A.Text(row,"GameFontHighlightSmall",36,-18,100,"")
    row.recipeSub:SetTextColor(0.8,0.75,0.65)
    row.recipeSub:SetWordWrap(false)
    row.arrow=row:CreateTexture(nil,"ARTWORK")
    row.arrow:SetSize(16,16)
    row.arrow:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")
    row.itemName=A.Text(row,"GameFontHighlightSmall",0,-3,100,"")
    row.itemName:SetWordWrap(false)
    row.itemSub=A.Text(row,"GameFontHighlightSmall",0,-18,100,"")
    row.itemSub:SetTextColor(0.8,0.75,0.65)
    row.itemSub:SetWordWrap(false)
    row.line=row:CreateTexture(nil,"BACKGROUND")
    row.line:SetPoint("BOTTOMLEFT",row,"BOTTOMLEFT",0,0)
    row.line:SetPoint("BOTTOMRIGHT",row,"BOTTOMRIGHT",0,0)
    row.line:SetHeight(1)
    row.line:SetColorTexture(1,0.82,0.4,0.08)
    return row
end

local MAT_SIZE,MAT_STEP=26,34
local function CraftRow(content,y,width,craft,recipeSource)
    local row=A.Acquire(content,"raidCraftRow",CreateCraftRow)
    row:SetPoint("TOPLEFT",content,"TOPLEFT",4,y)
    row:SetSize(width,38)
    local matsWidth=#craft.mats*MAT_STEP
    local half=math.floor((width-matsWidth-24)/2)
    -- Recipe.
    row.recipeName:SetWidth(half-40)
    row.recipeName:SetText(craft.recipeName)
    A.RewardIcon(row,1,-3,{id=craft.recipe,name=craft.recipeName,quality=3,tipCost=recipeSource},30,row.recipeName)
    row.recipeSub:SetWidth(half-40)
    row.recipeSub:SetText(L[craft.profession].." 300")
    -- The item it makes.
    row.arrow:ClearAllPoints()
    row.arrow:SetPoint("TOPLEFT",row,"TOPLEFT",half-4,-10)
    local x=half+14
    A.RewardIcon(row,x,-3,{id=craft.item,name=craft.name,quality=4},30,row.itemName)
    row.itemName:ClearAllPoints()
    row.itemName:SetPoint("TOPLEFT",row,"TOPLEFT",x+35,-3)
    row.itemName:SetWidth(half-44)
    row.itemName:SetText(craft.name)
    row.itemSub:ClearAllPoints()
    row.itemSub:SetPoint("TOPLEFT",row,"TOPLEFT",x+35,-18)
    row.itemSub:SetWidth(half-44)
    row.itemSub:SetText(A.LootType({id=craft.item}))
    -- Materials, with the count needed; green once your bags and bank hold enough.
    local mx=width-matsWidth
    for _,mat in ipairs(craft.mats) do
        local id,need=mat[1],mat[2]
        local have=HaveCount(id)
        local icon=A.RewardIcon(row,mx,-4,{id=id,name=MAT_NAMES[id],tipCost=L["Needed: %d · you have %d"]:format(need,have),noOwnedMark=true},MAT_SIZE+4)
        -- The count sits on the icon like a bag stack (the green colour replaces the owned tick).
        local count=A.PoolText(icon,"NumberFontNormal",0,0,MAT_SIZE+4,tostring(need),"RIGHT")
        count:ClearAllPoints()
        count:SetPoint("BOTTOMRIGHT",icon,"BOTTOMRIGHT",-1,2)
        count:SetWidth(0)
        count:SetDrawLayer("OVERLAY",7)
        if have>=need then count:SetTextColor(0.35,0.95,0.4) else count:SetTextColor(1,1,1) end
        mx=mx+MAT_STEP
    end
    return y-40
end

local function Heading(content,y,width,text,r,g,b)
    local label=A.PoolText(content,"GameFontNormal",8,y,width-16,text)
    if r then label:SetTextColor(r,g,b) end
    local rule=A.PoolTexture and A.PoolTexture(content,"BACKGROUND")
    if rule then
        rule:ClearAllPoints()
        rule:SetPoint("TOPLEFT",content,"TOPLEFT",8,y-17)
        rule:SetSize(width-16,1)
        rule:SetColorTexture(1,0.82,0.3,0.25)
    end
    return y-24
end

-- How it works, above the recipes (conquestcapped.com and method.gg Guardians of Hyjal guides,
-- icy-veins crafted tier article; 11 Dec 2026).
local VENDORS={2482,70.85,51.2}
-- 13 Dec: Wowhead Forever (Aisarra Nightmeadow's sells tab and quests, Seal of Armorcrafting,
-- Malleable Essence of Nature).
local HOW={
    "Reach 300 in Blacksmithing, Leatherworking or Tailoring and do Skill Issue from Rhylin Stonethorn. At Friendly, Aisarra Nightmeadow's Friendly Advice teaches a leggings pattern of your choice for free and gives a Seal of Armorcrafting.",
    "Every tier recipe costs either Malleable Essence of Nature (8 for legs, 6 for the rest) or one Seal of Armorcrafting.",
    "Gloves, shoulders and boots need more Guardians of Hyjal reputation, and you choose one of them to specialize in.",
    "Malleable Essence of Nature comes from disenchanting raid epics; not every epic gives it.",
    "Alchemists, engineers and enchanters get one recipe of their choice from Aisarra (A Useful Concoction, Choice Ammunition, Dust to Dust); the others open up later.",
    "Crafted tier pieces are Bind on Equip, and you can wear only one (Unique-Equipped: Artisan's Tier).",
    "The Rousing Seed Pod (Revered, 10 gold from Rhylin Stonethorn, next to her) lets you wear a second piece for the 2-piece bonus.",
    "Guardians of Hyjal reputation: 275 per Hyjal Summit boss, trash up to Friendly, and quests at the Summit of Eternity.",
    "The other recipes further down drop from Barrow Deeps and Hyjal Summit trash.",
}
local function HowItWorks(content,y,width)
    y=Heading(content,y,width,L["How raid crafting works"])
    local button=A.Acquire(content,"craftVendorMap",function(parent) return A.MapButton(parent,20) end)
    button:ClearAllPoints()
    button:SetPoint("TOPRIGHT",content,"TOPLEFT",width-8,y+26)
    button:SetScript("OnClick",function() A.ShowMap(VENDORS,L["Guardians of Hyjal vendors"]) end)
    button:SetScript("OnEnter",function(self) A.Tip(self,L["Guardians of Hyjal vendors"],"Rhylin Stonethorn · Aisarra Nightmeadow") end)
    button:SetScript("OnLeave",A.HideTip)
    button:Show()
    for _,line in ipairs(HOW) do
        local text=A.PoolText(content,"GameFontHighlightSmall",14,y,width-30,"· "..L[line])
        text:SetWordWrap(true)
        y=y-math.max(12,text:GetStringHeight())-4
    end
    return y-8
end

-- The Guide side tab of Raid crafting: how it all works.
local function RenderCraftGuide(page)
    local content=page.content
    local width=math.max(560,content:GetWidth())
    local y=HowItWorks(content,-8,width)
    content:SetHeight(math.max(1,-y+8))
end

function A.RenderRaidCrafting(page,view)
    if view=="guide" then return RenderCraftGuide(page) end
    local content=page.content
    local width=math.max(560,content:GetWidth())
    local list=Crafts()
    local pick=A.db.raidCraftProfession
    local class=A.db.raidCraftClass
    local function ClassOK(c)
        if not class then return true end
        if c.set then return c.set.class==class end
        return not A.ClassCanEquip or A.ClassCanEquip({id=c.item},class)
    end
    local y=-8
    -- Filters: profession buttons, a divider, then All classes and the nine classes.
    local counts,classCounts={},{}
    for _,c in ipairs(list) do
        if ClassOK(c) then counts[c.profession]=(counts[c.profession] or 0)+1 end
        if not pick or c.profession==pick then
            for _,key in ipairs(CLASSES) do
                if c.set and c.set.class==key or not c.set and (not A.ClassCanEquip or A.ClassCanEquip({id=c.item},key)) then
                    classCounts[key]=(classCounts[key] or 0)+1
                end
            end
        end
    end
    local total=0 for _,n in pairs(counts) do total=total+n end
    FilterButton(content,8,y,pick==nil,"INV_Misc_Book_09",L["Every profession"],total,function() A.db.raidCraftProfession=nil A.RefreshRaids() end)
    local x=48
    for _,p in ipairs(PROFESSIONS) do
        local key=p.key
        FilterButton(content,x,y,pick==key,p.icon,L[key],counts[key] or 0,function()
            A.db.raidCraftProfession=pick~=key and key or nil A.RefreshRaids() end)
        x=x+32
    end
    local bar=A.PoolTexture(content,"ARTWORK")
    bar:SetColorTexture(0.85,0.68,0.3,0.45)
    bar:SetSize(1,24)
    bar:SetPoint("TOPLEFT",content,"TOPLEFT",x+5,y-2)
    x=x+14
    local all=0 for _,c in ipairs(list) do if not pick or c.profession==pick then all=all+1 end end
    FilterButton(content,x,y,class==nil,"INV_Misc_GroupNeedMore",L["All classes"],all,function() A.db.raidCraftClass=nil A.RefreshRaids() end)
    x=x+40
    for _,key in ipairs(CLASSES) do
        local coords=CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[key]
        local name=(LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[key]) or key
        FilterButton(content,x,y,class==key,coords or ("ClassIcon_"..key:sub(1,1)..key:sub(2):lower()),name,classCounts[key] or 0,function()
            A.db.raidCraftClass=class~=key and key or nil A.RefreshRaids() end)
        x=x+32
    end
    y=y-40
    -- Tier sets, one heading per set; then the other crafts by profession.
    local shownAny=false
    local lastSet
    local vendor=L["Sold by Aisarra Nightmeadow, Mount Hyjal, for Malleable Essence of Nature or a Seal of Armorcrafting."]
    for _,c in ipairs(list) do
        if c.set and (not pick or c.profession==pick) and ClassOK(c) then
            if c.set~=lastSet then
                lastSet=c.set
                local color=RAID_CLASS_COLORS and RAID_CLASS_COLORS[c.set.class]
                local className=(LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[c.set.class]) or c.set.class
                y=Heading(content,y,width,c.set.name.."  ·  "..className.."  ·  "..L[c.set.profession],color and color.r,color and color.g,color and color.b)
            end
            y=CraftRow(content,y,width-8,c,vendor)
            shownAny=true
        end
    end
    local otherHeading=false
    for _,p in ipairs(PROFESSIONS) do
        for _,c in ipairs(list) do
            if not c.set and c.profession==p.key and (not pick or pick==p.key) and ClassOK(c) then
                if not otherHeading then
                    otherHeading=true
                    y=Heading(content,y-6,width,L["Other crafts with Malleable Essence of Nature"])
                end
                local where=DROPS[c.recipe]
                y=CraftRow(content,y,width-8,c,where and L[DROP_TEXT[where]] or nil)
                shownAny=true
            end
        end
    end
    if not shownAny then
        A.PoolText(content,"GameFontDisable",12,y,width-24,L["No recipes for this filter."])
        y=y-20
    end
    content:SetHeight(math.max(1,-y+8))
end

for key,texts in pairs({
    ["Recipes that need Malleable Essence of Nature, the item each makes and its materials."]={deDE="Rezepte, die Malleable Essence of Nature brauchen, mit dem hergestellten Gegenstand und den Materialien.",frFR="Recettes qui demandent Malleable Essence of Nature, avec l'objet fabriqué et ses matériaux.",esES="Recetas que necesitan Malleable Essence of Nature, con el objeto que crean y sus materiales.",esMX="Recetas que necesitan Malleable Essence of Nature, con el objeto que crean y sus materiales.",itIT="Ricette che richiedono Malleable Essence of Nature, con l'oggetto creato e i materiali.",ptBR="Receitas que pedem Malleable Essence of Nature, com o item criado e os materiais.",ruRU="Рецепты, которым нужна Malleable Essence of Nature, с создаваемым предметом и материалами.",koKR="Malleable Essence of Nature가 필요한 도안과 제작 아이템, 재료입니다.",zhCN="需要Malleable Essence of Nature的配方，以及制造的物品和材料。",zhTW="需要Malleable Essence of Nature的配方，以及製造的物品和材料。"},
    ["Raid crafting"]={deDE="Schlachtzugshandwerk",frFR="Artisanat de raid",esES="Artesanía de banda",esMX="Artesanía de banda",itIT="Artigianato da incursione",ptBR="Criação de raide",ruRU="Рейдовое ремесло",koKR="공격대 제작",zhCN="团队制造",zhTW="團隊製造"},
    ["%d recipes"]={deDE="%d Rezepte",frFR="%d recettes",esES="%d recetas",esMX="%d recetas",itIT="%d ricette",ptBR="%d receitas",ruRU="Рецептов: %d",koKR="도안 %d개",zhCN="%d个配方",zhTW="%d個配方"},
    ["Every profession"]={deDE="Alle Berufe",frFR="Tous les métiers",esES="Todas las profesiones",esMX="Todas las profesiones",itIT="Tutte le professioni",ptBR="Todas as profissões",ruRU="Все профессии",koKR="모든 전문 기술",zhCN="所有专业",zhTW="所有專業"},
    ["Needed: %d · you have %d"]={deDE="Benötigt: %d · du hast %d",frFR="Requis : %d · vous en avez %d",esES="Necesario: %d · tienes %d",esMX="Necesario: %d · tienes %d",itIT="Richiesti: %d · ne hai %d",ptBR="Necessário: %d · você tem %d",ruRU="Нужно: %d · у вас %d",koKR="필요: %d · 보유: %d",zhCN="需要：%d · 你有%d",zhTW="需要：%d · 你有%d"},
    ["Sold by Aisarra Nightmeadow, Mount Hyjal, for Malleable Essence of Nature."]={deDE="Verkauft von Aisarra Nightmeadow (Hyjal) für Malleable Essence of Nature.",frFR="Vendu par Aisarra Nightmeadow (mont Hyjal) contre Malleable Essence of Nature.",esES="Lo vende Aisarra Nightmeadow (Monte Hyjal) por Malleable Essence of Nature.",esMX="Lo vende Aisarra Nightmeadow (Monte Hyjal) por Malleable Essence of Nature.",itIT="Venduto da Aisarra Nightmeadow (Monte Hyjal) per Malleable Essence of Nature.",ptBR="Vendido por Aisarra Nightmeadow (Monte Hyjal) por Malleable Essence of Nature.",ruRU="Продаёт Aisarra Nightmeadow (Хиджал) за Malleable Essence of Nature.",koKR="Aisarra Nightmeadow(하이잘 산)가 Malleable Essence of Nature로 판매합니다.",zhCN="由Aisarra Nightmeadow（海加尔山）出售，需要Malleable Essence of Nature。",zhTW="由Aisarra Nightmeadow（海加爾山）出售，需要Malleable Essence of Nature。"},
    ["Other crafts with Malleable Essence of Nature"]={deDE="Weitere Herstellungen mit Malleable Essence of Nature",frFR="Autres fabrications avec Malleable Essence of Nature",esES="Otras creaciones con Malleable Essence of Nature",esMX="Otras creaciones con Malleable Essence of Nature",itIT="Altre creazioni con Malleable Essence of Nature",ptBR="Outras criações com Malleable Essence of Nature",ruRU="Другие предметы с Malleable Essence of Nature",koKR="Malleable Essence of Nature를 쓰는 다른 제작",zhCN="其他需要Malleable Essence of Nature的制造",zhTW="其他需要Malleable Essence of Nature的製造"},
    ["How raid crafting works"]={deDE="So funktioniert Schlachtzugshandwerk",frFR="Fonctionnement de l'artisanat de raid",esES="Cómo funciona la artesanía de banda",esMX="Cómo funciona la artesanía de banda",itIT="Come funziona l'artigianato da incursione",ptBR="Como funciona a criação de raide",ruRU="Как работает рейдовое ремесло",koKR="공격대 제작 방법",zhCN="团队制造说明",zhTW="團隊製造說明"},
    ["Guardians of Hyjal vendors"]={deDE="Händler der Wächter des Hyjal",frFR="Marchands des Gardiens d'Hyjal",esES="Vendedores de los Guardianes de Hyjal",esMX="Vendedores de los Guardianes de Hyjal",itIT="Mercanti dei Guardiani di Hyjal",ptBR="Vendedores dos Guardiões de Hyjal",ruRU="Торговцы Стражей Хиджала",koKR="하이잘 수호자 상인",zhCN="海加尔守护者商人",zhTW="海加爾守護者商人"},
    ["Disenchant Hyjal Summit and Barrow Deeps gear to get Malleable Essence of Nature."]={deDE="Entzaubere Ausrüstung aus Hyjal Summit und Barrow Deeps, um Malleable Essence of Nature zu bekommen.",frFR="Désenchantez l'équipement de Hyjal Summit et de Barrow Deeps pour obtenir Malleable Essence of Nature.",esES="Desencanta equipo de Hyjal Summit y Barrow Deeps para obtener Malleable Essence of Nature.",esMX="Desencanta equipo de Hyjal Summit y Barrow Deeps para obtener Malleable Essence of Nature.",itIT="Disincanta l'equipaggiamento di Hyjal Summit e Barrow Deeps per ottenere Malleable Essence of Nature.",ptBR="Desencante equipamento de Hyjal Summit e Barrow Deeps para obter Malleable Essence of Nature.",ruRU="Распыляйте добычу из Hyjal Summit и Barrow Deeps, чтобы получить Malleable Essence of Nature.",koKR="Hyjal Summit과 Barrow Deeps 장비를 마력 추출하면 Malleable Essence of Nature를 얻습니다.",zhCN="分解Hyjal Summit和Barrow Deeps的装备可获得Malleable Essence of Nature。",zhTW="分解Hyjal Summit和Barrow Deeps的裝備可獲得Malleable Essence of Nature。"},
    ["Aisarra Nightmeadow at the Guardians of Hyjal camp sells the recipes for Essence: legs from Friendly (8 Essence), the other slots at higher standing (6 Essence). Crafting needs skill 300."]={deDE="Aisarra Nightmeadow im Lager der Wächter des Hyjal verkauft die Rezepte für Essenz: Beine ab Freundlich (8 Essenzen), die anderen Plätze mit höherem Ruf (6 Essenzen). Herstellen braucht Fertigkeit 300.",frFR="Aisarra Nightmeadow, au camp des Gardiens d'Hyjal, vend les recettes contre de l'essence : jambes dès Amical (8 essences), les autres emplacements à une réputation plus haute (6 essences). Il faut 300 dans le métier.",esES="Aisarra Nightmeadow, en el campamento de los Guardianes de Hyjal, vende las recetas por esencia: piernas desde Amistoso (8 esencias), los demás huecos con más reputación (6 esencias). Hace falta habilidad 300.",esMX="Aisarra Nightmeadow, en el campamento de los Guardianes de Hyjal, vende las recetas por esencia: piernas desde Amistoso (8 esencias), los demás huecos con más reputación (6 esencias). Hace falta habilidad 300.",itIT="Aisarra Nightmeadow, al campo dei Guardiani di Hyjal, vende le ricette per essenza: gambe da Amichevole (8 essenze), gli altri slot con reputazione più alta (6 essenze). Serve abilità 300.",ptBR="Aisarra Nightmeadow, no acampamento dos Guardiões de Hyjal, vende as receitas por essência: pernas a partir de Amistoso (8 essências), os outros espaços com reputação maior (6 essências). É preciso perícia 300.",ruRU="Aisarra Nightmeadow в лагере Стражей Хиджала продаёт рецепты за эссенцию: ноги с «Дружелюбия» (8 эссенций), другие слоты при более высокой репутации (6 эссенций). Нужен навык 300.",koKR="하이잘 수호자 야영지의 Aisarra Nightmeadow가 정수로 도안을 판매합니다: 다리는 약간 우호적부터(정수 8개), 다른 부위는 더 높은 평판에서(정수 6개). 숙련도 300이 필요합니다.",zhCN="海加尔守护者营地的Aisarra Nightmeadow出售配方，用精华购买：腿部友善即可（8个精华），其他部位需要更高声望（6个精华）。制造需要技能300。",zhTW="海加爾守護者營地的Aisarra Nightmeadow出售配方，用精華購買：腿部友好即可（8個精華），其他部位需要更高聲望（6個精華）。製造需要技能300。"},
    ["Crafted tier pieces are Bind on Equip, and you can wear only one (Unique-Equipped: Artisan's Tier)."]={deDE="Hergestellte Setteile werden beim Anlegen gebunden, und du kannst nur eins tragen (Einzigartig anlegbar: Artisan's Tier).",frFR="Les pièces d'ensemble fabriquées sont liées quand équipées, et vous ne pouvez en porter qu'une (Unique-Equipped: Artisan's Tier).",esES="Las piezas de conjunto fabricadas se ligan al equiparlas y solo puedes llevar una (Unique-Equipped: Artisan's Tier).",esMX="Las piezas de conjunto fabricadas se ligan al equiparlas y solo puedes llevar una (Unique-Equipped: Artisan's Tier).",itIT="I pezzi del set creati si vincolano quando indossati e puoi indossarne solo uno (Unique-Equipped: Artisan's Tier).",ptBR="As peças de conjunto criadas vinculam ao equipar, e você só pode usar uma (Unique-Equipped: Artisan's Tier).",ruRU="Созданные предметы комплекта становятся персональными при надевании, и надеть можно только один (Unique-Equipped: Artisan's Tier).",koKR="제작 세트 아이템은 착용 시 귀속이며 하나만 착용할 수 있습니다(Unique-Equipped: Artisan's Tier).",zhCN="制造的套装部件装备后绑定，只能穿一件（Unique-Equipped: Artisan's Tier）。",zhTW="製造的套裝部件裝備後綁定，只能穿一件（Unique-Equipped: Artisan's Tier）。"},
    ["The Rousing Seed Pod (Revered, 10 gold from Rhylin Stonethorn, next to her) lets you wear a second piece for the 2-piece bonus."]={deDE="Die Rousing Seed Pod (Respektvoll, 10 Gold bei Rhylin Stonethorn direkt daneben) erlaubt ein zweites Teil für den 2er-Bonus.",frFR="La Rousing Seed Pod (Révéré, 10 pièces d'or chez Rhylin Stonethorn, juste à côté) permet de porter une deuxième pièce pour le bonus de 2 pièces.",esES="La Rousing Seed Pod (Reverenciado, 10 de oro con Rhylin Stonethorn, a su lado) te deja llevar una segunda pieza para la bonificación de 2 piezas.",esMX="La Rousing Seed Pod (Reverenciado, 10 de oro con Rhylin Stonethorn, a su lado) te deja llevar una segunda pieza para la bonificación de 2 piezas.",itIT="La Rousing Seed Pod (Riverito, 10 oro da Rhylin Stonethorn, accanto a lei) permette di indossare un secondo pezzo per il bonus da 2 pezzi.",ptBR="A Rousing Seed Pod (Reverenciado, 10 de ouro com Rhylin Stonethorn, ao lado dela) deixa usar uma segunda peça para o bônus de 2 peças.",ruRU="Rousing Seed Pod («Уважение», 10 золота у Rhylin Stonethorn рядом с ней) позволяет надеть второй предмет для бонуса за 2 предмета.",koKR="Rousing Seed Pod(매우 우호적, 바로 옆 Rhylin Stonethorn에게서 10골드)로 두 번째 부위를 착용해 2세트 효과를 받을 수 있습니다.",zhCN="Rousing Seed Pod（崇敬，旁边的Rhylin Stonethorn出售，10金）可以多穿一件，获得2件套效果。",zhTW="Rousing Seed Pod（崇敬，旁邊的Rhylin Stonethorn出售，10金）可以多穿一件，獲得2件套效果。"},
    ["Guardians of Hyjal reputation: 275 per Hyjal Summit boss, trash up to Friendly, and quests at the Summit of Eternity."]={deDE="Ruf bei den Wächtern des Hyjal: 275 pro Boss in Hyjal Summit, Trash bis Freundlich und Quests am Summit of Eternity.",frFR="Réputation des Gardiens d'Hyjal : 275 par boss de Hyjal Summit, les trash jusqu'à Amical, et des quêtes au Summit of Eternity.",esES="Reputación con los Guardianes de Hyjal: 275 por jefe de Hyjal Summit, los bichos hasta Amistoso y misiones en Summit of Eternity.",esMX="Reputación con los Guardianes de Hyjal: 275 por jefe de Hyjal Summit, los bichos hasta Amistoso y misiones en Summit of Eternity.",itIT="Reputazione con i Guardiani di Hyjal: 275 per boss di Hyjal Summit, i mob fino ad Amichevole e missioni al Summit of Eternity.",ptBR="Reputação com os Guardiões de Hyjal: 275 por chefe de Hyjal Summit, os bichos até Amistoso e missões no Summit of Eternity.",ruRU="Репутация у Стражей Хиджала: 275 за босса Hyjal Summit, обычные враги до «Дружелюбия» и задания на Summit of Eternity.",koKR="하이잘 수호자 평판: Hyjal Summit 우두머리당 275, 일반 몹은 약간 우호적까지, Summit of Eternity의 퀘스트.",zhCN="海加尔守护者声望：Hyjal Summit每个首领275点，小怪到友善为止，另有Summit of Eternity的任务。",zhTW="海加爾守護者聲望：Hyjal Summit每個首領275點，小怪到友好為止，另有Summit of Eternity的任務。"},
    ["Reach 300 in Blacksmithing, Leatherworking or Tailoring and do Skill Issue from Rhylin Stonethorn. At Friendly, Aisarra Nightmeadow's Friendly Advice teaches a leggings pattern of your choice for free and gives a Seal of Armorcrafting."]={deDE="Erreiche 300 in Schmiedekunst, Lederverarbeitung oder Schneiderei und erledige Skill Issue bei Rhylin Stonethorn. Ab Freundlich bringt dir Aisarra Nightmeadows Friendly Advice ein Beinrezept deiner Wahl gratis bei und gibt ein Seal of Armorcrafting.",frFR="Atteignez 300 en forge, travail du cuir ou couture et faites Skill Issue auprès de Rhylin Stonethorn. À Amical, Friendly Advice d'Aisarra Nightmeadow vous apprend gratuitement un patron de jambes au choix et donne un Seal of Armorcrafting.",esES="Llega a 300 en herrería, peletería o sastrería y haz Skill Issue con Rhylin Stonethorn. En Amistoso, Friendly Advice de Aisarra Nightmeadow te enseña gratis un patrón de piernas a elegir y da un Seal of Armorcrafting.",esMX="Llega a 300 en herrería, peletería o sastrería y haz Skill Issue con Rhylin Stonethorn. En Amistoso, Friendly Advice de Aisarra Nightmeadow te enseña gratis un patrón de piernas a elegir y da un Seal of Armorcrafting.",itIT="Raggiungi 300 in forgiatura, conciatura o sartoria e completa Skill Issue da Rhylin Stonethorn. Ad Amichevole, Friendly Advice di Aisarra Nightmeadow insegna gratis un modello di gambali a scelta e dà un Seal of Armorcrafting.",ptBR="Chegue a 300 em Ferraria, Couraria ou Alfaiataria e faça Skill Issue com Rhylin Stonethorn. Em Amistoso, Friendly Advice de Aisarra Nightmeadow ensina de graça um molde de pernas à escolha e dá um Seal of Armorcrafting.",ruRU="Поднимите кузнечное дело, кожевничество или портняжное дело до 300 и выполните Skill Issue у Rhylin Stonethorn. С «Дружелюбия» Friendly Advice у Aisarra Nightmeadow бесплатно учит выкройке поножей на выбор и даёт Seal of Armorcrafting.",koKR="대장기술, 가죽세공 또는 재봉술 300을 달성하고 Rhylin Stonethorn의 Skill Issue를 완료하세요. 약간 우호적이 되면 Aisarra Nightmeadow의 Friendly Advice가 원하는 다리 도안 하나를 무료로 가르쳐 주고 Seal of Armorcrafting을 줍니다.",zhCN="将锻造、制皮或裁缝练到300，完成Rhylin Stonethorn的Skill Issue。友善后，Aisarra Nightmeadow的Friendly Advice免费教你一个自选的腿部图样，并给一个Seal of Armorcrafting。",zhTW="將鍛造、製皮或裁縫練到300，完成Rhylin Stonethorn的Skill Issue。友好後，Aisarra Nightmeadow的Friendly Advice免費教你一個自選的腿部圖樣，並給一個Seal of Armorcrafting。"},
    ["Every tier recipe costs either Malleable Essence of Nature (8 for legs, 6 for the rest) or one Seal of Armorcrafting."]={deDE="Jedes Setrezept kostet entweder Malleable Essence of Nature (8 für Beine, 6 für den Rest) oder ein Seal of Armorcrafting.",frFR="Chaque recette d'ensemble coûte soit de la Malleable Essence of Nature (8 pour les jambes, 6 pour le reste), soit un Seal of Armorcrafting.",esES="Cada receta de conjunto cuesta Malleable Essence of Nature (8 para piernas, 6 para el resto) o un Seal of Armorcrafting.",esMX="Cada receta de conjunto cuesta Malleable Essence of Nature (8 para piernas, 6 para el resto) o un Seal of Armorcrafting.",itIT="Ogni ricetta del set costa Malleable Essence of Nature (8 per le gambe, 6 per il resto) oppure un Seal of Armorcrafting.",ptBR="Cada receita de conjunto custa Malleable Essence of Nature (8 para pernas, 6 para o resto) ou um Seal of Armorcrafting.",ruRU="Каждый рецепт комплекта стоит Malleable Essence of Nature (8 за ноги, 6 за остальное) или один Seal of Armorcrafting.",koKR="세트 도안은 모두 Malleable Essence of Nature(다리 8개, 나머지 6개) 또는 Seal of Armorcrafting 1개로 살 수 있습니다.",zhCN="每个套装配方需要Malleable Essence of Nature（腿部8个，其他6个）或一个Seal of Armorcrafting。",zhTW="每個套裝配方需要Malleable Essence of Nature（腿部8個，其他6個）或一個Seal of Armorcrafting。"},
    ["Gloves, shoulders and boots need more Guardians of Hyjal reputation, and you choose one of them to specialize in."]={deDE="Handschuhe, Schultern und Stiefel brauchen mehr Ruf bei den Wächtern des Hyjal, und du spezialisierst dich auf eins davon.",frFR="Les gants, épaules et bottes demandent plus de réputation auprès des Gardiens d'Hyjal, et vous choisissez de vous spécialiser dans l'un d'eux.",esES="Guantes, hombros y botas piden más reputación con los Guardianes de Hyjal, y eliges especializarte en uno de ellos.",esMX="Guantes, hombros y botas piden más reputación con los Guardianes de Hyjal, y eliges especializarte en uno de ellos.",itIT="Guanti, spalle e stivali richiedono più reputazione con i Guardiani di Hyjal, e scegli di specializzarti in uno di essi.",ptBR="Luvas, ombros e botas exigem mais reputação com os Guardiões de Hyjal, e você escolhe se especializar em um deles.",ruRU="Для перчаток, наплечников и сапог нужна более высокая репутация у Стражей Хиджала, и вы выбираете специализацию на одном из них.",koKR="장갑, 어깨, 장화는 하이잘 수호자 평판이 더 필요하며, 그중 하나를 전문화로 선택합니다.",zhCN="手套、肩部和靴子需要更高的海加尔守护者声望，并且要从中选择一个专精。",zhTW="手套、肩部和靴子需要更高的海加爾守護者聲望，並且要從中選擇一個專精。"},
    ["Malleable Essence of Nature comes from disenchanting raid epics; not every epic gives it."]={deDE="Malleable Essence of Nature bekommst du beim Entzaubern von epischer Schlachtzugsbeute; nicht jedes Epic gibt sie.",frFR="La Malleable Essence of Nature vient du désenchantement des épiques de raid ; tous n'en donnent pas.",esES="La Malleable Essence of Nature sale al desencantar épicos de banda; no todos la dan.",esMX="La Malleable Essence of Nature sale al desencantar épicos de banda; no todos la dan.",itIT="La Malleable Essence of Nature si ottiene disincantando gli epici da incursione; non tutti la danno.",ptBR="A Malleable Essence of Nature vem de desencantar épicos de raide; nem todos dão.",ruRU="Malleable Essence of Nature получают, распыляя рейдовые эпики; дают её не все.",koKR="Malleable Essence of Nature는 공격대 영웅 아이템을 마력 추출하면 나오며, 모든 아이템이 주지는 않습니다.",zhCN="Malleable Essence of Nature来自分解团队史诗装备，但不是每件都会出。",zhTW="Malleable Essence of Nature來自分解團隊史詩裝備，但不是每件都會出。"},
    ["Alchemists, engineers and enchanters get one recipe of their choice from Aisarra (A Useful Concoction, Choice Ammunition, Dust to Dust); the others open up later."]={deDE="Alchemisten, Ingenieure und Verzauberer bekommen bei Aisarra ein Rezept ihrer Wahl (A Useful Concoction, Choice Ammunition, Dust to Dust); die anderen kommen später.",frFR="Alchimistes, ingénieurs et enchanteurs obtiennent une recette au choix auprès d'Aisarra (A Useful Concoction, Choice Ammunition, Dust to Dust) ; les autres viennent plus tard.",esES="Alquimistas, ingenieros y encantadores reciben una receta a elegir de Aisarra (A Useful Concoction, Choice Ammunition, Dust to Dust); las demás llegan después.",esMX="Alquimistas, ingenieros y encantadores reciben una receta a elegir de Aisarra (A Useful Concoction, Choice Ammunition, Dust to Dust); las demás llegan después.",itIT="Alchimisti, ingegneri e incantatori ottengono una ricetta a scelta da Aisarra (A Useful Concoction, Choice Ammunition, Dust to Dust); le altre arrivano dopo.",ptBR="Alquimistas, engenheiros e encantadores ganham uma receita à escolha com Aisarra (A Useful Concoction, Choice Ammunition, Dust to Dust); as outras vêm depois.",ruRU="Алхимики, инженеры и зачарователи получают у Aisarra один рецепт на выбор (A Useful Concoction, Choice Ammunition, Dust to Dust); остальные откроются позже.",koKR="연금술사, 기계공학자, 마법부여사는 Aisarra에게서 원하는 제조법 하나를 받습니다(A Useful Concoction, Choice Ammunition, Dust to Dust). 나머지는 나중에 열립니다.",zhCN="炼金师、工程师和附魔师可以从Aisarra处自选一个配方（A Useful Concoction、Choice Ammunition、Dust to Dust），其他的之后开放。",zhTW="鍊金師、工程師和附魔師可以從Aisarra處自選一個配方（A Useful Concoction、Choice Ammunition、Dust to Dust），其他的之後開放。"},
    ["The other recipes further down drop from Barrow Deeps and Hyjal Summit trash."]={deDE="Die anderen Rezepte weiter unten droppen von Trash in Barrow Deeps und Hyjal Summit.",frFR="Les autres recettes plus bas tombent sur les monstres de Barrow Deeps et de Hyjal Summit.",esES="Las demás recetas de abajo caen de los bichos de Barrow Deeps y Hyjal Summit.",esMX="Las demás recetas de abajo caen de los bichos de Barrow Deeps y Hyjal Summit.",itIT="Le altre ricette più sotto cadono dai mob di Barrow Deeps e Hyjal Summit.",ptBR="As outras receitas mais abaixo caem dos bichos de Barrow Deeps e Hyjal Summit.",ruRU="Остальные рецепты ниже падают с обычных врагов Barrow Deeps и Hyjal Summit.",koKR="아래의 다른 제조법은 Barrow Deeps와 Hyjal Summit의 일반 몹에게서 떨어집니다.",zhCN="下面的其他配方从Barrow Deeps和Hyjal Summit的小怪身上掉落。",zhTW="下面的其他配方從Barrow Deeps和Hyjal Summit的小怪身上掉落。"},
    ["Sold by Aisarra Nightmeadow, Mount Hyjal, for Malleable Essence of Nature or a Seal of Armorcrafting."]={deDE="Verkauft von Aisarra Nightmeadow (Hyjal) für Malleable Essence of Nature oder ein Seal of Armorcrafting.",frFR="Vendu par Aisarra Nightmeadow (mont Hyjal) contre Malleable Essence of Nature ou un Seal of Armorcrafting.",esES="Lo vende Aisarra Nightmeadow (Monte Hyjal) por Malleable Essence of Nature o un Seal of Armorcrafting.",esMX="Lo vende Aisarra Nightmeadow (Monte Hyjal) por Malleable Essence of Nature o un Seal of Armorcrafting.",itIT="Venduto da Aisarra Nightmeadow (Monte Hyjal) per Malleable Essence of Nature o un Seal of Armorcrafting.",ptBR="Vendido por Aisarra Nightmeadow (Monte Hyjal) por Malleable Essence of Nature ou um Seal of Armorcrafting.",ruRU="Продаёт Aisarra Nightmeadow (Хиджал) за Malleable Essence of Nature или Seal of Armorcrafting.",koKR="Aisarra Nightmeadow(하이잘 산)가 Malleable Essence of Nature 또는 Seal of Armorcrafting으로 판매합니다.",zhCN="由Aisarra Nightmeadow（海加尔山）出售，需要Malleable Essence of Nature或一个Seal of Armorcrafting。",zhTW="由Aisarra Nightmeadow（海加爾山）出售，需要Malleable Essence of Nature或一個Seal of Armorcrafting。"},
    ["Drops from Barrow Deeps trash."]={deDE="Droppt von Trash in Barrow Deeps.",frFR="Tombe sur les monstres de Barrow Deeps.",esES="Cae de los bichos de Barrow Deeps.",esMX="Cae de los bichos de Barrow Deeps.",itIT="Cade dai mob di Barrow Deeps.",ptBR="Cai dos bichos de Barrow Deeps.",ruRU="Падает с обычных врагов Barrow Deeps.",koKR="Barrow Deeps 일반 몹에게서 떨어집니다.",zhCN="Barrow Deeps小怪掉落。",zhTW="Barrow Deeps小怪掉落。"},
    ["Drops from Hyjal Summit trash."]={deDE="Droppt von Trash in Hyjal Summit.",frFR="Tombe sur les monstres de Hyjal Summit.",esES="Cae de los bichos de Hyjal Summit.",esMX="Cae de los bichos de Hyjal Summit.",itIT="Cade dai mob di Hyjal Summit.",ptBR="Cai dos bichos de Hyjal Summit.",ruRU="Падает с обычных врагов Hyjal Summit.",koKR="Hyjal Summit 일반 몹에게서 떨어집니다.",zhCN="Hyjal Summit小怪掉落。",zhTW="Hyjal Summit小怪掉落。"},
    ["Drops from Barrow Deeps and Hyjal Summit trash."]={deDE="Droppt von Trash in Barrow Deeps und Hyjal Summit.",frFR="Tombe sur les monstres de Barrow Deeps et de Hyjal Summit.",esES="Cae de los bichos de Barrow Deeps y Hyjal Summit.",esMX="Cae de los bichos de Barrow Deeps y Hyjal Summit.",itIT="Cade dai mob di Barrow Deeps e Hyjal Summit.",ptBR="Cai dos bichos de Barrow Deeps e Hyjal Summit.",ruRU="Падает с обычных врагов Barrow Deeps и Hyjal Summit.",koKR="Barrow Deeps와 Hyjal Summit 일반 몹에게서 떨어집니다.",zhCN="Barrow Deeps和Hyjal Summit小怪掉落。",zhTW="Barrow Deeps和Hyjal Summit小怪掉落。"},
    ["Recipes"]={deDE="Rezepte",frFR="Recettes",esES="Recetas",esMX="Recetas",itIT="Ricette",ptBR="Receitas",ruRU="Рецепты",koKR="제조법",zhCN="配方",zhTW="配方"},
    ["No recipes for this filter."]={deDE="Keine Rezepte für diesen Filter.",frFR="Aucune recette pour ce filtre.",esES="No hay recetas para este filtro.",esMX="No hay recetas para este filtro.",itIT="Nessuna ricetta per questo filtro.",ptBR="Nenhuma receita para este filtro.",ruRU="Нет рецептов для этого фильтра.",koKR="이 필터에 맞는 도안이 없습니다.",zhCN="此筛选条件下没有配方。",zhTW="此篩選條件下沒有配方。"},
}) do
    for locale,text in pairs(texts) do
        A.locales[locale]=A.locales[locale] or {}
        A.locales[locale][key]=A.locales[locale][key] or text
    end
end

