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
local function plain(s) return (s:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r","")) end
local function cached(id,count)
    local i=m.items[id]
    return {itemID=id,itemLink=i.link,itemCount=count or 1,iconTexture=i.icon,quality=i.quality}
end
m.characters[m.player]={money=17,details={},bankTabs={{slots={cached(2,7),cached(4),cached(3),cached(6),{}}}}}
m.characters["Alt-Realm"]={money=10000,details={},bags={{cached(2,3),cached(6),{}},{},{},{},{},{},{cached(9)}}}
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
eq(#v.rows,9)
eq(v.rows[1].item.name,"Bear Claw")
eq(v.freeRow.qty:GetText(),"3")
eq(v.rows[8].item.name,"Ash")
eq(v.categories.All.total:GetText(),"9")
eq(v.categories.Keys.total:GetText(),"2")
search("key")
eq(#v.rows,0,"name search cannot surface keys in All")
click(v.categories.Keys)
eq(#v.rows,2)
eq(v.rows[1].item.name,"A Key","keyring item with miscellaneous class")
eq(v.rows[2].item.name,"Key of Dawn","key-class item in a normal bag")
eq(v.freeRow.qty:GetText(),"3")
click(v.categories.All)
ok(not row("-2:1"):IsVisible() and not row("0:7"):IsVisible(),"no stale key buttons")
search("keys")
eq(#v.rows,0,"category filter still respects All")
search("")
local grey=m.put(1,3,10,"Rusty Key",13,{q=0})
m.event("CHAT_MSG_LOOT",LOOT_ITEM_SELF:format(grey.link))
m.update()
eq(#v.rows,9,"a new key stays out of All")
eq(v.freeRow.qty:GetText(),"2","a hidden key still occupies its slot")
eq(v.categories.Keys.total:GetText(),"3")
eq(v.categories.Junk.total:GetText(),"2","grey keys stay out of Junk")
search("new");eq(#v.rows,0)
click(v.categories.Keys)
eq(#v.rows,1)
eq(v.rows[1].item.name,"Rusty Key")
search("")
eq(#v.rows,3)
click(v.categories.All)
m.put(1,3,nil);m.update()
eq(v.freeRow.qty:GetText(),"3")
eq(row("0:4").qty:GetText(),"ilvl 62")
eq(row("0:2").qty:GetText(),"7")
eq(plain(v.gold.text:GetText()),"123g 45s 67c")
m.mouse(v.gold)
ok(plain(table.concat(GameTooltip.lines," ")):find("124g 45s 67c",1,true),"account sum with hidden alts excluded")
m.mouse(nil)
click(v.gold)
ok(v.gold.panel:IsVisible())
eq(plain(v.gold.panel.total:GetText()),"124g 45s 67c")
click(v.gold)
ok(not v.gold.panel:IsVisible())
m.money=20002;m.event("PLAYER_MONEY");m.flush()
eq(plain(v.gold.text:GetText()),"2g 00s 02c")
if mode=="category" then
    eq(ns.Style.accent[1],83/255)
    ok(ns.Style.font:find("LiberationSans-Regular.ttf",1,true),"preview font independent of external UI")
end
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
m.put(0,10,41,"Vault Key",13,{stack=10})
m.put(0,10,42,"Gate Key",13,{stack=10,n=2})
m.put(0,10,nil)
local function entry(id,count,guid)
    local i=m.items[id]
    return {itemID=id,maxStack=i.stack,count=count,bag=0,key="item:"..id,link=i.link,guid=guid}
end
LakoBagRestoreDB={activeLayoutID=1,layouts={
    {name="Raid",id=1,snapshot={entries={entry(2,10),entry(2,5),entry(40,5),entry(4,1,"two"),entry(6,1),entry(41,4),entry(42,5)}}},
    {name="Farm",id=2,snapshot={entries={entry(8,9)}}}}}
m.flush(9)
eq(v.shortages,2)
eq(#v.rows,9)
search("layout keys")
eq(#v.rows,0,"saved keys stay out of All")
click(v.categories.Keys)
eq(#v.rows,1)
ok(v.rows[1].protected,"saved key still protected in Keys")
click(v.categories.All)
search("")
m.put(0,10,42,"Gate Key",13,{stack=10,n=2})
m.update()
eq(v.shortages,2,"All excludes partial and missing keys")
click(v.categories.Keys)
eq(v.shortages,2,"Keys counts partial and missing keys")
click(v.restock)
eq(v.category,"Keys")
eq(#v.rows,2)
eq(v.rows[1].item.name,"Gate Key")
eq(v.rows[1].carried,2)
eq(v.rows[2].item.name,"Vault Key")
eq(v.rows[2].carried,0)
click(v.restock)
click(v.categories.All)
m.put(0,10,nil)
m.update()
eq(row("0:2").qty:GetText(),"8/15")
ok(row("0:2").shield:IsVisible(),"shield for saved item")
ok(row("0:5").shield:IsVisible(),"protected from layout")
ok(not row("0:4").shield:IsVisible(),"set-only duplicate")
ok(v.bars[3]:IsVisible(),"layout section")
click(v.bars[3])
ok(v.bars[3]:IsVisible() and not row("0:2"):IsVisible(),"collapsed")
eq(v.categories.All.total:GetText(),"9")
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
eq(#b.rows,3)
eq(b.rows[1].item.name,"Bear Claw")
eq(b.rows[3].item.name,"Ash")
eq(b.freeRow.qty:GetText(),"1")
eq(b.categories.Keys.total:GetText(),"1")
click(b.categories.Keys)
eq(#b.rows,1)
eq(b.rows[1].item.name,"Key of Dawn")
click(b.categories.All)
eq(#b.rows,3)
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
eq(v.rows[1].item.name,"Bear Claw")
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
    eq(v:GetHeight(),441,"slots menu does not resize the list")
    local function hasKeyring()
        for _,button in ipairs(ns.window.strip.icons) do
            if button:IsVisible() and button.info.id==-2 then return true end
        end
        return false
    end
    ok(not hasKeyring(),"keyring strip hidden in All")
    click(v.categories.Keys)
    ok(hasKeyring(),"keyring strip visible in Keys")
    click(v.categories.All)
    ok(not hasKeyring(),"keyring strip hidden again")
    click(ns.window.tools.character)
    click(ns.window.picker.choices[2])
    eq(v.owner,"Alt-Realm")
    eq(plain(v.gold.text:GetText()),"1g 00s 00c")
    eq(#v.rows,1)
    eq(v.rows[1].item.name,"Healing Potion")
    eq(v.freeRow.qty:GetText(),"1")
    click(ns.window.tools.slots)
    click(v.categories.Keys)
    eq(#v.rows,2)
    eq(v.rows[1].item.name,"A Key")
    eq(v.rows[2].item.name,"Key of Dawn")
    click(v.categories.All)
    eq(#v.rows,1)
    ok(not v.restock:IsVisible() and not v.rows[1].protected,"cached alt has no live controls")
end
print(("PASS %s, %d checks"):format(mode,n))
