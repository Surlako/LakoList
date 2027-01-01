local _, NS = ...
local S=NS.Style
local light,muted=S.text,S.muted
local function fill(parent, layer, r, g, b, a)
    local f = parent:CreateTexture(nil,layer)
    f:SetAllPoints(parent)
    f:SetColorTexture(r,g,b,a or 1)
    return f
end
NS.Fill = fill
local function label(parent, font, align, color)
    local s = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
    S.Font(s,(not font or font:find("Small")) and 12 or 13)
    s:SetJustifyH(align or "LEFT")
    s:SetWordWrap(false)
    s:SetTextColor(unpack(color or light))
    return s
end
NS.Label = label

local function control(parent, title, action)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(46,20)
    b.text = label(b, "GameFontNormalSmall", "CENTER", muted)
    b.text:SetAllPoints(b)
    b.text:SetText(title)
    b.hover = fill(b, "BACKGROUND", 0.52,0.89,0.84,0.14)
    b.hover:Hide()
    b:SetScript("OnEnter", function() b.hover:Show() end)
    b:SetScript("OnLeave", function() b.hover:Hide() end)
    b:SetScript("OnClick", action)
    return b
end
NS.Control = control

local function status(view)
    local n = #view.rows
    view.count:SetText(view.readOnly and "Read only" or (n .. (n == 1 and " item" or " items")))
    view.freeRow.qty:SetText(view.unavailable and "?" or tostring(view.free))
    if view.usage then
        view.usage:SetText(view.unavailable and "" or ((view.capacity - view.free) .. " / " .. view.capacity))
    end
    if not view.hovered then
        view.note:SetText("")
    end
end

local function leave(row)
    row.over:Hide()
    local view = row.view
    if view.hovered == row then
        view.hovered = nil
        status(view)
    end
end

local function enter(row)
    local view, entry = row.view, row.entry
    if not entry or not row:IsVisible() then return end
    local item = entry.item
    row.over:Show()
    view.hovered = row
    if item.cached then
        GameTooltip:SetOwner(row,row:GetRight()>GetScreenWidth()/2 and "ANCHOR_LEFT" or "ANCHOR_RIGHT")
        if item.link and item.link:find("|Hitem:",1,true) then GameTooltip:SetHyperlink(item.link)
        elseif GameTooltip.SetItemByID then GameTooltip:SetItemByID(item.id)
        else GameTooltip:AddLine(item.name) end
        GameTooltip:Show()
    end
    NS.DetailsTooltip(entry,view)
    local alts = NS.AltSummary(item)
    if alts then
        view.note:SetText("|cffffd894Alts|r   " .. alts)
    else
        view.note:SetText("")
    end
end

local function wheel(self, delta)
    local view = self.ownerList or self
    NS.Scroll(view, view.offset - delta * (IsShiftKeyDown() and view.page or 3))
end

local function nativeButton(row, item)
    local useBGR = row.view.useBGR
    local template = useBGR and "BaganatorRetailLiveContainerItemButtonTemplate" or "ContainerFrameItemButtonTemplate"
    -- Use a permanent physical bag and slot for each click target. A split
    -- dialog can never retarget a different slot when the user scrolls.
    row:SetID(item.bag)
    local b = CreateFrame("ItemButton", nil, row, template)
    -- The native template specifies its own level. Keep the vendor guard
    -- and stack selector above it even inside higher-level bag windows.
    b:SetFrameLevel(row:GetFrameLevel()+1)
    if not useBGR then
        -- The list draws its own flat border, totals, badges and timer.
        for _,name in ipairs({"BattlepayItemTexture","IconBorder","IconOverlay","NewItemTexture","JunkIcon"}) do
            if b[name] then b[name]:Hide() end
        end
        if b.Cooldown and b.Cooldown.SetHideCountdownNumbers then b.Cooldown:SetHideCountdownNumbers(true) end
        for _,get in ipairs({"GetNormalTexture","GetPushedTexture","GetHighlightTexture"}) do
            local texture=b[get] and b[get](b)
            if texture then texture:SetAlpha(0) end
        end
    end
    b:SetID(item.slot)
    b:Hide()
    if useBGR then
        if Baganator.Skins and Baganator.Skins.AddFrame then Baganator.Skins.AddFrame("ItemButton", b) end
        b:UpdateTextures()
    end
    b.ownerList = row.view
    b:EnableMouseWheel(true)
    b:SetScript("OnMouseWheel", wheel)
    b:HookScript("OnEnter", function() enter(row) end)
    b:HookScript("OnLeave", function() leave(row) end)
    b:HookScript("OnHide", function()
        if GameTooltip:IsOwned(b) then GameTooltip:Hide() end
        leave(row)
    end)
    NS.ProtectButton(b,row)
    return b
