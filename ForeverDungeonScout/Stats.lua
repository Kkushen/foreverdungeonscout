local _, A = ...
local EMPTY={}
-- Enchanting materials: dusts, essences, shards and Nexus Crystals. Mobs and bosses don't drop
-- them; they come from disenchanting, which opens a loot window like a corpse does. The item
-- you disenchanted is already counted (at its shard value with disenchant values on), so the
-- shards are not counted again as loot.
local DE_MATS={}
for _,id in ipairs({10940,11083,11137,11176,16204, 10938,10939,10998,11082,11134,11135,11174,11175,16202,16203,
    10978,11084,11138,11139,11177,11178,14343,14344, 20725}) do DE_MATS[id]=true end
local L = A.L
-- Dungeon run tracking and stats queries.

local RESUME=30*60
local STALE=5*60
local LOOT_WINDOW=150
local MIN_RUN=60

local S={bossIndex={},pulls={},lists={},cache=nil}
A.statsRuntime=S

local function Secret(v) return issecretvalue and issecretvalue(v) end
local function Plain(v) if v==nil or Secret(v) then return nil end return v end
local function Now() if time then return time() end return os.time() end
local function Clock() if GetTime then return GetTime() end return Now() end
A.StatsNow=Now

local function Norm(name)
    name=Plain(name)
    if type(name)~="string" then return nil end
    name=name:gsub("%s*·.*$",""):gsub("%s*—.*$",""):lower():gsub("[%s%p]","")
    return name~="" and name or nil
end

local function Pattern(fmt,prefixOnly)
    if type(fmt)~="string" or fmt=="" then return nil end
    if prefixOnly then
        local cut=fmt:find("%%d") or fmt:find("%%%d%$d")
        if not cut then return nil end
        fmt=fmt:sub(1,cut+1)
    end
    local p=fmt:gsub("([%(%)%.%+%-%*%?%[%]%^%$])","%%%1")
    p=p:gsub("%%%d%%%$s","(.+)"):gsub("%%%d%%%$d","(%%d+)")
    p=p:gsub("%%s","(.+)"):gsub("%%d","(%%d+)")
    return "^"..p..(prefixOnly and "" or "$")
end

local function BuildIndexes()
    S.areaById,S.areaByMap,S.raidByMap,S.raidById,S.questArea,S.itemBoss={}, {}, {}, {}, {}, {}
    for _,area in ipairs(A.data.areas or {}) do
        S.areaById[area.id]=area
        if area.kind~="outdoor" and area.instanceMapId then
            S.areaByMap[area.instanceMapId]=S.areaByMap[area.instanceMapId] or {}
            table.insert(S.areaByMap[area.instanceMapId],area)
        end
        for _,q in ipairs(area.quests or {}) do
            if q.id then S.questArea[q.id]=S.questArea[q.id] or area.id end
            for _,follow in ipairs(q.followups or {}) do if follow.id then S.questArea[follow.id]=S.questArea[follow.id] or area.id end end
        end
        for _,boss in ipairs(area.bosses or {}) do
            for _,item in ipairs(boss.loot or {}) do
                if item.id and not S.itemBoss[item.id] then S.itemBoss[item.id]={area=area,boss=boss,item=item} end
            end
        end
    end
    for _,raid in ipairs(A.data.raids or {}) do
        S.raidById[raid.id]=raid
        if raid.mapId then S.raidByMap[raid.mapId]=raid end
    end
    S.bossIndex={}
end

local function BossIndex(area)
    local index=S.bossIndex[area.id]
    if index then return index end
    index={byNpc={},byName={},owner={}}
    for _,boss in ipairs(area.bosses or {}) do
        if boss.id then index.byNpc[boss.id]=boss end
        local names={boss.name}
        if A.BossName then local ok,name=pcall(A.BossName,boss) if ok then names[2]=name end end
        for _,name in ipairs(names) do local n=Norm(name) if n then index.byName[n]=boss end end
        for _,item in ipairs(boss.loot or {}) do
            if item.id then
                local previous=index.owner[item.id]
                index.owner[item.id]=(previous==nil or previous==boss) and boss or false
            end
        end
    end
    S.bossIndex[area.id]=index
    return index
end

