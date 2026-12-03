local _, A = ...

-- Content sits straight on the journal background; only floating panels (menus, pop-ups)
-- get Blizzard's tooltip backdrop.
function A.PaintPanel(panel)
    if panel.flat or not panel.SetBackdropColor then return end
    panel:SetBackdropColor(0.03,0.03,0.03,0.95)
    panel:SetBackdropBorderColor(1,1,1,1)
end

function A.StylePanel(panel,flat)
    if flat then
        panel.flat=true
        return
    end
    if panel.SetBackdrop then
        panel:SetBackdrop({bgFile="Interface\\Tooltips\\UI-Tooltip-Background",edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",tile=true,tileSize=16,edgeSize=16,insets={left=4,right=4,top=4,bottom=4}})
        A.PaintPanel(panel)
    end
end

function A.Text(parent, template, x, y, width, value, justify)
    local font = parent:CreateFontString(nil,"OVERLAY",template or "GameFontHighlightSmall")
    local face,size,flags=font:GetFont()
    if face and size then font:SetFont(face,size+2,flags) end
    font:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y)
    font:SetWidth(width)
    font:SetJustifyH(justify or "LEFT")
    font:SetJustifyV("TOP")
    font:SetText(value or "")
    return font
end

function A.Button(parent, label, width, height)
    local b=A.CreateWithTemplate("Button",nil,parent,"UIPanelButtonTemplate")
    b:SetSize(width,height)
    b:SetText(label)
    return b
end

-- Object pools --------------------------------------------------------------
-- WoW never frees frames, textures or font strings, so views must not create new
-- ones on every refresh. Every container keeps a free list per kind; WipeChildren
-- hides its tracked children and returns pooled ones to their free list. Nested
-- pooled children are released with their parent and reused together with it.
A.poolStats={created=0,reused=0}
local RESET_SCRIPTS={"OnClick","OnEnter","OnLeave","OnShow","OnMouseDown","OnMouseUp"}

function A.Acquire(parent,kind,create)
    parent.pools=parent.pools or {}
    local free=parent.pools[kind]
    if not free then free={} parent.pools[kind]=free end
    local obj=table.remove(free)
    if obj then
        A.poolStats.reused=A.poolStats.reused+1
        if obj.children then A.WipeChildren(obj) end
        if obj.SetScript then
            for _,key in ipairs(RESET_SCRIPTS) do
                if not obj.HasScript or obj:HasScript(key) then obj:SetScript(key,nil) end
            end
        end
        if obj.Reset then obj:Reset() end
    else
        obj=create(parent)
        obj.poolKind=kind
        obj.poolParent=parent
        A.poolStats.created=A.poolStats.created+1
    end
    obj:ClearAllPoints()
    obj:Show()
    return A.Track(parent,obj)
end

function A.WipeChildren(parent)
    if not parent.children then parent.children={} return end
    for _, child in ipairs(parent.children) do
        child:Hide()
        if child.poolKind then
            if child.children then A.WipeChildren(child) end
            local free=child.poolParent.pools[child.poolKind]
            free[#free+1]=child
        end
    end
    wipe(parent.children)
end

function A.Track(parent, child)
    parent.children=parent.children or {}
    table.insert(parent.children,child)
    return child
end

-- Pooled equivalent of A.Text for content that is rebuilt.
function A.PoolText(parent,template,x,y,width,value,justify)
    template=template or "GameFontHighlightSmall"
    local font=A.Acquire(parent,"text:"..template,function(p)
        local fs=p:CreateFontString(nil,"OVERLAY",template)
        fs.baseFont={fs:GetFont()}
        if fs.GetTextColor then fs.baseColor={fs:GetTextColor()} end
        return fs
    end)
    local face,size,flags=font.baseFont[1],font.baseFont[2],font.baseFont[3]
    if face and size then font:SetFont(face,size+2,flags) end
    if font.baseColor then font:SetTextColor(font.baseColor[1],font.baseColor[2],font.baseColor[3],font.baseColor[4] or 1) end
    font:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y)
    font:SetWidth(width)
    font:SetJustifyH(justify or "LEFT")
    font:SetJustifyV("TOP")
    font:SetWordWrap(true)
    font:SetText(value or "")
    return font
end

function A.PoolTexture(parent,layer)
    layer=layer or "ARTWORK"
    local texture=A.Acquire(parent,"texture:"..layer,function(p) return p:CreateTexture(nil,layer) end)
    texture:SetTexture(nil)
    texture:SetTexCoord(0,1,0,1)
    texture:SetVertexColor(1,1,1,1)
    texture:SetAlpha(1)
    return texture
end

function A.PoolButton(parent,label,width,height)
    local button=A.Acquire(parent,"button",function(p) return A.Button(p,"",width,height) end)
    button:SetSize(width,height)
    button:SetText(label or "")
    button:SetEnabled(true)
    return button
end

-- Plain pooled frame of a given type; `kind` keeps differently configured frames apart.
function A.PoolFrame(parent,kind,frameType,template,setup)
    return A.Acquire(parent,kind,function(p)
        local frame=CreateFrame(frameType or "Frame",nil,p,template)
        if setup then setup(frame) end
        return frame
    end)
end


-- Blizzard dropdown. entries() returns {{value,label},...}; get/set read and write the choice.
-- Uses the current dropdown menu when the client has it, the classic one otherwise, and a
-- button that cycles through the choices as a last resort.
local dropdownCount=0
function A.Dropdown(parent,width,entries,get,set)
    local function Label()
        local current=get()
        for _,entry in ipairs(entries()) do if entry[1]==current then return entry[2] end end
        return ""
    end
    if A.HasTemplate("WowStyle1DropdownTemplate") then
        local ok,dropdown=pcall(CreateFrame,"DropdownButton",nil,parent,"WowStyle1DropdownTemplate")
        if ok and dropdown and dropdown.SetupMenu then
            dropdown:SetWidth(width)
            dropdown:SetupMenu(function(_,root)
                for _,entry in ipairs(entries()) do
                    root:CreateRadio(entry[2],function() return get()==entry[1] end,function() set(entry[1]) end)
                end
            end)
            function dropdown:Update()
                if self.GenerateMenu then self:GenerateMenu() end
                if self.OverrideText then self:OverrideText(Label()) end
            end
            return dropdown
        end
    end
    if UIDropDownMenu_Initialize and UIDropDownMenu_CreateInfo then
        dropdownCount=dropdownCount+1
        local dropdown=CreateFrame("Frame","ForeverDungeonScoutDropdown"..dropdownCount,parent,"UIDropDownMenuTemplate")
        if UIDropDownMenu_SetWidth then UIDropDownMenu_SetWidth(dropdown,width-24) end
        UIDropDownMenu_Initialize(dropdown,function(_,level)
            for _,entry in ipairs(entries()) do
                local info=UIDropDownMenu_CreateInfo()
                info.text=entry[2]
                info.checked=get()==entry[1]
                info.func=function() set(entry[1]) dropdown:Update() end
                UIDropDownMenu_AddButton(info,level)
            end
        end)
        function dropdown:Update() if UIDropDownMenu_SetText then UIDropDownMenu_SetText(self,Label()) end end
        dropdown.classic=true
        return dropdown
    end
    local button=A.Button(parent,"",width,22)
    button:SetScript("OnClick",function()
        local list=entries()
        local current=get()
        for i,entry in ipairs(list) do
            if entry[1]==current then local nextEntry=list[i%#list+1] set(nextEntry[1]) button:Update() return end
        end
        if list[1] then set(list[1][1]) button:Update() end
    end)
    function button:Update() self:SetText(Label()) end
    return button
end

-- Places a dropdown so its visible box ends at `x` from the right of `relative`; the classic
-- template carries 16 px of empty padding on each side.
function A.PlaceDropdown(dropdown,point,relative,relativePoint,x,y)
    dropdown:ClearAllPoints()
    if dropdown.classic then x=x+16 y=y+2 end
    dropdown:SetPoint(point,relative,relativePoint,x,y)
end
