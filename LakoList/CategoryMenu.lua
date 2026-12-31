local _,NS=...
local S=NS.Style
local width,line=216,25

local function closeTip(button)
    if GameTooltip:IsOwned(button) then GameTooltip:Hide() end
end

local function selectChoice(button)
    local menu=button:GetParent()
    local anchor=menu.anchor
    if not button:IsVisible() or not anchor or not anchor:IsVisible() then return end
    local entry=anchor:GetParent().entry
    local id=menu.itemID
    menu:Hide()
    -- A bag update can reuse a physical row while the menu is open.
    if entry and entry.item.id==id then NS.SetCategory(entry.item,button.choice) end
end

-- One menu per list, shared by live rows, cached previews and restock rows.
local function makeMenu(view)
    local menu=CreateFrame("Frame",nil,view)
    view.categoryMenu=menu
    menu:Hide()
    menu:EnableMouse(true)
    menu:SetClampedToScreen(true)
    menu:SetSize(width,39+#NS.CategoryNames*line)
    S.Box(menu,S.menuEdge,S.menu)
    menu.title=NS.Label(menu,"GameFontHighlight","LEFT",S.accent)
    menu.title:SetPoint("TOPLEFT",menu,"TOPLEFT",13,-9)
    menu.title:SetWidth(width-43)
    local close=S.Close(menu,function() menu:Hide() end)
    close:SetSize(22,21)
    close:SetPoint("TOPRIGHT",menu,"TOPRIGHT",-4,-4)
    menu.choices={}
    for i,category in ipairs(NS.CategoryNames) do
        local name=category=="All" and "Automatic" or category
        local b=NS.Control(menu,name,selectChoice)
        menu.choices[name]=b
        b.choice=name
        b:SetSize(width-10,line)
        b:SetPoint("TOPLEFT",menu,"TOPLEFT",5,-29-(i-1)*line-(i>1 and 5 or 0))
        b.text:ClearAllPoints()
        b.text:SetPoint("LEFT",b,"LEFT",8,0)
        S.Font(b.text,13)
        b.check=S.Icon(b,"check",15,S.accent)
        b.check:SetPoint("RIGHT",b,"RIGHT",-6,0)
        b.selected=NS.Fill(b,"BACKGROUND",unpack(S.selected))
        b:HookScript("OnHide",function(self) self.hover:Hide() end)
    end
    local auto=menu.choices.Automatic
    menu.detected=NS.Label(auto,"GameFontHighlightSmall","RIGHT",S.muted)
    menu.detected:SetPoint("RIGHT",auto,"RIGHT",-29,0)
    local rule=menu:CreateTexture(nil,"ARTWORK")
    rule:SetPoint("TOPLEFT",auto,"BOTTOMLEFT",5,-2)
    rule:SetPoint("TOPRIGHT",auto,"BOTTOMRIGHT",-5,-2)
    rule:SetHeight(1)
    S.Color(rule,S.edge)
    local function clear()
        if menu.anchor then menu.anchor.selected:Hide() end
        menu.anchor,menu.itemID=nil,nil
    end
    menu:SetScript("OnHide",clear)
    NS.CloseOutside(menu)
    -- If the parent was hidden first, hiding its child can skip OnHide.
    view:HookScript("OnHide",function()
        menu:Hide()
        clear()
        if menu.tracking then menu:UnregisterEvent("GLOBAL_MOUSE_DOWN") end
    end)
    return menu
end

local function toggle(button)
    if InCombatLockdown() or not button:IsVisible() then return end
    local row=button:GetParent()
    local view,item=row.view,row.entry.item
    if item.autoCategory=="Keys" then return end
    closeTip(button)
    local menu=view.categoryMenu or makeMenu(view)
    local same=menu.anchor==button
    menu:Hide()
    if same then return end
    if view.window then NS.HideMenus(view.window) else view.gold.panel:Hide() end
    menu.anchor,menu.itemID=button,item.id
    menu.title:SetText(item.name)
    menu.detected:SetText(item.autoCategory)
    for name,b in pairs(menu.choices) do
        local selected=name==(item.manualCategory or "Automatic")
        b.check:SetShown(selected)
        b.selected:SetShown(selected)
        b.text:SetTextColor(unpack(selected and S.accent or S.text))
    end
    menu:SetFrameLevel(view:GetFrameLevel()+110)
    menu:ClearAllPoints()
    local height=menu:GetHeight()+2
    if (button:GetBottom() or 0)<height or
        (button.top>=height and button.top+row:GetHeight()+height>view:GetHeight()) then
        menu:SetPoint("BOTTOMRIGHT",button,"TOPRIGHT",0,2)
    else
        menu:SetPoint("TOPRIGHT",button,"BOTTOMRIGHT",0,-2)
    end
    button.selected:Show()
    menu:Show()
end

local function makeButton(row,wheel)
    local b=NS.Control(row,"",toggle)
    row.categoryButton=b
    b.ownerList=row.view
    b:EnableMouseWheel(true)
    b:SetScript("OnMouseWheel",wheel)
    b:SetPoint("RIGHT",row,"RIGHT",-5,0)
    b.selected=NS.Fill(b,"BACKGROUND",unpack(S.selected))
    b.selected:Hide()
    b.icon=S.Icon(b,"down",14,S.muted)
    b.icon:SetPoint("CENTER")
    b:HookScript("OnEnter",function(self)
        local menu=row.view.categoryMenu
        if menu and menu.anchor==self then return end
        local item=row.entry.item
        GameTooltip:SetOwner(self,"ANCHOR_TOP")
        GameTooltip:AddLine("Change category",unpack(S.accent))
        GameTooltip:AddLine(item.category..(item.manualCategory and "  ·  Manual" or "  ·  Automatic"),unpack(S.text))
        GameTooltip:AddLine("Applies to all copies of this item.",unpack(S.muted))
        GameTooltip:Show()
    end)
    b:HookScript("OnLeave",closeTip)
    b:SetScript("OnHide",function(self)
        self.hover:Hide()
        closeTip(self)
        local menu=row.view.categoryMenu
        if menu and menu.anchor==self then menu:Hide() end
    end)
    return b
end

function NS.PaintCategoryButton(row,compact,step,top,wheel)
    local item=row.entry.item
    local b=row.categoryButton
    if item.autoCategory=="Keys" then
        if b then b:Hide() end
        return 0
    end
    b=b or makeButton(row,wheel)
    local menu=row.view.categoryMenu
    if menu and menu.anchor==b and (menu.itemID~=item.id or b.top~=top
        or menu.detected:GetText()~=item.autoCategory) then menu:Hide() end
    b.top=top
    b:SetFrameLevel((row.button or row):GetFrameLevel()+7)
    b:SetSize(compact and 18 or 22,step-2)
    b.icon:SetVertexColor(unpack(item.manualCategory and S.accent or S.count))
    b:Show()
    return b:GetWidth()+5
end
