-- Contract for the standalone 566x520 preview. Use representative inventory
-- data in a simulated client. None of these fixtures ship with the game files.
local m=dofile((arg[0]:match("^(.*/)") or "").."mock.lua")
local checks=0
local function eq(actual,expected,label)
    assert(actual==expected,(label or "preview")..": expected "..tostring(expected)..", got "..tostring(actual))
    checks=checks+1
end
local function size(frame,w,h)
    eq(frame:GetWidth(),w,"width")
    eq(frame:GetHeight(),h,"height")
end
local function anchor(frame,point,reference,relative,x,y)
    local a,b,c,d,e=frame:GetPoint()
    eq(a,point,"anchor")
    eq(b,reference,"parent")
    eq(c,relative,"relative")
    eq(d,x,"x")
    eq(e,y,"y")
end
local function click(b)
    assert(b:IsVisible())
    b:Click()
    m.flush()
end
local function plain(s) return (s:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r","")) end
local function cached(id,n)
    local i=m.items[id]
    return {itemID=id,itemLink=i.link,itemCount=n,quality=i.quality,iconTexture=i.icon}
end
-- Current Forever indices, including a cached bank with an old index.
Enum.BagIndex.Keyring=-1
Enum.BagIndex.CharacterBankTab_1=6
Syndicator.Constants.AllBagIndexes={0,1,2,3,4,5,-1}
Syndicator.Constants.AllBankIndexes={-1}
m.sizes={[0]=16,[1]=16,[2]=16,[3]=14,[4]=14,[5]=0,[-1]=32}
m.money=18342546
m.put(0,1,1,"Dark Iron Trinket",4,{q=3,level=62})
m.put(0,2,2,"Unyielding Maul",2,{q=3,level=61})
m.put(0,3,3,"Elixir of the Mongoose",0,{stack=20,n=8})
m.put(0,4,4,"Flask of the Titans",0,{stack=5,n=5})
m.put(0,5,5,"Greater Fire Protection Potion",0,{stack=5,n=4})
m.put(0,6,6,"Hearthstone",15)
m.put(0,7,7,"Battered Mallet",15,{q=0})
m.put(0,8,8,"Frayed Gloves",4,{q=0})
m.put(0,9,9,"Worn Leather Boots",4,{q=0})
m.put(0,10,10,"Clam Linguine",0,{stack=20})
m.put(0,10,nil)
m.put(-1,1,11,"Skeleton Key",13)
m.cooldowns["0:6"]={m.now,2460,1}
local function save(id,n)
    local i=m.items[id]
    return {itemID=id,maxStack=i.stack,count=n,bag=0,key="item:"..id,link=i.link}
end
LakoBagRestoreDB={activeLayoutID=1,layouts={{id=1,name="Raid",snapshot={
    entries={save(3,15),save(4,5),save(5,10),save(6,1),save(10,20)}}}}}
m.characters[m.player]={money=17,details={},bankTabs={{slots={cached(3,5),cached(3,8),cached(11,1),{}}}}}
m.characters["Rootwarden-Realm"]={money=6180713,details={},bags={{cached(3,20)}}}
m.characters["Aluna-Realm"]={money=2076201,details={},bags={{cached(3,12)}}}
LOOT_ITEM_SELF="You receive loot: %s."
local original=CreateFrame
function CreateFrame(kind,...)
    local b=original(kind,...)
    if kind=="ItemButton" then
        b.icon=nil -- Test the upper-case texture alias in standalone mode.
        b.BattlepayItemTexture=b:CreateTexture()
        b.IconBorder=b:CreateTexture()
    end
    return b
end
local ns=m.load(arg[1])
local function loot(id)
    m.event("CHAT_MSG_LOOT",LOOT_ITEM_SELF:format(m.items[id].link))
    m.update()
end
m.put(0,10,12,"Red Crystal",7,{q=2})
loot(12)
for i=11,13 do m.put(0,i,13,"Major Healing Potion",0,{stack=5,n=5,sub=1}) end
loot(13)
click(LakoListToggleButton)
local f=ns.window
local v=f.list
size(f,566,520)
eq(f.title:GetText(),"Backpack  ·  |cff53efbaLako|r")
eq(v.usage:GetText(),"13 / 76")
anchor(f.title,"CENTER",f,"TOP",0,-18)
anchor(f.close,"RIGHT",f,"TOPRIGHT",-7,-18)
for i,key in ipairs({"bank","character","slots","restore"}) do
    local b=f.tools[key]
    size(b,28,29)
    anchor(b,"LEFT",f,"TOPLEFT",7+(i-1)*28,-18)
    size(b.Icon,16,16)
    eq(b.Icon.texture,"Interface\\AddOns\\LakoList\\Icons.tga")
    eq(b.Icon.texCoord[1],(i-1)/4)
end
size(v.search,548,28)
anchor(v.search,"TOPLEFT",f,"TOPLEFT",9,-43)
eq(v.search.clearButton:IsShown(),false)
size(v,548,441)
anchor(v,"TOPLEFT",f,"TOPLEFT",9,-78)
size(v.sidebar,136,404)
for i,cat in ipairs({"All","Reagents","Gear","Consumables","Keys","Misc","Junk"}) do
    local b=v.categories[cat]
    size(b,134,34)
    anchor(b,"TOPLEFT",v.sidebar,"TOPLEFT",1,-5-(i-1)*34)
    eq(b.total:GetText(),tostring(({10,1,2,4,1,1,3})[i]),cat)
end
size(v.freeRow,404,32)
anchor(v.freeRow,"TOPLEFT",v,"TOPLEFT",143,-1)
eq(v.freeRow.qty:GetText(),"63")
local captions={"New","Not in a layout","In a layout","Junk"}
local function checkCaption(i)
    local bar=v.bars[i]
    eq(bar.title:IsVisible(),true,captions[i])
    eq(bar.title:GetText(),captions[i])
    eq(bar.total:GetText(),tostring(({1,2,4,3})[i]))
    eq(bar.title:GetHeight(),bar:GetHeight())
    eq(bar.title:IsTruncated(),false)
    eq(26+bar.title:GetWidth()+8+bar.total:GetStringWidth()<=bar:GetWidth()-11,true)
end
for i,top in ipairs({111,166,251,396}) do
    local bar=v.bars[i]
    eq(bar:IsVisible(),true)
    size(bar,404,25)
    anchor(bar,"TOPLEFT",v,"TOPLEFT",143,78-top)
    checkCaption(i)
    bar.title:SetText("")
    bar.title:Hide()
end
ns.Draw(v)
for i,bar in ipairs(v.bars) do
    checkCaption(i)
    click(bar)
    checkCaption(i)
    click(bar)
    checkCaption(i)
end
local expected={"0:11","0:1","0:2","0:3","0:4","0:5","0:6","0:7","0:8"}
for i,y in ipairs({136,191,221,276,306,336,366,421,451}) do
    local row=v.cache[expected[i]]
    eq(row:IsVisible(),true)
    size(row,404,30)
    anchor(row,"TOPLEFT",v,"TOPLEFT",143,78-y)
    size(row.tile,24,24)
    anchor(row.title,"LEFT",row,"LEFT",38,0)
    eq(row.title.font[2],14)
    eq(row.stripe:IsShown(),i>1 and i%2==1)
    eq(row.shield:IsVisible(),i>=4 and i<=7)
    eq(row.button.Icon.texture,m.bags[0][tonumber(expected[i]:match(":(%d+)"))].iconFileID)
    eq(row.button.BattlepayItemTexture:IsShown(),false)
    eq(row.button.IconBorder:IsShown(),false)
    eq(row.button.Count:IsShown(),false)
end
eq(v.cache["0:11"].badge:GetText(),"New")
eq(v.cache["0:1"].qty:GetText(),"ilvl 62")
eq(v.cache["0:3"].qty:GetText(),"8/15")
eq(v.cache["0:4"].qty:GetText(),"5/5")
eq(v.cache["0:6"].timer:GetText(),"41m")
eq(v.cache["0:3"].qty.textColor[2],176/255)
eq(v.cache["0:4"].qty.textColor[2],239/255)
eq(v.cache["0:1"].title.textColor[3],1)
eq(v.count:GetText(),"10 items")
click(v.categories.Reagents)
eq(v.rows[1].item.name,"Red Crystal")
eq(v.bars[1].title:GetText(),"New")
eq(v.freeRow.qty:GetText(),"0","no reagent bag equipped")
eq(v.usage:GetText(),"0 / 0")
click(v.categories.All)
eq(v.cache["0:10"]:IsVisible(),false)
eq(v.freeRow.qty:GetText(),"63")
eq(v.usage:GetText(),"13 / 76")
anchor(v.count,"LEFT",v,"BOTTOMLEFT",146,18.5)
size(v.restock,136,25)
anchor(v.restock,"BOTTOMLEFT",v,"BOTTOMLEFT",0,6)
eq(v.restock.amount:GetText(),"3")
eq(plain(v.gold.text:GetText()),"1,834g 25s 46c")
click(v.gold)
eq(plain(v.gold.panel.total:GetText()),"2,659g 94s 60c")
click(f.tools.slots)
eq(v.gold.panel:IsShown(),false)
eq(f.strip:IsVisible(),true)
eq(f.strip.icons[1].count:GetText(),"13 / 16")
click(f.tools.character)
eq(f.strip:IsShown(),false)
eq(f.picker:IsVisible(),true)
v.search:SetFocus()
eq(f.picker:IsShown(),false)
v.search:SetText("potion")
m.flush()
eq(v.search.clearButton:IsVisible(),true)
eq(v.search.placeholderText:IsShown(),false)
click(v.search.clearButton)
eq(v.search:GetText(),"")
eq(v.search.placeholderText:IsShown(),true)
click(f.tools.bank)
local bank=ns.bankWindow.list
eq(#bank.rows,1,"regular bank stock must not turn into keys")
eq(bank.rows[1].count,13)
eq(bank.count:GetText(),"Read only")
eq(bank.categories.Keys.total:GetText(),"1")
local summary=bank.cache["snapshot:-1:1"]
click(summary.expand)
eq(#bank.stream,3)
for row in pairs(bank.active) do assert(not row.button and not row.saleGuard) end
click(f.tools.bank)
eq(ns.bankWindow:IsShown(),false)
click(v.cache["0:11"].expand)
eq(#v.rows,10)
eq(v.cache["0:11"].qty:GetText(),"15")
for slot=11,13 do
    local part=v.cache["stack:0:"..slot]
    eq(part:IsVisible(),true)
    eq(part.qty:GetText(),"5")
    eq(part.button:GetID(),slot)
    eq(part:GetID(),0)
end
m.clickRow(v.cache["stack:0:12"],"LeftButton")
eq(m.actions[1][3],12)
click(v.cache["0:11"].expand)
eq(v.cache["stack:0:12"]:IsVisible(),false)
m.put(1,1,3,"Elixir of the Mongoose",0,{stack=20,n=3})
m.update()
m.merchant(true)
click(v.cache["0:3"].expand)
eq(v.cache["stack:1:1"].shield:IsVisible(),true)
m.clickRow(v.cache["stack:1:1"],"RightButton")
eq(#m.actions,1,"expanded saved stack cannot be sold")
m.merchant(false)
m.put(1,1,nil)
m.update()
eq(v.cache["0:3"].expand:IsVisible(),false)
eq(v.cache["stack:1:1"]:IsVisible(),false)
local called
SlashCmdList.LAKOBAGRESTORE=function(arg) called=arg end
click(f.tools.restore)
eq(called,"","layout shortcut does not start transfers")
click(f.close)
eq(f:IsShown(),false)
print(("PASS preview dimensions, controls and stacks, %d checks"):format(checks))
