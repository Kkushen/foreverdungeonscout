local _, A = ...

-- Blizzard's own journal art. The client ships the retail Encounter Journal textures, but
-- not its XML templates, so the pieces are cut here at the sizes and coordinates that
-- Blizzard_EncounterJournal.xml gives them.
A.EJ_SHEET="Interface\\EncounterJournal\\UI-EncounterJournalTextures"
A.EJ_BACKGROUND="Interface\\EncounterJournal\\UI-EJ-Classic"

-- name = {width, height, left, right, top, bottom[, file]}
local PIECES={
    ["DungeonButton-Up"]={174,96,0.00195313,0.34179688,0.42871094,0.52246094},
    ["DungeonButton-Down"]={174,96,0.00195313,0.34179688,0.33300781,0.42675781},
    ["DungeonButton-Highlight"]={174,96,0.34570313,0.68554688,0.33300781,0.42675781},
    ["DungeonNameBg"]={256,64,0.34570313,0.84570313,0.42871094,0.49121094},
    ["BossButton-Up"]={325,55,0.00195313,0.63671875,0.21386719,0.26757813},
    ["BossButton-Down"]={325,55,0.00195313,0.63671875,0.10253906,0.15625000},
    ["BossButton-Highlight"]={325,55,0.00195313,0.63671875,0.15820313,0.21191406},
    ["Tab-Highlight"]={63,57,0.00195313,0.12500000,0.90332031,0.95898438},
    ["Tab-Selected"]={63,57,0.12890625,0.25195313,0.90332031,0.95898438},
    ["Tab-UnSelected"]={63,57,0.25585938,0.37890625,0.90332031,0.95898438},
    ["Tab-BossIcon-Selected"]={48,43,0.90234375,0.99609375,0.26953125,0.31152344},
    ["Tab-BossIcon-UnSelected"]={48,43,0.85546875,0.94921875,0.52441406,0.56640625},
    ["Tab-LootIcon-Selected"]={48,43,0.63281250,0.72656250,0.61816406,0.66015625},
    ["Tab-LootIcon-UnSelected"]={48,43,0.73046875,0.82421875,0.61816406,0.66015625},
    ["Header-Overview"]={327,30,0.359375,0.99609375,0.8525390625,0.880859375},
    ["LootFrame"]={321,45,0.00195313,0.62890625,0.61816406,0.66210938},
    ["PaperOverlay-Bullet"]={13,13,0.974609375,1.0,0.7509765625,0.763671875},
}

function A.Art(texture,name,keepSize)
    local piece=PIECES[name]
    texture:SetTexture(piece[7] or A.EJ_SHEET)
    texture:SetTexCoord(piece[3],piece[4],piece[5],piece[6])
    if not keepSize then texture:SetSize(piece[1],piece[2]) end
    return texture
end

function A.ButtonArt(button,normal,pushed,highlight)
    if normal then button:SetNormalTexture(A.EJ_SHEET) A.Art(button:GetNormalTexture(),normal,true) end
    if pushed then button:SetPushedTexture(A.EJ_SHEET) A.Art(button:GetPushedTexture(),pushed,true) end
    if highlight then button:SetHighlightTexture(A.EJ_SHEET,"ADD") A.Art(button:GetHighlightTexture(),highlight,true) end
end

-- True when the client knows a template; older clients cannot be asked, so CreateFrame decides.
function A.HasTemplate(name)
    if C_XMLUtil and C_XMLUtil.GetTemplateInfo then
        local ok,info=pcall(C_XMLUtil.GetTemplateInfo,name)
        if ok then return info~=nil end
    end
    return true
end

-- First template in the list that this client has; a plain frame when none loads.
function A.CreateWithTemplate(frameType,name,parent,...)
    for i=1,select("#",...) do
        local template=select(i,...)
        if A.HasTemplate(template) then
            local ok,frame=pcall(CreateFrame,frameType,name,parent,template)
            if ok and frame then return frame,template end
        end
    end
    return CreateFrame(frameType,name,parent),nil
end

function A.TextureFromTemplate(parent,layer,template,subLevel)
    if not A.HasTemplate(template) then return nil end
    local ok,texture=pcall(parent.CreateTexture,parent,nil,layer,template,subLevel)
    if ok then return texture end
end

function A.SetAtlasOr(texture,atlas,file)
    if atlas and texture.SetAtlas and C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas) then
        texture:SetAtlas(atlas)
        return true
    end
    if file then texture:SetTexture(file) end
    return false
end

