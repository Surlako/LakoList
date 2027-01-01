local _, NS = ...

-- Gear sets are only for explicit searches. Use the item-ID list because
-- unpacking equipment locations can crash some Forever clients.
local function addName(names,name)
    if type(name)~="string" or name=="" then return end
    for _,other in ipairs(names) do if name==other then return end end
    names[#names+1]=name
end

local function query(fn,...)
    if type(fn)~="function" then return end
    local ok,result=pcall(fn,...)
    if ok then return result end
end

local function nativeSets()
    local api,byID=C_EquipmentSet,{}
    if not api or not api.GetEquipmentSetIDs or not api.GetItemIDs then return byID end
    local sets=query(api.GetEquipmentSetIDs)
    if type(sets)~="table" then return byID end
    for _,id in pairs(sets) do
        local name=query(api.GetEquipmentSetInfo,id) or ("Set "..id)
        local ignored=query(api.GetIgnoredSlots,id)
        local ids=query(api.GetItemIDs,id)
        if type(ids)=="table" then
            for slot,itemID in pairs(ids) do
                if type(itemID)=="number" and itemID>0 and not (type(ignored)=="table" and ignored[slot]) then
                    byID[itemID]=byID[itemID] or {}
                    addName(byID[itemID],name)
                end
            end
        end
    end
    return byID
end

local function addBagSets(names,info)
    if type(info)~="table" then return end
    for _,set in pairs(info) do addName(names,type(set)=="table" and set.name or set) end
end

-- Baganator publishes associated sets on its live item buttons. Also read
-- optional providers directly when using the standalone list.
function NS.MarkGearSets(items)
    local byID=nativeSets()
    local eq=type(EqManager)=="table" and EqManager.Bags
    local rack=type(ItemRack)=="table" and type(ItemRackUser)=="table" and ItemRackUser.Sets
    for _,item in ipairs(items) do
        item.inSet,item.setNames=false,nil
        if not item.cached and not item.absent then
            local names={}
            if byID[item.id] then
                for _,name in ipairs(byID[item.id]) do addName(names,name) end
            end
            local bgr=item.source and item.source.BGR
            if bgr and item.id==bgr.itemID then addBagSets(names,bgr.setInfo) end
            local original=item.itemType or item.autoCategory or item.category
            if item.link and (original=="Gear" or original=="Junk") then
                if type(eq)=="table" then addBagSets(names,query(eq.GetSetsForItem,eq,item.link)) end
                local ref=type(rack)=="table" and query(ItemRack.GetIRString,item.link)
                if ref then
                    for name,set in pairs(rack) do
                        if type(name)=="string" and name:sub(1,1)~="~" and type(set)=="table" and type(set.equip)=="table" then
                            for _,value in pairs(set.equip) do
                                if value==ref then addName(names,name); break end
                            end
                        end
                    end
                end
            end
            if #names>0 then
                table.sort(names)
                item.inSet,item.setNames=true,names
            end
        end
    end
end

local function changed(a,b)
    return not a or not b or a.id~=b.id or a.bag~=b.bag or a.slot~=b.slot or
        a.link~=b.link or a.count~=b.count or a.bound~=b.bound
end

-- The list may not have processed a new layout or bag update yet.
-- Revalidate every physical target at the merchant, before the native click.
local function verify(row,button)
    local entry=row.entry
    if not entry or row.view.readOnly or entry.item.cached or entry.item.absent or not button:IsVisible() then return end
    local item=entry.item
    if entry.inLayout or item.inLayout then return "protected" end
    if row.saleGUID and row.saleGUID~=NS.LiveItemGUID(item.bag,item.slot) then return end
    local items=NS.Scan(nil,"")
    NS.MarkLayoutItems(items)
    local target
    for _,candidate in ipairs(items) do
        if candidate.bag==item.bag and candidate.slot==item.slot then target=candidate; break end
    end
    if changed(item,target) or target.locked or not target.link then return end
    if target.inLayout then return "protected" end
    -- A merged stack may have a protected member outside the current filter.
    if (target.maxStack or 1)>1 then
        for _,other in ipairs(items) do
            if other.id==target.id and other.name==target.name and other.layoutKey==target.layoutKey and
                (not other.bound)==(not target.bound) and other.inLayout then
                return "protected"
            end
        end
    end
    return "safe"
end

local merchant=false
local live=setmetatable({},{__mode="k"})
local function atVendor()
    return merchant or (MerchantFrame and MerchantFrame:IsShown())
end
local function warn(status)
    if not UIErrorsFrame then return end
    local message=status=="protected" and "LakoList  •  Protected by a saved LakoBagRestore layout."
        or "LakoList  •  The item changed or could not be verified. Try again."
    UIErrorsFrame:AddMessage(message,1,.82,.32)
end

-- Use a separate input surface at merchants. Never replace or hook secure
-- click handlers or global container functions. The native item button still
-- supplies tooltips and performs permitted clicks with its normal semantics.
local function makeGuard(button,row)
    local guard=CreateFrame("Button",nil,row)
    guard:Hide()
    guard:SetAllPoints(row)
    guard:RegisterForClicks("LeftButtonUp","RightButtonUp")
    guard:RegisterForDrag("LeftButton")
    guard:EnableMouseWheel(true)
    local function relay(event,...)
        local script=button:GetScript(event)
        if script then script(button,...) end
    end
    guard:SetScript("OnEnter",function(self)
        self.over=true
        relay("OnEnter")
    end)
    local function leave(self)
        if self.over then self.over=nil; relay("OnLeave") end
    end
    guard:SetScript("OnLeave",leave)
    guard:SetScript("OnHide",function(self)
        self.down=nil
        leave(self)
    end)
    guard:SetScript("OnMouseWheel",function(_,delta) relay("OnMouseWheel",delta) end)
    guard:SetScript("OnMouseDown",function(self)
        self.down=row.entry and {item=row.entry.item,guid=row.saleGUID}
    end)
    local function click(self,key)
        local pressed=self.down
        self.down=nil
        if not atVendor() or not self:IsVisible() or InCombatLockdown() or not row.entry then return end
        if pressed and (changed(pressed.item,row.entry.item) or pressed.guid~=row.saleGUID) then
            warn()
            return
        end
        local ok,status=pcall(verify,row,button)
        if ok and status=="safe" then
            button:Click(key)
        elseif ok and status=="protected" and key=="LeftButton" and IsModifiedClick
            and (IsModifiedClick("CHATLINK") or IsModifiedClick("DRESSUP")) and HandleModifiedItemClick then
            HandleModifiedItemClick(row.entry.item.link)
        else warn(status) end
    end
    guard:SetScript("OnClick",click)
    guard:SetScript("OnDragStart",function(self) click(self,"LeftButton") end)
    guard:SetScript("OnReceiveDrag",function(self) click(self,"LeftButton") end)
    row.saleGuard=guard
    return guard
end

function NS.ProtectButton(button,row)
    live[row]=button
end

local function setVendor(row,button,entry,open)
    local guard=row.saleGuard
    if not open or not entry or entry.item.cached or entry.item.absent or row.view.readOnly or not entry.item.link then
        if guard then guard:Hide() end
        return
    end
    guard=guard or makeGuard(button,row)
    guard:SetFrameLevel(button:GetFrameLevel()+3)
    guard:SetHitRectInsets(0,row.categoryInset or 0,0,0)
    guard:Show()
end

function NS.RefreshProtection(row,entry)
    local button=live[row]
    if not button then return end
    local item=entry and entry.item
    if item and not item.cached and not item.absent then
        item.guid=item.guid or NS.LiveItemGUID(item.bag,item.slot)
        row.saleGUID=item.guid
    else row.saleGUID=nil end
    setVendor(row,button,entry,atVendor())
end

local events=CreateFrame("Frame")
events:RegisterEvent("MERCHANT_SHOW")
events:RegisterEvent("MERCHANT_CLOSED")
events:SetScript("OnEvent",function(_,event)
    merchant=event=="MERCHANT_SHOW"
    for row,button in pairs(live) do
        setVendor(row,button,row.entry,merchant and button:IsVisible())
    end
end)
