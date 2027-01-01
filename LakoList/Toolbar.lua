local _, NS = ...
local api = Syndicator.API
local accent = NS.Style.accent
local S=NS.Style
local function menus(f,keep)
    if f.picker~=keep then f.picker:Hide() end
    if f.strip~=keep then f.strip:Hide() end
    if f.list.gold.panel~=keep then f.list.gold.panel:Hide() end
    local category=f.list.categoryMenu
    if category and category~=keep then category:Hide() end
end
NS.HideMenus=menus

local function closeTip(button)
    if GameTooltip:IsOwned(button) then GameTooltip:Hide() end
end
local function restoreProblem(b)
    if b.window and b.window.list.owner and b.window.list.owner~=api.GetCurrentCharacter() then
        return "Select your current character to manage layouts."
    end
    if not (SlashCmdList and type(SlashCmdList.LAKOBAGRESTORE)=="function") then
        return "Enable LakoBagRestore to manage saved layouts."
    end
end
local function toolText(b)
    if b.key=="bank" then
        local name=b.window and b.window.list.owner
        return name and ("Show bank for "..name) or "Show current character's bank"
    end
    if b.key=="character" then
        return b.isBank and "Select character's bank" or "Select character's bags"
    end
    if b.key=="slots" then
        return b.window and b.window.showSlots and "Hide bag slots" or "Show bag slots"
    end
    return "LakoBagRestore",restoreProblem(b) or "Open saved bag layouts."
end
local function tip(b)
    local title,description=toolText(b)
    GameTooltip:SetOwner(b,"ANCHOR_TOP")
    GameTooltip:AddLine(title,1,.85,.58)
    if description then GameTooltip:AddLine(description,1,1,1,true) end
    GameTooltip:Show()
end

-- The same bundled line icons work with or without another bag add-on.
function NS.ToolButton(parent,key,isBank,action)
    local b=CreateFrame("Button",nil,parent)
    b.key,b.isBank=key,isBank
    b:SetSize(28,29)
    b.selected=NS.Fill(b,"BACKGROUND",unpack(S.selected))
    b.selected:Hide()
    b.hover=NS.Fill(b,"BORDER",unpack(S.hover))
    b.hover:Hide()
    b.Icon=S.Icon(b,key,16,accent)
    b.Icon:SetPoint("CENTER")
    b:SetScript("OnEnter",function(self) self.hover:Show(); tip(self) end)
    b:SetScript("OnLeave",function(self) self.hover:Hide(); closeTip(self) end)
    b:SetScript("OnHide",function(self) self.hover:Hide(); closeTip(self) end)
    b:SetScript("OnClick",function(self)
        if InCombatLockdown() then return end
        closeTip(self)
        if key=="restore" then
            if self.window then menus(self.window) end
            if restoreProblem(self) then tip(self); return end
            -- Empty input is the add-on's panel toggle, never a transfer.
            SlashCmdList.LAKOBAGRESTORE("")
        elseif action then action(self) end
    end)
    return b
end

local function ownerOf(f)
    return f.list.owner or api.GetCurrentCharacter()
end

local function choose(f,name)
    f.picker:Hide()
    local view=f.list
    if name==api.GetCurrentCharacter() then view.owner=nil else view.owner=name end
    view.category="All"
    view.beforeMissing,view.lastCategory=nil,nil
    view.expanded={}
    view.search:SetText("")
    view.search:ClearFocus()
    NS.Rebuild(view,true)
end

local pageSize=10
local function showPage(f,start)
    local p=f.picker
    local n=#p.names
    p.first=math.min(math.max(1,start),math.max(1,n-pageSize+1))
    local count=math.min(n,pageSize)
    local more=n>pageSize
    p:SetHeight(34+count*24+(more and 26 or 0))
    p.prev:SetShown(more)
    p.next:SetShown(more)
    p.prev:SetEnabled(p.first>1)
    p.next:SetEnabled(p.first+count<=n)
    for i,b in ipairs(p.choices) do
        local name=p.names[p.first+i-1]
        b.fullName=name
        if name then
            local active=name==ownerOf(f)
            b.text:SetText((active and S.AccentCode() or "|cffeceff1")..name.."|r")
            b.active:SetShown(active)
        end
        b:SetShown(name~=nil)
    end
