local _, NS = ...

-- Only inspect locations in the live player's bags. A location can disappear
-- during a move between the initial scan and the GUID lookup.
local function readGUID(bag,slot)
    return C_Item.GetItemGUID(ItemLocation:CreateFromBagAndSlot(bag,slot))
end
function NS.LiveItemGUID(bag,slot)
    if not (bag and slot and ItemLocation and ItemLocation.CreateFromBagAndSlot
        and C_Item and C_Item.GetItemGUID) then return nil end
    local ok,guid=pcall(readGUID,bag,slot)
    if ok then return guid end
end

-- Match LakoBagRestore's item variant. Link level and specialization change
-- with the viewer, while enchantments, suffixes, gems and bonus IDs matter.
local function variant(link)
    if type(link)~="string" then return end
    local raw=link:match("|Hitem:([^|]+)|h") or link:match("^item:(.+)$")
    if not raw then return end
    local values,last={},0
    for token in (raw..":"):gmatch("([^:]*):") do
        local i=#values+1
        if token=="" or i==9 or i==10 then token="0" end
        values[i]=token
        if token~="0" then last=i end
    end
    if last>0 and tonumber(values[1]) then
        return table.concat(values,":",1,last),tonumber(values[1])
    end
end

local revision,seen,byKey,ids,targets=0,{},{},{},{}
local activeID,activeName

