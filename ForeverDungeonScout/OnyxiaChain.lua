local _, A = ...
local L = A.L

-- Onyxia attunement (Drakefire Amulet) on the Quests tab of Onyxia's Lair, shown like the
-- Tier 0.5 chain: numbered parts, each ending with a hand-in, every step spelled out.
-- Quest ids: forever.warcraftdb.com quest nodes (Classic ids, still on Forever). Steps and
-- coordinates: wowforeverguides.com (Forever coordinates as reported there), classic NPC
-- spawns where it gives none. Every raider needs their own amulet in the bags to enter.

if not A.data or not A.data.raids then return end

local function Step(id,name,giver,objective,map,extra)
    local s={id=id,name=name,giver=giver,objective=objective,map=map,min=55,faction="Both",cls="",
        rewards={},chain={},prequests={},followups={},note="",items={}}
    for k,v in pairs(extra or {}) do s[k]=v end
    return s
end
local function I(id,count,where,extra)
    local item={id=id,count=count,source=where}
    for k,v in pairs(extra or {}) do item[k]=v end
    return item
end
local function R(id,name,quality) return {id=id,name=name,quality=quality or 3,choice=false,tags={}} end

-- uiMapID, x, y
local HELENDIS={1428,85.8,68.9}
local MAXWELL={1428,84.7,69.0}
local RAGGED_JOHN={1428,65.0,23.8}
local SOLOMON={1433,30.0,44.4}
local BOLVAR={1453,80.2,38.3}
local BRD={1428,28,43}
local SQUIRE_ROWE={1429,32.1,49.7}
local HALEH={1452,54.5,51.2}
local GORETOOTH={1418,5.8,47.5}
local BRM={1428,31,38}
local THRALL={1454,31.7,37.8}
local REXXAR={1443,47,45}
local MYRANDA={1422,50.8,77.8}
local EMBERSTRIFE={1445,56.7,87.7}
local SCRYER={1452,59.5,76.5}
local SOMNUS={1435,85,52}
local CHRONALIS={1446,64.5,50}
local AXTROZ={1437,85,46}

local DRAKEFIRE=R(16309,"Drakefire Amulet",3)

