local _, A = ...

local armor={WARRIOR=4,PALADIN=4,HUNTER=3,ROGUE=2,PRIEST=1,SHAMAN=3,MAGE=1,WARLOCK=1,DRUID=2}
local weapon={
    WARRIOR={0,1,2,3,4,5,6,7,8,10,13,15,16,18},
    PALADIN={0,1,4,5,6,7,8}, HUNTER={0,1,2,3,6,7,8,10,13,15,16,18},
    ROGUE={0,2,3,4,7,13,15,16,18}, PRIEST={4,10,15,19},
    SHAMAN={0,1,4,5,10,13,15}, MAGE={7,10,15,19}, WARLOCK={7,10,15,19},
    DRUID={4,5,10,13,15},
}
local weaponTags={axe=0,bow=2,gun=3,mace=4,polearm=6,sword=7,staff=10,["fist weapon"]=13,dagger=15,thrown=16,crossbow=18,wand=19}
local armorTags={cloth=1,leather=2,mail=3,plate=4,shield=6,libram=7,idol=8,totem=9}
A.lootInfoRequested={}
A.pendingLootInfo={}
-- Tooltip "Classes:" scans are cached per item; restrictions do not change in a session.
local tooltipAllowed={}
local function ClassRestriction(item,class)
    if item.classes and #item.classes>0 then
        local allowed=false
        for _,name in ipairs(item.classes) do if name:upper()==class then allowed=true end end
        if not allowed then return false end
    end
    if item.id and tooltipAllowed[item.id]~=nil then return tooltipAllowed[item.id] end
    if C_TooltipInfo and C_TooltipInfo.GetItemByID and ITEM_CLASSES_ALLOWED then
        local ok,tooltip=pcall(C_TooltipInfo.GetItemByID,item.id)
        if ok and tooltip and tooltip.lines and #tooltip.lines>0 then
            local allowed,secret=true,false
            local localized=UnitClass("player")
            local prefix=ITEM_CLASSES_ALLOWED:match("^(.-)%%s")
            for _,line in ipairs(tooltip.lines or {}) do
                if not A.PlainText(line.leftText) then secret=true end
                local text=(A.PlainText(line.leftText) or ""):gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r","")
                if prefix and text:sub(1,#prefix)==prefix and not text:find(localized,1,true) then allowed=false break end
            end
            if item.id and not secret and A.ItemInfo(item.id) then tooltipAllowed[item.id]=allowed end -- only once item data is loaded
            return allowed
        end
    end
    return true
end

function A.ClassCanEquip(item,class)
    if item.id and not A.lootInfoRequested[item.id] and C_Item and C_Item.RequestLoadItemDataByID and not A.ItemInfo(item.id) then
        A.lootInfoRequested[item.id]=true
        A.pendingLootInfo[item.id]=true
        C_Item.RequestLoadItemDataByID(item.id)
    end
    class=class or select(2,UnitClass("player"))
    -- Tier tokens: for the three classes of their group.
    local tokenSlot,tokenGroup
    if A.TierTokenInfo then tokenSlot,tokenGroup=A.TierTokenInfo(item) end
    if tokenSlot then
        for _,c in ipairs(A.TIER_TOKEN_GROUPS[tokenGroup]) do if c==class then return true end end
        return false
    end
    if not armor[class] or not ClassRestriction(item,class) then return false end
    local tags={}
    for _,tag in ipairs(item.tags or {}) do tags[tag]=true end
    local category,subtype,slot
    local instant=C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
    if instant then
        local ok,_,_,_,equip,_,kind,sub=pcall(instant,item.id)
        if ok then category,subtype,slot=kind,sub,equip end
    end
    if not category then
        for tag,sub in pairs(armorTags) do if tags[tag] then category,subtype=4,sub break end end
        for tag,sub in pairs(weaponTags) do
            if tags[tag] then
                category,subtype=2,sub
                if tags["two-hand"] and (sub==0 or sub==4 or sub==7) then subtype=sub+1 end
                break
            end
        end
    end
    if slot=="INVTYPE_CLOAK" or tags.back or slot=="INVTYPE_NECK" or tags.neck or slot=="INVTYPE_FINGER" or tags.ring or tags.finger or slot=="INVTYPE_TRINKET" or tags.trinket or slot=="INVTYPE_HOLDABLE" then return true end
    if category==4 and subtype==0 and slot and slot~="" then return true end
    if category==4 and subtype then
        if subtype>=1 and subtype<=4 then return subtype<=armor[class] end
        if subtype==6 then return class=="WARRIOR" or class=="PALADIN" or class=="SHAMAN" end
        if subtype==7 then return class=="PALADIN" end
        if subtype==8 then return class=="DRUID" end
        if subtype==9 then return class=="SHAMAN" end
    elseif category==2 then
        for _,sub in ipairs(weapon[class] or {}) do if subtype==sub then return true end end
    end
    return false
end

function A.LootCategory(item)
    if A.TierTokenInfo and A.TierTokenInfo(item) then return "armor" end
    local instant=C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
    if instant and item.id then
        local ok,_,_,_,slot,_,kind,sub=pcall(instant,item.id)
        if ok then
            if slot=="INVTYPE_NECK" or slot=="INVTYPE_FINGER" or slot=="INVTYPE_TRINKET" or slot=="INVTYPE_RELIC" then return "accessories" end
            if kind==4 and (sub==7 or sub==8 or sub==9 or sub==11) then return "accessories" end
            if slot=="INVTYPE_HOLDABLE" then return "weapons" end
            if kind==2 then return "weapons" end
            if kind==4 and slot and slot~="" then return "armor" end
        end
    end
    local tags={}
    for _,tag in ipairs(item.tags or {}) do tags[tag]=true end
    if tags.neck or tags.ring or tags.finger or tags.trinket or tags.relic or tags.idol or tags.libram or tags.totem then return "accessories" end
    if tags["off-hand"] or tags["held in off-hand"] then return "weapons" end
    for tag in pairs(weaponTags) do if tags[tag] then return "weapons" end end
    if tags.weapon then return "weapons" end
    for _,tag in ipairs({"armor","cloth","leather","mail","plate","shield","head","shoulder","chest","wrist","hands","waist","legs","feet","back","off-hand","off hand","relic"}) do
        if tags[tag] then return "armor" end
    end
    return "other"
end

-- Weapon types ----------------------------------------------------------------------------
local WEAPON_TYPE={[0]="axe",[1]="axe",[2]="bow",[3]="gun",[4]="mace",[5]="mace",[6]="polearm",[7]="sword",[8]="sword",
    [10]="staff",[13]="fist",[15]="dagger",[16]="thrown",[18]="crossbow",[19]="wand"}
local TAG_TYPE={axe="axe",bow="bow",gun="gun",mace="mace",polearm="polearm",sword="sword",staff="staff",
    ["fist weapon"]="fist",dagger="dagger",thrown="thrown",crossbow="crossbow",wand="wand"}
A.WEAPON_TYPES={
    {"axe","Axes","INV_Axe_04"},{"sword","Swords","INV_Sword_04"},{"mace","Maces","INV_Mace_01"},
    {"dagger","Daggers","INV_Weapon_ShortBlade_05"},{"fist","Fist weapons","INV_Gauntlets_04"},
    {"staff","Staves","INV_Staff_08"},{"polearm","Polearms","INV_Spear_04"},{"bow","Bows","INV_Weapon_Bow_02"},
    {"gun","Guns","INV_Weapon_Rifle_02"},{"crossbow","Crossbows","INV_Weapon_Crossbow_02"},
    {"wand","Wands","INV_Wand_07"},{"thrown","Thrown weapons","INV_ThrowingKnife_02"},
    {"offhand","Held in off-hand","INV_Misc_Orb_01"},
}
local function Instant(id)
    local instant=C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
    if not (instant and id) then return end
    local ok,_,_,_,equip,_,kind,sub=pcall(instant,id)
    if ok then return kind,sub,equip end
end
A.ARMOR_TYPES={
    {"cloth","Cloth","INV_Chest_Cloth_21"},{"leather","Leather","INV_Chest_Leather_09"},{"mail","Mail","INV_Chest_Chain_05"},
    {"plate","Plate","INV_Chest_Plate04"},{"shield","Shields","INV_Shield_06"},{"cloak","Cloaks","INV_Misc_Cape_02"},
}
A.ACCESSORY_TYPES={
    {"ring","Rings","INV_Jewelry_Ring_01"},{"neck","Necklaces","INV_Jewelry_Necklace_07"},
    {"trinket","Trinkets","INV_Jewelry_Talisman_07"},{"relic","Relics (librams, idols, totems)","INV_Relics_LibramofHope"},
}
A.LOOT_SUBTYPES={weapons=A.WEAPON_TYPES,armor=A.ARMOR_TYPES,accessories=A.ACCESSORY_TYPES}
local ARMOR_SUB={[1]="cloth",[2]="leather",[3]="mail",[4]="plate",[6]="shield",[7]="relic",[8]="relic",[9]="relic",[11]="relic"}
local SLOT_SUB={INVTYPE_CLOAK="cloak",INVTYPE_HOLDABLE="offhand",INVTYPE_FINGER="ring",INVTYPE_NECK="neck",INVTYPE_TRINKET="trinket",INVTYPE_RELIC="relic"}
local TAG_SUB={back="cloak",["off-hand"]="offhand",ring="ring",finger="ring",neck="neck",trinket="trinket",relic="relic",
    idol="relic",libram="relic",totem="relic",shield="shield",cloth="cloth",leather="leather",mail="mail",plate="plate"}
-- The armour or accessory type of an item (cloth, cloak, ring, relic, ...).
function A.GearType(item)
    local kind,sub,slot=Instant(item.id)
    if slot and SLOT_SUB[slot] then return SLOT_SUB[slot] end
    if kind==4 then return ARMOR_SUB[sub] end
    if kind then return nil end
    local tags={}
    for _,tag in ipairs(item.tags or {}) do tags[tag]=true end
    for _,key in ipairs({"back","off-hand","ring","finger","neck","trinket","relic","idol","libram","totem","shield","cloth","leather","mail","plate"}) do
        if tags[key] then return TAG_SUB[key] end
    end
end
-- The type button an item belongs to inside its loot category.
function A.ItemSubType(item,category)
    if category=="weapons" then
        local kind=A.WeaponType(item)
        if kind then return kind end
        return A.GearType(item)=="offhand" and "offhand" or nil
    end
    return A.GearType(item)
end

function A.WeaponType(item)
    local kind,sub=Instant(item.id)
    if kind==2 then return WEAPON_TYPE[sub] end
    if kind and kind~=2 then return nil end
    for _,tag in ipairs(item.tags or {}) do if TAG_TYPE[tag] then return TAG_TYPE[tag] end end
end

-- Roles -------------------------------------------------------------------------------------
-- From the item's stats and its "Equip:" lines. An item can count for several roles.
A.LOOT_ROLES={
    {"melee","Melee and physical damage","Ability_MeleeDamage"},
    {"caster","Spell damage","Spell_Fire_FireBolt02"},
    {"healer","Healing","Spell_Holy_FlashHeal"},
    {"tank","Tanking","Ability_Defend"},
}
local STAT_ROLES={
    {"STRENGTH","melee"},{"AGILITY","melee"},{"ATTACK_POWER","melee"},{"HIT_MELEE","melee"},{"CRIT_MELEE","melee"},
    {"HIT_RANGED","melee"},{"CRIT_RANGED","melee"},{"EXPERTISE","melee"},
    {"INTELLECT","caster"},{"INTELLECT","healer"},{"SPIRIT","healer"},
    {"SPELL_DAMAGE","caster"},{"SPELL_POWER","caster"},{"SPELL_POWER","healer"},{"HIT_SPELL","caster"},{"CRIT_SPELL","caster"},
    {"HEALING","healer"},{"MANA_REGENERATION","healer"},{"POWER_REGEN0","healer"},
    {"DEFENSE","tank"},{"DODGE","tank"},{"PARRY","tank"},{"BLOCK","tank"},
}
local TEXT_ROLES={
    {"damage and healing done by magical spells","caster"},{"damage and healing done by magical spells","healer"},
    {"healing done","healer"},{"damage done by %a+ spells","caster"},{"with spells","caster"},{"mana per 5","healer"},
    {"attack power","melee"},{"chance to hit by","melee"},{"critical strike by","melee"},
    {"defense","tank"},{"dodge","tank"},{"parry","tank"},{"block","tank"},
}
local PRIMARY_TEXT={
    {"ITEM_MOD_INTELLECT_SHORT","caster"},{"ITEM_MOD_INTELLECT_SHORT","healer"},{"ITEM_MOD_SPIRIT_SHORT","healer"},
    {"ITEM_MOD_AGILITY_SHORT","melee"},{"ITEM_MOD_STRENGTH_SHORT","melee"},
    {"ITEM_MOD_SPELL_POWER_SHORT","caster"},{"ITEM_MOD_SPELL_POWER_SHORT","healer"},
}
local roleCache={}
function A.ItemRoles(item)
    if not item.id then return nil end
    if roleCache[item.id] then return roleCache[item.id] end
    if not A.ItemInfo(item.id) then
        if not A.lootInfoRequested[item.id] and C_Item and C_Item.RequestLoadItemDataByID then
            A.lootInfoRequested[item.id]=true
            C_Item.RequestLoadItemDataByID(item.id)
        end
        A.pendingLootInfo[item.id]=true
        return nil
    end
    local roles,any,seen={},false,false
    local physical=false -- Strength, Agility or attack power: hit and crit alone don't make gear melee gear
    local function Add(role,source)
        roles[role]=true any=true
        if role=="melee" and source and not source:find("HIT") and not source:find("CRIT") and not source:find("hit") and not source:find("critical") then physical=true end
    end
    local getStats=C_Item and C_Item.GetItemStats or GetItemStats
    if getStats then
        local ok,stats=pcall(getStats,"item:"..item.id)
        if ok and type(stats)=="table" then
            if next(stats) then seen=true end
            for key in pairs(stats) do
                local k=tostring(key)
                for _,rule in ipairs(STAT_ROLES) do if k:find(rule[1],1,true) then Add(rule[2],rule[1]) end end
            end
        end
    end
    if C_TooltipInfo and C_TooltipInfo.GetItemByID then
        local ok,tooltip=pcall(C_TooltipInfo.GetItemByID,item.id)
        if ok and tooltip and tooltip.lines then
            if #tooltip.lines>=3 then seen=true end
            for i,line in ipairs(tooltip.lines) do
                local text=i>1 and A.PlainText(line.leftText)
                if text then
                    text=text:lower()
                    for _,rule in ipairs(TEXT_ROLES) do if text:find(rule[1]) then Add(rule[2],rule[1]) end end
                    -- "+12 Intellect" lines, in the client's own language.
                    if text:find("^%+%d") then
                        for _,rule in ipairs(PRIMARY_TEXT) do
                            local name=_G[rule[1]]
                            if type(name)=="string" and name~="" and text:find(name:lower(),1,true) then Add(rule[2],rule[1]) end
                        end
                    end
                end
            end
        end
    end
    local kind,sub=Instant(item.id)
    if kind==4 and sub==6 then Add("tank") end
    if kind==2 and sub==19 then Add("caster") end
    if not any then
        -- Nothing but stamina and armour: plate and shields are tank gear, plain weapons hit things.
        if kind==4 and sub==4 then Add("tank") end
        if kind==2 and sub~=19 and sub~=10 then Add("melee") end
    end
    -- "+10 Intellect, spell damage, +2% hit": a caster piece, the hit is for spells too.
    if roles.melee and not physical and (roles.caster or roles.healer) then roles.melee=nil end
    -- Stats can lag behind the item's name: don't remember "no stats" until they've arrived.
    if any or seen then roleCache[item.id]=roles else A.pendingLootInfo[item.id]=true end
    return roles
end

-- "<class> only" also drops gear whose stats only suit other classes: a rogue can wear an
-- Intellect/spell power cloth robe, but never wants one. Items with no role stats (stamina,
-- armour) stay, and so do items whose data hasn't arrived yet.
local CLASS_ROLES={
    ROGUE={melee=true}, HUNTER={melee=true}, WARRIOR={melee=true,tank=true},
    MAGE={caster=true}, WARLOCK={caster=true}, PRIEST={caster=true,healer=true},
    PALADIN={melee=true,tank=true,healer=true,caster=true}, SHAMAN={melee=true,caster=true,healer=true,tank=true},
    DRUID={melee=true,caster=true,healer=true,tank=true},
}
function A.ClassWantsItem(item,class)
    class=class or select(2,UnitClass("player"))
    local wanted=CLASS_ROLES[class]
    if not wanted or (A.TierTokenInfo and A.TierTokenInfo(item)) then return true end
    local roles=A.ItemRoles(item)
    if not roles or next(roles)==nil then return true end
    for role in pairs(roles) do if wanted[role] then return true end end
    return false
end

function A.LootFiltersActive()
    local db=A.db or {}
    return db.classLootOnly or (db.lootCategory and db.lootCategory~="all") or db.lootRole or db.lootSub
end

function A.FilterLoot(items)
    local result={}
    local role=A.db.lootRole
    local category=A.db.lootCategory
    local subType=category and category~="all" and A.db.lootSub or nil
    for _,item in ipairs(items or {}) do
        if (not A.db.lootCategory or A.db.lootCategory=="all" or A.LootCategory(item)==A.db.lootCategory)
            and (not A.db.classLootOnly or (A.ClassCanEquip(item) and A.ClassWantsItem(item)))
            and (not subType or A.ItemSubType(item,category)==subType)
            and (not role or (A.ItemRoles(item) or {})[role]) then
            result[#result+1]=item
        end
    end
    return result
end

for key,texts in pairs({
    ["Gear whose stats only suit other classes (like Intellect and spell power for a Rogue) is hidden too."]={
        deDE="Ausrüstung, deren Werte nur anderen Klassen nützen (etwa Intelligenz und Zaubermacht für einen Schurken), wird ebenfalls ausgeblendet.",
        frFR="L'équipement dont les caractéristiques ne servent qu'à d'autres classes (comme l'Intelligence et la puissance des sorts pour un voleur) est aussi masqué.",
        esES="También se oculta el equipo cuyas estadísticas solo sirven a otras clases (como Intelecto y poder con hechizos para un pícaro).",
        esMX="También se oculta el equipo cuyas estadísticas solo sirven a otras clases (como Intelecto y poder con hechizos para un pícaro).",
        itIT="Viene nascosto anche l'equipaggiamento con statistiche utili solo ad altre classi (come Intelletto e potere magico per un ladro).",
        ptBR="Também oculta equipamento cujos atributos só servem a outras classes (como Intelecto e poder mágico para um ladino).",
        ruRU="Также скрываются вещи с характеристиками только для других классов (например, интеллект и сила заклинаний для разбойника).",
        koKR="다른 직업에만 맞는 능력치의 장비(예: 도적에게 지능과 주문력)도 숨깁니다.",
        zhCN="只适合其他职业属性的装备（例如盗贼的智力和法术强度）也会隐藏。",
        zhTW="只適合其他職業屬性的裝備（例如盜賊的智力和法術能量）也會隱藏。"},
}) do
    for locale,text in pairs(texts) do
        A.locales[locale]=A.locales[locale] or {}
        A.locales[locale][key]=A.locales[locale][key] or text
    end
end