local function RunAreas(run)
    local list={}
    local own=S.areaById[run.area]
    if own then list[1]=own end
    for _,area in ipairs(run.map and S.areaByMap[run.map] or {}) do if area~=own then list[#list+1]=area end end
    return list
end

local function FindBoss(run,npcID,name)
    local n=Norm(name)
    for _,area in ipairs(RunAreas(run)) do
        local index=BossIndex(area)
        local boss=(npcID and index.byNpc[npcID]) or (n and index.byName[n])
        if boss then return boss,area end
    end
end

local function OwnerOf(run,itemID)
    for _,area in ipairs(RunAreas(run)) do
        local owner=BossIndex(area).owner[itemID]
        if owner then return owner,area end
    end
end

function A.StatsRequiredBoss(boss)
    return not boss.rare and not boss.questMob and not tostring(boss.name or ""):lower():find("optional",1,true)
end

local function ReadXP()
    local xp=Plain(UnitXP and UnitXP("player"))
    local max=Plain(UnitXPMax and UnitXPMax("player"))
    return type(xp)=="number" and xp or nil,type(max)=="number" and max or 0
end
local function ReadRested()
    local rested=Plain(GetXPExhaustion and GetXPExhaustion())
    return type(rested)=="number" and rested or 0
end
local function ReadMoney()
    local money=Plain(GetMoney and GetMoney())
    return type(money)=="number" and money or nil
end
local function ReadLevel()
    local level=Plain(UnitLevel and UnitLevel("player"))
    return type(level)=="number" and level or nil
end
local function GroupSize()
    local n=Plain(GetNumGroupMembers and GetNumGroupMembers()) or 0
    if type(n)~="number" or n<1 then return 1 end
    return n
end

function A.InitStats()
    FiveeverDungeonGuideDB=FiveeverDungeonGuideDB or {}
    local root=FiveeverDungeonGuideDB
    root.stats=root.stats or {}
    local db=root.stats
    db.runs=db.runs or {}
    db.quests=db.quests or {}
    db.chars=db.chars or {}
    db.names=db.names or {}
    db.encounters=db.encounters or {}
    db.nextId=db.nextId or 1
    -- 1.12.44: Barrow Deeps and Hyjal Summit know their instance IDs now; runs saved under the
    -- bare map key move to the raid, so the Stats page shows one entry per raid.
    if not db.idLogs1246 then -- leftovers of the instance-ID splitting (off since 1.9.8)
        db.idLogs1246=true
        for _,run in pairs(db.runs) do run.idLog=nil end
        if db.current then db.current.idLog=nil end
    end
    if not db.raidKeys1244 then
        db.raidKeys1244=true
        local move={["map:3052"]="raid:barrow",["map:2981"]="raid:hyjal"}
        for _,run in pairs(db.runs) do if move[run.area] then run.area=move[run.area] end end
        if db.current and move[db.current.area] then db.current.area=move[db.current.area] end
        for _,entry in pairs(db.entries or {}) do if move[entry.area] then entry.area=move[entry.area] end end
        for old,new in pairs(move) do
            if db.names[old] then db.names[new]=db.names[new] or db.names[old] db.names[old]=nil end
        end
    end
    if not db.mapKeys1300 then
        db.mapKeys1300=true
        local byMap={}
        for _,area in ipairs(A.data.areas or {}) do if area.instanceMapId then byMap["map:"..area.instanceMapId]=area.id end end
        for _,run in pairs(db.runs) do if byMap[run.area] then run.area=byMap[run.area] end end
        if db.current and byMap[db.current.area] then db.current.area=byMap[db.current.area] end
    end
    A.statsDB=db
    local _,class=UnitClass("player")
    local race=UnitRace and select(2,UnitRace("player"))
    local old=db.chars[A.charKey or "?"]
    local first=Plain(UnitName("player"))
    db.chars[A.charKey or "?"]={name=first,fullName=A.StatsFullName(first) or (old and old.fullName),realm=GetRealmName and GetRealmName() or nil,class=Plain(class),
        race=Plain(race),level=ReadLevel(),seen=Now()}
    -- No full name yet: ask for the guild roster once, which lists it.
    if not db.chars[A.charKey or "?"].fullName and IsInGuild and IsInGuild() then
        local request=C_GuildInfo and C_GuildInfo.GuildRoster or GuildRoster
        if request then pcall(request) end
    end
    -- Once: take the disenchant shards out of the runs recorded before they were left out.
    if not db.deMatsFixed then
        db.deMatsFixed=true
        local list={db.current}
        for _,run in ipairs(db.runs) do list[#list+1]=run end
        for _,run in pairs(list) do
            if type(run)=="table" and type(run.got)=="table" then
                for id,entry in pairs(run.got) do
                    if DE_MATS[tonumber(id)] then
                        local q=type(entry)=="table" and entry.q
                        if q and type(run.quality)=="table" and run.quality[q] then
                            run.quality[q]=math.max(0,run.quality[q]-(entry.count or 0))
                        end
                        run.got[id]=nil
                    end
                end
            end
        end
    end
    BuildIndexes()
    S.xp,S.xpMax=ReadXP()
    S.rested=ReadRested()
    S.money=ReadMoney()
    if A.StatsDataChanged then A.StatsDataChanged() end
end

-- Forever characters have a first name and a surname ("Kushen Moon"), and UnitName gives only
-- the first. Any name the client offers that starts with it and is longer is the full name.
local function LongerName(first,candidate)
    candidate=Plain(candidate)
    if type(first)~="string" or type(candidate)~="string" then return nil end
    candidate=candidate:gsub("%-[^%-]*$","")
    if #candidate>#first and candidate:sub(1,#first)==first then return candidate end
end
function A.StatsFullName(first)
    for _,read in ipairs({
        function() return UnitNameUnmodified and UnitNameUnmodified("player") end,
        function() return UnitFullName and UnitFullName("player") end,
        function() return GetUnitName and GetUnitName("player",true) end,
    }) do
        local ok,name=pcall(read)
        local full=ok and LongerName(first,name)
        if full then return full end
    end
end
-- The guild roster lists the full name; your own line is found by your GUID.
local rosterScanned=0
local function LearnNameFromGuild()
    local me=A.statsDB and A.statsDB.chars[A.charKey or "?"]
    if not me or me.fullName or not (IsInGuild and IsInGuild() and GetNumGuildMembers and GetGuildRosterInfo) then return end
    local now=GetTime and GetTime() or 0
    if now-rosterScanned<60 then return end
    rosterScanned=now
    local guid=UnitGUID("player")
    for i=1,GetNumGuildMembers() or 0 do
        local member={GetGuildRosterInfo(i)}
        if member[17]==guid then
            me.fullName=LongerName(me.name,member[1])
            if me.fullName and A.StatsDataChanged then A.StatsDataChanged() end
            return
        end
    end
end

local changedQueued=false
local function RedrawStats()
    changedQueued=false
    local page=A.frame and A.frame.statsPage
    if not (page and page:IsShown() and A.RefreshStats) then return end
    if InCombatLockdown and InCombatLockdown() then S.redrawAfterCombat=true return end
    A.RefreshStats()
end
function A.StatsChanged()
    if changedQueued then return end
    local page=A.frame and A.frame.statsPage
    if not (page and page:IsShown()) then return end
    if InCombatLockdown and InCombatLockdown() then S.redrawAfterCombat=true return end
    if C_Timer and C_Timer.After then changedQueued=true C_Timer.After(5,RedrawStats) else RedrawStats() end
end

function A.StatsCurrent() return A.statsDB and A.statsDB.current end
local function Tracking() return A.statsDB and A.db and A.db.statsTracking~=false end

function A.RunSeconds(run,now)
    local active=run.active or 0
    if run.enter and not run.left then active=active+math.max(0,(now or Now())-run.enter) end
    return active
end

local function Where()
    local inside,kind=IsInInstance()
    if Secret(inside) or Secret(kind) then return nil,"secret" end
    if not inside or (kind~="party" and kind~="raid") then return nil end
    local name,_,_,_,_,_,_,mapID=GetInstanceInfo()
    name,mapID=Plain(name),Plain(mapID)
    if type(mapID)~="number" then return nil,"secret" end
    local key
    local candidates=S.areaByMap[mapID]
    if candidates then key=candidates[1].id
    elseif S.raidByMap[mapID] then key="raid:"..S.raidByMap[mapID].id
    else
        local n=Norm(name)
        for _,area in ipairs(A.data.areas or {}) do
            if n and area.kind~="outdoor" and (Norm(area.name)==n or Norm(A.AreaName(area))==n) then key=area.id break end
        end
        key=key or ("map:"..mapID)
    end
    return {key=key,map=mapID,name=type(name)=="string" and name or nil,kind=kind}
end

local function KillFor(run,key)
    for _,kill in ipairs(run.bosses) do if kill.key==key then return kill end end
end

local function LastKillAt(run)
    local last
    for _,kill in ipairs(run.bosses) do if not last or kill.at>last then last=kill.at end end
    return last
end

function A.RunBossCount(run)
    local area=S.areaById and S.areaById[run.area]
    local total,killed=0,0
    if area then
        for _,boss in ipairs(area.bosses or {}) do
            if A.StatsRequiredBoss(boss) then
                total=total+1
                if KillFor(run,"npc:"..boss.id) then killed=killed+1 end
            end
        end
    end
    return killed,total,#(run.bosses or {})
end
function A.RunFullClear(run)
    local killed,total=A.RunBossCount(run)
    return total>0 and killed>=total
end

local prices={}
local function PriceOf(id)
    local price=prices[id]
    if price==nil then
        price=select(11,A.ItemInfo(id))
        if type(price)~="number" then return nil end
        prices[id]=price
    end
    return price
end

S.roster={}
local function ReadRoster()
    local raid=IsInRaid and Plain(IsInRaid())
    local count=Plain(GetNumGroupMembers and GetNumGroupMembers()) or 0
    if type(count)~="number" or count<=1 then return {} end
    local list={}
    for i=1,raid and count or math.min(4,count-1) do
        local unit=(raid and "raid" or "party")..i
        local name,realm=UnitName(unit)
        name,realm=Plain(name),Plain(realm)
        local isMe=Plain(UnitIsUnit and UnitIsUnit(unit,"player"))
        if type(name)=="string" and name~="" and name~=UNKNOWNOBJECT and not isMe then
            local _,class=UnitClass(unit)
            local level=Plain(UnitLevel(unit))
            list[#list+1]={name=(type(realm)=="string" and realm~="") and (name.."-"..realm) or name,class=Plain(class),level=type(level)=="number" and level>0 and level or nil}
        end
    end
    return list
end
local function UpdateRoster()
    local list=ReadRoster()
    if #list>0 then S.roster=list
    elseif (Plain(GetNumGroupMembers and GetNumGroupMembers()) or 0)<=1 then S.roster={} end
end
local function MergeParty(run)
    run.party=run.party or {}
    local roster=ReadRoster()
    if #roster==0 then roster=S.roster or {} end
    for _,member in ipairs(roster) do
        local known
        for _,entry in ipairs(run.party) do if entry.name==member.name then known=entry end end
        if known then
            known.class=known.class or member.class
            if member.level and (not known.level or member.level>known.level) then known.level=member.level end
        elseif #run.party<40 then
            run.party[#run.party+1]={name=member.name,class=member.class,level=member.level}
        end
    end
end

function A.StatsMobColor(mobLevel,myLevel)
    if type(mobLevel)~="number" or type(myLevel)~="number" then return nil end
    if mobLevel<0 then return "red" end
    local diff=mobLevel-myLevel
    if diff>=5 then return "red" elseif diff>=3 then return "orange" elseif diff>=-2 then return "yellow" end
    local gray
    if myLevel<=5 then gray=0
    elseif myLevel<=39 then gray=myLevel-5-math.floor(myLevel/10)
    elseif myLevel<=59 then gray=myLevel-1-math.floor(myLevel/5)
    else gray=myLevel-9 end
    return mobLevel<=gray and "gray" or "green"
end

function A.RunMobsKilled(run)
    return math.max(run.mobs and run.mobs.n or 0,run.kills or 0)
end

local function NewRun(where)
    local db=A.statsDB
    local now=Now()
    local level=ReadLevel()
    local run={id=db.nextId,char=A.charKey,area=where.key,map=where.map,kind=where.kind,
        start=now,enter=now,seen=now,active=0,level=level,levelEnd=level,xpMax=select(2,ReadXP()),
        xp=0,questXP=0,kills=0,money=0,spent=0,questMoney=0,deaths=0,group=GroupSize(),
        bosses={},wipes={},drops={},got={},quality={},rep={},party={},exits=0,
        mobs={n=0,colors={},levels={},elite=0,rare=0}}
    run.realsStart=A.RealsInBags and A.RealsInBags() or nil
    db.nextId=db.nextId+1
    MergeParty(run)
    if where.name then db.names[where.key]=where.name end
    db.current=run
    S.xp,S.xpMax=ReadXP()
    S.rested=ReadRested()
    S.money=ReadMoney()
    return run
end

-- One run is one instance. Zoning back in can land you in a fresh copy (someone reset it, and
-- only the group leader sees the reset message), and Forever hides the unit GUIDs that would
-- tell the copies apart. So each zone-in after a boss kill keeps a checkpoint of the run's
-- counts. A boss can die only once per instance: when one dies again, the run is split at
-- the zone-in where the new instance began, and the earlier part is kept as its own run.
local COUNTS={"xp","restedXP","questXP","kills","money","spent","questMoney","deaths","realsPushed","exits","active"}
local COUNT_MAPS={"quality","rep","wipes"}
local ITEM_MAPS={"got","used","deleted"}
local MAX_VISITS=30
local function DeepCopy(t)
    if type(t)~="table" then return t end
    local c={}
    for k,v in pairs(t) do c[k]=DeepCopy(v) end
    return c
end
local function Checkpoint(run)
    local snap={bosses=#(run.bosses or {}),levelEnd=run.levelEnd,reals=A.RealsInBags and A.RealsInBags() or nil}
    for _,k in ipairs(COUNTS) do snap[k]=run[k] end
    for _,k in ipairs(COUNT_MAPS) do snap[k]=DeepCopy(run[k]) end
    for _,k in ipairs(ITEM_MAPS) do snap[k]=DeepCopy(run[k]) end
    snap.drops=DeepCopy(run.drops)
    snap.mobs=DeepCopy(run.mobs)
    return snap
end
local function SubMap(cur,base)
    local out={}
    for k,n in pairs(cur or {}) do
        local d=n-((base and base[k]) or 0)
        if d>0 then out[k]=d end
    end
    return out
end
local function SubItems(cur,base)
    local out
    for id,e in pairs(cur or {}) do
        local b=base and base[id]
        local n=(e.count or 0)-(b and b.count or 0)
        if n>0 then
            local c={count=n,q=e.q,price=e.price}
            for variant,known in pairs(e.links or {}) do
                local had=b and b.links and b.links[variant]
                local m=(known.count or 0)-(had and had.count or 0)
                if m>0 then c.links=c.links or {} c.links[variant]={link=known.link,count=m} end
            end
            out=out or {}
            out[id]=c
        end
    end
    return out
end
-- Takes `base` (an earlier checkpoint) off a run or a later checkpoint.
local function Subtract(t,base)
    for _,k in ipairs(COUNTS) do
        if t[k] or base[k] then t[k]=math.max(0,(t[k] or 0)-(base[k] or 0)) end
    end
    for _,k in ipairs(COUNT_MAPS) do t[k]=SubMap(t[k],base[k]) end
    for _,k in ipairs(ITEM_MAPS) do t[k]=SubItems(t[k],base[k]) end
    t.got=t.got or {}
    local drops={}
    for key,items in pairs(t.drops or {}) do
        local left=SubMap(items,base.drops and base.drops[key])
        if next(left) then drops[key]=left end
    end
    t.drops=drops
    local m,b=t.mobs or {},base.mobs or {}
    t.mobs={n=math.max(0,(m.n or 0)-(b.n or 0)),elite=math.max(0,(m.elite or 0)-(b.elite or 0)),
        rare=math.max(0,(m.rare or 0)-(b.rare or 0)),colors=SubMap(m.colors,b.colors),levels=SubMap(m.levels,b.levels)}
end
local function LinksFor(links,drops)
    local out
    for key,items in pairs(links or {}) do
        for id,link in pairs(items) do
            if drops[key] and drops[key][id] then
                out=out or {}
                out[key]=out[key] or {}
                out[key][id]=link
            end
        end
    end
    return out
end

local function SplitRun(run,index)
    local db=A.statsDB
    run.wingHint=A.StatsRunWing(run) or run.wingHint
    local visit=run.visits[index]
    local snap=visit.snap
    -- The earlier instance: the run as it was when you left it.
    local old={}
    for k,v in pairs(run) do old[k]=v end
    for _,k in ipairs(COUNTS) do old[k]=snap[k] end
    for _,k in ipairs(COUNT_MAPS) do old[k]=snap[k] or {} end
    for _,k in ipairs(ITEM_MAPS) do old[k]=snap[k] end
    old.got=old.got or {}
    old.drops=snap.drops or {}
    old.mobs=snap.mobs
    old.levelEnd=snap.levelEnd or old.levelEnd
    old.bosses={}
    for i=1,snap.bosses do old.bosses[i]=run.bosses[i] end
    old.dropLinks=LinksFor(run.dropLinks,old.drops)
    old.party=DeepCopy(run.party)
    if snap.reals and run.realsStart then old.realsBag=math.max(0,snap.reals-run.realsStart) end
    old.realsStart=nil
    old.visits,old.leftDead,old.announced=nil,nil,nil
    old.enter,old.seen,old.left=nil,nil,visit.left
    old.split=true
    -- The new instance: everything since that zone-in.
    local shift=visit.at-run.start
    run.id=db.nextId
    db.nextId=db.nextId+1
    run.start=visit.at
    Subtract(run,snap)
    local bosses={}
    for i=snap.bosses+1,#run.bosses do
        local kill=run.bosses[i]
        kill.at=math.max(0,(kill.at or 0)-shift)
        bosses[#bosses+1]=kill
    end
    run.bosses=bosses
    run.dropLinks=LinksFor(run.dropLinks,run.drops)
    run.level=snap.levelEnd or run.level
    if snap.reals then run.realsStart=snap.reals end
    run.announced=nil
    run.split=true
    local later={}
    for i=index+1,#run.visits do
        local v=run.visits[i]
        Subtract(v.snap,snap)
        v.snap.bosses=math.max(0,v.snap.bosses-snap.bosses)
        later[#later+1]=v
    end
    run.visits=#later>0 and later or nil
    run.party={}
    MergeParty(run)
    if #run.party==0 then run.party=DeepCopy(old.party) end
    -- Rolls from the earlier instance still credit it.
    for _,roll in pairs(S.rolls or {}) do if roll.run==run and roll.at<visit.at then roll.run=old end end
    A.StatsFinishRun(old,visit.left,true)
    A.StatsDataChanged()
    A.StatsChanged()
    return old
end

-- `kill` is already in the run and its boss just died again: a new instance. Split at the
-- first zone-in after the earlier kill, skipping zone-ins after a release (a corpse run goes
-- back into the same instance). False when there was no zone-in since then.
local function SplitOnRepeat(run,kill)
    local visits=run.visits
    if not visits then return false end
    local killedAt=(run.start or 0)+(kill.at or 0)
    local pick
    for i,v in ipairs(visits) do
        if v.at>killedAt then
            if not v.dead then pick=i break end
            pick=pick or i
        end
    end
    if not pick then return false end
    SplitRun(run,pick)
    return true
end
A.StatsSplitOnRepeat=SplitOnRepeat

-- Two dungeons in one instance map (Lower and Upper Blackrock Spire): a boss of the other
-- dungeon dying after you killed a boss of this one means you went from one into the other.
-- The run is split at the zone-in after the last kill here, and the new part counts for the
-- other dungeon. With no kill of this dungeon's own bosses yet, the run simply moves over.
local function SwitchArea(run,area)
    if not area or area.id==run.area then return end
    local own=S.areaById and S.areaById[run.area]
    if own and run.visits then
        local mine,theirs=BossIndex(own).byNpc,BossIndex(area).byNpc
        local lastOwn
        for _,kill in ipairs(run.bosses or {}) do
            local npc=tonumber((kill.key or ""):match("^npc:(%d+)$"))
            if npc and mine[npc] and not theirs[npc] then lastOwn=kill end
        end
        if lastOwn and SplitOnRepeat(run,lastOwn) then
            A.Say(L["New run: %s."]:format(A.StatsAreaName and A.StatsAreaName(area.id) or area.name or area.id))
        end
    end
    run.area=area.id
    A.StatsChanged()
end

-- The wing a run was in: the only one its bosses belong to; two or more wings mean the whole
-- dungeon (nil). Before the first kill: the door you came through, or the wing you were in
-- when the instance was reset under you.
function A.StatsRunWing(run)
    if not (run and A.bossWings and A.bossWings[run.area]) then return nil end
    local found
    for _,kill in ipairs(run.bosses or {}) do
        local npc=tonumber((tostring(kill.key or "")):match("^npc:(%d+)$"))
        local wing=npc and A.StatsWingOf(run.area,npc)
        if wing and found and wing~=found then return nil,true end
        found=wing or found
    end
    return found or run.trackerWing or run.trackerWingRoom or A.StatsDoorWing(run) or run.wingHint
end
function A.StatsWingLabel(areaID,key)
    for _,wing in ipairs(key and A.bossWings and A.bossWings[areaID] or {}) do if wing.key==key then return L[wing.label] end end
end
-- Bosses killed for display: of the wing you ran, when it was only one.
function A.StatsBossCount(run)
    local killed,total,all=A.RunBossCount(run)
    local key=A.StatsRunWing(run)
    local area=key and S.areaById and S.areaById[run.area]
    if not area then return killed,total,all end
    killed,total=0,0
    for _,wing in ipairs(A.bossWings[run.area]) do
        if wing.key==key then
            local inWing={}
            for _,id in ipairs(wing.bosses) do inWing[id]=true end
            for _,boss in ipairs(area.bosses or {}) do
                if inWing[boss.id] and A.StatsRequiredBoss(boss) then
                    total=total+1
                    if KillFor(run,"npc:"..boss.id) then killed=killed+1 end
                end
            end
        end
    end
    return killed,total,all
end
-- "Dire Maul · North"
function A.StatsRunName(run)
    local name,color,area=A.StatsAreaName(run.area,run)
    local label=A.StatsWingLabel(run.area,A.StatsRunWing(run))
    return label and (name.." · "..label) or name,color,area
end

-- Doors: each wing has its own entrance, and inside nothing tells the wings apart until you
-- see a named room or kill a boss. The spot outside where you zoned in is remembered with the
-- wing that the first boss proves, so the next time the door alone is enough.
do
local DOOR_MAPS={[1444]=true,[1423]=true,[1420]=true} -- Feralas, Eastern Plaguelands, Tirisfal
local DOORS={strat={{wing="living",map=1423,x=27,y=12},{wing="undead",map=1423,x=43,y=19}}}
local function Outside(exact)
    if S.inside or not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition) then return end
    local ok,map=pcall(C_Map.GetBestMapForUnit,"player")
    map=ok and Plain(map)
    if not map or not DOOR_MAPS[map] then return end
    local ok2,pos=pcall(C_Map.GetPlayerMapPosition,map,"player")
    pos=ok2 and Plain(pos)
    local x,y=pos and Plain(pos.x),pos and Plain(pos.y)
    if type(x)~="number" or type(y)~="number" or (x==0 and y==0) then return end
    S.door={map=map,x=x*100,y=y*100,at=Now(),exact=exact or nil}
end
A.StatsReadDoor=Outside
if C_Timer and C_Timer.NewTicker then C_Timer.NewTicker(2,function() if A.statsDB and not S.inside then Outside() end end) end
function A.StatsTakeDoor(run)
    local door=S.door
    if door and A.bossWings and A.bossWings[run.area] and Now()-door.at<90 then run.door={map=door.map,x=door.x,y=door.y,exact=door.exact} end
    S.door=nil
end
function A.StatsDoorWing(run)
    local door=run and run.door
    if not door then return nil end
    -- The Scarlet Monastery doors stand next to each other: only an exact reading counts.
    if run.area=="sm" and not door.exact then return nil end
    local best,wing
    local function Look(list,reach)
        for key,d in pairs(list or {}) do
            if d.map==door.map then
                local far=math.sqrt((d.x-door.x)^2+(d.y-door.y)^2)
                if far<=reach and (not best or far<best) then best,wing=far,d.wing or key end
            end
        end
    end
    Look(A.statsDB and A.statsDB.doors and A.statsDB.doors[run.area],run.area=="sm" and 0.6 or 2)
    if not wing then Look(DOORS[run.area],6) end
    return wing
end
function A.StatsLearnDoor(run,boss)
    local door=run.door
    if not (door and boss and boss.id) or (run.area=="sm" and not door.exact) then return end
    local wing=A.StatsWingOf(run.area,boss.id)
    if not wing then return end
    -- Only the first wing boss says where the door leads.
    for _,kill in ipairs(run.bosses or {}) do
        local npc=tonumber((tostring(kill.key or "")):match("^npc:(%d+)$"))
        if npc and npc~=boss.id and A.StatsWingOf(run.area,npc) then return end
    end
    local db=A.statsDB
    db.doors=db.doors or {}
    db.doors[run.area]=db.doors[run.area] or {}
    db.doors[run.area][wing]={map=door.map,x=door.x,y=door.y}
end
end

-- How long a run needed for what it finished: the whole dungeon, the Gordok Tribute or one
-- wing. Returns seconds and "full", "tribute" or the wing's key.
function A.StatsClearTime(run)
    if A.RunFullClear(run) then return LastKillAt(run),"full" end
    local chest=KillFor(run,"npc:179564")
    if chest then return chest.at,"tribute" end
    local area=S.areaById and S.areaById[run.area]
    local key=A.StatsRunWing(run)
    if not area or not key then return nil end
    for _,wing in ipairs(A.bossWings[run.area]) do
        if wing.key==key then
            local inWing,last,any={},0,false
            for _,id in ipairs(wing.bosses) do inWing[id]=true end
            for _,boss in ipairs(area.bosses or {}) do
                if inWing[boss.id] and A.WingRequired(boss) and not boss.iconItem and boss.id~=179564 then
                    local kill=KillFor(run,"npc:"..boss.id)
                    if not kill then return nil end
                    any=true
                    last=math.max(last,kill.at or 0)
                end
            end
            if any and last>0 then return last,key end
        end
    end
end

-- Dungeons whose wings are separate instances on one map (Dire Maul, Scarlet Monastery): a
-- boss of another wing dying after a kill in this one means a new instance, so the run is
-- split at the zone-in after that kill, the same way.
local WING_SPLIT={dm=true,sm=true}
local function WingOf(areaID,npc)
    local found
    for _,wing in ipairs(A.bossWings and A.bossWings[areaID] or {}) do
        for _,id in ipairs(wing.bosses or {}) do
            if id==npc then
                if found and found~=wing.key then return nil end -- shared by two wings
                found=wing.key
            end
        end
    end
    return found
end
A.StatsWingOf=WingOf
local function SwitchWing(run,boss)
    if run and boss then A.StatsLearnDoor(run,boss) end
    if not (boss and boss.id and WING_SPLIT[run.area] and run.visits) then return end
    local wing=WingOf(run.area,boss.id)
    if not wing then return end
    local lastOther
    for _,kill in ipairs(run.bosses or {}) do
        local npc=tonumber((kill.key or ""):match("^npc:(%d+)$"))
        local other=npc and WingOf(run.area,npc)
        if other then
            if other~=wing then lastOther=kill else lastOther=nil end
        end
    end
    if lastOther and SplitOnRepeat(run,lastOther) then
        local name=A.StatsAreaName and A.StatsAreaName(run.area) or run.area
        for _,w in ipairs(A.bossWings[run.area]) do if w.key==wing then name=name.." · "..L[w.label] end end
        A.Say(L["New run: %s."]:format(name))
    end
end

local COIN_GOLD="|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t"
local COIN_SILVER="|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:2:0|t"
local COIN_COPPER="|TInterface\\MoneyFrame\\UI-CopperIcon:0:0:2:0|t"
local function Money(copper)
    copper=math.floor(tonumber(copper) or 0)
    local sign=copper<0 and "-" or ""
    copper=math.floor((math.abs(copper)+50)/100)*100 -- gold and silver only: copper is noise
    local g,s=math.floor(copper/10000),math.floor(copper/100)%100
    local parts={}
    if g>0 then parts[#parts+1]=(BreakUpLargeNumbers and BreakUpLargeNumbers(g) or g)..COIN_GOLD end
    if s>0 or #parts==0 then parts[#parts+1]=s..COIN_SILVER end
    if copper==0 then sign="" end
    return sign..table.concat(parts," ")
end
A.StatsMoney=Money

local RESET_FALLBACK={[1]={3,15},[3]={4,4},[2]={5,23},[4]={5,23},[5]={5,23}}
function A.StatsWeekStart()
    local now=Now()
    local secondsUntil=C_DateAndTime and C_DateAndTime.GetSecondsUntilWeeklyReset
    if secondsUntil then
        local ok,seconds=pcall(secondsUntil)
        seconds=ok and Plain(seconds)
        if type(seconds)=="number" and seconds>0 and seconds<=7*86400+60 then return now+seconds-7*86400 end
    end
    local region=GetCurrentRegion and Plain(GetCurrentRegion())
    local rule=RESET_FALLBACK[region] or RESET_FALLBACK[3]
    local t=(date or os.date)("!*t",now)
    local start=now-((t.wday-rule[1])%7)*86400-(t.hour*3600+t.min*60+t.sec)+rule[2]*3600
    if start>now then start=start-7*86400 end
    return start
end

function A.StatsDuration(seconds)
    seconds=math.max(0,math.floor((seconds or 0)+0.5))
    local h,m,s=math.floor(seconds/3600),math.floor(seconds/60)%60,seconds%60
    if h>0 then return ("%d:%02d:%02d"):format(h,m,s) end
    return ("%d:%02d"):format(m,s)
end

function A.StatsNumber(n)
    n=math.floor((n or 0)+0.5)
    if BreakUpLargeNumbers then return BreakUpLargeNumbers(n) end
    return tostring(n)
end

function A.StatsAreaName(key,run)
    local area=S.areaById and S.areaById[key]
    if area then return A.AreaName(area),area.color or "d5b773",area end
    local raid=key and key:match("^raid:(.+)$")
    if raid and S.raidById[raid] then return A.RaidName and A.RaidName(S.raidById[raid]) or S.raidById[raid].name,S.raidById[raid].color or "d5b773" end
    local name=(run and run.inst) or (A.statsDB and A.statsDB.names[key])
    return name or L["Unknown instance"],"c8c8c8"
end

-- Short names players use, for tight spots like the run log.
local SHORT={
    rfc="RFC",deadmines="VC",wc="WC",sfk="SFK",bfd="BFD",stockades="Stocks",gnomer="Gnomer",rfk="RFK",sm="SM",
    rfd="RFD",uldaman="Ulda",zf="ZF",mara="Mara",st="ST",brd="BRD",dm="DM",lbrs="LBRS",ubrs="UBRS",scholo="Scholo",strat="Strat",
    ["new-0"]="HoT",["new-1"]="RoL",["new-2"]="ES:W",["new-3"]="Dala",["new-4"]="Drowned",["new-5"]="Krol'dok",
    ["new-6"]="Alcaz",["new-7"]="Blackmaw",["new-8"]="Shaper's",
    ["raid:ony"]="Ony",["raid:hyjal"]="Hyjal",["raid:barrow"]="Barrow",
}
function A.StatsAreaShort(key,run)
    return SHORT[key] or (A.StatsAreaName(key,run))
end

function A.RunLevelShare(run)
    local max=run.xpMax
    if type(max)~="number" or max<=0 or (run.xp or 0)<=0 then return nil end
    local natural=run.xp-(run.restedXP or 0)
    return run.xp/max*100,natural>0 and math.ceil(max/natural) or nil
end

local LABEL,VALUE="|cff71aaff","|cffffffff"
local function Signature(run)
    return (run.xp or 0)..":"..A.RunMobsKilled(run)..":"..#(run.bosses or {})..":"..A.RunItemCount(run)..":"..(run.deaths or 0)..":"..(run.money or 0)
end
local function InstanceText()
    local used,limit,nextFree=A.StatsInstanceLimit()
    local text=LABEL..L["Instances"]..":|r "..(used>=limit and "|cffff7777" or used>=limit-1 and "|cffffd36b" or VALUE)..used.."/"..limit.."|r"
    return text
end
local function InstanceChat() return A.db and A.db.statsInstances~=false end

local function Summary(run,extra)
    local name,color=A.StatsRunName(run)
    local function Part(label,value) return LABEL..label..":|r "..VALUE..value.."|r" end
    local parts={"|cff"..color..name.."|r"}
    parts[#parts+1]=Part(L["Time"],A.StatsDuration(A.RunSeconds(run)))
    if (run.xp or 0)>0 then
        local share,perLevel=A.RunLevelShare(run)
        local rested=run.restedXP or 0
        parts[#parts+1]=Part(L["XP"],A.StatsNumber(run.xp)..(share and (" (%.1f%%)"):format(share) or "")..(rested>0 and (" |cffb48cff"..L["%s rested"]:format(A.StatsNumber(rested)).."|r") or ""))
        local seconds=A.RunSeconds(run)
        if seconds>=60 then parts[#parts+1]=Part(L["XP/hour"],A.StatsNumber((run.xp-rested)/(seconds/3600))) end
        if perLevel then parts[#parts+1]=Part(L["Runs per level"],perLevel) end
    end
    if (run.levelEnd or 0)>(run.level or 0) then parts[#parts+1]="|cff58c77b"..L["+%d level(s)"]:format(run.levelEnd-run.level).."|r" end
    parts[#parts+1]=Part(L["Mobs"],A.RunMobsKilled(run))
    local killed,total,all=A.RunBossCount(run)
    if total>0 then parts[#parts+1]=Part(L["Bosses"],(killed>=total and "|cff58c77b" or "")..killed.."/"..total)
    elseif all>0 then parts[#parts+1]=Part(L["Bosses"],all) end
    if (run.deaths or 0)>0 then parts[#parts+1]=Part(L["Deaths"],"|cffff7777"..run.deaths) end
    local loot=A.RunItemCount(run)
    if loot>0 then parts[#parts+1]=Part(L["Items"],loot) end
    local reals=A.RunReals(run)
    if reals>0 then parts[#parts+1]=Part(L["Reals"],"|T"..A.REAL_ICON..":14:14|t "..reals) end
    -- Coins picked up, then "+" what the looted items sell for.
    parts[#parts+1]=Part(L["Gold"],Money(run.money or 0).." ("..L["drop"]..") + "..Money(A.RunLootValue and A.RunLootValue(run) or A.RunVendor(run)).." ("..L["loot"]..")")
    if extra then parts[#parts+1]=extra end
    A.Say(table.concat(parts,"  "))
    run.announced=Signature(run)
end

local SetRunEvents
function A.StatsFinishRun(run,stopAt,quiet)
    local db=A.statsDB
    run=run or (db and db.current)
    if not run then return end
    if db.current==run then db.current=nil end
    stopAt=stopAt or run.left or Now()
    if run.enter and not run.left then run.active=(run.active or 0)+math.max(0,stopAt-run.enter) end
    run.enter,run.left,run.seen=nil,nil,nil
    run.visits,run.leftDead=nil,nil
    if run.realsStart and A.RealsInBags then
        local now=A.RealsInBags()
        if now then run.realsBag=math.max(0,now-run.realsStart) end
    end
    run.stop=stopAt
    if SetRunEvents then SetRunEvents(S.inside==true and db.current~=nil) end
    local empty=(run.active or 0)<MIN_RUN and #run.bosses==0 and (run.xp or 0)==0 and not next(run.got)
    -- A return to an instance that is still open (same dungeon, left under 30 minutes ago and
    -- not reset) is the same instance ID and does not use another of the hourly instances.
    local function SameInstance(old)
        return old~=run and old.char==run.char and old.area==run.area and not old.resetAt
            and old.stop and (run.start or 0)-old.stop<30*60
    end
    local continued=false
    for i=#db.runs,math.max(1,#db.runs-20),-1 do if SameInstance(db.runs[i]) then continued=true end end
    for _,entry in ipairs(db.entries or {}) do if SameInstance(entry) then continued=true end end
    if empty and not continued then
        -- Too short to keep as a run, but entering still used one of the hourly instances:
        -- remember just that for the instance limit, for the next two hours.
        db.entries=db.entries or {}
        db.entries[#db.entries+1]={char=run.char,start=run.start,stop=run.stop,resetAt=run.resetAt,area=run.area,inst=run.inst,entry=true}
        local keep={}
        for _,entry in ipairs(db.entries) do if (entry.stop or entry.start or 0)>stopAt-2*3600 then keep[#keep+1]=entry end end
        db.entries=keep
    end
    if not empty then
        db.runs[#db.runs+1]=run
        A.StatsDataChanged()
        if not quiet and A.db and A.db.statsChat~=false and run.announced~=Signature(run) then Summary(run) end
    end
    A.StatsChanged()
    return not empty
end

local heartbeat
local function Beat()
    local run=A.StatsCurrent()
    if run and S.inside then run.seen=Now() end
end
-- Where you stand inside the instance, by name. Logging in puts you back on the exact spot you
-- logged out on, so another place means the instance was reset while you were offline.
local function Spot()
    local sub=Plain(GetSubZoneText and GetSubZoneText())
    return type(sub)=="string" and sub or nil
end
-- Right after a login the name may still be missing, so it is read a moment later.
local function CheckSpot(run,spot)
    if not (C_Timer and C_Timer.After) then return end
    C_Timer.After(1.5,function()
        local here=Spot()
        if not S.inside or run~=A.StatsCurrent() or not here or here=="" or here==spot then return end
        local index=#(run.visits or {})
        if index==0 then return end
        local old=SplitRun(run,index)
        old.resetAt=old.resetAt or old.stop
        if A.RefreshTracker then A.RefreshTracker() end
    end)
end
local function OnLogout()
    local run=A.StatsCurrent()
    if not (run and S.inside and not run.left and run.char==A.charKey) then return end
    run.seen=Now()
    run.spot=Spot()
    run.spotDead=Plain(UnitIsDeadOrGhost and UnitIsDeadOrGhost("player"))==true or nil
end
local function StartHeartbeat()
    if heartbeat or not (C_Timer and C_Timer.NewTicker) then return end
    heartbeat=C_Timer.NewTicker(20,Beat)
end
local function StopHeartbeat()
    if heartbeat then heartbeat:Cancel() heartbeat=nil end
end

-- Tribute runs: the Gordok Tribute chest is the end of the run. Leaving after it and coming
-- back in alive is a fresh instance, also when nobody in the group heard the reset message
-- (it only goes to the player who resets).
local TRIBUTE_CHEST="npc:179564"
local function TributeOver(run) return run.left~=nil and not run.leftDead and KillFor(run,TRIBUTE_CHEST)~=nil end

function A.StatsUpdateLocation()
    if not A.statsDB then return end
    local where,why=Where()
    if why=="secret" then return end
    local db=A.statsDB
    local run=db.current
    local now=Now()
    if run and run.left and now-run.left>RESUME then A.StatsFinishRun(run,run.left) run=nil end
    if run and not run.left and run.seen and now-run.seen>RESUME then A.StatsFinishRun(run,run.seen) run=nil end
    -- Another character of this account goes into a dungeon: the open run ends where it was
    -- last seen. In a city it just waits.
    local mine=run and (not run.char or run.char==A.charKey)
    if run and not mine and where then A.StatsFinishRun(run,run.left or run.seen or now) run=nil end
    -- Logged in (not a /reload): the time offline counts like time outside. Logging out inside
    -- and having someone else reset is a normal way to farm, and nobody offline sees the reset.
    local login=S.login
    S.login=nil
    if login and run and not run.left then
        run.active=A.RunSeconds(run,run.seen or now)
        run.enter=nil
        run.left=run.seen or now
        run.leftDead=run.spotDead
    end
    if login and mine and run and where then
        if run.spot and not run.spotDead then CheckSpot(run,run.spot) end
        A.StatsAskResets()
    end
    if mine and run then run.spot,run.spotDead=nil,nil end
    if where and Tracking() then
        S.inside=true
        local sameInstance=run and run.map==where.map and not run.reset and not (run.left and A.RunFullClear(run)) and not TributeOver(run)
        if sameInstance then
            if run.left then
                local left,dead=run.left,run.leftDead
                run.left,run.leftDead=nil,nil
                run.enter=now
                A.StatsTakeDoor(run)
                MergeParty(run)
                -- Checkpoint for a later split (repeat boss kill or a different instance ID).
                run.visits=run.visits or {}
                run.visits[#run.visits+1]={at=now,left=left,dead=dead or nil,snap=Checkpoint(run)}
                if #run.visits>MAX_VISITS then table.remove(run.visits,1) end
                A.StatsZoneIn(where.map,now)
            else
                -- Logging in (or /reload) while already inside: also a zone-in. The group may
                -- have reset while you were logged out, so take a checkpoint and read the
                -- instance ID again; a different ID splits the run here.
                local fresh=S.zoneMap~=where.map
                local before=run.seen
                if run.enter and run.seen and now-run.seen>STALE then
                    run.active=(run.active or 0)+math.max(0,run.seen-run.enter)
                    run.enter=now
                elseif fresh and run.enter then
                    run.active=(run.active or 0)+math.max(0,now-run.enter)
                    run.enter=now
                end
                if fresh then
                    run.visits=run.visits or {}
                    run.visits[#run.visits+1]={at=now,left=before or now,snap=Checkpoint(run)}
                    if #run.visits>MAX_VISITS then table.remove(run.visits,1) end
                    A.StatsZoneIn(where.map,now)
                end
            end
            S.xp,S.xpMax=ReadXP()
            S.rested=ReadRested()
            S.money=ReadMoney()
        else
            local before=run
            local tribute=before and before.map==where.map and (TributeOver(before) or before.reset)
            if tribute then before.resetAt=before.resetAt or before.left end -- a new hourly instance
            if run then A.StatsFinishRun(run) end
            run=NewRun(where)
            A.StatsTakeDoor(run)
            if tribute and before.area==run.area then run.wingHint=A.StatsRunWing(before) end
            A.StatsZoneIn(where.map,now)
            local used,limit=A.StatsInstanceLimit()
            if used>=limit-1 and InstanceChat() then
                if C_Timer and C_Timer.After then C_Timer.After(2,function() A.Say(InstanceText()) end) else A.Say(InstanceText()) end
            end
        end
        run.seen=now
        if A.StatsResetBags then A.StatsResetBags() end
        StartHeartbeat()
    else
        S.inside=where~=nil
        if run and not run.left then
            run.active=A.RunSeconds(run,now)
            run.enter=nil
            run.left=now
            run.exits=(run.exits or 0)+1
            local dead=Plain(UnitIsDeadOrGhost and UnitIsDeadOrGhost("player"))
            run.leftDead=dead==true or nil
            if dead~=true then
                local function Announce()
                    local instances=InstanceChat() and InstanceText() or nil
                    if A.db and A.db.statsChat~=false and run.announced~=Signature(run) then Summary(run,instances)
                    elseif instances then A.Say(instances) end
                end
                if C_Timer and C_Timer.After then C_Timer.After(2,Announce) else Announce() end
            end
            if C_Timer and C_Timer.After then C_Timer.After(RESUME+5,function() if A.StatsCurrent()==run then A.StatsUpdateLocation() end end) end
        end
        if run and not Tracking() then A.StatsFinishRun(run) end
        StopHeartbeat()
    end
    if SetRunEvents then SetRunEvents(S.inside==true and A.StatsCurrent()~=nil) end
    A.StatsChanged()
end

-- "New run" from the run meter's right-click menu: the current run ends here (kept as a
-- finished run, marked as reset so the new one counts as a new instance) and a fresh run of
-- the dungeon you are in starts now, with the meter on.
function A.StatsStartNewRun()
    if not A.statsDB then return false end
    local where=Where()
    if not where then return false end
    local now=Now()
    local old=A.statsDB.current
    if old then
        old.resetAt=old.resetAt or now
        A.StatsFinishRun(old,now)
    end
    local run=NewRun(where)
    run.meterOK=true
    if old and old.area==run.area then run.wingHint=A.StatsRunWing(old) end
    S.inside=true
    A.StatsZoneIn(where.map,now)
    if A.StatsResetBags then A.StatsResetBags() end
    StartHeartbeat()
    if SetRunEvents then SetRunEvents(true) end
    A.StatsChanged()
    return true
end

local function InsideRun()
    local run=A.StatsCurrent()
    if run and S.inside and not run.left then return run end
end

-- Instance ID: the "zone UID" field of creature and object GUIDs is different in every copy
-- of a dungeon (Nova Instance Tracker reads it the same way). Forever hides hostile mobs'
-- GUIDs in instances, so every source that might still show one is tried (nameplates,
-- target, mouseover, loot source), once per zone-in. When it can be read, a run
-- remembers its ID and a zone-in into a different ID starts a new run.
-- Only things that belong to the instance itself: pets and guardians keep the ID of the
-- instance they were summoned in, so player-controlled units never count.
local ZONE_KINDS={Creature=true,Vehicle=true,GameObject=true}
S.probe={}
local function ZoneFromGuid(guid,source)
    if guid==nil then return nil end
    if Secret(guid) then S.probe[source]="hidden" return nil end
    if type(guid)~="string" then return nil end
    local kind,_,_,map,zone=strsplit("-",guid)
    if not ZONE_KINDS[kind] then return nil end
    map,zone=tonumber(map),tonumber(zone)
    if not zone or zone==0 or map~=S.zoneMap then S.probe[source]=S.probe[source] or "other map" return nil end
    S.probe[source]="readable"
    return zone,guid
end
local SetZoneLog
function A.StatsZoneIn(map,now)
    S.zoneMap,S.zoneAt,S.zone,S.zoneSource,S.zoneVotes,S.zoneSplit,S.zoneSeen=map,now,nil,nil,0,nil,{}
    if SetZoneLog then SetZoneLog(true) end
end
-- Reading keeps going until three things agree on the ID; a later reading that disagrees
-- with an unconfirmed one replaces it (and can still split the run at this zone-in).
local CONFIRM=3
-- Switched off: in Forever the "zone UID" read from loot sources and units is not one number
-- per instance (one run showed a dozen different IDs; a boss kill alone could change it), so
-- it split runs that were one instance and restarted the run timer, e.g. after a /reload.
-- Runs are still split by a repeated boss kill and by the reset message.
local INSTANCE_ID_SPLITS=false
local function NoteZone(id,source,guid)
    if not INSTANCE_ID_SPLITS or not id then return end
    local run=InsideRun()
    if not run then return end
    S.zoneSeen=S.zoneSeen or {}
    if guid then
        if S.zoneSeen[guid] then return end
        S.zoneSeen[guid]=true
    end
    if S.zone==id then
        S.zoneVotes=(S.zoneVotes or 0)+1
        if S.zoneVotes>=CONFIRM and SetZoneLog then SetZoneLog(false) end
        return
    end
    if S.zone and (S.zoneVotes or 0)>=CONFIRM then return end
    local first=S.zone==nil
    S.zone,S.zoneSource,S.zoneVotes=id,source,1
    local split=false
    if run.instanceId and run.instanceId~=id and not S.zoneSplit then
        local visit=run.visits and run.visits[#run.visits]
        if visit and S.zoneAt and visit.at>=S.zoneAt then SplitRun(run,#run.visits) split=true S.zoneSplit=true end
    end
    if split or not first or not run.instanceId then run.instanceId=id A.StatsChanged() end
    -- What was read, when and from where (for checking splits later; last 20).
    run.idLog=split and {} or run.idLog or {}
    run.idLog[#run.idLog+1]={at=Now(),id=id,src=source}
    if #run.idLog>20 then table.remove(run.idLog,1) end
    if (first or split) and A.db and A.db.statsChat~=false then
        A.Say(L["Instance ID"]..": |cffffffff"..id.."|r"..(split and ("  |cffffd36b"..L["new instance: new run"].."|r") or ""))
    end
end
local function ProbeUnit(unit,source)
    if not INSTANCE_ID_SPLITS or (S.zoneVotes or 0)>=CONFIRM or not UnitGUID then return end
    local ok,controlled=pcall(function() return UnitPlayerControlled and UnitPlayerControlled(unit) end)
    if ok and Plain(controlled)==true then return end
    local ok,guid=pcall(UnitGUID,unit)
    if ok then
        local id,full=ZoneFromGuid(guid,source or unit)
        NoteZone(id,source or unit,full)
    end
end
A.StatsProbeUnit=ProbeUnit
function A.StatsInstanceInfo()
    for _,unit in ipairs({"target","mouseover","focus","pet"}) do ProbeUnit(unit) end
    for i=1,40 do ProbeUnit("nameplate"..i,"nameplate") end
    local run=A.StatsCurrent()
    local parts={}
    for source,state in pairs(S.probe) do parts[#parts+1]=source.."="..state end
    table.sort(parts)
    A.Say(L["Instance ID"]..": "..(S.zone and ("|cffffffff"..S.zone.."|r ("..S.zoneSource..", "..(S.zoneVotes or 0).."×)") or L["not readable yet"])
        ..(run and run.instanceId and ("  "..L["this run"]..": "..run.instanceId) or ""))
    A.Say(L["Sources"]..": "..(#parts>0 and table.concat(parts,", ") or L["none seen yet; target or mouse over a mob"]))
end

local function RecordKill(run,key,name,info)
    local kill=KillFor(run,key)
    if kill then return kill end
    kill={key=key,name=name,at=math.max(0,Now()-run.start),enc=info and info.enc,fight=info and info.fight,inferred=info and info.inferred or nil}
    run.bosses[#run.bosses+1]=kill
    run.group=math.max(run.group or 1,GroupSize())
    A.StatsChanged()
    return kill
end

-- `died`: this boss surely just died (its kill XP), not merely loot that names it.
local function BossKill(run,boss,area,died)
    local key="npc:"..boss.id
    local kill=KillFor(run,key)
    if kill and not (died and SplitOnRepeat(run,kill)) then return kill end
    if area and area.id~=run.area then SwitchArea(run,area) end
    SwitchWing(run,boss)
    local now=Now()
    for _,other in ipairs(run.bosses) do
        if other.key:sub(1,4)=="enc:" and not other.looted and now-(run.start+other.at)<=LOOT_WINDOW then
            if other.enc then A.statsDB.encounters[other.enc]=boss.id end
            local oldKey=other.key
            other.key,other.name=key,boss.name
            if run.wipes[oldKey] then run.wipes[key]=(run.wipes[key] or 0)+run.wipes[oldKey] run.wipes[oldKey]=nil end
            if run.drops[oldKey] then run.drops[key]=run.drops[oldKey] run.drops[oldKey]=nil end
            return other
        end
    end
    return RecordKill(run,key,boss.name,{inferred=true})
end

local function EncounterKey(run,encounterID,name)
    local learned=encounterID and A.statsDB.encounters[encounterID]
    local boss,area=FindBoss(run,learned,name)
    if boss then return "npc:"..boss.id,boss,area end
    if encounterID then return "enc:"..encounterID end
    local n=Norm(name)
    return n and ("name:"..n) or nil
end

local function OnKill(encounterID,name,fight)
    local run=InsideRun()
    if not run then return end
    encounterID=Plain(encounterID)
    if type(encounterID)~="number" then encounterID=nil end
    name=Plain(name)
    if encounterID then
        for _,kill in ipairs(run.bosses) do
            if kill.enc==encounterID then
                if SplitOnRepeat(run,kill) then break end
                if fight and not kill.fight then kill.fight=fight A.StatsChanged() end
                return
            end
        end
    end
    local key,boss,area=EncounterKey(run,encounterID,name)
    if not key then return end
    if boss then
        if area and area.id~=run.area then SwitchArea(run,area) end
    SwitchWing(run,boss)
        if encounterID then A.statsDB.encounters[encounterID]=boss.id end
        local kill=KillFor(run,key)
        if kill and SplitOnRepeat(run,kill) then kill=nil end
        if kill then
            kill.enc=kill.enc or encounterID
            kill.fight=kill.fight or fight
            kill.inferred=nil
            A.StatsChanged()
            return
        end
        RecordKill(run,key,boss.name,{enc=encounterID,fight=fight})
    else
        local kill=KillFor(run,key)
        if kill then SplitOnRepeat(run,kill) end
        RecordKill(run,key,type(name)=="string" and name or L["Unknown boss"],{enc=encounterID,fight=fight})
    end
end

local function OnWipe(encounterID,name)
    local run=InsideRun()
    if not run then return end
    encounterID=Plain(encounterID)
    if type(encounterID)~="number" then encounterID=nil end
    local key=EncounterKey(run,encounterID,name)
    if key then run.wipes[key]=(run.wipes[key] or 0)+1 A.StatsChanged() end
end

local QUALITY_COLORS={["9d9d9d"]=0,["ffffff"]=1,["1eff00"]=2,["0070dd"]=3,["a335ee"]=4,["ff8000"]=5,["e6cc80"]=6}
local function ItemFromLink(link)
    link=Plain(link)
    if type(link)~="string" then return nil end
    return tonumber(link:match("item:(%d+)"))
end
local function ItemVariant(link)
    link=Plain(link)
    if type(link)~="string" then return nil end
    local fields=link:match("item:([^|]+)")
    if not fields then return nil end
    local list={}
    for value in (fields..":"):gmatch("([^:]*):") do list[#list+1]=value end
    local suffix=tonumber(list[7])
    if not suffix or suffix==0 then return nil end
    return tostring(suffix),link:match("(|c%x+|Hitem:.-|h%[.-%]|h|r)") or link:match("(|Hitem:.-|h%[.-%]|h)") or link
end
A.StatsItemVariant=ItemVariant
local function NoteDropLink(run,key,id,link)
    local variant,full=ItemVariant(link)
    if not variant then return end
    run.dropLinks=run.dropLinks or {}
    run.dropLinks[key]=run.dropLinks[key] or {}
    run.dropLinks[key][id]=full
end

local function Quality(itemID,link)
    local q
    if C_Item and C_Item.GetItemQualityByID then q=Plain(C_Item.GetItemQualityByID(itemID)) end
    if type(q)~="number" and type(link)=="string" then q=QUALITY_COLORS[(link:match("|c%x%x(%x%x%x%x%x%x)") or ""):lower()] end
    if type(q)~="number" then local info=S.itemBoss[itemID] q=info and info.item.quality end
    return type(q)=="number" and q or nil
end
local function NpcFromGuid(guid)
    guid=Plain(guid)
    if type(guid)~="string" then return nil end
    local kind,_,_,_,_,id=strsplit("-",guid)
    if kind=="Creature" or kind=="Vehicle" then return tonumber(id) end
    return false
end
local function Keep(item) return S.itemBoss[item.id]~=nil or item.q==nil or item.q>=2 end

local function MergeDrops(run,key,items)
    local drops=run.drops[key] or {}
    local counts={}
    for _,item in ipairs(items) do if Keep(item) then counts[item.id]=(counts[item.id] or 0)+1 end end
    for id,n in pairs(counts) do drops[id]=math.max(drops[id] or 0,n) end
    for _,item in ipairs(items) do if item.link and counts[item.id] then NoteDropLink(run,key,item.id,item.link) end end
    if next(drops) then run.drops[key]=drops end
    A.StatsChanged()
end

local function AttributeLoot(run,items,npc)
    local kill
    if npc then
        local boss,area=FindBoss(run,npc)
        if not boss then return end
        kill=BossKill(run,boss,area)
    elseif npc==nil then
        for _,item in ipairs(items) do
            local boss,area=OwnerOf(run,item.id)
            if boss then kill=BossKill(run,boss,area) break end
        end
        if not kill then
            local now=Now()
            for i=#run.bosses,1,-1 do
                local candidate=run.bosses[i]
                if not candidate.looted and now-(run.start+candidate.at)<=LOOT_WINDOW then kill=candidate break end
            end
        end
    end
    if not kill then return end
    kill.looted=true
    MergeDrops(run,kill.key,items)
end

local function ReadLootWindow()
    local run=InsideRun()
    if not run or not GetNumLootItems then return end
    if IsFishingLoot and Plain(IsFishingLoot()) then return end
    if IsStealthed and Plain(IsStealthed()) then return end
    local count=Plain(GetNumLootItems())
    local items,npc={},nil
    for slot=1,(type(count)=="number" and count or 0) do
        local link=GetLootSlotLink and GetLootSlotLink(slot)
        local id=ItemFromLink(link)
        if id then
            local _,_,_,_,quality=GetLootSlotInfo(slot)
            quality=Plain(quality)
            items[#items+1]={id=id,q=type(quality)=="number" and quality or Quality(id,Plain(link)),link=Plain(link)}
            if GetLootSourceInfo and (S.zoneVotes or 0)<CONFIRM then
                local zone,guid=ZoneFromGuid((GetLootSourceInfo(slot)),"loot")
                NoteZone(zone,"loot",guid)
            end
            if npc==nil and GetLootSourceInfo then
                local source=NpcFromGuid((GetLootSourceInfo(slot)))
                if source~=nil then npc=source end
            end
        end
    end
    if #items>0 then AttributeLoot(run,items,npc) end
end

local function ReadLootHistory(encounterID,listID)
    local run=InsideRun()
    encounterID,listID=Plain(encounterID),Plain(listID)
    if not run or type(encounterID)~="number" or not (C_LootHistory and C_LootHistory.GetSortedInfoForDrop) then return end
    local ok,drop=pcall(C_LootHistory.GetSortedInfoForDrop,encounterID,listID)
    if not ok or type(drop)~="table" then return end
    local id=ItemFromLink(drop.itemHyperlink)
    if not id then return end
    local kill
    for _,candidate in ipairs(run.bosses) do if candidate.enc==encounterID then kill=candidate end end
    if not kill then
        local boss,area=OwnerOf(run,id)
        kill=boss and BossKill(run,boss,area)
    end
    if not kill then return end
    local lists=S.lists[run.id..":"..kill.key] or {}
    S.lists[run.id..":"..kill.key]=lists
    lists[listID or (#lists+1)]=id
    local items={}
    for _,itemID in pairs(lists) do items[#items+1]={id=itemID,q=Quality(itemID,Plain(drop.itemHyperlink))} end
    MergeDrops(run,kill.key,items)
end

local selfPatterns
local function SelfLoot(message)
    if not selfPatterns then
        selfPatterns={}
        for _,name in ipairs({"LOOT_ITEM_SELF_MULTIPLE","LOOT_ITEM_PUSHED_SELF_MULTIPLE","LOOT_ITEM_SELF","LOOT_ITEM_PUSHED_SELF"}) do
            local p=Pattern(_G[name])
            if p then selfPatterns[#selfPatterns+1]={p,name:find("MULTIPLE",1,true)~=nil,name:find("PUSHED",1,true)~=nil} end
        end
    end
    for _,entry in ipairs(selfPatterns) do
        local link,count=message:match(entry[1])
        if link then return true,entry[2] and tonumber(count) or 1,entry[3] end
    end
    return false
end

-- Group-loot rolls end up to a minute after the loot window: by then you may have left,
-- reset and zoned into the next instance. The roll's item is remembered with the run it
-- started in, and its "won"/"receive loot" lines go to that run, even from outside.
local ROLL_WINDOW=180
S.rolls={}
local function OnRollStart(rollID)
    local run=InsideRun()
    rollID=Plain(rollID)
    if not run or rollID==nil or not GetLootRollItemLink then return end
    local ok,link=pcall(GetLootRollItemLink,rollID)
    local id=ok and ItemFromLink(link)
    if id then S.rolls[id]={run=run,at=Now()} end
end
local function RollRun(id)
    local roll=S.rolls[id]
    if not roll then return nil end
    if Now()-roll.at>ROLL_WINDOW then S.rolls[id]=nil return nil end
    return roll.run
end

local function OnLootMessage(message)
    message=Plain(message)
    if type(message)~="string" then return end
    local id=ItemFromLink(message)
    if not id then return end
    local run=RollRun(id) or InsideRun()
    if not run then return end
    local mine,count,pushed=SelfLoot(message)
    -- Shards from your own disenchanting are not loot.
    if mine and DE_MATS[id] then return end
    local quality=Quality(id,message)
    -- Reals are often put straight into the bags ("You receive item"), not looted: count those too.
    if mine and pushed and id==226404 then run.realsPushed=(run.realsPushed or 0)+(count or 1) end
    if mine and not pushed then
        local entry=run.got[id] or {count=0,q=quality}
        entry.count=entry.count+(count or 1)
        entry.q=entry.q or quality
        local variant,full=ItemVariant(message)
        if variant then
            entry.links=entry.links or {}
            local known=entry.links[variant] or {link=full,count=0}
            known.count=known.count+(count or 1)
            entry.links[variant]=known
        end
        local price=select(11,A.ItemInfo(id))
        if type(price)=="number" then entry.price=price
        elseif C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID,id) end
        run.got[id]=entry
        local q=quality or 1
        run.quality[q]=(run.quality[q] or 0)+(count or 1)
    end
    local boss,area=OwnerOf(run,id)
    if boss and not pushed then
        local kill=BossKill(run,boss,area)
        local drops=run.drops[kill.key] or {}
        if not drops[id] then drops[id]=1 run.drops[kill.key]=drops end
        NoteDropLink(run,kill.key,id,message)
    end
    if run~=A.StatsCurrent() then A.StatsDataChanged() end
    A.StatsChanged()
end

local function OnXP()
    local xp,max=ReadXP()
    if not xp then return end
    local gained=0
    if S.xp then
        if xp>=S.xp then gained=xp-S.xp else gained=math.max(0,(S.xpMax or 0)-S.xp)+xp end
    end
    S.xp,S.xpMax=xp,max
    local rested=ReadRested()
    local used=(gained>0 and S.rested and rested<S.rested) and math.min(S.rested-rested,gained) or 0
    S.rested=rested
    local run=InsideRun()
    if run and gained>0 then
        run.xp=(run.xp or 0)+gained
        if used>0 then run.restedXP=(run.restedXP or 0)+used end
        A.StatsChanged()
    end
end

local function OnMoney()
    local money=ReadMoney()
    if not money then return end
    local delta=S.money and money-S.money or 0
    S.money=money
    local run=InsideRun()
    if not run or delta==0 then return end
    if delta>0 then run.money=(run.money or 0)+delta else run.spent=(run.spent or 0)-delta end
    A.StatsChanged()
end

local function OnQuestTurnedIn(questID,xp,money)
    questID,xp,money=Plain(questID),Plain(xp),Plain(money)
    xp=type(xp)=="number" and xp or 0
    money=type(money)=="number" and money or 0
    S.questAt=Clock()
    local run=InsideRun()
    if run then
        run.questXP=(run.questXP or 0)+xp
        run.questMoney=(run.questMoney or 0)+money
        A.StatsChanged()
        return
    end
    local area=type(questID)=="number" and S.questArea[questID]
    if not area or not A.statsDB then return end
    local mine=A.statsDB.quests[A.charKey or "?"] or {}
    A.statsDB.quests[A.charKey or "?"]=mine
    local entry=mine[area] or {xp=0,money=0,count=0}
    entry.xp,entry.money,entry.count=entry.xp+xp,entry.money+money,entry.count+1
    mine[area]=entry
    A.StatsChanged()
end

local killPatterns
local function KillMessage(message)
    if not killPatterns then
        killPatterns={}
        for _,name in ipairs({"COMBATLOG_XPGAIN_FIRSTPERSON","COMBATLOG_XPGAIN_EXHAUSTION1","COMBATLOG_XPGAIN_FIRSTPERSON_GROUP","COMBATLOG_XPGAIN_FIRSTPERSON_RAID"}) do
            local p=Pattern(_G[name],true)
            if p then killPatterns[#killPatterns+1]=p end
        end
    end
    for _,p in ipairs(killPatterns) do
        local mob=message:match(p)
        if mob then return mob end
    end
end

local function OnXPMessage(message)
    local run=InsideRun()
    if not run then return end
    if S.questAt and Clock()-S.questAt<2 then return end
    run.kills=(run.kills or 0)+1
    message=Plain(message)
    if type(message)=="string" then
        local mob=KillMessage(message)
        local boss,area=mob and FindBoss(run,nil,mob)
        if boss then BossKill(run,boss,area,true) end
    end
end

local repPattern
local function OnFaction(message)
    local run=InsideRun()
    message=Plain(message)
    if not run or type(message)~="string" then return end
    repPattern=repPattern or Pattern(FACTION_STANDING_INCREASED) or false
    if not repPattern then return end
    local faction,amount=message:match(repPattern)
    amount=tonumber(amount)
    if faction and amount then run.rep[faction]=(run.rep[faction] or 0)+amount A.StatsChanged() end
end

local resetPattern,resetFailedPattern
local announcePatterns,announceQueue
local function FlushAnnounce()
    local lines=announceQueue
    announceQueue=nil
    if not lines or #lines==0 then return end
    local channel=(IsInRaid and Plain(IsInRaid())) and "RAID" or "PARTY"
    if IsInGroup and LE_PARTY_CATEGORY_INSTANCE and Plain(IsInGroup(LE_PARTY_CATEGORY_INSTANCE)) and not Plain(IsInGroup(LE_PARTY_CATEGORY_HOME)) then channel="INSTANCE_CHAT" end
    local send=C_ChatInfo and C_ChatInfo.SendChatMessage or SendChatMessage
    local text="FDS: "..table.concat(lines," ")
    if #text>255 then text=text:sub(1,252).."..." end
    if send then pcall(send,text,channel) end
end
local function AnnounceReset(message)
    if not (A.db and A.db.statsResetAnnounce~=false) then return end
    if not (IsInGroup and Plain(IsInGroup())) then return end
    if UnitIsGroupLeader and Plain(UnitIsGroupLeader("player"))==false then return end
    if not announcePatterns then
        announcePatterns={}
        for _,name in ipairs({"INSTANCE_RESET_SUCCESS","INSTANCE_RESET_FAILED","INSTANCE_RESET_FAILED_OFFLINE","INSTANCE_RESET_FAILED_ZONING"}) do
            local p=Pattern(_G[name])
            if p then announcePatterns[#announcePatterns+1]={p,name} end
        end
    end
    for _,entry in ipairs(announcePatterns) do
        local p=entry[1]
        if message:match(p) then
            -- Forever resets the instance even with players still inside; the game's
            -- "cannot reset" text is wrong there, so the party gets what actually happens.
            if entry[2]=="INSTANCE_RESET_FAILED" then
                local instance=message:match(p)
                message=L["%s has been reset. Anyone still inside has to leave and zone in again."]:format(instance or "")
            end
            if not announceQueue then
                announceQueue={}
                if C_Timer and C_Timer.After then C_Timer.After(0.5,FlushAnnounce) end
            end
            announceQueue[#announceQueue+1]=message
            if not (C_Timer and C_Timer.After) then FlushAnnounce() end
            return
        end
    end
end

-- The dungeon named in a reset message ("X has been reset.", or Forever's wrong "Cannot reset
-- X. There are players still inside", which still resets it), or nil.
local function ResetInstance(message)
    resetPattern=resetPattern or Pattern(INSTANCE_RESET_SUCCESS) or false
    resetFailedPattern=resetFailedPattern or Pattern(INSTANCE_RESET_FAILED) or false
    return (resetPattern and message:match(resetPattern)) or (resetFailedPattern and message:match(resetFailedPattern)) or nil
end

-- A reset of a dungeon: your current run of it ends at the exit and the next zone-in starts a
-- fresh run; earlier runs of it from the last two hours are marked reset (instance limit).
-- areaId (from a group member's FDS) matches without the name, which can be in another language.
-- Returns the area of the run that matched, so it can be passed on to the group.
local function ApplyReset(instance,areaId)
    if not A.statsDB then return end
    local name=Norm(instance)
    if not name and not areaId then return end
    local now=Now()
    local found
    local function Same(run)
        if run.char~=A.charKey or run.resetAt then return false end
        if areaId and areaId~="" and run.area==areaId then return true end
        local own=Norm(A.statsDB.names[run.area]) or Norm((A.StatsAreaName(run.area,run)))
        return name~=nil and own==name
    end
    local run=A.StatsCurrent()
    if run and Same(run) then
        found=run.area
        run.reset=true
        run.resetAt=now
        if run.left then A.StatsFinishRun(run,run.left) end
    end
    local runs=A.statsDB.runs
    for i=#runs,math.max(1,#runs-20),-1 do
        local old=runs[i]
        if old.stop and now-old.stop<2*3600 and Same(old) then old.resetAt=now found=found or old.area end
    end
    for _,old in ipairs(A.statsDB.entries or {}) do
        if old.stop and now-old.stop<2*3600 and Same(old) then old.resetAt=now found=found or old.area end
    end
    if found then A.StatsChanged() end
    return found
end

-- Group sync: only the player who resets gets the reset message, so every FDS in the group
-- tells the others with a hidden addon message ("R1:<area id><tab><dungeon name>"). Without
-- it the others' runs only split later, at the first boss that dies a second time, and their
-- meter's timer kept counting from the old instance.
local SYNC_PREFIX="FDS"
local syncReady
local function SyncReady()
    if syncReady==nil then
        syncReady=false
        local register=C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix or RegisterAddonMessagePrefix
        if register then
            local ok,result=pcall(register,SYNC_PREFIX)
            -- Older clients return nothing; newer ones a result code where 0 is success.
            syncReady=ok and (result==nil or result==true or result==0 or (Enum and Enum.RegisterAddonMessagePrefixResult and result==Enum.RegisterAddonMessagePrefixResult.Success)) or false
        end
    end
    return syncReady
end
SyncReady()
local function GroupChannel()
    if not (IsInGroup and Plain(IsInGroup())) then return nil end
    if IsInRaid and Plain(IsInRaid()) then return "RAID" end
    return "PARTY"
end
local function SendReset(instance,areaId)
    local channel=GroupChannel()
    if not channel or not SyncReady() then return end
    local send=C_ChatInfo and C_ChatInfo.SendAddonMessage or SendAddonMessage
    if not send then return end
    pcall(send,SYNC_PREFIX,"R1:"..(areaId or "").."\t"..tostring(instance or ""),channel)
end
-- Resets heard in the last half hour, for group members who were offline: whoever did the reset
-- repeats it when someone comes back online, and a login inside a dungeon asks for it.
-- "R2:<area id><tab><dungeon name><tab><seconds ago>"; "Q1" asks.
local RESET_MEMORY=30*60
local resets={}
local function RememberReset(instance,areaId)
    if not areaId then
        local name=Norm(instance)
        for _,area in ipairs(A.data.areas or {}) do
            if name and area.kind~="outdoor" and (Norm(area.name)==name or Norm(A.AreaName(area))==name) then areaId=area.id break end
        end
    end
    resets[Norm(instance) or areaId or "?"]={at=Now(),name=instance,area=areaId}
    return areaId
end
local repeatQueued,repeatedAt=false,0
local function RepeatResets(delay)
    if repeatQueued or not next(resets) or not (C_Timer and C_Timer.After) then return end
    repeatQueued=true
    C_Timer.After(delay or 3,function()
        repeatQueued=false
        local now=Now()
        if now-repeatedAt<5 then return end
        local channel=GroupChannel()
        local send=C_ChatInfo and C_ChatInfo.SendAddonMessage or SendAddonMessage
        if not channel or not send or not SyncReady() then return end
        repeatedAt=now
        for key,reset in pairs(resets) do
            if now-reset.at>RESET_MEMORY then resets[key]=nil
            else pcall(send,SYNC_PREFIX,"R2:"..(reset.area or "").."\t"..tostring(reset.name or "").."\t"..(now-reset.at),channel) end
        end
    end)
end
function A.StatsAskResets()
    local function Ask()
        local channel=GroupChannel()
        local send=C_ChatInfo and C_ChatInfo.SendAddonMessage or SendAddonMessage
        if channel and send and SyncReady() then pcall(send,SYNC_PREFIX,"Q1",channel) end
    end
    if C_Timer and C_Timer.After then C_Timer.After(3,Ask) C_Timer.After(12,Ask) end
end
-- A reset from a while ago. The run began after it: nothing to do. You were away when it
-- happened: the run is split at the moment you came back. Still outside: as if heard now.
local function ApplyPastReset(instance,areaId,ago)
    local run=A.StatsCurrent()
    if not run or run.char~=A.charKey or run.reset then return end
    local at=Now()-ago
    local name=Norm(instance)
    local own=Norm(A.statsDB.names[run.area]) or Norm((A.StatsAreaName(run.area,run)))
    if not ((areaId and run.area==areaId) or (name and own==name)) then return end
    if (run.start or 0)>=at-3 then return end
    if run.left then ApplyReset(instance,areaId) return end
    for i,visit in ipairs(run.visits or {}) do
        if (visit.left or visit.at)<=at+5 and visit.at>=at-5 then
            local old=SplitRun(run,i)
            if old then old.resetAt=old.resetAt or at end
            if A.RefreshTracker then A.RefreshTracker() end
            return
        end
    end
end
-- Someone else in your group (not you, not a stranger).
local function FromGroup(sender)
    sender=Plain(sender)
    if type(sender)~="string" or sender=="" then return false end
    local short=Ambiguate and Ambiguate(sender,"none") or sender
    local me=UnitName and Plain(UnitName("player"))
    if short==me then return false end
    if UnitInParty and Plain(UnitInParty(short)) then return true end
    if UnitInRaid and Plain(UnitInRaid(short))~=nil then return true end
    return false
end
local function OnAddonMessage(prefix,text,channel,sender)
    if Plain(prefix)~=SYNC_PREFIX then return end
    text=Plain(text)
    if type(text)~="string" or not FromGroup(sender) then return end
    if text=="Q1" then RepeatResets(1) return end
    local pastArea,pastName,ago=text:match("^R2:([^\t]*)\t([^\t]*)\t(%d+)$")
    if pastArea then
        ApplyPastReset(pastName~="" and pastName or nil,pastArea~="" and pastArea or nil,tonumber(ago))
        return
    end
    local areaId,instance=text:match("^R1:([^\t]*)\t(.*)$")
    if not areaId then return end
    ApplyReset(instance~="" and instance or nil,areaId~="" and areaId or nil)
end
-- A leader with an older FDS still posts "FDS: X has been reset." in party chat.
local fdsResetPattern
local function OnGroupChat(message,sender)
    message=Plain(message)
    if type(message)~="string" then return end
    local body=message:match("^FDS: (.+)$")
    if not body or not FromGroup(sender) then return end
    fdsResetPattern=fdsResetPattern or Pattern(L["%s has been reset. Anyone still inside has to leave and zone in again."]) or false
    local instance=ResetInstance(body) or (fdsResetPattern and body:match(fdsResetPattern))
    if instance then ApplyReset(instance) end
end

local function OnSystem(message)
    message=Plain(message)
    if type(message)~="string" then return end
    AnnounceReset(message)
    if not A.statsDB then return end
    local instance=ResetInstance(message)
    if not instance then return end
    local areaId=ApplyReset(instance)
    areaId=RememberReset(instance,areaId) or areaId
    SendReset(instance,areaId)
end

local pickup,deleting
local function NotePickup(bag,slot)
    pickup=nil
    local info=C_Container and C_Container.GetContainerItemInfo and C_Container.GetContainerItemInfo(bag,slot)
    if type(info)=="table" then
        local id=Plain(info.itemID)
        if type(id)=="number" then pickup={id=id,count=Plain(info.stackCount) or 1,q=Plain(info.quality)} end
    elseif GetContainerItemInfo then
        local _,count,_,quality,_,_,_,_,_,id=GetContainerItemInfo(bag,slot)
        id=Plain(id)
        if type(id)=="number" then pickup={id=id,count=Plain(count) or 1,q=Plain(quality)} end
    end
end
local function OnDeleteConfirm()
    local kind,id=GetCursorInfo()
    kind,id=Plain(kind),Plain(id)
    if kind~="item" or type(id)~="number" then deleting=nil return end
    deleting={id=id,count=(pickup and pickup.id==id) and pickup.count or 1,q=pickup and pickup.id==id and pickup.q or nil}
end
local bagCounts,justDeleted={}, {}
local function OnDeleted()
    local item=deleting or pickup
    deleting,pickup=nil,nil
    local run=A.StatsCurrent()
    if not (run and item and item.id) then return end
    local count=tonumber(item.count) or 1
    justDeleted[item.id]=(justDeleted[item.id] or 0)+count
    local looted=run.got[item.id]
    if not looted then return end
    run.deleted=run.deleted or {}
    local entry=run.deleted[item.id] or {count=0,q=item.q or looted.q}
    local used=run.used and run.used[item.id]
    count=math.min(count,(looted.count or 0)-(used and used.count or 0)-entry.count)
    if count<=0 then return end
    entry.count=entry.count+count
    entry.price=entry.price or PriceOf(item.id)
    run.deleted[item.id]=entry
    A.StatsChanged()
end
if hooksecurefunc then
    if C_Container and C_Container.PickupContainerItem then hooksecurefunc(C_Container,"PickupContainerItem",NotePickup)
    elseif PickupContainerItem then hooksecurefunc("PickupContainerItem",NotePickup) end
    if DeleteCursorItem then hooksecurefunc("DeleteCursorItem",OnDeleted) end
end
A.StatsNotePickup,A.StatsOnDeleteConfirm,A.StatsOnDeleted=NotePickup,OnDeleteConfirm,OnDeleted

local function Shown(frame) return frame and frame.IsShown and frame:IsShown() end
-- Item type never changes, so the answer is kept per item: OnBags asks for every looted item
-- on each bag update.
local consumable={}
local function Consumable(id)
    local known=consumable[id]
    if known~=nil then return known end
    local instant=C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
    if not instant then return true end
    local ok,_,_,_,equipLoc,_,classID=pcall(instant,id)
    if not ok or classID==nil then return true end -- not known yet: ask again next time
    known=not (equipLoc and equipLoc~="" or classID==12)
    consumable[id]=known
    return known
end
local function BagCount(id)
    local count=C_Item and C_Item.GetItemCount and C_Item.GetItemCount(id) or (GetItemCount and GetItemCount(id))
    count=Plain(count)
    return type(count)=="number" and count or nil
end
-- Consumables used in the run (food, drink, potions, elixirs, scrolls, bandages...): every
-- consumable in your bags is counted at zone-in and on each bag update; what goes down while
-- you are inside (not at a vendor, trade, mail or bank, and not deleted) was used.
-- run.consumed[item ID] = {count=n}.
local consumeBase
local consumableClass={}
local ConsumableCounts,NoteConsumed
local function IsConsumableItem(id)
    local known=consumableClass[id]
    if known~=nil then return known end
    local instant=C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
    if not instant then return false end
    local ok,_,_,_,_,_,classID=pcall(instant,id)
    if not ok or classID==nil then return false end
    consumableClass[id]=classID==0
    return consumableClass[id]
end
ConsumableCounts=function()
    local counts={}
    local slots=C_Container and C_Container.GetContainerNumSlots or GetContainerNumSlots
    local info=C_Container and C_Container.GetContainerItemInfo
    for bag=0,(NUM_BAG_SLOTS or 4) do
        local n=slots and slots(bag) or 0
        for slot=1,(n or 0) do
            local id,count
            if info then
                local data=info(bag,slot)
                if type(data)=="table" then id,count=data.itemID,data.stackCount end
            elseif GetContainerItemInfo then
                local _,c,_,_,_,_,_,_,_,itemID=GetContainerItemInfo(bag,slot)
                id,count=itemID,c
            end
            id,count=Plain(id),Plain(count)
            if type(id)=="number" and IsConsumableItem(id) then counts[id]=(counts[id] or 0)+(count or 1) end
        end
    end
    return counts
end
NoteConsumed=function(run,transfer)
    local now=ConsumableCounts()
    local base=consumeBase
    consumeBase=now
    if not base or transfer then return end
    for id,before in pairs(base) do
        local gone=before-(now[id] or 0)
        if gone>0 then
            local deleted=math.min(gone,justDeleted[id] or 0)
            gone=gone-deleted
            if gone>0 then
                run.consumed=run.consumed or {}
                local entry=run.consumed[id] or {count=0}
                entry.count=entry.count+gone
                run.consumed[id]=entry
                A.StatsChanged()
            end
        end
    end
end
-- What the used consumables cost: the Auction House price when there is one, else about
-- four times the vendor sell price (what vendors charge). Returns copper, items, unpriced.
function A.RunConsumedCost(run)
    local total,items,unpriced=0,0,0
    for id,entry in pairs(run.consumed or EMPTY) do
        id=tonumber(id)
        local count=entry.count or 0
        items=items+count
        local price=(A.AuctionPriceStable or A.AuctionPrice)(id)
        if not price then
            local sell=PriceOf(id)
            if type(sell)=="number" and sell>0 then price=sell*4 end
        end
        if price then total=total+price*count else unpriced=unpriced+count end
    end
    return total,items,unpriced
end

local function OnBags(transfer)
    local run=InsideRun()
    if not run then wipe(justDeleted) return end
    -- What you deleted, for the consumables check below (the loot check uses up its copy).
    local deletedCopy={}
    for id,n in pairs(justDeleted) do deletedCopy[id]=n end
    for id,entry in pairs(run.got) do
        -- Gear and quest items are never "used up": skip them before asking for a bag count.
        local count=Consumable(id) and BagCount(id)
        if count then
            local before=bagCounts[id]
            if before and count<before and not transfer then
                local gone=before-count
                local deleted=math.min(gone,justDeleted[id] or 0)
                if deleted>0 then justDeleted[id]=justDeleted[id]-deleted gone=gone-deleted end
                run.used=run.used or {}
                local used=run.used[id] or {count=0,q=entry.q}
                local deletedAlready=run.deleted and run.deleted[id] and run.deleted[id].count or 0
                gone=math.min(gone,(entry.count or 0)-used.count-deletedAlready)
                if gone>0 then
                    used.count=used.count+gone
                    used.price=used.price or entry.price or PriceOf(id)
                    run.used[id]=used
                    A.StatsChanged()
                end
            end
            bagCounts[id]=count
        end
    end
    for id,n in pairs(deletedCopy) do justDeleted[id]=n end
    NoteConsumed(run,transfer)
    wipe(justDeleted)
end
-- Bag updates come in bursts (looting, stacking, a potion in combat): they are gathered and
-- the bags read once, half a second after the first one. A vendor, trade, mail or bank window
-- open at any point in the burst marks it as a transfer, not use.
local bagsPending,bagsTransfer=false,false
local function QueueBags()
    if Shown(MerchantFrame) or Shown(TradeFrame) or Shown(MailFrame) or Shown(BankFrame) then bagsTransfer=true end
    if bagsPending then return end
    if not (C_Timer and C_Timer.After) then OnBags(bagsTransfer) bagsTransfer=false return end
    bagsPending=true
    C_Timer.After(0.5,function()
        bagsPending=false
        local transfer=bagsTransfer or Shown(MerchantFrame) or Shown(TradeFrame) or Shown(MailFrame) or Shown(BankFrame)
        bagsTransfer=false
        OnBags(transfer)
    end)
end
function A.StatsResetBags() wipe(bagCounts) wipe(justDeleted) consumeBase=ConsumableCounts() end

local plates={}
local function PlateAdded(unit)
    if type(unit)~="string" then return end
    ProbeUnit(unit,"nameplate")
    plates[unit]=nil
    if Plain(UnitIsDead(unit))~=false or Plain(UnitIsPlayer(unit))==true then return end
    if UnitCanAttack and Plain(UnitCanAttack("player",unit))==false then return end
    local level=Plain(UnitLevel(unit))
    plates[unit]={level=type(level)=="number" and level or nil,class=Plain(UnitClassification and UnitClassification(unit))}
end
local function PlateRemoved(unit)
    local info=type(unit)=="string" and plates[unit]
    if not info then return end
    plates[unit]=nil
    local run=InsideRun()
    if not run or Plain(UnitIsDead(unit))~=true then return end
    local mobs=run.mobs or {n=0,colors={},levels={},elite=0,rare=0}
    run.mobs=mobs
    mobs.n=(mobs.n or 0)+1
    local level=info.level
    local color=A.StatsMobColor(level,ReadLevel())
    if color then mobs.colors[color]=(mobs.colors[color] or 0)+1 end
    if level then
        local key=level<0 and "??" or tostring(level)
        mobs.levels[key]=(mobs.levels[key] or 0)+1
    end
    local class=info.class
    if class=="elite" or class=="rareelite" or class=="worldboss" then mobs.elite=(mobs.elite or 0)+1 end
    if class=="rare" or class=="rareelite" then mobs.rare=(mobs.rare or 0)+1 end
    A.StatsChanged()
end

local events=CreateFrame("Frame")
A.__statsEvents=events
local ALWAYS={"CHAT_MSG_LOOT","GUILD_ROSTER_UPDATE","PLAYER_ENTERING_WORLD","ZONE_CHANGED_NEW_AREA","PLAYER_XP_UPDATE","PLAYER_LEVEL_UP","PLAYER_MONEY","QUEST_TURNED_IN","CHAT_MSG_SYSTEM","GROUP_ROSTER_UPDATE","PLAYER_REGEN_ENABLED","DELETE_ITEM_CONFIRM",
    "PLAYER_LOGOUT","PLAYER_LEAVING_WORLD","UNIT_CONNECTION","PARTY_MEMBER_ENABLE",
    "CHAT_MSG_ADDON","CHAT_MSG_PARTY","CHAT_MSG_PARTY_LEADER","CHAT_MSG_RAID","CHAT_MSG_RAID_LEADER"}
local RUN={"ENCOUNTER_START","ENCOUNTER_END","BOSS_KILL","LOOT_OPENED","START_LOOT_ROLL","CHAT_MSG_COMBAT_XP_GAIN",
    "CHAT_MSG_COMBAT_FACTION_CHANGE","PLAYER_DEAD","LOOT_HISTORY_UPDATE_DROP","BAG_UPDATE_DELAYED","NAME_PLATE_UNIT_ADDED","NAME_PLATE_UNIT_REMOVED",
    "PLAYER_TARGET_CHANGED","UPDATE_MOUSEOVER_UNIT"}
for _,event in ipairs(ALWAYS) do pcall(events.RegisterEvent,events,event) end
local runEvents=false
-- No combat log: Forever forbids addons to register COMBAT_LOG_EVENT_UNFILTERED
-- (ADDON_ACTION_FORBIDDEN), so the instance ID comes from units and loot only.
SetZoneLog=function() end
SetRunEvents=function(active)
    active=active and true or false
    if active==runEvents then return end
    runEvents=active
    for _,event in ipairs(RUN) do
        if active then
            if event~="LOOT_HISTORY_UPDATE_DROP" or C_LootHistory then pcall(events.RegisterEvent,events,event) end
        else
            pcall(events.UnregisterEvent,events,event)
        end
    end
end

events:SetScript("OnEvent",function(_,event,a1,a2,a3,a4,a5)
    if not A.statsDB then return end
    if event=="DELETE_ITEM_CONFIRM" then OnDeleteConfirm() return end
    if event=="PLAYER_REGEN_ENABLED" then
        if S.redrawAfterCombat then S.redrawAfterCombat=nil RedrawStats() end
        return
    end
    if event=="GUILD_ROSTER_UPDATE" then LearnNameFromGuild() return end
    if event=="PLAYER_LOGOUT" then OnLogout() return end
    if event=="PLAYER_LEAVING_WORLD" then A.StatsReadDoor(true) return end
    if event=="UNIT_CONNECTION" or event=="PARTY_MEMBER_ENABLE" then RepeatResets(4) return end
    if event=="PLAYER_ENTERING_WORLD" and Plain(a1)==true then S.login=true end
    if event=="PLAYER_ENTERING_WORLD" or event=="ZONE_CHANGED_NEW_AREA" then UpdateRoster() A.StatsUpdateLocation()
    elseif event=="PLAYER_XP_UPDATE" then if a1==nil or a1=="player" then OnXP() end
    elseif event=="PLAYER_LEVEL_UP" then
        local run=A.StatsCurrent()
        local level=Plain(a1)
        if run and type(level)=="number" then run.levelEnd=math.max(run.levelEnd or 0,level) end
        local me=A.statsDB.chars[A.charKey or "?"]
        if me and type(level)=="number" then me.level=level end
    elseif event=="PLAYER_MONEY" then OnMoney()
    elseif event=="QUEST_TURNED_IN" then OnQuestTurnedIn(a1,a2,a3)
    elseif event=="CHAT_MSG_SYSTEM" then OnSystem(a1)
    elseif event=="CHAT_MSG_ADDON" then OnAddonMessage(a1,a2,a3,a4)
    elseif event=="CHAT_MSG_PARTY" or event=="CHAT_MSG_PARTY_LEADER" or event=="CHAT_MSG_RAID" or event=="CHAT_MSG_RAID_LEADER" then OnGroupChat(a1,a2)
    elseif event=="ENCOUNTER_START" then
        local id=Plain(a1)
        if type(id)=="number" then S.pulls[id]=Clock() end
    elseif event=="ENCOUNTER_END" then
        local id,success=Plain(a1),Plain(a5)
        local started=type(id)=="number" and S.pulls[id]
        if type(id)=="number" then S.pulls[id]=nil end
        if success==1 or success==true then OnKill(a1,a2,started and math.floor(Clock()-started+0.5) or nil)
        elseif success==0 or success==false then OnWipe(a1,a2) end
    elseif event=="BOSS_KILL" then OnKill(a1,a2,nil)
    elseif event=="LOOT_OPENED" then ReadLootWindow()
    elseif event=="LOOT_HISTORY_UPDATE_DROP" then ReadLootHistory(a1,a2)
    elseif event=="CHAT_MSG_LOOT" then OnLootMessage(a1)
    elseif event=="START_LOOT_ROLL" then OnRollStart(a1)
    elseif event=="CHAT_MSG_COMBAT_XP_GAIN" then OnXPMessage(a1)
    elseif event=="CHAT_MSG_COMBAT_FACTION_CHANGE" then OnFaction(a1)
    elseif event=="PLAYER_DEAD" then
        local run=InsideRun()
        if run then run.deaths=(run.deaths or 0)+1 A.StatsChanged() end
    elseif event=="GROUP_ROSTER_UPDATE" then
        UpdateRoster()
        RepeatResets(4)
        local run=InsideRun()
        if run then run.group=math.max(run.group or 1,GroupSize()) MergeParty(run) end
    elseif event=="BAG_UPDATE_DELAYED" then QueueBags()
    elseif event=="NAME_PLATE_UNIT_ADDED" then PlateAdded(a1)
    elseif event=="NAME_PLATE_UNIT_REMOVED" then PlateRemoved(a1)
    elseif event=="PLAYER_TARGET_CHANGED" then ProbeUnit("target")
    elseif event=="UPDATE_MOUSEOVER_UNIT" then ProbeUnit("mouseover")
    end
end)

local dataVersion=0
local listCache,summaryCache={}, {}
-- Finished runs never change, so their own summary is worked out once.
local runSummaries={}
function A.StatsRunSummary(run)
    if run==(A.statsDB and A.statsDB.current) then return A.StatsSummary({run},{runOnly=true}) end
    local s=runSummaries[run]
    if not s then s=A.StatsSummary({run},{runOnly=true}) runSummaries[run]=s end
    return s
end

function A.StatsDataChanged()
    dataVersion=dataVersion+1
    listCache,summaryCache,runSummaries={}, {}, {}
    S.totals=nil
end

local function Want(filter,run)
    return (not filter.area or run.area==filter.area) and (not filter.char or run.char==filter.char)
        and (not filter.since or (run.start or 0)>=filter.since)
end
local function FilterKey(filter)
    return tostring(filter.area).."|"..tostring(filter.char).."|"..tostring(filter.since)
end

local function FinishedRuns(filter)
    local key=FilterKey(filter)
    local list=listCache[key]
    if list then return list end
    list={}
    local db=A.statsDB
    for _,run in ipairs(db and db.runs or EMPTY) do if Want(filter,run) then list[#list+1]=run end end
    table.sort(list,function(a,b) return (a.start or 0)>(b.start or 0) end)
    listCache[key]=list
    return list
end

function A.StatsRuns(filter)
    filter=filter or EMPTY
    local db=A.statsDB
    if not db then return {} end
    local list=FinishedRuns(filter)
    local current=db.current
    if not (current and Want(filter,current)) then return list end
    -- Newest first, the open run by its start like the others.
    local out,placed={},false
    for i=1,#list do
        if not placed and (current.start or 0)>=(list[i].start or 0) then out[#out+1]=current placed=true end
        out[#out+1]=list[i]
    end
    if not placed then out[#out+1]=current end
    return out
end

function A.RunVendor(run)
    local value=0
    for id,entry in pairs(run.got or EMPTY) do
        local price=entry.price or PriceOf(id)
        if type(price)=="number" then value=value+price*(entry.count or 0) end
    end
    return value
end

-- Loot value: each item at the best of its vendor price, its Auction House price (TSM or
-- Auctionator, when you have one) and, with an enchanter in the group, what disenchanting it gives
-- (blue and purple gear only, valued at the shard's Auction House price).
local DE_BLUE={{25,10978},{30,11084},{35,11138},{40,11139},{45,11177},{50,11178},{55,14343},{999,14344}}
-- Purple gear: 2-4 shards (3 on average) up to level 55, then a Nexus Crystal (1-2 above 60).
local DE_EPIC={{45,11177,3},{50,11178,3},{55,14343,3},{60,20725,1},{999,20725,1.5}}
local function ItemBasics(id)
    local info=C_Item and C_Item.GetItemInfo or GetItemInfo
    if not info then return nil end
    local ok,name,_,quality,level,_,_,_,_,equipLoc,_,_,classID,_,bindType=pcall(info,id)
    if not ok or not name then return nil end
    return quality,level,equipLoc,classID,bindType
end
local enchanting
local function KnowsEnchanting()
    if enchanting~=nil then return enchanting end
    enchanting=false
    pcall(function()
        if GetProfessions and GetProfessionInfo then
            for _,index in ipairs({GetProfessions()}) do
                if index then
                    local _,_,_,_,_,_,skillLine=GetProfessionInfo(index)
                    if skillLine==333 then enchanting=true end
                end
            end
        end
        if not enchanting and GetNumSkillLines and GetSkillLineInfo then
            local want=(C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(7411)) or (GetSpellInfo and GetSpellInfo(7411)) or "Enchanting"
            for i=1,GetNumSkillLines() do
                local name=GetSkillLineInfo(i)
                if name==want or name=="Enchanting" then enchanting=true end
            end
        end
    end)
    return enchanting
end
-- Disenchant values on: your own choice in the meter menu, else on when you know Enchanting.
function A.DisenchantValues()
    if A.db and A.db.meterDisenchant~=nil then return A.db.meterDisenchant end
    return KnowsEnchanting()
end
function A.DisenchantValue(id)
    local quality,level,equipLoc,classID=ItemBasics(id)
    if not quality or (quality~=3 and quality~=4) then return nil end
    if (classID~=2 and classID~=4) or not equipLoc or equipLoc=="" or equipLoc=="INVTYPE_NON_EQUIP_IGNORE" then return nil end
    level=level or 0
    for _,row in ipairs(quality==3 and DE_BLUE or DE_EPIC) do
        if level<=row[1] then
            local price=A.AuctionPriceStable(row[2])
            if not price then return nil end
            return price*(row[3] or 1),row[2]
        end
    end
end
-- Selling on the Auction House costs a 5% cut, so AH prices (items and shards) count at 95%.
local AH_CUT=0.95
-- Auction House price: TradeSkillMaster market value, else your latest Auctionator scan.
function A.AuctionPriceStable(id)
    id=tonumber(id)
    return id and A.AuctionPrice and A.AuctionPrice(id) or nil
end
local GOLD=10000
-- Only items that really sell count at their AH price (all prices before the cut):
-- never gray junk, soulbound items or recipes/schematics (they sit there for weeks);
-- green gear, books, librams and other odd items only from 10g; blue and purple gear from
-- 5g; food, potions, trade goods and the rest from 1g each (no cheap food and water);
-- and everything at least twice its vendor price, else it's not worth the trip.
local function WorthOnAH(ah,vendor,quality,classID,bindType)
    if not ah or ah<=0 then return false end
    if quality==0 or bindType==1 or classID==9 then return false end
    if ah<(vendor or 0)*2 then return false end
    if classID==2 or classID==4 then
        if (quality or 1)>=3 then return ah>=5*GOLD end
        return ah>=10*GOLD
    end
    if classID==12 or classID==15 or classID==nil then return ah>=10*GOLD end
    return ah>=GOLD
end
-- Auction House prices on: your choice in the meter menu, else on.
function A.AuctionValues()
    if A.db and A.db.meterAuction~=nil then return A.db.meterAuction end
    return true
end
local valueCache={}
-- One item's value and where it comes from: "vendor", "ah" or "de".
function A.ItemLootValue(id,entry)
    id=tonumber(id)
    local de=A.DisenchantValues()
    local now=GetTime and GetTime() or 0
    local useAH=A.AuctionValues()
    local c=valueCache[id]
    if c and c.de==de and c.ah==useAH and now-c.at<30 then return c.value,c.source end
    local best,source=(entry and entry.price) or PriceOf(id) or 0,"vendor"
    if type(best)~="number" then best=0 end
    local quality,_,_,classID,bindType=ItemBasics(id)
    quality=quality or (entry and entry.q)
    local ah=useAH and A.AuctionPriceStable(id)
    if ah and WorthOnAH(ah,best,quality,classID,bindType) and ah*AH_CUT>best then best,source=ah*AH_CUT,"ah" end
    if de then
        local shard=A.DisenchantValue(id)
        if shard and shard*AH_CUT>best then best,source=shard*AH_CUT,"de" end
    end
    valueCache[id]={value=best,source=source,de=de,ah=useAH,at=now}
    return best,source
end
-- The run's loot at its best value, and the part of it from each source.
function A.RunLootValue(run)
    local total,parts=0,{vendor=0,ah=0,de=0}
    for id,entry in pairs(run.got or EMPTY) do
        local value,source=A.ItemLootValue(id,entry)
        local amount=value*(entry.count or 0)
        total=total+amount
        parts[source]=parts[source]+amount
    end
    return total,parts
end

-- Tarnished Undermine Reals looted in the run.
local REAL_ID=226404
-- Reals are a currency in Forever (ID 3469); the item count is only a fallback.
local REAL_CURRENCY=3469
function A.RealsInBags()
    local ok,count=pcall(function()
        if C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo then
            local info=C_CurrencyInfo.GetCurrencyInfo(REAL_CURRENCY)
            if info and info.quantity then return info.quantity end
        end
        if C_Item and C_Item.GetItemCount then return C_Item.GetItemCount(REAL_ID) end
        if GetItemCount then return GetItemCount(REAL_ID) end
    end)
    count=ok and Plain(count)
    return type(count)=="number" and count or nil
end
-- Looted plus pushed into the bags; while the run is open, the bag count since the start
-- catches any way they arrive (the larger of the two counts wins).
function A.RunReals(run)
    local n=run.realsPushed or 0
    for id,entry in pairs(run.got or EMPTY) do
        if tonumber(id)==REAL_ID then n=n+(entry.count or 0) end
    end
    if run.realsStart and not run.stop then
        local now=A.RealsInBags()
        if now and now-run.realsStart>n then n=now-run.realsStart end
    end
    if run.realsBag and run.realsBag>n then n=run.realsBag end
    return n
end
A.REAL_ICON=133799 -- the bronze coins of the Tarnished Undermine Real

function A.RunItemCount(run)
    local n=0
    for _,count in pairs(run.quality or EMPTY) do n=n+count end
    return n
end

A.INSTANCE_LIMIT=5 -- per hour; lowered from 10 by Blizzard (Nov 20)
-- An instance counts until one hour after it ends: when you leave it for the last time
-- (you go into a new instance, or it was reset). The instance you are in has no end yet.
-- One run is one instance (split runs end where the next instance began).
function A.StatsInstanceSlots()
    local now=Now()
    local db=A.statsDB
    local slots={}
    -- The limit is per account: every character's instances count (all characters of this
    -- WoW account share these saved stats).
    local function Add(run)
        if not run.start then return end
        local mine=run.char==A.charKey
        local inside=mine and run==(db and db.current) and not run.left
        -- Another character's run still open (logged out inside): it ended when last seen.
        local ends=not inside and (run.left or run.stop or (not mine and run.seen)) or nil
        local free=ends and ends+3600
        if not free or free>now then slots[#slots+1]={run=run,free=free,ends=ends} end
    end
    local runs=db and db.runs or EMPTY
    for i=#runs,math.max(1,#runs-40),-1 do Add(runs[i]) end
    for _,entry in ipairs(db and db.entries or EMPTY) do Add(entry) end
    if db and db.current then Add(db.current) end
    table.sort(slots,function(a,b) return (a.run.start or 0)>(b.run.start or 0) end)
    return slots
end
function A.StatsInstanceLimit()
    local slots=A.StatsInstanceSlots()
    local nextFree
    for _,slot in ipairs(slots) do
        if slot.free and (not nextFree or slot.free<nextFree) then nextFree=slot.free end
    end
    return #slots,A.INSTANCE_LIMIT,nextFree,slots
end

local function Avg(total,count) return count>0 and total/count or 0 end

local function NewSummary()
    return {runs=0,doneRuns=0,doneTime=0,clears=0,time=0,xp=0,rested=0,deleted=0,deletedValue=0,used=0,usedValue=0,questXP=0,kills=0,money=0,spent=0,questMoney=0,deaths=0,wipes=0,levels=0,
        quality={},vendor=0,worth=0,worthParts={vendor=0,ah=0,de=0},vendorQuality={},unpriced=0,bosses={},loot={},areas={},bossKills=0,
        mobs={n=0,xp=0,seen=0,colors={},levels={},elite=0,rare=0},party={},chars={}}
end

-- `live`: the run you are in right now. It counts in the totals, but not in the averages,
-- where its few minutes so far would pull the average run time down.
local function AddRun(s,run,now,live)
    local seconds=A.RunSeconds(run,now)
    s.runs=s.runs+1
    s.time=s.time+seconds
    if not live then s.doneRuns=s.doneRuns+1 s.doneTime=s.doneTime+seconds end
    s.xp=s.xp+(run.xp or 0)
    s.rested=s.rested+(run.restedXP or 0)
    s.questXP=s.questXP+(run.questXP or 0)
    s.kills=s.kills+(run.kills or 0)
    s.money=s.money+(run.money or 0)
    s.spent=s.spent+(run.spent or 0)
    s.questMoney=s.questMoney+(run.questMoney or 0)
    s.deaths=s.deaths+(run.deaths or 0)
    s.levels=s.levels+math.max(0,(run.levelEnd or 0)-(run.level or 0))
    local full=A.RunFullClear(run)
    if full then
        s.clears=s.clears+1
        local clear=LastKillAt(run)
        if clear and (not s.fastest or clear<s.fastest) then s.fastest,s.fastestRun=clear,run end
    end
    local area=s.areas[run.area]
    if not area then area={key=run.area,runs=0,doneRuns=0,doneTime=0,clears=0,time=0,xp=0,rested=0,money=0,last=0,run=run} s.areas[run.area]=area end
    area.runs=area.runs+1
    if not live then area.doneRuns=area.doneRuns+1 area.doneTime=area.doneTime+seconds end
    area.clears=area.clears+(full and 1 or 0)
    area.time=area.time+seconds
    area.xp=area.xp+(run.xp or 0)
    area.rested=(area.rested or 0)+(run.restedXP or 0)
    area.money=area.money+(run.money or 0)-(run.spent or 0)
    if (run.start or 0)>area.last then area.last,area.run=run.start or 0,run end
    local mobs=run.mobs or EMPTY
    local killed=A.RunMobsKilled(run)
    s.mobs.n=s.mobs.n+killed
    s.mobs.xp=s.mobs.xp+(run.kills or 0)
    s.mobs.seen=s.mobs.seen+(mobs.n or 0)
    s.mobs.elite=s.mobs.elite+(mobs.elite or 0)
    s.mobs.rare=s.mobs.rare+(mobs.rare or 0)
    for color,n in pairs(mobs.colors or EMPTY) do s.mobs.colors[color]=(s.mobs.colors[color] or 0)+n end
    for level,n in pairs(mobs.levels or EMPTY) do s.mobs.levels[level]=(s.mobs.levels[level] or 0)+n end
    for _,member in ipairs(run.party or EMPTY) do
        local p=s.party[member.name]
        if not p then p={name=member.name,class=member.class,runs=0,last=0} s.party[member.name]=p end
        p.runs=p.runs+1
        p.class=p.class or member.class
        if (run.start or 0)>p.last then p.last,p.level=run.start or 0,member.level or p.level end
    end
    local vendor,worth=0,0
    for id,entry in pairs(run.got or EMPTY) do
        -- The loot's best value (vendor, Auction House or disenchant shards, after the AH cut).
        if A.ItemLootValue then
            local each,source=A.ItemLootValue(id,entry)
            local amount=(each or 0)*(entry.count or 0)
            worth=worth+amount
            s.worthParts[source]=(s.worthParts[source] or 0)+amount
        end
        local item=s.loot[id]
        if not item then item={id=id,count=0,q=entry.q} s.loot[id]=item end
        item.count=item.count+(entry.count or 0)
        item.q=item.q or entry.q
        if entry.links then
            item.links=item.links or {}
            for variant,known in pairs(entry.links) do
                local v=item.links[variant]
                if not v then v={link=known.link,count=0} item.links[variant]=v end
                v.count=v.count+(known.count or 0)
            end
        end
        local price=entry.price or PriceOf(id)
        if type(price)=="number" then
            local value=price*(entry.count or 0)
            vendor=vendor+value
            local q=entry.q or 1
            s.vendorQuality[q]=(s.vendorQuality[q] or 0)+value
        else
            s.unpriced=s.unpriced+(entry.count or 0)
        end
    end
    if not A.ItemLootValue then worth=vendor end
    s.vendor=s.vendor+vendor
    s.worth=s.worth+worth
    area.money=area.money+worth
    for id,entry in pairs(run.used or EMPTY) do
        s.used=s.used+(entry.count or 0)
        local price=entry.price or PriceOf(id)
        if type(price)=="number" then s.usedValue=s.usedValue+price*(entry.count or 0) end
    end
    for id,entry in pairs(run.deleted or EMPTY) do
        s.deleted=s.deleted+(entry.count or 0)
        local price=entry.price or PriceOf(id)
        if type(price)=="number" then s.deletedValue=s.deletedValue+price*(entry.count or 0) end
    end
    local charKey=run.char or "?"
    local char=s.chars[charKey]
    if not char then char={key=charKey,runs=0,clears=0,time=0,xp=0,money=0,deaths=0,mobs=0,last=0,vendor=0} s.chars[charKey]=char end
    char.runs=char.runs+1
    char.clears=char.clears+(full and 1 or 0)
    char.time=char.time+seconds
    char.xp=char.xp+(run.xp or 0)
    char.money=char.money+(run.money or 0)-(run.spent or 0)
    char.deaths=char.deaths+(run.deaths or 0)
    char.mobs=char.mobs+killed
    char.vendor=char.vendor+worth
    if (run.start or 0)>char.last then char.last,char.level=run.start or 0,run.levelEnd or run.level end
    for _,kill in ipairs(run.bosses or EMPTY) do
        local b=s.bosses[kill.key]
        if not b then b={key=kill.key,name=kill.name,kills=0,wipes=0,fights=0,fightTotal=0,drops={}} s.bosses[kill.key]=b end
        b.kills=b.kills+1
        s.bossKills=s.bossKills+1
        if kill.fight then
            b.fights,b.fightTotal=b.fights+1,b.fightTotal+kill.fight
            if not b.best or kill.fight<b.best then b.best=kill.fight end
        end
    end
    for key,n in pairs(run.wipes or EMPTY) do
        local b=s.bosses[key]
        if not b then b={key=key,kills=0,wipes=0,fights=0,fightTotal=0,drops={}} s.bosses[key]=b end
        b.wipes=b.wipes+n
        s.wipes=s.wipes+n
    end
    for key,drops in pairs(run.drops or EMPTY) do
        local b=s.bosses[key]
        if b then
            for id,n in pairs(drops) do b.drops[id]=(b.drops[id] or 0)+n end
            local links=run.dropLinks and run.dropLinks[key]
            if links then
                b.links=b.links or {}
                for id,link in pairs(links) do b.links[id]=link end
            end
        end
    end
    for q,n in pairs(run.quality or EMPTY) do s.quality[q]=(s.quality[q] or 0)+n end
end

local function Finalize(s,filter)
    s.outsideQuestXP,s.outsideQuestMoney,s.outsideQuests=0,0,0
    local db=A.statsDB
    if db and not (filter and (filter.since or filter.runOnly)) then
        for char,areas in pairs(db.quests) do
            if not (filter and filter.char) or filter.char==char then
                for key,entry in pairs(areas) do
                    if not (filter and filter.area) or filter.area==key then
                        s.outsideQuestXP=s.outsideQuestXP+(entry.xp or 0)
                        s.outsideQuestMoney=s.outsideQuestMoney+(entry.money or 0)
                        s.outsideQuests=s.outsideQuests+(entry.count or 0)
                    end
                end
            end
        end
    end
    s.avgTime=s.doneRuns>0 and Avg(s.doneTime,s.doneRuns) or Avg(s.time,s.runs)
    s.avgXP=Avg(s.xp,s.runs)
    s.xpHour=s.time>=60 and (s.xp-s.rested)/(s.time/3600) or 0
    s.xpHourAll=s.time>=60 and s.xp/(s.time/3600) or 0
    s.moneyHour=s.time>=60 and (s.money-s.spent)/(s.time/3600) or 0
    return s
end

local function Copy(t)
    local c={}
    for k,v in pairs(t) do
        if type(v)=="table" and k~="run" and k~="fastestRun" then c[k]=Copy(v) else c[k]=v end
    end
    return c
end

function A.StatsSummary(runs,filter)
    local s=NewSummary()
    local now=Now()
    local current=A.statsDB and A.statsDB.current
    for _,run in ipairs(runs) do AddRun(s,run,now,run==current) end
    return Finalize(s,filter)
end

function A.StatsSummaryFor(filter)
    filter=filter or EMPTY
    local key=FilterKey(filter)
    local base=summaryCache[key]
    if not base then
        base=NewSummary()
        for _,run in ipairs(FinishedRuns(filter)) do AddRun(base,run) end
        summaryCache[key]=base
    end
    local db=A.statsDB
    local current=db and db.current
    if current and Want(filter,current) then
        local s=Copy(base)
        AddRun(s,current,Now(),true)
        return Finalize(s,filter)
    end
    return Finalize(base,filter)
end

local function BaseTotals()
    if S.totals then return S.totals end
    local totals={}
    for _,run in ipairs(A.statsDB and A.statsDB.runs or EMPTY) do
        for _,kill in ipairs(run.bosses or EMPTY) do
            local t=totals[kill.key] or {kills=0,drops={}}
            t.kills=t.kills+1
            totals[kill.key]=t
        end
        for key,drops in pairs(run.drops or EMPTY) do
            local t=totals[key] or {kills=0,drops={}}
            for id,n in pairs(drops) do t.drops[id]=(t.drops[id] or 0)+n end
            totals[key]=t
        end
    end
    S.totals=totals
    return totals
end

local function KeyTotals(key,itemID,totals,current)
    local t=totals[key]
    local kills,drops=t and t.kills or 0,t and t.drops[itemID] or 0
    if current then
        for _,kill in ipairs(current.bosses or EMPTY) do if kill.key==key then kills=kills+1 end end
        local d=current.drops and current.drops[key]
        if d and d[itemID] then drops=drops+d[itemID] end
    end
    return kills,drops
end

function A.StatsItemDrops(itemID)
    if not A.statsDB or not itemID then return nil end
    local totals=BaseTotals()
    local current=A.statsDB.current
    local info=S.itemBoss and S.itemBoss[itemID]
    if info then
        local kills,drops=KeyTotals("npc:"..info.boss.id,itemID,totals,current)
        if kills==0 then return nil end
        return drops,kills,info.boss
    end
    local keys={}
    for key,t in pairs(totals) do if t.drops[itemID] then keys[key]=true end end
    if current then for key,d in pairs(current.drops or EMPTY) do if d[itemID] then keys[key]=true end end end
    local drops,kills=0,0
    for key in pairs(keys) do
        local k,d=KeyTotals(key,itemID,totals,current)
        kills,drops=kills+k,drops+d
    end
    if drops==0 then return nil end
    return drops,kills
end

function A.StatsDropText(itemID)
    local drops,kills=A.StatsItemDrops(itemID)
    if not drops then return nil end
    if drops==0 then return L["Your runs: not seen in %d kills"]:format(kills) end
    return L["Your runs: dropped %d× in %d kills (%d%%)"]:format(drops,kills,math.floor(drops/math.max(1,kills)*100+0.5))
end

function A.StatsDeleteRuns(filter)
    local db=A.statsDB
    if not db then return 0 end
    local function Match(run)
        return (not filter.id or run.id==filter.id) and (not filter.area or run.area==filter.area)
            and (not filter.char or run.char==filter.char) and (not filter.since or (run.start or 0)>=filter.since)
            and (not filter.before or (run.start or 0)<filter.before)
    end
    local keep,removed={},0
    for _,run in ipairs(db.runs) do
        if Match(run) then removed=removed+1 else keep[#keep+1]=run end
    end
    db.runs=keep
    -- The open run too; if you are inside, a fresh run starts from now.
    if db.current and Match(db.current) then
        db.current=nil
        removed=removed+1
        if SetRunEvents then SetRunEvents(false) end
        if S.inside then A.StatsUpdateLocation() end
    end
    if not filter.id and not filter.since and not filter.before then
        for char,areas in pairs(db.quests) do
            if not filter.char or filter.char==char then
                if filter.area then areas[filter.area]=nil else db.quests[char]={} end
            end
        end
    end
    A.StatsDataChanged()
    A.StatsChanged()
    return removed
end


for locale,t in pairs({deDE={"Beute","Händler"},frFR={"butin","marchand"},esES={"botín","vendedor"},esMX={"botín","vendedor"},itIT={"bottino","mercante"},ptBR={"saque","vendedor"},ruRU={"добыча","торговец"},koKR={"획득","상인"},zhCN={"掉落","商人"},zhTW={"掉落","商人"}}) do
    A.locales[locale]=A.locales[locale] or {}
    A.locales[locale]["drop"]=A.locales[locale]["drop"] or t[1]
    A.locales[locale]["vendor"]=A.locales[locale]["vendor"] or t[2]
end
