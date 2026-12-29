-- Lua 5.1 simulation for LakoList. Start one Lua process per scenario.
local M={frames={},timers={},actions={},log={},overrides={},characters={},items={},bags={},cooldowns={},
    now=123,money=1234567,player="Lako-Realm",combat=false,ready=true}
local function pack(...) return {n=select("#",...),...} end
local function noop() end
local function record(...) M.actions[#M.actions+1]={...} end
M.record=record
local F={}
M.frame=F
F.__index=F

local function create(kind,name,parent,template,region)
    local f=setmetatable({kind=kind,name=name,template=template,isRegion=region,
        children={},regions={},events={},scripts={},points={},attr={},shown=true,enabled=true,
        level=parent and parent:GetFrameLevel()+1 or 0,alpha=1,scale=1,_width=0,_height=0,_text=""},F)
    if name then assert(not _G[name],"duplicate frame "..name);_G[name]=f end
    if not region then M.frames[#M.frames+1]=f end
    f:SetParent(parent)
    return f
end
function F:GetName() return self.name end
function F:GetObjectType() return self.kind end
function F:IsObjectType(k) return self.kind==k end
function F:GetParent() return self.parent end
function F:GetChildren() return unpack(self.children) end
function F:GetNumChildren() return #self.children end
function F:GetRegions() return unpack(self.regions) end
function F:GetNumRegions() return #self.regions end
function F:SetParent(parent)
    if parent==self.parent then return end
    local k=self.isRegion and "regions" or "children"
    if self.parent then
        local list=self.parent[k]
        for i,v in ipairs(list) do if v==self then table.remove(list,i);break end end
    end
    self.parent=parent
    if parent then table.insert(parent[k],self) end
end
function F:CreateFontString(name,layer,template) return create("FontString",name,self,template,true) end
function F:CreateTexture(name,layer,template) return create("Texture",name,self,template,true) end
function F:CreateMaskTexture(name,layer,template) return create("MaskTexture",name,self,template,true) end
function F:SetText(value)
    local t=value==nil and "" or tostring(value)
    if self._text~=t then
        self._text=t
        if self.kind=="EditBox" then self:Run("OnTextChanged",false) end
    end
end
function F:GetText() return self._text end
function F:SetFormattedText(fmt,...) self:SetText(string.format(fmt,...)) end
function F:SetFontObject(font) self.fontObject=font end
function F:GetFontObject() return self.fontObject end
function F:SetFont(...) self.font={...};return true end
function F:GetFont() return unpack(self.font or {"Fonts/FRIZQT__.TTF",12,""}) end
function F:GetStringHeight() return self.font and self.font[2] or 12 end
function F:GetStringWidth()
    local t=self._text:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r",""):gsub("|T.-|t","  ")
    return math.floor(#t*self:GetStringHeight()*.50+.5)
end
F.GetUnboundedStringWidth=F.GetStringWidth
function F:IsTruncated() return self:GetWidth()>0 and self:GetStringWidth()>self:GetWidth() end
function F:SetTextColor(...) self.textColor={...} end
function F:GetTextColor() return unpack(self.textColor or {1,1,1,1}) end
function F:SetTexture(t) self.texture=t; return true end
function F:GetTexture() return self.texture end
function F:SetColorTexture(...) self.color={...} end
function F:SetVertexColor(...) self.vertexColor={...} end
function F:GetVertexColor() return unpack(self.vertexColor or {1,1,1,1}) end
function F:SetTexCoord(...) self.texCoord={...} end
function F:SetAtlas(a) self.atlas=a end
function F:SetDesaturated(v) self.desat=v end
for _,suffix in ipairs({"NormalTexture","PushedTexture","HighlightTexture","DisabledTexture","CheckedTexture"}) do
    local name="_"..suffix
    F["Set"..suffix]=function(self,value)
        if value==nil or type(value)=="table" then self[name]=value;return end
        self[name]=self[name] or self:CreateTexture()
        self[name]:SetTexture(value)
    end
    F["Get"..suffix]=function(self) return self[name] end
end
function F:GetScript(k) return self.scripts[k] end
function F:SetScript(k,fn) self.scripts[k]=fn end
function F:HookScript(k,fn)
    local old=self.scripts[k]
    self.scripts[k]=old and function(...) old(...);fn(...) end or fn
end
function F:Run(k,...) if self.scripts[k] then return self.scripts[k](self,...) end end
function F:RegisterEvent(e) self.events[e]=true end
F.RegisterUnitEvent=F.RegisterEvent
function F:UnregisterEvent(e) self.events[e]=nil end
function F:IsEventRegistered(e) return self.events[e]==true end
function F:UnregisterAllEvents() self.events={} end
function F:IsShown() return self.shown end
function F:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
local function visibility(f,event)
    local children={}
    for _,c in ipairs(f.children) do if c.shown then children[#children+1]=c end end
    f:Run(event)
    for _,child in ipairs(children) do if child.shown then visibility(child,event) end end
end
function F:SetShown(v)
    v=not not v
    if self.shown==v then return end
    self.shown=v
    if not self.parent or self.parent:IsVisible() then visibility(self,v and "OnShow" or "OnHide") end
end
function F:Show() self:SetShown(true) end
function F:Hide() self:SetShown(false) end
function F:SetEnabled(v) self.enabled=not not v end
function F:IsEnabled() return self.enabled end
function F:Enable() self:SetEnabled(true) end
function F:Disable() self:SetEnabled(false) end
function F:EnableMouse(v) self.mouse=v end
function F:IsMouseEnabled() return self.mouse end
function F:IsMouseOver() return M.hover==self end
function F:SetFocus() M.focus=self;self:Run("OnEditFocusGained") end
function F:HasFocus() return M.focus==self end
function F:ClearFocus() if M.focus==self then M.focus=nil;self:Run("OnEditFocusLost") end end
function F:RegisterForClicks(...) self.clicks={...} end
function F:GetRegisteredClicks() return unpack(self.clicks or {"LeftButtonUp"}) end
function F:SetHitRectInsets(...) self.insets={...} end
function F:GetHitRectInsets() return unpack(self.insets or {0,0,0,0}) end
function F:Click(button,down)
    if not self.enabled then return end
    button=button or "LeftButton"
    if self.clicks then
        local which=down and "Down" or "Up"
        local registered=false
        for _,k in ipairs(self.clicks) do if k==button..which or k=="Any"..which or k==button then registered=true end end
        if not registered then return end
    end
    self:Run("PreClick",button,down)
    self:Run("OnClick",button,down)
    self:Run("PostClick",button,down)
end
function F:SetSize(w,h)
    if self._width==w and self._height==h then return end
    self._width,self._height=w,h
    self:Run("OnSizeChanged",w,h)
    for obj in pairs(self.attachedSize or {}) do if obj.allPoints==self then obj:SetSize(w,h) end end
end
function F:GetSize() return self._width,self._height end
function F:SetWidth(w) self:SetSize(w,self._height) end
function F:SetHeight(h) self:SetSize(self._width,h) end
function F:GetWidth() return self._width end
function F:GetHeight() return self._height end
function F:SetPoint(anchor,ref,relative,x,y)
    if type(ref)=="number" then x,y,ref,relative=ref,relative,self.parent,anchor
    elseif type(relative)=="number" then x,y,relative=relative,x,anchor end
    if type(ref)=="string" then ref=_G[ref] end
    local p={anchor,ref or self.parent,relative or anchor,x or 0,y or 0}
    for i,old in ipairs(self.points) do if old[1]==anchor then self.points[i]=p;return end end
    self.points[#self.points+1]=p
end
function F:ClearAllPoints()
    self.points={}
    if self.allPoints then self.allPoints.attachedSize[self]=nil;self.allPoints=nil end
end
function F:SetAllPoints(ref)
    self:ClearAllPoints()
    ref=ref or self.parent
    self:SetPoint("TOPLEFT",ref)
    self:SetPoint("BOTTOMRIGHT",ref)
    if ref then
        self.allPoints=ref
        ref.attachedSize=ref.attachedSize or {}
        ref.attachedSize[self]=true
        self:SetSize(ref:GetSize())
    end
end
function F:GetPoint(i) local p=self.points[i or 1];if p then return unpack(p,1,5) end end
function F:GetNumPoints() return #self.points end
function F:GetLeft() return self.leftX or 0 end
function F:GetBottom() return self.bottomY or 0 end
function F:GetTop() return self:GetBottom()+self:GetHeight() end
function F:GetRight() return self:GetLeft()+self:GetWidth() end
function F:GetCenter() return self:GetLeft()+self:GetWidth()/2,self:GetBottom()+self:GetHeight()/2 end
function F:GetRect() return self:GetLeft(),self:GetBottom(),self:GetWidth(),self:GetHeight() end
function F:GetScale() return self.scale end
function F:GetEffectiveScale() return self.scale*(self.parent and self.parent:GetEffectiveScale() or 1) end
function F:SetScale(v) self.scale=v end
function F:GetAlpha() return self.alpha end
function F:SetAlpha(a) self.alpha=a end
function F:GetFrameLevel() return self.level end
function F:SetFrameLevel(l) self.level=l end
function F:GetFrameStrata() return self.strata or "MEDIUM" end
function F:SetFrameStrata(s) self.strata=s end
function F:SetAttribute(k,v) self.attr[k]=v end
function F:GetAttribute(k) return self.attr[k] end
function F:SetID(id) self.id=id end
function F:GetID() return self.id or 0 end
function F:SetChecked(v) self.checked=not not v end
function F:GetChecked() return self.checked end
function F:SetScrollChild(c) self.scrollChild=c end
function F:GetScrollChild() return self.scrollChild end
function F:SetVerticalScroll(v) self.scroll=v end
function F:GetVerticalScroll() return self.scroll or 0 end
function F:GetVerticalScrollRange() return math.max(0,(self.scrollChild and self.scrollChild:GetHeight() or 0)-self:GetHeight()) end
function F:SetBackdropColor(...) self.bgColor={...} end
function F:SetBackdropBorderColor(...) self.border={...} end
function F:SetOwner(f,a) self.owner,self.anchor,self.lines=f,a,{} end
function F:GetOwner() return self.owner end
function F:IsOwned(f) return self.owner==f end
function F:ClearLines() self.lines={};self._text="" end
function F:AddLine(t) table.insert(self.lines,t) end
function F:AddDoubleLine(l,r) self:AddLine(l.." "..r) end
function F:NumLines() return #self.lines end
function F:SetBagItem(b,s) self.lastBagItem={b,s};self:Show() end
function F:SetHyperlink(link) self.link=link;self:Show() end
function F:SetItemByID(id) self.tooltipID=id;self:Show() end
function F:SetCooldown(start,duration,rate) self.cooldown={start,duration,rate} end
function F:Clear() self.cooldown=nil end
function F:SetHasItem(v) self.hasItem=v end
function F:SetItemButtonQuality(...) self.itemQuality={...} end
function F:SetReadable(v) self.readable=v end
function F:SetItemDetails(data)
    self.BGR=data
    self.icon:SetTexture(data.iconTexture)
    SetItemButtonCount(self,data.itemCount)
end
function F:SetButtonState(v) self.state=v end
function F:GetButtonState() return self.state or "NORMAL" end
function F:IsProtected() return false end
for name in string.gmatch([[EnableMouseWheel SetClampedToScreen SetMovable RegisterForDrag StartMoving StopMovingOrSizing
    SetToplevel SetTopLevel SetAutoFocus SetTextInsets SetMaxLetters SetWordWrap SetNonSpaceWrap SetJustifyH SetJustifyV
    SetShadowOffset SetShadowColor SetSpacing SetMaxLines SetIndentedWordWrap SetDrawLayer SetBackdrop SetResizable
    SetResizeBounds SetMinResize SetMaxResize SetMouseClickEnabled SetMouseMotionEnabled SetClipsChildren SetAllPointsInternal
    SetBlendMode SetRotation SetSnapToPixelGrid SetTexelSnappingBias SetHorizTile SetVertTile SetColorRGB SetPropagateKeyboardInput
    EnableKeyboard SetUserPlaced SetIgnoreParentAlpha SetIgnoreParentScale SetPassThroughButtons SetFlattensRenderLayers
    Raise Lower BGRUpdateCooldown UpdateTextures SetHideCountdownNumbers SetDrawSwipe SetDrawEdge SetDrawBling SetSwipeColor
    SetNormalFontObject SetDisabledFontObject SetHighlightFontObject SetHighlightColor SetFontString SetButtonAtlas SetAtlasSize
    SetAllPointsInsecure SetVertexColorFromBoolean SetPropagateMouseClicks SetShownWithoutAnimation]],"%S+") do F[name]=noop end

function CreateFrame(kind,name,parent,template)
    local f=create(kind,name,parent,template,false)
    if kind=="ItemButton" then
        f.icon=f:CreateTexture(nil,"ARTWORK");f.Icon=f.icon
        f.Count=f:CreateFontString(nil,"OVERLAY")
        f.Cooldown=create("Cooldown",nil,f)
        f:RegisterForClicks("LeftButtonUp","RightButtonUp")
        f:SetScript("OnEnter",function(self)
            GameTooltip:SetOwner(self,"ANCHOR_RIGHT");GameTooltip:SetBagItem(self:GetParent():GetID(),self:GetID())
        end)
        f:SetScript("OnLeave",function(self) if GameTooltip:IsOwned(self) then GameTooltip:Hide() end end)
        f:SetScript("OnClick",function(self,button) record("ItemClick",self:GetParent():GetID(),self:GetID(),button) end)
        f:SetScript("OnDragStart",function(self) record("ItemDrag",self:GetParent():GetID(),self:GetID()) end)
    end
    return f
end
UIParent=CreateFrame("Frame","UIParent")
UIParent:SetSize(1920,1080)
GameTooltip=CreateFrame("GameTooltip","GameTooltip",UIParent)
GameTooltip:ClearLines();GameTooltip:Hide()
MerchantFrame=CreateFrame("Frame","MerchantFrame",UIParent)
MerchantFrame:Hide()
MerchantFrame.selectedTab=1
BankFrame=CreateFrame("Frame","BankFrame",UIParent);BankFrame:Hide()
function M.event(e,...)
    for i=1,#M.frames do
        local f=M.frames[i]
        if f.events[e] then f:Run("OnEvent",e,...) end
    end
end
function M.mouse(f)
    if M.hover==f then return end
    local old=M.hover;M.hover=f
    if old then old:Run("OnLeave") end
    if f then f:Run("OnEnter") end
end
function M.tick(dt)
    dt=dt or .1
    M.now=M.now+dt
    local timers=M.timers;M.timers={}
    for _,timer in ipairs(timers) do
        if not timer.cancelled then
            if timer.at<=M.now then
                timer.fn(timer)
                if timer.period and not timer.cancelled then timer.at=M.now+timer.period;M.timers[#M.timers+1]=timer end
            else M.timers[#M.timers+1]=timer end
        end
    end
    for i=1,#M.frames do
        local f=M.frames[i]
        if f:IsVisible() then f:Run("OnUpdate",dt) end
    end
end
function M.flush(n) for _=1,n or 4 do M.tick() end end
function GetTime() return M.now end
function InCombatLockdown() return M.combat end
local function timer(delay,fn,period)
    local t={at=M.now+delay,fn=fn,period=period}
    function t:Cancel() self.cancelled=true end
    function t:IsCancelled() return self.cancelled==true end
    table.insert(M.timers,t)
    return t
end
C_Timer={After=function(d,fn) timer(d,function() fn() end) end,NewTimer=timer,NewTicker=function(d,fn) return timer(d,fn,d) end}
function hooksecurefunc(obj,name,hook)
    if type(obj)=="string" then obj,name,hook=_G,obj,name end
    local fn=assert(obj[name],"missing hook target: "..name)
    obj[name]=function(...)
        local ret=pack(fn(...));hook(...);return unpack(ret,1,ret.n)
    end
end
function wipe(t) for k in pairs(t) do t[k]=nil end;return t end
table.wipe=wipe
STANDARD_TEXT_FONT="Fonts/FRIZQT__.TTF"
UISpecialFrames={}
SlashCmdList={}
DEFAULT_CHAT_FRAME={AddMessage=function(_,s) table.insert(M.log,s) end}
M.errors={}
UIErrorsFrame={AddMessage=function(_,s) table.insert(M.errors,s) end}
for _,k in ipairs({"GameFontHighlight","GameFontNormal","GameFontHighlightSmall","GameFontNormalSmall","GameFontNormalLarge"}) do
    _G[k]=create("Font",nil,nil,nil,true)
end
function GetScreenWidth() return UIParent:GetWidth() end
function GetScreenHeight() return UIParent:GetHeight() end
function UnitName() return "Lako" end
function UnitGUID() return "Player-111-AB" end
function UnitClass() return "Druid","DRUID",11 end
function GetRealmName() return "Realm" end
function GetLocale() return "enUS" end
function GetMoney() return M.money end
function GetCoinTextureString(money) return string.format("%dg %ds %dc",math.floor(money/10000),math.floor(money/100)%100,money%100) end
GetMoneyString=GetCoinTextureString
C_CurrencyInfo={GetCoinTextureString=GetCoinTextureString}
function IsShiftKeyDown() return not not M.shift end
function IsControlKeyDown() return not not M.ctrl end
function IsAltKeyDown() return not not M.alt end
function IsModifiedClick(key)
    if key=="CHATLINK" then return not not M.shift end
    if key=="DRESSUP" then return not not M.ctrl end
    return not not (M.shift or M.ctrl or M.alt)
end
function HandleModifiedItemClick(link) record("ModifiedItemClick",link);return true end
function IsMouseButtonDown() return not not M.mouseDown end
function GetCursorInfo() if M.cursor then return "item",M.cursor end end
function CursorHasItem() return not not M.cursor end
function GetCursorPosition() return M.cursorX or 720,M.cursorY or 432 end
function ContainerFrame_AllowedToOpenBags() return true end
function IsAnyBagOpen() return M.anyBagOpen end
function CloseAllBags() M.anyBagOpen=false end
function GetBindingKey(cmd) return ({TOGGLEBACKPACK="B",OPENALLBAGS="SHIFT-B"})[cmd] end
function SetOverrideBindingClick(owner,priority,key,button,click) M.overrides[key]={button,click} end
function ClearOverrideBindings() wipe(M.overrides) end
function SetItemButtonCount(b,n) b.Count:SetText(n and n>1 and n or "");b.Count:SetShown(n and n>1) end
function SetItemButtonDesaturated(b,v) b.icon:SetDesaturated(v) end
function strtrim(s) return (s:gsub("^%s+",""):gsub("%s+$","")) end
strlower=string.lower
strupper=string.upper
format=string.format
tinsert=table.insert
tremove=table.remove
floor=math.floor
ceil=math.ceil
LOOT_ITEM_SELF="You receive loot: %s."
LOOT_ITEM_SELF_MULTIPLE="You receive loot: %sx%d."
C_AddOns={IsAddOnLoaded=function(addon)
    if addon=="LakoBagRestore" then return LakoBagRestoreDB~=nil end
    return _G[addon]~=nil
end}
IsAddOnLoaded=C_AddOns.IsAddOnLoaded
ITEM_QUALITY_COLORS={}
for i=0,8 do ITEM_QUALITY_COLORS[i]={r=i/8,g=.5,b=.6} end
Enum={ItemClass={},ItemQuality={Poor=0},ItemBind={OnEquip=2},BagIndex={Keyring=-2,ReagentBag=5,Backpack=0}}
M.sizes={[0]=10,[1]=4,[2]=0,[3]=0,[4]=0,[5]=5,[-2]=8}
M.alts={{character="Lako",realmNormalized="Realm",bags=77},{character="Kit",realmNormalized="Realm",bags=4,bank=5},
    {character="Anu",realmNormalized="Far",mail=2,equipped=1,auctions=2,void=4},{character="Zed",realmNormalized="Realm",bags=1}}
function M.put(bag,slot,id,name,class,opt)
    opt=opt or {}
    M.bags[bag]=M.bags[bag] or {}
    if not id then M.bags[bag][slot]=nil;return end
    local item={id=id,name=name,class=class,sub=opt.sub or 0,level=opt.level or opt.itemLevel or 45,bindType=opt.bindType or 0,
        quality=opt.q or 1,stack=opt.stack or 1,icon=opt.icon or id+10000,equip=opt.equip or "",
        crafting=opt.crafting,missing=opt.missing,link=opt.link or ("|Hitem:"..id.."|h["..name.."]|h"),price=opt.price or 0}
    M.items[id]=item
    local raw={itemID=id,stackCount=opt.n or 1,iconFileID=item.icon,quality=item.quality,isBound=opt.bound,
        isLocked=opt.locked,guid=opt.guid}
    if not opt.missing then raw.hyperlink=item.link end
    M.bags[bag][slot]=raw
    return item,raw
end
function M.seed()
    M.put(0,1,1,"Zircon",7,{stack=20,n=3})
    M.put(0,2,2,"Healing Potion",0,{sub=1,stack=5,n=5})
    M.put(0,3,3,"Ash",7,{q=0,stack=20,n=3})
    M.put(0,4,4,"Bear Claw",2,{q=3,level=62,bindType=2,equip="INVTYPE_WEAPON",guid="one"})
    M.put(0,5,4,"Bear Claw",2,{q=3,level=62,bindType=2,equip="INVTYPE_WEAPON",guid="two"})
    M.put(0,6,5,"Battered Shield",4,{q=0,equip="INVTYPE_SHIELD"})
    M.put(0,7,6,"Key of Dawn",13)
    M.put(0,8,7,"Recipe",9)
    M.put(0,9,8,"Dynamite",7,{stack=20,n=4,sub=2})
    M.put(1,1,2,"Healing Potion",0,{sub=1,stack=5,n=2})
    M.put(1,2,2,"Healing Potion",0,{sub=1,stack=5,n=1,bound=true})
    M.put(5,1,1,"Zircon",7,{stack=20,n=2})
    M.put(-2,1,9,"A Key",15)
end
C_Container={}
function C_Container.GetContainerNumSlots(bag) return M.sizes[bag] or 0 end
function C_Container.GetContainerItemInfo(b,s) return (M.bags[b] or {})[s] end
function C_Container.GetContainerItemID(b,s) return (C_Container.GetContainerItemInfo(b,s) or {}).itemID end
function C_Container.GetContainerItemLink(b,s) return (C_Container.GetContainerItemInfo(b,s) or {}).hyperlink end
function C_Container.GetContainerItemCooldown(b,s) return unpack(M.cooldowns[b..":"..s] or {0,0,1}) end
function C_Container.GetContainerNumFreeSlots(b)
    local free=M.sizes[b] or 0
    for _ in pairs(M.bags[b] or {}) do free=free-1 end
    return free,0
end
function C_Container.PickupContainerItem(...) record("Pickup",...) end
function C_Container.UseContainerItem(...) record("Use",...) end
function C_Container.SortBags() record("SortBags") end
function C_Container.SplitContainerItem(...) record("Split",...) end
GetContainerItemCooldown=C_Container.GetContainerItemCooldown
ItemLocation={}
function ItemLocation:CreateFromBagAndSlot(b,s) return {bagID=b,slotIndex=s} end
local function info(id)
    if type(id)=="string" then id=tonumber(id:match("item:(%d+)")) end
    if type(id)=="table" then id=C_Container.GetContainerItemID(id.bagID,id.slotIndex) end
    return M.items[id]
end
C_Item={}
function C_Item.GetItemInfo(id)
    local i=info(id)
    if not i or i.missing then return end
    return i.name,i.link,i.quality,i.level,1,"Class","Subclass",i.stack,i.equip,i.icon,i.price,i.class,i.sub,i.bindType,0,0,i.crafting
end
function C_Item.GetItemInfoInstant(id)
    local i=info(id)
    if not i then return end
    return i.id,"Class","Subclass",i.equip,i.icon,i.class,i.sub
end
function C_Item.GetDetailedItemLevelInfo(id)
    local i=info(id)
    if i and not i.missing then return i.level,false,i.level end
end
function C_Item.GetItemGUID(loc) return (C_Container.GetContainerItemInfo(loc.bagID,loc.slotIndex) or {}).guid end
function C_Item.GetItemID(loc) return C_Container.GetContainerItemID(loc.bagID,loc.slotIndex) end
function C_Item.GetItemLink(loc) return C_Container.GetContainerItemLink(loc.bagID,loc.slotIndex) end
function C_Item.GetItemIconByID(id) return (info(id) or {}).icon end
function C_Item.GetCurrentItemLevel(loc) return C_Item.GetDetailedItemLevelInfo(loc) end
function C_Item.DoesItemExist(loc) return C_Item.GetItemID(loc)~=nil end
function C_Item.IsBound(loc) return (C_Container.GetContainerItemInfo(loc.bagID,loc.slotIndex) or {}).isBound end
function C_Item.IsEquippableItem(id) return (info(id) or {equip=""}).equip~="" end
C_Item.RequestLoadItemDataByID=noop
C_TooltipInfo={GetHyperlink=function() return {lines={}} end,GetBagItem=function() return {lines={}} end}
GetItemInfo,GetItemInfoInstant=C_Item.GetItemInfo,C_Item.GetItemInfoInstant
GetDetailedItemLevelInfo=C_Item.GetDetailedItemLevelInfo
IsEquippableItem=C_Item.IsEquippableItem
local function registry()
    local t={}
    function t:RegisterCallback(event,fn,owner)
        self[event]=self[event] or {}
        table.insert(self[event],{fn,owner})
    end
    function t:TriggerEvent(event,...)
        for _,h in ipairs(self[event] or {}) do h[1](h[2],...) end
    end
    function t:UnregisterCallback(event,owner)
        for i=#(self[event] or {}),1,-1 do if self[event][i][2]==owner then table.remove(self[event],i) end end
    end
    return t
end
M.registry=registry
Syndicator={
    API={GetCurrentCharacter=function() return M.player end,
        GetCharacter=function(owner) return M.characters[owner] end,
        GetAllCharacters=function()
            local names={}
            for name in pairs(M.characters) do names[#names+1]=name end
            return names
        end,
        GetContainerNumSlots=C_Container.GetContainerNumSlots,IsReady=function() return M.ready end,
        GetInventoryInfo=function() return {characters=M.alts,guilds={{count=100}}} end},
    Constants={AllBagIndexes={0,1,2,3,4,5,-2}},
    Search={GetBaseInfo=function(d) return d end,CheckItem=function(d,q)
        if M.match then return M.match(d,q) end
        return d.itemLink:lower():find(q,1,true)~=nil
    end},CallbackRegistry=registry()
}
Syndicator.API.GetByCharacterFullName=Syndicator.API.GetCharacter
function M.hostFrame(kind)
    local host=CreateFrame("Frame",nil,UIParent)
    host:SetSize(550,530)
    host.ScrollBox=CreateFrame("Frame",nil,host);host.ScrollBox:SetSize(528,420)
    host.ScrollBar=CreateFrame("Frame",nil,host);host.ScrollBar:Hide()
    host.SearchWidget=CreateFrame("Frame",nil,host)
    host.SearchWidget.SearchBox=CreateFrame("EditBox",nil,host.SearchWidget)
    host.Container=CreateFrame("Frame",nil,host)
    local layout=CreateFrame("Frame",nil,host.Container)
    layout.buttons={}
    if kind=="category" then host.LiveLayouts={layout} else host.Container.BagLive=layout end
    host.mockLayout=layout
    function host:UpdateForCharacter(key,live) self.lastCharacter,self.isLive=key,live end
    host:UpdateForCharacter(Syndicator.API.GetCurrentCharacter(),true)
    function host:CombineStacksAndSort(reverse) record("Sort",reverse) end
    function host:ToggleBank() record("Bank") end
    function host:ToggleGuildBank() record("Guild") end
    function host:ToggleBagSlots() record("Slots") end
    function host:Transfer() record("Transfer") end
    return host
end
function M.baganator(kind)
    local host=M.hostFrame(kind)
    M.host=host
    M.listeners,M.regions={},{}
    M.skins={{region=host,regionType="ButtonFrame",tags={"backpack"}},
       {region=M.hostFrame(),regionType="ButtonFrame",tags={"bank"}}}
    local events=registry()
    BaganatorRetailLiveContainerItemButtonMixin={}
    Baganator={CallbackRegistry=events,Skins={AddFrame=noop},API={
        Skins={GetAllFrames=function() return M.skins end,
            RegisterListener=function(fn) table.insert(M.listeners,fn) end},
        RegisterRegion=function(label,id,view,side,button)
            M.regions[id]={label=label,view=view,side=side,button=button}
            button:SetParent(host)
            if id=="lakolist" then M.dock=button end
        end,
        RequestLayoutUpdate=function() M.layoutRequests=(M.layoutRequests or 0)+1 end
    }}
    events:RegisterCallback("BagShow",function(_,key)
        host:Show();host:UpdateForCharacter(key or M.player,key==nil or key==M.player)
    end)
    events:RegisterCallback("BagHide",function() host:Hide() end)
    events:RegisterCallback("CharacterSelect",function(_,key) host:UpdateForCharacter(key,key==M.player) end)
    return host
end
function M.load(dir)
    M.ns={}
    dir=dir or "LakoList"
    for line in io.lines(dir.."/LakoList.toc") do
        local file=line:match("^%s*([^#%s]+%.lua)%s*$")
        if file then assert(loadfile(dir.."/"..file:gsub("\\","/")))("LakoList",M.ns) end
    end
    M.event("ADDON_LOADED","LakoList")
    M.event("PLAYER_LOGIN")
    M.flush()
    return M.ns
end
function M.command(msg) SlashCmdList.LAKOLIST(msg or "");M.flush() end
function M.fight(on) M.combat=on;M.event(on and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED");M.flush() end
function M.update() M.event("BAG_UPDATE_DELAYED");M.flush() end
function M.merchant(on)
    MerchantFrame:SetShown(on)
    M.event(on and "MERCHANT_SHOW" or "MERCHANT_CLOSED");M.flush()
end
function M.clickRow(row,key)
    local guard=row.saleGuard
    local b=guard and guard:IsVisible() and guard or row.button
    assert(b and b:IsVisible(),"no visible target for row")
    key=key or "LeftButton"
    b:Run("OnMouseDown",key)
    b:Run("OnMouseUp",key)
    b:Click(key)
end
return M
