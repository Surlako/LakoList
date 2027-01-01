-- Simulate the public EllesmereUI skin dispatcher independently of its internals.
local m=dofile((arg[0]:match("^(.*/)") or "").."mock.lua")
local mode=arg[2]
m.seed()
local host=mode=="late" and m.baganator("baganator")
local font,flags,accent="TestSkin.ttf","OUTLINE",{.32,.56,.98}
local skin,callbacks,targets={},{},{}
local function record(kind,frame,options)
    targets[frame]=targets[frame] or {}
    targets[frame][kind]=options or true
    -- The public primitives fade a frame's texture regions, including
    -- custom art directly on the frame. Labels and child frames survive.
    for _,region in ipairs({frame:GetRegions()}) do
        if region:IsObjectType("Texture") then region:SetAlpha(0) end
    end
end
function skin.Shell(f,options) record("shell",f,options) end
function skin.Panel(f) record("panel",f) end
function skin.Button(f) record("button",f) end
function skin.EditBox(f) record("edit",f) end
function skin.CloseButton(f) record("close",f) end
function skin.GetFont() return font,flags end
function skin.GetAccentColor() return unpack(accent) end
function skin.OnLooksChanged(fn) callbacks[#callbacks+1]=fn end

local activate,loggedIn,registrations=nil,false,0
EllesmereUI={}
function EllesmereUI.RegisterSkin(name,fn)
    registrations=registrations+1
    if name=="LakoList" then activate=fn end
    if mode=="login" and loggedIn then fn(skin) end
end
local driver=CreateFrame("Frame")
driver:RegisterEvent("PLAYER_LOGIN")
driver:SetScript("OnEvent",function()
    loggedIn=true
    if mode=="login" and activate then activate(skin) end
end)

local ns=m.load(arg[1])
m.command("window")
m.command("bank")
local bag,bank=ns.window,ns.bankWindow
assert(registrations==1 and activate,"register LakoList once")
assert(bag:IsVisible() and bank:IsVisible())
if mode~="login" then
    assert(not next(targets) and #callbacks==0,"wait for EllesmereUI to enable the skin")
    assert(bag.title:GetFont():find("LiberationSans",1,true),"bundled fallback font")
    if mode=="late" then
        activate(skin)
        m.flush()
    end
end

local function checkAccent(label)
    local r,g,b=label:GetTextColor()
    assert(r==accent[1] and g==accent[2] and b==accent[3],"stale accent on "..label:GetText())
end
local function checkLooks()
    for i=1,3 do assert(ns.Style.accent[i]==accent[i],"read current accent") end
    for _,frame in ipairs({bag,bank}) do
        local shell=targets[frame] and targets[frame].shell
        assert(type(shell)=="table" and shell.bottomBar==frame.list.footer,"window shell with footer")
        assert(targets[frame.close] and targets[frame.close].close,"window close button")
        assert(targets[frame.list.sidebar].panel and targets[frame.picker].panel,"sidebar and picker")
        assert(frame.close.Icon:GetAlpha()==0,"no duplicate X under the skinned close button")
        local search=targets[frame.list.search]
        assert(search and search.edit,"window search field")
        assert(frame.list.search.glass:GetAlpha()==1,"retain the search icon")
        local r,g,b=frame.tools.character.Icon:GetVertexColor()
        assert(r==accent[1] and g==accent[2] and b==accent[3],"toolbar accent")
        local selected=frame.list.categories[frame.list.category].title
        local path,_,outline=selected:GetFont()
        assert(path==font and outline==flags,"apply skin font and flags to existing labels")
        checkAccent(selected)
        checkAccent(frame.list.freeRow.title)
        checkAccent(frame.list.freeRow.qty)
    end
    assert(targets[bag.list.restock].button)
    checkAccent(bag.list.restock.text)
end
local function looksChanged()
    assert(#callbacks>0,"subscribe to appearance changes")
    for _,fn in ipairs(callbacks) do fn() end
    m.flush()
    if not m.combat then checkLooks() end
end
if mode~="disabled" then
    checkLooks()
    bag.list.categories.Reagents:Click()
    bag.list.search:SetText("zircon")
    m.flush()
    flags=""  -- Flags can change while the font file and size stay the same.
    looksChanged()
    font,accent="Changed.ttf",{.93,.48,.21}
    looksChanged()
    assert(bag.list.category=="Reagents" and bag.list.search:GetText()=="zircon","preserve filters")
    assert(#bag.list.rows==1 and bag.list.rows[1].item.name=="Zircon")

    -- Combat closes both windows. Apply pending changes safely when combat ends.
    m.fight(true)
    local previous=bag.list.freeRow.title:GetTextColor()
    accent={.17,.82,.39}
    looksChanged()
    assert(bag.list.freeRow.title:GetTextColor()==previous,"defer changes in combat")
    m.fight(false)
    m.command("window")
    m.command("bank")
    checkLooks()
end

if host then
    assert(ns.views[host]:IsVisible(),"exercise the docked list")
    assert(not targets[host] and not targets[host.SearchWidget.SearchBox],"leave Baganator controls alone")
end
for target in pairs(targets) do
    assert(not target:IsObjectType("ItemButton"),"leave native item buttons alone")
end
local row=assert(next(bag.list.active))
m.clickRow(row)
assert(m.actions[#m.actions][1]=="ItemClick","native click still works")
bank.close:Click()
assert(not bank:IsVisible() and bag:IsVisible(),"close the bank independently")
print("skin "..mode.." passed")