end
local function makePicker(f)
    local p=CreateFrame("Frame",nil,f)
    f.picker=p
    p:Hide()
    p:SetWidth(255)
    p:SetPoint("TOPLEFT",f,"TOPLEFT",8,-S.headerHeight)
    p:SetFrameLevel(f:GetFrameLevel()+110)
    p:EnableMouse(true)
    S.Panel(p)
    local caption=NS.Label(p,"GameFontHighlight","LEFT",accent)
    caption:SetText(f.isBank and "Character bank" or "Character bags")
    caption:SetPoint("TOPLEFT",p,"TOPLEFT",13,-9)
    local close=S.Close(p,function() p:Hide() end)
    close:SetSize(22,21)
    close:SetPoint("TOPRIGHT",p,"TOPRIGHT",-4,-4)
    p.choices={}
    for i=1,pageSize do
        local b=NS.Control(p,"",function(self) if self.fullName then choose(f,self.fullName) end end)
        b:SetPoint("TOPLEFT",p,"TOPLEFT",5,-28-(i-1)*24)
        b:SetSize(245,24)
        b.text:ClearAllPoints()
        b.text:SetPoint("LEFT",b,"LEFT",7,0)
        b.text:SetWidth(210)
        S.Font(b.text,13)
        b.text:SetJustifyH("LEFT")
        b.active=S.Icon(b,"check",16,accent)
        b.active:SetPoint("RIGHT",b,"RIGHT",-6,0)
        p.choices[i]=b
    end
    p.prev=NS.Control(p,"Previous",function() showPage(f,p.first-pageSize) end)
    p.next=NS.Control(p,"Next",function() showPage(f,p.first+pageSize) end)
    p.prev:SetWidth(80); p.next:SetWidth(80)
    p.prev:SetPoint("BOTTOMLEFT",p,"BOTTOMLEFT",8,5)
    p.next:SetPoint("BOTTOMRIGHT",p,"BOTTOMRIGHT",-8,5)
    p:EnableMouseWheel(true)
    p:SetScript("OnMouseWheel",function(_,d) showPage(f,p.first-d*3) end)
    p:SetScript("OnHide",function() f.tools.character.selected:Hide() end)
end

local function togglePicker(f)
    local p=f.picker
    if p:IsShown() then p:Hide(); return end
    menus(f,p)
    p.names=NS.Characters()
    local start=1
    for i,name in ipairs(p.names) do if name==ownerOf(f) then start=i; break end end
    showPage(f,start)
    p:Show()
    f.tools.character.selected:Show()
end

