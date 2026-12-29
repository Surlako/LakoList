local m=dofile((arg[0]:match("^(.*/)") or "").."mock.lua")
local mode=arg[2] or "standalone"
m.seed()
local host=mode~="standalone" and m.baganator(mode)
local n=0
local function eq(got,expect,label)
    assert(got==expect,(label or "value").." expected "..tostring(expect)..", got "..tostring(got))
    n=n+1
end
local function ok(value,label) eq(not not value,true,label) end
local function cached(id,count)
    local i=m.items[id]
    return {itemID=id,itemLink=i.link,itemCount=count or 1,iconTexture=i.icon,quality=i.quality}
end
m.characters[m.player]={money=17,details={},bankTabs={{slots={cached(2,7),cached(4),cached(3),cached(9),{}}}}}
m.characters["Alt-Realm"]={money=10000,details={},bags={{cached(2,3),{}}}}
m.characters["Quiet-Realm"]={money=900000,details={show={gold=false}}}
m.characters["Hidden-Realm"]={money=5000,details={hidden=true}}
C_EquipmentSet={GetEquipmentSetIDs=function() return {90} end,GetItemIDs=function() return {[16]=4} end,
    GetEquipmentSetInfo=function() return "Bear" end,GetItemLocations=function() error("unsupported") end}
if mode=="category" then
    EllesmereUI={ELLESMERE_GREEN={r=.23,g=.78,b=.64},GetFontPath=function() return "TestFont.ttf" end}
