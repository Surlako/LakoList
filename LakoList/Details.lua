local _, NS=...
local S,api=NS.Style,Syndicator.API
local function coins(n)
    if not n then return "—" end
    n=math.max(0,math.floor(n))
    if GetMoneyString then return GetMoneyString(n,true) end
    return ("%dg %02ds %02dc"):format(math.floor(n/10000),math.floor(n/100)%100,n%100)
end
local function goldFor(key)
    if not key or key==api.GetCurrentCharacter() then return GetMoney() end
    if api.IsReady and not api.IsReady() then return end
    local data=api.GetCharacter(key)
    local d=data and data.details
    if not data or (d and (d.hidden or (d.show and d.show.gold==false))) then return end
    if type(data.money)=="number" then return data.money end
end
local function moneyTip(self)
    GameTooltip:SetOwner(self,"ANCHOR_TOP")
    GameTooltip:AddLine("Character gold",unpack(S.text))
    local current=api.GetCurrentCharacter()
    local total=GetMoney()
    GameTooltip:AddDoubleLine(current or UnitName("player"),coins(total),unpack(S.accent))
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
    table.sort(names,function(a,b) return a.n>b.n end)
    for i=1,math.min(#names,15) do
        local row=names[i]
        GameTooltip:AddDoubleLine(row.key,coins(row.n),unpack(S.muted))
    end
    if #names>15 then GameTooltip:AddLine((#names-15).." more characters") end
    GameTooltip:AddLine(" ")
    GameTooltip:AddDoubleLine("Account total",coins(total),unpack(S.gold))
    if #names>0 then GameTooltip:AddLine("Other characters use Syndicator's last scan.",unpack(S.muted)) end
    GameTooltip:Show()
end
local function closeTip(self)
    if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
end

function NS.MakeFooter(view)
    local g=CreateFrame("Frame",nil,view)
    view.gold=g
    g:SetPoint("BOTTOMRIGHT",view,"BOTTOMRIGHT",-5,1)
    g:SetHeight(23)
    g:EnableMouse(true)
    g.text=NS.Label(g,"GameFontHighlightSmall","RIGHT",S.text)
    g.text:SetPoint("RIGHT")
    g:SetScript("OnEnter",moneyTip)
    g:SetScript("OnLeave",closeTip)
    g:SetScript("OnHide",closeTip)
    local r=NS.Control(view,"",function()
        if not view.search or InCombatLockdown() then return end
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
    r:SetPoint("BOTTOMLEFT",view,"BOTTOMLEFT",2,1)
    r:SetSize(91,22)
    r.text:SetTextColor(unpack(S.accent))
    r:HookScript("OnEnter",function(self)
        GameTooltip:SetOwner(self,"ANCHOR_TOP")
        GameTooltip:AddLine(view.activeLayout or "Restock",unpack(S.accent))
        GameTooltip:AddLine("Targets count the backpack and four regular bags.",unpack(S.text))
        GameTooltip:AddLine(NS.WantsMissing(view.query) and "Return to the list." or
            "Show shortages, including items with zero in your bags.",unpack(S.muted))
        GameTooltip:Show()
    end)
    r:HookScript("OnLeave",closeTip)
    r:HookScript("OnHide",closeTip)
end
function NS.RefreshFooter(view)
    local width=view:GetWidth()
    local g,r=view.gold,view.restock
    g.text:SetText(coins(goldFor(view.owner)))
    local goldWidth=math.max(25,g.text:GetStringWidth()+4)
    local enough=width>=305 and view:GetHeight()>=145
    local showRestock=not view.readOnly and view.activeLayout and view.search and view:GetHeight()>=145
    r:SetShown(not not showRestock)
    r.text:SetText(NS.WantsMissing(view.query) and "Back to list" or ("Restock  "..(view.shortages or 0)))
    local showGold=width>=goldWidth+(showRestock and 120 or 65)
    g:SetShown(showGold)
    g:SetWidth(goldWidth)
    view.count:SetShown(enough)
    local right=(showGold and goldWidth+16 or 5)
    view.count:ClearAllPoints()
    view.count:SetPoint("BOTTOMRIGHT",view,"BOTTOMRIGHT",-right,6)
    local left=(showRestock and 99 or 6)+(view:GetHeight()<145 and view.left or 0)
    view.note:ClearAllPoints()
    view.note:SetPoint("BOTTOMLEFT",view,"BOTTOMLEFT",left,6)
    view.note:SetWidth(math.max(1,width-left-right-(enough and 80 or 0)))
    view.note:SetShown(width-left-right-(enough and 80 or 0)>50)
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
