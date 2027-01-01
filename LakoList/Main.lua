local addon, NS = ...
local engine=CreateFrame("Frame")
local hosts, pending, locked, failed = {},false,false,false
local dockButton, window, bankWindow, overrides, keyButton
local function message(s) print("|cff64e2cfLakoList|r  "..s) end
local function allowed(host)
    if host.isLive ~= true or not host.lastCharacter then return false end
    return host.lastCharacter==Syndicator.API.GetCurrentCharacter() and not locked
        and not InCombatLockdown() and host.ScrollBox:GetWidth()>=185 and host.ScrollBox:GetHeight()>=77
end
local function hideDocked()
    for _,v in pairs(hosts) do v:Hide() end
end
local function drawDocked(host,v)
    if not NS.db.list or failed or not host:IsVisible() or not allowed(host) then
        v:Hide()
        return
    end
    -- If the original grid needed a scrollbar, paint over its gutter as well.
    -- No original frame is hidden or resized, so Grid returns the prior state.
    local gutter=0
    if host.ScrollBar and host.ScrollBar:IsVisible() then
        local right,edge=host.ScrollBox:GetRight(),host:GetRight()
        if right and edge then gutter=math.max(0,edge-right-2) end
    end
    if v.gutter~=gutter then
        v.gutter=gutter
        v:ClearAllPoints()
        if gutter>0 then
            v:SetPoint("TOPLEFT",host.ScrollBox,"TOPLEFT",0,0)
            v:SetPoint("BOTTOMRIGHT",host.ScrollBox,"BOTTOMRIGHT",gutter,0)
        else v:SetAllPoints(host.ScrollBox) end
    end
    v:SetFrameLevel(host.ScrollBox:GetFrameLevel()+80)
    v:Show()
    NS.Rebuild(v,false)
end
local function refresh()
    pending=false
    if not NS.db or InCombatLockdown() then return end
    for host,v in pairs(hosts) do
        if host:IsVisible() then
            local ok,err = pcall(drawDocked,host,v)
            if not ok then
                failed=true
                v:Hide()
                message("Grid restored. "..tostring(err))
            end
            if dockButton then
                dockButton.text:SetText(v:IsVisible() and "Grid" or "List")
                dockButton:SetEnabled(allowed(host) and not failed)
            end
        end
    end
    if window and window:IsVisible() then
        NS.Rebuild(window.list,false)
    end
    if bankWindow and bankWindow:IsVisible() then
        NS.Rebuild(bankWindow.list,false)
    end
end
local function queue()
    if pending or not NS.db then return end
    pending=true
    C_Timer.After(0,refresh)
end
NS.QueueRefresh=queue

local function watchBackpack(view)
    -- Saving a layout need not change any physical slot. Only compare the
    -- snapshot references while a live list is on screen.
    local elapsed,cooldown=0,0
    view:SetScript("OnUpdate",function(self,delta)
        cooldown=cooldown+delta
        if cooldown>=.2 then cooldown=0; NS.TickCooldowns(self) end
        elapsed=elapsed+delta
        if elapsed<.4 then return end
        elapsed=0
        if not self.readOnly and not InCombatLockdown() and self.layoutRevision~=NS.LayoutRevision() then
            queue()
        end
    end)
end

local function closedBackpack(view)
    if InCombatLockdown() then return end
    view.latest=0
    if window and window.list~=view and window:IsVisible() and not window.list.readOnly then return end
    for _,other in pairs(hosts) do
        if other~=view and other:IsVisible() then return end
    end
    NS.ClearSeenLoot(false)
end

local function attach(details)
    NS.AttachDockTools(details)
    if details.regionType~="ButtonFrame" then return end
    local backpack=false
    for _,tag in ipairs(details.tags or {}) do if tag=="backpack" then backpack=true end end
    local host=details.region
    if not backpack or hosts[host] or not (host.ScrollBox and host.SearchWidget) then return end
    local view=NS.NewList(host,host)
    hosts[host]=view
    watchBackpack(view)
    view:SetAllPoints(host.ScrollBox)
    view.search=host.SearchWidget.SearchBox
    host:HookScript("OnShow",queue)
    host:HookScript("OnHide",function()
        view:Hide()
        view.hovered=nil
        closedBackpack(view)
    end)
    host.ScrollBox:HookScript("OnSizeChanged",queue)
    if view.search then view.search:HookScript("OnTextChanged",queue) end
    if host.UpdateForCharacter then
        hooksecurefunc(host,"UpdateForCharacter",function(_,character,isLive)
            if not isLive or character~=Syndicator.API.GetCurrentCharacter() then view:Hide() end
            queue()
        end)
    end
    queue()
