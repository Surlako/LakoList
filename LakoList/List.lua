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
    view.count:SetText(n .. (n == 1 and " item" or " items"))
    view.freeRow.qty:SetText(view.unavailable and "?" or tostring(view.free))
    if view.usage then
        view.usage:SetText(view.unavailable and "" or ((view.capacity - view.free) .. " / " .. view.capacity))
    end
    if not view.hovered then
        view.note:SetText(view.readOnly and "Syndicator  ·  Read only" or "")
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
        view.note:SetText(view.readOnly and "Syndicator  ·  Read only" or "")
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
    local edge = fill(row,"BACKGROUND",0.109,0.12,0.13)
    edge:ClearAllPoints()
    edge:SetPoint("BOTTOMLEFT")
    edge:SetPoint("BOTTOMRIGHT")
    edge:SetHeight(1)
    row.stripe=fill(row,"BACKGROUND",1,1,1,.026)
    row.over = fill(row,"BORDER",1,1,1,.09)
    row.over:Hide()
    row.title = label(row,"GameFontHighlight")
    row.qty = label(row,"GameFontHighlight","RIGHT",light)
    row.timer=label(row,"GameFontHighlightSmall","RIGHT",{1,.78,.39})
    row.shield=S.Shield(row)
    if entry.item.cached then
        row.preview=row:CreateTexture(nil,"ARTWORK")
        row.preview:SetTexCoord(.07,.93,.07,.93)
        row.preview:SetPoint("LEFT",row,"LEFT",2,0)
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
    local divider=side:CreateTexture(nil,"ARTWORK")
    fill(side,"BACKGROUND",.035,.039,.046)
    divider:SetColorTexture(.15,.16,.18,1)
    divider:SetPoint("TOPRIGHT",side,"TOPRIGHT",-6,0)
    divider:SetPoint("BOTTOMRIGHT",side,"BOTTOMRIGHT",-6,0)
    divider:SetWidth(1)
    view.sidebar,view.categories,view.category=side,{},"All"
    for _,key in ipairs(NS.CategoryNames) do
        local b=CreateFrame("Button",nil,side)
        view.categories[key]=b
        b.category=key
        b.selected=fill(b,"BACKGROUND",0,0,0)
        S.Tint(b.selected,.15)
        b.highlight=fill(b,"BORDER",1,1,1,.065)
        b.highlight:Hide()
        b.accent=b:CreateTexture(nil,"ARTWORK")
        S.Tint(b.accent)
        b.accent:SetPoint("TOPLEFT")
        b.accent:SetPoint("BOTTOMLEFT")
        b.accent:SetWidth(2)
        b.title=label(b,"GameFontHighlightSmall")
        b.total=label(b,"GameFontHighlightSmall","RIGHT")
        b.total:SetPoint("RIGHT",b,"RIGHT",-5,0)
        b:SetScript("OnEnter",function(self)
            self.highlight:Show()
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
    local left=short and 34 or (withCounts and (width>=460 and 144 or 130) or 104)
    local sideHeight=height>=145 and height-25 or height
    local step=math.min(32,sideHeight/#NS.CategoryNames)
    view.left=left
    view.width=math.floor(width)-left-11
    view.sidebar:SetSize(left,sideHeight)
    for i,name in ipairs(NS.CategoryNames) do
        local b=view.categories[name]
        b.short=short
        b:SetPoint("TOPLEFT",view.sidebar,"TOPLEFT",0,-(i-1)*step)
        b:SetSize(left-(short and 8 or 12),step-(step>=20 and 2 or 0))
        local pad=short and 0 or 7
        placeText(b.title,pad,b:GetWidth()-pad-(withCounts and 28 or 1))
        b.title:SetJustifyH(short and "CENTER" or "LEFT")
        b.title:SetText(short and name:sub(1,1) or name)
        b.total:SetShown(withCounts)
    end
    local footLeft=sideHeight==height and left or 0
    view.rule:SetPoint("BOTTOMLEFT",view,"BOTTOMLEFT",footLeft,24)
    view.note:SetPoint("BOTTOMLEFT",view,"BOTTOMLEFT",footLeft+6,4)
    view.freeRow:SetPoint("TOPLEFT",view,"TOPLEFT",left,0)
    view.empty:SetWidth(view.width-4)
end

local function updateSidebar(view,sets)
    for _,name in ipairs(NS.CategoryNames) do
        local b=view.categories[name]
        local selected=view.category==name
        b.selected:SetShown(selected)
        b.accent:SetShown(selected)
        b.total:SetText(tostring(#sets[name]))
        if selected then
            b.title:SetTextColor(unpack(S.accent))
            b.total:SetTextColor(unpack(S.accent))
        else
            b.title:SetTextColor(.85,.88,.91)
            b.total:SetTextColor(unpack(muted))
        end
    end
end

-- This is a capacity indicator, independent of filtering and item buttons.
local function makeFreeRow(view)
    local row = CreateFrame("Frame", nil, view)
    row:SetPoint("TOPLEFT",view,"TOPLEFT",0,0)
    fill(row,"BACKGROUND",.075,.083,.094)
    local edge = fill(row,"BORDER",.16,.17,.19)
    edge:ClearAllPoints()
    edge:SetPoint("BOTTOMLEFT")
    edge:SetPoint("BOTTOMRIGHT")
    edge:SetHeight(1)
    row.outline = row:CreateTexture(nil,"ARTWORK")
    row.outline:SetColorTexture(.28,.31,.34,1)
    row.outline:SetPoint("LEFT",row,"LEFT",2,0)
    local icon = row:CreateTexture(nil,"OVERLAY")
    icon:SetColorTexture(.035,.039,.046,1)
    icon:SetPoint("TOPLEFT",row.outline,"TOPLEFT",1,-1)
    icon:SetPoint("BOTTOMRIGHT",row.outline,"BOTTOMRIGHT",-1,1)
    local tint = S.accent
    row.title = label(row,"GameFontHighlight","LEFT",tint)
    row.title:SetText("Empty")
    row.title:SetPoint("LEFT",row.outline,"RIGHT",8,0)
    row.qty = label(row,"GameFontHighlight","RIGHT",tint)
    row.qty:SetPoint("RIGHT",row,"RIGHT",-4,0)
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
    b:SetHitRectInsets(-x/scale, -math.max(0,view.width-x-iconSize)/scale, -pad/scale, -pad/scale)
    if view.useBGR then
        if row.stamp ~= view.stamp or row.oldLink ~= item.link then
            b:UpdateTextures()
            b:SetItemDetails(item.data)
        end
        if b.BGRUpdateCooldown and b.BGR then b:BGRUpdateCooldown() end
    else
        b:SetHasItem(true)
        b.icon:SetTexture(item.icon)
        b.icon:SetTexCoord(.07,.93,.07,.93)
        b:SetItemButtonQuality(item.quality,item.link,false,item.bound)
        if b.SetReadable then b:SetReadable(item.readable or false) end
        SetItemButtonCount(b,item.count)
        SetItemButtonDesaturated(b,item.locked or false)
        if b.Cooldown then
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
    fill(bar,"BACKGROUND",.088,.096,.11)
    bar.hover=fill(bar,"BORDER",1,1,1,.075)
    bar.hover:Hide()
    bar.arrow={}
    for i=1,5 do
        local pixel=bar:CreateTexture(nil,"ARTWORK")
        S.Tint(pixel,.95)
        bar.arrow[i]=pixel
    end
    bar.title=label(bar,"GameFontNormalSmall","LEFT",index==4 and muted or light)
    bar.title:SetText(headings[index])
    bar.title:SetPoint("LEFT",bar,"LEFT",22,0)
    bar.total=label(bar,"GameFontHighlightSmall","RIGHT",muted)
    bar.total:SetPoint("RIGHT",bar,"RIGHT",-6,0)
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
    local previous
    view.junkStart=nil
    for i,entry in ipairs(rows) do
        local k=entry.section
        local hasHeader=view.sectioned or (view.category=="All" and k==4 and counts[4]<#rows)
        if hasHeader and k~=previous then
            stream[#stream+1]={heading=k,total=counts[k]}
            if k==4 then view.junkStart=i end
        end
        if not hasHeader or not view.collapsed[k] then stream[#stream+1]=entry end
        previous=k
    end
    view.stream=stream
end

local function paint(view,row,entry,top,index)
    local item,w,step=entry.item,view.width,view.step
    local x,size=3,step-5
    row.entry=entry
    row:SetSize(w,step)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT",view,"TOPLEFT",view.left,-top)
    row.stripe:SetShown(index%2==0)
    local q=ITEM_QUALITY_COLORS[item.quality] or ITEM_QUALITY_COLORS[1]
    row.title:SetTextColor(q.r,q.g,q.b)
    if item.cached then
        row.preview:SetSize(size,size)
        row.preview:SetTexture(item.icon)
        row.preview:SetAlpha(item.absent and .62 or 1)
    else
        displayButton(view,row,item,x,size)
        NS.RefreshProtection(row,entry)
    end
    NS.StartCooldown(row,item)
    local start=x+size+7
    local right=w-5
    local amount=""
    row.qty:SetTextColor(unpack(light))
    if entry.target then
        amount=entry.carried.."/"..entry.target
        if entry.carried<entry.target then row.qty:SetTextColor(1,.66,.29)
        else row.qty:SetTextColor(unpack(S.accent)) end
    elseif entry.count>1 then amount=tostring(entry.count)
    elseif item.itemLevel then
        amount=(w>=255 and "ilvl " or "")..item.itemLevel
        row.qty:SetTextColor(unpack(muted))
    end
    row.qty:SetText(amount)
    if amount~="" then
        local width=math.min(w*.39,math.max(w>=250 and 53 or 18,row.qty:GetStringWidth()+2))
        placeText(row.qty,right-width,width)
        right=right-width-4
    end
    row.shield:SetShown(not not entry.protected)
    if entry.protected then
        row.shield:SetPoint("RIGHT",row,"LEFT",right,0)
        right=right-19
    end
    if row.untilTime then
        local tw=math.min(55,math.max(35,row.timer:GetStringWidth()+4))
        if right-start>tw+50 then
            placeText(row.timer,right-tw,tw)
            right=right-tw-5
        else
            -- In very small docked bags the native icon keeps its cooldown.
            row.timer:Hide()
        end
    end
    local nameWidth=right-start
    if entry.newest then nameWidth=nameWidth-37 end
    placeText(row.title,start,nameWidth)
    row.title:SetText(item.name)
    if entry.newest then
        if not row.badge then
            row.badge=CreateFrame("Frame",nil,row)
            row.badge:SetSize(32,16)
            S.Tint(fill(row.badge,"BACKGROUND",0,0,0),.18)
            row.badge.text=label(row.badge,"GameFontNormalSmall","CENTER",S.accent)
            row.badge.text:SetText("New")
            row.badge.text:SetPoint("CENTER")
        end
        row.badge:SetPoint("LEFT",row,"LEFT",start+math.min(math.max(0,nameWidth),row.title:GetStringWidth())+5,0)
        row.badge:Show()
        for _,marker in ipairs(entry.markers) do marker.seen=true end
    elseif row.badge then row.badge:Hide() end
end

function NS.Draw(view)
    if not view:IsVisible() or InCombatLockdown() then return end
    local width,height=view:GetWidth(),view:GetHeight()
    if width<185 or height<77 then view:Hide(); return end
    layoutSidebar(view,width,height)
    local body=height-25
    local header=math.min(30,body/2)
    local usable=body-header
    view.step=math.min(30,usable)
    view.freeRow:SetSize(view.width,header)
    view.freeRow.outline:SetSize(header-6,header-6)
    view.track:SetPoint("TOPRIGHT",view,"TOPRIGHT",0,-header)
    view.empty:SetPoint("CENTER",view,"TOPLEFT",view.left+view.width/2,-header-usable/2)
    local stream=view.stream
    if not stream then return end
    -- Last valid offset depends on the heights of the final headings.
    local used=0
    view.maxOffset=0
    for i=#stream,1,-1 do
        used=used+(stream[i].heading and 22 or view.step)
        if used>usable then view.maxOffset=i; break end
    end
    view.offset=math.max(0,math.min(view.offset,view.maxOffset))
    local current,seenBars={},{}
    local top=header
    view.page=0
    for pos=view.offset+1,#stream do
        local entry=stream[pos]
        local section=entry.heading
        local h=section and 22 or view.step
        if top+h>body+.01 then break end
        view.page=view.page+1
        if section then
            local bar=view.bars[section]
            seenBars[section]=true
            bar:SetSize(view.width,h)
            bar:SetPoint("TOPLEFT",view,"TOPLEFT",view.left,-top)
            bar.title:SetWidth(view.width-56)
            bar.total:SetText(entry.total)
            S.Caret(bar,view.collapsed[section])
            bar:Show()
        else
            local key=entry.item.key
            local row=view.cache[key] or makeRow(view,entry)
            view.cache[key]=row
            current[row]=true
            if row.entry and row.entry.item.link~=entry.item.link then row:Hide() end
            paint(view,row,entry,top,pos)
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
    view.offset=math.floor(offset+.5)
    NS.Draw(view)
end

function NS.Rebuild(view,reset)
    if not view:IsVisible() or InCombatLockdown() then return end
    local q=view.search and view.search:GetText() or ""
    if q~=view.query or reset then view.offset=0; view.searchCollapsed={} end
    view.query=q
    view.readOnly=view.bank or (view.owner and view.owner~=Syndicator.API.GetCurrentCharacter()) or false
    -- Layout totals are calculated before search or categories can hide stacks.
    local items,free,capacity,missing,unavailable,containers=NS.Scan(view.host,"",view.owner,view.bank)
    view.unavailable=unavailable
    view.missing,view.free,view.capacity=missing,free,capacity
    view.stamp=view.stamp+1
    view.shortages,view.activeLayout=0,nil
    local layouts,absent,keyShortages
    if not view.readOnly then
        NS.MarkLootItems(items)
        layouts,absent,view.shortages,view.activeLayout,keyShortages=NS.MarkLayoutItems(items,missing)
        if view.category=="Keys" then view.shortages=keyShortages end
        view.layoutRevision=NS.LayoutRevision()
        if not layouts then view.activeLayout=nil end
        if q:lower():find("%f[%a]set%f[%A]") then NS.MarkGearSets(items) end
        if NS.WantsMissing(q) then
            for _,item in ipairs(absent) do items[#items+1]=item end
        end
    end
    local sets=NS.ByCategory(NS.SearchRows(NS.Rows(items),q,view.host))
    view.rows=sets[view.category]
    view.sectioned=not view.readOnly and (layouts or (view.rows[1] and view.rows[1].newest~=nil)) or false
    buildStream(view)
    updateSidebar(view,sets)
    view.empty:SetText((unavailable and (view.bank and "Visit the bank on this character to save its contents." or "No saved bags for this character.")) or
        (NS.WantsMissing(q) and not view.readOnly and not view.activeLayout and "Select a saved LakoBagRestore layout.") or
        (q~="" and "No matching items") or
        (view.category=="Keys" and (view.bank and "No keys in this bank" or "No keys in your bags")) or
        (view.category=="Junk" and (view.bank and "No junk in this bank" or "No junk in your bags")) or "No items to show")
    if view.window then NS.RefreshTools(view.window,containers) end
    NS.Draw(view)
end

function NS.NewList(parent,host)
    local v=CreateFrame("Frame",nil,parent)
    v:Hide()
    v.host=host
    v.useBGR=host~=nil or (Baganator and BaganatorRetailLiveContainerItemButtonMixin~=nil)
    v.cache,v.active,v.rows={},{},{}
    v.offset,v.stamp,v.free,v.capacity=0,0,0,0
    v:EnableMouse(true)
    v:EnableMouseWheel(true)
    v:SetScript("OnMouseWheel",wheel)
    fill(v,"BACKGROUND",.052,.057,.064)
    local rule=fill(v,"BORDER",.18,.19,.21)
    v.rule=rule
    rule:ClearAllPoints()
    rule:SetPoint("BOTTOMLEFT",v,"BOTTOMLEFT",0,24)
    rule:SetPoint("BOTTOMRIGHT",v,"BOTTOMRIGHT",0,24)
    rule:SetHeight(1)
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
    track:SetPoint("TOPRIGHT",v,"TOPRIGHT",0,-30)
    track:SetPoint("BOTTOMRIGHT",v,"BOTTOMRIGHT",0,25)
    track:SetWidth(11)
    track:EnableMouse(true)
    fill(track,"BACKGROUND",.04,.043,.05)
    v.thumb=track:CreateTexture(nil,"ARTWORK")
    S.Tint(v.thumb,.79)
    v.thumb:SetWidth(4)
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
