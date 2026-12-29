local _, NS = ...
local api = Syndicator.API
local accent = NS.Style.accent
local gameIcons = {
    bank="Interface\\Icons\\INV_Box_01",
    character="Interface\\Icons\\Spell_Holy_PrayerOfFortitude",
    slots="Interface\\Icons\\INV_Misc_Bag_08",
}
local bgrIcons = {bank="Chest", character="All_Characters", slots="Bags"}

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

-- Reuse the installed artwork when available. No Baganator assets are bundled.
function NS.ToolButton(parent,key,isBank,action)
    local b=CreateFrame("Button",nil,parent)
    b.key,b.isBank=key,isBank
    b:SetSize(27,25)
    b.selected=NS.Fill(b,"BACKGROUND",.06,.19,.17)
    b.selected:Hide()
    b.hover=NS.Fill(b,"BORDER",.63,.97,.88,.13)
    b.hover:Hide()
    local t=b:CreateTexture(nil,"ARTWORK")
    b.Icon=t
    t:SetPoint("CENTER")
    t:SetSize(17,17)
    if key=="restore" then
        t:SetAtlas("common-icon-rotateleft")
    elseif Baganator then
        t:SetTexture("Interface\\AddOns\\Baganator\\Assets\\"..bgrIcons[key]..".png")
    else
        t:SetTexture(gameIcons[key])
        t:SetTexCoord(.07,.93,.07,.93)
        t:SetSize(20,20)
    end
    if Baganator or key=="restore" then t:SetVertexColor(unpack(accent)) end
    b:SetScript("OnEnter",function(self) self.hover:Show(); tip(self) end)
    b:SetScript("OnLeave",function(self) self.hover:Hide(); closeTip(self) end)
    b:SetScript("OnHide",function(self) self.hover:Hide(); closeTip(self) end)
    b:SetScript("OnClick",function(self)
        if InCombatLockdown() then return end
        closeTip(self)
        if key=="restore" then
            if self.window then self.window.picker:Hide() end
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
            b.text:SetText((active and "|cff45d8b8" or "|cffe5ebf1")..name.."|r")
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
    p:SetPoint("TOPLEFT",f,"TOPLEFT",8,-34)
    p:SetFrameLevel(f:GetFrameLevel()+110)
    p:EnableMouse(true)
    NS.Fill(p,"BACKGROUND",.22,.24,.26)
    local bg=NS.Fill(p,"BORDER",.048,.052,.059)
    bg:ClearAllPoints()
    bg:SetPoint("TOPLEFT",p,"TOPLEFT",1,-1)
    bg:SetPoint("BOTTOMRIGHT",p,"BOTTOMRIGHT",-1,1)
    local caption=NS.Label(p,"GameFontNormalSmall","LEFT",accent)
    caption:SetText(f.isBank and "Select character's bank" or "Select character's bags")
    caption:SetPoint("TOPLEFT",p,"TOPLEFT",10,-9)
    local close=NS.Control(p,"X",function() p:Hide() end)
    close:SetSize(22,21)
    close:SetPoint("TOPRIGHT",p,"TOPRIGHT",-4,-4)
    p.choices={}
    for i=1,pageSize do
        local b=NS.Control(p,"",function(self) if self.fullName then choose(f,self.fullName) end end)
        b:SetPoint("TOPLEFT",p,"TOPLEFT",5,-28-(i-1)*24)
        b:SetSize(245,24)
        b.text:ClearAllPoints()
        b.text:SetPoint("LEFT",b,"LEFT",7,0)
        b.text:SetWidth(230)
        b.text:SetJustifyH("LEFT")
        b.active=NS.Fill(b,"BACKGROUND",.06,.19,.17)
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
    p.names=NS.Characters()
    local start=1
    for i,name in ipairs(p.names) do if name==ownerOf(f) then start=i; break end end
    showPage(f,start)
    p:Show()
    f.tools.character.selected:Show()
end

local function slotButton(f,i)
    local b=CreateFrame("Button",nil,f.strip)
    b:SetSize(50,45)
    b.icon=b:CreateTexture(nil,"ARTWORK")
    b.icon:SetPoint("TOP",b,"TOP",0,-1)
    b.icon:SetSize(26,26)
    b.icon:SetTexCoord(.065,.935,.065,.935)
    b.count=NS.Label(b,"GameFontHighlightSmall","CENTER")
    b.count:SetPoint("BOTTOM",b,"BOTTOM",0,3)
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
    f.title:SetText(owner and (label.."  ·  "..owner) or label)
    f.tools.restore:SetAlpha(restoreProblem(f.tools.restore) and .48 or 1)
    if not f.showSlots then return end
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
    local cols=math.min(10,#containers)
    for i,b in ipairs(strip.icons) do b:SetShown(i<=cols) end
    strip.empty:SetShown(cols==0)
    for i=1,cols do
        local d=containers[i]
        local b=strip.icons[i] or slotButton(f,i)
        b.info=d
        b:SetPoint("LEFT",strip,"LEFT",math.floor((i-.5)*strip:GetWidth()/cols)-25,0)
        local fallback=gameIcons.slots
        if f.isBank and i==1 then fallback=gameIcons.bank
        elseif not f.isBank and d.id==0 then fallback="Interface\\Icons\\INV_Misc_Bag_07"
        elseif not f.isBank and d.id==keyring then fallback="Interface\\Icons\\INV_Misc_Key_03" end
        b.icon:SetTexture(d.icon or fallback)
        b.icon:SetAlpha(d.size>0 and 1 or .35)
        b.count:SetText(d.size>0 and (d.used.."/"..d.size) or "-")
        b:Show()
    end
end

local function toggleSlots(f)
    f.picker:Hide()
    f.showSlots=not f.showSlots
    f.strip:SetShown(f.showSlots)
    f.tools.slots.selected:SetShown(f.showSlots)
    local extra=f.showSlots and 50 or 0
    f.list:SetPoint("TOPLEFT",f,"TOPLEFT",10,-72-extra)
    f.list:SetHeight(444-extra)
    NS.Rebuild(f.list,false)
end

function NS.MakeToolbar(f,openBank)
    local tools={}
    f.tools=tools
    local x=9
    local function add(key,fn)
        local b=NS.ToolButton(f,key,f.isBank,fn)
        b.window=f
        b:SetPoint("TOPLEFT",f,"TOPLEFT",x,-6)
        tools[key]=b
        x=x+29
    end
    if not f.isBank then add("bank",function() f.picker:Hide(); openBank(ownerOf(f)) end) end
    add("character",function() togglePicker(f) end)
    add("slots",function() toggleSlots(f) end)
    add("restore")
    f.title:SetPoint("CENTER",f,"TOP",0,-18)
    f.title:SetWidth(566-2*(x+6))
    local strip=CreateFrame("Frame",nil,f)
    strip:SetSize(546,48)
    strip:SetPoint("TOPLEFT",f,"TOPLEFT",10,-69)
    strip:Hide()
    strip.icons={}
    strip.empty=NS.Label(strip,"GameFontHighlightSmall","CENTER")
    strip.empty:SetText("No bag slots saved yet")
    strip.empty:SetPoint("CENTER")
    NS.Fill(strip,"BACKGROUND",.071,.078,.09)
    f.strip=strip
    makePicker(f)
    f.list.search:HookScript("OnEditFocusGained",function() f.picker:Hide() end)
end