local function slotButton(f,i)
    local b=CreateFrame("Button",nil,f.strip)
    b:SetSize(186,27)
    b:SetPoint("TOPLEFT",f.strip,"TOPLEFT",7,-32-(i-1)*27)
    b.title=NS.Label(b,"GameFontHighlight","LEFT")
    b.title:SetPoint("LEFT",b,"LEFT",7,0)
    b.title:SetWidth(111)
    b.count=NS.Label(b,"GameFontHighlight","RIGHT")
    b.count:SetPoint("RIGHT",b,"RIGHT",-7,0)
    b:SetScript("OnEnter",function(self)
        local d=self.info
        GameTooltip:SetOwner(self,"ANCHOR_TOP")
        if d.link then GameTooltip:SetHyperlink(d.link) end
        GameTooltip:AddLine(d.name,1,.85,.58)
        if d.size>0 then
            GameTooltip:AddLine((d.size-d.used).." free of "..d.size.." slots",1,1,1)
        else GameTooltip:AddLine("Empty bag slot",.8,.8,.8) end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave",closeTip)
    b:SetScript("OnHide",closeTip)
    f.strip.icons[i]=b
    return b
end

function NS.RefreshTools(f,containers)
    local owner=ownerOf(f)
    local label=f.isBank and "Bank" or "Backpack"
    local name=owner and owner:match("^[^-]+")
    f.title:SetText(name and (label.."  ·  "..S.AccentCode()..name.."|r") or label)
    if f.picker:IsShown() then showPage(f,f.picker.first) end
    f.tools.restore:SetAlpha(restoreProblem(f.tools.restore) and .48 or 1)
    if not f.strip:IsShown() then return end
    containers=containers or NS.Containers(owner,f.isBank)
    local keyring=Enum.BagIndex.Keyring or KEYRING_CONTAINER or -2
    if not f.isBank and f.list.category~="Keys" then
        local shown={}
        for _,container in ipairs(containers) do
            if container.id~=keyring then shown[#shown+1]=container end
        end
        containers=shown
    end
    local strip=f.strip
    local cols=#containers
    strip:SetHeight(39+math.max(1,cols)*27)
    for i,b in ipairs(strip.icons) do b:SetShown(i<=cols) end
    strip.empty:SetShown(cols==0)
    for i=1,cols do
        local d=containers[i]
        local b=strip.icons[i] or slotButton(f,i)
        b.info=d
        b.title:SetText(d.name)
        b.count:SetText(d.size>0 and (d.used.." / "..d.size) or "-")
        b:Show()
    end
end

local function toggleSlots(f)
    if f.strip:IsShown() then f.strip:Hide(); return end
    menus(f,f.strip)
    f.showSlots=true
    f.strip:Show()
    f.tools.slots.selected:Show()
    NS.RefreshTools(f)
end

function NS.CloseOutside(panel,button)
    panel:HookScript("OnShow",function(self)
        local ok,result=pcall(self.RegisterEvent,self,"GLOBAL_MOUSE_DOWN")
        self.tracking=ok and result~=false
    end)
    panel:HookScript("OnHide",function(self)
        if self.tracking then self:UnregisterEvent("GLOBAL_MOUSE_DOWN"); self.tracking=nil end
    end)
    panel:SetScript("OnEvent",function(self)
        local anchor=button or self.anchor
        if not self:IsMouseOver() and not (anchor and anchor:IsMouseOver()) then self:Hide() end
    end)
end

function NS.MakeToolbar(f,openBank)
    local tools={}
    f.tools=tools
    local x=7
    local function add(key,fn)
        local b=NS.ToolButton(f,key,f.isBank,fn)
        b.window=f
        b:SetHeight(S.headerHeight)
        b:SetPoint("LEFT",f,"TOPLEFT",x,-S.headerHeight/2)
        tools[key]=b
        x=x+28
    end
    if not f.isBank then add("bank",function() menus(f); openBank(ownerOf(f)) end) end
    add("character",function() togglePicker(f) end)
    add("slots",function() toggleSlots(f) end)
    add("restore")
    f.title:SetPoint("CENTER",f,"TOP",0,-S.headerHeight/2)
    f.title:SetWidth(S.width-2*(x+6))
    local strip=CreateFrame("Frame",nil,f)
    strip:SetSize(200,68)
    strip:SetPoint("TOPLEFT",f,"TOPLEFT",8,-S.headerHeight)
    strip:SetFrameLevel(f:GetFrameLevel()+110)
    strip:EnableMouse(true)
    strip:Hide()
    strip:SetScript("OnHide",function()
        f.showSlots=false
        f.tools.slots.selected:Hide()
    end)
    S.Panel(strip)
    local caption=NS.Label(strip,"GameFontHighlight","LEFT",accent)
    caption:SetText("Bag slots")
    caption:SetPoint("TOPLEFT",strip,"TOPLEFT",14,-9)
    local close=S.Close(strip,function() strip:Hide() end)
    close:SetSize(22,21)
    close:SetPoint("TOPRIGHT",strip,"TOPRIGHT",-4,-4)
    strip.icons={}
    strip.empty=NS.Label(strip,"GameFontHighlightSmall","CENTER")
    strip.empty:SetText("No bag slots saved yet")
    strip.empty:SetPoint("BOTTOM",strip,"BOTTOM",0,15)
    f.strip=strip
    makePicker(f)
    NS.CloseOutside(strip,tools.slots)
    NS.CloseOutside(f.picker,tools.character)
    f.list.search:HookScript("OnEditFocusGained",function() menus(f) end)
end
