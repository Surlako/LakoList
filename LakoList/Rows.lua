local _, NS = ...

-- Sort the display only. Each row keeps the first matching live item as its
-- click target. Never substitute the displayed total for its actual count.
local function displayKey(stack)
    local original=stack.autoCategory or stack.category
    if stack.maxStack and stack.maxStack > 1 then
        return tostring(stack.id) .. "/" .. stack.name
            .. (stack.bound and ":bound" or ":loose")
            .. (original=="Junk" and ":poor" or original=="Keys" and ":key" or "")
            .. (stack.layoutKey or "") .. (stack.absent and ":absent" or "")
    end
end

function NS.Rows(stacks)
    local result, groups = {}, {}
    for i, stack in ipairs(stacks) do
        local group = displayKey(stack)
        local entry = group and groups[group]
        if entry then
            entry.count = entry.count + stack.count
            entry.stacks=entry.stacks or {entry.item}
            entry.stacks[#entry.stacks+1]=stack
        else
            entry = {item=stack, ordinal=i, count=stack.count, by=string.lower(stack.name), group=group}
            result[#result + 1] = entry
            if group then groups[group] = entry end
        end
        if stack.inLayout then entry.inLayout=true; entry.layoutNames=stack.layoutNames end
        if stack.inSet then entry.inSet=true; entry.setNames=stack.setNames end
        if stack.target then
            entry.target,entry.carried,entry.shortage=stack.target,stack.carried,stack.shortage
        end
        if stack.marker then
            entry.markers=entry.markers or {}
            entry.markers[#entry.markers+1]=stack.marker
            entry.newest=math.max(entry.newest or 0,stack.marker.serial)
        end
    end
    for _,entry in ipairs(result) do
        entry.protected=not entry.item.cached and not entry.item.absent and entry.inLayout or false
        -- New grey items and layout items get their turn at the top first.
        -- Unmarked items in a bank always follow the original A-Z, Junk order.
        if entry.newest then entry.section=1
        elseif entry.item.category=="Junk" then entry.section=4
        elseif entry.inLayout then entry.section=3
        else entry.section=2 end
    end
    table.sort(result, function(a,b)
        if a.section~=b.section then return a.section<b.section end
        if a.newest~=b.newest then return a.newest>b.newest end
        if a.by == b.by then return a.ordinal < b.ordinal end
        return a.by < b.by
    end)
    return result
end

NS.CategoryNames = {"All", "Reagents", "Keys", "Junk"}

-- Restock and its count use the same exclusions as the list itself.
function NS.CategoryScope(category)
    if category=="Reagents" or category=="Keys" then return category end
    return "All"
end

-- Keep item types for search and equipment lookups. Old manual assignments
-- to retired tabs belong in All without rewriting the player's saved data.
local retired={Gear=true,Consumables=true,Misc=true}
local assignable={}
for _,name in ipairs(NS.CategoryNames) do assignable[name]=true end
function NS.ApplyCategory(item)
    item.itemType=item.category
    local auto=retired[item.itemType] and "All" or item.itemType
    item.autoCategory,item.category=auto,auto
    local saved=NS.db and NS.db.categoryOverrides
    local choice=saved and saved[item.id]
    if retired[choice] then choice="All" end
    if auto~="Keys" and assignable[choice] then
        item.category=choice
        item.manualCategory=choice
    end
end

function NS.SetCategory(item,choice)
    if InCombatLockdown() or item.autoCategory=="Keys" or not item.id then return end
    if choice=="Automatic" then choice=nil
    elseif not assignable[choice] then return end
    NS.db.categoryOverrides[item.id]=choice
    NS.QueueRefresh()
end

-- Apply exclusions after search and manual assignments, even for fresh loot.
function NS.ByCategory(rows)
    local sets = {}
    for _, name in ipairs(NS.CategoryNames) do sets[name] = {} end
    for _, entry in ipairs(rows) do
        local list = sets[entry.item.category] or sets.All
        list[#list+1] = entry
        if list==sets.Junk then sets.All[#sets.All+1] = entry end
    end
    return sets
end