end
LOOT_ITEM_SELF="You receive loot: %s."
local ns=m.load(arg[1])
local function open() if host then host:Show();m.flush() else m.command("window") end end
local function close() if host then host:Hide();m.flush() else m.command("window") end end
if not host then open() end
local v=host and ns.views[host] or ns.window.list
local function search(q) v.search:SetText(q);m.flush() end
local function click(b) ok(b:IsVisible(),"visible before click");b:Click();m.flush() end
local function row(key) return v.cache[key] end
eq(#v.rows,11)
eq(v.rows[1].item.name,"A Key")
eq(v.freeRow.qty:GetText(),"3")
eq(v.rows[10].item.name,"Ash")
eq(row("0:4").qty:GetText(),"ilvl 62")
eq(row("0:2").qty:GetText(),"7")
eq(v.gold.text:GetText(),"123g 45s 67c")
m.mouse(v.gold)
ok(table.concat(GameTooltip.lines," "):find("124g 45s 67c",1,true),"account sum with hidden alts excluded")
m.mouse(nil)
m.money=20002;m.event("PLAYER_MONEY");m.flush()
eq(v.gold.text:GetText(),"2g 0s 2c")
if mode=="category" then eq(ns.Style.accent[1],.23);eq(ns.Style.font,"TestFont.ttf") end
search("rare boe ilvl>=61")
eq(#v.rows,2);eq(v.rows[1].item.name,"Bear Claw")
search("set");eq(#v.rows,2)
ok(not v.rows[1].protected and not row("0:4").shield:IsVisible(),"set-only stays unprotected")
m.merchant(true)
m.clickRow(row("0:4"),"RightButton")
eq(#m.actions,1,"native sale still available to gear set")
m.merchant(false)
search("protected");eq(#v.rows,0)
search("")
m.put(0,10,40,"Mana Potion",0,{sub=1,stack=5})
m.put(0,10,nil)
local function entry(id,count,guid)
    local i=m.items[id]
    return {itemID=id,maxStack=i.stack,count=count,bag=0,key="item:"..id,link=i.link,guid=guid}
end
LakoBagRestoreDB={activeLayoutID=1,layouts={
    {name="Raid",id=1,snapshot={entries={entry(2,10),entry(2,5),entry(40,5),entry(4,1,"two")}}},
    {name="Farm",id=2,snapshot={entries={entry(8,9)}}}}}
m.flush(9)
eq(v.shortages,2)
eq(#v.rows,11)
eq(row("0:2").qty:GetText(),"8/15")
ok(row("0:2").shield:IsVisible(),"shield for saved item")
ok(row("0:5").shield:IsVisible(),"protected from layout")
ok(not row("0:4").shield:IsVisible(),"set-only duplicate")
ok(v.bars[3]:IsVisible(),"layout section")
click(v.bars[3])
ok(v.bars[3]:IsVisible() and not row("0:2"):IsVisible(),"collapsed")
eq(v.categories.All.total:GetText(),"11")
click(v.restock)
eq(v.search:GetText(),"missing")
eq(#v.rows,2)
eq(v.rows[2].item.name,"Mana Potion")
ok(v.rows[2].item.absent,"missing item")
local ghost=row(v.rows[2].item.key)
ok(ghost.preview and not ghost.button and not ghost.saleGuard)
eq(ghost.qty:GetText(),"0/5")
m.mouse(ghost)
ok(table.concat(GameTooltip.lines," "):find("Missing  5",1,true),"missing tooltip")
m.mouse(nil)
click(v.restock)
eq(v.search:GetText(),"")
ok(not row("0:2"):IsVisible(),"remember collapse after search")
close();open()
ok(not row("0:2"):IsVisible(),"remember collapse after reopening")
click(v.bars[3])
search("protected potion")
eq(#v.rows,2,"both binding types protected")
search("missing potion")
eq(#v.rows,2,"missing zero and partial")
search("missing mana")
eq(#v.rows,1)
search("")
m.merchant(true)
m.clickRow(row("0:5"),"RightButton")
eq(#m.actions,1,"saved gear blocked")
m.clickRow(row("0:2"),"RightButton")
eq(#m.actions,1,"saved stack blocked")
m.clickRow(row("0:4"),"RightButton")
eq(#m.actions,2,"set-only duplicate still works")
m.merchant(false)
m.cooldowns["0:2"]={m.now,65,1}
m.event("BAG_UPDATE_COOLDOWN")
eq(row("0:2").timer:GetText(),"1:05")
m.tick(8)
eq(row("0:2").timer:GetText(),"57s")
m.tick(58)
ok(not row("0:2").timer:IsShown())
m.cooldowns["0:2"]={m.now,1.5,1}
m.event("BAG_UPDATE_COOLDOWN")
ok(not row("0:2").timer:IsShown(),"ignore global cooldown")
LakoBagRestoreDB.activeLayoutID=2;m.flush(9)
eq(v.shortages,1)
eq(row("0:9").qty:GetText(),"4/9")
eq(row("0:2").qty:GetText(),"7")
ok(row("0:2").shield:IsVisible(),"other layout still protected")
m.command("bank")
local b=ns.bankWindow.list
eq(#b.rows,4)
eq(b.rows[1].item.name,"A Key")
eq(b.rows[4].item.name,"Ash")
ok(not b.sectioned and not b.restock:IsVisible())
for r in pairs(b.active) do ok(not r.shield:IsVisible() and not r.timer:IsVisible() and not r.button,"read only bank") end
b.search:SetText("rare ilvl>60");m.flush()
eq(#b.rows,1)
m.command("bank")
m.event("CHAT_MSG_LOOT",LOOT_ITEM_SELF:format(m.items[2].link))
m.bags[1][1].stackCount=3;m.update()
eq(v.rows[1].item.name,"Healing Potion")
ok(row("0:2").badge:IsVisible() and row("0:2").shield:IsVisible(),"new protected")
click(v.bars[1]);ok(not row("0:2"):IsVisible())
m.event("CHAT_MSG_LOOT",LOOT_ITEM_SELF:format(m.items[3].link))
m.bags[0][3].stackCount=4;m.update()
ok(row("0:3").badge:IsVisible(),"reopen New after fresh loot")
close();open()
eq(v.rows[1].item.name,"A Key")
search("new");eq(#v.rows,0)
search("")
m.fight(true);ok(not v:IsVisible())
m.fight(false)
if not host then open() end
ok(v:IsVisible())
if host then
    for _,size in ipairs({{185,77},{250,180},{320,215},{528,420}}) do
        host.ScrollBox:SetSize(unpack(size));m.flush()
        for i=0,v.maxOffset do
            ns.Scroll(v,i)
            local total=v.freeRow:GetHeight()
            for _,bar in ipairs(v.bars) do if bar:IsVisible() then total=total+bar:GetHeight() end end
            for r in pairs(v.active) do total=total+r:GetHeight() end
            ok(total<=size[2]-25+.001,"layout fits")
        end
    end
else
    click(ns.window.tools.slots)
    eq(v:GetHeight(),394)
    click(ns.window.tools.character)
    click(ns.window.picker.choices[2])
    eq(v.owner,"Alt-Realm")
    eq(v.gold.text:GetText(),"1g 0s 0c")
    eq(#v.rows,1)
    ok(not v.restock:IsVisible() and not v.rows[1].protected,"cached alt has no live controls")
end
print(("PASS %s, %d checks"):format(mode,n))