end

local function makeRow(view, entry)
    local row = CreateFrame("Frame", nil, view)
    row:Hide()
    row.view = view
    row.stripe=fill(row,"BACKGROUND",unpack(S.line))
    row.over=fill(row,"BORDER",unpack(S.hover))
    row.over:Hide()
    row.tile=row:CreateTexture(nil,"ARTWORK")
    row.title = label(row,"GameFontHighlight")
    row.qty = label(row,"GameFontHighlight","RIGHT",light)
    row.timer=label(row,"GameFontHighlightSmall","RIGHT",S.rgb("ffc775"))
    row.shield=S.Shield(row)
    row.shield:SetHeight(15)
    if entry.item.cached then
        row.preview=row:CreateTexture(nil,"ARTWORK")
        row.preview:SetTexCoord(.07,.93,.07,.93)
        row:EnableMouse(true)
        row:EnableMouseWheel(true)
        row.ownerList=view
        row:SetScript("OnMouseWheel",wheel)
        row:SetScript("OnEnter",enter)
        local function clear()
            if GameTooltip:IsOwned(row) then GameTooltip:Hide() end
            leave(row)
        end
        row:SetScript("OnLeave",clear)
        row:SetScript("OnHide",clear)
    else
        row.button = nativeButton(row, entry.item)
    end
    return row
end

local function placeText(t, x, w)
    t:ClearAllPoints()
    t:SetPoint("LEFT", t:GetParent(), "LEFT", x, 0)
    t:SetWidth(math.max(1,w))
end

local function closeCategoryTip(b)
    if GameTooltip:IsOwned(b) then GameTooltip:Hide() end
end

local function makeSidebar(view)
    local side=CreateFrame("Frame",nil,view)
    side:SetPoint("TOPLEFT")
    S.Box(side,S.rgb("24272a"),S.rgb("080a0c"))
    view.sidebar,view.categories,view.category=side,{},"All"
    for _,key in ipairs(NS.CategoryNames) do
        local b=CreateFrame("Button",nil,side)
        view.categories[key]=b
        b.category=key
        b.selected=fill(b,"BACKGROUND",unpack(S.selected))
        b.highlight=fill(b,"BORDER",unpack(S.hover))
        b.highlight:Hide()
        b.accent=b:CreateTexture(nil,"ARTWORK")
        S.Tint(b.accent)
        b.accent:SetPoint("TOPLEFT")
        b.accent:SetPoint("BOTTOMLEFT")
        b.accent:SetWidth(2)
        b.title=label(b,"GameFontHighlight")
        b.total=label(b,"GameFontHighlightSmall","RIGHT")
        b.total:SetPoint("RIGHT",b,"RIGHT",-10,0)
        b:SetScript("OnEnter",function(self)
            self.highlight:SetShown(view.category~=self.category)
            if self.short then
                GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
                GameTooltip:AddLine(self.category.."  "..self.total:GetText())
                GameTooltip:Show()
            end
        end)
        b:SetScript("OnLeave",function(self) self.highlight:Hide(); closeCategoryTip(self) end)
        b:SetScript("OnHide",function(self) self.highlight:Hide(); closeCategoryTip(self) end)
        b:SetScript("OnClick",function(self)
            if InCombatLockdown() or not view:IsVisible() then return end
            view.category=self.category
            NS.Rebuild(view,true)
        end)
    end
