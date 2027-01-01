local _, NS = ...
local API = Syndicator.API
local indexes = Syndicator.Constants.AllBagIndexes
local getInfo = C_Item.GetItemInfo or GetItemInfo
local getInstant = C_Item.GetItemInfoInstant or GetItemInfoInstant
local classes = Enum.ItemClass or {}
local poor = (Enum.ItemQuality and Enum.ItemQuality.Poor) or 0
local keyring = Enum.BagIndex.Keyring or KEYRING_CONTAINER or -2
local reagentBag = Enum.BagIndex.ReagentBag or 5

-- Use stable IDs instead of localized names or tooltip text. Where an item
-- can also be used for crafting, its primary use takes precedence.
function NS.CategoryFor(bag, class, sub, equip, crafting, quality)
    if bag == keyring or class == (classes.Key or 13) then return "Keys" end
    if quality == poor then return "Junk" end
    if class == (classes.Weapon or 2) or class == (classes.Armor or 4)
        or (class == (classes.Profession or 19) and equip and equip ~= "") then
        return "Gear"
    end
    if class == (classes.Consumable or 0) or class == (classes.ItemEnhancement or 8)
        or class == (classes.Projectile or 6) or class == (classes.Glyph or 16)
        or (class == (classes.Tradegoods or 7) and sub == 2) then
        return "Consumables"
    end
    if class == (classes.Reagent or 5) or class == (classes.Tradegoods or 7)
        or (class == (classes.Miscellaneous or 15) and sub == 1) or crafting
        or (class == nil and bag == reagentBag) then
        return "Reagents"
    end
    return "Misc"
end

-- Keep Baganator's own search result (including its equipment set and junk
-- plug-ins) for each displayed physical button. Grouped slots without their
-- own button can still be searched via Syndicator.
local function visibleSources(host)
    local map = {}
    local function add(layout)
        if not layout or not layout.buttons or not layout:IsShown() then return end
        for _, b in ipairs(layout.buttons) do
            if b.BGR and b.BGR.itemID and not b.isDummy and b:IsShown() then
                local bag, slot = b:GetParent():GetID(), b:GetID()
                if bag and slot then map[bag .. ":" .. slot] = b end
            end
        end
    end
    if host then
        if host.Container and host.Container.BagLive then
            add(host.Container.BagLive)
            for _, group in ipairs(host.CollapsingBags or {}) do add(group.live) end
        else
            for _, layout in ipairs(host.LiveLayouts or {}) do add(layout) end
        end
    end
    return map
end

function NS.Matches(item, query, skipSource)
    if query == "" then return true end
    local source = item.source
    if not skipSource and source and source.BGR.matchesSearch ~= nil then return source.BGR.matchesSearch end
    local search = Syndicator.Search
    if item.link and search and search.GetBaseInfo and search.CheckItem then
        local details = search.GetBaseInfo(item.data)
        if item.cached then
            details.tooltipGetter = function() return C_TooltipInfo.GetHyperlink(item.link) end
        else
            details.itemLocation = {bagID=item.bag, slotIndex=item.slot}
            details.tooltipGetter = function() return C_TooltipInfo.GetBagItem(item.bag, item.slot) end
        end
        local ok, match = pcall(search.CheckItem, details, query)
        if ok and match ~= nil then return match end
    end
    return string.find(string.lower(item.name), query, 1, true) ~= nil
end