function A.FontObject(name,fallback)
    if _G[name] then return name end
    return fallback
end

-- The journal's Classic tier background, from Blizzard's high-resolution atlas when the client
-- has it. The top band (gold line) and the lit right edge are cut off so pages stay calm, and an
-- additive copy lifts it a little.
-- Strength of the wash: higher is flatter and darker. Text-heavy pages use the second value.
A.BACKGROUND_TONE,A.BACKGROUND_TONE_QUIET=0.6,0.72
function A.PageBackground(frame)
    local file,l,r,t,b=A.EJ_BACKGROUND,0,1,0,1
    local info=C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo("UI-EJ-Classic")
    if info and (info.file or info.filename) and info.leftTexCoord then
        file,l,r,t,b=info.file or info.filename,info.leftTexCoord,info.rightTexCoord,info.topTexCoord,info.bottomTexCoord
    end
    t=t+(b-t)*0.15
    r=l+(r-l)*0.955
    local textures={}
    for i,blend in ipairs({"BLEND","ADD"}) do
        local bg=frame:CreateTexture(nil,"BACKGROUND",nil,i)
        bg:SetPoint("TOPLEFT",frame,"TOPLEFT",3,-3)
        bg:SetPoint("BOTTOMRIGHT",frame,"BOTTOMRIGHT",-3,3)
        bg:SetTexture(file)
        bg:SetTexCoord(l,r,t,b)
        bg:SetBlendMode(blend)
        if blend=="ADD" then bg:SetAlpha(0.04) end
        textures[i]=bg
    end
    -- An even mid-brown wash over the art pulls its bright and dark patches towards each
    -- other; text-heavy pages turn it up so the background stays quiet.
    local tone=frame:CreateTexture(nil,"BACKGROUND",nil,3)
    tone:SetPoint("TOPLEFT",frame,"TOPLEFT",3,-3)
    tone:SetPoint("BOTTOMRIGHT",frame,"BOTTOMRIGHT",-3,3)
    tone:SetColorTexture(0.1,0.068,0.038,1)
    tone:SetAlpha(A.BACKGROUND_TONE)
    textures[1].tone=tone
    return textures[1],textures[2],tone
end

-- Section bar: the journal's "Overview" header with a label on the left and a note on the right.
function A.SectionBar(parent,width)
    local bar=CreateFrame("Frame",nil,parent)
    bar:SetSize(width or 300,26)
    bar.bg=bar:CreateTexture(nil,"BACKGROUND")
    A.Art(bar.bg,"Header-Overview",true)
    bar.bg:SetAllPoints(bar)
    bar.label=bar:CreateFontString(nil,"OVERLAY","GameFontNormal")
    bar.label:SetPoint("LEFT",bar,"LEFT",12,0)
    bar.label:SetTextColor(0.93,0.79,0.62)
    bar.note=bar:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    bar.note:SetPoint("RIGHT",bar,"RIGHT",-14,0)
    bar.note:SetJustifyH("RIGHT")
    function bar:Set(label,note)
        self.label:SetText(label or "")
        self.note:SetText(note or "")
    end
    return bar
end

-- The gold rule the journal draws under an instance name.
function A.GoldRule(parent)
    local rule=parent:CreateTexture(nil,"ARTWORK")
    rule:SetTexture(A.EJ_SHEET)
    rule:SetTexCoord(0.34570313,0.84570313,0.4697,0.4736)
    rule:SetHeight(3)
    return rule
end

-- The journal's boss row: a leather bar that fades to the right and a ring for the portrait.
-- Gold ring for a boss, silver for a rare, blue-tinted silver for a summoned boss; the
-- selected row gets a lit bar.
local JOURNAL_SHEET="Interface\\EncounterJournal\\DungeonJournal"
local BAR={84/512,342/512,8/256,69/256}
local RING_GOLD={1/512,76/512,1/256,76/256}
local RING_SILVER={0/512,72/512,76/256,150/256}

-- Gold fade from left to right, for the selected and hovered row.
local function GoldFade(texture,left,right)
    texture:SetColorTexture(1,1,1,1)
    if texture.SetGradient and CreateColor and pcall(texture.SetGradient,texture,"HORIZONTAL",CreateColor(1,0.78,0.3,left),CreateColor(1,0.78,0.3,right)) then return end
    if texture.SetGradientAlpha and pcall(texture.SetGradientAlpha,texture,"HORIZONTAL",1,0.78,0.3,left,1,0.78,0.3,right) then return end
    texture:SetColorTexture(1,0.78,0.3,(left+right)/2)
end