end

local function setMode(list)
    if InCombatLockdown() then return end
    NS.db.list=list
    failed=false
    if not list then hideDocked() end
    refresh()
end

local function integrate()
    local api=Baganator and Baganator.API
    local skins=api and api.Skins
    if not (skins and skins.GetAllFrames and skins.RegisterListener and api.RegisterRegion) then return end
    local staging=CreateFrame("Frame",nil,UIParent)
    staging:Hide()
    dockButton=NS.Control(staging,"List",function()
        setMode(not NS.db.list)
    end)
    dockButton:SetSize(39,18)
    dockButton.text:SetTextColor(unpack(NS.Style.accent))
    dockButton:Show()
    api.RegisterRegion("LakoList","lakolist","backpack","bottom_left",dockButton)
    skins.RegisterListener(attach)
    local frames=skins.GetAllFrames()
    for i=1,#frames do attach(frames[i]) end
    local registry=Baganator.CallbackRegistry
    if registry then
        local function listen(event,fn)
            -- Skip events missing on older Baganator releases.
            pcall(registry.RegisterCallback,registry,event,fn,engine)
        end
        for _,event in ipairs({"ViewComplete","SearchMonitorComplete","BackpackFrameChanged","ItemLockUpdate"}) do
            listen(event,queue)
        end
        listen("LockItemsModeStart",function() locked=true; hideDocked(); queue() end)
        listen("LockItemsModeFinish",function() locked=false; queue() end)
        listen("CharacterSelect",function(_,key)
            if key~=Syndicator.API.GetCurrentCharacter() then hideDocked() end
            queue()
        end)
    end
    if api.RequestLayoutUpdate then api.RequestLayoutUpdate() end
end

-- Standalone mode. No Baganator globals, profiles or saved key bindings are
-- edited. Both modes use the same search and compact list.
local toggleBank
local function defaultPosition(f)
    f:ClearAllPoints()
    f:SetPoint("CENTER",UIParent,"CENTER",f.isBank and -288 or 288,20)
