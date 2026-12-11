local _, A = ...
local L = A.L

-- Search like the Instance Journal's: a short preview under the search box while typing,
-- and the full results (dungeons as cards, then items, quests and bosses) on the home page.
local PREVIEW_ROWS=6

local Lower=A.Lower
local function Has(text,search) return type(text)=="string" and Lower[text]:find(search,1,true)~=nil end
-- The client's item name, for other languages; English clients search the guide's names.
-- Only names the client already has count: asking for every item would load them all.
local clientNames={}
local english -- set per search in Compute
local function ClientName(item)
    if not item.id or english then return nil end
    local name=clientNames[item.id]
    if name==nil then
        name=C_Item and C_Item.GetItemNameByID and C_Item.IsItemDataCachedByID and C_Item.IsItemDataCachedByID(item.id) and C_Item.GetItemNameByID(item.id) or false
        -- A name the game keeps secret (inside instances) can't be searched; ask again later.
        if name and not A.PlainText(name) then name=false end
        if name then clientNames[item.id]=name end
    end
    return name or nil
end
-- Item types: "dagger", "plate", "trinket", "shield" ... find every item of that type, not
-- only those with the word in their name. Uses the guide's tags and the client's own item
-- type (localized), so "Dolch" works on a German client too.
local TYPE_WORDS={["one-hand"]=true,["two-hand"]=true,["main hand"]=true,["off hand"]=true,["off-hand"]=true,
    head=true,neck=true,shoulder=true,back=true,chest=true,wrist=true,hands=true,waist=true,legs=true,feet=true,
    ring=true,finger=true,trinket=true,ranged=true,thrown=true,relic=true,shield=true,
    cloth=true,leather=true,mail=true,plate=true,
    axe=true,sword=true,mace=true,dagger=true,staff=true,polearm=true,wand=true,bow=true,gun=true,crossbow=true,["fist weapon"]=true,fist=true}
local ALIASES={["1h"]="one-hand",["2h"]="two-hand",["2-hand"]="two-hand",["1-hand"]="one-hand",offhand="off hand",cloak="back",necklace="neck",amulet="neck",
    gloves="hands",belt="waist",boots="feet",bracers="wrist",helm="head",shoulders="shoulder",fist="fist weapon",knife="dagger"}
local typeFor,typeWord -- last search text and its type word: the same for every item of a search
local function FindTypeWord(search)
    local word=search:gsub("^%s+",""):gsub("%s+$","")
    if ALIASES[word] then return ALIASES[word] end
    if #word<3 then return nil end
    if TYPE_WORDS[word] then return word end
    local single=word:gsub("e?s$","")
    single=ALIASES[single] or single
    if TYPE_WORDS[single] then return single end
end
local function TypeWord(search)
    if typeFor~=search then typeFor,typeWord=search,FindTypeWord(search) end
    return typeWord
end
local clientTypes={}
local function ClientTypeHit(item,search)
    if not item.id then return false end
    local info=clientTypes[item.id]
    if info==nil then
        info=false
        local instant=C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
        if instant then
            local ok,_,itemType,subType,equipLoc=pcall(instant,item.id)
            if ok and subType then info=((subType or "").." "..(equipLoc and _G[equipLoc] or "")):lower() end
        end
        clientTypes[item.id]=info
    end
    return info and info:find(search,1,true)~=nil
end
local function ItemHit(item,search)
    if Has(item.name,search) or Has(ClientName(item),search) then return true end
    local word=TypeWord(search)
    if word then
        for _,tag in ipairs(item.tags or {}) do
            if tag==word or (word=="fist weapon" and tag=="fist weapon") then return true end
        end
    end
    -- Localized type names ("Dolche", "Plattenrüstung") from the client.
    return #search>=4 and not english and ClientTypeHit(item,search)
end

local function Quality(item)
    local quality=item.id and select(3,A.ItemInfo(item.id))
    if not quality and item.id and C_Item and C_Item.GetItemQualityByID then
        local ok,value=pcall(C_Item.GetItemQualityByID,item.id)
        if ok then quality=value end
    end
    return quality or item.quality or 1
