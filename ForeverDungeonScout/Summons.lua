local _, A = ...
local L = A.L

-- Bosses you summon yourself (the Tier 0.5 Brazier of Beckoning spirits, Theldren's banner):
-- marked as summons, and the two the dungeon data does not list are added to their dungeon.
-- Lord Valthalak and Mor Grayhoof: classic.warcraftdb.com npc 16042 and 16080 (level, model,
-- drops); they appear in The Beast's and War Master Voone's rooms.

if not A.data or not A.data.areas then return end

local SUMMONS={[272561]=true,[16097]=true,[16118]=true,[181083]=true,[181074]=true,[16042]=true,[16080]=true}

local function Item(id,name,tags) return {id=id,name=name,choice=false,quality=3,tags=tags} end

local ADDED={
    ubrs={after=10430,boss={id=16042,name="Lord Valthalak",rare=false,level=63,displayId=14308,mapPos={1,62,45.1},
        mechanic="Summoned in The Beast's room with the Brazier of Beckoning (Tier 0.5, Mea Culpa, Lord Valthalak). Clear the room first. He enrages at 40% health.",
        loot={Item(22302,"Ironweave Cowl",{"head","armor","cloth"}),Item(22337,"Shroud of Domination",{"back","armor"}),
            Item(22342,"Leggings of Torment",{"legs","armor","cloth"}),Item(22343,"Handguards of Savagery",{"hands","armor","mail"}),
            Item(22336,"Draconian Aegis of the Legion",{"shield","armor"}),Item(22340,"Pendant of Celerity",{"neck","armor"}),
            Item(22339,"Rune Band of Wizardry",{"finger","armor"}),Item(22335,"Lord Valthalak's Staff of Command",{"two-hand","weapon","staff"})}}},
    lbrs={after=9237,boss={id=16080,name="Mor Grayhoof",rare=false,level=60,displayId=15997,mapPos={2,51.8,53.7},
        mechanic="Summoned in War Master Voone's room with the Brazier of Beckoning (Tier 0.5 amulet pieces). A druid: he shifts between bear and cat form, casts Moonfire and Hurricane on the group and heals himself.",
        loot={Item(22325,"Belt of the Trickster",{"waist","armor","leather"}),Item(22398,"Idol of Rejuvenation",{"relic","armor","idol"}),
            Item(22306,"Ironweave Belt",{"waist","armor","cloth"}),Item(22322,"The Jaw Breaker",{"one-hand","weapon","mace"}),
            Item(22319,"Tome of Divine Right",{"held in off-hand","armor"})}}},
}

-- Where the summons that the data already has are called, for their boss page.
local NOTES={
    [16097]="Summoned in Alzzin the Wildshaper's room with the Brazier of Beckoning (Tier 0.5 amulet pieces). Clear the room first.",
    [16118]="Summoned in Ras Frostwhisper's room with the Brazier of Beckoning (Tier 0.5 amulet pieces). Clear the room first.",
}

for _,area in ipairs(A.data.areas) do
    local add=ADDED[area.id]
    if add and area.bosses then
        local present,at=false,#area.bosses
        for i,boss in ipairs(area.bosses) do
            if boss.id==add.boss.id then present=true end
            if boss.id==add.after then at=i end
        end
        if not present then table.insert(area.bosses,at+1,add.boss) end
    end
    for _,boss in ipairs(area.bosses or {}) do
        if SUMMONS[boss.id] then
            boss.summon=true
            if NOTES[boss.id] and (boss.mechanic or "")=="" then boss.mechanic=NOTES[boss.id] end
        end
    end
end

for key,texts in pairs({
    ["Summon"]={deDE="Beschwörung",frFR="Invocation",esES="Invocación",esMX="Invocación",itIT="Evocazione",ptBR="Invocação",ruRU="Призыв",koKR="소환",zhCN="召唤",zhTW="召喚"},
    ["Summoned boss"]={deDE="Beschworener Boss",frFR="Boss invoqué",esES="Jefe invocado",esMX="Jefe invocado",itIT="Boss evocato",ptBR="Chefe invocado",ruRU="Призываемый босс",koKR="소환 우두머리",zhCN="召唤首领",zhTW="召喚首領"},
}) do
    for locale,text in pairs(texts) do
        A.locales[locale]=A.locales[locale] or {}
        A.locales[locale][key]=A.locales[locale][key] or text
    end
end
