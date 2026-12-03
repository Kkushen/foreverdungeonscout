local _, A = ...
local L = A.L

-- Tier 0.5 (Dungeon Set 2): the upgrade chain for the Dungeon Set 1 pieces, as one area
-- (kind "chain") that opens from the Extras tab. Four quest rows, one per hand-in, each
-- with its lead-in steps, so the quest page, the tracker, map pins and the Prep tab work
-- as they do for a dungeon.
--
-- Quest ids: forever.warcraftdb.com quest nodes. Objectives and item ids:
-- classic.warcraftdb.com (same quests). Forever change: the third king of Three Kings of
-- Flame is Executor Asharell (npc 270451, level 62 elite, Burning Steppes), Ash of Asharell
-- (item 279415), not the Duke of Cynders in Silithus (conquestcapped.com, maxdps.com).
-- Class branch for the amulet pieces: the quests are class-restricted in the game data
-- (8962 Warrior, Mage; 8965 Paladin, Priest, Shaman; outof.games), matching hardcorehelper.com.
-- Coordinates: Forever ones where known (Eastern Plaguelands moved, see State notes),
-- otherwise the classic NPC spawns from classic.warcraftdb.com / warcraft.wiki.gg.

if not A.data or not A.data.areas then return end

local MOKVAR={1454,35.0,38.3}
local DELIANA={1455,43.5,52.6}
local MUX={1446,52.4,27.2}
local ANTHION={1423,26.1,11.3}
local STRAT={1423,22.8,6.9}
local DIREMAUL={1444,58,45}
local BRM={1428,31,38}         -- Blackrock Mountain, Spire entrance (Bodley)
local BRD={1428,28,43}
local SCHOLO={1422,69,73}
local ASHARELL={1428,73,68}
local BOKK={1428,35.7,56.2}
local VIEL={1452,58.9,78.4}
local ASH={1428,45,42}
local LIGHTSHOPE_QM={1423,71.7,50.4}
local ALCAZ_NAGA={1445,77,16}
local HIVE_REGAL={1451,57.1,80.5}
local FROSTWHISPER={1452,61.9,68.9}
local TYRS_HAND={1423,73.8,67.4}
local PURGATION={1424,83.5,82.5}
local SOUTHWIND={1451,50.5,36.5}
local KELTHERIL={1452,48.9,43.2}
local NORTHDALE={1423,61.3,14.1}

-- An item a step needs: id, count (nil for keys and tools you keep) and where it comes from.
-- A quest reward; choice: one of several to pick (forever.warcraftdb.com quest nodes).
local function R(id,name,quality,choice) return {id=id,name=name,quality=quality or 3,choice=choice or false,tags={}} end

local function I(id,count,where,extra)
    local item={id=id,count=count,source=where}
    for k,v in pairs(extra or {}) do item[k]=v end
    return item
end

-- extra.items: what to bring; extra.gold: gold the step costs (paid to an NPC or a vendor).
local function Step(id,name,giver,objective,map,extra)
    local s={id=id,name=name,giver=giver,objective=objective,map=map,min=58,faction="Both",cls="",
        rewards={},chain={},prequests={},followups={},note="",items={}}
    for k,v in pairs(extra or {}) do s[k]=v end
    return s
end

-- The class version of each hand-in: {Alliance id, Horde id}. Forever replaced the Classic
-- hand-in quests (8905-9022, which the server no longer has) with new ones that offer a
-- choice of spec versions: 84147-84210 in blocks of eight per faction, plus 97411-97414 for
-- Horde Paladins and 97447-97450 for Alliance Shamans (forever.warcraftdb.com, outof.games).
local HAND_INS={
    bracers={DRUID={84147,84155},HUNTER={84148,84156},MAGE={84149,84157},PALADIN={84150,97411},PRIEST={84151,84158},
        ROGUE={84152,84159},SHAMAN={97447,84160},WARLOCK={84153,84161},WARRIOR={84154,84162}},
    belt={DRUID={84163,84171},HUNTER={84164,84172},MAGE={84165,84173},PALADIN={84166,97412},PRIEST={84167,84174},
        ROGUE={84168,84175},SHAMAN={97448,84176},WARLOCK={84169,84177},WARRIOR={84170,84178}},
    legs={DRUID={84179,84187},HUNTER={84180,84188},MAGE={84181,84189},PALADIN={84182,97413},PRIEST={84183,84190},
        ROGUE={84184,84191},SHAMAN={97449,84192},WARLOCK={84185,84193},WARRIOR={84186,84194}},
    helm={DRUID={84195,84203},HUNTER={84196,84204},MAGE={84197,84205},PALADIN={84198,97414},PRIEST={84199,84206},
        ROGUE={84200,84207},SHAMAN={97450,84208},WARLOCK={84201,84209},WARRIOR={84202,84210}},
}
local CLASSES={"DRUID","HUNTER","MAGE","PALADIN","PRIEST","ROGUE","SHAMAN","WARLOCK","WARRIOR"}
local SIDES={{faction="Alliance",giver="Deliana · Ironforge",map=DELIANA,who="Deliana"},
             {faction="Horde",giver="Mokvar · Orgrimmar",map=MOKVAR,who="Mokvar"}}

