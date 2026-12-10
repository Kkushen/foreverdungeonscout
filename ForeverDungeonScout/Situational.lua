local _, A = ...
local L = A.L
local SlotOf -- below, next to the page

-- Situational tab: gear that is stronger against one kind of enemy ("+36 Attack Power against
-- Undead"), against certain races, in kinds of land ("tripled in Forest and Grassland areas")
-- or in named zones. The list ships with the addon (SituationalData.lua), like the rest of
-- the guide's data. It is made from the game's own item tooltips with the developer command
-- /fds scanitems, which reads every item once and saves what it found; the shipped file is
-- then rebuilt from that save. Players never wait for anything.

-- Item ids the scan looks at: Classic items, then the Forever additions.
local RANGES={{1,30000},{200000,300000}}
local STEP=0.25        -- seconds between scan steps
local PER_STEP=30      -- tooltips read per step
local INSTANT_PER_STEP=2500 -- item ids checked per step while listing the Forever range
local MAX_TRIES=5      -- a scan asks the server for an item at most this often

-- Creature types: key, label, icon, words (English first; the client's language too).
local TYPES={
    {key="undead",label="Undead",icon="Spell_Shadow_RaiseDead",words={"Undead"}},
    {key="demon",label="Demons",icon="Spell_Shadow_SummonFelHunter",words={"Demon"}},
    {key="beast",label="Beasts",icon="Ability_Hunter_Pet_Wolf",words={"Beast"}},
    {key="dragonkin",label="Dragonkin",icon="INV_Misc_Head_Dragon_01",words={"Dragonkin","Dragon"}},
    {key="elemental",label="Elementals",icon="Spell_Fire_Fire",words={"Elemental"}},
    {key="giant",label="Giants",icon="Ability_Warrior_Revenge",words={"Giant"}},
    {key="humanoid",label="Humanoids",icon="INV_Misc_Head_Human_01",words={"Humanoid"}},
    {key="mechanical",label="Mechanical",icon="INV_Gizmo_02",words={"Mechanical"}},
}
-- The same creature types as the game writes them in other languages.
local LOCAL_WORDS={
    deDE={undead={"Untote"},demon={"Dämon"},beast={"Wildtier"},dragonkin={"Drachkin","Drachen"},elemental={"Elementar"},giant={"Riese"},humanoid={"Humanoid"},mechanical={"Mechanisch"}},
    frFR={undead={"mort-vivant","morts-vivants"},demon={"démon"},beast={"bête"},dragonkin={"draconien","dragon"},elemental={"élémentaire"},giant={"géant"},humanoid={"humanoïde"},mechanical={"machine","mécanique"}},
    esES={undead={"no-muerto","no muerto"},demon={"demonio"},beast={"bestia"},dragonkin={"dragon"},elemental={"elemental"},giant={"gigante"},humanoid={"humanoide"},mechanical={"mecánico"}},
    itIT={undead={"non morti","non morto"},demon={"demoni","demone"},beast={"bestie","bestia"},dragonkin={"draghi","dragon"},elemental={"elementali","elementale"},giant={"giganti","gigante"},humanoid={"umanoidi","umanoide"},mechanical={"meccanic"}},
    ptBR={undead={"morto-vivo","mortos-vivos"},demon={"demônio"},beast={"fera"},dragonkin={"dracônico","dragão"},elemental={"elemental","elementais"},giant={"gigante"},humanoid={"humanoide"},mechanical={"mecânico"}},
    ruRU={undead={"нежит"},demon={"демон"},beast={"животн","звер"},dragonkin={"дракон"},elemental={"элементал"},giant={"великан"},humanoid={"гуманоид"},mechanical={"механизм"}},
    koKR={undead={"언데드"},demon={"악마"},beast={"야수"},dragonkin={"용족"},elemental={"정령"},giant={"거인"},humanoid={"인간형"},mechanical={"기계"}},
    zhCN={undead={"亡灵"},demon={"恶魔"},beast={"野兽"},dragonkin={"龙类"},elemental={"元素"},giant={"巨人"},humanoid={"人型"},mechanical={"机械"}},
    zhTW={undead={"不死"},demon={"惡魔"},beast={"野獸"},dragonkin={"龍類"},elemental={"元素"},giant={"巨人"},humanoid={"人型"},mechanical={"機械"}},
}
LOCAL_WORDS.esMX=LOCAL_WORDS.esES
-- English lines must also say how the bonus applies, so names such as "Beast Lore" or
-- "Elemental Sharpening Stone" do not count.
local ENGLISH_CONTEXT={"against","fighting","damage to","damage done to","slay","bane","targets","to ","vs"}

local function Plain(value)
    if A.PlainText then return A.PlainText(value) end
    return type(value)=="string" and value or nil
end
local function Strip(text) return (text:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r",""):gsub("|T.-|t",""):gsub("^%s+",""):gsub("%s+$","")) end

-- Where the other situational items come from. Quest names and zones from
-- forever.warcraftdb.com (item "reward-from" tab) unless noted.
local EXTRA_SOURCES={
    [10659]="Quest: Heroes of Old · Blasted Lands",
    [10696]="Quest: Enchanted Azsharite Fel Weaponry · Stranglethorn Vale",
    [10697]="Quest: Enchanted Azsharite Fel Weaponry · Stranglethorn Vale",
    [10698]="Quest: Enchanted Azsharite Fel Weaponry · Stranglethorn Vale",
    [19120]="Quest: Job Opening: Guard Captain of Revantusk Village · The Hinterlands",
    [11906]="Quest: The Mighty U'cha · Un'Goro Crater",
    [11907]="Quest: The Mighty U'cha · Un'Goro Crater",
    [15782]="Quest: Shy-Rotam · Winterspring",
    [15783]="Quest: Shy-Rotam · Winterspring",
    [270225]="Quest: Job Opening: Guard Captain of Revantusk Village · The Hinterlands",
    [270226]="Quest: Message in a Bottle · Stranglethorn Vale",
    [275296]="Quest: Deeproar Down · Mount Hyjal",
    [275700]="Quest: Drum Up Trouble · Mount Hyjal",
    [275742]="Quest: Flags of Our Forebears · Mount Hyjal",
    [276338]="Quest: Kits and Cats · Mount Hyjal",
    [23206]="Quest: The Fall of Kel'Thuzad · Naxxramas",
    [23207]="Quest: The Fall of Kel'Thuzad · Naxxramas",
    [19287]="Darkmoon Faire: Warlords Deck",
    [18465]="Dire Maul: class book quest (Shen'dralar)",
    [18473]="Dire Maul: class book quest (Shen'dralar)",
    [18715]="Hunter quest: The Ancient Leaf (Molten Core)",
    [23078]="Argent Dawn, Light's Hope Chapel: Necrotic Rune quests",
    [23081]="Argent Dawn, Light's Hope Chapel: Necrotic Rune quests",
    [23082]="Argent Dawn, Light's Hope Chapel: Necrotic Rune quests",
    [23084]="Argent Dawn, Light's Hope Chapel: Necrotic Rune quests",
    [14557]="World drop",
    [13044]="World drop",
    [13246]="Quest: The Argent Hold · Light's Hope Chapel (after Above and Beyond, Stratholme)",
    [13249]="Quest: The Argent Hold · Light's Hope Chapel (after Above and Beyond, Stratholme)",
    -- Summoned with the Brazier of Beckoning (wowtbc.gg Forever loot tables).
    [22322]={text="Drops from Mor Grayhoof (summoned) · Lower Blackrock Spire",area="lbrs"},
    [22336]={text="Drops from Lord Valthalak (summoned) · Upper Blackrock Spire",area="ubrs"},
    -- Defias Enforcer's Garb: The Questioner (bound) or the trash (BoE), warcraft.wiki.gg.
    [287019]={text="Defias Enforcer's Garb · The Questioner or trash · Alcaz Prison",area="new-6",boss=256236},
    [287020]={text="Defias Enforcer's Garb · The Questioner or trash · Alcaz Prison",area="new-6",boss=256236},
    [287021]={text="Defias Enforcer's Garb · The Questioner or trash · Alcaz Prison",area="new-6",boss=256236},
    [276403]="Stratholme",
    [286613]="Un'Goro Crater (King Mosh)",
}
-- Crafted situational items: profession and the recipe that teaches them (warcraftdb spell
-- "taught-by" tab). Where the guide knows where the recipe drops, that becomes the source.
local CRAFTED={
    [249470]={profession="Enchanting",recipe=249520,name="Formula: Molten Heart of the Mountain"},
    [260821]={profession="Engineering",recipe=264231,name="Schematic: EZ and SAF Field Transporter: Mt. Hyjal"},
    [273889]={profession="Leatherworking",recipe=273957,name="Pattern: Grovekeeper Mitts"},
    [273890]={profession="Leatherworking",recipe=273958,name="Pattern: Grovekeeper Mantle"},
    [273891]={profession="Leatherworking",recipe=273959,name="Pattern: Grovekeeper Sandals"},
}
-- Items the scan missed (no required level on the item, or no server answer in time).
local EXTRA_ITEMS={
    [19812]="undead||||Increases damage done to Undead by magical spells and effects by up to 46.",
    [22268]="dragonkin||||Chance on harmful spellcast to increase your spell damage and healing by up to 35 for 10 sec. This spell damage increase is doubled against Dragonkin.",
}
-- Items in the game files that nobody can get (old versions marked DEP).
local NOT_OBTAINABLE={[20487]=true}

-- Where the guide knows an item from: id -> list of {text, area, boss}.
local sources
local function AddSource(id,text,area,boss)
    if type(id)~="number" then return end
    sources[id]=sources[id] or {}
    local list=sources[id]
    for _,s in ipairs(list) do if s.text==text then return end end
    list[#list+1]={text=text,area=area,boss=boss}
end
local function BuildSources()
    sources={}
    for _,area in ipairs(A.data.areas or {}) do
        local name=A.AreaName and A.AreaName(area) or area.name
        for _,boss in ipairs(area.bosses or {}) do
            local bossName=(boss.name:match("^(.-)%s*·") or boss.name)
            for _,item in ipairs(boss.loot or {}) do AddSource(item.id,L["Drops from %s"]:format(bossName).." · "..name,area,boss.id) end
        end
        for _,item in ipairs(area.trashLoot or {}) do AddSource(item.id,L["Trash"].." · "..name,area,"trash") end
        local function Quest(q)
            for _,item in ipairs(q.rewards or {}) do AddSource(item.id,L["Quest reward: %s"]:format(q.name:match("^(.-)%s*·") or q.name).." · "..name,area) end
        end
        for _,q in ipairs(area.quests or {}) do
            Quest(q)
            for _,s in ipairs(q.prequests or {}) do Quest(s) end
            for _,s in ipairs(q.followups or {}) do Quest(s) end
        end
    end
    for _,raid in ipairs(A.data.raids or {}) do
        for _,boss in ipairs(raid.bosses or {}) do
            for _,item in ipairs(boss.loot or {}) do AddSource(item.id,L["Drops from %s"]:format(boss.trash and L["Trash"] or boss.name).." · "..(raid.name or ""),nil,nil) end
        end
    end
    for _,faction in ipairs(A.factions or {}) do
        for reaction,items in pairs(faction.rewards or {}) do
            for _,item in ipairs(items) do AddSource(item.id,L["Reputation reward: %s"]:format(faction.name).." · "..A.StandingLabel(reaction)) end
        end
    end
    for _,set in ipairs(A.pvpSets or {}) do
        for _,id in ipairs(set.blue) do AddSource(id,L["PvP"].." · "..L["Honor"]) end
        for _,id in ipairs(set.epic) do AddSource(id,L["PvP"].." · "..L["Emboldened Seals"]) end
    end
    for _,w in ipairs(A.pvpWeapons or {}) do AddSource(w.id,L["PvP"].." · "..L["Rank %d"]:format(14)) end
    for _,row in ipairs(A.pvpRankItems or {}) do
        AddSource(row[2],L["PvP"].." · "..L["Rank %d"]:format(row[1])) AddSource(row[3],L["PvP"].." · "..L["Rank %d"]:format(row[1]))
    end
    for _,row in ipairs(A.realsItems or {}) do AddSource(row[1],L["Reals vendor"]) end
    -- Sources the guide's own data does not cover (open-world quests, crafting, raids,
    -- named rares), looked up per item.
    local areaByID={}
    for _,area in ipairs(A.data.areas or {}) do areaByID[area.id]=area end
    for id,entry in pairs(EXTRA_SOURCES) do
        if type(entry)=="table" then
            local area=areaByID[entry.area]
            AddSource(id,entry.text,area,area and entry.boss)
        else
            AddSource(id,entry)
        end
    end
    -- Crafted items: the profession, then where the recipe comes from when the guide knows.
    for id,c in pairs(CRAFTED) do
        local profession=L[c.profession]
        local recipeSources=sources[c.recipe]
        if recipeSources then
            for _,src in ipairs(recipeSources) do
                AddSource(id,L["Crafted: %s"]:format(profession).." · "..L["recipe: %s"]:format(src.text),src.area,src.boss)
            end
        else
            AddSource(id,L["Crafted: %s"]:format(profession))
        end
    end
end

-- Zone and dungeon names the game uses, longest first ("Hyjal Summit" before "Hyjal").
local zoneNames
local function BuildZones()
    zoneNames={}
    local seen={}
    local function Add(name)
        name=Plain(name)
        if name and #name>=4 and not seen[name] then seen[name]=true zoneNames[#zoneNames+1]=name end
    end
    if C_Map and C_Map.GetMapInfo then
        for id=1,3200 do
            local ok,info=pcall(C_Map.GetMapInfo,id)
            if ok and info and info.name and (info.mapType==3 or info.mapType==4) then Add(info.name) end
        end
    end
    for _,area in ipairs(A.data.areas or {}) do Add(area.name) Add(A.AreaName and A.AreaName(area)) end
    for _,raid in ipairs(A.data.raids or {}) do Add(raid.name) end
    table.sort(zoneNames,function(a,b) return #a>#b end)
end

-- Lines that describe an effect: Equip:/Use:/Chance on hit:, set bonuses, or green text.
local TRIGGERS
local function IsEffectLine(line,text)
    if not TRIGGERS then
        TRIGGERS={}
        for _,key in ipairs({"ITEM_SPELL_TRIGGER_ONEQUIP","ITEM_SPELL_TRIGGER_ONUSE","ITEM_SPELL_TRIGGER_ONPROC"}) do
            local value=_G[key] if type(value)=="string" and value~="" then TRIGGERS[#TRIGGERS+1]=value end
        end
        for _,value in ipairs({"Equip:","Use:","Chance on hit:"}) do TRIGGERS[#TRIGGERS+1]=value end
    end
    for _,trigger in ipairs(TRIGGERS) do if text:sub(1,#trigger)==trigger then return true end end
    if text:match("^%(%d+%)") then return true end -- set bonus "(4) Set: ..."
    local c=line.leftColor
    if type(c)=="table" and type(c.g)=="number" and c.g>0.9 and (c.r or 1)<0.3 and (c.b or 1)<0.3 then return true end
    return false
end

-- Kinds of places. Forever writes area bonuses by the kind of land ("doubled in Forest and
-- Grassland areas", "in Haunted areas", "doubled in swamps"), not by zone.
local AREAS={
    {key="forest",label="Forest and Grassland",icon="Spell_Nature_HealingTouch",words={"forest and grassland","grassland area","forest area","in forests"}},
    {key="swamp",label="Marsh and Swamp",icon="INV_Misc_Herb_09",words={"marsh and swamp","swamp area","marsh area","in swamps","in marshes"}},
    {key="wasteland",label="Wasteland",icon="Spell_Shadow_DeathPact",words={"wasteland"}},
    {key="haunted",label="Haunted",icon="Spell_Shadow_Haunting",words={"haunted"}},
    {key="mountain",label="Mountainous",icon="INV_Stone_15",words={"mountainous","mountain area","in mountains"}},
    {key="snowy",label="Snowy",icon="Spell_Frost_FrostShock",words={"snowy","snow area"}},
    {key="desert",label="Desert",icon="INV_Misc_Dust_02",words={"desert area","in deserts"}},
    {key="city",label="Strongholds and Cities",icon="INV_Misc_Bag_09",words={"stronghold","cities","city area"}},
    {key="cavern",label="Caverns and Underground",icon="INV_Pick_02",words={"cavernous","underground","cavern area","in caves"}},
    {key="volcanic",label="Volcanic",icon="Spell_Fire_Volcano",words={"volcanic"}},
}
-- Enemy races some items name ("doubled against Orcs and Ogres"). English only; other
-- clients find these under Humanoids when the line names the type.
local RACES={"Orc","Ogre","Troll","Dwarf","Dwarves","Gnome","Human","Elf","Elves","Gnoll","Murloc","Naga","Kobold","Centaur","Quilboar","Harpy","Harpies","Satyr","Furbolg","Tauren","Trogg","Dragonspawn","Whelp","Spider"}

local PARSER=3 -- bump when what Parse finds changes, so saved results are read again

local function Parse(lines)
    local found
    local function Found() found=found or {types={},zones={},areas={},races={},lines={}} return found end
    local english=A.ClientLocale()=="enUS"
    local localWords=LOCAL_WORDS[A.ClientLocale()]
    for i=2,#lines do
        local line=lines[i]
        local text=Plain(line.leftText)
        if text and text~="" then
            text=Strip(text)
            if IsEffectLine(line,text) then
                local lower=text:lower()
                local hit=false
                local context=false
                for _,word in ipairs(ENGLISH_CONTEXT) do if lower:find(word,1,true) then context=true break end end
                for _,t in ipairs(TYPES) do
                    local match=false
                    if context then for _,word in ipairs(t.words) do if text:find(word,1,true) then match=true end end end
                    if not match and not english and localWords and localWords[t.key] then
                        for _,word in ipairs(localWords[t.key]) do if lower:find(word:lower(),1,true) then match=true end end
                    end
                    if match then Found().types[t.key]=true hit=true end
                end
                if context then
                    for _,race in ipairs(RACES) do
                        -- The whole word, or its plural: "Human" must not match "Humanoids".
                        if text:find("%f[%a]"..race.."%f[%A]") or text:find("%f[%a]"..race.."s%f[%A]") then
                            local key=race=="Dwarves" and "Dwarf" or race=="Elves" and "Elf" or race=="Harpies" and "Harpy" or race
                            Found().races[key]=true hit=true
                        end
                    end
                end
                for _,a in ipairs(AREAS) do
                    for _,word in ipairs(a.words) do
                        if lower:find(word,1,true) then Found().areas[a.key]=true hit=true break end
                    end
                end
                for _,zone in ipairs(zoneNames) do
                    if text:find(zone,1,true) then Found().zones[zone]=true hit=true end
                end
                if hit then found.lines[#found.lines+1]=text end
            end
        end
    end
    return found
end

-- Saved results, for the account and this game build.
local function Store()
    local account=FiveeverDungeonGuideDB and FiveeverDungeonGuideDB.account
    if not account then return nil end
    local build=GetBuildInfo and select(2,GetBuildInfo()) or "?"
    local store=account.situational
    if type(store)~="table" or store.build~=build or store.locale~=A.ClientLocale() or store.parser~=PARSER then
        store={build=build,locale=A.ClientLocale(),parser=PARSER,items={},checked={}}
        account.situational=store
    end
    return store
end

-- Scanner ------------------------------------------------------------------------------------
-- Items the client has not loaded yet are asked for (at most WAITING at a time). The game
-- answers with GET_ITEM_INFO_RECEIVED; the item is read right then. No answer within
-- RETRY_AFTER seconds: asked again, up to MAX_TRIES times.
-- Only gear for level MIN_LEVEL and up is read; lower items are skipped once their level is known.
local MIN_LEVEL=45
local WAITING=200
local RETRY_AFTER=4
local queue,queueAt,queueLen,tries,listing,ticker
local waiting,waitingCount,arrived
local nextReport=500
local scanState={total=0,done=0,finished=false,skipped=0}
A.situationalScan=scanState

local function Equippable(id)
    local instant=C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
    if not instant then return false end
    local ok,itemID,_,_,equipLoc,_,classID=pcall(instant,id)
    if not ok or not itemID then return false end
    return (equipLoc and equipLoc~="" and equipLoc~="INVTYPE_NON_EQUIP_IGNORE") or classID==2 or classID==4
end

local function Push(id) queueLen=queueLen+1 queue[queueLen]=id end
local function Enqueue(id,store)
    if store.checked[id] or tries[id] then return end
    tries[id]=0
    Push(id)
    scanState.total=scanState.total+1
end

local RefreshSoon
local function Now() return GetTime and GetTime() or 0 end
local function Done()
    scanState.done=scanState.done+1
    if scanState.done>=nextReport then
        nextReport=nextReport+500
        A.Say(("Item scan: %d of %d done."):format(scanState.done,scanState.total))
    end
end
local function Wait(id)
    tries[id]=(tries[id] or 0)+1
    if tries[id]>MAX_TRIES then Done() return end
    if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID,id) end
    if not waiting[id] then waitingCount=waitingCount+1 end
    waiting[id]=Now()+RETRY_AFTER
end
local function ScanOne(id,store)
    local name,_,_,itemLevel,minLevel=A.ItemInfo(id)
    if not name then Wait(id) return end
    -- Low-level gear is left out.
    local level=(type(minLevel)=="number" and minLevel>0) and minLevel or (type(itemLevel)=="number" and itemLevel or 0)
    if level<MIN_LEVEL then store.checked[id]=true scanState.skipped=scanState.skipped+1 Done() return end
    local ok,data=pcall(C_TooltipInfo.GetItemByID,id)
    local usable=ok and type(data)=="table" and type(data.lines)=="table" and #data.lines>=2
    if usable then
        -- A hidden ("secret") line means the game is not telling right now: ask again later.
        for _,line in ipairs(data.lines) do if line.leftText~=nil and not Plain(line.leftText) then usable=false break end end
    end
    if not usable then Wait(id) return end
    local found=Parse(data.lines)
    store.checked[id]=true
    if found then store.items[id]=found RefreshSoon() end
    Done()
end

local function Busy()
    if InCombatLockdown and InCombatLockdown() then return true end
    if IsInInstance and IsInInstance() then return true end
    return false
end

local function Step()
    local store=Store()
    if not store or Busy() then return end
    if listing then
        -- First the id ranges: which ids are equipment at all (cheap, no server).
        local range=RANGES[listing.range]
        local last=math.min(range[2],listing.id+INSTANT_PER_STEP-1)
        for id=listing.id,last do if Equippable(id) then Enqueue(id,store) end end
        if last<range[2] then listing.id=last+1
        elseif RANGES[listing.range+1] then listing={range=listing.range+1,id=RANGES[listing.range+1][1]}
        else listing=nil A.Say(("Item scan: %d pieces of equipment to look at (level %d and up are read)."):format(scanState.total,MIN_LEVEL)) end
        return
    end
    -- Items the server answered for, then items that waited too long (asked again).
    for id in pairs(arrived) do
        arrived[id]=nil
        if waiting[id] then waiting[id]=nil waitingCount=waitingCount-1 ScanOne(id,store) end
    end
    local now=Now()
    for id,deadline in pairs(waiting) do
        if deadline<=now then waiting[id]=nil waitingCount=waitingCount-1 ScanOne(id,store) end
    end
    local n=0
    while n<PER_STEP and queueAt<=queueLen and waitingCount<WAITING do
        local id=queue[queueAt]
        queue[queueAt]=nil
        queueAt=queueAt+1
        ScanOne(id,store)
        n=n+1
    end
    if queueAt>queueLen and waitingCount==0 then
        scanState.finished=true
        if ticker then ticker:Cancel() ticker=nil end
        local found=0 for _ in pairs(store.items) do found=found+1 end
        A.Say(("Item scan done: %d items have a situational effect (%d below level %d skipped). /reload or log out to save."):format(found,scanState.skipped,MIN_LEVEL))
        RefreshSoon()
    end
end

local arrivals=CreateFrame("Frame")
arrivals:SetScript("OnEvent",function(_,_,id) if arrived and type(id)=="number" and waiting and waiting[id] then arrived[id]=true end end)

function A.StartSituationalScan()
    if ticker or not (C_TooltipInfo and C_TooltipInfo.GetItemByID and C_Timer and C_Timer.NewTicker) then return end
    local store=Store()
    if not store then return end
    store.items,store.checked={},{} -- every scan starts clean
    nextReport=500
    if not zoneNames then BuildZones() end
    if not sources then BuildSources() end
    queue,queueAt,queueLen,tries,waiting,waitingCount,arrived={},1,0,{},{},0,{}
    scanState.total,scanState.done,scanState.finished,scanState.skipped=0,0,false,0
    for id in pairs(sources) do if Equippable(id) then Enqueue(id,store) end end
    listing={range=1,id=RANGES[1][1]}
    arrivals:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    ticker=C_Timer.NewTicker(STEP,function()
        local ok,err=pcall(Step)
        if not ok and geterrorhandler then ticker:Cancel() ticker=nil geterrorhandler()(err) end
        if not ticker then arrivals:UnregisterEvent("GET_ITEM_INFO_RECEIVED") end
    end)
end

-- Page ------------------------------------------------------------------------------------
-- Slot groups, from the item's equip location (known without asking the server).
local SLOTS={
    {key="head",label="Head",icon="INV_Helmet_04",locs={INVTYPE_HEAD=true}},
    {key="neck",label="Neck",icon="INV_Jewelry_Necklace_07",locs={INVTYPE_NECK=true}},
    {key="shoulder",label="Shoulder",icon="INV_Shoulder_02",locs={INVTYPE_SHOULDER=true}},
    {key="back",label="Back",icon="INV_Misc_Cape_02",locs={INVTYPE_CLOAK=true}},
    {key="chest",label="Chest",icon="INV_Chest_Chain_05",locs={INVTYPE_CHEST=true,INVTYPE_ROBE=true}},
    {key="wrist",label="Wrist",icon="INV_Bracer_07",locs={INVTYPE_WRIST=true}},
    {key="hands",label="Hands",icon="INV_Gauntlets_04",locs={INVTYPE_HAND=true}},
    {key="waist",label="Waist",icon="INV_Belt_03",locs={INVTYPE_WAIST=true}},
    {key="legs",label="Legs",icon="INV_Pants_02",locs={INVTYPE_LEGS=true}},
    {key="feet",label="Feet",icon="INV_Boots_05",locs={INVTYPE_FEET=true}},
    {key="ring",label="Rings",icon="INV_Jewelry_Ring_03",locs={INVTYPE_FINGER=true}},
    {key="trinket",label="Trinkets",icon="INV_Jewelry_Talisman_07",locs={INVTYPE_TRINKET=true}},
    {key="onehand",label="One-hand weapons",icon="INV_Sword_04",locs={INVTYPE_WEAPON=true,INVTYPE_WEAPONMAINHAND=true,INVTYPE_WEAPONOFFHAND=true}},
    {key="twohand",label="Two-hand weapons",icon="INV_Axe_09",locs={INVTYPE_2HWEAPON=true}},
    {key="offhand",label="Shields and off-hands",icon="INV_Shield_06",locs={INVTYPE_SHIELD=true,INVTYPE_HOLDABLE=true}},
    {key="ranged",label="Ranged and relics",icon="INV_Weapon_Bow_07",locs={INVTYPE_RANGED=true,INVTYPE_RANGEDRIGHT=true,INVTYPE_THROWN=true,INVTYPE_RELIC=true}},
}
local slotByLoc={}
for _,slot in ipairs(SLOTS) do for loc in pairs(slot.locs) do slotByLoc[loc]=slot.key end end
local slotCache={}
SlotOf=function(id)
    local slot=slotCache[id]
    if slot==nil then
        local instant=C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
        local ok,_,_,_,loc=pcall(instant,id)
        slot=ok and slotByLoc[loc or ""] or false
        slotCache[id]=slot
    end
    return slot or nil
end
local refreshQueued=false
RefreshSoon=function()
    local page=A.frame and A.frame.situationalPage
    if refreshQueued or not (page and page:IsShown()) then return end
    refreshQueued=true
    C_Timer.After(1,function() refreshQueued=false A.RefreshSituational() end)
end

local function CreateTypeButton(parent)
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

-- Same look as the loot filters: colourful, the picked one bright with a gold edge.
local function TypeButton(content,x,y,active,icon,tip,count,onClick)
    local button=A.Acquire(content,"situationalType",CreateTypeButton)
    button:SetPoint("TOPLEFT",content,"TOPLEFT",x,y)
    if button.icon:SetTexture("Interface\\Icons\\"..icon)==false then button.icon:SetTexture(134400) end
    local shade=active and 1 or 0.62
    button.icon:SetVertexColor(shade,shade,shade)
    button:SetBackdropBorderColor(active and 1 or 0.45,active and 0.8 or 0.42,active and 0.25 or 0.35,1)
    button:SetScript("OnClick",onClick)
    button:SetScript("OnEnter",function(self)
        GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
        GameTooltip:SetText(tip)
        GameTooltip:AddLine(L["%d items"]:format(count),1,1,1)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave",function() GameTooltip:Hide() end)
    return button
end

local function ItemLevel(id)
    local _,_,_,level=A.ItemInfo(id)
    return type(level)=="number" and level or 0
end

local function ShortEffect(found)
    local text=found.lines[1] or ""
    for _,trigger in ipairs(TRIGGERS or {}) do if text:sub(1,#trigger)==trigger then text=text:sub(#trigger+1):gsub("^%s+","") break end end
    if #found.lines>1 then text=text.."  (+"..(#found.lines-1)..")" end
    return text
end

local function RenderPage(page)
    local content=page.content
    A.WipeChildren(content)
    local width=math.max(420,page.scroll:GetWidth()-4)
    content:SetWidth(width)
    local store=Store()
    local items={}
    for id,entry in pairs(A.SituationalItems()) do items[id]=entry end
    if not sources then BuildSources() end
    local classOnly=A.db.situationalClassOnly==true
    local _,myClass=UnitClass("player")
    -- One pick at a time: "type:undead", "race:Orc", "area:forest" or "zone:Mount Hyjal".
    local counts={type={},race={},area={},zone={}}
    local candidates={}
    -- Slots: counted before the slot filter, so every slot button keeps its number.
    local slotCount={}
    local pickSlot=A.db.situationalSlot
    -- Items the guide knows a source for are the list; the others (not dropped by anything the
    -- guide covers, or not in the game yet) are a separate view behind the "Source unknown" box.
    local unknownOnly=A.db.situationalUnknown==true
    local unknownCount=0
    for id in pairs(items) do if NOT_OBTAINABLE[id] then items[id]=nil end end
    for id in pairs(items) do
        if not sources[id] then unknownCount=unknownCount+1 end
        if (sources[id]~=nil)==unknownOnly then items[id]=nil end
    end
    for id,found in pairs(items) do
        local slot=SlotOf(id)
        if not classOnly or A.ClassCanEquip({id=id},myClass) then
            if slot then slotCount[slot]=(slotCount[slot] or 0)+1 end
        end
    end
    if pickSlot and not slotCount[pickSlot] then pickSlot=nil end
    for id,found in pairs(items) do
        if (not classOnly or A.ClassCanEquip({id=id},myClass)) and (not pickSlot or SlotOf(id)==pickSlot) then
            candidates[#candidates+1]={id=id,found=found}
            for kind,list in pairs({type=found.types,race=found.races,area=found.areas,zone=found.zones}) do
                for key in pairs(list or {}) do counts[kind][key]=(counts[kind][key] or 0)+1 end
            end
        end
    end
    local pick=A.db.situationalPick
    local pickKind,pickKey=(pick or ""):match("^(%a+):(.+)$")
    if pickKind and not (counts[pickKind] and counts[pickKind][pickKey]) then pickKind,pickKey=nil,nil end
    local function Pick(value) A.db.situationalPick=value A.RefreshSituational() end
    local function Sorted(list) local out={} for key in pairs(list) do out[#out+1]=key end table.sort(out) return out end
    local function Total(list) local n=0 for _ in pairs(list) do n=n+1 end return n end
    -- A dropdown for the long lists (enemy races, named zones), shown next to its button.
    local function ListDropdown(name,kind,x,y)
        local key=name.."Dropdown"
        if not page[key] then
            -- (the dropdown builds its menu while it is being made, before page[key] is set:
            -- its kind is read from here, never from page[key])
            local state={kind=kind}
            page[key.."State"]=state
            page[key]=A.Dropdown(content,170,function()
                local out={}
                local list=counts[state.kind] or {}
                for _,value in ipairs(Sorted(list)) do out[#out+1]={value,value.." ("..list[value]..")"} end
                return out
            end,function() local k,v=(A.db.situationalPick or ""):match("^(%a+):(.+)$") return k==state.kind and v or nil end,
            function(value) Pick(state.kind..":"..value) end)
        end
        page[key.."State"].kind=kind
        local dd=page[key]
        dd.kind=kind
        dd:ClearAllPoints()
        A.PlaceDropdown(dd,"TOPLEFT",content,"TOPLEFT",x,y-1)
        dd:Show()
        dd:Update()
    end
    if page.raceDropdown then page.raceDropdown:Hide() end
    if page.zoneDropdown then page.zoneDropdown:Hide() end
    local y=-6
    -- Row 1: enemies.
    local caption=A.PoolText(content,"GameFontNormal",12,y-7,80,L["Enemies"])
    caption:SetWordWrap(false)
    local x=94
    TypeButton(content,x,y,pickKind==nil,"INV_Misc_Bag_10",L["Everything"],#candidates,function() Pick(nil) end)
    x=x+36
    for _,t in ipairs(TYPES) do
        local n=counts.type[t.key]
        if n then
            local value="type:"..t.key
            TypeButton(content,x,y,pick==value,t.icon,L["Against %s"]:format(L[t.label]),n,function() Pick(pick~=value and value or nil) end)
            x=x+32
        end
    end
    if Total(counts.race)>0 then
        TypeButton(content,x,y,pickKind=="race","Achievement_Character_Orc_Male",L["Against certain races"],Total(counts.race),function()
            if pickKind=="race" then Pick(nil) else
                local best,bn for k,v in pairs(counts.race) do if not best or v>bn then best,bn=k,v end end
                Pick("race:"..best)
            end
        end)
        x=x+36
        if pickKind=="race" then ListDropdown("race","race",x,y) end
    end
    y=y-36
    -- Row 2: places, by kind of land, then named zones.
    caption=A.PoolText(content,"GameFontNormal",12,y-7,80,L["Places"])
    caption:SetWordWrap(false)
    x=94
    local anyPlace=false
    for _,a in ipairs(AREAS) do
        local n=counts.area[a.key]
        if n then
            anyPlace=true
            local value="area:"..a.key
            TypeButton(content,x,y,pick==value,a.icon,L["In %s areas"]:format(L[a.label]),n,function() Pick(pick~=value and value or nil) end)
            x=x+32
        end
    end
    if Total(counts.zone)>0 then
        anyPlace=true
        TypeButton(content,x,y,pickKind=="zone","INV_Misc_Map_01",L["In named zones"],Total(counts.zone),function()
            if pickKind=="zone" then Pick(nil) else
                local best,bn for k,v in pairs(counts.zone) do if not best or v>bn then best,bn=k,v end end
                Pick("zone:"..best)
            end
        end)
        x=x+36
        if pickKind=="zone" then ListDropdown("zone","zone",x,y) end
    end
    if not anyPlace then
        local none=A.PoolText(content,"GameFontDisableSmall",x,y-8,260,L["Nothing found yet."])
        none:SetWordWrap(false)
    end
    y=y-36
    -- Row 3: slots. Combines with the pick above ("Undead" and "Trinkets").
    caption=A.PoolText(content,"GameFontNormal",12,y-7,80,L["Slots"])
    caption:SetWordWrap(false)
    x=94
    TypeButton(content,x,y,pickSlot==nil,"INV_Misc_Bag_10",L["Every slot"],(function() local n=0 for _,c in pairs(slotCount) do n=n+c end return n end)(),function() A.db.situationalSlot=nil A.RefreshSituational() end)
    x=x+36
    for _,slot in ipairs(SLOTS) do
        local n=slotCount[slot.key]
        if n then
            local key=slot.key
            TypeButton(content,x,y,pickSlot==key,slot.icon,L[slot.label],n,function()
                A.db.situationalSlot=pickSlot~=key and key or nil A.RefreshSituational() end)
            x=x+32
        end
    end
    -- Class filter at the right.
    local check=A.Acquire(content,"situationalClass",function(parent)
        local c=CreateFrame("CheckButton",nil,parent,"UICheckButtonTemplate")
        c:SetSize(22,22)
        c.caption=c:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
        c.caption:SetPoint("RIGHT",c,"LEFT",-2,0)
        return c
    end)
    check:SetPoint("TOPRIGHT",content,"TOPRIGHT",-8,-9)
    check:SetChecked(classOnly)
    check.caption:SetText(L["%s only"]:format(UnitClass("player") or L["Class"]))
    check:SetScript("OnClick",function(self) A.db.situationalClassOnly=self:GetChecked() and true or nil A.RefreshSituational() end)
    -- Second box: show the items without a known source instead.
    local unknown=A.Acquire(content,"situationalUnknown",function(parent)
        local c=CreateFrame("CheckButton",nil,parent,"UICheckButtonTemplate")
        c:SetSize(22,22)
        c.caption=c:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
        c.caption:SetPoint("RIGHT",c,"LEFT",-2,0)
        return c
    end)
    unknown:SetPoint("TOPRIGHT",content,"TOPRIGHT",-8,-45)
    unknown:SetChecked(unknownOnly)
    unknown.caption:SetText(L["Source unknown"].." ("..unknownCount..")")
    unknown:SetScript("OnClick",function(self) A.db.situationalUnknown=self:GetChecked() and true or nil A.RefreshSituational() end)
    unknown:SetScript("OnEnter",function(self)
        GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
        GameTooltip:SetText(L["Source unknown"])
        GameTooltip:AddLine(L["Items the game has but the guide does not know a source for: world drops, crafted items, raid loot, or items that are not in the game yet."],1,1,1,true)
        GameTooltip:Show()
    end)
    unknown:SetScript("OnLeave",function() GameTooltip:Hide() end)
    y=y-38
    -- Scan progress while the addon is still reading items.
    if ticker then
        local text=scanState.total>0 and L["Reading item tooltips: %d of %d. Found items appear as they come in."]:format(scanState.done,scanState.total)
            or L["Reading item tooltips. This starts a moment after login and pauses in combat and inside dungeons."]
        local note=A.PoolText(content,"GameFontDisableSmall",12,y,width-24,text)
        y=y-math.max(14,note:GetStringHeight())-8
    end
    -- The list.
    local shown={}
    local field={type="types",race="races",area="areas",zone="zones"}
    for _,c in ipairs(candidates) do
        local ok=pickKind==nil or (c.found[field[pickKind]] or {})[pickKey]~=nil
        if ok then
            local src=sources[c.id] and sources[c.id][1]
            local text=src and src.text
            if sources[c.id] and #sources[c.id]>1 then text=text.."\n"..L["and %d more sources"]:format(#sources[c.id]-1) end
            shown[#shown+1]={id=c.id,costText="|cff7fe07f"..ShortEffect(c.found).."|r",tipCost=text or L["Source not in the guide"],
                openArea=src and src.area,openBoss=src and src.boss,_level=ItemLevel(c.id),
                pair=CRAFTED[c.id] and A.RecipePair(CRAFTED[c.id].recipe,CRAFTED[c.id].name,"recipe")}
        end
    end
    table.sort(shown,function(a,b) if a._level~=b._level then return a._level>b._level end return a.id>b.id end)
    if #shown==0 then
        A.PoolText(content,"GameFontDisable",12,y,width-24,scanState.finished and L["No items found for this filter."] or L["Nothing found yet."])
        y=y-20
    else
        y=A.LootGrid(content,4,y,width-8,shown)-10
    end
    content:SetHeight(math.max(1,-y+10))
end

function A.RefreshSituational()
    local page=A.frame and A.frame.situationalPage
    if not page or not page:IsShown() then return end
    RenderPage(page)
    page.scroll:UpdateScrollChildRect()
    if page.scroll.SyncScrollBar then page.scroll:SyncScrollBar() end
end

function A.CreateSituationalPage(f)
    local page=CreateFrame("Frame",nil,f.Inset)
    page:SetAllPoints(f.Inset)
    page:Hide()
    f.situationalPage=page
    local heading=page:CreateFontString(nil,"OVERLAY",A.FontObject("GameFontNormalLarge2","GameFontNormalLarge"))
    heading:SetPoint("TOPLEFT",page,"TOPLEFT",22,-16)
    heading:SetText(L["Situational gear"])
    local sub=page:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    sub:SetPoint("LEFT",heading,"RIGHT",14,-1)
    sub:SetTextColor(0.8,0.75,0.65)
    sub:SetText(L["Gear that is stronger against certain enemies or in certain places."])
    page.scroll=A.CreateScrollFrame(page)
    page.scroll:SetPoint("TOPLEFT",page,"TOPLEFT",8,-46)
    page.scroll:SetPoint("BOTTOMRIGHT",page,"BOTTOMRIGHT",-26,6)
    local content=CreateFrame("Frame",nil,page.scroll)
    content:SetSize(600,1)
    page.scroll:SetScrollChild(content)
    page.content=content
    page.ApplyLayout=function() if page:IsShown() then A.RefreshSituational() end end
    page:SetScript("OnShow",function() A.RefreshSituational() end)
end

-- Shipped list: SituationalData.lua stores each item as a compact string,
-- "types|races|areas|zones|effect" (comma-separated keys), expanded once.
local shipped
function A.SituationalItems()
    if not shipped then
        shipped={}
        for id,row in pairs(A.situationalData or {}) do
            local t,r,a,z,e=row:match("^([^|]*)|([^|]*)|([^|]*)|([^|]*)|(.*)$")
            if t then
                local entry={types={},races={},areas={},zones={},lines={e}}
                for k in t:gmatch("[^,]+") do entry.types[k]=true end
                for k in r:gmatch("[^,]+") do entry.races[k]=true end
                for k in a:gmatch("[^,]+") do entry.areas[k]=true end
                for k in z:gmatch("[^;]+") do entry.zones[k]=true end
                shipped[id]=entry
            end
        end
        for id,row in pairs(EXTRA_ITEMS) do
            if not shipped[id] then
                local t,e=row:match("^([^|]*)||||(.*)$")
                local entry={types={},races={},areas={},zones={},lines={e}}
                for k in t:gmatch("[^,]+") do entry.types[k]=true end
                shipped[id]=entry
            end
        end
    end
    -- A developer scan on this account adds what it found (newer than the shipped file).
    local store=FiveeverDungeonGuideDB and FiveeverDungeonGuideDB.account and FiveeverDungeonGuideDB.account.situational
    if not (store and store.items and next(store.items)) then return shipped end
    local merged={}
    for id,entry in pairs(shipped) do merged[id]=entry end
    for id,entry in pairs(store.items) do if entry.areas then merged[id]=entry end end
    return merged
end

-- /fds scanitems: read every item tooltip once (developer use; takes a few minutes).
-- Core defines /fds after this file loads, so the command is added at login.
do
    local watch=CreateFrame("Frame")
    watch:RegisterEvent("PLAYER_LOGIN")
    watch:SetScript("OnEvent",function()
        local base=SlashCmdList.FIVEEVERGUIDE
        SlashCmdList.FIVEEVERGUIDE=function(message)
            if (message or ""):lower():match("^%s*scanitems") then
                if ticker then A.Say(("Item scan running: %d of %d."):format(scanState.done,scanState.total)) return end
                A.StartSituationalScan()
                A.Say("Item scan started. Progress is printed here; /reload when it says done.")
                return
            end
            return base(message)
        end
    end)
end

for key,texts in pairs({
    ["Situational"]={deDE="Situativ",frFR="Situationnel",esES="Situacional",esMX="Situacional",itIT="Situazionale",ptBR="Situacional",ruRU="Ситуативное",koKR="상황별",zhCN="特效",zhTW="特效"},
    ["Situational gear"]={deDE="Situative Ausrüstung",frFR="Équipement situationnel",esES="Equipo situacional",esMX="Equipo situacional",itIT="Equipaggiamento situazionale",ptBR="Equipamento situacional",ruRU="Ситуативное снаряжение",koKR="상황별 장비",zhCN="特效装备",zhTW="特效裝備"},
    ["Gear that is stronger against certain enemies or in certain places."]={deDE="Ausrüstung, die gegen bestimmte Gegner oder an bestimmten Orten stärker ist.",frFR="Équipement plus puissant contre certains ennemis ou dans certains lieux.",esES="Equipo más fuerte contra ciertos enemigos o en ciertos lugares.",esMX="Equipo más fuerte contra ciertos enemigos o en ciertos lugares.",itIT="Equipaggiamento più forte contro certi nemici o in certi luoghi.",ptBR="Equipamento mais forte contra certos inimigos ou em certos lugares.",ruRU="Снаряжение, сильнее против определённых врагов или в определённых местах.",koKR="특정 적이나 특정 장소에서 더 강한 장비.",zhCN="对特定敌人或在特定地点更强的装备。",zhTW="對特定敵人或在特定地點更強的裝備。"},
    ["Everything"]={deDE="Alles",frFR="Tout",esES="Todo",esMX="Todo",itIT="Tutto",ptBR="Tudo",ruRU="Всё",koKR="전체",zhCN="全部",zhTW="全部"},
    ["Against %s"]={deDE="Gegen %s",frFR="Contre : %s",esES="Contra %s",esMX="Contra %s",itIT="Contro %s",ptBR="Contra %s",ruRU="Против: %s",koKR="%s 상대",zhCN="对抗%s",zhTW="對抗%s"},
    ["In certain places"]={deDE="An bestimmten Orten",frFR="Dans certains lieux",esES="En ciertos lugares",esMX="En ciertos lugares",itIT="In certi luoghi",ptBR="Em certos lugares",ruRU="В определённых местах",koKR="특정 장소에서",zhCN="特定地点",zhTW="特定地點"},
    ["Undead"]={deDE="Untote",frFR="Morts-vivants",esES="No-muertos",esMX="No-muertos",itIT="Non morti",ptBR="Mortos-vivos",ruRU="Нежить",koKR="언데드",zhCN="亡灵",zhTW="不死族"},
    ["Demons"]={deDE="Dämonen",frFR="Démons",esES="Demonios",esMX="Demonios",itIT="Demoni",ptBR="Demônios",ruRU="Демоны",koKR="악마",zhCN="恶魔",zhTW="惡魔"},
    ["Beasts"]={deDE="Wildtiere",frFR="Bêtes",esES="Bestias",esMX="Bestias",itIT="Bestie",ptBR="Feras",ruRU="Животные",koKR="야수",zhCN="野兽",zhTW="野獸"},
    ["Dragonkin"]={deDE="Drachkin",frFR="Draconiens",esES="Dragones",esMX="Dragones",itIT="Draghi",ptBR="Dracônicos",ruRU="Драконы",koKR="용족",zhCN="龙类",zhTW="龍類"},
    ["Elementals"]={deDE="Elementare",frFR="Élémentaires",esES="Elementales",esMX="Elementales",itIT="Elementali",ptBR="Elementais",ruRU="Элементали",koKR="정령",zhCN="元素生物",zhTW="元素生物"},
    ["Giants"]={deDE="Riesen",frFR="Géants",esES="Gigantes",esMX="Gigantes",itIT="Giganti",ptBR="Gigantes",ruRU="Великаны",koKR="거인",zhCN="巨人",zhTW="巨人"},
    ["Humanoids"]={deDE="Humanoide",frFR="Humanoïdes",esES="Humanoides",esMX="Humanoides",itIT="Umanoidi",ptBR="Humanoides",ruRU="Гуманоиды",koKR="인간형",zhCN="人型生物",zhTW="人型生物"},
    ["Mechanical"]={deDE="Mechanisch",frFR="Machines",esES="Mecánicos",esMX="Mecánicos",itIT="Meccanici",ptBR="Mecânicos",ruRU="Механизмы",koKR="기계",zhCN="机械",zhTW="機械"},
    ["Reading item tooltips: %d of %d. Found items appear as they come in."]={deDE="Gegenstands-Tooltips werden gelesen: %d von %d. Gefundene Gegenstände erscheinen nach und nach.",frFR="Lecture des infobulles : %d sur %d. Les objets trouvés apparaissent au fur et à mesure.",esES="Leyendo descripciones: %d de %d. Los objetos encontrados aparecen a medida que llegan.",esMX="Leyendo descripciones: %d de %d. Los objetos encontrados aparecen a medida que llegan.",itIT="Lettura dei tooltip: %d di %d. Gli oggetti trovati compaiono man mano.",ptBR="Lendo dicas dos itens: %d de %d. Os itens encontrados aparecem conforme chegam.",ruRU="Чтение подсказок: %d из %d. Найденные предметы появляются по мере загрузки.",koKR="아이템 툴팁 읽는 중: %d / %d. 찾은 아이템은 차례로 나타납니다.",zhCN="正在读取物品提示：%d / %d。找到的物品会陆续出现。",zhTW="正在讀取物品提示：%d / %d。找到的物品會陸續出現。"},
    ["Reading item tooltips. This starts a moment after login and pauses in combat and inside dungeons."]={deDE="Gegenstands-Tooltips werden gelesen. Das beginnt kurz nach dem Einloggen und pausiert im Kampf und in Dungeons.",frFR="Lecture des infobulles. Cela commence peu après la connexion et se met en pause en combat et en donjon.",esES="Leyendo descripciones. Empieza poco después de conectarse y se pausa en combate y en mazmorras.",esMX="Leyendo descripciones. Empieza poco después de conectarse y se pausa en combate y en mazmorras.",itIT="Lettura dei tooltip. Inizia poco dopo l'accesso e si ferma in combattimento e nelle spedizioni.",ptBR="Lendo dicas dos itens. Começa logo após entrar e pausa em combate e em masmorras.",ruRU="Чтение подсказок. Начинается вскоре после входа и останавливается в бою и в подземельях.",koKR="아이템 툴팁을 읽는 중입니다. 접속 직후 시작하며 전투 중이나 던전 안에서는 멈춥니다.",zhCN="正在读取物品提示。登录后不久开始，战斗中和副本内暂停。",zhTW="正在讀取物品提示。登入後不久開始，戰鬥中和副本內暫停。"},
    ["No items found for this filter."]={deDE="Keine Gegenstände für diesen Filter.",frFR="Aucun objet pour ce filtre.",esES="Ningún objeto para este filtro.",esMX="Ningún objeto para este filtro.",itIT="Nessun oggetto per questo filtro.",ptBR="Nenhum item para este filtro.",ruRU="Нет предметов для этого фильтра.",koKR="이 필터에 맞는 아이템이 없습니다.",zhCN="没有符合此筛选的物品。",zhTW="沒有符合此篩選的物品。"},
    ["Nothing found yet."]={deDE="Noch nichts gefunden.",frFR="Rien trouvé pour l'instant.",esES="Aún no se ha encontrado nada.",esMX="Aún no se ha encontrado nada.",itIT="Ancora nulla.",ptBR="Nada encontrado ainda.",ruRU="Пока ничего не найдено.",koKR="아직 찾은 것이 없습니다.",zhCN="尚未找到。",zhTW="尚未找到。"},
    ["Crafted: %s"]={deDE="Hergestellt: %s",frFR="Fabriqué : %s",esES="Fabricado: %s",esMX="Fabricado: %s",itIT="Creato: %s",ptBR="Fabricado: %s",ruRU="Создаётся: %s",koKR="제작: %s",zhCN="制造：%s",zhTW="製造：%s"},
    ["recipe: %s"]={deDE="Rezept: %s",frFR="recette : %s",esES="receta: %s",esMX="receta: %s",itIT="ricetta: %s",ptBR="receita: %s",ruRU="рецепт: %s",koKR="도안: %s",zhCN="配方：%s",zhTW="配方：%s"},
    ["Source not in the guide"]={deDE="Quelle nicht im Guide",frFR="Source absente du guide",esES="Origen no incluido en la guía",esMX="Origen no incluido en la guía",itIT="Fonte non presente nella guida",ptBR="Origem não está no guia",ruRU="Источник не указан в справочнике",koKR="가이드에 없는 출처",zhCN="指南中没有来源",zhTW="指南中沒有來源"},
    ["and %d more sources"]={deDE="und %d weitere Quellen",frFR="et %d autres sources",esES="y %d orígenes más",esMX="y %d orígenes más",itIT="e altre %d fonti",ptBR="e mais %d origens",ruRU="и ещё источников: %d",koKR="외 %d개 출처",zhCN="以及另外%d个来源",zhTW="以及另外%d個來源"},
    ["Honor"]={deDE="Ehre",frFR="Honneur",esES="Honor",esMX="Honor",itIT="Onore",ptBR="Honra",ruRU="Честь",koKR="명예",zhCN="荣誉",zhTW="榮譽"},
    ["Emboldened Seals"]={},
    ["Source unknown"]={deDE="Quelle unbekannt",frFR="Source inconnue",esES="Origen desconocido",esMX="Origen desconocido",itIT="Fonte sconosciuta",ptBR="Origem desconhecida",ruRU="Источник неизвестен",koKR="출처 불명",zhCN="来源未知",zhTW="來源未知"},
    ["Items the game has but the guide does not know a source for: world drops, crafted items, raid loot, or items that are not in the game yet."]={deDE="Gegenstände, die das Spiel kennt, für die der Guide aber keine Quelle hat: Weltdrops, Hergestelltes, Schlachtzugsbeute oder Gegenstände, die noch nicht im Spiel sind.",frFR="Objets connus du jeu mais dont le guide ne connaît pas la source : butin du monde, artisanat, butin de raid ou objets pas encore en jeu.",esES="Objetos que el juego tiene pero cuyo origen la guía no conoce: botín del mundo, objetos fabricados, botín de banda u objetos que aún no están en el juego.",esMX="Objetos que el juego tiene pero cuyo origen la guía no conoce: botín del mundo, objetos fabricados, botín de banda u objetos que aún no están en el juego.",itIT="Oggetti presenti nel gioco ma di cui la guida non conosce la fonte: bottino del mondo, oggetti creati, bottino delle incursioni od oggetti non ancora nel gioco.",ptBR="Itens que o jogo tem, mas cuja origem o guia não conhece: saques do mundo, itens criados, saque de raide ou itens que ainda não estão no jogo.",ruRU="Предметы, которые есть в игре, но источник которых неизвестен справочнику: добыча в мире, созданные предметы, добыча из рейдов или ещё не введённые предметы.",koKR="게임에는 있지만 가이드가 출처를 모르는 아이템: 필드 드롭, 제작품, 공격대 전리품 또는 아직 게임에 없는 아이템.",zhCN="游戏中存在但指南不知道来源的物品：世界掉落、制造物品、团队副本掉落或尚未加入游戏的物品。",zhTW="遊戲中存在但指南不知道來源的物品：世界掉落、製造物品、團隊副本掉落或尚未加入遊戲的物品。"},
    ["Slots"]={deDE="Plätze",frFR="Emplacements",esES="Ranuras",esMX="Ranuras",itIT="Slot",ptBR="Espaços",ruRU="Ячейки",koKR="부위",zhCN="部位",zhTW="部位"},
    ["Every slot"]={deDE="Alle Plätze",frFR="Tous les emplacements",esES="Todas las ranuras",esMX="Todas las ranuras",itIT="Tutti gli slot",ptBR="Todos os espaços",ruRU="Все ячейки",koKR="모든 부위",zhCN="所有部位",zhTW="所有部位"},
    ["Rings"]={},["Trinkets"]={},
    ["One-hand weapons"]={deDE="Einhandwaffen",frFR="Armes à une main",esES="Armas de una mano",esMX="Armas de una mano",itIT="Armi a una mano",ptBR="Armas de uma mão",ruRU="Одноручное оружие",koKR="한손 무기",zhCN="单手武器",zhTW="單手武器"},
    ["Two-hand weapons"]={deDE="Zweihandwaffen",frFR="Armes à deux mains",esES="Armas de dos manos",esMX="Armas de dos manos",itIT="Armi a due mani",ptBR="Armas de duas mãos",ruRU="Двуручное оружие",koKR="양손 무기",zhCN="双手武器",zhTW="雙手武器"},
    ["Shields and off-hands"]={deDE="Schilde und Nebenhand",frFR="Boucliers et main gauche",esES="Escudos y mano izquierda",esMX="Escudos y mano izquierda",itIT="Scudi e mano secondaria",ptBR="Escudos e mão secundária",ruRU="Щиты и левая рука",koKR="방패와 보조장비",zhCN="盾牌和副手",zhTW="盾牌和副手"},
    ["Ranged and relics"]={deDE="Fernkampf und Relikte",frFR="Distance et reliques",esES="A distancia y reliquias",esMX="A distancia y reliquias",itIT="A distanza e reliquie",ptBR="À distância e relíquias",ruRU="Дальний бой и реликвии",koKR="원거리와 성물",zhCN="远程和圣物",zhTW="遠程和聖物"},
    ["Enemies"]={deDE="Gegner",frFR="Ennemis",esES="Enemigos",esMX="Enemigos",itIT="Nemici",ptBR="Inimigos",ruRU="Враги",koKR="적",zhCN="敌人",zhTW="敵人"},
    ["Places"]={deDE="Orte",frFR="Lieux",esES="Lugares",esMX="Lugares",itIT="Luoghi",ptBR="Lugares",ruRU="Места",koKR="장소",zhCN="地点",zhTW="地點"},
    ["Against certain races"]={deDE="Gegen bestimmte Völker",frFR="Contre certaines races",esES="Contra ciertas razas",esMX="Contra ciertas razas",itIT="Contro certe razze",ptBR="Contra certas raças",ruRU="Против определённых рас",koKR="특정 종족 상대",zhCN="对抗特定种族",zhTW="對抗特定種族"},
    ["In %s areas"]={deDE="In Gebieten: %s",frFR="Zones : %s",esES="En zonas: %s",esMX="En zonas: %s",itIT="In zone: %s",ptBR="Em áreas: %s",ruRU="В местности: %s",koKR="%s 지역에서",zhCN="在%s地区",zhTW="在%s地區"},
    ["In named zones"]={deDE="In bestimmten Zonen",frFR="Dans des zones précises",esES="En zonas concretas",esMX="En zonas concretas",itIT="In zone specifiche",ptBR="Em zonas específicas",ruRU="В определённых зонах",koKR="특정 지역에서",zhCN="在特定区域",zhTW="在特定區域"},
    ["Forest and Grassland"]={deDE="Wald und Grasland",frFR="Forêt et prairie",esES="Bosque y pradera",esMX="Bosque y pradera",itIT="Foresta e prateria",ptBR="Floresta e campo",ruRU="Лес и луга",koKR="숲과 초원",zhCN="森林与草原",zhTW="森林與草原"},
    ["Marsh and Swamp"]={deDE="Marsch und Sumpf",frFR="Marais",esES="Marisma y pantano",esMX="Marisma y pantano",itIT="Palude",ptBR="Pântano",ruRU="Болота",koKR="늪지",zhCN="沼泽",zhTW="沼澤"},
    ["Wasteland"]={deDE="Ödland",frFR="Terres désolées",esES="Páramo",esMX="Páramo",itIT="Lande desolate",ptBR="Ermos",ruRU="Пустоши",koKR="황무지",zhCN="荒原",zhTW="荒原"},
    ["Haunted"]={deDE="Verflucht",frFR="Hanté",esES="Encantado",esMX="Encantado",itIT="Infestato",ptBR="Assombrado",ruRU="Проклятые места",koKR="유령 지역",zhCN="闹鬼",zhTW="鬧鬼"},
    ["Mountainous"]={deDE="Gebirge",frFR="Montagnes",esES="Montañas",esMX="Montañas",itIT="Montagne",ptBR="Montanhas",ruRU="Горы",koKR="산악",zhCN="山地",zhTW="山地"},
    ["Snowy"]={deDE="Schnee",frFR="Neige",esES="Nieve",esMX="Nieve",itIT="Neve",ptBR="Neve",ruRU="Снега",koKR="설원",zhCN="雪地",zhTW="雪地"},
    ["Desert"]={deDE="Wüste",frFR="Désert",esES="Desierto",esMX="Desierto",itIT="Deserto",ptBR="Deserto",ruRU="Пустыня",koKR="사막",zhCN="沙漠",zhTW="沙漠"},
    ["Strongholds and Cities"]={deDE="Festungen und Städte",frFR="Forteresses et villes",esES="Fortalezas y ciudades",esMX="Fortalezas y ciudades",itIT="Fortezze e città",ptBR="Fortalezas e cidades",ruRU="Крепости и города",koKR="요새와 도시",zhCN="要塞与城市",zhTW="要塞與城市"},
    ["Caverns and Underground"]={deDE="Höhlen und Untergrund",frFR="Cavernes et souterrains",esES="Cavernas y subterráneo",esMX="Cavernas y subterráneo",itIT="Caverne e sotterranei",ptBR="Cavernas e subterrâneo",ruRU="Пещеры и подземелья",koKR="동굴과 지하",zhCN="洞穴与地下",zhTW="洞穴與地下"},
    ["Volcanic"]={deDE="Vulkanisch",frFR="Volcanique",esES="Volcánico",esMX="Volcánico",itIT="Vulcanico",ptBR="Vulcânico",ruRU="Вулканы",koKR="화산",zhCN="火山",zhTW="火山"},
}) do
    for locale,text in pairs(texts) do
        A.locales[locale]=A.locales[locale] or {}
        A.locales[locale][key]=A.locales[locale][key] or text
    end
end
