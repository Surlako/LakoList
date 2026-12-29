local _, NS = ...

-- Only our supplementary strip is positioned here. Baganator and LakoBagRestore
-- keep ownership of their buttons, callbacks and visibility settings.
local attached = {}
local order = {"bank", "character", "slots", "restore"}
local native = {bank="bank", character="allCharacters", slots="bagSlots"}

local function emit(event)
    local registry = Baganator and Baganator.CallbackRegistry
    if registry and registry.TriggerEvent then registry:TriggerEvent(event) end
end

local function shown(button)
    return button and button:IsShown() and button:GetAlpha() > 0
end

local function place(strip,host,active,owner,count)
    local w,h = count*23-1,22
    strip:SetSize(w,h)
    strip:ClearAllPoints()
    local x,limit = 7,host:GetWidth()
    local anchor
    for _,button in ipairs(active.topLeft or {}) do
        if shown(button) then
            x=x+button:GetWidth()
            anchor=button
        end
    end
    -- Reserve the centered caption and all right-hand controls, including Close.
    local title = (host.TitleContainer and host.TitleContainer.TitleText) or host.TitleText
    local reserved = math.max(110,title and title.GetStringWidth and title:GetStringWidth() or 150)
    local right = limit-34
    for _,button in ipairs(active.topRight or {}) do
        if shown(button) then right=right-button:GetWidth() end
    end
    local room=math.min((limit-reserved)/2,right)
    if x+w+6 <= room then
        strip.backdrop:Hide()
        if anchor then strip:SetPoint("LEFT",anchor,"RIGHT",1,0)
        else strip:SetPoint("TOPLEFT",host,"TOPLEFT",3,-1) end
        return
    end

    -- Tight layouts get a separate strip outside the title bar. Equipped
    -- bags unfold above both the backpack and the Forever bank.
    strip.backdrop:Show()
    local bags=owner and owner.BagSlots
    local gap=shown(bags) and bags:GetHeight() or 0
    local top=host.GetTop and host:GetTop()
    local scale=host:GetEffectiveScale()/UIParent:GetEffectiveScale()
    if not top or (top+gap+h+3)*scale<=UIParent:GetHeight() then
        strip:SetPoint("BOTTOMLEFT",host,"TOPLEFT",1,gap+2)
    elseif host:GetBottom()>h+3 then
        strip:SetPoint("TOPLEFT",host,"BOTTOMLEFT",1,-2)
    elseif host:GetLeft()>w+3 then
        strip:SetPoint("TOPRIGHT",host,"TOPLEFT",-2,0)
    else
        strip:SetPoint("TOPLEFT",host,"TOPRIGHT",2,0)
    end
end

function NS.AttachDockTools(details)
    if details.regionType~="ButtonFrame" then return end
    local host=details.region
    local isBank
    for _,tag in ipairs(details.tags or {}) do
        if tag=="backpack" then isBank=false
        elseif tag=="bank" then isBank=true end
    end
    if isBank==nil or not host or attached[host] then return end
    local manager=host.ButtonsManager
    if not manager or not manager.Arrange then return end
    attached[host]=true
    local strip=CreateFrame("Frame",nil,host)
    strip:Hide()
    strip:SetFrameLevel(math.max(700,host:GetFrameLevel()+5))
    strip.backdrop=strip:CreateTexture(nil,"BACKGROUND")
    strip.backdrop:SetAllPoints(strip)
    strip.backdrop:SetColorTexture(.075,.075,.066,.98)
    local buttons={}
    local actions={
        bank=function()
            if InCombatLockdown() then return end
            if host.ToggleBank then host:ToggleBank() else emit("BankToggle") end
        end,
        character=function()
            if not InCombatLockdown() then emit("CharacterSelectToggle") end
        end,
        slots=function()
            local owner=isBank and host.Character or host
            if not InCombatLockdown() and owner.ToggleBagSlots then owner:ToggleBagSlots() end
        end,
    }

    local pending=false
    local function arrange()
        pending=false
        if InCombatLockdown() or not host:IsVisible() then return end
        local active=manager.active
        if not active then strip:Hide(); return end
        local cache=manager.cache or {}
        local owner=isBank and host.Character or host
        local restore
        -- LBR appends its own unnamed button in a post-hook of Arrange.
        for _,button in ipairs(active.topLeft or {}) do
            if button.tooltipHeader=="LakoBagRestore" and shown(button) then restore=button; break end
        end
        local count=0
        for _,key in ipairs(order) do
            local exists=native[key] and cache[native[key]] or nil
            if key=="restore" then exists=restore end
            local needed=not shown(exists) and not (key=="bank" and isBank)
                and (key~="slots" or owner.ToggleBagSlots)
            local button=buttons[key]
            if needed then
                if not button then
                    button=NS.ToolButton(strip,key,isBank,actions[key])
                    buttons[key]=button
                end
                button:SetSize(22,22)
                button:ClearAllPoints()
                button:SetPoint("TOPLEFT",strip,"TOPLEFT",count*23,0)
                button:Show()
                count=count+1
            elseif button then button:Hide() end
        end
        if count==0 then strip:Hide(); return end
        place(strip,host,active,owner,count)
        strip:Show()
    end
    local function queue()
        if pending or InCombatLockdown() or not host:IsVisible() then return end
        pending=true
        C_Timer.After(0,arrange)
    end
    -- Defer until both Baganator and any third-party post-hooks have finished.
    hooksecurefunc(manager,"Arrange",queue)
    host:HookScript("OnShow",queue)
    host:HookScript("OnHide",function() strip:Hide() end)
    host:HookScript("OnSizeChanged",queue)
    host:HookScript("OnDragStop",queue)
    local owner=isBank and host.Character or host
    if owner.BagSlots then owner.BagSlots:HookScript("OnSizeChanged",queue) end
    strip:RegisterEvent("PLAYER_REGEN_DISABLED")
    strip:RegisterEvent("PLAYER_REGEN_ENABLED")
    strip:SetScript("OnEvent",function(_,event)
        if event=="PLAYER_REGEN_DISABLED" then strip:Hide() else queue() end
    end)
    queue()
end