-- One faction's lead-in steps for each stage.
local function BeltSteps(side)
    local A_=side.faction=="Alliance"
    return {
        Step(A_ and 8922 or 8923,"A Supernatural Device",side.giver,
            (A_ and "Take the Sealed Blood Container" or "Take the Sealed Venom Container").." to Mux Manascrambler in Gadgetzan, Tanaris.",MUX),
        Step(8921,"The Ectoplasmic Distiller","Mux Manascrambler · Gadgetzan",
            "Bring Mux a Delicate Arcanite Converter, 4 Greater Eternal Essence, 10 Stonescale Oil, 25 Volcanic Ash and 40 gold.",MUX,
            {gold=40,rewards={R(22320,"Mux's Quality Goods",1)},items={I(16006,1,"Engineering or the Auction House"),I(16203,4,"Enchanting or the Auction House"),
                I(13423,10,"Alchemy or the Auction House"),I(22338,25,"Lava pools of the Burning Steppes")}}),
        Step(8924,"Hunting for Ectoplasm","Mux Manascrambler · Gadgetzan",
            "Place the Ectoplasmic Distiller (it burns Goblin Rocket Fuel) and kill ghosts within 20 yards of it: 12 Scorched Ectoplasm from Tortured Druids and Sentinels at Southwind Village, Silithus; 12 Frozen Ectoplasm from Anguished and Suffering Highborne at the Ruins of Kel'Theril, Winterspring; 12 Stable Ectoplasm from ghosts and banshees in the Eastern Plaguelands (Northdale is good).",SOUTHWIND,
            {items={I(9061,nil,"Sold by Mux Manascrambler. The distiller uses one each time you place it."),
                I(21937,12,"Southwind Village, Silithus"),I(21936,12,"Ruins of Kel'Theril, Winterspring"),I(21935,12,"Eastern Plaguelands")}}),
        Step(8925,"A Portable Power Source","Mux Manascrambler · Gadgetzan",
            "Kill Magma Lord Bokk west of the Pillar of Ash in the Burning Steppes and bring his Magma Core to Mux. He is not elite.",BOKK),
        Step(8928,"A Shifty Merchant","Mux Manascrambler · Gadgetzan",
            "Buy the Fel Elemental Rod from the imp Vi'el in Darkwhisper Gorge, Winterspring, for 40 gold, and bring it to Mux. Elite demons stand around him.",VIEL,
            {gold=40,items={I(21939,1,"Vi'el, Darkwhisper Gorge, Winterspring (40 gold)")}}),
        Step(A_ and 8977 or 8978,A_ and "Return to Deliana" or "Return to Mokvar","Mux Manascrambler · Gadgetzan",
            "Bring the Extra-Dimensional Ghost Revealer to "..side.who..".",side.map),
    }
end

