local _, A = ...

-- Full-clear routes, in the order players kill the bosses (taken from recorded runs:
-- e.g. Ragefire Chasm goes Bazzalan before Jergosh). Optional encounters can be skipped.
A.bossOrder={
    stockades={1696,1663,1666,1717,1716,1720},
    rfc={11517,11520,11519,11518},
    deadmines={644,3586,643,642,1763,646,647,639,645},
    wc={3671,3653,3669,3670,5912,3674,3673,5775,3654},
    sfk={3914,3886,3887,4278,4279,3872,4274,3927,4275},
    bfd={4887,4831,6243,12902,4830,4832,4829},
    gnomer={7361,7079,6235,6229,7800,6228},
    rfk={4424,4428,4438,4420,6168,4422,4425,4421},
    sm={3983,6488,6489,6490,4543,3974,6487,3975,4542,3977,3976},
    rfd={7355,7357,7356,8567,7354,7358},
    uldaman={6906,6908,6907,6910,7228,4854,7206,7291,2748},
    zf={8127,10080,7271,7274,7275,10081,7796,7267,7273,10082},
    mara={13282,12258,12236,12237,12225,12203,12201,13596,13601},
    st={8580,5713,5716,5715,5717,5714,5712,8443,5710,5711,5721,5720,5719,5722,5709},
    brd={9025,9018,9319,9027,9028,9029,9030,9031,9033,9024,9016,9041,9042,9537,9032,181074,8983,9499,8923,9056,9017,9502,161495,8929,9156,169243,9938,9019},
    -- Dire Maul by wing: East, West, then North (guards first on a full clear).
    dm={14327,14349,13280,11490,11492,16097,11487,11467,11489,11488,14506,11496,11486,14321,14323,14326,14322,14325,11501,14324,179564},
    lbrs={9196,9237,9596,9219,9217,9218,9718,9236,10376,10596,10584,10220,9736,10268,9568},
    scholo={11622,10508,16118,10901,11261,10432,10433,10505,14516,10507,10506,10503,10504,10502,1853},
    strat={10437,10436,10438,10435,10809,10439,10440,10516,11143,10393,11120,10558,10808,10997,11058,11032,10811,181083,10813},
    ubrs={10509,9816,10264,10899,10429,10339,10430,10363},
    ["new-1"]={250483,250660,256035,250631,256097,250657},
    ["new-2"]={260322,260325,260326},
    ["new-3"]={247126,245999,246008,246003,246016,246017,246020},
    ["new-4"]={270884,270883,270885,270886},
    ["new-5"]={258966,258972,259281,258964,264773,258968},
    ["new-6"]={256236,255997,257016},
    ["new-7"]={247206,247198,247195,247231,247209,247207,247234},
    ["new-8"]={253201,261974,262297,261811,272561,261812,261813,262081,261809,262127},
}

-- Notable boss abilities by NPC id.
A.bossAbilities={
    [11517]={"Cleave"},
    [11520]={"Fire Nova","Uppercut"},
    [11518]={"Immolate","Curse of Weakness"},
    [11519]={"Sinister Strike","Deadly Poison"},
    [3671]={"Healing Touch","Lightning Bolt","Sleep","Thorns Aura"},
    [3669]={"Druid's Slumber","Cobrahn Serpent Form"},
    [3670]={"Thunderclap","Sleep"},
    [3673]={"Sleep"},
    [3674]={"Chained Bolt"},
    [5775]={"Grasping Vines"},
    [3654]={"Thundercrack","Terrify","Naralex's Nightmare"},
}

-- Wings: dungeons you usually run in parts. A boss can sit in more than one wing
-- (The Unforgiven is on most Living and Undead runs in Stratholme).
A.bossWings={
    dm={
        {key="east",label="East",bosses={14354,11490,13280,14327,14349,11492,16097}},
        {key="west",label="West",bosses={11489,11488,11487,11467,11496,11486,14506}},
        {key="north",label="North",bosses={14321,14322,14323,14324,14325,14326,11501,179564}},
    },
    strat={
        {key="living",label="Living",bosses={10393,10558,10808,11032,11120,11058,10997,10811,10813,11143,10516,181083}},
        {key="undead",label="Undead",bosses={10516,10809,10435,10436,10437,10438,10439,10440,11143}},
    },
    sm={
        {key="graveyard",label="Graveyard",bosses={3983,4543,6488,6489,6490}},
        {key="library",label="Library",bosses={3974,6487}},
        {key="armory",label="Armory",bosses={3975}},
        {key="cathedral",label="Cathedral",bosses={4542,3976,3977}},
    },
}

function A.CurrentWing(area)
    local wings=area and A.bossWings[area.id]
    local key=wings and A.db and A.db.bossWing and A.db.bossWing[area.id]
    if not key then return nil end
    for _,wing in ipairs(wings) do if wing.key==key then return wing end end
end

function A.OrderedBosses(area)
    local result,rank,original={},{},{}
    for i,id in ipairs(A.bossOrder[area.id] or {}) do rank[id]=i end
    -- Quest enemies of one faction ("faction" on the boss) only show for that faction.
    local myFaction=UnitFactionGroup and UnitFactionGroup("player")
    for _,boss in ipairs(area.bosses or {}) do
        if not (boss.faction and myFaction and boss.faction~=myFaction) then
            result[#result+1]=boss
            original[boss]=#result
        end
    end
    -- Sorted by boss level (live, learned or guide level); the route order and the data order break ties.
    local levels={}
    for _,boss in ipairs(result) do
        local level=(A.BossLevel and A.BossLevel(boss)) or tonumber(boss.level)
        if type(level)=="number" and level<1 then level=999 end -- skull level
        levels[boss]=level or 1000
    end
    table.sort(result,function(a,b)
        local la,lb=levels[a],levels[b]
        if la~=lb then return la<lb end
        local left,right=rank[a.id] or 1000,rank[b.id] or 1000
        if left~=right then return left<right end
        return original[a]<original[b]
    end)
    return result
end

