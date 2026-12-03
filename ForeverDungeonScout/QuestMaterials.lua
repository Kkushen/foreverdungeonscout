local _, A = ...

-- Materials a quest asks for, shown with have/need counts on its quest row.
-- Counts: forever.warcraftdb.com quest nodes.

if not A.data or not A.data.areas then return end

local MATERIALS={
    -- Gnome Improvement / Nogg's Ring Redo (Gnomeregan ring follow-ups); classic counts.
    [2948]={
        {id=9362,count=1,source="Grime-Encrusted Ring, cleaned at the Sparklematic 5200 in Gnomeregan"},
        {id=2842,count=1,source="Mining or the Auction House"},
        {id=1206,count=1,source="Mining or the Auction House"},
    },
    [2950]={
        {id=9362,count=1,source="Grime-Encrusted Ring, cleaned at the Sparklematic 5200 in Gnomeregan"},
        {id=2842,count=1,source="Mining or the Auction House"},
        {id=1206,count=1,source="Mining or the Auction House"},
    },
    -- The Gordok Ogre Suit (Knot Thimblejack, Dire Maul North); repeatable.
    [5518]={
        {id=14048,count=4,source="Tailoring or the Auction House"},
        {id=8170,count=8,source="Skinning or the Auction House"},
        {id=14341,count=2,source="Trade supply vendors"},
        {id=18240,count=1,source="Ogre Tannin Basket, upstairs in Dire Maul North (above Guard Fengus's room)"},
    },
}
MATERIALS[1193]={
    {id=15994,count=1,source="Engineering or the Auction House"},
    {id=3829,count=2,source="Alchemy or the Auction House"},
}
-- Quests that ask for materials, from the classic quest table's required items (counts as in
-- classic; Forever may differ for a few). Quest-class items given by the quest are left out.
-- A Taste of Flame (brd)
MATERIALS[4022]={{id=10575,count=1}}
-- A Taste of Flame (brd)
MATERIALS[4023]={{id=10575,count=1}}
-- The Spectral Chalice (brd)
MATERIALS[4083]={{id=7910,count=2},{id=3577,count=20},{id=6037,count=10}}
-- The Love Potion (brd)
MATERIALS[4201]={{id=8846,count=4},{id=11405,count=10},{id=11413,count=1}}
-- Libram of Rapidity (dm)
MATERIALS[7483]={{id=18332,count=1},{id=18335,count=1},{id=14344,count=2},{id=12938,count=2}}
-- Libram of Focus (dm)
MATERIALS[7484]={{id=18333,count=1},{id=18335,count=1},{id=14344,count=4},{id=12753,count=2}}
-- Libram of Protection (dm)
MATERIALS[7485]={{id=18334,count=1},{id=18335,count=1},{id=14344,count=2},{id=12735,count=1}}
-- Brutal Armor (rfk)
MATERIALS[1838]={{id=7126,count=15},{id=7127,count=10},{id=3575,count=10},{id=6841,count=1}}
-- Da Voodoo (st)
MATERIALS[8413]={{id=20606,count=2},{id=20607,count=2},{id=20608,count=2}}
-- Forging the Mightstone (st)
MATERIALS[8418]={{id=20606,count=2},{id=20607,count=2},{id=20608,count=2}}
-- Trolls of a Feather (st)
MATERIALS[8422]={{id=20606,count=2},{id=20607,count=2},{id=20608,count=2}}
-- Voodoo Feathers (st)
MATERIALS[8425]={{id=20606,count=2},{id=20607,count=2},{id=20608,count=2}}
-- A Better Ingredient (st)
MATERIALS[9053]={{id=22444,count=1}}
-- Cap of the Scarlet Savant (ubrs)
MATERIALS[5063]={{id=12731,count=1},{id=12735,count=5},{id=12363,count=8},{id=12734,count=5}}
-- Leggings of Arcana (ubrs)
MATERIALS[5067]={{id=12731,count=1},{id=12735,count=5},{id=12360,count=5},{id=12736,count=5}}
-- Breastplate of Bloodthirst (ubrs)
MATERIALS[5068]={{id=12731,count=1},{id=12735,count=10},{id=12360,count=5},{id=12753,count=5}}
-- Breastplate of the Chromatic Flight (ubrs)
MATERIALS[5166]={{id=12871,count=1},{id=12607,count=10},{id=12938,count=10},{id=12735,count=10}}
-- Legplates of the Chromatic Defier (ubrs)
MATERIALS[5167]={{id=12871,count=1},{id=12607,count=10},{id=12938,count=10},{id=12753,count=5}}
-- Lore for a Price (uldaman)
MATERIALS[2199]={{id=2842,count=5}}
A.questMaterials=MATERIALS

for _,area in ipairs(A.data.areas) do
    for _,q in ipairs(area.quests or {}) do
        if MATERIALS[q.id] and not q.items then q.items=MATERIALS[q.id] end
        -- Lead-ins and follow-ups ask for materials too (the Chromatic and Pip quests).
        for _,list in ipairs({q.prequests or {},q.followups or {}}) do
            for _,step in ipairs(list) do
                if step.id and MATERIALS[step.id] and not step.items then step.items=MATERIALS[step.id] end
            end
        end
    end
end