local ALLIANCE={
    {name="The True Masters",id=4224,giver="Marshal Maxwell · Burning Steppes",map=MAXWELL,min=48,
        objective="Find Ragged John in his cave north of Blackrock Mountain in the Burning Steppes, hear him out, and return to Marshal Maxwell.",
        steps={
            Step(4182,"Dragonkin Menace","Helendis Riverhorn · Morgan's Vigil, Burning Steppes","Kill 15 Black Broodlings, 10 Black Dragonspawn, 4 Black Wyrmkin and a Black Drake in the Burning Steppes.",HELENDIS,{min=48}),
            Step(4183,"The True Masters","Helendis Riverhorn · Morgan's Vigil, Burning Steppes","Take Helendis's letter to Magistrate Solomon in Lakeshire, Redridge Mountains.",SOLOMON,{min=48}),
            Step(4184,"The True Masters","Magistrate Solomon · Lakeshire","Bring Solomon's plea to Highlord Bolvar Fordragon in Stormwind Keep.",BOLVAR,{min=48}),
            Step(4185,"The True Masters","Highlord Bolvar Fordragon · Stormwind Keep","Speak with Lady Katrana Prestor next to Bolvar, then with Bolvar again.",BOLVAR,{min=48}),
            Step(4186,"The True Masters","Highlord Bolvar Fordragon · Stormwind Keep","Bring Bolvar's decree back to Magistrate Solomon in Lakeshire.",SOLOMON,{min=48}),
            Step(4223,"The True Masters","Magistrate Solomon · Lakeshire","Speak with Marshal Maxwell at Morgan's Vigil in the Burning Steppes.",MAXWELL,{min=48}),
        }},
    {name="Jail Break!",id=4322,giver="Marshal Windsor · Blackrock Depths",map=BRD,min=50,
        objective="Free Marshal Windsor from the Detention Block in Blackrock Depths, protect him on the way out, and report to Marshal Maxwell.",
        note="Windsor needs the notes from step 4 before the escort; the whole group can do the escort together.",
        steps={
            Step(4241,"Marshal Windsor","Marshal Maxwell · Morgan's Vigil, Burning Steppes","Find Marshal Windsor in the Detention Block of Blackrock Depths.",BRD,{min=48}),
            Step(4242,"Abandoned Hope","Marshal Windsor · Blackrock Depths","Give Marshal Maxwell the bad news.",MAXWELL,{min=48}),
            Step(4264,"A Crumpled Up Note","Drop · Blackrock Depths","Loot the Crumpled Up Note from the Dark Iron dwarves in Blackrock Depths and bring it to Marshal Windsor.",BRD,{min=50,drop=true}),
            Step(4282,"A Shred of Hope","Marshal Windsor · Blackrock Depths","Get Windsor's Lost Information from Golem Lord Argelmach and General Angerforge in Blackrock Depths.",BRD,{min=50}),
        }},
    {name="The Great Masquerade",id=6403,giver="Squire Rowe · Stormwind gates",map=SQUIRE_ROWE,min=50,
        objective="Escort Reginald Windsor through Stormwind to Highlord Bolvar Fordragon and stay with him until the end. If it goes wrong, speak to Squire Rowe to call Windsor again.",
        steps={
            Step(6402,"Stormwind Rendezvous","Marshal Maxwell · Morgan's Vigil, Burning Steppes","Speak with Squire Rowe at the gates of Stormwind.",SQUIRE_ROWE,{min=50}),
        }},
    {name="Drakefire Amulet",id=6502,giver="Haleh · Mazthoril, Winterspring",map=HALEH,min=50,
        objective="In Upper Blackrock Spire, kill General Drakkisath, take the Blood of the Black Dragon Champion and bring it to Haleh.",
        items={I(16663,1,"General Drakkisath, Upper Blackrock Spire"),I(12344,nil,"Seal of Ascension: opens Upper Blackrock Spire. One in the group is enough.",{optional=true})},
        goal=DRAKEFIRE,
        steps={
            Step(6501,"The Dragon's Eye","Highlord Bolvar Fordragon · Stormwind Keep","Find the one who can restore the Fragment of the Dragon's Eye: Haleh, in Mazthoril in Winterspring.",HALEH,{min=50}),
        }},
}

