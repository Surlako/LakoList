local _, NS=...
local folder="Interface\\AddOns\\LakoList\\"
local function rgb(hex)
    return {tonumber(hex:sub(1,2),16)/255,tonumber(hex:sub(3,4),16)/255,tonumber(hex:sub(5,6),16)/255}
end
local S={
    rgb=rgb, text=rgb("eceff1"), muted=rgb("a3aab1"), accent=rgb("53efba"), gold=rgb("ffda6f"),
    bg=rgb("0d0f11"), header=rgb("060709"), edge=rgb("303438"), hover=rgb("202829"),
    menu=rgb("0c0f11"), menuEdge=rgb("46514e"), selected=rgb("122b25"),
    count=rgb("9ba3a9"), line=rgb("141619"), missing=rgb("ffb063"), level=rgb("abbacc"),
    quality={[0]=rgb("9b9b9b"),[1]=rgb("f2f3f4"),[2]=rgb("53e74d"),[3]=rgb("42a5ff")},
    -- All measurements are WoW UI units. Leave the dock's outside frame to Baganator.
    width=566, height=520, inset=9, listTop=78, listWidth=548, listHeight=441,
    footer=37, side=136, gap=6, row=30, section=25, empty=32,
}
NS.Style=S

function S.Init()
    local locale=GetLocale and GetLocale()
    if locale=="zhCN" or locale=="zhTW" or locale=="koKR" then return end
    S.font=folder.."LiberationSans-Regular.ttf"
    S.bold=folder.."LiberationSans-Bold.ttf"
end
function S.Font(region,size,bold)
    local font=bold and S.bold or S.font or STANDARD_TEXT_FONT
    if region.lakoFont==font and region.lakoFontSize==size then return end
    region.lakoFont,region.lakoFontSize=font,size
    if font and region.SetFont then
        local ok,result=pcall(region.SetFont,region,font,size,"")
        if (not ok or result==false) and STANDARD_TEXT_FONT then
            region:SetFont(STANDARD_TEXT_FONT,size,"")
        end
    end
    if region.SetShadowOffset then region:SetShadowOffset(0,0) end
end
function S.Color(texture,c,alpha)
    texture:SetColorTexture(c[1],c[2],c[3],alpha or 1)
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
function S.Line(frame,anchor,c)
    local t=frame:CreateTexture(nil,"ARTWORK")
    t:SetPoint(anchor.."LEFT",frame,anchor.."LEFT")
    t:SetPoint(anchor.."RIGHT",frame,anchor.."RIGHT")
    t:SetHeight(1)
    S.Color(t,c)
    return t
end
function S.Window(frame)
    local outside=frame:CreateTexture(nil,"BACKGROUND",nil,-1)
    outside:SetPoint("TOPLEFT",frame,"TOPLEFT",-1,1)
    outside:SetPoint("BOTTOMRIGHT",frame,"BOTTOMRIGHT",1,-1)
    S.Color(outside,rgb("050607"))
    S.Box(frame,rgb("393d42"),S.bg)
    local head=frame:CreateTexture(nil,"ARTWORK")
    head:SetPoint("TOPLEFT",frame,"TOPLEFT",1,-1)
    head:SetPoint("TOPRIGHT",frame,"TOPRIGHT",-1,-1)
    head:SetHeight(34)
    S.Color(head,S.header)
    local edge=frame:CreateTexture(nil,"ARTWORK")
    edge:SetPoint("TOPLEFT",head,"BOTTOMLEFT")
    edge:SetPoint("TOPRIGHT",head,"BOTTOMRIGHT")
    edge:SetHeight(1)
    S.Tint(edge)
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
    if color then t:SetVertexColor(unpack(color)) end
    return t
end
function S.Shield(row) return S.Icon(row,"shield",14) end
function S.Caret(button,closed) glyph(button.arrow,closed and "right" or "down") end
function S.Close(parent,click)
    local b=NS.Control(parent,"",click)
    b.Icon=S.Icon(b,"close",16,rgb("ced1d4"))
    b.Icon:SetPoint("CENTER")
    return b
end
