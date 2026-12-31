-- Invoke with lua5.1 tests/protection.lua [path/to/LakoList].
local ns,dir={},arg[1] or "LakoList"
local checks=0
local function eq(got,expected,msg)
    assert(got==expected,(msg or "").." got "..tostring(got)..", expected "..tostring(expected))
    checks=checks+1
end
local function check(value,msg) eq(not not value,true,msg) end

local all={}
local Frame={}
Frame.__index=Frame
function CreateFrame(kind,name,parent)
    local f=setmetatable({kind=kind,parent=parent,scripts={},events={},shown=true,level=4},Frame)
    all[#all+1]=f
    return f
end
function Frame:SetScript(name,fn) self.scripts[name]=fn end
function Frame:GetScript(name) return self.scripts[name] end
function Frame:Run(name,...) local fn=self.scripts[name]; if fn then fn(self,...) end end
function Frame:RegisterEvent(event) self.events[event]=true end
function Frame:Show() self.shown=true end
function Frame:Hide() if self.shown then self.shown=false; self:Run("OnHide") end end
function Frame:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
function Frame:IsShown() return self.shown end
function Frame:SetAllPoints(target) self.anchor=target end
function Frame:SetHitRectInsets(...) self.insets={...} end
function Frame:SetFrameLevel(level) self.level=level end
function Frame:GetFrameLevel() return self.level end
function Frame:RegisterForClicks(...) self.clicks={...} end
function Frame:RegisterForDrag(...) self.drags={...} end
function Frame:EnableMouseWheel(on) self.wheel=on end
function Frame:Click(key) self:Run("OnClick",key) end
local function send(event)
    for _,f in ipairs(all) do if f.events[event] then f:Run("OnEvent",event) end end
end
local combat,modified,warn,link
function InCombatLockdown() return combat end
function IsModifiedClick(which) return modified==which end
function HandleModifiedItemClick(item) link=item end
UIErrorsFrame={AddMessage=function(_,msg) warn=msg end}
MerchantFrame=CreateFrame("Frame");MerchantFrame:Hide()
local function load(name) assert(loadfile(dir.."/"..name..".lua"))("LakoList",ns) end
local rows={
    {id=30,category="Gear"},{id=30,category="Gear"},{id=31,category="Gear"},
    {id=32,category="Gear"},{id=33,category="Gear"},{id=34,category="Gear"},
    {id=35,category="Gear"},{id=36,category="Gear"},{id=37,category="Gear"},
    {id=38,category="Consumables",maxStack=5,count=3},
    {id=38,category="Consumables",maxStack=5,count=2},
    {id=39,category="Junk"},{id=40,category="Gear"}
}
local guid={}
for i,a in ipairs(rows) do
    a.slot=i
    a.bag=0
    a.key="0:"..i
    a.count=a.count or 1
    a.maxStack=a.maxStack or 1
    a.name="Item"..a.id
    a.link="|Hitem:"..a.id.."|h["..a.name.."]|h"
    guid[i]="G"..i
end
ItemLocation={CreateFromBagAndSlot=function(_,bag,slot) return slot end}
C_Item={GetItemGUID=function(loc) return guid[loc] end}
local function scan()
    local items={}
    for i,raw in ipairs(rows) do
        items[i]={}
        for k,v in pairs(raw) do items[i][k]=v end
    end
    return items
end
function ns.Scan(_,q) assert(q==""); return scan() end
load("LayoutItems");load("Rows");load("Protection")
local ids={[101]={[1]=30,[2]=31,[9]=30,[18]=0},[102]={[19]=30,[6]=32,[17]=36}}
local locationsCalled=0
C_EquipmentSet={
    GetEquipmentSetIDs=function() return {101,102} end,
    GetItemIDs=function(id) return ids[id] end,
    GetIgnoredSlots=function(id) if id==101 then return {[2]=true} end end,
    GetEquipmentSetInfo=function(id) return id==101 and "Raid" or "Dungeons" end,
    GetItemLocations=function() locationsCalled=locationsCalled+1;error("unsafe API") end
}
rows[5].source={BGR={itemID=33,setInfo={{name="Naxx"},{name="Naxx"}}}}
ItemRack={GetIRString=function(item) if item==rows[6].link then return "34:56" end end}
ItemRackUser={Sets={Dance={equip={[8]="34:56"}},["~temp"]={equip={[8]="34:56"}}}}
EqManager={Bags={GetSetsForItem=function(_,item) if item==rows[7].link then return {"Farm","Tank"} end end}}
local function record(i)
    local it=rows[i]
    return {link=it.link,key="item:"..it.id,itemID=it.id,guid=guid[i],count=it.count,maxStack=it.maxStack,
              bag=0,slot=i,address=it.key}
end
local layout={id=1,snapshot={entries={record(8),record(10),record(12)}}}
LakoBagRestoreDB={layouts={layout},activeLayoutID=1}
local function build()
    local items=scan()
    ns.MarkGearSets(items)
    ns.MarkLayoutItems(items)
    local entries={}
    for _,e in ipairs(ns.Rows(items)) do entries[e.item.slot]=e end
    return items,entries
end
local items,entries=build()
eq(table.concat(items[1].setNames,","),"Dungeons,Raid")
eq(table.concat(items[2].setNames,","),"Dungeons,Raid")
eq(items[3].inSet,false,"ignored slot")
eq(items[4].setNames[1],"Dungeons")
eq(table.concat(items[5].setNames,","),"Naxx")
eq(table.concat(items[6].setNames,","),"Dance")
eq(table.concat(items[7].setNames,","),"Farm,Tank")
for _,i in ipairs({1,2,4,5,6,7}) do
    eq(entries[i].protected,false,"set is searchable but unprotected")
end
eq(items[8].inSet,true,"combined gear and layout item")
eq(entries[8].protected,true,"layout protection survives gear search")
eq(entries[9].protected,false)
eq(entries[10].protected,true)
eq(entries[10].count,5)
eq(entries[12].protected,true,"poor layout item")
local test=scan()
test[4].cached=true
test[6].autoCategory,test[6].category="Gear","Misc"
test[7].autoCategory,test[7].category="Gear","Reagents"
ns.MarkGearSets(test)
eq(test[4].inSet,false,"snapshot has no set")
eq(test[6].setNames[1],"Dance","ItemRack still finds reassigned gear")
eq(test[7].setNames[1],"Farm","EqManager still finds reassigned gear")
test[10].marker={serial=1}
ns.MarkLayoutItems(test)
eq(ns.Rows(test)[1].protected,true,"new layout entry stays protected")

local view=CreateFrame("Frame")
local row=CreateFrame("Frame",nil,view);row.view=view
local native=CreateFrame("ItemButton",nil,row)
row.button=native
local moves={}
local function normal(_,key) moves[#moves+1]=key end
native:SetScript("OnClick",normal)
native:SetScript("OnEnter",function(self) self.entered=true end)
native:SetScript("OnLeave",function(self) self.entered=false end)
native:SetScript("OnMouseWheel",function(self,delta) self.scrolled=delta end)
ns.ProtectButton(native,row)
local function paint(i)
    local _,values=build()
    row.entry=values[i]
    ns.RefreshProtection(row,row.entry)
end
paint(1)
eq(row.saleGuard,nil)
native:Click("RightButton");eq(#moves,1)
MerchantFrame:Show();send("MERCHANT_SHOW")
local guard=row.saleGuard
check(guard:IsVisible() and guard.anchor==row and guard.level>native.level)
guard:Run("OnEnter");check(native.entered)
guard:Run("OnMouseWheel",-1);eq(native.scrolled,-1)
guard:Run("OnLeave");eq(native.entered,false)
for _,i in ipairs({8,10,12}) do
    paint(i)
    warn=nil
    guard:Click("RightButton")
    guard:Click("LeftButton")
    guard:Run("OnDragStart")
    guard:Run("OnReceiveDrag")
    eq(#moves,1,"protected row "..i)
    check(warn and warn:match("Protected") and not warn:match("gear set"))
end
modified="CHATLINK";guard:Click("LeftButton");eq(link,rows[12].link);modified=nil
for _,i in ipairs({1,2,4,5,6,7}) do
    paint(i)
    warn=nil
    local old=#moves
    guard:Click("RightButton")
    guard:Run("OnDragStart")
    eq(#moves,old+2,"set-only item accepted "..i)
    eq(warn,nil)
end
moves={}
paint(3)
guard:Click("RightButton");eq(#moves,1)
guard:Run("OnDragStart");eq(#moves,2)
guard:Run("OnReceiveDrag");eq(#moves,3)
eq(moves[1],"RightButton");eq(moves[2],"LeftButton")
eq(native:GetScript("OnClick"),normal,"native not edited")
paint(9)
ids[101][15]=37
guard:Click("RightButton");eq(#moves,4,"set saved since draw still accepted")
ids[101][15]=nil
local old=layout.snapshot
layout.snapshot={entries={record(9)}}
guard:Click("RightButton");eq(#moves,4,"layout saved since draw")
layout.snapshot=old
guard:Click("RightButton");eq(#moves,5,"layout removed")
guid[9]="GNEW"
guard:Click("RightButton");eq(#moves,5,"GUID stale")
guid[9]="G9"
rows[9].id=77
guard:Click("RightButton");eq(#moves,5,"item swapped")
rows[9].id=37
guard:Run("OnMouseDown")
paint(13);guard:Click("RightButton");eq(#moves,5,"changed during press")
native.BGR={setInfo={{name="Draenor"}}}
guard:Click("RightButton");eq(#moves,6,"late Baganator membership still accepted")
native.BGR=nil
local api=C_EquipmentSet.GetItemIDs
local calls=0
C_EquipmentSet.GetItemIDs=function() calls=calls+1;error("unavailable") end
guard:Click("RightButton");eq(#moves,7,"incomplete equipment sets still accepted")
eq(calls,0,"sale never reads set API")
C_EquipmentSet.GetItemIDs=api
guard:Click("RightButton");eq(#moves,8)
combat=true;guard:Click("RightButton");eq(#moves,8);combat=false
view.readOnly=true;ns.RefreshProtection(row,row.entry);eq(guard:IsVisible(),false)
view.readOnly=false;paint(13);check(guard:IsVisible())
send("MERCHANT_CLOSED");MerchantFrame:Hide();eq(guard:IsVisible(),false)
eq(native:GetScript("OnClick"),normal)
native:Click("RightButton");eq(#moves,9)
eq(locationsCalled,0,"unsafe API never called")
C_EquipmentSet,ItemRack,ItemRackUser,EqManager=nil,nil,nil,nil
local bare,bareEntries=build()
eq(bare[1].inSet,false)
eq(bareEntries[8].protected,true)
print("PASS protection ("..checks.." checks)")
