local _, NS=...
local S,api=NS.Style,Syndicator.API
local function coins(n)
    if not n then return "—" end
    n=math.max(0,math.floor(n))
    local gold=("%.0f"):format(math.floor(n/10000))
    gold=gold:reverse():gsub("(%d%d%d)","%1,"):reverse():gsub("^,","")
    return ("|cffffda6f%sg|r |cffcbd2d9%02ds|r |cffdf9e73%02dc|r"):format(
        gold,math.floor(n/100)%100,n%100)
end
local function goldFor(key)
    if not key or key==api.GetCurrentCharacter() then return GetMoney() end
    if api.IsReady and not api.IsReady() then return end
    local lookup=api.GetCharacter or api.GetByCharacterFullName
    local data=lookup and lookup(key)
    local d=data and data.details
    if not data or (d and (d.hidden or (d.show and d.show.gold==false))) then return end
    if type(data.money)=="number" then return data.money end
end
local function accountGold()
    local current=api.GetCurrentCharacter()
    local total=GetMoney()
    local player={key=current or UnitName("player"),n=total}
    local getCharacters=api.GetAllCharacters
    local names={}
    if getCharacters and (not api.IsReady or api.IsReady()) then
        for _,name in ipairs(getCharacters() or {}) do
            if name~=current then
                local n=goldFor(name)
                if n then
                    total=total+n
                    names[#names+1]={key=name,n=n}
                end
            end
        end
    end
    table.sort(names,function(a,b)
        if a.n==b.n then return a.key<b.key end
        return a.n>b.n
    end)
    table.insert(names,1,player)
    return names,total
end
local function moneyTip(self)
    if self.panel:IsShown() then return end
    local names,total=accountGold()
    GameTooltip:SetOwner(self,"ANCHOR_TOP")
    GameTooltip:AddLine("Character gold",unpack(S.text))
    for i=1,math.min(#names,16) do
        local row=names[i]
        GameTooltip:AddDoubleLine(row.key,coins(row.n),unpack(i==1 and S.accent or S.muted))
    end
    if #names>16 then GameTooltip:AddLine((#names-16).." more characters") end
    GameTooltip:AddLine(" ")
    GameTooltip:AddDoubleLine("Account total",coins(total),unpack(S.gold))
    if #names>1 then GameTooltip:AddLine("Other characters use Syndicator's last scan.",unpack(S.muted)) end
    GameTooltip:AddLine("Click to keep the total open.",unpack(S.muted))
    GameTooltip:Show()
end
local function closeTip(self)
    if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
end

-- A pinned balance uses its own frame. Item links and other controls remain
-- free to use GameTooltip while the balances are visible.
local function refreshPanel(g)
    local p=g.panel
    local names,total=accountGold()
    local rows=math.min(16,#names)
    local width=math.min(290,g:GetParent():GetWidth())
    local lineHeight=23
    local more=#names>rows
    p:SetSize(width,39+(rows+(more and 1 or 0))*lineHeight)
    p.total:SetText(coins(total))
    for i=1,rows do
        local row=p.rows[i]
        if not row then
            row={name=NS.Label(p,"GameFontHighlightSmall","LEFT"),
                 amount=NS.Label(p,"GameFontHighlightSmall","RIGHT")}
            row.name:SetPoint("TOPLEFT",p,"TOPLEFT",11,-37-(i-1)*lineHeight)
            row.amount:SetPoint("TOPRIGHT",p,"TOPRIGHT",-11,-37-(i-1)*lineHeight)
            p.rows[i]=row
        end
        row.amount:SetText(coins(names[i].n))
        row.name:SetWidth(math.max(1,width-row.amount:GetStringWidth()-34))
        row.name:SetText(names[i].key)
    end
    for i,row in ipairs(p.rows) do
        row.name:SetShown(i<=rows)
        row.amount:SetShown(i<=rows)
    end
    p.more:SetShown(more)
    if more then p.more:SetText((#names-rows).." more characters") end
end

local function makePanel(g)
    local p=CreateFrame("Button",nil,g)
    g.panel=p
    p:Hide()
    p:SetPoint("BOTTOMRIGHT",g,"TOPRIGHT",0,1)
    p:SetFrameLevel(g:GetFrameLevel()+105)
    p:SetClampedToScreen(true)
    p.rows={}
    S.Box(p,S.menuEdge,S.menu)
    local title=NS.Label(p,"GameFontHighlight","LEFT",S.accent)
    title:SetPoint("TOPLEFT",p,"TOPLEFT",11,-9)
    title:SetText("Total")
    p.total=NS.Label(p,"GameFontHighlight","RIGHT")
    p.total:SetPoint("TOPRIGHT",p,"TOPRIGHT",-11,-9)
    local edge=p:CreateTexture(nil,"ARTWORK")
    edge:SetPoint("TOPLEFT",p,"TOPLEFT",6,-29)
    edge:SetPoint("TOPRIGHT",p,"TOPRIGHT",-6,-29)
    edge:SetHeight(1)
    S.Color(edge,S.rgb("303539"))
    p.more=NS.Label(p,"GameFontHighlightSmall","LEFT",S.muted)
    p.more:SetPoint("BOTTOMLEFT",p,"BOTTOMLEFT",11,10)
    p:SetScript("OnClick",function(self) self:Hide() end)
    p:SetScript("OnEvent",function(self)
        if not self:IsMouseOver() and not g:IsMouseOver() then self:Hide() end
    end)
    p:SetScript("OnShow",function(self)
        local ok,result=pcall(self.RegisterEvent,self,"GLOBAL_MOUSE_DOWN")
        self.tracking=ok and result~=false
    end)
    p:SetScript("OnHide",function(self)
        if self.tracking then self:UnregisterEvent("GLOBAL_MOUSE_DOWN") end
    end)
end

local restockEdge,restockBase,restockHighlight=S.rgb("345d51"),S.rgb("0d211d"),S.rgb("184136")
local function styleRestock(r)
    if r.over or r.active then
        S.Tint(r.edge,1)
        S.Color(r.bg,restockHighlight)
    else
        S.Color(r.edge,restockEdge)
        S.Color(r.bg,restockBase)
    end
end

function NS.MakeFooter(view)
    local g=CreateFrame("Button",nil,view)
    view.gold=g
    g:SetPoint("BOTTOMRIGHT",view,"BOTTOMRIGHT",view.host and -5 or 0,view.host and 1 or 6)
    g:SetHeight(view.host and 23 or 25)
    g:EnableMouse(true)
    g.text=NS.Label(g,"GameFontHighlightSmall","RIGHT",S.text)
    S.Font(g.text,view.host and 12 or 13)
    g.text:SetPoint("RIGHT")
    makePanel(g)
    g:SetScript("OnEnter",moneyTip)
    g:SetScript("OnLeave",closeTip)
    g:SetScript("OnHide",function(self) closeTip(self); self.panel:Hide() end)
    g:SetScript("OnClick",function(self)
        closeTip(self)
        if self.panel:IsShown() then self.panel:Hide(); return end
        if view.window then NS.HideMenus(view.window) end
        refreshPanel(self)
        self.panel:Show()
    end)
    local r=NS.Control(view,"",function()
        if not view.search or InCombatLockdown() then return end
        if not view.activeLayout and not NS.WantsMissing(view.search:GetText()) then
            if view.window then view.window.tools.restore:Click() end
            return
        end
        if NS.WantsMissing(view.search:GetText()) then
            view.category=view.lastCategory or "All"
            view.search:SetText(view.beforeMissing or "")
            view.lastCategory,view.beforeMissing=nil,nil
        else
            view.lastCategory,view.beforeMissing=view.category,view.search:GetText()
            if view.category~="Keys" then view.category="All" end
            view.search:SetText("missing")
        end
        view.search:ClearFocus()
        NS.Rebuild(view,true)
    end)
    view.restock=r
    r:SetPoint("BOTTOMLEFT",view,"BOTTOMLEFT",view.host and 2 or 0,view.host and 1 or 6)
    r:SetSize(view.host and 96 or S.side,view.host and 23 or 25)
    r.edge,r.bg=S.Box(r,restockEdge,restockBase)
    local pad=view.host and 6 or 11
    r.text:ClearAllPoints()
    r.text:SetPoint("LEFT",r,"LEFT",pad,0)
    r.text:SetJustifyH("LEFT")
    r.text:SetText("Restock")
    r.text:SetTextColor(unpack(S.accent))
    r.amount=NS.Label(r,"GameFontHighlightSmall","RIGHT",S.missing)
    r.amount:SetPoint("RIGHT",r,"RIGHT",-pad,0)
    S.Font(r.text,view.host and 12 or 13)
    S.Font(r.amount,view.host and 12 or 13)
    r:HookScript("OnEnter",function(self)
        self.over=true
        styleRestock(self)
        GameTooltip:SetOwner(self,"ANCHOR_TOP")
        GameTooltip:AddLine(view.activeLayout or "Restock",unpack(S.accent))
        if not view.activeLayout then
            GameTooltip:AddLine("Save or select a layout in LakoBagRestore to track shortages.",unpack(S.text))
            GameTooltip:Show()
            return
        end
        GameTooltip:AddLine("Targets count the backpack and four regular bags.",unpack(S.text))
        GameTooltip:AddLine(NS.WantsMissing(view.query) and "Return to the list." or
            "Show shortages, including items with zero in your bags.",unpack(S.muted))
        GameTooltip:Show()
    end)
    local function leave(self)
        self.over=false
        styleRestock(self)
        closeTip(self)
    end
    r:HookScript("OnLeave",leave)
    r:HookScript("OnHide",leave)
end
function NS.RefreshFooter(view)
    local width=view:GetWidth()
    local g,r=view.gold,view.restock
    g.text:SetText(coins(goldFor(view.owner)))
    local goldWidth=math.max(25,g.text:GetStringWidth()+4)
    local showRestock=not view.readOnly and (view.activeLayout or not view.host) and view.search and view:GetHeight()>=145
    r:SetShown(not not showRestock)
    r.amount:SetText(view.activeLayout and tostring(view.shortages or 0) or "—")
    r.active=NS.WantsMissing(view.query)
    styleRestock(r)
    local left=S.side+10
    if view.host then
        left=showRestock and 104 or (view:GetHeight()<145 and view.left+6 or 6)
    end
    local showGold=width>=goldWidth+left+5
    g:SetShown(showGold)
    g:SetWidth(goldWidth)
    if g.panel:IsShown() then refreshPanel(g) end
    local right=showGold and goldWidth+14 or 5
    local enough=width-left-right>=view.count:GetStringWidth()+4
    local center=(view.host and 25 or S.footer)/2
    view.count:SetShown(enough)
    view.count:ClearAllPoints()
    view.count:SetJustifyH("LEFT")
    view.count:SetPoint("LEFT",view,"BOTTOMLEFT",left,center)
    if enough then left=left+view.count:GetStringWidth()+12 end
    view.note:ClearAllPoints()
    view.note:SetPoint("LEFT",view,"BOTTOMLEFT",left,center)
    view.note:SetWidth(math.max(1,width-left-right))
    view.note:SetShown(width-left-right>50)
end

function NS.DetailsTooltip(entry,view)
    if not GameTooltip:IsShown() then return end
    if entry.protected then GameTooltip:AddLine("Protected from sale in LakoList",unpack(S.gold)) end
    if entry.setNames then GameTooltip:AddLine("Gear sets  "..table.concat(entry.setNames,", "),.87,.91,.95,true) end
    if entry.layoutNames then GameTooltip:AddLine("Layouts  "..table.concat(entry.layoutNames,", "),.87,.91,.95,true) end
    if entry.target then
        GameTooltip:AddDoubleLine(view.activeLayout or "Saved target",("%d / %d"):format(entry.carried,entry.target),unpack(S.accent))
        if entry.shortage>0 then GameTooltip:AddLine("Missing  "..entry.shortage,1,.61,.27) end
    end
    if entry.item.absent then GameTooltip:AddLine("No stack in your bags",unpack(S.muted)) end
    GameTooltip:Show()
end

local function timeLeft(sec)
    sec=math.ceil(sec)
    if sec>=3600 then return ("%dh %02dm"):format(math.floor(sec/3600),math.floor(sec/60)%60) end
    if sec>=600 then return math.ceil(sec/60).."m" end
    if sec>=60 then return ("%d:%02d"):format(math.floor(sec/60),sec%60) end
    return sec.."s"
end

-- Only read cooldowns on a draw or the game's cooldown event. Between
-- events, advance the text on visible rows without scanning any bags.
function NS.StartCooldown(row,item)
    row.untilTime=nil
    if not item.cached and C_Container.GetContainerItemCooldown then
        local start,duration,enabled=C_Container.GetContainerItemCooldown(item.bag,item.slot)
        if start and duration and duration>1.5 and enabled~=0 and start+duration>GetTime() then
            row.untilTime=start+duration
        end
    end
    row.timer:SetShown(row.untilTime~=nil)
    if row.untilTime then row.timer:SetText(timeLeft(row.untilTime-GetTime())) end
end
function NS.TickCooldowns(view)
    local now=GetTime()
    for row in pairs(view.active) do
        if row.untilTime then
            if row.untilTime>now then row.timer:SetText(timeLeft(row.untilTime-now))
            else row.untilTime=nil; row.timer:Hide() end
        end
    end
end
