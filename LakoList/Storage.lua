local _, NS = ...
local api, constants = Syndicator.API, Syndicator.Constants
local ids = Enum.BagIndex
local keyring = ids.Keyring or KEYRING_CONTAINER or -2
local reagent = ids.ReagentBag or 5

local function character(owner)
    if not owner or (api.IsReady and not api.IsReady()) then return end
    local lookup = api.GetCharacter or api.GetByCharacterFullName
    if lookup then return lookup(owner) end
end

function NS.Characters()
    local current = api.GetCurrentCharacter()
    local names = {}
    if api.GetAllCharacters and (not api.IsReady or api.IsReady()) then
        for _, name in ipairs(api.GetAllCharacters() or {}) do
            local data = character(name)
            local details = data and data.details or {}
            local show = details.show
            if name ~= current and data and not details.hidden and (not show or show.inventory ~= false) then
                names[#names + 1] = name
            end
        end
    end
    table.sort(names)
    if current then table.insert(names, 1, current) end
    return names
end

-- Syndicator stores one table per slot, including {} for an empty slot.
-- Leave these tables untouched. Only the container descriptors belong to us.
local function describe(id, slots, name, bag, regular)
    slots = slots or {}
    local used = 0
    for _, item in ipairs(slots) do
        if item.itemID then used = used + 1 end
    end
    return {id=id, slots=slots, name=name, size=#slots, used=used, regular=regular,
        link=bag and bag.itemLink, icon=bag and bag.iconTexture}
end

local function liveBag(info)
    local id = info.id
    local container = C_Container or {}
    local getSize = api.GetContainerNumSlots or container.GetContainerNumSlots
    if getSize then info.size = getSize(id) or info.size end
    if id ~= keyring and container.GetContainerNumFreeSlots then
        local free = container.GetContainerNumFreeSlots(id)
        if free then info.used = math.max(0, info.size - free) end
    elseif info.size > 0 and container.GetContainerItemID then
        info.used = 0
        for slot = 1, info.size do
            if container.GetContainerItemID(id, slot) then info.used = info.used + 1 end
        end
    end
    if id > 0 and id ~= keyring and container.ContainerIDToInventoryID then
        local slot = container.ContainerIDToInventoryID(id)
        if slot and GetInventoryItemLink then info.link = GetInventoryItemLink("player", slot) end
        if slot and GetInventoryItemTexture then info.icon = GetInventoryItemTexture("player", slot) end
    end
end

local function bags(data, live)
    local result = {}
    local contents = data.bags or {}
    local equipped = data.containerInfo and data.containerInfo.bags or {}
    -- The contents array includes the backpack at index 1. The equipped
    -- bag array starts with the first removable bag at index 1 instead.
    for index, id in ipairs(constants.AllBagIndexes) do
        local name = (id == 0 and "Backpack") or (id == keyring and "Keyring")
            or (id == reagent and "Reagent bag") or ("Bag " .. id)
        local info = describe(id, contents[index], name, equipped[id], id >= 0 and id <= 4)
        if live then liveBag(info) end
        result[#result + 1] = info
    end
    return result
end

local function bankBags(data)
    local result = {}
    local equipment = data.containerInfo or {}
    local tabs = data.bankTabs or {}
    local indexes = constants.AllBankIndexes or {}
    -- Never mix tabs and the pre-migration bank. Both can describe the
    -- same inventory until the next visit to a banker.
    local modern = false
    for _, tab in ipairs(tabs) do
        if tab.slots and #tab.slots > 0 then modern = true; break end
    end
    local source = modern and tabs or data.bank or {}
    local equipped = equipment[modern and "characterBank" or "bank"] or {}
    local capacity = 0
    for i, record in ipairs(source) do
        local id = indexes[i] or ids["CharacterBankTab_" .. i]
            or (i == 1 and (ids.Bank or -1) or (NUM_BAG_SLOTS or 4) + i - 1)
        -- Forever reserves characterBank[1] for the built-in bank.
        -- Legacy bank bag metadata has no such placeholder.
        local bag = i > 1 and equipped[modern and i or i - 1] or nil
        local name = i == 1 and "Bank" or ("Bank bag " .. (i - 1))
        if modern and record.name and record.name ~= "" then name = record.name end
        local slots = record
        if modern then slots = record.slots end
        local info = describe(id, slots, name, bag, true)
        if modern then info.icon = info.icon or record.iconTexture end
        result[#result + 1] = info
        capacity = capacity + info.size
    end
    if capacity == 0 then return {} end
    return result
end

function NS.Containers(owner, bank)
    local current = api.GetCurrentCharacter()
    owner = owner or current
    local data = character(owner)
    if not data and (bank or owner ~= current) then return {} end
    if bank then return bankBags(data) end
    return bags(data or {}, owner == current)
end
