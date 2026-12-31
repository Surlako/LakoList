local _, NS = ...

-- Keep a private ledger of the live backpack. A bag update can also be a
-- sort, split, equipment swap or bank withdrawal, so require evidence of loot.
local inventory, tickets, sources, blocked = nil, {}, {}, {}
local serial, quietUntil, lootUntil = 0, 0, 0
local lootOpen, uncertain, refresh
local timeout=3

-- Use the client's translated self-loot messages, including positional
-- arguments. A party member's loot or a roll announcement isn't our loot.
local function formatPattern(fmt)
    if type(fmt)~="string" or fmt=="" then return end
    local text=fmt:gsub("%%%d+%$([sd])","%%%1")
    text=text:gsub("%%s","\001"):gsub("%%d","\002")
    text=text:gsub("([%^%$%(%)%%%.%[%]%*%+%-%?])","%%%1")
    return "^"..text:gsub("\001",".-"):gsub("\002","%%d+").."$"
end
local function ourLoot(message,guid)
    if issecretvalue and (issecretvalue(message) or issecretvalue(guid)) then return end
    if type(message)~="string" then return end
    local id=tonumber(message:match("|Hitem:(%d+)"))
    if not id then return end
    if guid and type(guid)=="string" and guid:match("^Player%-") and UnitGUID and guid~=UnitGUID("player") then return end
    for _,key in ipairs({"LOOT_ITEM_SELF","LOOT_ITEM_SELF_MULTIPLE","LOOT_ITEM_PUSHED_SELF",
            "LOOT_ITEM_PUSHED_SELF_MULTIPLE","LOOT_ITEM_BONUS_ROLL_SELF","LOOT_ITEM_BONUS_ROLL_SELF_MULTIPLE"}) do
        local pattern=formatPattern(_G[key])
        if pattern and message:match(pattern) then return id end
    end
end

local function rememberLootWindow()
    lootOpen=true
    sources={}
    if GetNumLootItems and GetLootSlotLink then
        for slot=1,GetNumLootItems() do
            local link=GetLootSlotLink(slot)
            local id=link and tonumber(link:match("|Hitem:(%d+)"))
            if id then sources[id]=true end
        end
    end
    uncertain=not next(sources)
end

local function nextSerial()
    serial=serial+1
    return serial
end
local function mark(slot,order)
    slot.marker={serial=order}
    slot.waiting=nil
end

