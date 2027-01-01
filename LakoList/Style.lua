local _, NS=...
local folder="Interface\\AddOns\\LakoList\\"
local function rgb(hex)
    return {tonumber(hex:sub(1,2),16)/255,tonumber(hex:sub(3,4),16)/255,tonumber(hex:sub(5,6),16)/255}
end
local S={
    rgb=rgb, text=rgb("eeeeee"), muted=rgb("aaaaaa"), accent=rgb("0cd29d"), gold=rgb("ffda6f"),
    bg=rgb("141414"), header=rgb("050505"), edge=rgb("333333"), hover={1,1,1,.08},
    menu=rgb("141414"), selected={1,1,1,.1},
    count=rgb("a3a3a3"), line={1,1,1,.03}, missing=rgb("ffb063"), level=rgb("abbacc"),
    quality={[0]=rgb("9b9b9b"),[1]=rgb("f2f3f4"),[2]=rgb("53e74d"),[3]=rgb("42a5ff")},
    -- All measurements are WoW UI units. Leave the dock's outside frame to Baganator.
    width=566, height=520, inset=9, headerHeight=25, listTop=63, listWidth=548, listHeight=456,
    footer=32, side=136, gap=6, row=30, empty=32,
}
NS.Style=S

-- EUI can activate before the first bag opens or after the views exist.
-- Only hand it our own chrome. Item buttons keep their native templates.
local skin,waiting,dirty
local fonts,accents={},{}
local function call(method,...)
    if skin and type(skin[method])=="function" then return pcall(skin[method],...) end
end
function S.Attach(frame,method,options)
    if waiting then
        waiting[frame]={method,options}
    elseif skin then
        call(method,frame,options)
    end
end
function S.Accent(region,method)
    if waiting or skin then accents[region]=method end
    region[method](region,S.accent[1],S.accent[2],S.accent[3],1)
end
function S.Flush()
    if not dirty or InCombatLockdown() then return end
    dirty=false
    local ok,path,flags=call("GetFont")
    if ok and type(path)=="string" and path~="" then
        S.font,S.bold,S.flags=path,path,type(flags)=="string" and flags or ""
        for region in pairs(fonts) do S.Font(region,region.lakoFontSize,region.lakoBold) end
    end
    local got,r,g,b=call("GetAccentColor")
    if got and type(r)=="number" and type(g)=="number" and type(b)=="number" then
        S.accent[1],S.accent[2],S.accent[3]=r,g,b
        for region,method in pairs(accents) do region[method](region,r,g,b,1) end
    end
    if waiting then
        for frame,args in pairs(waiting) do call(args[1],frame,args[2]) end
        waiting=nil
    end
    NS.QueueRefresh()
end
local function updateLooks()
    dirty=true
    S.Flush()
end
function S.Init()
    local locale=GetLocale and GetLocale()
    if locale~="zhCN" and locale~="zhTW" and locale~="koKR" then
        S.font=folder.."LiberationSans-Regular.ttf"
        S.bold=folder.."LiberationSans-Bold.ttf"
    end
    if EllesmereUI and type(EllesmereUI.RegisterSkin)=="function" then
        waiting={}
        pcall(EllesmereUI.RegisterSkin,"LakoList",function(api)
            if skin or type(api)~="table" then return end
            skin=api
            call("OnLooksChanged",updateLooks)
            updateLooks()
        end)
    end
end
local function byte(x) return math.floor(x*255+.5) end
function S.AccentCode()
    return ("|cff%02x%02x%02x"):format(byte(S.accent[1]),byte(S.accent[2]),byte(S.accent[3]))
end
function S.Font(region,size,bold)
    local font=bold and S.bold or S.font or STANDARD_TEXT_FONT
    local flags=S.flags or ""
    region.lakoBold=bold
    if region.lakoFont==font and region.lakoFontSize==size and region.lakoFlags==flags then return end
    region.lakoFont,region.lakoFontSize,region.lakoFlags=font,size,flags
    if waiting or skin then fonts[region]=true end
    if font and region.SetFont then
        local ok,result=pcall(region.SetFont,region,font,size,flags)
        if (not ok or result==false) and STANDARD_TEXT_FONT then
            region:SetFont(STANDARD_TEXT_FONT,size,"")
        end
    end
    if region.SetShadowOffset then region:SetShadowOffset(0,0) end
end
function S.Color(texture,c,alpha)
    texture:SetColorTexture(c[1],c[2],c[3],alpha or c[4] or 1)
end
function S.Tint(texture,alpha) S.Color(texture,S.accent,alpha) end
function S.Box(frame,outline,inside)
    local border=NS.Fill(frame,"BACKGROUND",unpack(outline))
    local bg=NS.Fill(frame,"BORDER",unpack(inside))
    bg:ClearAllPoints()
    bg:SetPoint("TOPLEFT",frame,"TOPLEFT",1,-1)
    bg:SetPoint("BOTTOMRIGHT",frame,"BOTTOMRIGHT",-1,1)
    return border,bg
end
function S.Panel(frame,inset)
    S.Box(frame,S.edge,inset and S.rgb("0a0a0a") or S.menu)
    S.Attach(frame,"Panel",{inset=inset})
end
function S.Window(frame)
    S.Box(frame,S.edge,S.bg)
    local function bar(point,y,h)
        local strip=frame:CreateTexture(nil,"ARTWORK")
        strip:SetPoint(point.."LEFT",frame,point.."LEFT",1,y)
        strip:SetPoint(point.."RIGHT",frame,point.."RIGHT",-1,y)
        strip:SetHeight(h)
        strip:SetColorTexture(0,0,0,.5)
    end
    bar("TOP",-1,S.headerHeight-1)
    bar("BOTTOM",1,S.footer)
    S.Attach(frame,"Shell",{bottomBar=S.footer})
end

local icons={bank=0,character=1,slots=2,restore=3,search=4,close=5,down=6,right=7,check=8,shield=9,bags=10}
local function glyph(t,key)
    local n=icons[key]
    local x,y=(n%4)/4,math.floor(n/4)/4
    t:SetTexCoord(x,x+.25,y,y+.25)
end
function S.Icon(parent,key,size,color)
    local t=parent:CreateTexture(nil,"OVERLAY")
    t:SetTexture(folder.."Icons.tga")
    t:SetSize(size,size)
    glyph(t,key)
    if color==S.accent then S.Accent(t,"SetVertexColor")
    elseif color then t:SetVertexColor(unpack(color)) end
    return t
end
function S.Shield(row) return S.Icon(row,"shield",14) end
function S.Close(parent,click)
    local b=NS.Control(parent,"",click)
    b.Icon=S.Icon(b,"close",16,rgb("ced1d4"))
    b.Icon:SetPoint("CENTER")
    S.Attach(b,"CloseButton")
    return b
end
