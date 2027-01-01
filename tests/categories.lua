-- The dropdown edits the viewing character's preferences. It must not
-- perform an item action, even when opened on a live stack at a vendor.
local m=dofile((arg[0]:match("^(.*/)") or "").."mock.lua")
local mode=arg[2]
local host=mode=="baganator" and m.baganator(mode)
local potion=m.put(0,1,1,"Healing Potion",0,{sub=1,stack=5,n=5})
m.put(1,1,1,"Healing Potion",0,{sub=1,stack=5,n=2})
m.put(0,2,2,"Torch",15)
m.put(0,3,3,"Rusty Key",13,{q=0})
m.put(-2,1,4,"Seal",15)
m.put(0,4,5,"Scrap",7,{q=0})
local function cached()
    return {itemID=1,itemLink=potion.link,itemCount=3,quality=1,iconTexture=potion.icon}
end
m.characters[m.player]={bankTabs={{slots={cached()}}}}
m.characters["Alt-Realm"]={bags={{cached()}}}
LakoBagRestoreDB={snapshot={entries={{bag=0,key="item:1",link=potion.link,count=10,maxStack=5}}}}
LakoListDB={categoryOverrides={[2]="Invalid",[3]="Gear",[4]="Junk",[5]="Reagents"}}
local legacy={"Gear","Consumables","Misc"}
for i,old in ipairs(legacy) do
    m.put(0,5+i,20+i,"Old assignment "..i,7)
    LakoListDB.categoryOverrides[20+i]=old
end
local ns=m.load(arg[1])
if not host then m.command("window") end
local v=host and ns.views[host] or ns.window.list
local tabs={All=true,Reagents=true,Keys=true,Junk=true}
local function checkList(view)
    for name in pairs(view.categories) do assert(tabs[name],"unexpected tab "..name) end
    for name in pairs(tabs) do assert(view.categories[name]:IsVisible()) end
    for _,entry in ipairs(view.stream) do assert(entry.item and not entry.heading) end
end
local function click(b)
    assert(b and b:IsVisible() and b:IsEnabled(),"expected an active control")
    b:Click()
    m.flush()
end
local function open(row)
    click(row.categoryButton)
    local menu=row.view.categoryMenu
    assert(menu:IsVisible() and menu.choices.Automatic:IsVisible())
    for name in pairs(tabs) do assert(menu.choices[name]:IsVisible()) end
    local item=row.entry.item
    assert(tabs[item.autoCategory] and tabs[item.category])
    assert(menu.title:GetText()==item.name and menu.detected:GetText()==item.autoCategory)
    for name,b in pairs(menu.choices) do
        assert(name=="Automatic" or tabs[name],"unexpected dropdown choice "..name)
        assert(b.check:IsVisible()==(name==(item.manualCategory or "Automatic")))
    end
    return menu
end
local function choose(row,name)
    local id=row.entry.item.id
    local menu=open(row)
    click(menu.choices[name])
    assert(not menu:IsVisible())
    local saved=LakoListDB.categoryOverrides[id]
    if name=="Automatic" then assert(saved==nil) else assert(saved==name) end
end
local function search(q)
    v.search:SetText(q)
    m.flush()
end

