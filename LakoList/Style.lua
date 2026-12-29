local _, NS=...
local S={text={.94,.95,.97},muted={.69,.73,.77},accent={.047,.824,.616},gold={1,.8,.29}}
NS.Style=S

-- Adopt the bags font and profile accent if EllesmereUI is active. The
-- fallback is self-contained and doesn't require its inventory module.
function S.Init()
    local ui=EllesmereUI
    if not ui then return end
    local c=ui.ELLESMERE_GREEN
    if type(c)=="table" and type(c.r)=="number" and type(c.g)=="number" and type(c.b)=="number" then
        S.accent[1],S.accent[2],S.accent[3]=c.r,c.g,c.b
    end
    if type(ui.GetFontPath)=="function" then
        local ok,path=pcall(ui.GetFontPath,"bags")
        if ok and type(path)=="string" and path~="" then S.font=path end
    end
    if type(ui.GetFontOutlineFlag)=="function" then
        local ok,flags=pcall(ui.GetFontOutlineFlag,"bags")
        if ok and type(flags)=="string" then S.flags=flags end
    end
end
function S.Font(region,size)
    if S.font and region.SetFont then pcall(region.SetFont,region,S.font,size,S.flags or "") end
end
function S.Tint(texture,alpha)
    texture:SetColorTexture(S.accent[1],S.accent[2],S.accent[3],alpha or 1)
end
function S.Window(frame)
    NS.Fill(frame,"BACKGROUND",.22,.24,.26)
    local bg=NS.Fill(frame,"BORDER",.052,.057,.064)
    bg:ClearAllPoints()
    bg:SetPoint("TOPLEFT",1,-1)
    bg:SetPoint("BOTTOMRIGHT",-1,1)
    local head=frame:CreateTexture(nil,"ARTWORK")
    head:SetPoint("TOPLEFT",1,-1)
    head:SetPoint("TOPRIGHT",-1,-1)
    head:SetHeight(33)
    head:SetColorTexture(.025,.027,.033,1)
    local edge=frame:CreateTexture(nil,"ARTWORK")
    edge:SetPoint("TOPLEFT",head,"BOTTOMLEFT")
    edge:SetPoint("TOPRIGHT",head,"BOTTOMRIGHT")
    edge:SetHeight(1)
    S.Tint(edge,.68)
end

-- Original, small pixel shapes keep a consistent accent at any UI scale.
function S.Shield(row)
    local shield=CreateFrame("Frame",nil,row)
    shield:SetSize(12,14)
    shield:EnableMouse(false)
    for i,w in ipairs({12,12,12,12,10,8,4}) do
        local bar=shield:CreateTexture(nil,"ARTWORK")
        bar:SetPoint("TOP",shield,"TOP",0,-(i-1)*2)
        bar:SetSize(w,2)
        bar:SetColorTexture(1,.79,.19,1)
    end
    local shadow=shield:CreateTexture(nil,"OVERLAY")
    shadow:SetPoint("TOPLEFT",shield,"TOPLEFT",6,-2)
    shadow:SetSize(4,7)
    shadow:SetColorTexture(.82,.48,.06,1)
    return shield
end
function S.Caret(button,closed)
    for i,bar in ipairs(button.arrow) do
        bar:ClearAllPoints()
        if closed then
            bar:SetPoint("LEFT",button,"LEFT",6+i,0)
            bar:SetSize(1,11-i*2)
        else
            bar:SetSize(11-i*2,1)
            bar:SetPoint("LEFT",button,"LEFT",5+i,3-i)
        end
    end
end