end
local function createWindow(isBank)
    local frameName=isBank and "LakoListBank" or "LakoListInventory"
    local xKey,yKey="x","y"
    if isBank then xKey,yKey="bankX","bankY" end
    local f=CreateFrame("Frame",frameName,UIParent)
    f.isBank=isBank
    f:SetToplevel(true)
    f:Hide()
    local S=NS.Style
    f:SetSize(S.width,S.height)
    f:SetFrameStrata("HIGH")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    if NS.db[xKey] and NS.db[yKey] then
        f:SetPoint("CENTER",UIParent,"BOTTOMLEFT",NS.db[xKey],NS.db[yKey])
    else defaultPosition(f) end
    f:SetScript("OnDragStart",function(self) self:StartMoving() end)
    f:SetScript("OnDragStop",function(self)
        self:StopMovingOrSizing()
        NS.db[xKey],NS.db[yKey]=self:GetCenter()
    end)
    table.insert(UISpecialFrames,frameName)
    f.title=NS.Label(f,"GameFontNormal","CENTER")
    S.Font(f.title,14,true)
    local usage=NS.Label(f,"GameFontHighlightSmall","RIGHT",S.muted)
    usage:SetPoint("RIGHT",f,"TOPRIGHT",-42,-S.headerHeight/2)
    local close=S.Close(f,function() f:Hide() end)
    close:SetPoint("RIGHT",f,"TOPRIGHT",-7,-S.headerHeight/2)
    close:SetSize(28,S.headerHeight)
    f.close=close
    local search=CreateFrame("EditBox",nil,f)
    search:SetPoint("TOPLEFT",f,"TOPLEFT",S.inset,-S.headerHeight-7)
    search:SetSize(S.listWidth,24)
    search:SetAutoFocus(false)
    search:SetFontObject(GameFontHighlight)
    S.Font(search,13)
    search:SetTextColor(.96,.965,.97)
    search:SetTextInsets(34,30,0,0)
    search:SetMaxLetters(120)
    local edge=S.Box(search,S.edge,S.header)
    search:HookScript("OnEditFocusGained",function() S.Tint(edge) end)
    search:HookScript("OnEditFocusLost",function() S.Color(edge,S.edge) end)
    S.Attach(search,"EditBox")
    -- Keep the magnifier when the EditBox skin clears the field's own art.
    local decoration=CreateFrame("Frame",nil,search)
    decoration:SetAllPoints(search)
    search.glass=S.Icon(decoration,"search",16,S.muted)
    search.glass:SetPoint("LEFT",search,"LEFT",10,0)
    local placeholder=NS.Label(search,"GameFontHighlight","LEFT",S.rgb("90999e"))
    placeholder:SetText(isBank and "Search bank    ·    rare, boe, potion, ilvl>=50" or "Search bags    ·    rare, boe, potion, missing, ilvl>=50")
    search:HookScript("OnEnter",function(self)
        GameTooltip:SetOwner(self,"ANCHOR_TOP")
        GameTooltip:AddLine("Search by name or combine filters",unpack(NS.Style.accent))
        GameTooltip:AddLine("rare boe     •     potion     •     food     •     gear ilvl>=50",1,1,1)
        if not isBank then GameTooltip:AddLine("new     •     protected     •     set     •     layout     •     missing",1,1,1) end
        GameTooltip:Show()
    end)
    search:HookScript("OnLeave",function(self) if GameTooltip:IsOwned(self) then GameTooltip:Hide() end end)
    placeholder:SetPoint("LEFT",search,"LEFT",34,0)
    local reset=S.Close(f,function() search:SetText(""); search:ClearFocus() end)
    reset:SetPoint("RIGHT",search,"RIGHT",-1,0)
    reset:SetSize(24,24)
    reset:SetFrameLevel(search:GetFrameLevel()+2)
    reset:Hide()
    search.clearButton=reset
    search.placeholderText=placeholder
    search:SetScript("OnTextChanged",function(self)
        placeholder:SetShown(self:GetText()=="")
        reset:SetShown(self:GetText()~="")
        queue()
    end)
    search:SetScript("OnEscapePressed",function(self) self:SetText(""); self:ClearFocus() end)
    search:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)
    f.list=NS.NewList(f)
    f.list:SetSize(S.listWidth,S.listHeight)
    f.list.usage=usage
    f.list:SetPoint("TOPLEFT",f,"TOPLEFT",S.inset,-S.listTop)
    f.list.search=search
    f.list.window=f
    f.list.bank=isBank
    if not isBank then watchBackpack(f.list) end
    NS.MakeToolbar(f,toggleBank)
    f.list:Show()
    f:SetScript("OnShow",function()
        NS.Rebuild(f.list,false)
        if isBank and window then window.tools.bank.selected:Show() end
    end)
    f:SetScript("OnHide",function()
        NS.HideMenus(f)
        search:ClearFocus()
        f.list.hovered=nil
        if not isBank then closedBackpack(f.list) end
        if isBank and window then window.tools.bank.selected:Hide() end
    end)
    S.Window(f)
    if isBank then NS.bankWindow=f else NS.window=f end
    return f
end

toggleBank=function(owner)
    if InCombatLockdown() then return end
    local current=Syndicator.API.GetCurrentCharacter()
    owner=owner or current
    if not bankWindow then bankWindow=createWindow(true) end
    local view=bankWindow.list
    local changed=(view.owner or current)~=owner
    if bankWindow:IsShown() and not changed then bankWindow:Hide(); return end
    if changed then
        NS.HideMenus(bankWindow)
        view.beforeMissing,view.lastCategory=nil,nil
        view.expanded={}
        if owner==current then view.owner=nil else view.owner=owner end
        view.category,view.offset="All",0
        view.search:SetText("")
        view.search:ClearFocus()
    end
    if bankWindow:IsShown() then NS.Rebuild(view,true) else bankWindow:Show() end
    bankWindow:Raise()
