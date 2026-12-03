local addonName, A = ...
A.addonName=addonName

A.data = FiveeverGuideData
if not A.data or not A.data.areas then return end
do
    local kept=A.data.areas
    -- Guide steps (lead-ins without a quest id) are ticked off by hand; the tick is saved
    -- under the quest and the step's text, so a quest listed in several dungeons shares it.
    for _,area in ipairs(kept) do
        for _,q in ipairs(area.quests or {}) do
            for _,step in ipairs(q.prequests or {}) do
                if step.manual then step.guideKey=tostring(q.id)..":"..tostring(step.name) end
            end
        end
    end
end

A.C = { gold = "|cffffd36b", green = "|cff58c77b", gray = "|cff9b9b9b", red = "|cffff7777", blue = "|cff71aaff" }
A.db, A.frame, A.selected, A.selectedQuest, A.view = nil, nil, nil, nil, "quests"


A.trackerExpanded={}
A.selectedBoss=nil
A.mapTarget, A.mapMarker, A.mapTicker, A.lastBagItems = nil, nil, nil, {}
A.expandedQuests = {}
A.expandedChains = {}

-- Journal window size.
A.FRAME_WIDTH,A.FRAME_HEIGHT,A.FRAME_MIN_HEIGHT=750,560,440

A.logoPath="Interface\\AddOns\\"..addonName.."\\Media\\Logo.tga"