local function LegsSteps(side)
    local A_=side.faction=="Alliance"
    return {
        Step(A_ and 8929 or 8930,"In Search of Anthion",side.giver,
            "At the main gate of Stratholme, use the Extra-Dimensional Ghost Revealer and speak with the ghost of Anthion Harmon.",ANTHION),
        Step(8945,"Dead Man's Plea","Anthion Harmon · Stratholme main gate",
            "In Stratholme (service entrance, Undead side), kill Baron Rivendare within 45 minutes of opening the second service gate to free Ysida Harmon. She gives you Ysida's Satchel. If the timer runs out, try again on another run.",STRAT,
            {rewards={R(22137,"Ysida's Satchel",1)}}),
        Step(8946,"Proof of Life","Anthion Harmon · Stratholme main gate",
            "Open Ysida's Satchel and bring Ysida's Locket to Anthion.",ANTHION),
        Step(8947,"Anthion's Strange Request","Anthion Harmon · Stratholme main gate",
            "Bring Anthion 3 Dark Iron Bars, 20 Enchanted Leather, 3 Mooncloth and 4 Cured Rugged Hide.",ANTHION,
            {items={I(11371,3,"Mining (Blackrock Depths) or the Auction House"),I(12810,20,"Leatherworking or the Auction House"),
                I(14342,3,"Tailoring or the Auction House"),I(15407,4,"Leatherworking or the Auction House")}}),
        Step(8948,"Anthion's Old Friend","Anthion Harmon · Stratholme main gate",
            "Take the Incomplete Banner of Provocation to Falrin Treeshaper in the library of Dire Maul (west wing). You need a Crescent Key to reach him.",DIREMAUL,
            {items={I(18249,nil,"Crescent Key: opens the Dire Maul library. One in the group is enough (or a rogue).",{optional=true})}}),
        Step(8949,"Falrin's Vendetta","Falrin Treeshaper · Dire Maul library",
            "Bring Falrin 25 Ogre Warbeads from the ogres of Dire Maul or Blackrock Spire.",DIREMAUL,
            {items={I(21982,25,"Ogres of Dire Maul and Blackrock Spire")},
                rewards={R(22149,"Beads of Ogre Mojo",3,true),R(22150,"Beads of Ogre Might",3,true)}}),
        Step(8950,"The Instigator's Enchantment","Falrin Treeshaper · Dire Maul library",
            "Bring Falrin a Jeering Spectre's Essence (Eldreth spirits in Dire Maul West), 4 Dark Runes and 8 Large Brilliant Shards.",DIREMAUL,
            {items={I(22224,1,"Eldreth spirits, Dire Maul West"),I(20520,4,"Scholomance and the Auction House"),
                I(14344,8,"Enchanting or the Auction House")}}),
        Step(9015,"The Challenge","Falrin Treeshaper · Dire Maul library",
            "In Blackrock Depths, plant the Banner of Provocation in the Ring of the Law while High Justice Grimstone reads your sentence. Kill Theldren and his gladiators (healer first) and bring the Top Piece of Lord Valthalak's Amulet to Anthion.",BRD),
    }
end

-- Class branch of the last stage: first relic and spirit, then second relic and spirit.
local RELICS={
    {comp=8962,more=8986,item=22226,where="Silithid near Hive'Regal, Silithus",name="Druidical Remains",objective="Bring Bodley Druidical Remains from the silithid around Hive'Regal in south-east Silithus. Go with a group.",map=HIVE_REGAL},
    {comp=8963,more=8985,item=22227,where="Frostmaul giants, Frostwhisper Gorge, Winterspring",name="Starbreeze Village Relic",objective="Bring Bodley the Starbreeze Village Relic from the Frostmaul giants in Frostwhisper Gorge, Winterspring.",map=FROSTWHISPER},
    {comp=8964,more=8987,item=22228,where="Scarlet Praetorians, Tyr's Hand",name="Brilliant Sword of Zealotry",objective="Bring Bodley the Brilliant Sword of Zealotry from the Scarlet Praetorians at Tyr's Hand, Eastern Plaguelands.",map=TYRS_HAND},
    {comp=8965,more=8988,item=22229,where="Ghosts on Purgation Isle, Hillsbrad Foothills",name="Soul Ashes of the Banished",objective="Bring Bodley the Soul Ashes of the Banished from the ghosts on Purgation Isle, Hillsbrad Foothills.",map=PURGATION},
}
local SPIRITS={
    {left=8966,right=8989,objective="In Lower Blackrock Spire, clear War Master Voone's room, light the Brazier of Beckoning and kill Mor Grayhoof.",map=BRM},
    {left=8967,right=8990,objective="In Dire Maul East, clear Alzzin the Wildshaper's room, light the Brazier of Beckoning and kill Isalien.",map=DIREMAUL},
    {left=8968,right=8991,objective="In Stratholme (Scarlet side), clear Balnazzar's room, light the Brazier of Beckoning and kill Jarien and Sothos.",map=STRAT},
    {left=8969,right=8992,objective="In Scholomance, clear Ras Frostwhisper's room, light the Brazier of Beckoning and kill Kormok.",map=SCHOLO},
}
-- relic/spirit index 1 Druidical+Grayhoof, 2 Starbreeze+Isalien, 3 Sword+Jarien, 4 Ashes+Kormok.
local FIRST={DRUID=2,HUNTER=3,MAGE=1,PALADIN=4,PRIEST=4,ROGUE=3,SHAMAN=4,WARLOCK=2,WARRIOR=1}
local SECOND={DRUID=1,HUNTER=4,MAGE=3,PALADIN=1,PRIEST=3,ROGUE=2,SHAMAN=1,WARLOCK=4,WARRIOR=2}