local HORDE={
    {name="For The Horde!",id=4974,giver="Thrall · Orgrimmar",map=THRALL,min=55,
        objective="Kill Warchief Rend Blackhand in Upper Blackrock Spire and bring his head to Thrall.",
        items={I(12630,1,"Warchief Rend Blackhand, Upper Blackrock Spire"),I(12344,nil,"Seal of Ascension: opens Upper Blackrock Spire. One in the group is enough.",{optional=true})},
        steps={
            Step(4903,"Warlord's Command","Warlord Goretooth · Kargath, Badlands","In Lower Blackrock Spire, kill Highlord Omokk, War Master Voone and Overlord Wyrmthalak, and loot the Important Blackrock Documents. Return to Warlord Goretooth.",GORETOOTH,
                {items={I(12562,1,"Lower Blackrock Spire")}}),
            Step(4941,"Eitrigg's Wisdom","Warlord Goretooth · Kargath, Badlands","Speak with Eitrigg in Orgrimmar, then with Thrall.",THRALL),
        }},
    {name="Emberstrife",id=6570,giver="Emberstrife · Wyrmbog, Dustwallow Marsh",map=EMBERSTRIFE,min=55,
        objective="Wear the Amulet of Draconic Subversion and speak with Emberstrife in his cave in the Wyrmbog, Dustwallow Marsh.",
        steps={
            Step(6566,"What the Wind Carries","Thrall · Orgrimmar","Listen to Thrall.",THRALL),
            Step(6567,"The Champion of the Horde","Thrall · Orgrimmar","Find Rexxar, who wanders the roads of Desolace between the Stonetalon Mountains and Feralas.",REXXAR,
                {note="Rexxar walks up and down the main road of Desolace; follow it north or south until you meet him."}),
            Step(6568,"The Testament of Rexxar","Rexxar · Desolace","Bring Rexxar's letter to Myranda the Hag in the Western Plaguelands.",MYRANDA),
            Step(6569,"Oculus Illusions","Myranda the Hag · Western Plaguelands","Bring Myranda 20 Black Dragonspawn Eyes from the dragonspawn in Blackrock Spire.",MYRANDA,
                {items={I(16786,20,"Black dragonspawn, Blackrock Spire")},rewards={R(16787,"Amulet of Draconic Subversion",1)},
                 note="The Amulet of Draconic Subversion does not work inside Blackrock Spire."}),
        }},
    {name="Ascension...",id=6601,giver="Rexxar · Desolace",map=REXXAR,min=55,
        objective="Take Emberstrife's Dull Drakefire Amulet to Rexxar in Desolace.",
        steps={
            -- Emberstrife gives Scryer, Somnus and Chronalis together; Axtroz comes after them.
            Step(6582,"The Test of Skulls, Scryer","Emberstrife · Wyrmbog, Dustwallow Marsh","Kill Scryer of the blue flight in Mazthoril, Winterspring, and bring Emberstrife his skull.",SCRYER,{parallel=true}),
            Step(6583,"The Test of Skulls, Somnus","Emberstrife · Wyrmbog, Dustwallow Marsh","Kill Somnus of the green flight in the Swamp of Sorrows and bring Emberstrife his skull.",SOMNUS,{parallel=true}),
            Step(6584,"The Test of Skulls, Chronalis","Emberstrife · Wyrmbog, Dustwallow Marsh","Kill Chronalis of the bronze flight outside the Caverns of Time, Tanaris, and bring Emberstrife his skull.",CHRONALIS,{parallel=true}),
            Step(6585,"The Test of Skulls, Axtroz","Emberstrife · Wyrmbog, Dustwallow Marsh","Kill Axtroz of the red flight near Grim Batol, Wetlands, and bring Emberstrife his skull.",AXTROZ),
        }},
    {name="Blood of the Black Dragon Champion",id=6602,giver="Rexxar · Desolace",map=REXXAR,min=55,
        objective="In Upper Blackrock Spire, kill General Drakkisath and bring the Blood of the Black Dragon Champion to Rexxar.",
        items={I(16663,1,"General Drakkisath, Upper Blackrock Spire"),I(12344,nil,"Seal of Ascension: opens Upper Blackrock Spire. One in the group is enough.",{optional=true})},
        goal=DRAKEFIRE,
        steps={}},
}

local quests={}
for _,side in ipairs({{faction="Alliance",parts=ALLIANCE},{faction="Horde",parts=HORDE}}) do
    for part,info in ipairs(side.parts) do
        for _,step in ipairs(info.steps) do step.faction=side.faction end
        quests[#quests+1]={id=info.id,name=info.name,giver=info.giver,objective=info.objective,min=info.min or 55,
            faction=side.faction,cls="",map=info.map,drop=false,flags={},note=info.note or "",chain={},
            prequests=info.steps,followups={},rewards=info.rewards or {},inlineOnly=false,goal=info.goal,
            part=part,parts=#side.parts,items=info.items or {}}
    end
end

for _,raid in ipairs(A.data.raids) do
    if raid.id=="ony" then
        raid.quests=quests
        raid.chain=true
        -- The client's own map of the lair, and Onyxia's portrait (npc 10184).
        raid.uiMap=raid.uiMap or 248
        local boss=raid.bosses and raid.bosses[1]
        if boss and boss.name=="Onyxia" then boss.id=boss.id or 10184 boss.displayId=boss.displayId or 8570 end
    end
end
