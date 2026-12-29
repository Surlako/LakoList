-- lua5.1 tests/search.lua LakoList
local dir=arg[1] or "LakoList"
Enum={ItemClass={Consumable=0},ItemBind={OnEquip=2}}
local NS={}
local advanced={}
function NS.Matches(item,query,skipSource)
    assert(not item.absent,"zero-count row reached native handler")
    if query=="" then return true end
    if item.source and not skipSource then return item.source.BGR.matchesSearch end
    if advanced[query] then return item.id==advanced[query] end
    return string.lower(item.name):find(query,1,true)~=nil
end
assert(loadfile(dir.."/Search.lua"))("LakoList",NS)
local rows={
    {item={id=1,name="Major Healing Potion",class=0,sub=1,category="Consumables",quality=1,
        source={BGR={matchesSearch=false}}},count=8,newest=6,inLayout=true,protected=true,carried=8,target=15},
    {item={id=2,name="Bear Claw",class=2,category="Gear",quality=3,itemLevel=62,
        bindType=2,bound=false},count=1,inSet=true,protected=false},
    {item={id=3,name="Bear Hide",class=4,category="Gear",quality=3,itemLevel=46,
        bindType=2,bound=true},count=1},
    {item={id=4,name="Dragonbreath Chili",class=0,sub=5,category="Consumables",
        quality=1,carried=20,target=20,inLayout=true},count=10,protected=true},
    {item={id=5,name="Starker Manatrank",class=0,sub=1,category="Consumables",quality=2,
        absent=true,cached=true,carried=0,target=5,inLayout=true},count=0},
    {item={id=6,name="Battered Shield",class=4,category="Junk",quality=0},count=1},
    {item={id=7,name="Recipe: Healing Potion",class=9,category="Misc",quality=2},count=1},
    {item={id=8,name="Arcanite Rod",category="Misc",quality=4,cached=true},count=1},
    {item={id=9,name="Trank der Stärke",class=0,sub=1,category="Consumables",quality=1},count=5},
}
local n=0
local function search(q,want)
    local got=NS.SearchRows(rows,q)
    local ids={}
    for i,r in ipairs(got) do ids[i]=r.item.id end
    local str=table.concat(ids,",")
    assert(str==want,tostring(q).." expected "..want..", got "..str)
    n=n+1
end
search(nil,"1,2,3,4,6,7,8,9")
search("   ","1,2,3,4,6,7,8,9")
search("  RARE   ","2,3")
search("rare boe","2")
search("rare set","2")
search("boe bear","2")
search("boe hide","")
search("food","4")
search("potion","1,9")
search("major healing potion","1")
search("POTION missing","1,5")
search("missing","1,5")
search("missing layout manatrank","5")
search("missing food","")
search("missing unknown","")
search("missing uncommon","5")
search("layout","1,4")
search("new","1")
search("protected","1,4")
search("new protected","1")
search("set","2")
search("gear","2,3")
search("junk","6")
search("poor","6")
search("common","1,4,9")
search("uncommon","7")
search("epic","8")
search("ilvl>=62","2")
search("ilvl > 46","2")
search("ilvl=46","3")
search("ilvl <62","3")
search("ilvl<=46 rare bear","3")
search("ilvl=0","")
search("rare ilvl>46 ilvl<63","2")
search("ilvl>","")
search("MISSING   Major HEALING","1")
search("Bear Claw","2")
search("B.*R","")
search("rod","8")
-- Existing host flags, third-party filters and combined native searches.
advanced["rare | food"]=7
advanced["#missing"]=6
advanced["name:'rare'"]=8
advanced["merchant"]=1
search("rare | food","7")
search("#missing","6")
search("name:'rare'","8")
search("merchant","")
search("protected merchant","1")
rows[1].item.source.BGR.matchesSearch=true
search("#unknown","1")
search("uncommon merchant","")
assert(NS.WantsMissing("missing"))
assert(NS.WantsMissing("new missing potion"))
assert(not NS.WantsMissing("missinglink"))
assert(not NS.WantsMissing("#missing"))
assert(not NS.WantsMissing("missing | set"))
assert(not NS.WantsMissing(nil))
assert(rows[1].item.source.BGR.matchesSearch==true and rows[5].item.absent)
print("PASS smart search ("..n.." filters and 7 invariants)")