-- Only the player's carried items may create live container buttons.
-- Cached snapshots never use a real bag/slot to fetch tooltips or handle clicks.
function NS.Scan(host, query, owner, bank, category)
    local items, free, capacity, missing = {}, 0, 0, {}
    -- Scan everything for the list. Only physical containers determine
    -- Empty and the used/total display, regardless of search or assignments.
    local reagentOnly = category=="Reagents" and not bank
    local function countSlots(bag,regular)
        if reagentOnly then return bag==reagentBag end
        return regular
    end
    local cached = bank or (owner and owner ~= API.GetCurrentCharacter()) or false
    local sources = not cached and visibleSources(host) or {}
    query = string.lower(query or "")
    local function add(raw,bag,slot)
        local id, link = raw.itemID, raw.hyperlink or raw.itemLink
        local name, cachedLink, q, level, _, _, _, stack, equip, icon, _,
            class, sub, bindType, _, _, crafting = getInfo(link or id)
        link = link or cachedLink
        local quality = raw.quality
        if quality == nil or quality < 0 then quality = q end
        if not name or not link or class == nil or quality == nil or quality < 0 then
            missing[id] = true
        end
        if class == nil and getInstant then
            local _, _, _, loc, instantIcon, instantClass, instantSub = getInstant(id)
            class, sub = instantClass, instantSub
            equip, icon = equip or loc, icon or instantIcon
        end
        name = (link and link:match("%[(.-)%]")) or name or ("Item #" .. id)
        local key = (cached and "snapshot:" or "") .. bag .. ":" .. slot
        local source = sources[key]
        if source and source.BGR.itemID ~= id then source = nil end
        local item = {
            id=id, key=key, link=link, name=name, bag=bag, slot=slot, cached=cached,
            class=class, sub=sub, bindType=bindType,
            -- A legacy bank snapshot can use the current keyring's numeric
            -- id. In the bank only the item's own class identifies a key.
            category=NS.CategoryFor(bank and 0 or bag,class,sub,equip,crafting,quality),
            quality=quality or 1,
            count=raw.stackCount or raw.itemCount or 1, maxStack=stack or 1,
            icon=raw.iconFileID or raw.iconTexture or icon or 134400, locked=raw.isLocked,
            bound=raw.isBound, readable=raw.isReadable, source=source,
        }
        NS.ApplyCategory(item)
        if class==(classes.Weapon or 2) or class==(classes.Armor or 4)
            or (class==(classes.Profession or 19) and equip and equip~="") then
            local detailed=C_Item.GetDetailedItemLevelInfo or GetDetailedItemLevelInfo
            if detailed and link then
                local ok,n=pcall(detailed,link)
                if ok and type(n)=="number" and n>0 then level=n end
            end
            if type(level)=="number" and level>0 then item.itemLevel=level end
        end
        item.data = {itemID=id, itemLink=link, itemCount=item.count,
            quality=item.quality, iconTexture=item.icon, isBound=item.bound,
            hasLoot=raw.hasLoot, bagID=bag, slotID=slot}
        if NS.Matches(item, query) then
            items[#items+1] = item
        end
    end
    if cached then
        local containers = NS.Containers(owner,bank)
        local available = false
        for _, container in ipairs(containers) do
            if container.size > 0 then available = true end
            if countSlots(container.id,container.regular) then
                capacity = capacity + container.size
                free = free + container.size - container.used
            end
            for slot=1,container.size do
                local raw=container.slots[slot]
                if raw and raw.itemID then add(raw,container.id,slot) end
            end
        end
        return items,free,capacity,missing,not available,containers
    end
    for _, bag in ipairs(indexes) do
        local size = API.GetContainerNumSlots(bag) or 0
        local counted = countSlots(bag,bag >= 0 and bag <= 4)
        if counted then capacity = capacity + size end
        for slot=1,size do
            local raw = C_Container.GetContainerItemInfo(bag,slot)
            if raw and raw.itemID then
                add(raw,bag,slot)
            elseif counted and not raw then
                free = free + 1
            end
        end
    end
    if reagentOnly and capacity>0 and C_Container.GetContainerNumFreeSlots then
        local remaining=C_Container.GetContainerNumFreeSlots(reagentBag)
        if remaining and remaining>=0 and remaining<=capacity then free=remaining end
    end
    return items,free,capacity,missing,false
end

-- The native GameTooltip shows Syndicator's normal location breakdown. This
-- independent one-line summary counts only other characters, never guilds.
function NS.AltSummary(item)
    if API.IsReady and not API.IsReady() then return end
    local current = API.GetCurrentCharacter()
    if not current then return end
    local byLink = item.link and API.GetInventoryInfo
    local lookup = byLink or API.GetInventoryInfoByItemID
    if not lookup then return end
    local ok, info = pcall(lookup, byLink and item.link or item.id, false, false)
    if not ok or not info then return end
    local rows, total = {}, 0
    local realm = current:match("^[^-]+%-(.+)$") or ""
    for _, c in ipairs(info.characters or {}) do
        local r = c.realmNormalized or ""
        local label = c.character .. (r ~= "" and "-" .. r or "")
        if label ~= current then
            local n = (c.bags or 0) + (c.bank or 0) + (c.mail or 0) +
                (c.equipped or 0) + (c.auctions or 0) + (c.void or 0)
            if n > 0 then
                rows[#rows+1] = {name=r == realm and c.character or label, n=n}
                total = total + n
            end
        end
    end
    if total == 0 then return end
    table.sort(rows, function(a,b)
        if a.n == b.n then return a.name < b.name end
        return a.n > b.n
    end)
    local names = {}
    for i=1,math.min(2,#rows) do
        names[i] = rows[i].name .. " |cffffffff" .. rows[i].n .. "|r"
    end
    if #rows > 2 then names[#names+1] = (#rows-2) .. " more" end
    return table.concat(names, "    "), total
end
