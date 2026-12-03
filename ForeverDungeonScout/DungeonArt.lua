local _, A = ...

-- Blizzard Map/LoadingScreens tables, client build 1.60.1.70009.
-- Built-in client artwork; no external image files or other addon assets.
A.dungeonArt={
    ["rfc"]={file=131862,aspect=4/3},
    ["deadmines"]={file=131833,aspect=4/3},
    ["wc"]={file=131882,aspect=4/3},
    ["sfk"]={file=131869,aspect=4/3},
    ["stockades"]={file=131870,aspect=4/3},
    ["bfd"]={file=131823,aspect=4/3},
    ["gnomer"]={file=131841,aspect=4/3},
    ["rfk"]={file=131865,aspect=4/3},
    ["sm"]={file=131852,aspect=4/3},
    ["rfd"]={file=131864,aspect=4/3},
    ["uldaman"]={file=131876,aspect=4/3},
    ["zf"]={file=131885,aspect=4/3},
    ["mara"]={file=131850,aspect=4/3},
    ["st"]={file=131872,aspect=4/3},
    ["brd"]={file=131824,aspect=4/3},
    ["dm"]={file=131835,aspect=4/3},
    ["lbrs"]={file=131825,aspect=4/3},
    -- Upper Spire: Blackwing Lair's screen (Nefarian's hall at the top of the spire), so it
    -- doesn't share the orcs with Lower Spire; the Spire screen if the client lacks it.
    ["ubrs"]={file="Interface\\Glues\\LoadingScreens\\LoadScreenBlackwingLair",aspect=4/3,fallback=131825},
    ["scholo"]={file=131868,aspect=4/3},
    ["strat"]={file=131871,aspect=4/3},
    ["new-0"]={file=7963781,aspect=16/9},
    ["new-1"]={file=7963782,aspect=16/9},
    ["new-2"]={file=7963777,aspect=16/9},
    ["new-3"]={file=7963775,aspect=16/9},
    -- New-dungeon screens picked in game (Kushen). Alcaz Prison has none; it shares Hall of Thanes'.
    ["new-5"]={file=7963780,aspect=16/9},
    ["new-6"]={file=7963781,aspect=16/9},
    ["new-7"]={file=7963784,aspect=16/9},
    -- No Un'Goro screen in the client; 7963783 is the closest (Kushen).
    ["new-8"]={file=7963783,aspect=16/9},
}
A.DEFAULT_ART={file=7963776,aspect=16/9}

-- The journal's own instance-button pictures, where the client has one for the dungeon.
A.dungeonButtonArt={
    bfd="BlackfathomDeeps",brd="BlackrockDepths",dm="DireMaul",gnomer="Gnomeregan",mara="Maraudon",
    rfd="RazorfenDowns",rfk="RazorfenKraul",sm="ScarletMonastery",scholo="Scholomance",strat="Stratholme",
    uldaman="Uldaman",zf="ZulFarrak",
}

-- The part of a loading screen that is picture (measured on the client's textures): the
-- classic 4:3 screens have the World of Warcraft logo above 24% and the loading-bar parchment
-- below 78.5%; the new 16:9 screens are letterboxed with flat bands above 16.2% and below 83.8%.
local CLASSIC_BAND,WIDE_BAND={0.24,0.785},{0.162,0.838}

-- Shows `file` (drawn at `aspect`) cut to a w×h box, using only the picture band, zoomed in as
-- far as needed to fill the box; `focus` is the vertical centre within that band (0 top, 1 bottom).
function A.CropArt(texture,file,aspect,w,h,focus)
    local loaded=texture:SetTexture(file)
    local band=aspect<1.5 and CLASSIC_BAND or WIDE_BAND
    local top,size=band[1],band[2]-band[1]
    local span=aspect/size*h/math.max(1,w)
    if span<=1 then
        local centre=math.min(1-span/2,math.max(span/2,focus or 0.5))
        texture:SetTexCoord(0,1,top+size*(centre-span/2),top+size*(centre+span/2))
    else
        local half=1/span/2
        texture:SetTexCoord(0.5-half,0.5+half,top,top+size)
    end
    return loaded -- false when the client has no such file
end

local function OutdoorArt(texture,area)
    if area.kind=="outdoor" and area.uiMapId and C_Map and C_Map.GetMapArtLayerTextures then
        local ok,textures=pcall(C_Map.GetMapArtLayerTextures,area.uiMapId,1)
        if ok and textures and textures[1] then
            texture:SetTexture(textures[1])
            return true
        end
    end
end

-- Picture for a card or row of w×h.
function A.SetAreaArt(texture,area,w,h,focus)
    if OutdoorArt(texture,area) then
        local span=math.min(1,h/math.max(1,w))
        texture:SetTexCoord(0,1,0.42-span/2,0.42+span/2)
        return
    end
    local art=A.dungeonArt[area.id] or A.DEFAULT_ART
    if A.CropArt(texture,art.file,art.aspect,w,h,focus)==false and art.fallback then
        A.CropArt(texture,art.fallback,art.aspect,w,h,focus)
    end
end

-- Instance card: Blizzard's button picture when there is one, the loading screen otherwise.
function A.SetCardArt(texture,area,w,h)
    local name=A.dungeonButtonArt[area.id]
    if name then
        texture:SetTexture("Interface\\EncounterJournal\\UI-EJ-DUNGEONBUTTON-"..name)
        texture:SetTexCoord(0,0.68359375,0,0.7421875)
        return
    end
    A.SetAreaArt(texture,area,w,h,0.45)
end
