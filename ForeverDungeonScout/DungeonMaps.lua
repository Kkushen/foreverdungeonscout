local _, A = ...
local L = A.L

function A.CreateDungeonMapUI(f)
    local map=CreateFrame("Frame",nil,f.dungeonPage or f)
    map:SetPoint("TOPLEFT",f.questPanel,"TOPLEFT")
    map:SetPoint("BOTTOMRIGHT",f.detail,"BOTTOMRIGHT")
    map.floor=1
    map.zoom=1
    -- The floor is drawn on a canvas inside a scroll frame: the wheel zooms around the
    -- cursor, dragging moves the map, right-click shows the whole floor again.
    local view=CreateFrame("ScrollFrame",nil,map)
    view:SetAllPoints(map)
    local canvas=CreateFrame("Frame",nil,view)
    canvas:SetSize(1,1)
    view:SetScrollChild(canvas)
    map.view,map.canvas=view,canvas
    canvas.tiles={}
    for i=1,12 do canvas.tiles[i]=canvas:CreateTexture(nil,"ARTWORK") end
    map.tiles=canvas.tiles
    local function Clamp(value,range) return math.max(0,math.min(range,value)) end
    local function CursorInView()
        local x,y=GetCursorPosition()
        local scale=view:GetEffectiveScale()
        return x/scale-(view:GetLeft() or 0),(view:GetTop() or 0)-y/scale
    end
    function map:SetZoom(zoom,cx,cy)
        local old=self.zoom
        zoom=math.max(1,math.min(4,zoom))
        if math.abs(zoom-old)<0.01 then return end
        cx=cx or view:GetWidth()/2
        cy=cy or view:GetHeight()/2
        local px,py=(view:GetHorizontalScroll()+cx)/old,(view:GetVerticalScroll()+cy)/old
        self.zoom=zoom
        A.RefreshDungeonMap(A.CurrentArea())
        view:UpdateScrollChildRect()
        view:SetHorizontalScroll(Clamp(px*zoom-cx,view:GetHorizontalScrollRange()))
        view:SetVerticalScroll(Clamp(py*zoom-cy,view:GetVerticalScrollRange()))
    end
    view:EnableMouse(true)
    view:EnableMouseWheel(true)
    view:SetScript("OnMouseWheel",function(_,delta)
        local cx,cy=CursorInView()
        map:SetZoom(map.zoom*(delta>0 and 1.25 or 0.8),cx,cy)
    end)
    view:SetScript("OnMouseDown",function(self,button)
        if A.mapCoords and button=="LeftButton" and IsShiftKeyDown() and canvas.box then
            local x,y=CursorInView()
            local box=canvas.box
            x=(x+self:GetHorizontalScroll()-box[1])/box[3]*100
            y=(y+self:GetVerticalScroll()-box[2])/box[4]*100
            local area=A.CurrentArea()
            A.db.mapSpots=A.db.mapSpots or {}
            table.insert(A.db.mapSpots,{area=area and area.id,floor=map.floor,x=math.floor(x*10+0.5)/10,y=math.floor(y*10+0.5)/10,at=time()})
            A.Say(("%d: %s · %d · %.1f, %.1f"):format(#A.db.mapSpots,area and A.AreaName(area) or "?",map.floor,x,y))
            return
        end
        if button=="RightButton" then map:SetZoom(1) return end
        if button~="LeftButton" or map.zoom<=1 then return end
        local x,y=GetCursorPosition()
        self.dragX,self.dragY=x,y
        self.startH,self.startV=self:GetHorizontalScroll(),self:GetVerticalScroll()
        self:SetScript("OnUpdate",function(v)
            if not IsMouseButtonDown("LeftButton") then v:SetScript("OnUpdate",nil) return end
            local nx,ny=GetCursorPosition()
            local scale=v:GetEffectiveScale()
            v:SetHorizontalScroll(Clamp(v.startH-(nx-v.dragX)/scale,v:GetHorizontalScrollRange()))
            v:SetVerticalScroll(Clamp(v.startV+(ny-v.dragY)/scale,v:GetVerticalScrollRange()))
        end)
    end)
    view:SetScript("OnMouseUp",function(self) self:SetScript("OnUpdate",nil) end)
    view:SetScript("OnEnter",function(self) A.Tip(self,L["Dungeon map"],L["Mouse wheel zooms, drag to move, right-click shows the whole floor."]) end)
    view:SetScript("OnLeave",A.HideTip)
    -- Controls and the floor name sit above the map.
    local top=CreateFrame("Frame",nil,map)
    top:SetAllPoints(map)
    top:SetFrameLevel(view:GetFrameLevel()+10)
    map.top=top
    map.label=top:CreateFontString(nil,"OVERLAY","GameFontNormalLarge")
    map.label:SetPoint("TOP",map,"TOP",0,-8)
    map.label:SetShadowColor(0,0,0,1)
    map.label:SetShadowOffset(1,-1)
    map.note=top:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    map.note:Hide()
    map.floorBar=CreateFrame("Frame",nil,top)
    map.floorBar:SetPoint("TOPLEFT",map,"TOPLEFT",8,-6)
    map.floorBar:SetSize(1,22)
    map.empty=A.Text(top,"GameFontHighlight",12,-70,500,L["A dungeon layout is not available for this instance yet."])
    map.auto=A.Button(top,"",120,22)
    map.auto:SetPoint("TOPRIGHT",map,"TOPRIGHT",-8,-6)
    map.auto:SetScript("OnClick",function()
        A.db.dungeonMapAuto=(A.db.dungeonMapAuto==false)
        A.RefreshDungeonMap(A.CurrentArea())
    end)
    map.auto:SetScript("OnEnter",function(self)
        GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
        GameTooltip:SetText(self:GetText() or "")
        GameTooltip:AddLine(L["Open this map when you open the world map inside the dungeon."],1,1,1,true)
        GameTooltip:Show()
    end)
    map.auto:SetScript("OnLeave",function() GameTooltip:Hide() end)
    map.canvas.onFloor=function(floor) map.floor=floor map.zoom=1 A.RefreshDungeonMap(A.CurrentArea()) end
    map:SetScript("OnSizeChanged",function() if map:IsShown() then A.RefreshDungeonMap(A.CurrentArea()) end end)
    map:Hide()
    f.mapPanel=map
end

-- Map art from the game client itself. New Forever dungeons (Ruins of Lordaeron,
-- Hall of Thanes, ...) have maps in the client but not in our shipped tiles, so
-- we find their uiMap by name once and draw the client's own art tiles.
local mapIndex
local function Normalize(name)
    return (name or ""):lower():gsub("^the%s+",""):gsub("[^%w]","")
end
local function DungeonMapIndex()
    if mapIndex then return mapIndex end
    mapIndex={}
    if not (C_Map and C_Map.GetMapInfo) then return mapIndex end
    local dungeonType=Enum and Enum.UIMapType and Enum.UIMapType.Dungeon or 4
    -- Ask the client for its actual map tree instead of probing thousands of IDs.
    if C_Map.GetMapChildrenInfo then
        local ok,children=pcall(C_Map.GetMapChildrenInfo,947,nil,true)
        if ok and type(children)=="table" then
            for _,info in ipairs(children) do
                if info.mapID and info.name and info.mapType==dungeonType then
                    local key=Normalize(info.name)
                    if not mapIndex[key] then mapIndex[key]=info.mapID end
                end
            end
            return mapIndex
        end
    end
    -- Compatibility fallback for clients without map-tree enumeration.
    for id=1,5000 do
        local ok,info=pcall(C_Map.GetMapInfo,id)
        if ok and info and info.name and info.mapType==dungeonType then
            local key=Normalize(info.name)
            if not mapIndex[key] then mapIndex[key]=id end
        end
    end
    return mapIndex
end

local function ClientFloor(uiMapID,label)
    if not (C_Map.GetMapArtLayers and C_Map.GetMapArtLayerTextures) then return nil end
    local ok,layers=pcall(C_Map.GetMapArtLayers,uiMapID)
    local layer=ok and layers and layers[1]
    if not layer or not layer.layerWidth or not layer.tileWidth or layer.tileWidth<1 then return nil end
    local okTextures,textures=pcall(C_Map.GetMapArtLayerTextures,uiMapID,1)
    if not okTextures or not textures or #textures==0 then return nil end
    return {label=label,width=layer.layerWidth,height=layer.layerHeight,tileWidth=layer.tileWidth,tileHeight=layer.tileHeight,
        columns=math.ceil(layer.layerWidth/layer.tileWidth),textures=textures,client=true}
end

local clientFloors={}
function A.ClientDungeonFloors(area)
    if clientFloors[area.id]~=nil then return clientFloors[area.id] or nil end
    if not (C_Map and C_Map.GetMapInfo) then return nil end
    if area.kind=="outdoor" and area.uiMapId then
        local floor=ClientFloor(area.uiMapId,area.zone)
        if floor then
            -- All exploration overlays, so unexplored parts of the zone are drawn too.
            floor.overlays=A.data.zoneOverlays and A.data.zoneOverlays[tostring(area.uiMapId)]
            clientFloors[area.id]={floor}
            return clientFloors[area.id]
        end
        return nil
    end
    clientFloors[area.id]=false
    local index=DungeonMapIndex()
    local uiMapID
    for _,name in ipairs({area.name,A.AreaName(area)}) do
        uiMapID=uiMapID or index[Normalize(name)]
    end
    -- A raid can name its client map directly (Onyxia's Lair is not found by name everywhere).
    uiMapID=uiMapID or (area.raid and area.raid.uiMap)
    if not uiMapID then return nil end
    local members={{mapID=uiMapID}}
    if C_Map.GetMapGroupID and C_Map.GetMapGroupMembersInfo then
        local okGroup,group=pcall(C_Map.GetMapGroupID,uiMapID)
        if okGroup and group then
            local okMembers,list=pcall(C_Map.GetMapGroupMembersInfo,group)
            if okMembers and list and #list>0 then members=list end
        end
    end
    local floors={}
    for _,member in ipairs(members) do
        local floor=ClientFloor(member.mapID,member.name)
        if floor then floors[#floors+1]=floor end
    end
    if #floors>0 then clientFloors[area.id]=floors return floors end
    return nil
end

-- Shipped Blizzard tiles (classic dungeons): 1002x668 art in a 4x3 grid of 256 px tiles.
local shippedFloors={}
-- The Forever dungeons use painted maps (Media/Maps/Painted, credits in Media/Maps/CREDITS.txt):
-- one 1024 px picture per floor, the map in its top 1024×683, drawn whole with its watermark.
local PAINTED={
    ["new-0"]={{file="HallOfThanes"}},
    ["new-1"]={{file="RuinsOfLordaeron"}},
    ["new-2"]={{file="ExcavationSiteWetlands"}},
    ["new-3"]={{label="The Underbelly",file="CityOfDalaranSewers"},{label="City",file="CityOfDalaranCity"}},
    ["new-4"]={{label="The Drowned City",file="DrownedCity"},{label="Atal'Byzal",file="DrownedCityAtalByzal"}},
    ["new-5"]={{file="KroldokStronghold"}},
    ["new-6"]={{file="AlcazPrison1"},{file="AlcazPrison2"}},
    ["new-7"]={{label="Blackmaw Grove",file="BlackmawHoldGrove"},{label="Festering Grotto",file="BlackmawHoldFesteringGrotto"},
        {label="Depths of the Fallen Grove",file="BlackmawHoldFallenGrove"},{label="Depths of the Elders",file="BlackmawHoldElders"},
        {label="Depths of the Burrow",file="BlackmawHoldBurrow"},{label="Depths of Forbidden Magic",file="BlackmawHoldForbiddenMagic"}},
    ["new-8"]={{file="ShapersTerrace"}},
    -- Raids (area id "raid-<id>"): the map fills the top 1024x768 of the 1024 px picture.
    ["raid-barrow"]={{file="BarrowDeeps",width=1024,height=768}},
    ["raid-hyjal"]={{file="HyjalSummit",width=1024,height=660}},
}
-- Boss spots on the painted maps ({floor, x%, y%}).
local PAINTED_PINS={
    -- The Hall of Thanes
    [261306]={1,51.3,67.6}, [261311]={1,51.1,51.3}, [261316]={1,73.5,46.5}, [261319]={1,51.2,18.6},
    -- Ruins of Lordaeron
    [250483]={1,70.8,46.8}, [250660]={1,60.1,72.1}, [250631]={1,42,52.7}, [250657]={1,47.7,65.7},
    [256097]={1,37.5,23.3}, [256035]={1,38.1,65.2},
    -- Excavation Site: Wetlands
    [260322]={1,58.3,35.5}, [260325]={1,31.7,52.1}, [260326]={1,35.4,66.9},     -- City of Dalaran: the Underbelly, then the city
    [247126]={1,54.8,51.4}, [247032]={1,69.3,16.7},
    [245999]={2,52.5,83.9}, [246003]={2,51.7,55.4}, [246017]={2,60.8,42.7}, [246016]={2,67.5,52.7},
    [246008]={2,42.6,71.3}, [246020]={2,51,34.3},
    -- The Drowned City
    [270882]={1,70.1,55.7}, [270883]={1,51.7,71.1}, [270884]={1,56,36.8}, [270885]={1,35.7,53.6}, [270886]={1,21,53.6},
    [263886]={2,67.8,56.3},
    -- Krol'dok Stronghold
    [258966]={1,30.9,70.3}, [258972]={1,41.6,74.1}, [259281]={1,63,53.2}, [258964]={1,41,52.3}, [264773]={1,63.1,41.1},
    [258968]={1,68.6,21.5},
    -- Alcaz Prison
    [255391]={1,64.4,34.1}, [255997]={1,35.9,71.8}, [256236]={1,25.3,19.2}, [257016]={2,40.1,70.6}, [255702]={2,64.4,70.4},
    -- Blackmaw Hold
    [247206]={1,38.6,66.6}, [247198]={1,66.9,77.4}, [247195]={2,45.4,34.5}, [247231]={3,57.1,37.3}, [247209]={4,43.5,35.7},
    [247207]={5,54.8,36.5}, [247234]={6,64.5,58.4},
    -- Shaper's Terrace
    [253201]={1,12.7,41.2}, [261812]={1,60.5,72.8}, [261813]={1,37.6,65.4}, [262127]={1,83.3,62.2}, [261974]={1,14.2,64.8},
    [262297]={1,12.2,16}, [262081]={1,45.9,68.1}, [272561]={1,49,33.4}, [261811]={1,66.8,39}, [261809]={1,73.8,61.8},
    -- Barrow Deeps (Chillhowl, Elder Tangleclaw and Khalith placed in game 12 Dec; Well of Sorrow
    -- and Amethrax still guesses).
    [259867]={1,47.3,52.7}, [259904]={1,77.6,22.1}, [259902]={1,19.0,52.8}, [259866]={1,26.0,83.3}, [259907]={1,48.2,23.1},
    -- Hyjal Summit, painted map of 12 Dec. Placed in game: Anara Chillwind, Elder Minderel, Tracker
    -- Stillwind, Council of Thorns, The Wild King. The rest follow Wowhead's spawn coordinates in
    -- Hyjal Summit (zone 16597), scaled from the three south bosses: Bandalar on the star-shaped
    -- plaza in the middle (37.6, 43.7 on Wowhead), Old Gloomlurker north at the murky pond (41, 37),
    -- then east along one line: Ancient of Decay (43, 44), Time-Lost Battalion (Vaelorian, 47, 44),
    -- Sylvestris Dusksong (52, 44), and Kathris south-east of them (54, 50.5). Gharalis and Nythus
    -- have no coordinates yet. Bosses without an npc id go by name.
    [249787]={1,37.7,67.1}, [253861]={1,31.6,91.5}, [250074]={1,21.3,85}, [250082]={1,33.3,79.1}, [256466]={1,93.9,68.5},
    [249790]={1,43.6,48.7}, [250070]={1,53.5,22.3}, [250075]={1,58.3,31.6},
    [250076]={1,59.4,49.6}, [250081]={1,75.8,49.2}, [257638]={1,89.6,49}, [250077]={1,68.2,48.1},
    [250078]={1,83.9,75.5}, -- Nythus the Dreambound
}

-- Pins you placed yourself (Alt+drag on a pin, Alt+right-click for the next floor), saved for
-- the account: FiveeverDungeonGuideDB.account.pinOverrides["<boss id>"] (and "<id>p" on painted
-- maps) = {floor, x%, y%}. Alt+Shift+right-click puts a pin back where the guide has it.
local function PinOverrides()
    local account=FiveeverDungeonGuideDB and FiveeverDungeonGuideDB.account
    if not account then return nil end
    account.pinOverrides=account.pinOverrides or {}
    -- 1.9.10 built these placed pins into the guide: the saved copies go (and the Lower Spire
    -- quest pins, whose numbering changed).
    if not account.pinsBaked1910 then
        account.pinsBaked1910=true
        local baked={["10220"]=true,["10268"]=true,["10376"]=true,["10502"]=true,["10503"]=true,["10504"]=true,["10505"]=true,["10507"]=true,["10508"]=true,["10584"]=true,["10596"]=true,["10901"]=true,["11467"]=true,["11622"]=true,["14516"]=true,["16080"]=true,["16118"]=true,["247209p"]=true,["9196"]=true,["9217"]=true,["9218"]=true,["9219"]=true,["9236"]=true,["9237"]=true,["9568"]=true,["9596"]=true,["9718"]=true,["9736"]=true,["q:lbrs:2"]=true,["q:lbrs:3"]=true,["q:lbrs:4"]=true,["q:lbrs:5"]=true,["q:lbrs:6"]=true,["q:lbrs:7"]=true,["q:lbrs:8"]=true,["q:new-7:1"]=true,["q:scholo:1"]=true,["q:scholo:2"]=true,["q:scholo:3"]=true,["q:scholo:4"]=true,["q:scholo:5"]=true,["q:scholo:6"]=true}
        for key in pairs(account.pinOverrides) do
            if baked[key] or tostring(key):match("^q:lbrs:") then account.pinOverrides[key]=nil end
        end
    end
    -- 1.9.11: the next batch of placed pins went into the guide.
    if not account.pinsBaked1911 then
        account.pinsBaked1911=true
        local baked={["10080"]=true,["10081"]=true,["10082"]=true,["11492"]=true,["12201"]=true,["12203"]=true,["13280"]=true,["13596"]=true,["16097"]=true,["161495"]=true,["3974"]=true,["5708"]=true,["5710"]=true,["5711"]=true,["5719"]=true,["5720"]=true,["5721"]=true,["5722"]=true,["7271"]=true,["7272"]=true,["7274"]=true,["7275"]=true,["7604"]=true,["7796"]=true,["8127"]=true,["8580"]=true,["8923"]=true,["8983"]=true,["9016"]=true,["9019"]=true,["9025"]=true,["9027"]=true,["9028"]=true,["9029"]=true,["9030"]=true,["9031"]=true,["9032"]=true,["9041"]=true,["9042"]=true,["9056"]=true,["9319"]=true,["9502"]=true,["9537"]=true,["q:brd:2"]=true,["q:brd:3"]=true,["q:new-7:2"]=true,["q:sm:3"]=true}
        for key in pairs(account.pinOverrides) do if baked[key] then account.pinOverrides[key]=nil end end
    end
    if not account.pinsBaked1911b then
        account.pinsBaked1911b=true
        account.pinOverrides["e:strat:2"]=nil -- Stratholme main gate, now in the guide
    end
    -- 1.12.9: the Barrow Deeps pins placed in game went into the guide.
    -- 1.12.17: pins placed in game went into the guide, and Hyjal Summit has a new map.
    if not account.pinsBaked3 then
        account.pinsBaked3=true
        local raid={["259867p"]=1,["259904p"]=1,["259902p"]=1,["259866p"]=1,["259907p"]=1,["249790p"]=1,["250077p"]=1,
            ["250082p"]=1,["256466p"]=1,["250070p"]=1,["250075p"]=1,["250076p"]=1,["250081p"]=1,["257638p"]=1,["249787p"]=1,
            ["253861p"]=1,["250074p"]=1,["Nythus the Dreamboundp"]=1}
        for key in pairs(account.pinOverrides) do
            if type(key)=="string" and (raid[key] or key:find("^e:raid%-")) then account.pinOverrides[key]=nil end
        end
    end
    -- 1.12.22: Bandalar placed in game (central plaza); a new Hyjal Summit map.
    if not account.pinsBaked5 then
        account.pinsBaked5=true
        account.pinOverrides["249790p"]=nil
    end
    -- 1.12.43: every pin placed in game on 17 Dec went into the guide.
    if not account.pinsBaked1243 then
        account.pinsBaked1243=true
        local baked={["10080"]=true,["10081"]=true,["10082"]=true,["10393"]=true,["10435"]=true,["10436"]=true,["10437"]=true,["10438"]=true,["10439"]=true,["10440"]=true,["10516"]=true,["10558"]=true,["10808"]=true,["10809"]=true,["10811"]=true,["10813"]=true,["10997"]=true,["11032"]=true,["11058"]=true,["11120"]=true,["11143"]=true,["11517"]=true,["11518"]=true,["11519"]=true,["11520"]=true,["12201"]=true,["12203"]=true,["12225"]=true,["12236"]=true,["12237"]=true,["12258"]=true,["12902"]=true,["13282"]=true,["13596"]=true,["13601"]=true,["1663"]=true,["1666"]=true,["1696"]=true,["1716"]=true,["1717"]=true,["1720"]=true,["1763"]=true,["181083"]=true,["245999p"]=true,["246003p"]=true,["246008p"]=true,["246016p"]=true,["246017p"]=true,["246020p"]=true,["247032p"]=true,["247126p"]=true,["249787p"]=true,["250074p"]=true,["250075p"]=true,["250076p"]=true,["250077p"]=true,["250081p"]=true,["250082p"]=true,["250483p"]=true,["250631p"]=true,["250657p"]=true,["250660p"]=true,["253201p"]=true,["253861p"]=true,["255391p"]=true,["255702p"]=true,["255997p"]=true,["256035p"]=true,["256097p"]=true,["256236p"]=true,["257016p"]=true,["257638p"]=true,["258964p"]=true,["258966p"]=true,["258968p"]=true,["258972p"]=true,["259281p"]=true,["260322p"]=true,["260325p"]=true,["260326p"]=true,["261306p"]=true,["261311p"]=true,["261316p"]=true,["261319p"]=true,["261809p"]=true,["261811p"]=true,["261812p"]=true,["261813p"]=true,["261974p"]=true,["262081p"]=true,["262127p"]=true,["262297p"]=true,["263886p"]=true,["264773p"]=true,["270882p"]=true,["270883p"]=true,["270884p"]=true,["270885p"]=true,["270886p"]=true,["272561p"]=true,["2748"]=true,["3586"]=true,["3653"]=true,["3654"]=true,["3669"]=true,["3670"]=true,["3671"]=true,["3673"]=true,["3674"]=true,["3872"]=true,["3886"]=true,["3887"]=true,["3914"]=true,["3927"]=true,["3974"]=true,["3975"]=true,["3976"]=true,["3977"]=true,["3983"]=true,["4274"]=true,["4275"]=true,["4278"]=true,["4279"]=true,["4420"]=true,["4421"]=true,["4422"]=true,["4424"]=true,["4425"]=true,["4428"]=true,["4438"]=true,["4542"]=true,["4543"]=true,["4829"]=true,["4830"]=true,["4831"]=true,["4832"]=true,["4842"]=true,["4854"]=true,["4887"]=true,["5775"]=true,["5912"]=true,["6168"]=true,["6228"]=true,["6229"]=true,["6235"]=true,["6243"]=true,["639"]=true,["642"]=true,["643"]=true,["644"]=true,["645"]=true,["646"]=true,["647"]=true,["6487"]=true,["6488"]=true,["6489"]=true,["6490"]=true,["6906"]=true,["6907"]=true,["6908"]=true,["6910"]=true,["7023"]=true,["7079"]=true,["7206"]=true,["7228"]=true,["7267"]=true,["7271"]=true,["7272"]=true,["7273"]=true,["7274"]=true,["7275"]=true,["7291"]=true,["7354"]=true,["7355"]=true,["7356"]=true,["7357"]=true,["7358"]=true,["7361"]=true,["7604"]=true,["7795"]=true,["7796"]=true,["7797"]=true,["7800"]=true,["8127"]=true,["8567"]=true,["e:bfd:1"]=true,["e:gnomer:1"]=true,["e:gnomer:2"]=true,["e:mara:2"]=true,["e:rfk:1"]=true,["e:sm:1"]=true,["e:sm:2"]=true,["e:sm:3"]=true,["e:sm:4"]=true,["e:strat:1"]=true,["e:uldaman:1"]=true,["e:uldaman:2"]=true,["q:bfd:2"]=true,["q:new-6:1"]=true,["q:strat:2"]=true,["q:strat:3"]=true,["q:strat:4"]=true,["q:strat:5"]=true}
        for key in pairs(account.pinOverrides) do if baked[key] then account.pinOverrides[key]=nil end end
    end
    -- 1.12.21: the Hyjal pins placed in game on 12 Dec went into the guide.
    if not account.pinsBaked4 then
        account.pinsBaked4=true
        for _,key in ipairs({"249787p","253861p","250074p","250082p"}) do account.pinOverrides[key]=nil end
    end
    -- 1.12.10: a new Barrow Deeps map; spots placed on the old one no longer fit.
    if not account.pinsBakedBarrow2 then
        account.pinsBakedBarrow=true
        account.pinsBakedBarrow2=true
        for _,key in ipairs({"259866p","259867p","259902p","259904p","e:raid-barrow:1","e:raid-barrow:2","e:raid-barrow:3"}) do
            account.pinOverrides[key]=nil
        end
    end
    return account.pinOverrides
end
-- Quest items bosses drop -> the quests that ask for them (classic quest data, plus Forever
-- quests whose objective names the item). A boss pin gets its "?" only while one is in your log.
local BOSS_QUEST_ITEMS={[2874]={373},[2926]={391},[3628]={377},[3630]={386},[3637]={166},[3640]={378},[5442]={1014},[5792]={1101},[5793]={1102},[5881]={1200,6561},[6212]={1446},[6841]={1838},[7080]={9232,9234,9235,9236,9237,9238,9239,9240,9241,9242,9243,9244,9245,9246},[7670]={2201,2339},[7672]={2204,2339},[7741]={2240},[8053]={1956},[8548]={2768},[8707]={2770},[9234]={2846},[9299]={2841},[9471]={2991},[9738]={914},[9739]={914},[9740]={914},[9741]={914},[10420]={3341},[10441]={6981},[10454]={3373},[10660]={3527},[10661]={3527},[10999]={3802},[11126]={3907},[11140]={3981,4362},[11268]={4063},[11312]={4126,4134},[12335]={4742},[12336]={4742},[12337]={4742},[12534]={4867},[12630]={4974},[12780]={5089},[12845]={5122},[13172]={5214},[13251]={5263},[13523]={5384},[13725]={5515},[14540]={5761},[16663]={6502,6602},[17008]={6522},[17322]={6821},[17702]={7044},[17703]={7044},[18356]={7498},[18357]={7499},[18358]={7500},[18359]={7501},[18360]={7502},[18361]={7503},[18362]={7504},[18363]={7505},[18364]={7506},[18426]={7488,7489},[18880]={8258},[20019]={8232},[20022]={8236},[20025]={8257},[20085]={8253},[21984]={8966,8967,8968,8969},[94968]={94968,94982},[94972]={94972,94984},[249696]={92069},[249697]={92069},[270180]={95646},[270865]={95664,95810,98823,98824},[270866]={95664,95810,98823,98824},[271100]={95697},[273883]={96332,96381},[274029]={96335},[276890]={96772},[276893]={97173,97198},[277129]={97197},[282712]={98685},[284845]={98815}}
-- Bosses a quest asks you to kill (classic kill objectives, plus quests whose objective says
-- to kill/defeat the boss by name): their pin gets the "?" too while the quest is in your log.
local BOSS_KILL_QUESTS={[639]={166},[1663]={377},[1666]={378},[1696]={386},[1716]={391},[3974]={1048,1053},[3975]={1048,1053},[3976]={1048,1053},[3977]={1048,1053},[4421]={1101},[4832]={1200},[7271]={96770,96775},[7358]={3636},[7800]={2929},[9017]={3907,4263},[9019]={4003,4362},[9033]={4132},[9196]={4903,5081},[9237]={4903,5081},[9568]={4903,5081},[10220]={4701,4724},[10363]={5102},[10432]={4771},[10440]={5263},[10506]={5384},[10811]={5251},[10899]={5127},[11261]={5382},[11486]={7461},[11489]={7643},[11496]={7461},[11518]={5728},[11519]={5728,5729},[12201]={7064,7065},[12902]={6565},[14516]={7647},[246016]={92489},[247126]={96986},[250657]={92422},[250660]={95250},[255997]={96332,96381},[256236]={96335},[258964]={94984},[260808]={95646},[261306]={96395},[261319]={96393},[261813]={95924},[270883]={95776},[270884]={95791}}
local function KillQuestsInLog(bossID)
    local list
    for _,questID in ipairs(BOSS_KILL_QUESTS[bossID] or {}) do
        if A.QuestInLog and A.QuestInLog(questID) and not (A.QuestReady and A.QuestReady(questID)) then
            list=list or {}
            list[#list+1]=questID
        end
    end
    return list
end
local function OnQuestFor(itemID)
    for _,questID in ipairs(BOSS_QUEST_ITEMS[itemID] or {}) do
        if A.QuestInLog and A.QuestInLog(questID) and not (A.QuestReady and A.QuestReady(questID)) then return true end
    end
    return false
end
local function PinKey(boss,painted) return tostring(boss.id or boss.name)..(painted and "p" or "") end
local function PinPos(boss,painted)
    local overrides=PinOverrides()
    local own=overrides and overrides[PinKey(boss,painted)]
    if type(own)=="table" and own[1] then return own end
    return painted and PAINTED_PINS[boss.id or boss.name] or boss.mapPos
end
A.BossPinPos=PinPos

-- Ways between floors ({floor, x%, y%, to floor}).
local TRANSITIONS={
    ["deadmines"]={{1,61.5,61.0,2}},
    ["bfd"]={{2,45.9,77.3,3}},
    ["sfk"]={{1,14.5,86.4,2},{2,51.5,91.5,7}},
    ["gnomer"]={{2,43.5,81.3,3},{3,37.0,72.0,4},{4,44.0,72.6,3}},
    ["new-3"]={{1,77.8,56.4,2}},
    ["new-4"]={{1,57.5,59.9,2}},
    ["new-6"]={},
}

-- Blizzard's own dungeon map tiles are read from the game client (Interface\WorldMap\<map>\<tile>):
-- the addon ships no copies of Blizzard art.
local probe
local function ClientHas(path)
    if not probe then probe=UIParent:CreateTexture(nil,"BACKGROUND") probe:Hide() end
    local ok,loaded=pcall(probe.SetTexture,probe,path)
    return ok and loaded~=false
end
local function TilePath(tile)
    local dir=tile:match("^(%a+)")
    local client=dir and ("Interface\\WorldMap\\"..dir.."\\"..tile)
    if client and ClientHas(client) then return client,true end
    return client,false
end
-- /fds maptest: which dungeons' map tiles the client has itself.
function A.MapTileReport()
    local have,missing={}, {}
    for areaID,floors in pairs(A.dungeonMaps or {}) do
        local yes,no=0,0
        for _,floor in ipairs(floors) do
            for _,tile in ipairs(floor.tiles or {}) do
                if type(tile)=="number" then yes=yes+1
                else local _,client=TilePath(tile) if client then yes=yes+1 else no=no+1 end end
            end
        end
        if no==0 then have[#have+1]=areaID else missing[#missing+1]=areaID.." ("..no.."/"..(yes+no)..")" end
    end
    table.sort(have) table.sort(missing)
    A.Say("Map tiles from the client: "..(#have>0 and table.concat(have,", ") or "none"))
    A.Say("Missing in the client: "..(#missing>0 and table.concat(missing,", ") or "none"))
end

local function ShippedFloors(area)
    if shippedFloors[area.id] then return shippedFloors[area.id] end
    local floors={}
    for _,floor in ipairs(PAINTED[area.id] or {}) do
        local file="Interface\\AddOns\\"..A.addonName.."\\Media\\Maps\\Painted\\"..floor.file..".blp"
        local w,h=floor.width or 1002,floor.height or 668
        floors[#floors+1]={label=floor.label,width=w,height=h,tileWidth=w,tileHeight=h,columns=1,textures={file},
            coords=floor.width and {0,w/1024,0,h/1024} or {0,1,0,683/1024},painted=true}
    end
    for _,floor in ipairs(A.dungeonMaps[area.id] or {}) do
        local textures={}
        for i,tile in ipairs(floor.tiles) do textures[i]=type(tile)=="number" and tile or (TilePath(tile)) end
        local named=floor.label and not floor.label:find("^Floor %d+$")
        floors[#floors+1]={label=named and L[floor.label] or floor.label,named=named,width=1002,height=668,tileWidth=256,tileHeight=256,columns=4,textures=textures}
    end
    shippedFloors[area.id]=floors
    return floors
end

-- Floors for an area: shipped Blizzard tiles first, then the client's own art.
function A.DungeonFloors(area)
    if not area then return {} end
    local floors=ShippedFloors(area)
    if #floors==0 then return A.ClientDungeonFloors(area) or {} end
    -- If this client knows more floors than we ship (a basement Blizzard's old art lacks),
    -- show the extra ones after ours, without boss pins.
    if not floors.extended and not floors[1].painted then
        floors.extended=true
        local client=A.ClientDungeonFloors(area)
        for i=#floors+1,#(client or {}) do floors[#floors+1]=client[i] end
    end
    return floors
end

-- Boss pins: positions come from data (mapPos = {floor, x%, y%} on the Blizzard map art).
local SKULL="Interface\\TargetingFrame\\UI-TargetingFrame-Skull"
local RING="Interface\\Minimap\\MiniMap-TrackingBorder"
local function CreatePin(holder)
    local pin=CreateFrame("Button",nil,holder)
    pin:SetSize(20,20)
    pin.back=pin:CreateTexture(nil,"BACKGROUND")
    pin.back:SetPoint("TOPLEFT",pin,"TOPLEFT",1,-1)
    pin.back:SetPoint("BOTTOMRIGHT",pin,"BOTTOMRIGHT",-1,1)
    pin.back:SetColorTexture(0,0,0,0.85)
    pin.icon=pin:CreateTexture(nil,"ARTWORK")
    pin.icon:SetAllPoints(pin)
    pin.icon:SetTexture(SKULL)
    -- Round gold frame around the portrait, the same ring the minimap buttons use.
    pin.ring=pin:CreateTexture(nil,"OVERLAY")
    pin.ring:SetTexture(RING)
    pin.label=pin:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
    pin.label:SetPoint("TOPRIGHT",pin,"BOTTOMRIGHT",2,8)
    pin.label:SetTextColor(1,0.86,0.42)
    pin:SetScript("OnEnter",function(self)
        GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
        GameTooltip:SetText(self.bossName or "")
        if self.order then GameTooltip:AddLine(L["Encounter %d"]:format(self.order),0.8,0.8,0.8) end
        if A.AddRealTooltipLine and self.boss then A.AddRealTooltipLine(self.area,self.boss) end
        for _,questID in ipairs(self.killQuests or {}) do
            local entry=A.QuestPinEntry and A.QuestPinEntry(questID)
            local name=entry and A.QuestName and A.QuestName(entry.quest) or (C_QuestLog and C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(questID))
            GameTooltip:AddLine("|TInterface\\GossipFrame\\ActiveQuestIcon:12:12|t "..(name or ("Quest "..questID)),1,0.82,0)
        end
        for _,item in ipairs(self.questItems or {}) do
            local name=A.ItemInfo and A.ItemInfo(item.id) or item.name
            GameTooltip:AddLine("|TInterface\\GossipFrame\\ActiveQuestIcon:12:12|t "..(name or item.name or "?"),1,0.82,0)
        end
        if self.boss then GameTooltip:AddLine(L["Alt+drag: move the pin · Alt+right-click: next floor"],0.5,0.5,0.5) end
        if self.clickable then GameTooltip:AddLine(L["Click for loot and notes."],1,0.82,0.25) end
        GameTooltip:Show()
    end)
    pin:SetScript("OnLeave",function() GameTooltip:Hide() end)
    pin:RegisterForClicks("LeftButtonUp","RightButtonUp")
    pin:RegisterForDrag("LeftButton")
    pin:SetScript("OnClick",function(self,button)
        if IsAltKeyDown and IsAltKeyDown() and self.boss then
            if button=="RightButton" then A.MovePinFloor(self,IsShiftKeyDown and IsShiftKeyDown()) end
            return
        end
        if button~="LeftButton" or not (self.clickable and self.area) then return end
        A.OpenBossFromMap(self.area,self.bossIndex,self.bossID)
    end)
    pin:SetScript("OnDragStart",function(self)
        if not (IsAltKeyDown and IsAltKeyDown() and self.boss) then return end
        self.dragging=true
        GameTooltip:Hide()
        self:SetScript("OnUpdate",function(p)
            local holder=p:GetParent()
            local scale=holder:GetEffectiveScale()
            local cx,cy=GetCursorPosition()
            p:ClearAllPoints()
            p:SetPoint("CENTER",holder,"TOPLEFT",cx/scale-holder:GetLeft()-(p.ringShift or 0),cy/scale-holder:GetTop()+(p.ringShift or 0))
        end)
    end)
    pin:SetScript("OnDragStop",function(self)
        if not self.dragging then return end
        self.dragging=nil
        self:SetScript("OnUpdate",nil)
        A.DropPin(self)
    end)
    return pin
end

-- Redraw the map a pin sits on: the guide's map keeps its zoom; other maps redraw their floor.
local function RedrawPinMap(holder,area,floorIndex)
    local main=A.frame and A.frame.mapPanel and A.frame.mapPanel.canvas
    if holder==main then A.RefreshDungeonMap(area) elseif holder.onFloor then holder.onFloor(floorIndex) end
end

-- Alt+drag a pin: it stays where you drop it (saved for the account).
function A.DropPin(pin)
    local holder=pin:GetParent()
    local d=holder.drawn
    local overrides=PinOverrides()
    if not (d and overrides and (pin.boss or pin.pinKey)) then return end
    local scale=holder:GetEffectiveScale()
    local cx,cy=GetCursorPosition()
    local x=(cx/scale-holder:GetLeft()-d.left)/d.width*100
    local y=(holder:GetTop()-cy/scale-d.top)/d.height*100
    x=math.floor(math.max(0,math.min(100,x))*10+0.5)/10
    y=math.floor(math.max(0,math.min(100,y))*10+0.5)/10
    overrides[pin.pinKey or PinKey(pin.boss,d.floor.painted)]={d.floorIndex,x,y}
    A.Say(L["%s: pin saved at floor %d, %.1f, %.1f."]:format(pin.bossName or "?",d.floorIndex,x,y))
    RedrawPinMap(holder,d.area,d.floorIndex)
end

-- Alt+right-click: the pin moves to the next floor (same spot) and the map shows that floor,
-- so it can be dragged into place there. With Shift: back to the guide's own spot.
function A.MovePinFloor(pin,reset)
    local holder=pin:GetParent()
    local d=holder.drawn
    local overrides=PinOverrides()
    if not (d and overrides and (pin.boss or pin.pinKey)) then return end
    local key=pin.pinKey or PinKey(pin.boss,d.floor.painted)
    if reset then
        overrides[key]=nil
        A.Say(L["%s: pin back at the guide's spot."]:format(pin.bossName or "?"))
        RedrawPinMap(holder,d.area,d.floorIndex)
        return
    end
    local floors=A.DungeonFloors(d.area)
    local pos=(pin.pinKey and overrides[key]) or pin.spot or (pin.boss and PinPos(pin.boss,d.floor.painted)) or {d.floorIndex,50,50}
    local nextFloor=(d.floorIndex%math.max(1,#floors))+1
    overrides[key]={nextFloor,pos[2],pos[3]}
    A.Say(L["%s: pin moved to floor %d. Alt+drag it into place."]:format(pin.bossName or "?",nextFloor))
    if holder.onFloor then holder.onFloor(nextFloor) else A.RefreshDungeonMap(d.area) end
end


function A.OpenBossFromMap(area,bossIndex,bossID)
    -- A raid's pin (world map inside the raid): the raid page's loot for that boss.
    if area and area.kind=="raid" and area.raid then
        local f=A.frame
        if not f then return end
        if not f:IsShown() then f:Show() end
        if f.ShowSection and f.section~="raids" then f:ShowSection("raids") end
        A.db.raidSelected=area.raid.id
        A.raidMode="guide"
        if f.raidsPage then
            f.raidsPage.detailOpen=true
            f.raidsPage.viewRaid=area.raid.id
            f.raidsPage.bossIndex=bossIndex or 1
        end
        A.raidView="bosses"
        if A.RefreshRaids then A.RefreshRaids() end
        return
    end
    if A.SelectArea then A.SelectArea(area) end
    A.selectedBoss=bossIndex
    A.selectedBossKey=bossID and tostring(bossID) or nil
    A.view="bosses"
    if A.frame then
        if not A.frame:IsShown() then A.frame:Show() end
        if A.frame.detailScroll then A.frame.detailScroll:SetVerticalScroll(0) end
    end
    A.Refresh()
end

local function Pow2(n)
    local size=16
    while size<n do size=size*2 end
    return size
end

-- Numbered puzzle markers ({floor, x%, y%} on the shipped Blizzard art), drawn under the boss pins.
-- Sunken Temple: the six Atal'ai Statues that summon Atal'alarion stand on the balconies of the
-- Pit of Refuse, one level below the central pit of this map; the markers show their direction
-- and the order to click them.
local PUZZLES={
    ["st"]={
        title="Atal'ai Statues",
        note="One level below the central pit, on the balconies around the Pit of Refuse. Click them in this order; a wrong statue resets the order. Atal'alarion then appears in the pool below the hole.",
        marks={
            {1,50.0,59.4,"South"},{1,50.0,29.8,"North"},{1,42.0,53.7,"Southwest"},
            {1,58.0,53.7,"Southeast"},{1,42.0,35.5,"Northwest"},{1,58.0,35.5,"Northeast"},
        },
    },
}
A.MAP_PUZZLES=PUZZLES
-- "South, North, Southwest, ..." in the addon language.
function A.PuzzleOrderText(areaID)
    local puzzle=PUZZLES[areaID]
    if not puzzle then return nil end
    local parts={}
    for i,mark in ipairs(puzzle.marks) do parts[i]=i..". "..L[mark[4]] end
    return table.concat(parts,"  ")
end

local function CreatePuzzleMark(holder)
    local mark=CreateFrame("Button",nil,holder)
    mark.disc=mark:CreateTexture(nil,"BORDER")
    mark.disc:SetAllPoints(mark)
    -- A round disc where the client has the portrait mask, a square otherwise.
    if mark.disc:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")==false then mark.disc:SetColorTexture(1,1,1,1) end
    mark.disc:SetVertexColor(0.08,0.30,0.22,0.95)
    mark.ring=mark:CreateTexture(nil,"BACKGROUND") -- slightly larger light disc behind: the rim
    mark.ring:SetPoint("TOPLEFT",mark,"TOPLEFT",-2,2)
    mark.ring:SetPoint("BOTTOMRIGHT",mark,"BOTTOMRIGHT",2,-2)
    if mark.ring:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")==false then mark.ring:SetColorTexture(1,1,1,1) end
    mark.ring:SetVertexColor(0.55,0.9,0.66,1)
    mark.number=mark:CreateFontString(nil,"OVERLAY","GameFontHighlight")
    mark.number:SetPoint("CENTER",mark,"CENTER",0,0)
    mark:SetScript("OnEnter",function(self)
        GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
        GameTooltip:SetText(L[self.puzzle.title].." "..self.step.."/"..#self.puzzle.marks..": "..L[self.direction])
        GameTooltip:AddLine(L[self.puzzle.note],1,1,1,true)
        GameTooltip:AddLine(A.PuzzleOrderText(self.areaID),0.55,0.9,0.66,true)
        GameTooltip:Show()
    end)
    mark:SetScript("OnLeave",function() GameTooltip:Hide() end)
    return mark
end

-- Puzzle texts in the other addon languages (English keys fall back to themselves).
for locale,t in pairs({
    deDE={["Outside"]="Außenbereich",["Floor %d"]="Ebene %d",["Atal'ai Statues"]="Atal'ai-Statuen",["South"]="Süden",["North"]="Norden",["Southwest"]="Südwesten",["Southeast"]="Südosten",["Northwest"]="Nordwesten",["Northeast"]="Nordosten",
        ["One level below the central pit, on the balconies around the Pit of Refuse. Click them in this order; a wrong statue resets the order. Atal'alarion then appears in the pool below the hole."]="Eine Ebene unter der zentralen Grube, auf den Balkonen um die Grube des Abfalls. In dieser Reihenfolge anklicken; eine falsche Statue setzt die Reihenfolge zurück. Danach erscheint Atal'alarion im Becken unter dem Loch."},
    frFR={["Outside"]="Extérieur",["Floor %d"]="Étage %d",["Atal'ai Statues"]="Statues atal'ai",["South"]="Sud",["North"]="Nord",["Southwest"]="Sud-ouest",["Southeast"]="Sud-est",["Northwest"]="Nord-ouest",["Northeast"]="Nord-est",
        ["One level below the central pit, on the balconies around the Pit of Refuse. Click them in this order; a wrong statue resets the order. Atal'alarion then appears in the pool below the hole."]="Un niveau sous la fosse centrale, sur les balcons autour de la fosse aux ordures. Cliquez-les dans cet ordre ; une mauvaise statue remet l'ordre à zéro. Atal'alarion apparaît ensuite dans le bassin sous le trou."},
    esES={["Outside"]="Exterior",["Floor %d"]="Planta %d",["Atal'ai Statues"]="Estatuas Atal'ai",["South"]="Sur",["North"]="Norte",["Southwest"]="Suroeste",["Southeast"]="Sureste",["Northwest"]="Noroeste",["Northeast"]="Noreste",
        ["One level below the central pit, on the balconies around the Pit of Refuse. Click them in this order; a wrong statue resets the order. Atal'alarion then appears in the pool below the hole."]="Un nivel por debajo del foso central, en los balcones alrededor del Foso de los Desechos. Actívalas en este orden; una estatua equivocada reinicia el orden. Después Atal'alarion aparece en el estanque bajo el agujero."},
    itIT={["Outside"]="Esterno",["Floor %d"]="Piano %d",["Atal'ai Statues"]="Statue degli Atal'ai",["South"]="Sud",["North"]="Nord",["Southwest"]="Sud-ovest",["Southeast"]="Sud-est",["Northwest"]="Nord-ovest",["Northeast"]="Nord-est",
        ["One level below the central pit, on the balconies around the Pit of Refuse. Click them in this order; a wrong statue resets the order. Atal'alarion then appears in the pool below the hole."]="Un livello sotto la fossa centrale, sui balconi intorno alla Fossa dei Rifiuti. Attivale in quest'ordine; una statua sbagliata azzera l'ordine. Poi Atal'alarion appare nella vasca sotto il buco."},
    ptBR={["Outside"]="Exterior",["Floor %d"]="Andar %d",["Atal'ai Statues"]="Estátuas Atal'ai",["South"]="Sul",["North"]="Norte",["Southwest"]="Sudoeste",["Southeast"]="Sudeste",["Northwest"]="Noroeste",["Northeast"]="Nordeste",
        ["One level below the central pit, on the balconies around the Pit of Refuse. Click them in this order; a wrong statue resets the order. Atal'alarion then appears in the pool below the hole."]="Um nível abaixo do fosso central, nas sacadas ao redor do Fosso do Refugo. Clique nelas nesta ordem; uma estátua errada reinicia a ordem. Depois Atal'alarion aparece no poço abaixo do buraco."},
    ruRU={["Outside"]="Снаружи",["Floor %d"]="Уровень %d",["Atal'ai Statues"]="Статуи Атал'ай",["South"]="Юг",["North"]="Север",["Southwest"]="Юго-запад",["Southeast"]="Юго-восток",["Northwest"]="Северо-запад",["Northeast"]="Северо-восток",
        ["One level below the central pit, on the balconies around the Pit of Refuse. Click them in this order; a wrong statue resets the order. Atal'alarion then appears in the pool below the hole."]="Уровнем ниже центральной ямы, на балконах вокруг Ямы отбросов. Активируйте их в этом порядке; неверная статуя сбрасывает порядок. Затем в бассейне под отверстием появится Атал'аларион."},
    koKR={["Outside"]="바깥",["Floor %d"]="%d층",["Atal'ai Statues"]="아탈아이 석상",["South"]="남쪽",["North"]="북쪽",["Southwest"]="남서쪽",["Southeast"]="남동쪽",["Northwest"]="북서쪽",["Northeast"]="북동쪽",
        ["One level below the central pit, on the balconies around the Pit of Refuse. Click them in this order; a wrong statue resets the order. Atal'alarion then appears in the pool below the hole."]="중앙 구덩이 한 층 아래, 폐기물 구덩이를 둘러싼 발코니에 있습니다. 이 순서대로 클릭하세요. 잘못된 석상을 누르면 순서가 초기화됩니다. 그러면 구멍 아래 웅덩이에 아탈알라리온이 나타납니다."},
    zhCN={["Outside"]="外部",["Floor %d"]="第%d层",["Atal'ai Statues"]="阿塔莱雕像",["South"]="南",["North"]="北",["Southwest"]="西南",["Southeast"]="东南",["Northwest"]="西北",["Northeast"]="东北",
        ["One level below the central pit, on the balconies around the Pit of Refuse. Click them in this order; a wrong statue resets the order. Atal'alarion then appears in the pool below the hole."]="在中央深坑下一层、废料之池周围的阳台上。按此顺序点击；点错雕像会重置顺序。之后阿塔拉利恩会出现在洞口下方的水池中。"},
    zhTW={["Outside"]="外部",["Floor %d"]="第%d層",["Atal'ai Statues"]="阿塔萊雕像",["South"]="南",["North"]="北",["Southwest"]="西南",["Southeast"]="東南",["Northwest"]="西北",["Northeast"]="東北",
        ["One level below the central pit, on the balconies around the Pit of Refuse. Click them in this order; a wrong statue resets the order. Atal'alarion then appears in the pool below the hole."]="在中央深坑下一層、廢料之池周圍的陽台上。按此順序點擊；點錯雕像會重置順序。之後阿塔拉利恩會出現在洞口下方的水池中。"},
}) do
    A.locales[locale]=A.locales[locale] or {}
    for k,v in pairs(t) do A.locales[locale][k]=v end
end

-- Quest ID -> the quest, the guide quest it belongs to (a step can sit in a chain) and its dungeon.
local questIndex
function A.QuestPinEntry(id)
    if not questIndex then
        questIndex={}
        local function Walk(list,top,area,depth)
            for _,q in ipairs(list or {}) do
                if q.id and not questIndex[q.id] then questIndex[q.id]={quest=q,top=top or q,area=area} end
                if depth<4 then Walk(q.prequests,top or q,area,depth+1) Walk(q.followups,top or q,area,depth+1) end
            end
        end
        for _,area in ipairs(A.data and A.data.areas or {}) do
            for _,q in ipairs(area.quests or {}) do if q.id then questIndex[q.id]={quest=q,top=q,area=area} end end
        end
        for _,area in ipairs(A.data and A.data.areas or {}) do Walk(area.quests,nil,area,1) end
    end
    return questIndex[id]
end

local function CreateQuestPin(holder)
    local pin=CreateFrame("Button",nil,holder)
    pin.border=pin:CreateTexture(nil,"BACKGROUND")
    pin.border:SetPoint("TOPLEFT",pin,"TOPLEFT",-1,1)
    pin.border:SetPoint("BOTTOMRIGHT",pin,"BOTTOMRIGHT",1,-1)
    pin.border:SetColorTexture(0,0,0,0.9)
    pin.icon=pin:CreateTexture(nil,"OVERLAY")
    pin.icon:SetAllPoints(pin)
    pin:SetScript("OnEnter",function(self)
        GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
        for i,entry in ipairs(self.quests or {}) do
            local q=entry.quest
            local done=A.QuestDone(q.id)
            if i==1 then GameTooltip:SetText(A.QuestName(q),done and 0.6 or 1,done and 0.6 or 0.82,done and 0.6 or 0)
            else GameTooltip:AddLine(A.QuestName(q),done and 0.6 or 1,done and 0.6 or 0.82,done and 0.6 or 0) end
            if q.objective and q.objective~="" then GameTooltip:AddLine(A.GuideText(q.objective),1,1,1,true) end
        end
        GameTooltip:AddLine(L["Click to open the quest."],0.55,0.9,0.66)
        GameTooltip:AddLine(L["Alt+drag: move the pin · Alt+right-click: next floor"],0.5,0.5,0.5)
        GameTooltip:Show()
    end)
    pin:SetScript("OnLeave",function() GameTooltip:Hide() end)
    pin:RegisterForClicks("LeftButtonUp","RightButtonUp")
    pin:RegisterForDrag("LeftButton")
    -- Alt+drag / Alt+right-click / Alt+Shift+right-click, like the boss pins.
    pin:SetScript("OnDragStart",function(self)
        if not (IsAltKeyDown and IsAltKeyDown()) then return end
        self.dragging=true
        GameTooltip:Hide()
        self:SetScript("OnUpdate",function(p)
            local holder=p:GetParent()
            local scale=holder:GetEffectiveScale()
            local cx,cy=GetCursorPosition()
            p:ClearAllPoints()
            p:SetPoint("CENTER",holder,"TOPLEFT",cx/scale-holder:GetLeft(),cy/scale-holder:GetTop())
        end)
    end)
    pin:SetScript("OnDragStop",function(self)
        if not self.dragging then return end
        self.dragging=nil
        self:SetScript("OnUpdate",nil)
        A.DropPin(self)
    end)
    pin:SetScript("OnClick",function(self,button)
        if IsAltKeyDown and IsAltKeyDown() then
            if button=="RightButton" then A.MovePinFloor(self,IsShiftKeyDown and IsShiftKeyDown()) end
            return
        end
        if button~="LeftButton" then return end
        local entry=self.quests and self.quests[1]
        if not entry then return end
        if A.frame and not A.frame:IsShown() then A.frame:Show() end
        A.OpenQuest(entry.area,entry.top)
    end)
    return pin
end

local function CreateFloorLink(holder)
    local link=CreateFrame("Button",nil,holder)
    link.icon=link:CreateTexture(nil,"ARTWORK")
    link.icon:SetAllPoints(link)
    link.icon:SetTexture("Interface\\Buttons\\UI-SpellbookIcon-NextPage-Up")
    link:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight","ADD")
    link.number=link:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
    link.number:SetPoint("TOP",link,"BOTTOM",0,4)
    link.number:SetShadowColor(0,0,0,1)
    link.number:SetShadowOffset(1,-1)
    link:SetScript("OnEnter",function(self)
        GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
        local floors=A.DungeonFloors(self.area)
        local floor=floors[self.to]
        local name=floor and floor.label and (floor.client or floor.painted or floor.named) and (" · "..A.GuideText(floor.label)) or ""
        GameTooltip:SetText(L["Floor %d"]:format(self.to)..name)
        GameTooltip:Show()
    end)
    link:SetScript("OnLeave",function() GameTooltip:Hide() end)
    link:SetScript("OnClick",function(self) if self.holder.onFloor then self.holder.onFloor(self.to) end end)
    return link
end

-- Instance entrances: where you arrive inside ({floor, x%, y%, label}). From the server's
-- teleport targets, placed on the map art with the guide's boss pins as reference points;
-- the ones at 50/50 were not placeable that way and wait to be dragged (Alt+drag).
local ENTRANCES={
    ["rfc"]={{1,62.5,7.9}},
    ["deadmines"]={{1,26.6,13.5}},
    ["wc"]={{1,45.8,59.7}},
    ["sfk"]={{1,69.7,61.6}},
    ["bfd"]={{1,45.9,11.8}},
    ["stockades"]={{1,50.1,68.2}},
    ["sm"]={{1,84.5,82.9,"Graveyard"},{4,63,91.8,"Cathedral"},{3,61,94.5,"Armory"},{2,12.5,23.4,"Library"}},
    ["rfk"]={{1,71.6,83.9}},
    ["gnomer"]={{1,64.4,27.5},{3,87.1,48.1,"Train depot"}},
    ["rfd"]={{1,23.8,18.8}},
    ["uldaman"]={{1,68,72.6},{1,28.7,69,"Back entrance"}},
    ["mara"]={{1,62.2,28.2,"Orange"},{1,76.6,65.9,"Purple"}},
    ["zf"]={{1,57.1,87.6}},
    ["st"]={{1,50,50}},
    ["brd"]={{2,50,50}},
    ["dm"]={{5,50,50,"East"},{6,50,50,"East back door"},{2,50,50,"West"},{2,56,50,"West side door"},{1,71,91.8,"North"}},
    ["strat"]={{2,65.9,90.1,"Service entrance"},{1,66.5,86.7,"Main gate"}},
    ["lbrs"]={{1,23.4,35.1}},
    ["scholo"]={{2,50,50}},
    -- Barrow Deeps (painted map, placed in game 11 Dec).
    ["raid-hyjal"]={{1,2.5,58.0}},
    ["raid-barrow"]={{1,20.8,92.6,"Mount Hyjal"},{1,57.0,80.9,"Winterspring"},{1,97.0,42.8,"Blackmaw Hold"}},
}
A.DUNGEON_ENTRANCES=ENTRANCES
-- Entrances: the blue portal swirl from the client's map atlases (as on retail maps), else the
-- blue Darnassus portal spell icon in a blue ring.
local PORTAL_ATLAS="MagePortalAlliance"
local PORTAL_ICON="Interface\\Icons\\Spell_Arcane_PortalDarnassus"
local PORTAL_COLOR={0.45,0.78,1}
local function CreateEntrance(holder)
    local pin=CreateFrame("Button",nil,holder)
    pin.glow=pin:CreateTexture(nil,"BACKGROUND")
    pin.glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
    pin.glow:SetBlendMode("ADD")
    pin.glow:SetVertexColor(PORTAL_COLOR[1],PORTAL_COLOR[2],PORTAL_COLOR[3],1)
    pin.glow:Hide() -- the action-button border drew a square around the round portal; no glow
    pin.glow:SetPoint("CENTER",pin,"CENTER",0,0)
    pin.rim=pin:CreateTexture(nil,"ARTWORK",nil,1)
    pin.rim:SetColorTexture(0.3,0.6,1,1)
    pin.rim:SetAllPoints(pin)
    pin.icon=pin:CreateTexture(nil,"ARTWORK",nil,2)
    local atlas=A.SetAtlasOr(pin.icon,PORTAL_ATLAS,PORTAL_ICON)
    if atlas then
        -- The atlas is already a round swirl: no ring, no mask.
        pin.rim:Hide()
        pin.icon:SetAllPoints(pin)
    else
        pin.icon:SetTexCoord(0.08,0.92,0.08,0.92)
        pin.icon:SetPoint("TOPLEFT",pin,"TOPLEFT",2,-2)
        pin.icon:SetPoint("BOTTOMRIGHT",pin,"BOTTOMRIGHT",-2,2)
    end
    if pin.CreateMaskTexture and not atlas then
        for _,texture in ipairs({pin.rim,pin.icon}) do
            local mask=pin:CreateMaskTexture()
            mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask","CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")
            mask:SetAllPoints(texture)
            texture:AddMaskTexture(mask)
        end
    end
    pin.label=pin:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
    pin.label:SetPoint("TOP",pin,"BOTTOM",0,-1)
    pin.label:SetTextColor(0.6,0.85,1)
    pin.label:SetShadowColor(0,0,0,1)
    pin.label:SetShadowOffset(1,-1)
    pin:SetScript("OnEnter",function(self)
        GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
        GameTooltip:SetText(self.bossName or L["Entrance"],0.6,0.85,1)
        GameTooltip:AddLine(L["Alt+drag: move the pin · Alt+right-click: next floor"],0.5,0.5,0.5)
        GameTooltip:Show()
    end)
    pin:SetScript("OnLeave",function() GameTooltip:Hide() end)
    pin:RegisterForClicks("LeftButtonUp","RightButtonUp")
    pin:RegisterForDrag("LeftButton")
    pin:SetScript("OnDragStart",function(self)
        if not (IsAltKeyDown and IsAltKeyDown()) then return end
        self.dragging=true
        GameTooltip:Hide()
        self:SetScript("OnUpdate",function(p)
            local h=p:GetParent()
            local sc=h:GetEffectiveScale()
            local cx,cy=GetCursorPosition()
            p:ClearAllPoints()
            p:SetPoint("CENTER",h,"TOPLEFT",cx/sc-h:GetLeft(),cy/sc-h:GetTop())
        end)
    end)
    pin:SetScript("OnDragStop",function(self)
        if not self.dragging then return end
        self.dragging=nil
        self:SetScript("OnUpdate",nil)
        A.DropPin(self)
    end)
    pin:SetScript("OnClick",function(self,button)
        if IsAltKeyDown and IsAltKeyDown() and button=="RightButton" then A.MovePinFloor(self,IsShiftKeyDown and IsShiftKeyDown()) end
    end)
    return pin
end

-- Draws one floor of an area into holder (tiles and pins are pooled on the holder).
-- box = {left, top, width, height} in holder coordinates, top measured downward.
function A.DrawDungeonFloor(holder,area,floor,floorIndex,box,clickable)
    holder.tiles=holder.tiles or {}
    holder.pins=holder.pins or {}
    for _,tile in ipairs(holder.tiles) do tile:Hide() end
    for _,pin in ipairs(holder.pins) do pin:Hide() end
    holder.puzzleMarks=holder.puzzleMarks or {}
    for _,mark in ipairs(holder.puzzleMarks) do mark:Hide() end
    holder.questPins=holder.questPins or {}
    for _,pin in ipairs(holder.questPins) do pin:Hide() end
    holder.floorLinks=holder.floorLinks or {}
    for _,link in ipairs(holder.floorLinks) do link:Hide() end
    holder.entrances=holder.entrances or {}
    for _,pin in ipairs(holder.entrances) do pin:Hide() end
    if not floor then return end
    local W,H,TW,TH=floor.width,floor.height,floor.tileWidth,floor.tileHeight
    local scale=math.min(math.max(1,box[3])/W,math.max(1,box[4])/H)
    local left=box[1]+(box[3]-W*scale)/2
    local top=box[2]+math.max(0,box[4]-H*scale)/2
    holder.box={left,top,W*scale,H*scale}
    holder.drawn={area=area,floor=floor,floorIndex=floorIndex,left=left,top=top,width=W*scale,height=H*scale}
    for i,texture in ipairs(floor.textures) do
        local tile=holder.tiles[i]
        if not tile then tile=holder:CreateTexture(nil,"ARTWORK") holder.tiles[i]=tile end
        local column,row=(i-1)%floor.columns,math.floor((i-1)/floor.columns)
        local width,height=math.min(TW,W-column*TW),math.min(TH,H-row*TH)
        if width>0 and height>0 then
            tile:ClearAllPoints()
            tile:SetPoint("TOPLEFT",holder,"TOPLEFT",left+column*TW*scale,-top-row*TH*scale)
            tile:SetSize(width*scale,height*scale)
            if floor.coords then tile:SetTexCoord(floor.coords[1],floor.coords[2],floor.coords[3],floor.coords[4])
            else tile:SetTexCoord(0,width/TW,0,height/TH) end
            if tile.mapTexture~=texture then
                tile:SetTexture(texture)
                tile.mapTexture=texture
            end
            tile:Show()
        end
    end
    -- Zone exploration overlays (outdoor elite areas): 256 px tiles placed at their art offsets.
    holder.overlayTiles=holder.overlayTiles or {}
    for _,tile in ipairs(holder.overlayTiles) do tile:Hide() end
    local used=0
    for _,overlay in ipairs(floor.overlays or {}) do
        local ow,oh,ox,oy,cols,files=overlay[1],overlay[2],overlay[3],overlay[4],overlay[5] or 1,overlay[6] or {}
        for i,file in ipairs(files) do
            local column,row=(i-1)%cols,math.floor((i-1)/cols)
            local width,height=math.min(256,ow-column*256),math.min(256,oh-row*256)
            if width>0 and height>0 then
                used=used+1
                local tile=holder.overlayTiles[used]
                if not tile then tile=holder:CreateTexture(nil,"ARTWORK",nil,2) holder.overlayTiles[used]=tile end
                tile:ClearAllPoints()
                tile:SetPoint("TOPLEFT",holder,"TOPLEFT",left+(ox+column*256)*scale,-top-(oy+row*256)*scale)
                tile:SetSize(width*scale,height*scale)
                -- The last tile of a row or column is stored in a smaller power-of-two file.
                tile:SetTexCoord(0,width/Pow2(width),0,height/Pow2(height))
                tile:SetTexture(file)
                tile:Show()
            end
        end
    end
    -- Elite areas: a star where the camp is.
    if holder.campPin then holder.campPin:Hide() end
    if area.kind=="outdoor" and area.entrance and area.entrance[1]==area.uiMapId then
        local pin=holder.campPin
        if not pin then
            pin=CreateFrame("Button",nil,holder)
            pin.icon=pin:CreateTexture(nil,"OVERLAY")
            pin.icon:SetAllPoints(pin)
            -- The game's own map pin when this client has it, otherwise the red cross raid marker.
            local atlas="Waypoint-MapPin-Tracked"
            local hasAtlas=C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas)
            if hasAtlas and pin.icon.SetAtlas then pin.icon:SetAtlas(atlas) pin.isMapPin=true
            else pin.icon:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_7") end
            pin:SetScript("OnEnter",function(self)
                GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
                GameTooltip:SetText(self.label or "")
                GameTooltip:AddLine(L["Elite area"],1,0.82,0.25)
                GameTooltip:Show()
            end)
            pin:SetScript("OnLeave",function() GameTooltip:Hide() end)
            holder.campPin=pin
        end
        local size=math.max(22,math.min(36,32*scale/0.6))
        pin:SetSize(size,size)
        pin:SetFrameLevel(holder:GetFrameLevel()+5)
        pin:ClearAllPoints()
        local x,y=left+W*scale*area.entrance[2]/100,-top-H*scale*area.entrance[3]/100
        -- A map pin points with its tip, so its bottom sits on the spot; the cross is centred.
        pin:SetPoint(pin.isMapPin and "BOTTOM" or "CENTER",holder,"TOPLEFT",x,y)
        pin.label=A.AreaName(area)
        pin:Show()
    end
    if floor.client then return end -- boss positions are measured on the shipped Blizzard art
    local puzzle=not floor.painted and PUZZLES[area.id]
    if puzzle then
        local size=math.max(14,math.min(22,20*scale/0.6))
        for step,pos in ipairs(puzzle.marks) do
            if pos[1]==floorIndex then
                local mark=holder.puzzleMarks[step]
                if not mark then mark=CreatePuzzleMark(holder) holder.puzzleMarks[step]=mark end
                mark:SetSize(size,size)
                mark:SetFrameLevel(holder:GetFrameLevel()+4)
                mark:ClearAllPoints()
                mark:SetPoint("CENTER",holder,"TOPLEFT",left+W*scale*pos[2]/100,-top-H*scale*pos[3]/100)
                mark.number:SetText(step)
                mark.puzzle,mark.step,mark.direction,mark.areaID=puzzle,step,pos[4],area.id
                mark:Show()
            end
        end
    end
    local markSize=math.max(16,math.min(24,22*scale/0.6))
    local count=0
    for _,link in ipairs(TRANSITIONS[area.id] or {}) do
        if link[1]==floorIndex then
            count=count+1
            local button=holder.floorLinks[count]
            if not button then button=CreateFloorLink(holder) holder.floorLinks[count]=button end
            button:SetSize(markSize,markSize)
            button:SetFrameLevel(holder:GetFrameLevel()+4)
            button:ClearAllPoints()
            button:SetPoint("CENTER",holder,"TOPLEFT",left+W*scale*link[2]/100,-top-H*scale*link[3]/100)
            button.to,button.holder,button.area=link[4],holder,area
            button.number:SetText(link[4])
            button:Show()
        end
    end
    count=0
    local overrides=PinOverrides()
    for spotIndex,spot in ipairs(A.QUEST_MAP_PINS and A.QUEST_MAP_PINS[area.id] or {}) do
        -- Your own spot for this pin (Alt+drag), saved as "q:<dungeon>:<n>".
        local key="q:"..area.id..":"..spotIndex
        local own=overrides and overrides[key]
        local pos=(type(own)=="table" and own[1]) and own or spot
        if pos[1]==floorIndex then
            local list,open,owner={},false,nil
            for _,id in ipairs(spot[5]) do
                local entry=A.QuestPinEntry(id)
                if entry and A.Eligible(entry.quest) and A.Eligible(entry.top) then
                    list[#list+1]=entry
                    owner=owner or entry.area
                    if not A.QuestDone(id) then open=true end
                end
            end
            if #list>0 then
                count=count+1
                local pin=holder.questPins[count]
                if not pin then pin=CreateQuestPin(holder) holder.questPins[count]=pin end
                pin:SetSize(markSize,markSize)
                pin:SetFrameLevel(holder:GetFrameLevel()+4)
                pin:ClearAllPoints()
                pin:SetPoint("CENTER",holder,"TOPLEFT",left+W*scale*pos[2]/100,-top-H*scale*pos[3]/100)
                pin.pinKey,pin.spot,pin.bossName=key,spot,(list[1] and A.QuestName(list[1].quest)) or "?"
                local kind=spot[4]
                local icon=kind=="book" and "INV_Misc_Book_11" or kind:match("^icon:(.+)$")
                if icon then
                    pin.icon:SetTexture("Interface\\Icons\\"..icon)
                    pin.icon:SetTexCoord(0.08,0.92,0.08,0.92)
                    pin.border:Show()
                else
                    pin.icon:SetTexture(spot[4]=="npc" and "Interface\\GossipFrame\\AvailableQuestIcon" or "Interface\\GossipFrame\\ActiveQuestIcon")
                    pin.icon:SetTexCoord(0,1,0,1)
                    pin.border:Hide()
                end
                pin.icon:SetDesaturated(not open)
                pin:SetAlpha(open and 1 or 0.6)
                pin.quests,pin.area=list,owner
                pin:Show()
            end
        end
    end
    -- Entrances: a round portal with a green glow and "Entrance" under it.
    do
        local overrides=PinOverrides()
        local n=0
        local size=math.floor(math.max(18,math.min(30,28*scale/0.6))+0.5)
        for index,spot in ipairs((not floor.painted or area.kind=="raid") and ENTRANCES[area.id] or {}) do
            local key="e:"..area.id..":"..index
            local own=overrides and overrides[key]
            local pos=(type(own)=="table" and own[1]) and own or spot
            if pos[1]==floorIndex then
                n=n+1
                local pin=holder.entrances[n]
                if not pin then pin=CreateEntrance(holder) holder.entrances[n]=pin end
                pin:SetSize(size,size)
                pin.glow:SetSize(size*1.9,size*1.9)
                pin:SetFrameLevel(holder:GetFrameLevel()+4)
                pin:ClearAllPoints()
                pin:SetPoint("CENTER",holder,"TOPLEFT",left+W*scale*pos[2]/100,-top-H*scale*pos[3]/100)
                local name=spot[4] and (L["Entrance"].." · "..L[spot[4]]) or L["Entrance"]
                pin.label:SetText(name)
                pin.pinKey,pin.spot,pin.bossName=key,spot,name
                pin:Show()
            end
        end
    end
    local used=0
    local pinSize=math.max(16,math.min(26,24*scale/0.6))
    for index,boss in ipairs(A.OrderedBosses(area)) do
        local pos=PinPos(boss,floor.painted)
        if pos and pos[1]==floorIndex then
            used=used+1
            local pin=holder.pins[used]
            if not pin then pin=CreatePin(holder) holder.pins[used]=pin end
            pin:SetSize(pinSize,pinSize)
            local portrait=false
            local display=A.BossDisplayID(boss)
            if display and SetPortraitTextureFromCreatureDisplayID then
                portrait=pcall(SetPortraitTextureFromCreatureDisplayID,pin.icon,display)
            end
            local icon=not portrait and A.BossIcon and A.BossIcon(boss)
            if not portrait then pin.icon:SetTexture(icon or SKULL) end
            pin.back:SetShown(portrait or icon and true or false)
            pin.ring:ClearAllPoints()
            -- Same proportions as a minimap button: 17 px icon at (7,-6) inside the 53 px ring art.
            local k=pinSize/17
            -- The ring is drawn a little larger than the minimap proportions (its opening ~2 px
            -- wider), so the square corners of the portrait behind it never peek out.
            local grow=2.5 -- px added on each side of the ring art (opening is 21/53 of it: ~1 px per side)
            pin.ring:SetPoint("TOPLEFT",pin,"TOPLEFT",-7*k-grow,6*k+grow)
            pin.ring:SetSize(53*k+2*grow,53*k+2*grow)
            -- The ring's opening is centred 1.5 units right/down of the 17-unit icon box and is wider
            -- than it: grow the portrait to 21 units around the opening's centre so it fills the circle.
            for _,texture in ipairs({pin.icon,pin.back}) do
                texture:ClearAllPoints()
                texture:SetPoint("TOPLEFT",pin,"TOPLEFT",-0.5*k,0.5*k)
                texture:SetPoint("BOTTOMRIGHT",pin,"BOTTOMRIGHT",3.5*k,-3.5*k)
            end
            pin:SetFrameLevel(holder:GetFrameLevel()+5)
            -- Placed after the loop, once overlapping pins have been pushed apart.
            pin.spotX,pin.spotY,pin.ringShift=left+W*scale*pos[2]/100,top+H*scale*pos[3]/100,1.5*k
            pin.bossName=A.BossName and A.BossName(boss) or boss.name
            pin.order=index
            pin.label:SetText(index)
            pin.area=area
            pin.bossIndex=index+1 -- entry 1 of the boss list is "All encounters"
            pin.bossID=boss.id
            pin.boss=boss
            pin.clickable=clickable
            -- The Real coin of the boss lists, on the pin's top-left edge (gray once had today).
            if A.PaintRealBadge then A.PaintRealBadge(pin,pin.icon,area,boss,math.floor(math.max(10,pinSize*0.55)+0.5)) end
            -- A small "?" on the top-right edge when the boss drops an item for a quest you have.
            pin.questItems=nil
            for _,item in ipairs(boss.loot or {}) do
                for _,tag in ipairs(item.tags or {}) do
                    if tag=="quest" and OnQuestFor(item.id) then pin.questItems=pin.questItems or {} pin.questItems[#pin.questItems+1]=item end
                end
            end
            pin.killQuests=KillQuestsInLog(boss.id)
            if pin.questItems or pin.killQuests then
                if not pin.questMark then
                    pin.questMark=pin:CreateTexture(nil,"OVERLAY",nil,5)
                    pin.questMark:SetTexture("Interface\\GossipFrame\\ActiveQuestIcon")
                end
                local size=math.floor(math.max(9,pinSize*0.5)+0.5)
                pin.questMark:SetSize(size,size)
                pin.questMark:ClearAllPoints()
                pin.questMark:SetPoint("TOPRIGHT",pin.icon,"TOPRIGHT",3,3)
                pin.questMark:Show()
            elseif pin.questMark then
                pin.questMark:Hide()
            end
            pin:Show()
        end
    end
    -- Bosses that stand close together (Jammal'an and Ogom, Hazzas and Morphaz) would hide each
    -- other: push overlapping pins apart, and away from the puzzle markers, which stay put.
    local spots={}
    for i=1,used do local pin=holder.pins[i] spots[i]={pin.spotX,pin.spotY} end
    local fixed={}
    local marks={}
    for _,list in ipairs({holder.puzzleMarks,holder.questPins,holder.floorLinks,holder.entrances}) do
        for _,mark in ipairs(list) do marks[#marks+1]=mark end
    end
    for _,mark in ipairs(marks) do
        if mark:IsShown() then
            local _,_,_,x,y=mark:GetPoint(1)
            if x then fixed[#fixed+1]={x,-y} end
        end
    end
    local gap=pinSize*1.25
    for _=1,24 do
        local moved=false
        for i=1,used do
            for j=i+1,used+#fixed do
                local a,b=spots[i],spots[j] or fixed[j-used]
                local dx,dy=a[1]-b[1],a[2]-b[2]
                local dist=math.sqrt(dx*dx+dy*dy)
                if dist<gap then
                    if dist<0.01 then dx,dy,dist=math.cos(i+j),math.sin(i+j),1 end
                    local push=(gap-dist)/dist
                    if spots[j] then
                        a[1],a[2]=a[1]+dx*push/2,a[2]+dy*push/2
                        b[1],b[2]=b[1]-dx*push/2,b[2]-dy*push/2
                    else
                        a[1],a[2]=a[1]+dx*push,a[2]+dy*push
                    end
                    moved=true
                end
            end
        end
        if not moved then break end
    end
    for i=1,used do
        local pin,spot=holder.pins[i],spots[i]
        pin:ClearAllPoints()
        -- Shift by the opening's offset so the ring, not the icon box, is centred on the spot.
        pin:SetPoint("CENTER",holder,"TOPLEFT",spot[1]-pin.ringShift,-spot[2]+pin.ringShift)
    end
end

-- One button per floor; the tooltip names the bosses on it.
function A.UpdateFloorBar(bar,area,floors,current,pick)
    bar.buttons=bar.buttons or {}
    local n=#floors
    for i=1,math.max(n,#bar.buttons) do
        local b=bar.buttons[i]
        if i<=n and n>1 then
            if not b then
                b=A.Button(bar,tostring(i),24,22)
                b:SetPoint("LEFT",bar,"LEFT",(i-1)*26,0)
                b:SetScript("OnClick",function(self) if self.pick then self.pick(self.index) end end)
                b:SetScript("OnEnter",function(self)
                    GameTooltip:SetOwner(self,"ANCHOR_BOTTOMRIGHT")
                    local floor=self.floor
                    local name=floor and floor.label and (floor.client or floor.painted or floor.named) and (" · "..A.GuideText(floor.label)) or ""
                    GameTooltip:SetText(L["Floor %d"]:format(self.index)..name)
                    if floor and not floor.client then
                        for _,boss in ipairs(A.OrderedBosses(self.area)) do
                            local pos=PinPos(boss,floor.painted)
                            if pos and pos[1]==self.index then GameTooltip:AddLine(A.BossName and A.BossName(boss) or boss.name,1,1,1) end
                        end
                    end
                    GameTooltip:Show()
                end)
                b:SetScript("OnLeave",function() GameTooltip:Hide() end)
                bar.buttons[i]=b
            end
            b.index,b.floor,b.area,b.pick=i,floors[i],area,pick
            local text=b:GetFontString()
            if i==current then b:LockHighlight() if text then text:SetTextColor(1,1,1) end
            else b:UnlockHighlight() if text then text:SetTextColor(1,0.82,0) end end
            b:Show()
        elseif b then b:Hide() end
    end
    bar:SetWidth(math.max(1,(n>1 and n or 0)*26))
end

-- Open the guide's map on a boss: its floor, zoomed in a little with the boss in the middle
-- (from the tracker's boss portraits).
function A.FocusBossOnMap(area,boss)
    if not (A.frame and area and boss) then return end
    if not A.frame:IsShown() then A.frame:Show() end
    if A.frame.ShowSection and A.frame.section~="dungeons" then A.frame:ShowSection(A.SectionForArea(area)) end
    A.SelectArea(area)
    A.view="map"
    A.Refresh()
    local map=A.frame.mapPanel
    local floors=A.DungeonFloors(area)
    local first=floors[1]
    local pos=PinPos(boss,first and first.painted)
    if not (map and pos and floors[pos[1]]) then return end
    map.zoom=1
    map.floor=pos[1]
    A.RefreshDungeonMap(area)
    local function Center()
        local box=map.canvas.box
        if not box then return end
        local x=box[1]+box[3]*pos[2]/100
        local y=box[2]+box[4]*pos[3]/100
        local zoom=2.2
        map:SetZoom(zoom,x,y)
        local view=map.view
        view:UpdateScrollChildRect()
        local function Clamp(v,range) return math.max(0,math.min(range or 0,v)) end
        view:SetHorizontalScroll(Clamp(x*zoom-view:GetWidth()/2,view:GetHorizontalScrollRange()))
        view:SetVerticalScroll(Clamp(y*zoom-view:GetHeight()/2,view:GetVerticalScrollRange()))
    end
    -- The page has just been laid out: centre once its size is known.
    if C_Timer and C_Timer.After then C_Timer.After(0,Center) else Center() end
end

function A.RefreshDungeonMap(area)
    local map=A.frame.mapPanel
    if not area then return end
    if map.areaID~=area.id then
        map.areaID=area.id map.floor=1 map.zoom=1
        -- Open on the first floor that has bosses (Upper Blackrock Spire is all on floor 7).
        local first
        for _,boss in ipairs(area.bosses or {}) do
            local own=PinPos(boss,false)
            local floor=own and own[1]
            if floor==1 then first=1 break end
            if floor and (not first or floor<first) then first=floor end
        end
        map.floor=first or 1
    end
    local floors=A.DungeonFloors(area)
    map.floor=math.max(1,math.min(map.floor,#floors))
    local floor=floors[map.floor]
    map.empty:SetShown(not floor)
    A.UpdateFloorBar(map.floorBar,area,floors,map.floor,map.canvas.onFloor)
    local floorName=floor and floor.label and (floor.client or floor.painted or floor.named) and (" · "..A.GuideText(floor.label)) or ""
    map.label:SetText(A.AreaName(area)..floorName)
    if map.auto then map.auto:SetText(A.db.dungeonMapAuto==false and L["Auto-open: off"] or L["Auto-open: on"]) end
    local w,h=map:GetWidth()*map.zoom,map:GetHeight()*map.zoom
    map.canvas:SetSize(math.max(1,w),math.max(1,h))
    A.DrawDungeonFloor(map.canvas,area,floor,map.floor,{0,0,w,h},true)
    map.pins=map.canvas.pins
    if map.zoom<=1 then map.view:SetHorizontalScroll(0) map.view:SetVerticalScroll(0) end
end

-- World map inside a dungeon -------------------------------------------------------
-- The Classic client has no dungeon maps, so when you open the world map inside an
-- instance we cover it with our own floor art and boss pins (toggle on the Map tab).
local overlay
local function AreaForInstance()
    if not (IsInInstance and GetInstanceInfo) then return nil end
    local inside,kind=IsInInstance()
    if not inside or (kind~="party" and kind~="raid") then return nil end
    local instanceID=select(8,GetInstanceInfo())
    if not instanceID then return nil end
    local level=UnitLevel and UnitLevel("player") or 60
    local best
    for _,area in ipairs(A.data.areas or {}) do
        if area.instanceMapId==instanceID then
            -- LBRS and UBRS share one instance: prefer the one that fits your level.
            if not best or (area.level and area.level[1] and area.level[1]<=level and area.level[1]>(best.level and best.level[1] or 0)) then best=area end
        end
    end
    if best then return best end
    -- Raids: the raid as an area (its painted map and boss pins).
    for _,raid in ipairs(A.data.raids or {}) do
        if raid.mapId==instanceID and A.RaidArea then return A.RaidArea(raid) end
    end
end

-- Opens the guide's page for the instance you are in: a dungeon's page, or a raid's Map tab.
function A.OpenInstanceArea(area)
    local f=A.frame
    if not (f and area) then return end
    if area.kind=="raid" and area.raid then
        if f.ShowSection and f.section~="raids" then f:ShowSection("raids") end
        A.db.raidSelected=area.raid.id
        A.raidMode="guide"
        if f.raidsPage then f.raidsPage.detailOpen=true f.raidsPage.viewRaid=area.raid.id end
        A.raidView="map"
        if A.RefreshRaids then A.RefreshRaids() end
        return
    end
    if f.ShowSection and f.section~="dungeons" then f:ShowSection("dungeons") end
    A.SelectArea(area)
end

A.AreaForInstance=AreaForInstance

-- Entering a dungeon selects it: right away if the guide is open, else the next time it opens.
do
    local watch=CreateFrame("Frame")
    watch:RegisterEvent("PLAYER_ENTERING_WORLD")
    watch:RegisterEvent("ZONE_CHANGED_NEW_AREA")
    watch:SetScript("OnEvent",function()
        if not A.db or not A.data then return end
        local ok,area=pcall(AreaForInstance)
        if not ok then return end
        if not area then A.lastInstanceArea=nil A.pendingInstanceArea=nil return end
        if area.id==A.lastInstanceArea then return end
        A.lastInstanceArea=area.id
        if A.frame and A.frame:IsShown() then
            A.pendingInstanceArea=nil
            if area.kind=="raid" then pcall(A.OpenInstanceArea,area)
            elseif A.selected~=area.id or A.frame.section~="dungeons" or not A.frame.pageOpen then
                pcall(A.OpenInstanceArea,area)
            end
        else
            A.pendingInstanceArea=area
            if area.kind=="raid" then
                A.db.raidSelected=area.raid.id
            else
                A.selected=area.id
                A.db.selected=area.id
            end
        end
    end)
end

local function RefreshOverlay()
    if not overlay or not overlay:IsShown() then return end
    local area=overlay.area
    local floors=A.DungeonFloors(area)
    overlay.floor=math.max(1,math.min(overlay.floor or 1,#floors))
    local floor=floors[overlay.floor]
    local floorName=floor and floor.label and (floor.client or floor.painted or floor.named) and (" · "..A.GuideText(floor.label)) or ""
    overlay.title:SetText(A.AreaName(area)..floorName)
    A.UpdateFloorBar(overlay.floorBar,area,floors,overlay.floor,overlay.canvas.onFloor)
    local zoom=overlay.zoom or 1
    local w,h=overlay.view:GetWidth()*zoom,overlay.view:GetHeight()*zoom
    overlay.canvas:SetSize(math.max(1,w),math.max(1,h))
    A.DrawDungeonFloor(overlay.canvas,area,floor,overlay.floor,{0,0,w,h},true)
    overlay.view:UpdateScrollChildRect()
    if zoom<=1 then overlay.view:SetHorizontalScroll(0) overlay.view:SetVerticalScroll(0) end
end

local function CreateOverlay()
    local container=WorldMapFrame.ScrollContainer or WorldMapFrame
    overlay=CreateFrame("Frame",nil,WorldMapFrame)
    overlay:SetAllPoints(container)
    overlay:SetFrameLevel((container:GetFrameLevel() or 1)+50)
    overlay:EnableMouse(true)
    local bg=overlay:CreateTexture(nil,"BACKGROUND")
    bg:SetAllPoints(overlay)
    bg:SetColorTexture(0.05,0.04,0.03,1)
    -- Like the guide's map: the wheel zooms around the cursor, dragging moves a zoomed map,
    -- right-click shows the whole floor (and leaves the dungeon map when it already does).
    local view=CreateFrame("ScrollFrame",nil,overlay)
    view:SetPoint("TOPLEFT",overlay,"TOPLEFT",4,-30)
    view:SetPoint("BOTTOMRIGHT",overlay,"BOTTOMRIGHT",-4,4)
    overlay.view=view
    overlay.zoom=1
    overlay.canvas=CreateFrame("Frame",nil,view)
    overlay.canvas:SetSize(1,1)
    view:SetScrollChild(overlay.canvas)
    local function Clamp(value,range) return math.max(0,math.min(range or 0,value)) end
    local function CursorInView()
        local x,y=GetCursorPosition()
        local scale=view:GetEffectiveScale()
        return x/scale-(view:GetLeft() or 0),(view:GetTop() or 0)-y/scale
    end
    function overlay:SetZoom(zoom,cx,cy)
        local old=self.zoom or 1
        zoom=math.max(1,math.min(4,zoom))
        if math.abs(zoom-old)<0.01 then return end
        cx=cx or view:GetWidth()/2
        cy=cy or view:GetHeight()/2
        local px,py=(view:GetHorizontalScroll()+cx)/old,(view:GetVerticalScroll()+cy)/old
        self.zoom=zoom
        RefreshOverlay()
        view:SetHorizontalScroll(Clamp(px*zoom-cx,view:GetHorizontalScrollRange()))
        view:SetVerticalScroll(Clamp(py*zoom-cy,view:GetVerticalScrollRange()))
    end
    view:EnableMouse(true)
    view:EnableMouseWheel(true)
    view:SetScript("OnMouseWheel",function(_,delta)
        local cx,cy=CursorInView()
        overlay:SetZoom(overlay.zoom*(delta>0 and 1.25 or 0.8),cx,cy)
    end)
    view:SetScript("OnMouseDown",function(self,button)
        if button~="LeftButton" or overlay.zoom<=1 then return end
        local x,y=GetCursorPosition()
        self.dragX,self.dragY=x,y
        self.startH,self.startV=self:GetHorizontalScroll(),self:GetVerticalScroll()
        self:SetScript("OnUpdate",function(v)
            if not IsMouseButtonDown("LeftButton") then v:SetScript("OnUpdate",nil) return end
            local nx,ny=GetCursorPosition()
            local scale=v:GetEffectiveScale()
            v:SetHorizontalScroll(Clamp(v.startH-(nx-v.dragX)/scale,v:GetHorizontalScrollRange()))
            v:SetVerticalScroll(Clamp(v.startV+(ny-v.dragY)/scale,v:GetVerticalScrollRange()))
        end)
    end)
    view:SetScript("OnMouseUp",function(self,button)
        self:SetScript("OnUpdate",nil)
        if button=="RightButton" then
            if overlay.zoom>1 then overlay:SetZoom(1) else overlay:Hide() end
        end
    end)
    overlay.title=overlay:CreateFontString(nil,"OVERLAY","GameFontNormal")
    overlay.title:SetPoint("TOP",overlay,"TOP",0,-8)
    overlay.floorBar=CreateFrame("Frame",nil,overlay)
    overlay.floorBar:SetPoint("TOPLEFT",overlay,"TOPLEFT",8,-4)
    overlay.floorBar:SetSize(1,22)
    overlay.canvas.onFloor=function(floor) overlay.floor=floor overlay.zoom=1 RefreshOverlay() end
    overlay.close=A.Button(overlay,L["World map"],100,22)
    overlay.close:SetPoint("TOPRIGHT",overlay,"TOPRIGHT",-8,-4)
    overlay.close:SetScript("OnClick",function() overlay:Hide() end)
    overlay:SetScript("OnSizeChanged",RefreshOverlay)
    -- Right-click leaves the dungeon map; the world map's own right-click then zooms out.
    -- (Calling the world map's functions from here would taint it.)
    overlay:SetScript("OnMouseUp",function(self,button) if button=="RightButton" then self:Hide() end end)
    overlay:Hide()
end

-- Other map addons draw on the world map too (OpenMap's stitched map and its own dungeon
-- maps, Dungeon Journal's overlay): ours goes above all of them while it is up.
local function RaiseOverlay()
    if not overlay or (InCombatLockdown and InCombatLockdown()) then return end
    local container=WorldMapFrame.ScrollContainer or WorldMapFrame
    local level=(container:GetFrameLevel() or 1)+50
    local api=_G.OpenMapAPI
    if api and api.ArtTopLevel then
        local ok,top=pcall(api.ArtTopLevel)
        if ok and type(top)=="number" then level=math.max(level,top+20) end
    end
    for _,child in ipairs({WorldMapFrame:GetChildren()}) do
        if child~=overlay and child.IsShown and child:IsShown() and child.GetFrameLevel then
            local l=child:GetFrameLevel()
            if type(l)=="number" and l+5>level and l<1000 then level=l+5 end
        end
    end
    overlay:SetFrameLevel(math.min(level,9000))
end
-- A dungeon's own map (or a floor of it): changing to one of those keeps our map up.
local function IsDungeonMap(mapID)
    if not (mapID and C_Map and C_Map.GetMapInfo) then return false end
    local ok,info=pcall(C_Map.GetMapInfo,mapID)
    return ok and type(info)=="table" and type(info.mapType)=="number" and info.mapType>=4
end

local function ShowOverlayNow()
    if not A.db or A.db.dungeonMapAuto==false then return end
    if not (WorldMapFrame and WorldMapFrame:IsShown()) then return end
    local area=AreaForInstance()
    if not area or #A.DungeonFloors(area)==0 then
        if overlay then overlay:Hide() end
        return
    end
    if not overlay then CreateOverlay() end
    if overlay.area~=area then overlay.area=area overlay.floor=1 overlay.zoom=1 end
    overlay.mapID=WorldMapFrame.GetMapID and WorldMapFrame:GetMapID() or nil
    overlay:Show()
    RaiseOverlay()
    RefreshOverlay()
end
local function OnWorldMapShow()
    -- A moment later: other map addons set up their own view first, then ours goes on top.
    if C_Timer and C_Timer.After then C_Timer.After(0.05,ShowOverlayNow) else ShowOverlayNow() end
end

function A.SetupDungeonWorldMap()
    if A.dungeonWorldMapHooked or not (WorldMapFrame and WorldMapFrame.HookScript) then return end
    A.dungeonWorldMapHooked=true
    CreateOverlay() -- built at login, never in combat
    WorldMapFrame:HookScript("OnShow",OnWorldMapShow)
    WorldMapFrame:HookScript("OnHide",function() if overlay then overlay:Hide() end end)
    -- Picking another map (zone dropdown, zooming out) leaves the dungeon map as well.
    if hooksecurefunc and WorldMapFrame.OnMapChanged then
        hooksecurefunc(WorldMapFrame,"OnMapChanged",function()
            if not (overlay and overlay:IsShown() and overlay.mapID) then return end
            local now=WorldMapFrame:GetMapID()
            if now==overlay.mapID then return end
            -- OpenMap's stitched map changes the map underneath as its view moves, and map
            -- addons switch to the dungeon's own map: neither is you leaving the dungeon map.
            local api=_G.OpenMapAPI
            local stitched=api and api.IsStitched and select(2,pcall(api.IsStitched))
            if stitched==true or IsDungeonMap(now) then overlay.mapID=now return end
            overlay:Hide()
        end)
    end
end

for key,text in pairs({["Entrance"]="Eingang",["East"]="Ost",["West"]="West",["North"]="Nord",["East back door"]="Ost-Hintertür",
    ["West side door"]="West-Seitentür",["Back entrance"]="Hintereingang",["Train depot"]="Zugdepot",["Service entrance"]="Dienstboteneingang",
    ["Main gate"]="Haupttor",["Orange"]="Orange",["Purple"]="Lila",["Graveyard"]="Friedhof",["Library"]="Bibliothek",["Armory"]="Waffenkammer",["Cathedral"]="Kathedrale"}) do
    A.locales.deDE=A.locales.deDE or {}
    if A.locales.deDE[key]==nil then A.locales.deDE[key]=text end
end
