-- Run with Lua 5.1 from the workspace root, supply an optional add-on path.
local dir=arg[1] or "LakoList"
local NS={}
local checks=0
local function eq(got,expect,label)
    assert(got==expect,(label or "value").." expected "..tostring(expect)..", got "..tostring(got))
    checks=checks+1
end
local function check(x,label) eq(not not x,true,label) end
local function payload(id,adjust)
    return "item:"..id..":"..(adjust or "")..":::::::60:123"
end
local function link(id,adjust)
    return "|cffffffff|H"..payload(id,adjust).."|h[Stock "..id.."]|h|r"
end
local loaded={}
local function instant(id)
    return id, "Consumables", "Potion", "", 10100+id, 0, 1
end
C_Item={
    GetItemInfoInstant=instant,
    GetItemInfo=function(value)
        local id=tonumber(value:match("item:(%d+)"))
        if loaded[id] then
            return "Stock "..id,link(id),2,60,55,"Consumables","Potion",5,"",10100+id,10,0,1,2
        end
    end
}
NS.CategoryFor=function(bag,class,sub) return class==0 and "Consumables" or "Misc" end
assert(loadfile(dir.."/Rows.lua"))("LakoList",NS)
assert(loadfile(dir.."/LayoutItems.lua"))("LakoList",NS)
local function entry(id,count,bag,slot,guid,adjust)
    return {link=link(id,adjust),key="item:"..id..(adjust and ":"..adjust or ""),
      count=count,maxStack=guid and 1 or 5,bag=bag,slot=slot,guid=guid,address=bag..":"..slot}
end
local function current(id,count,bag,slot,guid,adjust)
    return {id=id,link=link(id,adjust):gsub("60:123","58:7"),count=count,maxStack=guid and 1 or 5,bag=bag,
      slot=slot,guid=guid,key=bag..":"..slot}
end
local function saved(...) return {entries={...}} end
local raid=saved(entry(1,5,0,1),entry(1,5,0,2),entry(1,5,0,3),entry(2,2,1,2),entry(2,3,1,3),
    entry(3,1,0,5,"gearA",9),entry(4,1,1,1,"notCarried"),entry(5,2,5,2),entry(6,1,1,4))
raid.entries[3].keep=true
local farm=saved(entry(1,2,0,1),entry(7,4,0,7),entry(3,1,0,6,"gearB",9))
local db={activeLayoutID=2,layouts={{id=2,name="Raid",snapshot=raid},{id=3,name="Farm",snapshot=farm},{id=4,name="Empty"}}}
local items={current(1,3,1,2),current(1,4,1,3),current(1,1,2,2),current(1,10,5,1),current(2,10,5,2),
  current(3,1,0,9,"gearA",9),current(3,1,0,6,"gearB",9),current(3,1,0,5,"unknown",9),current(6,1,0,7),
  current(7,3,0,8),current(2,5,0,10,nil,1),current(2,4,0,11),current(1,12,-2,2)}
items[3].bound=true
items[12].cached=true
local any,absent,n,name=NS.MarkLayoutItems(items)
check(not any and #absent==0 and n==0 and name==nil,"no add-on")
LakoBagRestoreDB=db
local miss={}
any,absent,n,name=NS.MarkLayoutItems(items,miss)
check(any,"layout union")
eq(n,2,"partial + empty")
eq(name,"Raid")
eq(#absent,1,"only active zero-stock stack")
local deficit=absent[1]
eq(deficit.id,2)
eq(deficit.link,link(2))
eq(deficit.name,"Stock 2")
eq(deficit.count,0)
eq(deficit.target,5)
eq(deficit.carried,0)
eq(deficit.shortage,5)
eq(deficit.category,"All")
eq(deficit.itemType,"Consumables")
eq(deficit.class,0)
eq(deficit.sub,1)
eq(deficit.icon,10102)
eq(deficit.quality,1)
check(deficit.absent and deficit.cached and deficit.inLayout and not deficit.bag and not deficit.slot,"preview only")
check(deficit.key:match("^missing:") and miss[2],"awaiting item metadata")
eq(#items,13,"physical items unchanged")
eq(items[1].target,15)
eq(items[1].carried,8)
eq(items[1].shortage,7)
eq(items[2].target,15)
eq(items[2].carried,8)
eq(items[2].shortage,7)
check(items[3].inLayout and not items[3].target,"bound quantity counted exactly once")
eq(table.concat(items[1].layoutNames,","),"Raid,Farm")
eq(items[6].layoutNames[1],"Raid")
eq(#items[6].layoutNames,1,"exact gear membership")
eq(items[7].layoutNames[1],"Farm")
eq(items[6].target,nil,"gear excluded from restock")
for _,i in ipairs({4,5,8,11,12,13}) do
    check(not items[i].inLayout and not items[i].target,"excluded "..i)
end
eq(items[9].target,1,"single stackable")
eq(items[9].shortage,0)
check(items[10].inLayout and not items[10].target,"inactive layout protected")
local rev=NS.LayoutRevision()
loaded[2]=true
miss={}
any,absent,n,name=NS.MarkLayoutItems(items,miss)
eq(NS.LayoutRevision(),rev,"no changes")
eq(miss[2],nil)
eq(absent[1].quality,2)
eq(absent[1].bindType,2)
db.activeLayoutID=3
check(NS.LayoutRevision()>rev,"active layout switch without new snapshot")
any,absent,n,name=NS.MarkLayoutItems(items)
eq(name,"Farm")
eq(n,1)
eq(#absent,0)
eq(items[1].target,2)
eq(items[1].carried,8)
eq(items[1].shortage,0,"over target")
eq(items[10].target,4)
eq(items[10].shortage,1)
check(items[9].inLayout and not items[9].target,"inactive target removed")
rev=NS.LayoutRevision()
db.layouts[2].name="Farming"
check(NS.LayoutRevision()>rev,"rename")
any,absent,n,name=NS.MarkLayoutItems(items)
eq(table.concat(items[1].layoutNames,","),"Raid,Farming")
eq(name,"Farming")
db.activeLayoutID=4
any,absent,n,name=NS.MarkLayoutItems(items)
check(any and n==0 and #absent==0 and name=="Empty","unsaved layout")
check(items[1].inLayout and not items[1].target)
db.activeLayoutID=2
db.layouts[1].snapshot=saved(entry(1,4,1,1),entry(1,4,1,2),entry(1,2,1,3,nil,9))
any,absent,n,name=NS.MarkLayoutItems(items)
eq(items[1].target,8,"new snapshot")
eq(n,1)
eq(#absent,1)
eq(absent[1].target,2)
check(absent[1].layoutKey~=items[1].layoutKey,"variant variant-specific absence")
check(not items[6].inLayout and items[7].inLayout,"overwritten snapshot released while other layout active")
eq(raid.entries[1].count,5,"old snapshot not mutated")
eq(raid.entries[3].keep,true)
eq(items[1].count,3,"no change to physical quantity")
LakoBagRestoreDB={snapshot=raid}
any,absent,n,name=NS.MarkLayoutItems(items)
eq(name,"Layout 1","single-save fallback")
eq(items[1].target,15)
eq(n,2)
LakoBagRestoreDB=nil
any,absent,n,name=NS.MarkLayoutItems(items)
check(not any and #absent==0 and n==0 and name==nil,"clear")
for _,item in ipairs(items) do check(not item.inLayout and not item.target and not item.layoutNames,"no sticky metadata") end
print(("PASS restock tracking (%d assertions)"):format(checks))
