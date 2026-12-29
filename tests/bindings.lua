local m=dofile((arg[0]:match("^(.*/)") or "").."mock.lua")
local mode=arg[2]
m.seed()
if mode=="baganator" then m.baganator("baganator"):Hide() end
if mode=="opted-out" then LakoListDB={keys=false} end
if mode=="opted-in" then LakoListDB={keys=true} end

local action="TOGGLEBACKPACK"
function GetBindingAction(key,overrides)
    assert(key=="B" and overrides==false,"must inspect the saved binding")
    return action
end
function GetBindingKey(command)
    if command=="TOGGLEBACKPACK" then return "CTRL-Y",action==command and "B" or nil end
    if command=="OPENALLBAGS" then return "SHIFT-B",action==command and "B" or nil end
end
local changed=0
local set,clear=SetOverrideBindingClick,ClearOverrideBindings
function SetOverrideBindingClick(owner,priority,key,button,click)
    assert(not InCombatLockdown(),"setting a binding in combat")
    assert(key~="B" or priority,"B must take precedence over a non-priority bag override")
    set(owner,priority,key,button,click)
    changed=changed+1
    m.event("UPDATE_BINDINGS")
end
function ClearOverrideBindings(owner)
    assert(not InCombatLockdown(),"clearing a binding in combat")
    clear(owner)
    changed=changed+1
    m.event("UPDATE_BINDINGS")
end
function SetBinding() error("must not change saved bindings") end
function SaveBindings() error("must not persist an override") end
local ns=m.load(arg[1])
local function press(key)
    local binding=assert(m.overrides[key],"missing binding "..key)
    local button=assert(_G[binding[1]])
    button:Click(binding[2],true)
    button:Click(binding[2],false)
    m.flush()
end
local function visible() return ns.window and ns.window:IsVisible() end
if mode=="opted-out" then
    assert(not next(m.overrides),"explicit off setting lost")
    m.command("keys b")
elseif mode=="opted-in" then
    assert(m.overrides["SHIFT-B"] and m.overrides["CTRL-Y"],"explicit opt-in lost")
    m.command("keys b")
end
assert(m.overrides.B and not m.overrides["SHIFT-B"] and not m.overrides["CTRL-Y"])
press("B")
assert(visible() and ns.window.list:IsVisible(),"first press opens the list")
press("B")
assert(not visible(),"second press closes it")
m.anyBagOpen=true
press("B")
assert(not m.anyBagOpen and visible(),"replace open standard bags in one press")
m.fight(true)
local before=changed
m.anyBagOpen=true
press("B")
assert(m.anyBagOpen and not visible(),"combat must leave other bags alone")
action="ACTIONBUTTON1"
m.event("UPDATE_BINDINGS")
assert(changed==before)
m.fight(false)
assert(not m.overrides.B,"respect unrelated rebind after combat")
action="OPENALLBAGS"
m.event("UPDATE_BINDINGS")
press("B")
assert(visible())
press("B")
action="MACRO Custom"
m.event("UPDATE_BINDINGS")
assert(not next(m.overrides),"respect custom macro")
action=""
m.event("UPDATE_BINDINGS")
assert(m.overrides.B,"unbound B")
m.command("keys on")
assert(m.overrides.B and m.overrides["SHIFT-B"] and m.overrides["CTRL-Y"])
press("SHIFT-B")
assert(visible())
press("CTRL-Y")
assert(not visible())
m.command("keys off")
m.event("UPDATE_BINDINGS")
assert(not next(m.overrides) and LakoListDB.keys==false)
action="TOGGLEBACKPACK"
m.command("keys b")
assert(m.overrides.B and not m.overrides["SHIFT-B"] and LakoListDB.keys==nil)
ContainerFrame_AllowedToOpenBags=function() return false end
press("B")
assert(not visible())
print("PASS bag shortcut, "..mode)