end

local function layoutSidebar(view,width,height)
    if view.lastWidth==width and view.lastHeight==height then return end
    view.lastWidth,view.lastHeight=width,height
    local short=width<285
    local withCounts=width>=370
    local side=short and 27 or (withCounts and (width>=460 and S.side or 122) or 97)
    local sideHeight=height>=145 and height-view.footer or height
    local step=math.min(34,(sideHeight-10)/#NS.CategoryNames)
    view.left=side+S.gap+1
    view.width=math.floor(width)-view.left-1
    view.sidebar:SetSize(side,sideHeight)
    for i,name in ipairs(NS.CategoryNames) do
        local b=view.categories[name]
        b.short=short
        b:SetPoint("TOPLEFT",view.sidebar,"TOPLEFT",1,-5-(i-1)*step)
        b:SetSize(side-2,step)
        local pad=short and 0 or (side==S.side and 13 or 5)
        S.Font(b.title,side==S.side and 13 or 12)
        placeText(b.title,pad,b:GetWidth()-pad-(withCounts and 34 or 1))
        b.title:SetJustifyH(short and "CENTER" or "LEFT")
        b.title:SetText(short and name:sub(1,1) or name)
        b.total:SetShown(withCounts)
    end
    view.contentEdge:SetPoint("TOPLEFT",view,"TOPLEFT",view.left-1,0)
    view.contentEdge:SetPoint("BOTTOMRIGHT",view,"BOTTOMRIGHT",0,view.footer)
    view.contentFill:SetPoint("TOPLEFT",view,"TOPLEFT",view.left,-1)
    view.contentFill:SetPoint("BOTTOMRIGHT",view,"BOTTOMRIGHT",-1,view.footer+1)
    view.freeRow:SetPoint("TOPLEFT",view,"TOPLEFT",view.left,-1)
    view.empty:SetWidth(view.width-4)
end

local function updateSidebar(view,sets)
    for _,name in ipairs(NS.CategoryNames) do
        local b=view.categories[name]
        local selected=view.category==name
        b.selected:SetShown(selected)
        if selected then b.highlight:Hide() end
        b.accent:SetShown(selected)
        b.total:SetText(tostring(#sets[name]))
        if selected then
            b.title:SetTextColor(unpack(S.accent))
            b.total:SetTextColor(unpack(S.accent))
        else
            b.title:SetTextColor(195/255,200/255,204/255)
            b.total:SetTextColor(unpack(S.count))
        end
    end
end

-- This is a capacity indicator, independent of filtering and item buttons.
local function makeFreeRow(view)
    local row = CreateFrame("Frame", nil, view)
    fill(row,"BACKGROUND",unpack(S.rgb("0b1413")))
    row.outline = row:CreateTexture(nil,"ARTWORK")
    S.Color(row.outline,S.rgb("416159"))
    row.outline:SetPoint("LEFT",row,"LEFT",7,0)
    local icon = row:CreateTexture(nil,"OVERLAY")
    S.Color(icon,S.rgb("09110f"))
    icon:SetPoint("TOPLEFT",row.outline,"TOPLEFT",1,-1)
    icon:SetPoint("BOTTOMRIGHT",row.outline,"BOTTOMRIGHT",-1,1)
    row.title = label(row,"GameFontHighlight","LEFT",S.accent)
    S.Font(row.title,14)
    row.title:SetText("Empty")
    row.title:SetPoint("LEFT",row,"LEFT",39,0)
    row.qty = label(row,"GameFontHighlight","RIGHT",S.accent)
    S.Font(row.qty,14)
    row.qty:SetPoint("RIGHT",row,"RIGHT",-11,0)
    return row
end

local function displayButton(view,row,item,x,iconSize)
    local b = row.button
    -- Baganator queries the link from delayed item-data callbacks. Do not
    -- hand it a partially cached item or let an old button stay clickable.
    if not item.link then
        b:Hide()
        row.oldLink=nil
        return
    end
    local scale = iconSize/37
    b:SetSize(37,37)
    b:SetScale(scale)
    b:ClearAllPoints()
    b:SetPoint("LEFT",row,"LEFT",x/scale,0)
    -- Extend the native item's hit area over the row. Its click, drag,
    -- modified-click, tooltip and split handlers stay with the template.
    local pad = math.max(0,(view.step-iconSize-2)/2)
    local inset=math.max(row.categoryInset,view.maxOffset>0 and 5 or 0)
    b:SetHitRectInsets(-x/scale, -math.max(0,view.width-x-iconSize-inset)/scale, -pad/scale, -pad/scale)
    if view.useBGR then
        if row.stamp ~= view.stamp or row.oldLink ~= item.link then
            b:UpdateTextures()
            b:SetItemDetails(item.data)
        end
        if b.BGRUpdateCooldown and b.BGR then b:BGRUpdateCooldown() end
    else
        if b.SetHasItem then b:SetHasItem(true) end
        local icon=b.Icon or b.icon
        if icon then
            icon:SetTexture(item.icon)
            icon:SetAllPoints(b)
            icon:SetTexCoord(.07,.93,.07,.93)
        end
        if b.SetReadable then b:SetReadable(item.readable or false) end
        SetItemButtonCount(b,item.count)
        if icon and icon.SetDesaturated then icon:SetDesaturated(not not item.locked)
        elseif SetItemButtonDesaturated then SetItemButtonDesaturated(b,item.locked or false) end
        if b.Cooldown and C_Container.GetContainerItemCooldown then
            local start,duration,enabled = C_Container.GetContainerItemCooldown(item.bag,item.slot)
            if start and duration and duration>0 and enabled~=0 then
                b.Cooldown:SetCooldown(start,duration)
            else
                b.Cooldown:Clear()
            end
        end
    end
    -- Keep native quantities intact for split, pickup and use operations.
    -- Only the right edge of the row displays a count.
    if b.Count then b.Count:Hide() end
    row.stamp, row.oldLink = view.stamp, item.link
    b:Show()
end

-- Build a list of headings and rows. A collapsed section always keeps its
-- heading, even when every section is closed or the last section is short.
local headings={"New","Not in a layout","In a layout","Junk"}
local function makeDivider(view,index)
    local bar=CreateFrame("Button",nil,view)
    bar:Hide()
    bar.ownerList=view
    bar:EnableMouseWheel(true)
    bar:SetScript("OnMouseWheel",wheel)
    fill(bar,"BACKGROUND",unpack(S.rgb("1a1d20")))
    bar.hover=fill(bar,"BORDER",unpack(S.hover))
    bar.hover:Hide()
    S.Line(bar,"TOP",S.rgb("303437"))
    S.Line(bar,"BOTTOM",S.rgb("25292d"))
    bar.arrow=S.Icon(bar,"down",14,S.accent)
    bar.arrow:SetPoint("LEFT",bar,"LEFT",6,0)
    bar.title=label(bar,"GameFontHighlightSmall","LEFT",S.rgb("d4dade"))
    bar.title:SetJustifyV("MIDDLE")
    bar.title:SetPoint("LEFT",bar,"LEFT",26,0)
    bar.total=label(bar,"GameFontHighlightSmall","RIGHT",S.count)
    bar.total:SetPoint("RIGHT",bar,"RIGHT",-11,0)
    bar:SetScript("OnEnter",function(self) self.hover:Show() end)
    bar:SetScript("OnLeave",function(self) self.hover:Hide() end)
    bar:SetScript("OnHide",function(self) self.hover:Hide() end)
    bar:SetScript("OnClick",function(self)
        if InCombatLockdown() or not self:IsVisible() then return end
        local collapsed=view.collapsed
        collapsed[index]=not collapsed[index] or nil
        NS.Rebuild(view,false)
    end)
    return bar
end

local function buildStream(view)
    local rows,stream=view.rows,{}
    local counts={}
    local scope=view.bank and "bank" or (view.readOnly and "other" or "backpack")
    local saved=NS.db.collapsed
    saved[scope]=saved[scope] or {}
    -- Searching temporarily reveals matches without modifying preferences.
    view.collapsed=view.query~="" and view.searchCollapsed or saved[scope]
    local newest=rows[1] and rows[1].newest or 0
    if newest>(view.latest or 0) then view.offset=0 end
    if newest>(view.latestLoot or 0) then
        view.latestLoot=newest
        view.collapsed[1]=nil
    end
    view.latest=newest
    for _,entry in ipairs(rows) do counts[entry.section]=(counts[entry.section] or 0)+1 end
    local previous,stripe=nil,0
    view.junkStart=nil
    for i,entry in ipairs(rows) do
        local k=entry.section
        local hasHeader=view.sectioned or (view.category=="All" and k==4 and counts[4]<#rows)
        if hasHeader and k~=previous then
            stripe=0
            stream[#stream+1]={heading=k,total=counts[k]}
            if k==4 then view.junkStart=i end
        end
        if not hasHeader or not view.collapsed[k] then
            entry.stripe=stripe%2==1
            stripe=stripe+1
            stream[#stream+1]=entry
            if entry.stacks and view.expanded[entry.group] then
                for index,item in ipairs(entry.stacks) do
                    stream[#stream+1]={item=item,part=index,count=item.count,section=k,
                        protected=not item.cached and item.inLayout or false,
                        inLayout=item.inLayout,layoutNames=item.layoutNames,setNames=item.setNames}
                end
            end
        end
        previous=k
    end
    view.stream=stream
end

-- Only the quantity toggles stack details. Keep every item action on its
-- own physical button, including the first stack in an expanded group.
local function stackToggle(row)
    local button=CreateFrame("Button",nil,row)
    button:EnableMouseWheel(true)
    button.ownerList=row.view
    button:SetScript("OnMouseWheel",wheel)
    button:SetScript("OnClick",function(self)
        local view,entry=row.view,row.entry
        if InCombatLockdown() or not self:IsVisible() or not entry.stacks then return end
        view.expanded[entry.group]=not view.expanded[entry.group] or nil
        if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
        buildStream(view)
        if view.expanded[entry.group] then
            for i,current in ipairs(view.stream) do
                if current==entry and i+1>view.offset+view.page then view.offset=i-1; break end
            end
        end
        NS.Draw(view)
    end)
    button:SetScript("OnEnter",function(self)
        local entry=row.entry
        if not entry or not entry.stacks then return end
        GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
        GameTooltip:AddLine(entry.item.name,unpack(S.text))
        local action=row.view.expanded[entry.group] and "Hide" or "Show"
        GameTooltip:AddLine(action.." "..#entry.stacks.." individual stacks",unpack(S.accent))
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave",closeCategoryTip)
    button:SetScript("OnHide",closeCategoryTip)
    row.expand=button
    return button
end

local function paint(view,row,entry,top)
    local item,w,step=entry.item,view.width,view.step
    local compact=w<255
    local x=entry.part and (compact and 12 or 23) or 7
    local size=math.min(22,step-6)
    row.entry=entry
    row:SetSize(w,step)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT",view,"TOPLEFT",view.left,-top)
    row.stripe:SetShown(entry.part~=nil or entry.stripe or false)
    local quality=ITEM_QUALITY_COLORS[item.quality] or ITEM_QUALITY_COLORS[1]
    local color=S.quality[item.quality] or {quality.r,quality.g,quality.b}
    row.title:SetTextColor(unpack(entry.part and S.muted or color))
    S.Font(row.title,(compact or entry.part) and 12 or 14)
    row.tile:SetPoint("LEFT",row,"LEFT",x-1,0)
    row.tile:SetSize(size+2,size+2)
    if item.autoCategory=="Gear" then S.Color(row.tile,color)
    else row.tile:SetColorTexture(71/255,74/255,78/255,1) end
    row.categoryInset=NS.PaintCategoryButton(row,compact,step,top,wheel)
    if item.cached then
        row.preview:SetPoint("LEFT",row,"LEFT",x,0)
        row.preview:SetSize(size,size)
        row.preview:SetTexture(item.icon)
        row.preview:SetAlpha(item.absent and .62 or 1)
    else
        displayButton(view,row,item,x,size)
        NS.RefreshProtection(row,entry)
    end
    NS.StartCooldown(row,item)
    local start=x+size+9
    local edge=math.max(6,row.categoryInset)
    local right=w-edge-(compact and 1 or 5)
    local amount=""
    local level=false
    row.qty:SetTextColor(unpack(light))
    if entry.target then
        amount=entry.carried.."/"..entry.target
        row.qty:SetTextColor(unpack(entry.carried<entry.target and S.missing or S.accent))
    elseif entry.count>1 or entry.part then amount=tostring(entry.count)
    elseif item.itemLevel then
        amount=(compact and "" or "ilvl ")..item.itemLevel
        row.qty:SetTextColor(unpack(S.level))
        level=true
    end
    S.Font(row.qty,(level or compact) and 12 or 13)
    row.qty:SetText(amount)
    if amount~="" then
        local width=math.min(w*.39,math.max(compact and 18 or 34,row.qty:GetStringWidth()+2))
        placeText(row.qty,right-width,width)
        right=right-width-(compact and 4 or 8)
        if entry.stacks then
            local toggle=row.expand or stackToggle(row)
            toggle:SetFrameLevel((row.button or row):GetFrameLevel()+6)
            toggle:SetPoint("RIGHT",row,"RIGHT",-edge,0)
            toggle:SetSize(width+(compact and 2 or 6),step-2)
            toggle:Show()
        end
    end
    if not entry.stacks and row.expand then row.expand:Hide() end
    row.shield:SetShown(not not entry.protected)
    if entry.protected then
        row.shield:SetPoint("RIGHT",row,"LEFT",right,0)
        right=right-(compact and 17 or 22)
    end
    if row.untilTime then
        local tw=math.min(55,math.max(22,row.timer:GetStringWidth()+2))
        if right-start>tw+50 then
            placeText(row.timer,right-tw,tw)
            right=right-tw-8
        else row.timer:Hide() end
    end
    local nameWidth=right-start
    if entry.newest then nameWidth=nameWidth-32 end
    placeText(row.title,start,nameWidth)
    row.title:SetText(entry.part and ("Stack "..entry.part.."  ·  "..item.name) or item.name)
    if entry.newest then
        if not row.badge then
            row.badge=label(row,"GameFontHighlightSmall","LEFT",S.accent)
            S.Font(row.badge,11,true)
            row.badge:SetText("New")
        end
        row.badge:SetPoint("LEFT",row,"LEFT",start+math.min(math.max(0,nameWidth),row.title:GetStringWidth())+7,0)
        row.badge:Show()
        for _,marker in ipairs(entry.markers) do marker.seen=true end
    elseif row.badge then row.badge:Hide() end
end

function NS.Draw(view)
    if not view:IsVisible() or InCombatLockdown() then return end
    local width,height=view:GetWidth(),view:GetHeight()
    if width<185 or height<77 then view:Hide(); return end
    layoutSidebar(view,width,height)
    local body=height-view.footer-1
    local header=math.min(S.empty,(body-1)/2)
    local usable=body-header-1
    view.step=math.min(S.row,usable)
    local section=math.min(S.section,usable)
    view.freeRow:SetSize(view.width,header)
    view.freeRow.outline:SetSize(header-9,header-9)
    view.track:SetPoint("TOPRIGHT",view,"TOPRIGHT",-1,-header-1)
    view.empty:SetPoint("CENTER",view,"TOPLEFT",view.left+view.width/2,-header-1-usable/2)
    local stream=view.stream
    if not stream then return end
    -- Last valid offset depends on the heights of the final headings.
    local used=0
    view.maxOffset=0
    for i=#stream,1,-1 do
        used=used+(stream[i].heading and section or view.step)
        if used>usable then view.maxOffset=i; break end
    end
    view.offset=math.max(0,math.min(view.offset,view.maxOffset))
    local current,seenBars={},{}
    local top=header+1
    view.page=0
    for pos=view.offset+1,#stream do
        local entry=stream[pos]
        local heading=entry.heading
        local h=heading and section or view.step
        if top+h>body+.01 then break end
        view.page=view.page+1
        if heading then
            local bar=view.bars[heading]
            seenBars[heading]=true
            bar:SetSize(view.width,h)
            bar:SetPoint("TOPLEFT",view,"TOPLEFT",view.left,-top)
            bar.total:SetText(entry.total)
            S.Caret(bar,view.collapsed[heading])
            bar:Show()
            -- Draw the caption with the same font as the count, after the
            -- bar has real dimensions. Reapply it when a divider is reused.
            local available=view.width-26-11-8-bar.total:GetStringWidth()
            bar.title:SetSize(math.max(1,available),h)
            bar.title:SetText(headings[heading])
            bar.title:Show()
        else
            local key=(entry.part and "stack:" or "")..entry.item.key
            local row=view.cache[key] or makeRow(view,entry)
            view.cache[key]=row
            current[row]=true
            if row.entry and row.entry.item.link~=entry.item.link then row:Hide() end
            paint(view,row,entry,top)
        end
        top=top+h
    end
    for k,bar in ipairs(view.bars) do if not seenBars[k] then bar:Hide() end end
    for row in pairs(view.active) do if not current[row] then row:Hide() end end
    view.active=current
    for row in pairs(current) do row:Show() end
    view.empty:SetShown(#view.rows==0)
    view.track:SetShown(view.maxOffset>0)
    local h=math.max(17,usable*(#stream-view.maxOffset)/math.max(1,#stream))
    view.thumb:SetHeight(h)
    view.thumb:SetPoint("TOP",view.track,"TOP",0,-(usable-h)*view.offset/math.max(1,view.maxOffset))
    status(view)
    NS.RefreshFooter(view)
end

function NS.Scroll(view,offset)
    if view.categoryMenu then view.categoryMenu:Hide() end
    view.offset=math.floor(offset+.5)
    NS.Draw(view)
end

function NS.Rebuild(view,reset)
    if not view:IsVisible() or InCombatLockdown() then return end
    local q=view.search and view.search:GetText() or ""
    if view.categoryMenu and (q~=view.query or reset) then view.categoryMenu:Hide() end
    if q~=view.query or reset then view.offset=0; view.searchCollapsed={} end
    view.query=q
    view.readOnly=view.bank or (view.owner and view.owner~=Syndicator.API.GetCurrentCharacter()) or false
    -- Layout totals are calculated before search or categories can hide stacks.
    local items,free,capacity,missing,unavailable,containers=NS.Scan(view.host,"",view.owner,view.bank,view.category)
    view.unavailable=unavailable
    view.missing,view.free,view.capacity=missing,free,capacity
    view.stamp=view.stamp+1
    view.shortages,view.activeLayout=0,nil
    local layouts,absent
    if not view.readOnly then
        NS.MarkLootItems(items)
        layouts,absent,view.shortages,view.activeLayout=NS.MarkLayoutItems(items,missing,view.category)
        view.layoutRevision=NS.LayoutRevision()
        if not layouts then view.activeLayout=nil end
        if q:lower():find("%f[%a]set%f[%A]") then NS.MarkGearSets(items) end
        if NS.WantsMissing(q) then
            for _,item in ipairs(absent) do items[#items+1]=item end
        end
    end
    local sets=NS.ByCategory(NS.SearchRows(NS.Rows(items),q,view.host))
    view.rows=sets[view.category]
    view.sectioned=not view.readOnly
    buildStream(view)
    updateSidebar(view,sets)
    view.empty:SetText((unavailable and (view.bank and "Visit the bank on this character to save its contents." or "No saved bags for this character.")) or
        (NS.WantsMissing(q) and not view.readOnly and not view.activeLayout and "Select a saved LakoBagRestore layout.") or
        (q~="" and "No matching items") or
        (view.category=="Reagents" and (view.bank and "No reagents in this bank" or "No reagents in your bags")) or
        (view.category=="Keys" and (view.bank and "No keys in this bank" or "No keys in your bags")) or
        (view.category=="Junk" and (view.bank and "No junk in this bank" or "No junk in your bags")) or "No items to show")
    if view.window then NS.RefreshTools(view.window,containers) end
    NS.Draw(view)
end

function NS.NewList(parent,host)
    local v=CreateFrame("Frame",nil,parent)
    v:Hide()
    v.host=host
    v.useBGR=host~=nil and BaganatorRetailLiveContainerItemButtonMixin~=nil
    v.expanded={}
    v.footer=host and 25 or S.footer
    v.cache,v.active,v.rows={},{},{}
    v.offset,v.stamp,v.free,v.capacity=0,0,0,0
    v:EnableMouse(true)
    v:EnableMouseWheel(true)
    v:SetScript("OnMouseWheel",wheel)
    fill(v,"BACKGROUND",unpack(S.bg))
    v.contentEdge=v:CreateTexture(nil,"BORDER")
    S.Color(v.contentEdge,S.rgb("25292c"))
    v.contentFill=v:CreateTexture(nil,"ARTWORK")
    S.Color(v.contentFill,S.bg)
    makeSidebar(v)
    v.freeRow=makeFreeRow(v)
    v.bars,v.headings,v.headingCount={},{},0
    for i=1,#headings do v.bars[i]=makeDivider(v,i) end
    v.divider=v.bars[4]
    v.empty=label(v,"GameFontHighlight","CENTER",muted)
    v.empty:SetText("No items to show")
    v.count=label(v,nil,"RIGHT",muted)
    v.count:SetPoint("BOTTOMRIGHT",v,"BOTTOMRIGHT",-6,4)
    v.note=label(v,nil,"LEFT",muted)
    v.note:SetPoint("BOTTOMLEFT",v,"BOTTOMLEFT",6,4)
    v.note:SetPoint("RIGHT",v.count,"LEFT",-8,0)
    NS.MakeFooter(v)
    local track=CreateFrame("Frame",nil,v)
    v.track=track
    track:SetPoint("BOTTOMRIGHT",v,"BOTTOMRIGHT",-1,v.footer+1)
    track:SetWidth(5)
    track:SetFrameLevel(v:GetFrameLevel()+12)
    track:EnableMouse(true)
    track:EnableMouseWheel(true)
    track.ownerList=v
    track:SetScript("OnMouseWheel",wheel)
    fill(track,"BACKGROUND",unpack(S.rgb("0b0d0f")))
    v.thumb=track:CreateTexture(nil,"ARTWORK")
    S.Color(v.thumb,S.rgb("51625f"))
    v.thumb:SetWidth(3)
    local function jump()
        local _,y=GetCursorPosition()
        local t=track:GetTop()-y/track:GetEffectiveScale()-v.thumb:GetHeight()/2
        NS.Scroll(v,t/math.max(1,track:GetHeight()-v.thumb:GetHeight())*(v.maxOffset or 0))
    end
    track:SetScript("OnMouseDown",function(self)
        jump()
        self:SetScript("OnUpdate",function()
            if IsMouseButtonDown("LeftButton") then jump() else self:SetScript("OnUpdate",nil) end
        end)
    end)
    local function release(self) self:SetScript("OnUpdate",nil) end
    track:SetScript("OnMouseUp",release)
    track:SetScript("OnHide",release)
    return v
end
