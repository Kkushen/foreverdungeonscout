local _, A = ...
-- Blizzard GroupFinderActivity/LFGDungeons, client build 1.60.1.70009.
A.browserDungeons={
 ["rfc"]={{activity=798,lfg=3,min=13,max=18}},
 ["wc"]={{activity=796,lfg=1,min=15,max=24}},
 ["deadmines"]={{activity=799,lfg=5,min=17,max=26}},
 ["sfk"]={{activity=800,lfg=7,min=20,max=30}},
 ["bfd"]={{activity=801,lfg=9,min=24,max=32}},
 ["stockades"]={{activity=802,lfg=11,min=24,max=32}},
 ["gnomer"]={{activity=803,lfg=13,min=29,max=38}},
 ["rfk"]={{activity=804,lfg=15,min=29,max=38}},
 ["sm"]={{activity=805,lfg=nil,min=30,max=38},{activity=827,lfg=nil,min=36,max=44},{activity=828,lfg=nil,min=38,max=46},{activity=829,lfg=nil,min=33,max=41}},
 ["rfd"]={{activity=806,lfg=19,min=37,max=46}},
 ["uldaman"]={{activity=807,lfg=21,min=41,max=51}},
 ["zf"]={{activity=808,lfg=nil,min=44,max=54}},
 ["mara"]={{activity=809,lfg=25,min=46,max=55}},
 ["st"]={{activity=810,lfg=27,min=50,max=60}},
 ["brd"]={{activity=811,lfg=29,min=52,max=60}},
 ["lbrs"]={{activity=812,lfg=31,min=55,max=60}},
 ["ubrs"]={{activity=837,lfg=43,min=59,max=60}},
 ["dm"]={{activity=813,lfg=nil,min=54,max=60},{activity=814,lfg=nil,min=56,max=60},{activity=815,lfg=nil,min=56,max=60}},
 ["strat"]={{activity=816,lfg=nil,min=58,max=60},{activity=1603,lfg=nil,min=58,max=60}},
 ["scholo"]={{activity=797,lfg=2,min=58,max=60}},
 ["new-0"]={{activity=1984,lfg=3273,min=13,max=20}},
 ["new-1"]={{activity=1982,lfg=3272,min=15,max=22}},
 ["new-2"]={{activity=1981,lfg=3274,min=26,max=33}},
 ["new-3"]={{activity=1983,lfg=3271,min=28,max=35}},
}
-- Recommended range shown in the list and used by "For you": Kushen's range from
-- Forever boss levels (tools/dungeon-levels.mjs, shipped as area.level). Blizzard's
-- group-finder activity range (live, then the snapshot above) is only the fallback
-- when no range is known, and is shown in the row tooltip. Wings are merged.
local function ActivityRange(record)
    if C_LFGList and C_LFGList.GetActivityInfoTable then
        local ok,info=pcall(C_LFGList.GetActivityInfoTable,record.activity)
        if ok and info and type(info.minLevel)=="number" and type(info.maxLevelSuggestion)=="number" and info.minLevel>0 and info.maxLevelSuggestion>=info.minLevel then
            return info.minLevel,info.maxLevelSuggestion
        end
    end
    return record.min,record.max
end

function A.BrowserLevelRange(area)
    local low,high
    for _,record in ipairs(A.browserDungeons[area.id] or {}) do
        local a,b=ActivityRange(record)
        if a and b then low=math.min(low or a,a) high=math.max(high or b,b) end
    end
    return low,high
end

function A.DungeonLevelRange(area)
    local level=area.level or {}
    if (level[1] or 0)>0 then return level[1],level[2] or level[1],"guide" end
    local low,high=A.BrowserLevelRange(area)
    if low then return low,high,"blizzard" end
end

function A.DungeonInLevelRange(area,level)
    local low,high=A.DungeonLevelRange(area)
    -- Without any known range a dungeon is not suggested.
    return low~=nil and level>=low and level<=high
end