end

local RANK={area=1,faction=1,raid=1,starter=2,quest=3,boss=4,item=5,stats=6}

-- Everything that matches: {kind=area|quest|boss|item|faction|raid|stats, area, name, ...}.
-- Worked out once per search text; `areas` keeps only results from those dungeons.
local cached={}
local Compute
function A.SearchResults(search,areas)
    if not search or search=="" then return {} end
    if areas then return Compute(search,areas) end
    if cached.text~=search then cached.text=search cached.list=Compute(search) end
    return cached.list
end
-- Called when the search box is emptied: the lower-case copies are only needed while searching.
function A.ClearSearchCache() cached.text=nil wipe(Lower) end

Compute=function(search,areas)
    local list,seen={},{}
    if not search or search=="" then return list end
    english=A.IsEnglishClient()
    local faction=UnitFactionGroup("player")
    local function Add(entry,key)
        key=entry.kind..":"..(entry.area and entry.area.id or entry.faction and entry.faction.id or "")..":"..key
        if seen[key] then return end
        seen[key]=true
        entry.rank=RANK[entry.starts and "starter" or entry.kind]
        list[#list+1]=entry
    end
    for _,area in ipairs(areas or A.data.areas) do
        local allowed=area.kind~="outdoor" or not area.faction or area.faction=="Both" or area.faction==faction
        if allowed then
            local areaName=A.AreaName(area)
            if Has(area.name,search) or Has(areaName,search) then Add({kind="area",area=area,name=areaName},area.id) end
            for _,entry in ipairs(A.QuestStarters(area)) do
                if ItemHit(entry.item,search) then
                    Add({kind="item",area=area,item=entry.item,name=ClientName(entry.item) or entry.item.name,quest=entry.quest,boss=entry.boss,starts=true},tostring(entry.item.id or entry.item.name))
                end
            end
            for _,q in ipairs(area.quests or {}) do
                if A.Eligible(q) and not q.inlineOnly then
                    local function Step(step,part)
                        local name=step.name and A.QuestName(step)
                        if name and (Has(step.name,search) or Has(name,search)) then
                            Add({kind="quest",area=area,quest=q,step=step,part=part,name=name},tostring(step.id or step.name))
                        end
                        for _,reward in ipairs(step.rewards or {}) do
                            if ItemHit(reward,search) then
                                Add({kind="item",area=area,item=reward,name=ClientName(reward) or reward.name,quest=q,step=step,reward=true},tostring(reward.id or reward.name).."@q"..tostring(step.id))
                            end
                        end
                    end
                    Step(q)
                    for _,step in ipairs(q.prequests or {}) do Step(step,true) end
                    for _,follow in ipairs(q.followups or {}) do Step(follow,true) end
                end
            end
            for _,boss in ipairs(area.bosses or {}) do
                local bossName=A.BossName and A.BossName(boss) or boss.name
                if Has(boss.name,search) or Has(bossName,search) then Add({kind="boss",area=area,boss=boss,name=bossName},tostring(boss.id)) end
                for _,item in ipairs(boss.loot or {}) do
                    if ItemHit(item,search) then
                        Add({kind="item",area=area,item=item,name=ClientName(item) or item.name,boss=boss},tostring(item.id or item.name).."@b"..tostring(boss.id))
                    end
                end
            end
            -- Trash drops open the dungeon's Trash entry.
            local trash={id="trash",name=L["Trash"],loot=area.trashLoot}
            for _,item in ipairs(area.trashLoot or {}) do
                if ItemHit(item,search) then
                    Add({kind="item",area=area,item=item,name=ClientName(item) or item.name,boss=trash},tostring(item.id or item.name).."@trash")
                end
            end
        end
    end
    -- Everything that is not a dungeon: factions and their rewards, raids, your dungeon stats.
    if not areas then
        for _,faction in ipairs(A.VisibleFactions and A.VisibleFactions() or {}) do
            local name=A.FactionName(faction)
            if Has(name,search) or Has(faction.name,search) then Add({kind="faction",faction=faction,name=name},"") end
            for reaction,items in pairs(faction.rewards or {}) do
                for _,item in ipairs(items) do
                    if ItemHit(item,search) then
                        Add({kind="item",faction=faction,reaction=reaction,item=item,name=ClientName(item) or item.name},tostring(item.id))
                    end
                end
            end
        end
        -- Tier set pieces: point at the token they come from, and the boss that drops it.
        if A.TIER_SETS then
            local slotWord={}
            for word,slot in pairs(A.TIER_TOKEN_SLOTS) do slotWord[slot]=word end
            for _,set in ipairs(A.TIER_SETS) do
                for slot,piece in pairs(set.pieces) do
                    local item={id=piece[1],name=piece[2],quality=4}
                    if ItemHit(item,search) then
                        local group
                        for g,classes in pairs(A.TIER_TOKEN_GROUPS) do for _,c in ipairs(classes) do if c==set.cls then group=g end end end
                        local tokenName="Corrupted "..slotWord[slot].." of the "..(group or "")
                        local entry={kind="item",tier=true,item=item,name=ClientName(item) or item.name,tokenName=tokenName,cls=set.cls}
                        for _,raid in ipairs(A.data.raids or {}) do
                            for index,boss in ipairs(raid.bosses or {}) do
                                for _,loot in ipairs(boss.loot or {}) do
                                    if loot.name==tokenName and not entry.raid then
                                        entry.raid,entry.boss,entry.bossIndex,entry.token=raid,boss,index,loot
                                    end
                                end
                            end
                        end
                        Add(entry,tostring(piece[1]).."@tier")
                    end
                end
            end
        end
        for _,raid in ipairs(A.data.raids or {}) do
            local name=A.RaidName and A.RaidName(raid) or raid.name
            if Has(name,search) or Has(raid.name,search) then Add({kind="raid",raid=raid,name=name},raid.id) end
            -- Raid loot opens the raid's Loot tab on that boss.
            for index,boss in ipairs(raid.bosses or {}) do
                for _,item in ipairs(boss.loot or {}) do
                    if ItemHit(item,search) then
                        Add({kind="item",raid=raid,item=item,boss=boss,bossIndex=index,name=ClientName(item) or item.name},tostring(item.id or item.name).."@r"..raid.id..index)
                    end
                end
            end
        end
        local summary=A.StatsSummaryFor and select(2,pcall(A.StatsSummaryFor,nil))
        if type(summary)=="table" and type(summary.areas)=="table" then
            for key,stat in pairs(summary.areas) do
                local name=A.StatsAreaName(stat.key or key,stat.run)
                if (stat.runs or 0)>0 and Has(name,search) then Add({kind="stats",statsKey=stat.key or key,runs=stat.runs,name=name},tostring(stat.key or key)) end
            end
        end
    end
    for i,entry in ipairs(list) do entry.index=i end
    table.sort(list,function(a,b)
        if a.rank~=b.rank then return a.rank<b.rank end
        return a.index<b.index
    end)
    return list
end

local function BossLabel(boss)
    if boss.trash then return L["Trash"] end
    return A.BossName and A.BossName(boss) or boss.name
end

-- One line on where the result comes from, names coloured like the guide text.
local function Where(entry)
    if entry.area then return A.AreaName(entry.area) end
    if entry.raid and entry.kind=="item" then return A.RaidName(entry.raid) end
    if entry.tier then return L["Tier set"] end
    if entry.faction then return L["Reputation"] end
    if entry.kind=="raid" then return L["Raids"] end
    if entry.kind=="stats" then return L["Stats"] end
    return ""
end

local function Source(entry)
    if entry.kind=="faction" then
        local count=A.FactionRewardCount(entry.faction)
        return A.FactionStandingText(A.FactionStanding(entry.faction.id))..(count>0 and ("  ·  "..L["%d rewards"]:format(count)) or "")
    end
    if entry.kind=="item" and entry.faction then
        local r,g,b=A.StandingColor(entry.reaction)
        return L["Reputation reward: %s"]:format("|cffffd27a"..A.FactionName(entry.faction).."|r")..(" · |cff%02x%02x%02x"):format(r*255,g*255,b*255)..A.StandingLabel(entry.reaction).."|r"
    end
    if entry.kind=="raid" then return L["%d players"]:format(entry.raid.size) end
    if entry.kind=="stats" then return L["Your dungeon stats"].." · "..L["%d runs"]:format(entry.runs) end
    if entry.kind=="area" then return A.ZoneLine and A.ZoneLine(entry.area) or entry.area.zone or "" end
    if entry.kind=="boss" then
        local level=A.BossLevel and A.BossLevel(entry.boss)
        return L["Boss"]..(level and (" · "..L["lv. %s"]:format(level)) or "")
    end
    if entry.kind=="quest" then
        if entry.part then return L["Quest"].." · "..L["part of %s"]:format("|cffffd27a"..A.QuestName(entry.quest).."|r") end
        local giver=entry.quest.giver and entry.quest.giver~="" and entry.quest.giver
        return L["Quest"]..(giver and (" · |cff7fe07f"..A.GiverLine(giver).."|r") or "")
    end
    if entry.starts then
        local text=L["Starts the quest %s"]:format("|cffffd27a"..A.QuestName(entry.quest).."|r")
        if entry.boss then text=text.." · "..L["drops from %s"]:format("|cffff8a3d"..BossLabel(entry.boss).."|r") end
        return text
    end
    if entry.tier then
        local token=entry.token and ClientName(entry.token) or entry.tokenName
        local text=L["Tier piece from %s"]:format("|cffa335ee"..token.."|r")
        if entry.boss then text=text.." · "..L["drops from %s"]:format("|cffff8a3d"..BossLabel(entry.boss).."|r") end
        return text
    end
    if entry.reward then return L["Quest reward: %s"]:format("|cffffd27a"..A.QuestName(entry.step or entry.quest).."|r") end
    return L["Drops from %s"]:format("|cffff8a3d"..BossLabel(entry.boss).."|r")
end
A.SearchSource=Source

local function SetEntryIcon(texture,entry)
    texture:SetTexCoord(0,1,0,1)
    texture:SetVertexColor(1,1,1,1)
    if entry.kind=="item" then
        local item=entry.item
        local icon=item.id and ((C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(item.id)) or (GetItemIcon and GetItemIcon(item.id)))
        if not icon or icon==134400 then
            local file=item.icon
            if type(file)=="string" and file~="" and not file:find("[\\/]") then file="Interface\\Icons\\"..file end
            icon=file
        end
        texture:SetTexture(icon or 134400)
        texture:SetTexCoord(0.07,0.93,0.07,0.93)
    elseif entry.kind=="quest" then
        A.SetAtlasOr(texture,"QuestNormal","Interface\\GossipFrame\\AvailableQuestIcon")
    elseif entry.kind=="boss" then
        local boss=entry.boss
        if not (A.BossDisplayID(boss) and SetPortraitTextureFromCreatureDisplayID and pcall(SetPortraitTextureFromCreatureDisplayID,texture,A.BossDisplayID(boss))) then
            texture:SetTexture("Interface\\Icons\\INV_Misc_Bone_HumanSkull_01")
        end
    elseif entry.kind=="faction" then
        texture:SetTexture(A.FactionCrest(entry.faction))
        texture:SetTexCoord(0.07,0.93,0.07,0.93)
    elseif entry.kind=="raid" then
        A.SetAtlasOr(texture,"Raid","Interface\\Icons\\INV_Misc_Head_Dragon_Black")
    elseif entry.kind=="stats" then
        texture:SetTexture("Interface\\Icons\\INV_Misc_PocketWatch_01")
        texture:SetTexCoord(0.07,0.93,0.07,0.93)
    else
        A.SetAtlasOr(texture,entry.area.kind=="outdoor" and "FlightPath" or "Dungeon","Interface\\Icons\\INV_Misc_Map_01")
    end
end

local function NameColor(entry)
    if entry.kind=="item" then
        local rgb=A.qualityColors[Quality(entry.item)+1] or A.qualityColors[2]
        return rgb[1],rgb[2],rgb[3]
    end
    if entry.kind=="boss" then return 1,0.54,0.24 end
    return 1,0.82,0
end

-- Opening a result ------------------------------------------------------------------------
local function ScrollToFound()
    local detail=A.frame.detailChild
    local top=detail:GetTop()
    for _,child in ipairs(detail.children or {}) do
        if child.found and child.found:IsShown() and top and child:GetTop() then
            A.frame.detailScroll:SetVerticalScroll(math.max(0,top-child:GetTop()-30))
            if A.frame.detailScroll.SyncScrollBar then A.frame.detailScroll:SyncScrollBar() end
            return
        end
    end
end

function A.OpenSearchResult(entry)
    local f=A.frame
    if A.HideSearchPreview then A.HideSearchPreview() end
    if f.searchBox then f.searchBox:ClearFocus() end
    if entry.faction then
        A.searchItem=entry.item and entry.item.id or nil
        A.OpenFaction(entry.faction)
        return
    end
    if entry.tier and not entry.raid then return end
    if entry.raid then
        if f.section~="raids" then f:ShowSection("raids") end
        A.db.raidSelected=entry.raid.id
        A.raidMode="guide"
        f.raidsPage.detailOpen=true
        if entry.kind=="item" then
            -- Open the Loot tab on the boss that drops it.
            f.raidsPage.viewRaid=entry.raid.id
            f.raidsPage.bossIndex=entry.bossIndex or 1
            A.raidView="bosses"
            -- A tier piece: light up its token, and make sure no filter hides it.
            local shown=entry.token or entry.item
            A.searchItem=shown.id or shown.name
            local visible=false
            for _,item in ipairs(A.FilterLoot(A.RaidLoot(entry.raid,entry.boss or {}))) do if item==shown or item.id==shown.id then visible=true end end
            if not visible then A.db.lootCategory=nil A.db.classLootOnly=nil A.db.lootRole=nil A.db.lootSub=nil end
        end
        A.RefreshRaids()
        return
    end
    if entry.kind=="stats" then
        if f.section~="stats" then f:ShowSection("stats") end
        f.statsPage.selected=entry.statsKey
        f.statsPage.selectedRun=nil
        A.db.statsTab=nil
        A.RefreshStats()
        return
    end
    local area=entry.area
    local section=A.SectionForArea(area)
    if f.section~=section then f:ShowSection(section) end
    A.searchItem=nil
    if not f.pageOpen or A.selected~=area.id then A.SelectArea(area) end
    if entry.kind=="area" then return end
    if entry.kind=="quest" or entry.starts or entry.reward then
        A.OpenQuest(area,entry.quest)
    elseif entry.kind=="boss" then
        A.OpenBoss(area,entry.boss.id)
    else
        local visible=false
        for _,item in ipairs(A.FilterLoot(entry.boss.loot)) do if item==entry.item then visible=true end end
        if not visible then A.db.lootCategory=nil A.db.classLootOnly=nil A.db.lootRole=nil A.db.lootSub=nil end
        A.searchItem=entry.item.id or entry.item.name
        A.OpenBoss(area,entry.boss.id)
        ScrollToFound()
    end
end

-- Preview under the search box ------------------------------------------------------------
local function CreatePreviewRow(parent)
    local row=CreateFrame("Button",nil,parent)
    row:SetHeight(30)
    row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight","ADD")
    row.icon=row:CreateTexture(nil,"ARTWORK")
    row.icon:SetSize(22,22)
    row.icon:SetPoint("LEFT",row,"LEFT",6,0)
    row.mark=row:CreateTexture(nil,"OVERLAY")
    row.mark:SetSize(12,12)
    row.mark:SetPoint("TOPRIGHT",row.icon,"TOPRIGHT",3,3)
    A.SetAtlasOr(row.mark,"QuestNormal","Interface\\GossipFrame\\AvailableQuestIcon")
    row.label=row:CreateFontString(nil,"OVERLAY","GameFontHighlight")
    row.label:SetPoint("TOPLEFT",row,"TOPLEFT",34,-3)
    row.label:SetPoint("RIGHT",row,"RIGHT",-6,0)
    row.label:SetJustifyH("LEFT")
    row.label:SetWordWrap(false)
    row.where=row:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    row.where:SetPoint("TOPLEFT",row.label,"BOTTOMLEFT",0,-1)
    row.where:SetPoint("RIGHT",row,"RIGHT",-6,0)
    row.where:SetJustifyH("LEFT")
    row.where:SetWordWrap(false)
    row.where:SetTextColor(0.85,0.78,0.65)
    return row
end

local function CreatePreview(f)
    local box=f.searchBox
    local preview=CreateFrame("Frame",nil,f,BackdropTemplateMixin and "BackdropTemplate" or nil)
    A.StylePanel(preview)
    preview:SetFrameStrata("FULLSCREEN_DIALOG")
    preview:SetPoint("TOPLEFT",box,"BOTTOMLEFT",-8,2)
    preview:SetWidth(270)
    preview:EnableMouse(true)
    preview:Hide()
    preview.rows={}
    for i=1,PREVIEW_ROWS do
        local row=CreatePreviewRow(preview)
        row:SetPoint("TOPLEFT",preview,"TOPLEFT",5,-5-(i-1)*30)
        row:SetPoint("RIGHT",preview,"RIGHT",-5,0)
        row:SetScript("OnClick",function(self) if self.entry then A.OpenSearchResult(self.entry) end end)
        preview.rows[i]=row
    end
    local all=CreateFrame("Button",nil,preview)
    all:SetHeight(24)
    all:SetPoint("LEFT",preview,"LEFT",5,0)
    all:SetPoint("RIGHT",preview,"RIGHT",-5,0)
    all:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight","ADD")
    all.label=all:CreateFontString(nil,"OVERLAY","GameFontNormal")
    all.label:SetPoint("CENTER")
    all:SetScript("OnClick",function()
        A.HideSearchPreview()
        box:ClearFocus()
        if f.pageOpen then f:ShowHome(true) end
    end)
    preview.all=all
    f.searchPreview=preview
    return preview
end

function A.HideSearchPreview()
    local preview=A.frame and A.frame.searchPreview
    if preview then preview:Hide() end
end

function A.UpdateSearchPreview()
    local f=A.frame
    if not f or not f.searchBox then return end
    local preview=f.searchPreview or CreatePreview(f)
    local search=A.searchText
    if not search or #search<2 or not f.searchBox:HasFocus() then preview:Hide() return end
    local results=A.SearchResults(search)
    local shown=math.min(PREVIEW_ROWS,#results)
    for i,row in ipairs(preview.rows) do
        local entry=results[i]
        row.entry=entry
        row:SetShown(entry~=nil)
        if entry then
            SetEntryIcon(row.icon,entry)
            row.mark:SetShown(entry.starts==true)
            row.label:SetText(entry.name)
            row.label:SetTextColor(NameColor(entry))
            row.where:SetText(Where(entry))
        end
    end
    local all=preview.all
    all:ClearAllPoints()
    all:SetPoint("TOPLEFT",preview,"TOPLEFT",5,-5-shown*30-2)
    all:SetPoint("RIGHT",preview,"RIGHT",-5,0)
    all.label:SetText(#results==0 and L["Nothing matches your search."] or L["Show all %d results"]:format(#results))
    all:SetEnabled(#results>0)
    preview:SetHeight(10+shown*30+28)
    preview:Show()
end

-- Full results below the cards on the home page ---------------------------------------------
local function CreateResultRow(parent)
    local row=CreateFrame("Button",nil,parent)
    row:SetHeight(40)
    row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight","ADD")
    row.iconTex=row:CreateTexture(nil,"ARTWORK")
    row.iconTex:SetSize(30,30)
    row.iconTex:SetPoint("LEFT",row,"LEFT",5,0)
    row.label=row:CreateFontString(nil,"OVERLAY","GameFontNormal")
    row.label:SetPoint("TOPLEFT",row,"TOPLEFT",46,-4)
    row.label:SetJustifyH("LEFT")
    row.label:SetWordWrap(false)
    row.sub=row:CreateFontString(nil,"OVERLAY","GameFontHighlight")
    row.sub:SetPoint("TOPLEFT",row.label,"BOTTOMLEFT",0,-3)
    row.sub:SetJustifyH("LEFT")
    row.sub:SetWordWrap(false)
    row.sub:SetTextColor(0.85,0.78,0.65)
    row.where=row:CreateFontString(nil,"OVERLAY","GameFontNormal")
    row.where:SetPoint("RIGHT",row,"RIGHT",-10,0)
    row.where:SetJustifyH("RIGHT")
    return row
end

local MAX_RESULTS=150

-- Lays the item/quest/boss results out below the cards; returns the new bottom.
function A.PlaceSearchResults(holder,left,width,bottom)
    local list=holder.searchList
    if not list then
        list=CreateFrame("Frame",nil,holder)
        list.title=list:CreateFontString(nil,"OVERLAY",A.FontObject("GameFontNormalLarge2","GameFontNormalLarge"))
        list.title:SetPoint("TOPLEFT",list,"TOPLEFT",4,0)
        holder.searchList=list
    end
    A.WipeChildren(list)
    local entries={}
    -- One letter matches nearly everything: the list starts with the second character
    -- (the dungeon cards above still filter from the first).
    if A.searchText and #A.searchText>=2 then
        -- One search: results from the dungeons shown as cards, then everything that is not a
        -- dungeon (factions and raids have their cards above).
        local shown={}
        for _,card in ipairs(holder.order or {}) do if card.area then shown[card.area]=true end end
        local results=A.SearchResults(A.searchText)
        for _,entry in ipairs(results) do
            if entry.area and shown[entry.area] and entry.kind~="area" then entries[#entries+1]=entry end
        end
        -- Results from dungeons without a card (an item type such as "dagger" matches items in
        -- dungeons whose name does not match) and everything that is not a dungeon.
        for _,entry in ipairs(results) do
            if entry.area and not shown[entry.area] and entry.kind~="area" then entries[#entries+1]=entry end
        end
        for _,entry in ipairs(results) do
            if not entry.area and entry.kind~="faction" and entry.kind~="raid" then entries[#entries+1]=entry end
        end
    end
    if #entries==0 then list:Hide() return bottom end
    list:Show()
    list:ClearAllPoints()
    list:SetPoint("TOPLEFT",holder,"TOPLEFT",left,bottom-6)
    list:SetWidth(width)
    list.title:SetText(L["More results"].."  |cffd9c7a6("..#entries..")|r")
    local y=-30
    for i,entry in ipairs(entries) do
        if i>MAX_RESULTS then
            A.PoolText(list,"GameFontHighlight",8,y-4,width-16,L["%d more – type more of the name to narrow it down."]:format(#entries-MAX_RESULTS))
            y=y-26
            break
        end
        local row=A.Acquire(list,"searchRow",CreateResultRow)
        row:SetPoint("TOPLEFT",list,"TOPLEFT",0,y)
        row:SetWidth(width)
        row.where:SetText(Where(entry))
        local whereWidth=math.min(200,math.ceil(row.where:GetStringWidth())+4)
        row.label:SetWidth(width-60-whereWidth)
        row.sub:SetWidth(width-60-whereWidth)
        row.label:SetText(entry.name)
        row.label:SetTextColor(NameColor(entry))
        row.sub:SetText(Source(entry))
        local function Open() A.OpenSearchResult(entry) end
        if entry.kind=="item" then
            row.iconTex:Hide()
            local reward=entry.item
            local icon=A.RewardIcon(row,4,-4,reward,32)
            icon.nameLabel=nil
            icon:SetScript("OnClick",Open)
            if icon.questMark then icon.questMark:SetShown(entry.starts==true) end
            row:SetScript("OnEnter",function() icon:GetScript("OnEnter")(icon) end)
            row:SetScript("OnLeave",function() icon:GetScript("OnLeave")(icon) end)
        else
            row.iconTex:Show()
            SetEntryIcon(row.iconTex,entry)
        end
        row:SetScript("OnClick",Open)
        y=y-42
    end
    list:SetHeight(-y)
    return bottom-6+y
end
