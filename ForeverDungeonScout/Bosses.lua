local _, A = ...
local L = A.L

-- Compact encounter journal: a two-column boss grid on top, and a header row
-- (boss, loot filters, class filter) above a three-column loot grid below.

local FILTERS={
    {"weapons",L["Weapons and held-in-off-hand items"],"INV_Sword_04"},
    {"armor",L["Armor, cloaks and shields"],"INV_Chest_Plate04"},
    {"accessories",L["Rings, necklaces, trinkets and relics"],"INV_Jewelry_Ring_01"},
}

local function AreaColor(area)
    local c=area.color or "d5b773"
    return tonumber(c:sub(1,2),16)/255,tonumber(c:sub(3,4),16)/255,tonumber(c:sub(5,6),16)/255
end

-- A round icon: the file set directly and cut to a circle with the portrait mask.
-- (SetPortraitToTexture draws nothing in this client, so it is not used.)
-- The client refuses SetTexCoord on a texture that has a mask ("Cannot set tex coords when
-- texture has mask"), so the crop is set once, before the mask, and a masked texture is only
-- ever given a new file afterwards. Such textures are kept for icons alone: a boss portrait
-- or anything else that sets tex coords must never share one.
local QUESTION_MARK=134400 -- file ID of the question-mark icon; its old path does not load in this client
local function RoundIcon(texture,file)
    if file==nil or (type(file)=="string" and file:find("QuestionMark",1,true)) then file=QUESTION_MARK end
    if texture:SetTexture(file)==false then texture:SetTexture(QUESTION_MARK) end
    if not texture.fdsRound then
        texture.fdsRound=true
        texture:SetTexCoord(0.07,0.93,0.07,0.93)
        -- A mask texture object, the way the current client cuts portraits round.
        local parent=texture:GetParent()
        if parent and parent.CreateMaskTexture and texture.AddMaskTexture then
            local mask=parent:CreateMaskTexture()
            mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask","CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")
            mask:SetAllPoints(texture)
            texture:AddMaskTexture(mask)
        end
    end
    return true
end

local function Portrait(parent,boss,size,x,y)
    local icon=A.BossIcon(boss)
    if icon then
        -- Entries that are not a creature (the trash entry) show a round icon instead.
        local portrait=A.Acquire(parent,"roundIcon",function(p) return p:CreateTexture(nil,"ARTWORK") end)
        portrait:SetTexture(nil)
        portrait:SetAlpha(1)
        portrait:Show()
        portrait:SetSize(size,size)
        portrait:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y)
        if pcall(RoundIcon,portrait,icon) then return true end
        portrait:Hide()
        return false
    end
    local display=A.BossDisplayID(boss)
    if not (display and SetPortraitTextureFromCreatureDisplayID) then return false end
    -- Portraits have their own pool too, so they never meet a texture that carried an icon.
    local portrait=A.Acquire(parent,"bossPortrait",function(p) return p:CreateTexture(nil,"ARTWORK") end)
    portrait:SetTexture(nil)
    portrait:SetAlpha(1)
    portrait:SetSize(size,size)
    portrait:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y)
    if pcall(SetPortraitTextureFromCreatureDisplayID,portrait,display) then return true end
    portrait:Hide()
    return false
end

local function LootChanged()
    A.frame.questChild.mode=nil
    A.frame.detailScroll:SetVerticalScroll(0)
    A.Refresh()
end

-- Soft gold glow marking a filter that is narrowing the loot list.
local function Glow(frame,show)
    if not frame.glow then
        frame.glow=frame:CreateTexture(nil,"OVERLAY")
        frame.glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
        frame.glow:SetBlendMode("ADD")
        frame.glow:SetVertexColor(1,0.78,0.25,0.9)
        frame.glow:SetPoint("CENTER",frame,"CENTER",0,0)
    end
    local w,h=frame:GetWidth() or 24,frame:GetHeight() or 24
    frame.glow:SetSize(w*1.9,h*1.9)
    frame.glow:SetShown(show)
end

