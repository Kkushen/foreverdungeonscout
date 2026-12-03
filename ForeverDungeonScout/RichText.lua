local _, A = ...
local L = A.L

-- Guide text with the names in it coloured: bosses (click: their loot), quest items (hover:
-- the item; click on one that starts a quest: that quest), friendly NPCs and places.
local COLORS={boss="ff8a3d",item="ffd27a",npc="7fe07f",place="80c4ff"}

local function Before(text) return (text or ""):match("^(.-)%s*·") or text end
local function After(text) return (text or ""):match("·%s*(.+)$") end

local places
local function Places()
    if places then return places end
    places={}
    local function Add(name)
        name=(name or ""):gsub("^%s+",""):gsub("%s+$","")
        if #name>=4 and name:match("^%u") then places[name]=true end
    end
    for _,area in ipairs(A.data.areas or {}) do
        Add(Before(area.zone))
        for _,q in ipairs(area.quests or {}) do
            for part in (After(q.giver) or ""):gmatch("[^,]+") do Add(part) end
        end
    end
    return places
end

local function Names(area)
    if area.richNames then return area.richNames end
    local list,seen={}, {}
    local function Add(name,kind,link)
        if not name or #name<4 or seen[name] then return end
        seen[name]=true
        list[#list+1]={name=name,kind=kind,link=link}
    end
    for _,boss in ipairs(area.bosses or {}) do
        Add(A.BossName and A.BossName(boss) or boss.name,"boss","fdsboss:"..tostring(boss.id))
        Add(boss.name,"boss","fdsboss:"..tostring(boss.id))
    end
    -- Items that start a quest link to that quest, under every name the guide uses for them.
    local starts={}
    for _,entry in ipairs(A.QuestStarters and A.QuestStarters(area) or {}) do
        local link="fdsquest:"..tostring(entry.quest.id)
        if entry.item.id then starts[entry.item.id]=link end
        Add(entry.item.name,"item",link)
    end
    local function ItemLink(id) return id and (starts[id] or ("item:"..id)) end
    for _,item in ipairs(area.prepItems or {}) do Add(item.name,"item",ItemLink(item.id)) end
    for _,step in ipairs(area.access or {}) do if step.itemID then Add(step.name,"item",ItemLink(step.itemID)) end end
    for _,alert in ipairs(A.data.alerts or {}) do if alert.dungeon==area.id then Add(alert.name,"item",ItemLink(alert.id)) end end
    local function Giver(q)
        if q and not q.drop and q.giver and q.giver~="" then Add(Before(q.giver),"npc") end
    end
    for _,q in ipairs(area.quests or {}) do
        Giver(q)
        for _,step in ipairs(q.prequests or {}) do Giver(step) end
        for _,follow in ipairs(q.followups or {}) do Giver(follow) end
    end
    for name in pairs(Places()) do Add(name,"place") end
    table.sort(list,function(a,b) return #a.name>#b.name end)
    area.richNames=list
    return list
end

local function Boundary(text,i) return i<1 or i>#text or not text:sub(i,i):match("[%w']") end

function A.RichText(area,text)
    if not area or not text or text=="" then return text end
    if text:find("|H",1,true) then return text end
    local spans={}
    for _,entry in ipairs(Names(area)) do
        local start=1
        while true do
            local s,e=text:find(entry.name,start,true)
            if not s then break end
            local free=Boundary(text,s-1) and Boundary(text,e+1)
            for _,span in ipairs(spans) do if s<=span[2] and e>=span[1] then free=false end end
            if free then spans[#spans+1]={s,e,entry} end
            start=e+1
        end
    end
    if #spans==0 then return text end
    table.sort(spans,function(a,b) return a[1]<b[1] end)
    local out,pos={},1
    for _,span in ipairs(spans) do
        local entry=span[3]
        out[#out+1]=text:sub(pos,span[1]-1)
        local piece="|cff"..COLORS[entry.kind]..text:sub(span[1],span[2]).."|r"
        if entry.link then piece="|H"..entry.link.."|h"..piece.."|h" end
        out[#out+1]=piece
        pos=span[2]+1
    end
    out[#out+1]=text:sub(pos)
    return table.concat(out)
end

-- Opens the Loot tab on one boss.
function A.OpenBoss(area,bossID)
    if not area then return end
    -- From another tab (the Tier 0.5 page): go to the dungeon's own tab, and keep a way back.
    local f=A.frame
    local target=A.SectionForArea and A.SectionForArea(area)
    if f and target and f.section~=target then
        local from=f.section
        f.jumping=true
        f:ShowSection(target)
        f.jumping=nil
        f.cameFrom=from
        A.SelectArea(area)
    elseif A.selected~=area.id or not (f and f.pageOpen) then A.SelectArea(area) end
    for i,entry in ipairs(A.BossEntries(area)) do
        if tostring(entry.id)==tostring(bossID) then A.selectedBoss=i A.selectedBossKey=tostring(bossID) end
    end
    A.view="bosses"
    A.frame.questChild.mode=nil
    A.frame.detailScroll:SetVerticalScroll(0)
    A.Refresh()
end

local function FindQuest(area,id)
    for _,q in ipairs(area.quests or {}) do if tostring(q.id)==tostring(id) then return q end end
end

-- Lets a frame's text react to the links above. A click on a link also reaches the frame's
-- own OnClick; `frame.linkClicked` lets that handler skip it.
function A.EnableLinks(frame)
    if not frame.SetHyperlinksEnabled or frame.linksEnabled then return end
    frame.linksEnabled=true
    frame:SetHyperlinksEnabled(true)
    frame:SetScript("OnHyperlinkEnter",function(self,link)
        GameTooltip:SetOwner(self,"ANCHOR_CURSOR")
        local kind,id=link:match("^(%a+):(%d+)")
        local area=A.CurrentArea()
        if kind=="item" then
            if not pcall(GameTooltip.SetHyperlink,GameTooltip,link) then GameTooltip:SetText(L["Item"]) end
            GameTooltip:Show()
            -- Compare with your gear only while Shift is held.
            if A.ShiftCompare then A.ShiftCompare(self,function(owner) owner:GetScript("OnHyperlinkEnter")(owner,link) end) end
            return
        elseif kind=="fdsboss" then
            GameTooltip:SetText(L["Show this boss's loot"])
        elseif kind=="fdsquest" then
            local q=area and FindQuest(area,id)
            GameTooltip:SetText(L["Starts a quest"]..(q and (": "..A.QuestName(q)) or ""))
            GameTooltip:AddLine(L["Click to open the quest."],0.6,0.8,1)
        end
        GameTooltip:Show()
    end)
    frame:SetScript("OnHyperlinkLeave",function() if A.ShiftCompareDone then A.ShiftCompareDone() end GameTooltip:Hide() end)
    frame:SetScript("OnHyperlinkClick",function(self,link)
        self.linkClicked=GetTime and GetTime() or true
        local kind,id=link:match("^(%a+):(%d+)")
        local area=A.CurrentArea()
        if kind=="item" then
            if IsModifiedClick and IsModifiedClick("CHATLINK") and A.InsertChatLink then
                A.InsertChatLink(A.PlainItemLink({id=tonumber(id)}))
            end
        elseif kind=="fdsboss" then
            A.OpenBoss(area,id)
        elseif kind=="fdsquest" then
            local q=area and FindQuest(area,id)
            if q then A.OpenQuest(area,q) end
        end
    end)
end

-- True right after a link in this frame was clicked (its OnClick should do nothing then).
function A.LinkJustClicked(frame)
    local t=frame.linkClicked
    frame.linkClicked=nil
    if not t then return false end
    return t==true or not GetTime or GetTime()-t<0.3
end