end

local function toggleWindow()
    if InCombatLockdown() then return end
    if window and window:IsVisible() then window:Hide(); return end
    if ContainerFrame_AllowedToOpenBags and not ContainerFrame_AllowedToOpenBags() then return end
    if not window then window=createWindow(false) end
    window.tools.bank.selected:SetShown(bankWindow and bankWindow:IsShown() or false)
    window:Show()
    window:Raise()
end

-- Read the underlying binding, ignoring any temporary override (including ours).
-- Respect a player who uses B for an unrelated action.
local bagCommands={"TOGGLEBACKPACK","OPENALLBAGS"}
local function canUseB()
    if GetBindingAction then
        local action=GetBindingAction("B",false)
        if not action or action=="" then return true end
        for _,cmd in ipairs(bagCommands) do if action==cmd then return true end end
    elseif GetBindingKey then
        for _,cmd in ipairs(bagCommands) do
            for _,key in ipairs({GetBindingKey(cmd)}) do if key=="B" then return true end end
        end
    end
    return false
end

local function bagKeyClick()
    if InCombatLockdown() then return end
    -- If a vendor or another shortcut already opened bags, switch on this
    -- press. Don't make the player press B a second time to see the list.
    if not (window and window:IsVisible()) then
        if ContainerFrame_AllowedToOpenBags and not ContainerFrame_AllowedToOpenBags() then return end
        if IsAnyBagOpen and IsAnyBagOpen() and CloseAllBags then CloseAllBags() end
    end
    toggleWindow()
end

local changingKeys=false
local function applyKeys()
    if changingKeys or InCombatLockdown() or not SetOverrideBindingClick or not ClearOverrideBindings then return end
    changingKeys=true
    if not keyButton then
        overrides=CreateFrame("Frame",nil,UIParent)
        keyButton=CreateFrame("Button","LakoListToggleButton",UIParent)
        keyButton:RegisterForClicks("AnyUp")
        keyButton:SetScript("OnClick",bagKeyClick)
    end
    ClearOverrideBindings(overrides)
    -- nil is the B-only default. Preserve both explicit settings from 0.6.0.
    if NS.db.keys~=false and canUseB() then
        SetOverrideBindingClick(overrides,true,"B",keyButton:GetName(),"LeftButton")
    end
    if NS.db.keys==true and GetBindingKey then
        for _,command in ipairs(bagCommands) do
            for _,key in ipairs({GetBindingKey(command)}) do
                if key~="B" then SetOverrideBindingClick(overrides,false,key,keyButton:GetName(),"LeftButton") end
            end
        end
    end
    changingKeys=false
end

local function command(input)
    local cmd=strtrim(input or ""):lower()
    if InCombatLockdown() then message("Available out of combat."); return end
    if cmd=="reset" then
        NS.db.x,NS.db.y=nil,nil
        NS.db.bankX,NS.db.bankY=nil,nil
        if window then defaultPosition(window) end
        if bankWindow then defaultPosition(bankWindow) end
        queue()
    elseif cmd=="keys b" or cmd=="keys on" or cmd=="keys off" then
        NS.db.keys=cmd=="keys on"
        if cmd=="keys b" then NS.db.keys=nil end
        applyKeys()
        if NS.db.keys==false then message("Normal bag keys restored.")
        elseif NS.db.keys then message("Bag keys open LakoList.")
        elseif not canUseB() then message("B already has another action. Bind it to Toggle Backpack to use LakoList.")
        else message("B opens LakoList.") end
    elseif cmd=="window" then toggleWindow()
    elseif cmd=="seen" then NS.ClearSeenLoot(true); queue()
    elseif cmd=="bank" then
        if bankWindow and bankWindow:IsShown() then bankWindow:Hide()
        else toggleBank(window and window:IsVisible() and window.list.owner or nil) end
    elseif cmd=="grid" and dockButton then setMode(false)
    elseif cmd=="list" and dockButton then setMode(true)
    elseif cmd=="status" then
        local n=0
        for _ in pairs(hosts) do n=n+1 end
        message(("0.9.0   %s   %d backpack frames   Syndicator %s"):format(
            dockButton and (NS.db.list and "List" or "Grid") or "Standalone",n,
            Syndicator.API.IsReady() and "ready" or "loading"))
    elseif cmd=="" and dockButton then
        if failed or not next(hosts) then toggleWindow(); return end
        for host,v in pairs(hosts) do
            if host:IsVisible() then setMode(not v:IsVisible()); return end
        end
        setMode(true)
        if Baganator.CallbackRegistry then Baganator.CallbackRegistry:TriggerEvent("BagShow") end
    elseif cmd=="" then toggleWindow()
    else message("/lakolist   /lakolist window   /lakolist bank   /lakolist keys b|on|off   /lakolist seen   /lakolist status   /lakolist reset") end