local function ClassList(map,index)
    local list={}
    for _,class in ipairs(CLASSES) do if map[class]==index then list[#list+1]=class end end
    return table.concat(list,",")
end

local function HelmSteps(side)
    local A_=side.faction=="Alliance"
    local steps={
        Step(8960,"Bodley's Unfortunate Fate",side.giver,
            "In Blackrock Mountain, near the entrance to Blackrock Spire, use the Extra-Dimensional Ghost Revealer to find the ghost of Bodley.",BRM),
        Step(8961,"Three Kings of Flame","Bodley · Blackrock Mountain",
            "Bring Bodley the Incendicite of Incendius (Lord Incendius, Blackrock Depths), the Ember of Emberseer (Pyroguard Emberseer, Upper Blackrock Spire), the Ash of Asharell (Executor Asharell, Burning Steppes) and a Hallowed Brazier (Argent Dawn quartermaster, Honored).",ASHARELL,
            {note="Executor Asharell is new in Forever: a level 62 elite in a cave in southern Burning Steppes, above the black dragonkin camp on the road to Redridge. Bring five players; the Ash drops for everyone.",
            gold=127,goldAbout=true,items={I(21987,1,"Lord Incendius, Blackrock Depths"),I(21988,1,"Pyroguard Emberseer, Upper Blackrock Spire"),
                I(279415,1,"Executor Asharell, Burning Steppes"),I(22014,1,"Argent Dawn quartermaster, Light's Hope Chapel (Honored, about 127 gold)"),
                I(12344,nil,"Seal of Ascension: opens Upper Blackrock Spire. One in the group is enough.",{optional=true})}}),
    }
    for i,relic in ipairs(RELICS) do
        steps[#steps+1]=Step(relic.comp,"Components of Importance","Bodley · Blackrock Mountain",relic.objective,relic.map,{cls=ClassList(FIRST,i),items={I(relic.item,1,relic.where)}})
    end
    for i,spirit in ipairs(SPIRITS) do
        steps[#steps+1]=Step(spirit.left,"The Left Piece of Lord Valthalak's Amulet","Bodley · Blackrock Mountain",spirit.objective.." Bring the Left Piece to Bodley.",spirit.map,{cls=ClassList(FIRST,i)})
    end
    steps[#steps+1]=Step(8970,"I See Alcaz Island In Your Future...","Bodley · Blackrock Mountain",
        "Bring Bodley 20 Bloodkelp from the Strashaz nagas on Alcaz Island, Dustwallow Marsh. Two or three players make it easy.",ALCAZ_NAGA,
        {items={I(22094,20,"Strashaz nagas, Alcaz Island")}})
    for i,relic in ipairs(RELICS) do
        steps[#steps+1]=Step(relic.more,"More Components of Importance","Bodley · Blackrock Mountain",relic.objective,relic.map,{cls=ClassList(SECOND,i),items={I(relic.item,1,relic.where)},
            rewards={R(22192,"Bloodkelp Elixir of Dodging",1,true),R(22193,"Bloodkelp Elixir of Resistance",1,true)}})
    end
    for i,spirit in ipairs(SPIRITS) do
        steps[#steps+1]=Step(spirit.right,"The Right Piece of Lord Valthalak's Amulet","Bodley · Blackrock Mountain",spirit.objective.." Bring the Right Piece to Bodley.",spirit.map,{cls=ClassList(SECOND,i)})
    end
    steps[#steps+1]=Step(8994,"Final Preparations","Bodley · Blackrock Mountain",
        "Bring Bodley 40 Blackrock Bracers from the orcs of Blackrock Spire and a Flask of Supreme Power.",BRM,
        {items={I(22138,40,"Orcs of Blackrock Spire"),I(13512,1,"Alchemy or the Auction House")}})
    steps[#steps+1]=Step(8995,"Mea Culpa, Lord Valthalak","Bodley · Blackrock Mountain",
        "In Upper Blackrock Spire, kill The Beast, light the Brazier of Beckoning in his room and kill Lord Valthalak. Then use Lord Valthalak's Amulet on his corpse and speak with his spirit. If you leave without doing that, you have to summon him again.",BRM,
        {items={I(12344,nil,"Seal of Ascension: opens Upper Blackrock Spire. One in the group is enough.",{optional=true})}})
    steps[#steps+1]=Step(8996,"Return to Bodley","Spirit of Lord Valthalak · Upper Blackrock Spire",
        "Return to Bodley. He gives you the Brazier of Invocation, which summons the chain's bosses again.",BRM,
        {rewards={{id=22057,name="Brazier of Invocation",choice=false,quality=4,tags={}}}})
    steps[#steps+1]=Step(A_ and 8997 or 8998,"Back to the Beginning","Bodley · Blackrock Mountain",
        "Tell "..side.who.." what happened.",side.map)
    return steps
end

local STAGES={
    {key="bracers",name="An Earnest Proposition",effort="Long",slots={"wrist"},gold=20,
        items={Alliance={I(21928,15,"Bears and frostsabers of Winterspring")},Horde={I(22381,15,"Spiders and scorpids of Silithus")}},
        objective={Alliance="Bring Deliana your Dungeon Set 1 bracers, 15 Winterspring Blood Samples and 20 gold.",
                   Horde="Bring Mokvar your Dungeon Set 1 bracers, 15 Silithus Venom Samples and 20 gold."},
        note={Alliance="The blood samples drop from the bears and frostsabers of Winterspring.",
              Horde="The venom samples drop from the spiders and scorpids of Silithus."},
        steps=function() return {} end},
    {key="belt",name="Just Compensation",effort="Long",slots={"waist","hands"},
        objective="Hand in your Dungeon Set 1 belt and gloves.",steps=BeltSteps},
    {key="legs",name="Anthion's Parting Words",effort="Long",slots={"feet","legs","shoulder"},
        objective="Hand in your Dungeon Set 1 boots, legs and shoulders.",steps=LegsSteps},
    {key="helm",name="Saving the Best for Last",effort="Long",slots={"head","chest"},
        objective="Hand in your Dungeon Set 1 helm and chest.",steps=HelmSteps},
}

local quests={}
for part,stage in ipairs(STAGES) do
    for _,side in ipairs(SIDES) do
        local steps=stage.steps(side)
        for _,class in ipairs(CLASSES) do
            local ids=HAND_INS[stage.key][class]
            local id=side.faction=="Alliance" and ids[1] or ids[2]
            local objective=type(stage.objective)=="table" and stage.objective[side.faction] or stage.objective
            local note=type(stage.note)=="table" and stage.note[side.faction] or ""
            quests[#quests+1]={id=id,name=stage.name,giver=side.giver,objective=objective,min=58,
                faction=side.faction,cls=class,map=side.map,drop=false,flags={},note=note,
                chain={},effort=stage.effort,prequests=steps,followups={},rewards={},inlineOnly=false,
                part=part,parts=#STAGES,slots=stage.slots,gold=stage.gold,items=stage.items and stage.items[side.faction] or {}}
        end
    end
end

-- What to have ready, with where it comes from (Prep tab).
local access={
    {faction="Alliance",itemID=21928,name="15 Winterspring Blood Samples",objective="From the bears and frostsabers of Winterspring.",map={1452,49,13}},
    {faction="Horde",itemID=22381,name="15 Silithus Venom Samples",objective="From the spiders and scorpids of Silithus.",map={1451,45,45}},
    {itemID=22338,name="25 Volcanic Ash",objective="From the lava pools of the Burning Steppes.",map=ASH},
    {itemID=21937,name="Scorched Ectoplasm",objective="Tortured Druids and Sentinels at Southwind Village, Silithus. Kill them next to the distiller.",map=SOUTHWIND},
    {itemID=21936,name="Frozen Ectoplasm",objective="Anguished and Suffering Highborne at the Ruins of Kel'Theril, Winterspring.",map=KELTHERIL},
    {itemID=21935,name="Stable Ectoplasm",objective="Ghosts and banshees in the Eastern Plaguelands; Northdale has many.",map=NORTHDALE},
    {itemID=21939,name="Fel Elemental Rod",objective="Sold by the imp Vi'el in Darkwhisper Gorge, Winterspring, for 40 gold.",map=VIEL},
    {itemID=22014,name="Hallowed Brazier",objective="Argent Dawn quartermaster at Light's Hope Chapel. Needs Honored with the Argent Dawn.",map=LIGHTSHOPE_QM},
    {itemID=279415,name="Ash of Asharell",objective="Executor Asharell, level 62 elite in a cave in southern Burning Steppes. Group of five.",map=ASHARELL},
    {itemID=18249,name="Crescent Key",objective="Dire Maul: needed for the library (Falrin Treeshaper). From Pusillin in Dire Maul East."},
    {itemID=12344,name="Seal of Ascension",objective="Key for Upper Blackrock Spire (Emberseer, The Beast, Lord Valthalak)."},
    {itemID=13512,name="Flask of Supreme Power",objective="Alchemy or the Auction House. Needed for Final Preparations."},
}

local prepItems={
    {id=21928,name="Winterspring Blood Sample",count=15,faction="Alliance"},
    {id=22381,name="Silithus Venom Sample",count=15,faction="Horde"},
    {id=16006,name="Delicate Arcanite Converter",count=1},
    {id=16203,name="Greater Eternal Essence",count=4},
    {id=13423,name="Stonescale Oil",count=10},
    {id=22338,name="Volcanic Ash",count=25},
    {id=11371,name="Dark Iron Bar",count=3},
    {id=12810,name="Enchanted Leather",count=20},
    {id=14342,name="Mooncloth",count=3},
    {id=15407,name="Cured Rugged Hide",count=4},
    {id=21982,name="Ogre Warbeads",count=25},
    {id=22224,name="Jeering Spectre's Essence",count=1},
    {id=20520,name="Dark Rune",count=4},
    {id=14344,name="Large Brilliant Shard",count=8},
    {id=21987,name="Incendicite of Incendius",count=1},
    {id=21988,name="Ember of Emberseer",count=1},
    {id=279415,name="Ash of Asharell",count=1},
    {id=22014,name="Hallowed Brazier",count=1},
    {id=22094,name="Bloodkelp",count=20},
    {id=22138,name="Blackrock Bracer",count=40},
    {id=13512,name="Flask of Supreme Power",count=1},
}

local prep={
    "Level 58 to start; the dungeon steps are made for level 60.",
    "Before every hand-in, put spare copies of that Dungeon Set 1 piece in the bank: the quest takes every copy in your bags. Enchantments on the old pieces are lost.",
    "You can start with only the bracers and collect the rest of Dungeon Set 1 along the way.",
    "Gold: 20 for the bracers, 40 for the Ectoplasmic Distiller, 40 for the Fel Elemental Rod, and the Hallowed Brazier.",
    "Get Honored with the Argent Dawn before the last part (Hallowed Brazier).",
    "Keys: a Crescent Key for the Dire Maul library and a Seal of Ascension for Upper Blackrock Spire.",
    "Bring extra Goblin Rocket Fuel for the distiller (Mux sells it); each placement uses one.",
    "Group steps: Stratholme (Ysida within 45 minutes, Jarien and Sothos), Dire Maul (library, Warbeads, Isalien), Blackrock Depths (Lord Incendius, Ring of the Law), Blackrock Spire (Emberseer, Mor Grayhoof, Blackrock Bracers, Lord Valthalak), Scholomance (Kormok), and Executor Asharell in the Burning Steppes.",
    "Clear a boss room before you light a Brazier of Beckoning: the summoned spirit fights the whole group.",
    "Each hand-in lets you pick the version of the piece for your spec. You can mix versions.",
}

A.data.areas[#A.data.areas+1]={
    id="t05",kind="chain",name="Tier 0.5",zone="Dungeon Set 2 · Deliana / Mokvar",faction="Both",
    level={58,60},color="c9a0ff",quests=quests,bosses={},access=access,prep=prep,prepItems=prepItems,
}
A.dungeonArt=A.dungeonArt or {}
A.dungeonArt["t05"]={file=131825,aspect=4/3} -- Blackrock Spire, where the chain ends

for key,texts in pairs({
    ["Tier 0.5"]={deDE="Tier 0.5",frFR="Tier 0.5",esES="Tier 0.5",esMX="Tier 0.5",itIT="Tier 0.5",ptBR="Tier 0.5",ruRU="Тир 0.5",koKR="티어 0.5",zhCN="T0.5",zhTW="T0.5"},
    ["Hand-in"]={deDE="Abgabe",frFR="Remise",esES="Entrega",esMX="Entrega",itIT="Consegna",ptBR="Entrega",ruRU="Сдача",koKR="반납",zhCN="上交",zhTW="上交"},
}) do
    for locale,text in pairs(texts) do
        A.locales[locale]=A.locales[locale] or {}
        A.locales[locale][key]=A.locales[locale][key] or text
    end
end