local function includeName(names,name)
    for _,other in ipairs(names) do if other==name then return end end
    names[#names+1]=name
end

local function indexSnapshots()
    byKey,ids,targets={},{},{}
    for _,state in ipairs(seen) do
        local copies={}
        for _,entry in ipairs(state.entries) do
            local bag=entry.bag or tonumber((entry.address or ""):match("^(%-?%d+):"))
            local key,id=variant(entry.key or entry.link)
            if key and (not bag or (bag>=0 and bag<=4)) and (entry.count or 1)>0 then
                ids[id]=true
                local record=byKey[key]
                if not record then
                    record={key=key,id=id,limit=0,guids={},locations={},unique=0,names={}}
                    byKey[key]=record
                end
                includeName(record.names,state.name)
                -- The union of layouts protects items. Only the selected
                -- snapshot defines how much stock the player wants to carry.
                if state.active then
                    if not record.saved then
                        record.saved=entry
                        record.target=0
                        targets[#targets+1]=record
                    end
                    record.target=record.target+(entry.count or 1)
                end
                if (entry.maxStack or 1)>1 or (entry.count or 1)>1 then
                    record.stackable=true
                else
                    -- Different layouts can include the same physical item.
                    copies[key]=(copies[key] or 0)+1
                    if not entry.guid then record.noGUID=true
                    else
                        if not record.guids[entry.guid] then
                            record.guids[entry.guid]={}
                            record.unique=record.unique+1
                        end
                        includeName(record.guids[entry.guid],state.name)
                    end
                    record.limit=math.max(record.limit,copies[key],record.unique)
                    local address=entry.address or (bag and entry.slot and bag..":"..entry.slot)
                    if address then
                        record.locations[address]=record.locations[address] or {}
                        includeName(record.locations[address],state.name)
                    end
                end
            end
        end
    end
end

-- A save replaces the snapshot, even for two saves in the same minute.
-- Undo swaps snapshots. A layout switch changes restock targets even if
-- neither inventory nor the union of saved items changes.
-- Compare references on each poll so only changes require reading every entry.
function NS.LayoutRevision()
    local db=LakoBagRestoreDB
    local layouts=db and db.layouts
    local active=db
    if layouts then active=layouts[1] end
    if layouts and db.activeLayoutID then
        for _,layout in ipairs(layouts) do
            if layout.id==db.activeLayoutID then active=layout; break end
        end
    end
    local id=active and active.id
    local name=active and (active.name or "Layout 1")
    local changed=activeID~=id or activeName~=name
    activeID,activeName=id,name
    local count=0
    for i=1,layouts and #layouts or (db and 1 or 0) do
        local layout=layouts and layouts[i] or db -- single-save format
        local snapshot=layout.snapshot
        local entries=snapshot and snapshot.entries
        if type(entries)=="table" and #entries>0 then
            count=count+1
            local old=seen[count]
            local label=layout.name or ("Layout "..i)
            local selected=layout==active
            if not old or old.entries~=entries or old.size~=#entries
                or old.active~=selected or old.name~=label then
                seen[count]={entries=entries,size=#entries,name=label,active=selected}
                changed=true
            end
        end
    end
    if #seen>count then
        for i=#seen,count+1,-1 do seen[i]=nil end
        changed=true
    end
    if changed then
        revision=revision+1
        indexSnapshots()
    end
    return revision
end

-- Missing stock has no physical button or bag location. Return a separate
-- read-only preview record so it never consumes a slot or inflates bag totals.
local function absentItem(record,missingIDs)
    local saved,id=record.saved,record.id
    local link=saved.link or ("item:"..record.key)
    local getInfo=C_Item and C_Item.GetItemInfo or GetItemInfo
    local instant=C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
    local name,quality,stack,icon,class,sub,equip,crafting,bindType
    if getInfo then
        local n,_,q,_,_,_,_,maxStack,location,texture,_,c,s,binding,_,_,craft=getInfo(link)
        name,quality,stack,icon,class,sub,equip,crafting,bindType=n,q,maxStack,texture,c,s,location,craft,binding
    end
    if not name or not class or not quality or quality<0 then
        if missingIDs then missingIDs[id]=true end
        if instant then
            local _,_,_,location,texture,c,s=instant(id)
            class,sub,equip,icon=class or c,sub or s,equip or location,icon or texture
        end
    end
    if not quality or quality<0 then quality=saved.quality or 1 end
    local item={
        id=id,key="missing:"..record.key,layoutKey=record.key,link=link,
        name=link:match("%[(.-)%]") or name or ("Item #"..id),
        category=NS.CategoryFor and NS.CategoryFor(0,class,sub,equip,crafting,quality) or "Misc",
        quality=quality,icon=icon or saved.icon or 134400,class=class,sub=sub,bindType=bindType,
        maxStack=stack or saved.maxStack or 1,count=0,absent=true,cached=true,
        inLayout=true,layoutNames=record.names,target=record.target,carried=0,shortage=record.target,
    }
    NS.ApplyCategory(item)
    return item
end

-- Each matching stack stays intact, even when the saved amount has changed.
-- Reserve exact gear copies first. For older saves or unavailable GUID APIs,
-- prefer saved slots and cap the fallback at the number of saved copies.
function NS.MarkLayoutItems(items,missingIDs)
    NS.LayoutRevision()
    local used,preferred,other,stock={},{},{},{}
    for _,item in ipairs(items) do
        item.inLayout=false
        item.layoutNames,item.layoutKey=nil,nil
        item.target,item.carried,item.shortage=nil,nil,nil
        if not item.cached and item.bag and item.bag>=0 and item.bag<=4 and ids[item.id] then
            local key=variant(item.link)
            if not key and not item.link then key=tostring(item.id) end
            local record=byKey[key]
            if record then
                if record.stackable or (item.maxStack or 1)>1 then
                    item.inLayout,item.layoutNames,item.layoutKey=true,record.names,key
                    if record.target then
                        local total=stock[record]
                        if not total then total={count=0}; stock[record]=total end
                        total[#total+1]=item
                        total.count=total.count+(item.count or 1)
                    end
                else
                    local guid=item.guid or NS.LiveItemGUID(item.bag,item.slot)
                    if guid and record.guids[guid] then
                        item.inLayout,item.layoutNames=true,record.guids[guid]
                        used[record]=(used[record] or 0)+1
                    elseif not guid or record.noGUID then
                        local queue=record.locations[item.bag..":"..item.slot] and preferred or other
                        queue[#queue+1]={item=item,record=record}
                    end
                end
            end
        end
    end
    for _,queue in ipairs({preferred,other}) do
        for _,match in ipairs(queue) do
            local record=match.record
            if (used[record] or 0)<record.limit then
                match.item.inLayout=true
                match.item.layoutNames=record.locations[match.item.bag..":"..match.item.slot] or record.names
                used[record]=(used[record] or 0)+1
            end
        end
    end
    local absent,shortages,keyShortages={},0,0
    for _,record in ipairs(targets) do
        local total=stock[record]
        if total then
            local short=math.max(0,record.target-total.count)
            if short>0 then
                if total[1].category=="Keys" then keyShortages=keyShortages+1
                else shortages=shortages+1 end
            end
            -- LakoBagRestore pools binding states. Count both, but show
            -- a single target on the first display group for this variant.
            local bound=not not total[1].bound
            for _,item in ipairs(total) do
                if (not not item.bound)==bound then
                    item.target,item.carried,item.shortage=record.target,total.count,short
                end
            end
        elseif record.stackable then
            local item=absentItem(record,missingIDs)
            absent[#absent+1]=item
            if item.category=="Keys" then keyShortages=keyShortages+1
            else shortages=shortages+1 end
        end
    end
    return next(byKey)~=nil,absent,shortages,activeName,keyShortages
end
