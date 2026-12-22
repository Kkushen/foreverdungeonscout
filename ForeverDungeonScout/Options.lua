local _, A = ...
local L = A.L

-- Options page, laid out like Blizzard's settings: the setting's name on the left, its
-- checkbox, dropdown or button on the right, and the explanation in the row's tooltip.
local COLUMN_WIDTH,ROW_HEIGHT=338,30

local function Section(content,x,y,title)
    local bar=A.SectionBar(content,COLUMN_WIDTH)
    bar:SetHeight(30)
    bar:SetPoint("TOPLEFT",content,"TOPLEFT",x,y)
    -- Options headings: larger and in gold, so the sections stand apart.
    bar.label:SetFontObject("GameFontNormalLarge")
    bar.label:SetTextColor(1,0.82,0)
    bar:Set(title)
    return y-38
end

local function Row(content,x,y,label,tip)
    local row=CreateFrame("Frame",nil,content)
    row:SetPoint("TOPLEFT",content,"TOPLEFT",x,y)
    row:SetSize(COLUMN_WIDTH,ROW_HEIGHT)
    row:EnableMouse(true)
    row.highlight=row:CreateTexture(nil,"BACKGROUND")
    row.highlight:SetAllPoints(row)
    row.highlight:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
    row.highlight:SetBlendMode("ADD")
    row.highlight:SetAlpha(0.35)
    row.highlight:Hide()
    row.label=row:CreateFontString(nil,"OVERLAY","GameFontHighlight")
    row.label:SetPoint("LEFT",row,"LEFT",12,0)
    row.label:SetJustifyH("LEFT")
    row.label:SetText(label)
    row:SetScript("OnEnter",function(self)
        self.highlight:Show()
        if tip then A.Tip(self,label,tip) end
    end)
    row:SetScript("OnLeave",function(self) self.highlight:Hide() A.HideTip() end)
    return row
end

local function Toggle(content,x,y,label,tip,get,set)
    local row=Row(content,x,y,label,tip)
    local check=CreateFrame("CheckButton",nil,row,"UICheckButtonTemplate")
    check:SetSize(26,26)
    check:SetPoint("RIGHT",row,"RIGHT",-8,0)
    check:SetScript("OnClick",function(self) set(self:GetChecked() and true or false) end)
    check:SetScript("OnEnter",function() row:GetScript("OnEnter")(row) end)
    check:SetScript("OnLeave",function() row:GetScript("OnLeave")(row) end)
    function check:Update() self:SetChecked(get() and true or false) end
    check:Update()
    return check,y-ROW_HEIGHT
end

local function Choice(content,x,y,label,tip,entries,get,set)
    local row=Row(content,x,y,label,tip)
    local dropdown=A.Dropdown(row,150,entries,get,function(value) set(value) end)
    A.PlaceDropdown(dropdown,"RIGHT",row,"RIGHT",-6,0)
    dropdown:Update()
    return dropdown,y-ROW_HEIGHT
end

local function Action(content,x,y,label,tip,text,onClick)
    local row=Row(content,x,y,label,tip)
    local button=A.Button(row,text,150,22)
    button:SetPoint("RIGHT",row,"RIGHT",-8,0)
    button:SetScript("OnClick",onClick)
    return button,y-ROW_HEIGHT
end