end

local function init()
    if NS.db then return end
    LakoListDB=type(LakoListDB)=="table" and LakoListDB or {}
    NS.db=LakoListDB
    if NS.db.list==nil then NS.db.list=true end
    NS.Style.Init()
    NS.db.categoryOverrides=type(NS.db.categoryOverrides)=="table" and NS.db.categoryOverrides or {}
    NS.views=hosts
    SLASH_LAKOLIST1="/lakolist"
    SlashCmdList.LAKOLIST=command
    NS.StartLootTracking(queue)
    integrate()
    local registry=Syndicator.CallbackRegistry
    if registry and registry.RegisterCallback then
        for _,event in ipairs({"BagCacheUpdate","Ready","CharacterDeleted"}) do
            pcall(registry.RegisterCallback,registry,event,queue,engine)
        end
    end
end

for _,event in ipairs({"ADDON_LOADED","PLAYER_LOGIN","PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED",
    "BAG_UPDATE_DELAYED","BAG_UPDATE_COOLDOWN","ITEM_LOCK_CHANGED","GET_ITEM_INFO_RECEIVED",
    "PLAYER_EQUIPMENT_CHANGED","UPDATE_BINDINGS","PLAYER_MONEY"}) do engine:RegisterEvent(event) end
for _,event in ipairs({"EQUIPMENT_SETS_CHANGED","EQUIPMENT_SWAP_FINISHED"}) do
    pcall(engine.RegisterEvent,engine,event)
end
engine:SetScript("OnEvent",function(_,event,arg,success)
    if event=="ADDON_LOADED" then
        if arg==addon then init(); engine:UnregisterEvent("ADDON_LOADED") end
        return
    end
    if event=="PLAYER_LOGIN" then init(); applyKeys(); queue(); return end
    if not NS.db then return end
    if event=="PLAYER_REGEN_DISABLED" then
        hideDocked()
        if window then window:Hide() end
        if bankWindow then bankWindow:Hide() end
        if dockButton then dockButton:Disable(); dockButton.text:SetText("List") end
        return
    end
    if InCombatLockdown() then return end
    if event=="PLAYER_REGEN_ENABLED" then NS.Style.Flush(); applyKeys(); queue(); return end
    if event=="UPDATE_BINDINGS" then applyKeys(); return end
    if event=="BAG_UPDATE_COOLDOWN" then
        local function updateTimers(view)
            if view:IsVisible() and not view.readOnly then
                NS.Draw(view)
            end
        end
        if window then updateTimers(window.list) end
        for _,v in pairs(hosts) do updateTimers(v) end
        return
    end
    if event=="GET_ITEM_INFO_RECEIVED" then
        if not success then return end
        if window and window:IsVisible() and window.list.missing and window.list.missing[arg] then queue() end
        if bankWindow and bankWindow:IsVisible() and bankWindow.list.missing and bankWindow.list.missing[arg] then queue() end
        for _,v in pairs(hosts) do
            if v:IsVisible() and v.missing and v.missing[arg] then queue() end
        end
        return
    end
    if (window and window:IsVisible()) or (bankWindow and bankWindow:IsVisible()) then queue(); return end
    for _,v in pairs(hosts) do if v:IsVisible() then queue(); return end end
end)