-- Old manual choices still route to All, even on natural reagents. Leave
-- saved preferences intact in case the user switches back to an older build.
assert(table.concat(ns.CategoryNames,",")=="All,Reagents,Keys,Junk")
checkList(v)
assert(#v.rows==5 and #v.stream==5 and v.categories.Reagents.total:GetText()=="1")
for i,old in ipairs(legacy) do
    local row=v.cache["0:"..(5+i)]
    assert(row:IsVisible() and row.entry.item.category=="All")
    assert(LakoListDB.categoryOverrides[20+i]==old)
    local menu=open(row)
    assert(menu.choices.All.check:IsVisible() and menu.detected:GetText()=="Reagents")
    click(row.categoryButton)
    m.put(0,5+i,nil)
end
m.update()

-- Invalid preferences fall back to automatic. Real keys stay exclusive.
assert(#v.rows==2 and v.categories.Keys.total:GetText()=="2")
assert(v.cache["0:2"].entry.item.category=="All")
click(v.categories.Reagents)
local scrap=v.cache["0:4"]
assert(scrap.entry.item.category=="Reagents" and scrap.entry.section==2)
choose(scrap,"Automatic")
assert(not scrap:IsVisible())
click(v.categories.All)
assert(scrap.entry.section==4 and v.categories.Junk.total:GetText()=="1")
click(v.categories.Junk)
choose(scrap,"All")
assert(#v.rows==0 and v.categories.All.total:GetText()=="3")
click(v.categories.All)
assert(scrap:IsVisible() and scrap.entry.item.quality==0)
choose(scrap,"Automatic")
assert(#v.rows==3 and scrap:IsVisible() and v.categories.Junk.total:GetText()=="1")
click(v.categories.Keys)
for row in pairs(v.active) do
    local b=row.categoryButton
    if b and b:IsVisible() and b:IsEnabled() then
        b:Click()
        assert(not v.categoryMenu:IsVisible(),"native keys cannot be reassigned")
    end
end
click(v.categories.All)

-- Keep both windows open to catch stale counts after editing either view.
m.command("bank")
local bank=ns.bankWindow.list
checkList(bank)
assert(#bank.rows==1)
local bankRow=bank.cache[bank.rows[1].item.key]
local summary=v.cache["0:1"]
local free=v.free
m.merchant(true)
local _,guardRight=summary.saleGuard:GetHitRectInsets()
local _,_,_,expandRight=summary.expand:GetPoint()
local _,_,_,buttonRight=summary.categoryButton:GetPoint()
local reserved=summary.categoryButton:GetWidth()-buttonRight
assert(guardRight>=reserved and -expandRight>=reserved,"merchant and stack buttons overlap the dropdown")
click(summary.expand)
local part=v.cache["stack:1:1"]
assert(part.categoryButton:GetFrameLevel()>part.saleGuard:GetFrameLevel())
assert(summary.entry.section==3)
choose(part,"Junk")
assert(summary.entry.item.category=="Junk" and part.entry.item.category=="Junk")
assert(summary.qty:GetText()=="7/10" and summary.entry.section==4 and v.free==free)
assert(v.categories.All.total:GetText()=="3" and v.categories.Junk.total:GetText()=="2")
assert(bankRow.entry.item.category=="Junk" and not bankRow.button)
m.clickRow(part,"RightButton")
assert(#m.actions==0 and part.shield:IsVisible())
m.merchant(false)
-- A manual category can still be combined with the original item type.
search("junk consumables protected potion")
assert(#v.rows==1 and v.rows[1].count==7)
choose(bankRow,"All")
assert(#v.rows==0 and bankRow.entry.item.category=="All" and #bank.rows==1)
search("")
assert(#v.rows==3 and summary.entry.section==3 and summary.shield:IsVisible())

-- Category choices follow the item even when all live stacks are gone.
choose(summary,"Keys")
assert(v.shortages==0 and #v.rows==2 and #bank.rows==0)
m.put(0,1,nil)
m.put(1,1,nil)
m.update()
assert(v.shortages==0)
click(v.categories.Keys)
assert(v.shortages==1)
click(v.restock)
assert(#v.rows==1 and v.rows[1].item.absent)
local missing=v.cache[v.rows[1].item.key]
assert(not missing.button and not missing.saleGuard)
choose(missing,"Reagents")
assert(#v.rows==0 and v.shortages==0)
click(v.categories.All)
assert(#v.rows==0 and v.shortages==0 and #bank.rows==0)
click(v.categories.Reagents)
assert(v.shortages==1 and v.rows[1].item.category=="Reagents")
click(v.restock)
click(v.categories.All)
m.put(0,5,1,"Healing Potion",0,{sub=1,stack=5,n=2})
m.event("CHAT_MSG_LOOT",LOOT_ITEM_SELF:format(potion.link))
m.update()
assert(v.shortages==0 and #v.rows==2)
click(v.categories.Reagents)
assert(v.shortages==1 and v.freeRow.qty:GetText()=="5")
click(v.restock)
assert(v.category=="Reagents" and #v.rows==1 and v.rows[1].carried==2)
click(v.restock)
assert(v.category=="Reagents")
local fresh=v.cache["0:5"]
assert(fresh.entry.item.category=="Reagents" and fresh.entry.section==1)
choose(fresh,"All")
assert(not fresh:IsVisible() and #v.rows==0 and v.freeRow.qty:GetText()=="5")
click(v.categories.All)
assert(fresh.badge:IsVisible() and fresh.shield:IsVisible())
if not host then
    click(ns.window.tools.character)
    click(ns.window.picker.choices[2])
    checkList(v)
    assert(v.owner=="Alt-Realm" and #v.rows==1 and v.rows[1].item.category=="All")
    choose(v.cache[v.rows[1].item.key],"Automatic")
    assert(v.rows[1].item.category=="All" and bank.rows[1].item.category=="All")
    assert(not v.rows[1].item.manualCategory and not bank.rows[1].item.manualCategory)
    click(ns.window.tools.character)
    click(ns.window.picker.choices[1])
end

local torch=v.cache["0:2"]
local menu=open(torch)
assert(menu.detected:GetText()=="All" and menu.choices.Automatic.check:IsVisible())
m.event("BAG_UPDATE_COOLDOWN")
assert(menu:IsVisible(),"cooldown update closed an unchanged menu")
click(torch.categoryButton)
assert(not menu:IsVisible())
open(torch)
ns.Scroll(v,0)
assert(not menu:IsVisible())
open(torch)
m.event("GLOBAL_MOUSE_DOWN")
assert(not menu:IsVisible())
menu=open(torch)
m.put(0,2,6,"Rope",15)
m.update()
assert(not menu:IsVisible() and torch.entry.item.id==6,"menu followed a reused slot")
menu.choices.Junk:Click()
assert(not LakoListDB.categoryOverrides[6],"hidden menu applied to replacement item")
open(torch)
m.fight(true)
assert(not menu:IsVisible() and #m.actions==0 and not LakoListDB.categoryOverrides[6])
m.fight(false)
if not host then m.command("window") end
assert(not menu:IsVisible())
choose(torch,"Junk")
open(torch)
assert(menu.choices.Junk.check:IsVisible() and not menu.choices.Automatic.check:IsShown())
assert(menu.detected:GetText()=="All")
click(menu.choices.Automatic)
assert(torch.entry.item.category=="All")
print("PASS category dropdown, "..mode)