local function readBags()
    local data={byID={},bySlot={},byGUID={}}
    for _,bag in ipairs(Syndicator.Constants.AllBagIndexes) do
        for index=1,Syndicator.API.GetContainerNumSlots(bag) or 0 do
            local raw=C_Container.GetContainerItemInfo(bag,index)
            local id=raw and raw.itemID
            if id then
                local group=data.byID[id]
                if not group then group={total=0}; data.byID[id]=group end
                local pos=bag..":"..index
                local guid=NS.LiveItemGUID(bag,index)
                local slot={id=id,bag=bag,index=index,pos=pos,guid=guid,bound=raw.isBound,
                    count=raw.stackCount or 1}
                group.total=group.total+slot.count
                group[#group+1]=slot
                data.bySlot[pos]=slot
                if guid then data.byGUID[guid]=slot end
            end
        end
    end
    return data
end

local function matchPrevious(group,old)
    -- Prefer stable identities, then the same slot. For clients without
    -- GUIDs, pair up the remaining copies of the same item after sorting.
    for _,slot in ipairs(group) do
        local prev=slot.guid and inventory.byGUID[slot.guid] or inventory.bySlot[slot.pos]
        if prev and prev.id==slot.id and not prev.taken and
                (not slot.guid or not prev.guid or prev.guid==slot.guid) then
            prev.taken=true
            slot.previous=prev
        end
    end
    for _,slot in ipairs(group) do
        if not slot.previous then
            for _,prev in ipairs(old) do
                if not prev.taken and prev.bound==slot.bound and (not prev.guid or not slot.guid) then
                    prev.taken=true
                    slot.previous=prev
                    break
                end
            end
        end
    end
end

local function sample(silent)
    local data=readBags()
    if not inventory then inventory=data; return end
    local now=GetTime()
    local permitted=not silent and not next(blocked)
    local looting=lootOpen or now<lootUntil
    for id,ticket in pairs(tickets) do if ticket.expires<now then tickets[id]=nil end end
    local batch
    for id,group in pairs(data.byID) do
        local old=inventory.byID[id]
        if old then matchPrevious(group,old) end
        local gained=group.total-(old and old.total or 0)
        local ticket=tickets[id]
        local confirmed=ticket or (looting and (sources[id] or uncertain))
        local tagged=false
        for _,slot in ipairs(group) do
            local prev=slot.previous
            slot.previous=nil
            if prev then
                slot.marker=prev.marker
                slot.waiting=prev.waiting and prev.waiting>=now and prev.waiting or nil
            end
            local delta=slot.count-(prev and prev.count or 0)
            if permitted and gained>0 and delta>0 then
                local flagged=false
                if not confirmed and now>=quietUntil and C_NewItems and C_NewItems.IsNewItem then
                    local ok,value=pcall(C_NewItems.IsNewItem,slot.bag,slot.index)
                    flagged=ok and value
                end
                if confirmed or flagged then
                    -- Several item types may arrive in one bag update.
                    -- Keep known chat order and alphabetize ties in a batch.
                    if not ticket and not batch then batch=nextSerial() end
                    mark(slot,ticket and ticket.order or batch)
                    tagged=true
                elseif now>=quietUntil then
                    -- The loot message can arrive after BAG_UPDATE_DELAYED.
                    slot.waiting=now+timeout
                end
                gained=gained-delta
            end
        end
        if tagged then tickets[id]=nil end
    end
    inventory=data
end

-- Chat and bag events may arrive in either order. Never tag the pre-existing
-- copy just because a message mentioned its item ID.
local function chat(message,guid)
    local id=ourLoot(message,guid)
    if not id or next(blocked) then return end
    local now,found,order=GetTime(),false,nextSerial()
    for _,slot in ipairs(inventory and inventory.byID[id] or {}) do
        if slot.waiting and slot.waiting>=now then mark(slot,order); found=true end
    end
    if found then refresh() else tickets[id]={expires=now+timeout,order=order} end
end

function NS.MarkLootItems(items)
    if not inventory then return end
    for _,item in ipairs(items) do
        local slot=inventory.bySlot[item.key]
        if slot and slot.id==item.id and not item.cached then item.marker=slot.marker end
    end
end

-- Only a real backpack close acknowledges rows that actually appeared.
-- Hover, category changes, scrolling and combat never reorder a live target.
function NS.ClearSeenLoot(all)
    if not inventory then return end
    for _,slot in pairs(inventory.bySlot) do
        if slot.marker and (all or slot.marker.seen) then slot.marker=nil end
    end
end

local interactions={BANKFRAME_OPENED="bank",GUILDBANKFRAME_OPENED="guild",
    MAIL_SHOW="mail",MERCHANT_SHOW="vendor",TRADE_SHOW="trade"}
local closes={BANKFRAME_CLOSED="bank",GUILDBANKFRAME_CLOSED="guild",
    MAIL_CLOSED="mail",MERCHANT_CLOSED="vendor",TRADE_CLOSED="trade"}
function NS.StartLootTracking(queue)
    refresh=queue
    local f=CreateFrame("Frame")
    for _,event in ipairs({"PLAYER_LOGIN","PLAYER_ENTERING_WORLD","BAG_UPDATE_DELAYED",
            "CHAT_MSG_LOOT","LOOT_READY","LOOT_OPENED","LOOT_CLOSED"}) do
        pcall(f.RegisterEvent,f,event)
    end
    for event in pairs(interactions) do pcall(f.RegisterEvent,f,event) end
    for event in pairs(closes) do pcall(f.RegisterEvent,f,event) end
    f:SetScript("OnEvent",function(_,event,...)
        if event=="PLAYER_LOGIN" or event=="PLAYER_ENTERING_WORLD" then
            blocked,tickets,sources={},{},{}
            lootOpen,lootUntil=false,0
            sample(true)
        elseif event=="BAG_UPDATE_DELAYED" then
            sample(false)
        elseif event=="CHAT_MSG_LOOT" then
            chat((...),select(12,...))
        elseif event=="LOOT_READY" or event=="LOOT_OPENED" then
            rememberLootWindow()
        elseif event=="LOOT_CLOSED" then
            if lootOpen then lootUntil=GetTime()+1.5 end
            lootOpen=false
        elseif interactions[event] then
            blocked[interactions[event]]=true
            tickets,sources={},{}
            lootOpen,lootUntil=false,0
        elseif closes[event] then
            blocked[closes[event]]=nil
            quietUntil=GetTime()+1
        end
    end)
end