function A.CreateOptions(f)
    local options=CreateFrame("Frame",nil,f.Inset)
    options:SetAllPoints(f.Inset)
    options:Hide()
    f.optionsPanel=options
    local scroll=A.CreateScrollFrame(options)
    scroll:SetPoint("TOPLEFT",options,"TOPLEFT",6,-10)
    scroll:SetPoint("BOTTOMRIGHT",options,"BOTTOMRIGHT",-24,6)
    local content=CreateFrame("Frame",nil,scroll)
    content:SetSize(700,620)
    scroll:SetScrollChild(content)
    options:SetScript("OnSizeChanged",function() scroll:UpdateScrollChildRect() if scroll.SyncScrollBar then scroll:SyncScrollBar() end end)
    local controls={}
    local function Add(control) controls[#controls+1]=control return control end
    local left,right=8,360
    local y

    -- General -------------------------------------------------------------------
    y=Section(content,left,-2,L["General"])
    local loadedLanguage=A.db.language or "auto"
    local reload
    local language
    language,y=Choice(content,left,y,L["Language"],L["Auto follows your game client. Quest, item, boss and zone names come from the game itself whenever it knows them."],
        A.LanguageChoices,
        function() return A.db.language or "auto" end,
        function(value) A.db.language=value language:Update() reload:SetShown(value~=loadedLanguage) end)
    Add(language)
    reload=A.Button(content,L["Reload now"],110,22)
    reload:SetPoint("TOPRIGHT",content,"TOPLEFT",left+COLUMN_WIDTH-170,y+ROW_HEIGHT-4)
    reload:SetScript("OnClick",function() ReloadUI() end)
    reload:SetScript("OnEnter",function(self) A.Tip(self,L["Reload now"],L["Reload the interface to switch the language."]) end)
    reload:SetScript("OnLeave",A.HideTip)
    reload:Hide()
    local size
    size,y=Choice(content,left,y,L["Window size"],L["Scales the whole guide window."],
        function() local list={} for _,step in ipairs(A.SCALE_STEPS) do list[#list+1]={step,math.floor(step*100+0.5).."%"} end return list end,
        function() return math.floor((A.db.scale or 1)*10+0.5)/10 end,
        function(value)
            A.SetWindowScale(value)
            size:Update()
        end)
    Add(size)
    local minimap
    minimap,y=Choice(content,left,y,L["Minimap button"],L["The FDS button on the minimap opens the guide."],
        function() return {{"show",L["Show"]},{"hover",L["On hover"]},{"hide",L["Hide"]}} end,
        function() return A.db.minimapButtonMode or "show" end,
        function(value)
            A.db.minimapButtonMode=value
            if A.minimapButton and A.minimapButton.UpdateVisibility then A.minimapButton:UpdateVisibility() end
            minimap:Update()
        end)
    Add(minimap)
    local ticks
    ticks,y=Toggle(content,left,y,L["Ticks on items you have"],L["A tick on item icons: green when the item is in your bags, in your bank or equipped, violet when you have only collected its appearance."],
        function() return A.db.ownedMarks~=false end,
        function(value) A.db.ownedMarks=value A.RefreshOwnedMarks() end)
    Add(ticks)
    local combat
    combat,y=Toggle(content,left,y,L["Close in combat"],L["Hides the guide when combat starts and opens it again afterwards. In combat it opens once the fight is over."],
        function() return A.CombatHide() end,
        function(value) A.db.combatHide=value if not value then A.openAfterCombat=nil end end)
    Add(combat)

    -- Quest tracker ---------------------------------------------------------------
    y=Section(content,left,y-12,L["Quest tracker"])
    local function TrackerChanged() A.RefreshTracker() end
    local tracker
    tracker,y=Toggle(content,left,y,L["Show the quest tracker"],L["Tick \"Show in quest tracker\" on a dungeon to follow its quests on the right side of your screen. Click a quest there to open it in the guide, right-click it for its map pin."],
        function() return not A.db.trackerHidden end,
        function(value)
            A.db.trackerHidden=not value
            TrackerChanged()
            if value and not A.TrackerArea() then A.Say(L["Tick \"Show in quest tracker\" on a dungeon to see its quests here."]) end
        end)
    Add(tracker)
    f.trackerBackground,y=Toggle(content,left,y,L["Tracker background"],L["A dark backdrop behind the tracker."],
        function() return not A.db.trackerTransparent end,
        function(value) A.db.trackerTransparent=not value TrackerChanged() end)
    Add(f.trackerBackground)
    local trackerSize
    trackerSize,y=Choice(content,left,y,L["Tracker size"],L["Scales the quest tracker."],
        function() local list={} for _,step in ipairs(A.TRACKER_SCALE_STEPS) do list[#list+1]={step,math.floor(step*100+0.5).."%"} end return list end,
        function() return math.floor(A.ClampTrackerScale(A.db.trackerScale)*10+0.5)/10 end,
        function(value) A.SetTrackerScale(value) trackerSize:Update() end)
    Add(trackerSize)
    f.trackerMeter,y=Toggle(content,left,y,L["Run meter"],L["Shows time, gold and bosses of your dungeon run at the top of the tracker while you are inside."],
        function() return A.db.trackerMeter~=false end,
        function(value) A.db.trackerMeter=value TrackerChanged() end)
    Add(f.trackerMeter)
    f.trackerAsk,y=Toggle(content,left,y,L["Ask before tracking a dungeon"],L["When you enter a dungeon, asks whether to show the run meter. Off: it shows by itself."],
        function() return A.db.trackerAsk~=false end,
        function(value) A.db.trackerAsk=value TrackerChanged() end)
    Add(f.trackerAsk)
    local lock
    lock,y=Toggle(content,left,y,L["Lock tracker position"],L["Drag the tracker by its title while it is unlocked."],
        function() return A.db.trackerLocked==true end,
        function(value) A.db.trackerLocked=value end)
    Add(lock)
    local _
    _,y=Action(content,left,y,L["Tracker position"],L["Moves the tracker back to the right side of the screen."],L["Reset"],function()
        A.db.trackerX,A.db.trackerY=nil,nil
        if A.tracker then A.tracker:ClearAllPoints() A.tracker:SetPoint("TOPRIGHT",UIParent,"RIGHT",-60,200) end
    end)

    -- Key bindings ------------------------------------------------------------------
    y=Section(content,left,y-12,L["Key bindings"])
    local bindingTip=L["Click, then press a key or controller button. Right-click (X) clears; Escape (B) cancels."]
    f.guideBinding,y=Action(content,left,y,L["Open the guide"],bindingTip,"",nil)
    A.ConfigureBindingButton(f.guideBinding,"FIVEEVER_TOGGLE_GUIDE",L["Guide"])
    f.trackerBinding,y=Action(content,left,y,L["Show or hide the tracker"],bindingTip,"",nil)
    A.ConfigureBindingButton(f.trackerBinding,"FIVEEVER_TOGGLE_TRACKER",L["Tracker"])
    f.navBinding,y=Action(content,left,y,L["Navigate the tracker"],bindingTip,"",nil)
    A.ConfigureBindingButton(f.navBinding,"FIVEEVER_TRACKER_NAV",L["Tracker nav"])
    local leftBottom=y

    -- Dungeon stats -------------------------------------------------------------------
    y=Section(content,right,-2,L["Dungeon stats"])
    local function StatToggle(label,tip,key)
        local check
        check,y=Toggle(content,right,y,label,tip,function() return A.db[key]~=false end,function(value)
            A.db[key]=value
            if key=="statsTracking" and A.StatsUpdateLocation then A.StatsUpdateLocation() end
        end)
        Add(check)
    end
    StatToggle(L["Track dungeon runs"],L["Records time, XP, gold, kills and drops for every run."],"statsTracking")
    StatToggle(L["Chat summary"],L["A short chat line with the run's numbers when you leave a dungeon."],"statsChat")
    StatToggle(L["Instance limit in chat"],L["Adds how many instances you have used this hour to the chat line."],"statsInstances")
    StatToggle(L["Drop counts in tooltips"],L["Item tooltips show how often an item dropped in your runs."],"statsTooltips")
    StatToggle(L["Announce instance resets"],L["Tells your party or raid when you reset instances."],"statsResetAnnounce")
    StatToggle(L["Real loot reminder"],L["A small Real icon after a boss kill, until you loot the Real."],"realReminder")

    local function DeleteStats(text,filter)
        local n=0
        for _,run in ipairs(A.StatsRuns(filter)) do if not filter.before or (run.start or 0)<filter.before then n=n+1 end end
        A.StatsConfirm(text:format(n),function() A.StatsDeleteRuns(filter) A.RefreshStats() end)
    end
    _,y=Action(content,right,y,L["Old stats"],L["Deletes the runs older than 30 days. Newer runs stay."],L["Delete"],function()
        DeleteStats(L["Delete the %d runs older than 30 days? Newer runs stay. This cannot be undone."],{before=A.StatsNow()-30*86400})
    end)
    _,y=Action(content,right,y,L["All stats"],L["Deletes every recorded run of all characters."],L["Delete"],function()
        DeleteStats(L["Delete the %d runs shown (%s)? This cannot be undone."]:gsub("%%s",function() return L["All dungeons"] end),{})
    end)

    -- Rare spotter ----------------------------------------------------------------------
    y=Section(content,right,y-12,L["Rare spotter"])
    local rareAlerts
    rareAlerts,y=Toggle(content,right,y,L["Rare alerts"],L["Pop-up when a rare shows up inside a dungeon."],
        function() return A.db.rareAlerts~=false end,
        function(value) A.db.rareAlerts=value if A.UpdateRareSpotter then A.UpdateRareSpotter() end end)
    Add(rareAlerts)
    local skull
    skull,y=Toggle(content,right,y,L["Nameplate skull"],L["Marks the rare's nameplate with a skull."],
        function() return A.db.rareMarker~=false end,
        function(value) A.db.rareMarker=value end)
    Add(skull)
    local sound
    sound,y=Toggle(content,right,y,L["Sound"],L["Plays a sound with the alert."],
        function() return A.db.rareSound~=false end,
        function(value) A.db.rareSound=value end)
    Add(sound)
    _,y=Action(content,right,y,L["Rare macro"],L["A macro with /targetexact for the current dungeon's rares, refreshed whenever you enter a dungeon. Press it yourself while you run: the game does not let addons target for you."],L["Create macro"],function() A.UpdateRareMacro(true) end)

    -- Controller --------------------------------------------------------------------------
    y=Section(content,right,y-12,L["Controller"])
    local pad
    pad,y=Toggle(content,right,y,L["Controller navigation"],L["Uses WoW's own gamepad mode. D-pad moves, A selects, B goes back, LB/RB switch tabs, LT/RT switch dungeons, X pins, Y changes page."],
        function() return A.db.controller~=false end,
        function(value) A.db.controller=value if A.UpdateGamepad then A.UpdateGamepad() end end)
    Add(pad)
    _,y=Action(content,right,y,L["Controller macros"],L["FDS Guide opens the guide, FDS Tracker navigates the tracker. Put them on a controller action bar."],L["Create macros"],function() A.CreateControllerMacros() end)

    -- Easter egg --------------------------------------------------------------------------
    y=Section(content,right,y-12,L["Easter egg"])
    StatToggle(L["Aquamarine sound"],L["Sometimes plays a short sound when an Aquamarine drops in a dungeon."],"aquamarineSound")

    local bottom=math.min(leftBottom,y)
    content:SetHeight(-bottom+50)

    f.UpdateOptions=function() for _,control in ipairs(controls) do control:Update() end end
    return options
end