function A.CreateJournalRow(parent)
    local row=CreateFrame("Button",nil,parent)
    row.bar=row:CreateTexture(nil,"BACKGROUND")
    row.hasArt=row.bar:SetTexture(JOURNAL_SHEET)~=false
    if row.hasArt then row.bar:SetTexCoord(BAR[1],BAR[2],BAR[3],BAR[4]) else row.bar:SetColorTexture(0.25,0.17,0.07,0.6) end
    -- Selected: a soft gold wash that fades out like the bar does; hover: a fainter one.
    row.glow=row:CreateTexture(nil,"BACKGROUND",nil,1)
    row.glow:SetAllPoints(row.bar)
    row.glow:SetBlendMode("ADD")
    GoldFade(row.glow,0.34,0)
    row.glow:Hide()
    row.hover=row:CreateTexture(nil,"BACKGROUND",nil,2)
    row.hover:SetAllPoints(row.bar)
    row.hover:SetBlendMode("ADD")
    GoldFade(row.hover,0.2,0)
    row.hover:Hide()
    row:HookScript("OnEnter",function(self) self.hover:Show() end)
    row:HookScript("OnLeave",function(self) self.hover:Hide() end)
    -- Dark disc inside the ring, so neither the bar nor the page shows through it.
    row.disc=row:CreateTexture(nil,"BORDER")
    row.disc:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
    row.disc:SetVertexColor(0.07,0.045,0.02,1)
    row.portrait=row:CreateTexture(nil,"ARTWORK")
    row.ring=row:CreateTexture(nil,"OVERLAY")
    row.ring:SetTexture(JOURNAL_SHEET)
    row.number=row:CreateFontString(nil,"OVERLAY",A.FontObject("GameFontNormalHuge","GameFontNormalLarge"))
    row.label=row:CreateFontString(nil,"OVERLAY","GameFontNormal")
    row.label:SetJustifyH("LEFT")
    row.label:SetWordWrap(false)
    row.sub=row:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    row.sub:SetJustifyH("LEFT")
    row.sub:SetWordWrap(false)
    row.sub:SetTextColor(0.85,0.78,0.65)
    row.right=row:CreateFontString(nil,"OVERLAY","GameFontHighlight")
    row.right:SetJustifyH("RIGHT")
    return row
end

-- Lays the row out for its height; `rightInset` leaves room for a control on the right.
function A.LayoutJournalRow(row,width,height,rightInset)
    row:SetSize(width,height)
    local ring=height-2
    row.ring:ClearAllPoints()
    row.ring:SetSize(ring,ring)
    row.ring:SetPoint("LEFT",row,"LEFT",0,0)
    -- The bar's square left end starts at the ring's centre, hidden behind the ring and its disc.
    row.bar:ClearAllPoints()
    row.bar:SetPoint("TOPLEFT",row,"TOPLEFT",math.floor(ring/2),-4)
    row.bar:SetPoint("BOTTOMRIGHT",row,"BOTTOMRIGHT",0,4)
    row.disc:ClearAllPoints()
    row.disc:SetSize(ring*0.84,ring*0.84)
    row.disc:SetPoint("CENTER",row.ring,"CENTER",0,0)
    row.portrait:ClearAllPoints()
    row.portrait:SetSize(ring*0.74,ring*0.74)
    row.portrait:SetPoint("CENTER",row.ring,"CENTER",0,0)
    row.number:ClearAllPoints()
    row.number:SetPoint("CENTER",row.ring,"CENTER",0,0)
    row.label:ClearAllPoints()
    row.label:SetPoint("TOPLEFT",row,"TOPLEFT",ring+6,-(height/2-12))
    row.label:SetPoint("RIGHT",row,"RIGHT",-(rightInset or 40),0)
    row.sub:ClearAllPoints()
    row.sub:SetPoint("TOPLEFT",row.label,"BOTTOMLEFT",0,-2)
    row.sub:SetPoint("RIGHT",row,"RIGHT",-(rightInset or 40),0)
    row.right:ClearAllPoints()
    row.right:SetPoint("RIGHT",row,"RIGHT",-12,0)
end

function A.PaintJournalRow(row,selected,kind)
    local c=(kind=="rare" or kind=="summon") and RING_SILVER or RING_GOLD
    row.ring:SetTexCoord(c[1],c[2],c[3],c[4])
    if kind=="summon" then row.ring:SetVertexColor(0.5,0.75,1) else row.ring:SetVertexColor(1,1,1) end
    row.glow:SetShown(selected and true or false)
end
