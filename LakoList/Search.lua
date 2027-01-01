local _, NS = ...
local classes=Enum.ItemClass or {}
local bind=Enum.ItemBind or {}
local rarity={poor=0,common=1,uncommon=2,rare=3,epic=4,legendary=5,artifact=6,heirloom=7}
local categories={reagents="Reagents",keys="Keys",junk="Junk"}
local itemTypes={gear="Gear",consumables="Consumables",misc="Misc"}
local compare={
    [">"]=function(a,b) return a>b end, [">="]=function(a,b) return a>=b end,
    ["<"]=function(a,b) return a<b end, ["<="]=function(a,b) return a<=b end,
    ["="]=function(a,b) return a==b end,
}

local function consumable(item,sub,word)
    if item.class and item.class~=(classes.Consumable or 0) then return false end
    -- Some Classic clients expose different enum names. These are the item
    -- subclass IDs returned by GetItemInfo, independent of the client locale.
    if item.sub and item.sub~=0 then return item.sub==sub end
    return string.lower(item.name):find(word,1,true)~=nil
end
local predicates={
    boe=function(row,item) return item.bindType==(bind.OnEquip or 2) and not item.bound end,
    food=function(row,item) return consumable(item,5,"food") end,
    potion=function(row,item) return consumable(item,1,"potion") end,
    new=function(row) return row.newest end,
    protected=function(row) return row.protected end,
    layout=function(row,item) return row.inLayout or item.inLayout end,
    set=function(row,item) return row.inSet or item.inSet end,
    missing=function(row,item)
        local target=row.target or item.target
        local have=row.carried or item.carried or row.count
        return target and have and have<target
    end,
}

local function criterion(word)
    if predicates[word] then return predicates[word] end
    local q=rarity[word]
    if q then return function(row,item) return item.quality==q end end
    local category=categories[word]
    if category then return function(row,item) return item.category==category end end
    local kind=itemTypes[word]
    if kind then return function(row,item) return (item.itemType or item.category)==kind end end
    local op,n=word:match("^ilvl([<>=]+)(%d+)$")
    local test=compare[op]
    if test then
        local wanted=tonumber(n)
        return function(row,item)
            local level=tonumber(item.itemLevel)
            return level and level>0 and test(level,wanted)
        end
    end
end

-- A plain sequence of filters and optional text is an intersection. Leave
-- links, native operators and advanced expressions to Baganator/Syndicator.
local last
local function parse(query)
    local q=string.lower(query or ""):match("^%s*(.-)%s*$")
    if last and last.query==q then return last end
    local plan={query=q,missing=false}
    last=plan
    if q=="" or q:find('[#|&!%(%):,;~"/]') or q:find("^%-") or q:find("%s%-") then
        return plan
    end
    local words={}
    local normalized=q:gsub("%f[%w]ilvl%s*([<>=]+)%s*(%d+)","ilvl%1%2")
    for word in normalized:gmatch("%S+") do
        local test=criterion(word)
        if test then
            plan[#plan+1]=test
            if word=="missing" then plan.missing=true end
        else
            words[#words+1]=word
        end
    end
    plan.text=table.concat(words," ")
    return plan
end

function NS.WantsMissing(query)
    return parse(query).missing
end

local function matches(row,plan)
    local item=row.item
    if item.absent and not plan.missing then return false end
    if #plan==0 then return NS.Matches(item,plan.query) end
    for i=1,#plan do
        if not plan[i](row,item) then return false end
    end
    if plan.text=="" then return true end
    if string.lower(item.name):find(plan.text,1,true) then return true end
    -- The source button only knows the full query. It cannot answer the
    -- remaining text after filters have been removed. Ghosts have no slot.
    return not item.absent and NS.Matches(item,plan.text,true)
end

function NS.SearchRows(rows,query)
    local plan=parse(query)
    local filtered={}
    for _,row in ipairs(rows) do
        if matches(row,plan) then filtered[#filtered+1]=row end
    end
    return filtered
end