local function CreateFilterButton(parent)
    local button=CreateFrame("Button",nil,parent,"BackdropTemplate")
    button:SetSize(24,24)
    button:SetBackdrop({edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",edgeSize=8})
    button.icon=button:CreateTexture(nil,"ARTWORK")
    button.icon:SetPoint("TOPLEFT",button,"TOPLEFT",3,-3)
    button.icon:SetPoint("BOTTOMRIGHT",button,"BOTTOMRIGHT",-3,3)
    button.icon:SetTexCoord(0.07,0.93,0.07,0.93)
    button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square","ADD")
    return button
end

local function CreateClassCheck(parent)
    local check=CreateFrame("CheckButton",nil,parent,"UICheckButtonTemplate")
    check:SetSize(22,22)
    check.caption=A.Text(check,"GameFontHighlightSmall",0,0,120,"","RIGHT")
    check.caption:ClearAllPoints()
    check.caption:SetPoint("RIGHT",check,"LEFT",-2,0)
    check.caption:SetWordWrap(false)
    return check
end

-- The loot filter header, right-aligned at the top of a loot pane: categories and roles on the
-- first row, the class tick and the picked category's item types on the second. Returns the
-- width of the first row. Used by the dungeon boss pages and the raid Loot tab.
function A.DrawLootFilters(detail,items,onChanged)
    if A.db.lootCategory=="all" then A.db.lootCategory=nil end -- the old "All loot" button
    local function FilterButton(pool,size,x,y,icon,active,glow,tip,hint,onClick)
        local button=A.Acquire(detail,pool,CreateFilterButton)
        button:SetSize(size,size)
        button:SetPoint("TOPRIGHT",detail,"TOPRIGHT",-x,y)
        button:SetBackdropBorderColor(active and 1 or 0.45,active and 0.8 or 0.42,active and 0.25 or 0.35,1)
        local shade=active and 1 or 0.62
        button.icon:SetDesaturated(false)
        button.icon:SetVertexColor(shade,shade,shade)
        button.icon:SetAlpha(1)
        Glow(button,glow)
        button.icon:SetTexture("Interface\\Icons\\"..icon)
        button:SetScript("OnClick",onClick)
        button:SetScript("OnEnter",function(self)
            GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
            GameTooltip:SetText(tip)
            if hint then GameTooltip:AddLine(hint,0.8,0.8,0.8) end
            GameTooltip:Show()
        end)
        button:SetScript("OnLeave",function() GameTooltip:Hide() end)
    end
    local x=4
    for i=#A.LOOT_ROLES,1,-1 do
        local entry=A.LOOT_ROLES[i]
        local active=A.db.lootRole==entry[1]
        FilterButton("roleButton",24,x,-2,entry[3],active,active,L[entry[2]],active and L["Click again to show everything."] or L["Click to show only these."],
            function() A.db.lootRole=not active and entry[1] or nil onChanged() end)
        x=x+28
    end
    local divider=A.PoolTexture(detail,"ARTWORK")
    divider:SetColorTexture(0.85,0.68,0.3,0.4)
    divider:SetSize(1,20)
    divider:SetPoint("TOPRIGHT",detail,"TOPRIGHT",-(x+2),-4)
    x=x+10
    for i=#FILTERS,1,-1 do
        local entry=FILTERS[i]
        local category=entry[1]
        local active=A.db.lootCategory==category
        FilterButton("filterButton",24,x,-2,entry[3],active,active,entry[2],active and L["Click again to show everything."] or L["Click to show only these."],
            function() A.db.lootSub=nil A.db.lootCategory=not active and category or nil onChanged() end)
        x=x+28
    end
    local filtersWidth=x
    local check=A.Acquire(detail,"classCheck",CreateClassCheck)
    check:SetPoint("TOPRIGHT",detail,"TOPRIGHT",-4,-28)
    check:SetChecked(A.db.classLootOnly==true)
    Glow(check,A.db.classLootOnly==true)
    check.caption:SetText(L["%s only"]:format(UnitClass("player") or L["Class"]))
    check:SetScript("OnClick",function(self) A.db.classLootOnly=self:GetChecked() onChanged() end)
    check:SetScript("OnEnter",function(self)
        GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
        GameTooltip:SetText(L["Equipment for your class"])
        GameTooltip:AddLine(L["Includes armor and weapons your class can train to use. Does not rank upgrades or filter by your current level. Items with unknown equipment types are hidden."],1,1,1,true)
        GameTooltip:AddLine(L["Gear whose stats only suit other classes (like Intellect and spell power for a Rogue) is hidden too."],1,1,1,true)
        GameTooltip:Show()
    end)
    check:SetScript("OnLeave",function() GameTooltip:Hide() end)
    local captionWidth=math.min(120,math.ceil(check.caption:GetStringWidth())+2)
    check.caption:SetWidth(captionWidth)
    x=4+22+2+captionWidth+12
    local subtypes=A.LOOT_SUBTYPES[A.db.lootCategory or "all"]
    if subtypes then
        local category=A.db.lootCategory
        local present={}
        for _,item in ipairs(items or {}) do
            if A.LootCategory(item)==category then local kind=A.ItemSubType(item,category) if kind then present[kind]=true end end
        end
        if A.db.lootSub then present[A.db.lootSub]=true end
        for i=#subtypes,1,-1 do
            local entry=subtypes[i]
            if present[entry[1]] then
                local active=A.db.lootSub==entry[1]
                FilterButton("subTypeButton",20,x,-29,entry[3],active,active,L[entry[2]],active and L["Click again to show everything."] or L["Click to show only these."],
                    function() A.db.lootSub=not active and entry[1] or nil onChanged() end)
                x=x+24
            end
        end
    end
    return filtersWidth
end

-- Recipes (patterns, plans, formulas...) go after the gear: many bosses share the same
-- world-drop recipes, which otherwise fill the top of the list. Stable: order kept otherwise.
local function IsRecipe(item)
    for _,tag in ipairs(item.tags or {}) do if tag=="recipe" then return true end end
    return false
end
local sortedLists=setmetatable({}, {__mode="k"})
local function RecipesLast(list)
    if not list or sortedLists[list] then return list end
    local gear,recipes={}, {}
    for _,item in ipairs(list) do if IsRecipe(item) then recipes[#recipes+1]=item else gear[#gear+1]=item end end
    if #recipes>0 and #gear>0 then
        for i=1,#gear do list[i]=gear[i] end
        for i=1,#recipes do list[#gear+i]=recipes[i] end
    end
    sortedLists[list]=true
    return list
end
A.RecipesLast=RecipesLast

function A.BossEntries(area,wing)
    local bosses=A.OrderedBosses(area)
    for _,boss in ipairs(bosses) do RecipesLast(boss.loot) end
    RecipesLast(area.trashLoot)
    if wing then
        local member={}
        for _,id in ipairs(wing.bosses) do member[id]=true end
        local kept={}
        for _,boss in ipairs(bosses) do if member[boss.id] then kept[#kept+1]=boss end end
        bosses=kept
    end
    local all={id="all",name=L["All encounters"],mechanic="",loot={}}
    local seen={}
    for _,boss in ipairs(bosses) do
        for _,item in ipairs(boss.loot or {}) do
            local key=item.id or item.name
            if not seen[key] then
                local copy={}
                for k,v in pairs(item) do copy[k]=v end
                copy.source=boss.name
                -- A click in "All encounters" opens the boss that drops it (the first one listed).
                copy.openArea=area
                copy.openBoss=boss.id
                seen[key]=copy
                all.loot[#all.loot+1]=copy
            elseif not seen[key].source:find(boss.name,1,true) then
                seen[key].source=seen[key].source..", "..boss.name
            end
        end
    end
    -- Items known to drop here whose boss is not known yet (area.extraLoot).
    for _,item in ipairs(wing and {} or area.extraLoot or {}) do
        local key=item.id or item.name
        if key and not seen[key] then
            local copy={}
            for k,v in pairs(item) do copy[k]=v end
            copy.source=item.source or L["Boss unknown"]
            seen[key]=copy
            all.loot[#all.loot+1]=copy
        end
    end
    -- Trash: notable drops from the dungeon's normal enemies (area.trashLoot, plus extraLoot
    -- entries whose source says "Trash mobs"), as one more entry after the bosses.
    local trash={id="trash",name=L["Trash"],icon="INV_Misc_Bag_08",loot={}}
    local trashSeen={}
    local function AddTrash(item)
        local key=item.id or item.name
        if not key or trashSeen[key] then return end
        trashSeen[key]=true
        trash.loot[#trash.loot+1]=item
        if not seen[key] then
            local copy={}
            for k,v in pairs(item) do copy[k]=v end
            copy.source=item.source and (L["Trash"]..": "..item.source) or L["Trash"]
            copy.openArea=area
            copy.openBoss="trash"
            seen[key]=copy
            all.loot[#all.loot+1]=copy
        end
    end
    for _,item in ipairs(area.trashLoot or {}) do AddTrash(item) end
    for _,item in ipairs(area.extraLoot or {}) do
        if item.source=="Trash mobs" then
            local copy={} for k,v in pairs(item) do copy[k]=v end
            copy.source=nil
            AddTrash(copy)
            if seen[item.id or item.name] then seen[item.id or item.name].source=L["Trash"] end
        end
    end
    RecipesLast(all.loot)
    RecipesLast(trash.loot)
    -- Every dungeon gets the entry, so it is clear where trash loot is (still) unknown.
    if #trash.loot>0 or area.kind=="dungeon" then bosses[#bosses+1]=trash end
    table.insert(bosses,1,all)
    for _,boss in ipairs(bosses) do boss.starters=nil end
    all.starters={}
    for _,entry in ipairs(A.QuestStarters(area)) do
        all.starters[#all.starters+1]=entry.item
        if entry.boss then
            for _,boss in ipairs(bosses) do
                if boss==entry.boss then boss.starters=boss.starters or {} boss.starters[#boss.starters+1]=entry.item end
            end
        end
    end
    return bosses
end

function A.RefreshBossDetail(area)
    local detail=A.frame.detailChild
    A.WipeChildren(detail)
    A.frame.detailQuest=nil
    detail.prepArea=nil
    -- The entries the boss list on the left was built from: the order follows boss levels,
    -- which can arrive late, so a second sort here could point at a different boss.
    local holder=A.frame.questChild
    local bosses=holder.mode=="bosses" and holder.areaID==area.id and holder.entries or A.BossEntries(area)
    local boss=bosses[A.selectedBoss or 1]
    if not boss then
        A.PoolText(detail,"GameFontHighlightSmall",10,-11,525,L["Boss information is not available yet."])
        detail:SetHeight(150)
        return
    end
    local width=detail:GetWidth()
    local loot=A.FilterLoot(boss.loot)
    -- Header, right-aligned. Row 1: the loot categories, a thin divider, the roles.
    -- Row 2: the class filter, and left of it the item types of the picked category.
    -- Every icon keeps its colours: the picked one at full brightness with a gold edge,
    -- the others a step darker.
    local filtersWidth=A.DrawLootFilters(detail,boss.loot,LootChanged)
    local headingX=8
    if Portrait(detail,boss,24,6,-3) then headingX=36 end
    local titleWidth=math.max(80,width-headingX-filtersWidth-8)
    -- Just the name: the drop count is on the boss row, and notes after a "·" stay there too.
    local bossName=(boss.id=="all" or boss.id=="trash") and boss.name or A.BossName(boss)
    bossName=bossName:match("^(.-)%s*·") or bossName
    local heading=A.PoolText(detail,"GameFontNormal",headingX,-8,titleWidth,(boss.rare and "|cffb7c9e2["..L["Rare"].."]|r " or boss.summon and "|cff80bfff["..L["Summon"].."]|r " or boss.questMob and "|cffffd100["..L["Quest"].."]|r " or "")..bossName)
    heading:SetTextColor(AreaColor(area))
    heading:SetWordWrap(false)
    local y=-54
    if boss.mechanic and boss.mechanic~="" then
        local mechanic=A.PoolText(detail,"GameFontHighlightSmall",8,y,width-16,A.GuideText(boss.mechanic))
        y=y-math.max(14,mechanic:GetStringHeight())-6
    end
    local abilities=A.bossAbilities[boss.id]
    if abilities then
        local text=A.PoolText(detail,"GameFontHighlightSmall",8,y,width-16,L["Abilities: "]..table.concat(abilities," · "))
        y=y-math.max(14,text:GetStringHeight())-6
    end
    if boss.starters and #boss.starters>0 then
        A.PoolText(detail,"GameFontNormal",8,y,width-16,L["Starts a quest"])
        y=A.LootGrid(detail,4,y-20,width-8,boss.starters)-6
    end
    if #loot==0 then
        A.PoolText(detail,"GameFontHighlightSmall",8,y,width-16,A.LootFiltersActive() and L["No items match these filters."] or L["No equipment listed."])
        y=y-22
    else
        -- Items more than one boss here can drop go below the boss's own loot, under a divider.
        local own,shared={},{}
        if boss.id~="all" and boss.id~="trash" then
            local count={}
            for _,other in ipairs(A.OrderedBosses(area)) do
                local once={}
                for _,item in ipairs(other.loot or {}) do
                    local key=item.id or item.name
                    if key and not once[key] then once[key]=true count[key]=(count[key] or 0)+1 end
                end
            end
            for _,item in ipairs(loot) do
                local key=item.id or item.name
                if (count[key] or 0)>1 then shared[#shared+1]=item else own[#own+1]=item end
            end
        else
            own=loot
        end
        if #own>0 then y=A.LootGrid(detail,4,y,width-8,own) end
        if #shared>0 then
            if #own>0 then y=y-4 end
            local label=A.PoolText(detail,"GameFontDisableSmall",8,y-7,width-16,L["Shared loot"],"CENTER")
            label:SetWordWrap(false)
            local half=math.max(20,(width-16-label:GetStringWidth())/2-14)
            for side=1,2 do
                local line=A.PoolTexture(detail,"ARTWORK")
                line:SetColorTexture(0.85,0.68,0.3,0.35)
                line:SetSize(half,1)
                line:SetPoint("TOPLEFT",detail,"TOPLEFT",side==1 and 8 or 8+width-16-half,y-13)
            end
            y=y-26
            y=A.LootGrid(detail,4,y,width-8,shared)
        end
    end
    -- Filters can hide most of a boss's table (set pieces for other classes, other roles):
    -- say how many items they hide, so nothing looks missing.
    if A.LootFiltersActive() and boss.loot then
        local hidden=#boss.loot-#loot
        if hidden>0 then
            local onlyClass=A.db.classLootOnly and not A.db.lootRole and not A.db.lootSub and (A.db.lootCategory or "all")=="all"
            local text=onlyClass and L["%d more for other classes. Untick \"%s\" to see them."]:format(hidden,L["%s only"]:format(UnitClass("player") or L["Class"]))
                or L["%d more hidden by the loot filters."]:format(hidden)
            local note=A.PoolText(detail,"GameFontDisableSmall",8,y-6,width-16,text,"CENTER")
            y=y-6-math.max(12,note:GetStringHeight())-4
        end
    end
    detail:SetHeight(math.max(60,-y+4))
end

for locale,t in pairs({
    deDE={["Trash"]="Trash",["Normal enemies"]="Normale Gegner"},
    frFR={["Trash"]="Trash",["Normal enemies"]="Ennemis normaux"},
    esES={["Trash"]="Trash",["Normal enemies"]="Enemigos normales"},
    itIT={["Trash"]="Trash",["Normal enemies"]="Nemici normali"},
    ptBR={["Trash"]="Trash",["Normal enemies"]="Inimigos comuns"},
    ruRU={["Trash"]="Трэш",["Normal enemies"]="Обычные противники"},
    koKR={["Trash"]="일반 몹",["Normal enemies"]="일반 적"},
    zhCN={["Trash"]="小怪",["Normal enemies"]="普通敌人"},
    zhTW={["Trash"]="小怪",["Normal enemies"]="普通敵人"},
}) do
    A.locales[locale]=A.locales[locale] or {}
    for k,v in pairs(t) do A.locales[locale][k]=v end
end

local function CreateBossCell(parent) return A.CreateJournalRow(parent) end

local function PaintBossSelection(holder)
    for _,entry in ipairs(holder.children or {}) do
        if entry.bossIndex then A.PaintJournalRow(entry,entry.bossIndex==(A.selectedBoss or 1),entry.ringKind) end
    end
end

-- Entries that are not a creature: chests, a safe and an event get a fitting picture.
local OBJECT_ICONS={
    [169243]="INV_Misc_Head_Dwarf_01", -- The Seven Dwarves
    [161495]="INV_Misc_Bag_10",        -- Secret Safe
    [181074]="INV_Box_02",             -- Theldren's arena spoils
    [181083]="INV_Box_01",             -- Jarien & Sothos's heirlooms
    [179564]="INV_Box_01",             -- Gordok Tribute
}
A.OBJECT_ICONS=OBJECT_ICONS

-- The icon of an entry that is not a creature: its own icon, an item's icon, or the object's.
function A.BossIcon(boss)
    if boss.icon then return "Interface\\Icons\\"..boss.icon end
    if boss.iconItem and GetItemIcon then
        local icon=GetItemIcon(boss.iconItem)
        if icon then return icon end
    end
    if OBJECT_ICONS[boss.id] then return "Interface\\Icons\\"..OBJECT_ICONS[boss.id] end
end

-- The picture in a row's ring. Three textures, one shown at a time, so that no kind of
-- picture is ever drawn on a texture set up for another kind (rows are reused):
--   cell.portrait   boss portraits (creature display IDs)
--   cell.allIcon    the journal's loot chest, for "All encounters"
--   cell.roundIcon  a round icon: trash, chests and events, bosses without a known portrait
local function SetBossPortrait(cell,boss)
    local portrait=cell.portrait
    if not cell.roundIcon then
        cell.roundIcon=cell:CreateTexture(nil,"ARTWORK")
        cell.roundIcon:SetAllPoints(portrait)
        cell.allIcon=cell:CreateTexture(nil,"ARTWORK")
        cell.allIcon:SetAllPoints(portrait)
        A.Art(cell.allIcon,"Tab-LootIcon-Selected",true)
    end
    -- Empty first: a row never keeps the picture of the boss it showed before.
    portrait:SetTexture(nil)
    portrait:Hide()
    cell.roundIcon:Hide()
    cell.allIcon:Hide()
    if boss.id=="all" then cell.allIcon:Show() return end
    local display=A.BossDisplayID(boss)
    if display and SetPortraitTextureFromCreatureDisplayID then
        portrait:Show()
        if pcall(SetPortraitTextureFromCreatureDisplayID,portrait,display) then return end
        portrait:SetTexture(nil)
        portrait:Hide()
    end
    cell.roundIcon:Show()
    if pcall(RoundIcon,cell.roundIcon,A.BossIcon(boss) or "Interface\\Icons\\INV_Misc_QuestionMark") then return end
    cell.roundIcon:Hide()
end

-- Quest-starting drops ("The Glowing Shard" from Mutanus): the item that starts each drop
-- quest, the boss that drops it when the guide names one, and the quest itself.
local function SameName(a,b) return a and b and a:lower():gsub("^the ","")==b:lower():gsub("^the ","") end
function A.QuestStarters(area)
    if area.starters then return area.starters end
    local list={}
    local bosses=area.bosses or {}
    local seenItems={}
    for _,q in ipairs(area.quests or {}) do
        -- Only quests this character can take, and each starting item once.
        local itemKey=q.drop and q.giver and (q.giver:match("^(.-)%s*·") or q.giver):lower()
        if itemKey and q.giver~="" and A.Eligible(q) and not seenItems[itemKey] then
            seenItems[itemKey]=true
            local itemName,where=q.giver:match("^(.-)%s*·%s*(.+)$")
            itemName=itemName or q.giver
            -- The client's item table names the item that starts the quest; names are the fallback.
            local item
            local startID=A.questStartItems and A.questStartItems[q.id]
            if startID then item={id=startID,name=itemName} end
            for _,alert in ipairs(A.data.alerts or {}) do if not item and SameName(alert.name,itemName) then item={id=alert.id,name=alert.name} end end
            for _,prep in ipairs(area.prepItems or {}) do if not item and SameName(prep.name,itemName) then item={id=prep.id,name=prep.name} end end
            for _,boss in ipairs(bosses) do
                for _,loot in ipairs(boss.loot or {}) do if not item and SameName(loot.name,itemName) then item={id=loot.id,name=loot.name,icon=loot.icon} end end
            end
            item=item or {name=itemName,icon="INV_Misc_Note_01"}
            -- Keep the name the guide uses elsewhere for this item, so links in its text match.
            for _,alert in ipairs(A.data.alerts or {}) do if alert.id==item.id or SameName(alert.name,item.name) then item.name=alert.name end end
            item.quality=1
            item.startsQuest=q
            item.questArea=area
            -- The boss is whichever one the source text names ("Mutanus drop", "loot The Baron
            -- inside", "from Aku'mai's corpse"); the longest matching name wins.
            local dropper
            local text=(where or ""):lower()
            local who=where and (where:match("^(.-)%s+drop$") or where:match("from (.-)'s corpse") or where:match("from the (.-)$") or where:match("from (.-)$"))
            local best=0
            for _,boss in ipairs(bosses) do
                local name=(boss.name:match("^(.-)%s*·") or boss.name):lower()
                local hit=#name>3 and text:find(name,1,true)
                if not hit and who and #who>3 then hit=name:find(who:lower(),1,true) or who:lower():find(name,1,true) end
                if hit and #name>best then dropper=boss best=#name end
            end
            list[#list+1]={quest=q,item=item,boss=dropper}
        end
    end
    area.starters=list
    return list
end

function A.QuestStarterFor(area,q)
    for _,entry in ipairs(A.QuestStarters(area)) do if entry.quest==q then return entry.item end end
end

-- What the rows of the list show: which bosses, in which order, with which level and
-- portrait. The list is rebuilt whenever this changes, e.g. when the client reports a boss
-- level a moment after the page opened and the level order moves.
local function ListKey(entries)
    local keys={}
    for i,boss in ipairs(entries) do
        keys[i]=tostring(boss.id)..":"..tostring(A.BossLevel(boss) or "")..":"..tostring(boss.id~="all" and A.BossDisplayID(boss) or "")
    end
    return table.concat(keys,",")
end

local function CreateWingButton(parent)
    local button=CreateFrame("Button",nil,parent,"BackdropTemplate")
    button:SetHeight(20)
    button:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",edgeSize=8,insets={left=2,right=2,top=2,bottom=2}})
    button.text=button:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
    button.text:SetPoint("CENTER")
    -- A soft gold light; the panel button's own highlight is red.
    local glow=button:CreateTexture(nil,"HIGHLIGHT")
    glow:SetColorTexture(1,0.82,0.3,0.14)
    glow:SetPoint("TOPLEFT",button,"TOPLEFT",2,-2)
    glow:SetPoint("BOTTOMRIGHT",button,"BOTTOMRIGHT",-2,2)
    return button
end

A.CreateWingButton=CreateWingButton
function A.PaintWingButton(button,active)
    button:SetBackdropColor(active and 0.35 or 0.08,active and 0.25 or 0.06,active and 0.05 or 0.04,0.9)
    button:SetBackdropBorderColor(active and 1 or 0.45,active and 0.8 or 0.45,active and 0.25 or 0.45,1)
    button.text:SetTextColor(active and 1 or 0.75,active and 0.82 or 0.75,active and 0 or 0.75)
end
local WING_BAR=26
local function WingBar(holder,area,width)
    local wings=A.bossWings[area.id]
    if not wings then return 0 end
    local current=A.CurrentWing(area)
    local choices={{key=nil,label=L["All"]}}
    for _,wing in ipairs(wings) do choices[#choices+1]=wing end
    local gap=4
    local each=math.floor((width-(#choices-1)*gap)/#choices)
    for i,choice in ipairs(choices) do
        local button=A.Acquire(holder,"wingButton",CreateWingButton)
        button:SetWidth(each)
        button:SetPoint("TOPLEFT",holder,"TOPLEFT",2+(i-1)*(each+gap),-2)
        local active=(current and current.key)==choice.key
        button:SetBackdropColor(active and 0.35 or 0.08,active and 0.25 or 0.06,active and 0.05 or 0.04,0.9)
        button:SetBackdropBorderColor(active and 1 or 0.45,active and 0.8 or 0.45,active and 0.25 or 0.45,1)
        button.text:SetText(L[choice.label])
        button.text:SetTextColor(active and 1 or 0.75,active and 0.82 or 0.75,active and 0 or 0.75)
        button:SetScript("OnClick",function()
            A.db.bossWing=A.db.bossWing or {}
            A.db.bossWing[area.id]=choice.key
            A.selectedBoss=1
            A.RefreshBosses(area)
        end)
        button:SetScript("OnEnter",function(self)
            GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
            GameTooltip:SetText(choice.key and L["Only the bosses of this part"] or L["Every boss in the dungeon"])
            GameTooltip:Show()
        end)
        button:SetScript("OnLeave",function() GameTooltip:Hide() end)
    end
    return WING_BAR
end

function A.RefreshBosses(area)
    local holder=A.frame.questChild
    local wing=A.CurrentWing(area)
    -- Opened on a boss from another wing (search, map): show every boss again.
    if wing and A.selectedBossKey then
        local found=false
        for _,id in ipairs(wing.bosses) do if tostring(id)==A.selectedBossKey then found=true end end
        if not found and A.selectedBossKey~="all" and A.selectedBossKey~="trash" then A.db.bossWing[area.id]=nil wing=nil end
    end
    local entries=A.BossEntries(area,wing)
    local listKey=ListKey(entries)..(wing and ("|"..wing.key) or "")
    local sameArea=holder.mode=="bosses" and holder.areaID==area.id
    -- The selection is a row number; it follows its boss when the order moves.
    local index=A.selectedBoss or 1
    local wanted=A.selectedBossKey
    A.selectedBossKey=nil
    if not wanted and sameArea and holder.selectedIndex==index then wanted=holder.selectedKey end
    if wanted then
        for i,boss in ipairs(entries) do if tostring(boss.id)==wanted then index=i break end end
    end
    index=math.max(1,math.min(#entries,index))
    local jumped=A.selectedBoss~=index or not sameArea
    A.selectedBoss=index
    if not sameArea or holder.listKey~=listKey then
        A.WipeChildren(holder)
        holder.entries=entries
        local cellWidth=math.max(180,holder:GetWidth()-6)
        local cellHeight=46
        local top=WingBar(holder,area,cellWidth)
        local function BuildCell(i,boss)
            local cell=A.Acquire(holder,"bossCell",CreateBossCell)
            cell:SetPoint("TOPLEFT",holder,"TOPLEFT",2,-2-top-(i-1)*(cellHeight+4))
            A.LayoutJournalRow(cell,cellWidth,cellHeight,52)
            cell.bossIndex=i
            cell.number:SetText("")
            -- Texts first and the picture last, each on its own: whatever fails, a reused
            -- row never keeps the name or picture of the boss it showed before.
            cell.label:SetText(boss.name or "")
            cell.sub:SetText("")
            cell.right:SetText("")
            cell.count=cell.right
            local level=A.BossLevel(boss)
            local name=(boss.id=="all" or boss.id=="trash") and boss.name or A.BossName(boss)
            cell.ringKind=boss.rare and "rare" or boss.summon and "summon" or nil
            cell.label:SetText((boss.rare and "|cffb7c9e2["..L["Rare"].."]|r " or boss.summon and "|cff80bfff["..L["Summon"].."]|r " or boss.questMob and "|cffffd100["..L["Quest"].."]|r " or "")..name)
            cell.sub:SetText(boss.id=="all" and L["Every boss"] or boss.id=="trash" and L["Normal enemies"] or "")
            if cell.sub:GetText()==nil or cell.sub:GetText()=="" then
                -- Nothing under the name: it sits in the middle of the row.
                cell.label:ClearAllPoints()
                cell.label:SetPoint("LEFT",cell,"LEFT",cellHeight+4,0)
                cell.label:SetPoint("RIGHT",cell,"RIGHT",-52,0)
            end
            -- The level sits in the bottom-right corner, under the number of drops.
            if not cell.level then
                cell.level=cell:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
                cell.level:SetJustifyH("RIGHT")
                cell.level:SetTextColor(0.85,0.78,0.65)
            end
            cell.level:ClearAllPoints()
            cell.level:SetPoint("BOTTOMRIGHT",cell,"BOTTOMRIGHT",-12,8)
            cell.level:SetText(level and L["lv. %s"]:format(level) or "")
            cell.right:ClearAllPoints()
            cell.right:SetPoint("RIGHT",cell,"RIGHT",-12,level and 7 or 0)
            cell:SetScript("OnClick",function()
                A.selectedBoss=i
                holder.selectedIndex,holder.selectedKey=i,tostring(boss.id)
                A.frame.detailScroll:SetVerticalScroll(0)
                PaintBossSelection(holder)
                A.RefreshBossDetail(area)
                A.frame.detailScroll:UpdateScrollChildRect()
                A.frame.detailScroll:SyncScrollBar()
            end)
            cell:SetScript("OnEnter",function(self)
                GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
                GameTooltip:SetText(name)
                if level then GameTooltip:AddLine(L["Level %s"]:format(level),1,1,1) end
                if boss.rare then GameTooltip:AddLine(L["Rare spawn"],0.72,0.79,0.89) end
                if boss.summon then GameTooltip:AddLine(L["Summoned boss"],0.5,0.75,1) end
                if boss.questMob then GameTooltip:AddLine(L["Quest enemy, not a boss"],1,0.82,0) end
                if A.AddRealTooltipLine then A.AddRealTooltipLine(area,boss) end
                GameTooltip:AddLine(L["%d drops with the current filters"]:format(#A.FilterLoot(boss.loot)),0.8,0.8,0.8)
                GameTooltip:Show()
            end)
            cell:SetScript("OnLeave",function() GameTooltip:Hide() end)
            if A.PaintRealBadge then A.PaintRealBadge(cell,cell.portrait,area,boss,14) end
            local ok,err=pcall(SetBossPortrait,cell,boss)
            if not ok then
                cell.portrait:Hide()
                if cell.roundIcon then cell.roundIcon:Hide() end
                if cell.allIcon then cell.allIcon:Hide() end
                error(err,0)
            end
            cell.right:SetText(#A.FilterLoot(boss.loot)+#(boss.starters or {}))
        end
        for i,boss in ipairs(entries) do
            local ok,err=pcall(BuildCell,i,boss)
            if not ok and not A.bossRowErrorShown then
                A.bossRowErrorShown=true
                if geterrorhandler then geterrorhandler()(err) end
            end
        end
        holder:SetHeight(math.max(1,4+top+#entries*(cellHeight+4)))
        holder.mode="bosses"
        holder.areaID=area.id
        holder.listKey=listKey
        -- Opened on a boss from the search or the map: bring its row into view.
        if jumped and index>4 and A.frame.questScroll then
            A.frame.questScroll:SetVerticalScroll(math.max(0,top+(index-3)*(cellHeight+4)))
        end
    end
    holder.selectedIndex,holder.selectedKey=index,entries[index] and tostring(entries[index].id) or nil
    PaintBossSelection(holder)
    A.frame.empty:SetText(L["Boss information is not available yet."])
    A.frame.empty:Hide()
    A.RefreshBossDetail(area)
end

for key,texts in pairs({
    ["Shared loot"]={deDE="Geteilte Beute",frFR="Butin partagé",esES="Botín compartido",esMX="Botín compartido",itIT="Bottino condiviso",ptBR="Saque compartilhado",ruRU="Общая добыча",koKR="공유 전리품",zhCN="共享掉落",zhTW="共享掉落"},
    ["All"]={deDE="Alle",frFR="Tous",esES="Todos",esMX="Todos",itIT="Tutti",ptBR="Todos",ruRU="Все",koKR="전체",zhCN="全部",zhTW="全部"},
    ["East"]={deDE="Ost",frFR="Est",esES="Este",esMX="Este",itIT="Est",ptBR="Leste",ruRU="Восток",koKR="동쪽",zhCN="东",zhTW="東"},
    ["West"]={deDE="West",frFR="Ouest",esES="Oeste",esMX="Oeste",itIT="Ovest",ptBR="Oeste",ruRU="Запад",koKR="서쪽",zhCN="西",zhTW="西"},
    ["North"]={deDE="Nord",frFR="Nord",esES="Norte",esMX="Norte",itIT="Nord",ptBR="Norte",ruRU="Север",koKR="북쪽",zhCN="北",zhTW="北"},
    ["Living"]={deDE="Lebend",frFR="Vivants",esES="Vivos",esMX="Vivos",itIT="Vivi",ptBR="Vivos",ruRU="Живые",koKR="산 자",zhCN="血色区",zhTW="血色區"},
    ["Undead"]={deDE="Untot",frFR="Morts-vivants",esES="No-muertos",esMX="No-muertos",itIT="Non morti",ptBR="Mortos-vivos",ruRU="Нежить",koKR="언데드",zhCN="亡灵区",zhTW="亡靈區"},
    ["Only the bosses of this part"]={deDE="Nur die Bosse dieses Teils",frFR="Seulement les boss de cette partie",esES="Solo los jefes de esta parte",esMX="Solo los jefes de esta parte",itIT="Solo i boss di questa parte",ptBR="Só os chefes desta parte",ruRU="Только боссы этой части",koKR="이 구역의 우두머리만",zhCN="只显示这一区的首领",zhTW="只顯示這一區的首領"},
    ["Every boss in the dungeon"]={deDE="Alle Bosse des Dungeons",frFR="Tous les boss du donjon",esES="Todos los jefes de la mazmorra",esMX="Todos los jefes de la mazmorra",itIT="Tutti i boss della spedizione",ptBR="Todos os chefes da masmorra",ruRU="Все боссы подземелья",koKR="던전의 모든 우두머리",zhCN="副本中的所有首领",zhTW="地城中的所有首領"},
}) do
    for locale,text in pairs(texts) do
        A.locales[locale]=A.locales[locale] or {}
        A.locales[locale][key]=A.locales[locale][key] or text
    end
end

for locale,text in pairs({deDE="%d weitere für andere Klassen. Entferne den Haken bei \"%s\", um sie zu sehen.",frFR="%d de plus pour d'autres classes. Décochez « %s » pour les voir.",esES="%d más para otras clases. Desmarca \"%s\" para verlos.",esMX="%d más para otras clases. Desmarca \"%s\" para verlos.",itIT="Altri %d per altre classi. Togli la spunta a \"%s\" per vederli.",ptBR="Mais %d para outras classes. Desmarque \"%s\" para vê-los.",ruRU="Ещё %d для других классов. Снимите флажок «%s», чтобы увидеть их.",koKR="다른 직업용 %d개 더. 보려면 \"%s\" 체크를 해제하세요.",zhCN="还有 %d 件适合其他职业。取消勾选“%s”即可查看。",zhTW="還有 %d 件適合其他職業。取消勾選「%s」即可查看。"}) do
    A.locales[locale]=A.locales[locale] or {}
    A.locales[locale]["%d more for other classes. Untick \"%s\" to see them."]=A.locales[locale]["%d more for other classes. Untick \"%s\" to see them."] or text
end

for key,texts in pairs({
    ["Role"]={deDE="Rolle",frFR="Rôle",esES="Rol",esMX="Rol",itIT="Ruolo",ptBR="Função",ruRU="Роль",koKR="역할",zhCN="职责",zhTW="職責"},
    ["Melee and physical damage"]={deDE="Nahkampf und körperlicher Schaden",frFR="Mêlée et dégâts physiques",esES="Cuerpo a cuerpo y daño físico",esMX="Cuerpo a cuerpo y daño físico",itIT="Mischia e danni fisici",ptBR="Corpo a corpo e dano físico",ruRU="Ближний бой и физический урон",koKR="근접 및 물리 피해",zhCN="近战与物理伤害",zhTW="近戰與物理傷害"},
    ["Spell damage"]={deDE="Zauberschaden",frFR="Dégâts des sorts",esES="Daño con hechizos",esMX="Daño con hechizos",itIT="Danni magici",ptBR="Dano mágico",ruRU="Урон от заклинаний",koKR="주문 피해",zhCN="法术伤害",zhTW="法術傷害"},
    ["Healing"]={deDE="Heilung",frFR="Soins",esES="Sanación",esMX="Sanación",itIT="Cure",ptBR="Cura",ruRU="Исцеление",koKR="치유",zhCN="治疗",zhTW="治療"},
    ["Tanking"]={deDE="Tanken",frFR="Tank",esES="Tanque",esMX="Tanque",itIT="Tank",ptBR="Tanque",ruRU="Танкование",koKR="방어 전담",zhCN="坦克",zhTW="坦克"},
    ["Click to show only these."]={deDE="Klicken, um nur diese zu zeigen.",frFR="Cliquez pour n'afficher que ceux-ci.",esES="Haz clic para mostrar solo estos.",esMX="Haz clic para mostrar solo estos.",itIT="Clicca per mostrare solo questi.",ptBR="Clique para mostrar só estes.",ruRU="Нажмите, чтобы показать только их.",koKR="이것만 보려면 클릭하세요.",zhCN="点击只显示这些。",zhTW="點擊只顯示這些。"},
    ["Click again to show everything."]={deDE="Erneut klicken, um alles zu zeigen.",frFR="Cliquez à nouveau pour tout afficher.",esES="Vuelve a hacer clic para mostrar todo.",esMX="Vuelve a hacer clic para mostrar todo.",itIT="Clicca di nuovo per mostrare tutto.",ptBR="Clique de novo para mostrar tudo.",ruRU="Нажмите ещё раз, чтобы показать всё.",koKR="다시 클릭하면 모두 표시합니다.",zhCN="再次点击显示全部。",zhTW="再次點擊顯示全部。"},
    ["%d more hidden by the loot filters."]={deDE="%d weitere durch die Beutefilter ausgeblendet.",frFR="%d de plus masqués par les filtres de butin.",esES="%d más ocultos por los filtros de botín.",esMX="%d más ocultos por los filtros de botín.",itIT="Altri %d nascosti dai filtri del bottino.",ptBR="Mais %d ocultos pelos filtros de saque.",ruRU="Ещё %d скрыто фильтрами добычи.",koKR="전리품 필터로 %d개가 더 숨겨졌습니다.",zhCN="还有 %d 件被拾取筛选隐藏。",zhTW="還有 %d 件被拾取篩選隱藏。"},
    ["Axes"]={deDE="Äxte",frFR="Haches",esES="Hachas",esMX="Hachas",itIT="Asce",ptBR="Machados",ruRU="Топоры",koKR="도끼",zhCN="斧",zhTW="斧"},
    ["Swords"]={deDE="Schwerter",frFR="Épées",esES="Espadas",esMX="Espadas",itIT="Spade",ptBR="Espadas",ruRU="Мечи",koKR="도검",zhCN="剑",zhTW="劍"},
    ["Maces"]={deDE="Streitkolben",frFR="Masses",esES="Mazas",esMX="Mazas",itIT="Mazze",ptBR="Maças",ruRU="Дробящее",koKR="둔기",zhCN="锤",zhTW="錘"},
    ["Daggers"]={deDE="Dolche",frFR="Dagues",esES="Dagas",esMX="Dagas",itIT="Pugnali",ptBR="Adagas",ruRU="Кинжалы",koKR="단검",zhCN="匕首",zhTW="匕首"},
    ["Fist weapons"]={deDE="Faustwaffen",frFR="Armes de pugilat",esES="Armas de puño",esMX="Armas de puño",itIT="Armi da pugno",ptBR="Armas de punho",ruRU="Кистевое оружие",koKR="장착 무기",zhCN="拳套",zhTW="拳套"},
    ["Staves"]={deDE="Stäbe",frFR="Bâtons",esES="Bastones",esMX="Bastones",itIT="Bastoni",ptBR="Báculos",ruRU="Посохи",koKR="지팡이",zhCN="法杖",zhTW="法杖"},
    ["Polearms"]={deDE="Stangenwaffen",frFR="Armes d'hast",esES="Armas de asta",esMX="Armas de asta",itIT="Armi in asta",ptBR="Armas de haste",ruRU="Древковое оружие",koKR="장창",zhCN="长柄武器",zhTW="長柄武器"},
    ["Bows"]={deDE="Bögen",frFR="Arcs",esES="Arcos",esMX="Arcos",itIT="Archi",ptBR="Arcos",ruRU="Луки",koKR="활",zhCN="弓",zhTW="弓"},
    ["Guns"]={deDE="Schusswaffen",frFR="Armes à feu",esES="Armas de fuego",esMX="Armas de fuego",itIT="Armi da fuoco",ptBR="Armas de fogo",ruRU="Огнестрельное оружие",koKR="총기",zhCN="枪械",zhTW="槍械"},
    ["Crossbows"]={deDE="Armbrüste",frFR="Arbalètes",esES="Ballestas",esMX="Ballestas",itIT="Balestre",ptBR="Bestas",ruRU="Арбалеты",koKR="석궁",zhCN="弩",zhTW="弩"},
    ["Wands"]={deDE="Zauberstäbe",frFR="Baguettes",esES="Varitas",esMX="Varitas",itIT="Bacchette",ptBR="Varinhas",ruRU="Жезлы",koKR="마법봉",zhCN="魔杖",zhTW="魔杖"},
    ["Thrown weapons"]={deDE="Wurfwaffen",frFR="Armes de jet",esES="Armas arrojadizas",esMX="Armas arrojadizas",itIT="Armi da lancio",ptBR="Armas de arremesso",ruRU="Метательное оружие",koKR="투척 무기",zhCN="投掷武器",zhTW="投擲武器"},
}) do
    for locale,text in pairs(texts) do
        A.locales[locale]=A.locales[locale] or {}
        A.locales[locale][key]=A.locales[locale][key] or text
    end
end

for key,texts in pairs({
    ["Rings, necklaces, trinkets and relics"]={deDE="Ringe, Halsketten, Schmuck und Relikte",frFR="Anneaux, colliers, bijoux et reliques",esES="Anillos, collares, abalorios y reliquias",esMX="Anillos, collares, abalorios y reliquias",itIT="Anelli, collane, monili e reliquie",ptBR="Anéis, colares, berloques e relíquias",ruRU="Кольца, ожерелья, аксессуары и реликвии",koKR="반지, 목걸이, 장신구, 성물",zhCN="戒指、项链、饰品和圣物",zhTW="戒指、項鍊、飾品和聖物"},
    ["Cloth"]={deDE="Stoff",frFR="Tissu",esES="Tela",esMX="Tela",itIT="Stoffa",ptBR="Tecido",ruRU="Ткань",koKR="천",zhCN="布甲",zhTW="布甲"},
    ["Leather"]={deDE="Leder",frFR="Cuir",esES="Cuero",esMX="Cuero",itIT="Cuoio",ptBR="Couro",ruRU="Кожа",koKR="가죽",zhCN="皮甲",zhTW="皮甲"},
    ["Mail"]={deDE="Kette",frFR="Mailles",esES="Malla",esMX="Malla",itIT="Maglia",ptBR="Malha",ruRU="Кольчуга",koKR="사슬",zhCN="锁甲",zhTW="鎖甲"},
    ["Plate"]={deDE="Platte",frFR="Plaques",esES="Placas",esMX="Placas",itIT="Piastre",ptBR="Placas",ruRU="Латы",koKR="판금",zhCN="板甲",zhTW="鎧甲"},
    ["Shields"]={deDE="Schilde",frFR="Boucliers",esES="Escudos",esMX="Escudos",itIT="Scudi",ptBR="Escudos",ruRU="Щиты",koKR="방패",zhCN="盾牌",zhTW="盾牌"},
    ["Cloaks"]={deDE="Umhänge",frFR="Capes",esES="Capas",esMX="Capas",itIT="Mantelli",ptBR="Capas",ruRU="Плащи",koKR="망토",zhCN="披风",zhTW="披風"},
    ["Held in off-hand"]={deDE="In der Schildhand",frFR="Tenu en main gauche",esES="Sostener con la mano izquierda",esMX="Sostener con la mano izquierda",itIT="Tenuto in mano secondaria",ptBR="Empunhado na mão secundária",ruRU="Левая рука",koKR="보조장비",zhCN="副手物品",zhTW="副手物品"},
    ["Rings"]={deDE="Ringe",frFR="Anneaux",esES="Anillos",esMX="Anillos",itIT="Anelli",ptBR="Anéis",ruRU="Кольца",koKR="반지",zhCN="戒指",zhTW="戒指"},
    ["Necklaces"]={deDE="Halsketten",frFR="Colliers",esES="Collares",esMX="Collares",itIT="Collane",ptBR="Colares",ruRU="Ожерелья",koKR="목걸이",zhCN="项链",zhTW="項鍊"},
    ["Trinkets"]={deDE="Schmuckstücke",frFR="Bijoux",esES="Abalorios",esMX="Abalorios",itIT="Monili",ptBR="Berloques",ruRU="Аксессуары",koKR="장신구",zhCN="饰品",zhTW="飾品"},
    ["Relics (librams, idols, totems)"]={deDE="Relikte (Buchbände, Götzen, Totems)",frFR="Reliques (librams, idoles, totems)",esES="Reliquias (tratados, ídolos, tótems)",esMX="Reliquias (tratados, ídolos, tótems)",itIT="Reliquie (libri, idoli, totem)",ptBR="Relíquias (libris, ídolos, totens)",ruRU="Реликвии (манускрипты, идолы, тотемы)",koKR="성물 (성서, 우상, 토템)",zhCN="圣物（圣契、神像、图腾）",zhTW="聖物（聖契、神像、圖騰）"},
}) do
    for locale,text in pairs(texts) do
        A.locales[locale]=A.locales[locale] or {}
        A.locales[locale][key]=A.locales[locale][key] or text
    end
end

for key,texts in pairs({
    ["Weapons and held-in-off-hand items"]={deDE="Waffen und Gegenstände für die Schildhand",frFR="Armes et objets tenus en main gauche",esES="Armas y objetos de mano izquierda",esMX="Armas y objetos de mano izquierda",itIT="Armi e oggetti per la mano secondaria",ptBR="Armas e itens de mão secundária",ruRU="Оружие и предметы для левой руки",koKR="무기 및 보조장비",zhCN="武器和副手物品",zhTW="武器和副手物品"},
    ["Armor, cloaks and shields"]={deDE="Rüstung, Umhänge und Schilde",frFR="Armures, capes et boucliers",esES="Armaduras, capas y escudos",esMX="Armaduras, capas y escudos",itIT="Armature, mantelli e scudi",ptBR="Armaduras, capas e escudos",ruRU="Доспехи, плащи и щиты",koKR="방어구, 망토, 방패",zhCN="护甲、披风和盾牌",zhTW="護甲、披風和盾牌"},
}) do
    for locale,text in pairs(texts) do
        A.locales[locale]=A.locales[locale] or {}
        A.locales[locale][key]=A.locales[locale][key] or text
    end
end

for key,text in pairs({["Quest enemy, not a boss"]="Questgegner, kein Boss"}) do
    A.locales.deDE=A.locales.deDE or {}
    if A.locales.deDE[key]==nil then A.locales.deDE[key]=text end
end
