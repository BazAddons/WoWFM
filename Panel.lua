local _, app = ...
function app.startPanel(...)
local art = "Interface\\AddOns\\WoWFM\\Art\\"
local stations = app.stations
local guide
-- How close to the top of the screen the compact radio snaps up to hang.
local STICK = 24
-- The corner rectangles use physical pixels from the top left. WoW's frame
-- coordinates start at the bottom left and include the frame's own scale.
-- Never lift the radio on the strength of a notch on a different display.
local function notchBounds(f)
    if not (C_UI and C_UI.ShouldUIParentAvoidNotch) then return end
    if C_UI.DoesAnyDisplayHaveNotch and not C_UI.DoesAnyDisplayHaveNotch() then return end
    local left,bottom,width,height = UIParent:GetRect()
    if not (left and bottom and width and height and width>0 and height>0) then return end
    local s = f:GetScale()
    local top = (bottom+height)/s
    local avoid = C_UI.ShouldUIParentAvoidNotch()
    local fallback = avoid and {safe=top} or nil
    if not (C_UI.GetTopLeftNotchSafeRegion and C_UI.GetTopRightNotchSafeRegion
        and PixelUtil and PixelUtil.GetPixelToUIUnitFactor and GetPhysicalScreenSize) then return fallback end
    local w,h = GetPhysicalScreenSize()
    if not (w and h and w>0 and h>0) then return fallback end
    local l1,r1,t1,b1 = C_UI.GetTopLeftNotchSafeRegion()
    local l2,r2,t2,b2 = C_UI.GetTopRightNotchSafeRegion()
    local pixel = PixelUtil.GetPixelToUIUnitFactor()/f:GetEffectiveScale()
    if not (pixel>0) then return fallback end
    if b1==0 and b2==0 and math.floor(top/pixel+.5)==h then return end
    if not (l1==0 and r2==w and t1==0 and t2==0 and b1 and b1==b2 and b1>0 and b1<h
        and r1 and l2 and r1>0 and r1<l2 and l2<w) then return fallback end
    -- Cross-check the current viewport, including Retina and UI scaling.
    -- A display transition can deliver the two sets of measurements apart.
    local safe = math.min(top,(h-b1)*pixel)
    if left~=0 or bottom~=0 or math.floor(width/s/pixel+.5)~=w
        or math.floor(top/pixel+.5)~=(avoid and h-b1 or h) then return {safe=safe} end
    return {safe=safe, top=h*pixel, leftEnd=r1*pixel, rightStart=l2*pixel, pixel=pixel}
end
local function panel(name, w, h, file, strata)
    local f = CreateFrame("Frame", name, UIParent)
    f:SetSize(w,h)
    f:SetFrameStrata(strata)
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    -- Hanging from the top, mid-drag, and stuck to the top while dragging.
    local hanging, moving, stuck, updateHangers, pulledFree
    -- Dragging runs on its own frame, so the radio's own OnUpdate (its
    -- clock) keeps running through and after a drag.
    local dragger = CreateFrame("Frame")
    local function Drive(fn)
        dragger:SetScript("OnUpdate", fn and function() fn(f) end or nil)
    end
    -- While the compact radio hangs from the top it is stuck there: a drag
    -- slides it along the top edge until you pull down past STICK, then it
    -- comes free and follows the mouse.
    local function Cursor()
        local x,y = GetCursorPosition()
        local scale = f:GetEffectiveScale()
        return x/scale, y/scale
    end
    local bounds, grab, adjusted
    local outset = 0
    local function Edge(x)
        if not bounds then
            local top = UIParent:GetTop()
            return top and top/f:GetScale()
        end
        local half = w/2+outset
        if bounds.top and x and (x+half<=bounds.leftEnd or x-half>=bounds.rightStart) then
            return bounds.top-outset
        end
        return bounds.safe-outset
    end
    local function Place(x,y)
        local cx,cy = UIParent:GetCenter()
        local s = f:GetScale()
        f:ClearAllPoints()
        f:SetPoint("CENTER",UIParent,"CENTER",x-cx/s,y-cy/s)
    end
    -- Constrain the proposed position before painting it. Native movement
    -- alone can take the controls through the camera on a horizontal drag.
    local function Follow()
        local cx,cy = Cursor()
        local half = w/2+outset
        local x = math.max(half,math.min(UIParent:GetWidth()/f:GetScale()-half,cx+grab.dx))
        local limit = Edge(x)-h/2
        local y = cy+grab.dy
        if grab.hung then
            local pull = grab.hung-cy
            if pull>STICK then
                y = limit-pull
                grab.dy,grab.hung = y-cy,nil
            end
        elseif updateHangers and limit-y<=STICK then
            grab.hung = cy
        end
        Place(x,grab.hung and limit or math.min(limit,y))
        if updateHangers then updateHangers() end
    end
    local Free
    local function Stuck(self)
        local cx,cy = Cursor()
        local x,y = stuck.x + cx - stuck.cx, stuck.y
        local pulled = stuck.cy - cy
        if pulled > STICK then
            y = y - pulled
            stuck = nil
            pulledFree = true
        end
        self:ClearAllPoints()
        self:SetPoint("CENTER",UIParent,"BOTTOMLEFT",x,y)
        if not stuck then
            self:StartMoving()
            Drive(Free)
        end
    end
    -- Dragging freely, it is pulled up to the top as soon as it comes
    -- within STICK, and from there it is stuck as above.
    function Free(self)
        local top,screen = self:GetTop(),UIParent:GetTop()
        screen = screen and screen/self:GetScale()
        if top and screen and screen-top<=STICK and not pulledFree then
            self:StopMovingOrSizing()
            local x,y = self:GetCenter()
            y = y + screen - top
            self:ClearAllPoints()
            self:SetPoint("CENTER",UIParent,"BOTTOMLEFT",x,y)
            local cx,cy = Cursor()
            stuck = {cx=cx,cy=cy,x=x,y=y}
            Drive(Stuck)
        elseif pulledFree and top and screen and screen-top>STICK then
            pulledFree = nil
        end
        updateHangers()
    end
    f:SetScript("OnDragStart", function(self)
        if not app.BazSettings.CanMoveWindow(app.db.locked) then return end
        guide:Hide()
        moving,adjusted = true,nil
        bounds = notchBounds(self)
        if bounds then
            local cx,cy = Cursor()
            local x,y = self:GetCenter()
            grab = {dx=x-cx,dy=y-cy,hung=hanging and cy}
            Drive(Follow)
            return
        end
        if hanging then
            local cx,cy = Cursor()
            local x,y = self:GetCenter()
            stuck = {cx=cx,cy=cy,x=x,y=y}
            Drive(Stuck)
            return
        end
        self:StartMoving()
        if updateHangers then Drive(Free) end
    end)
    f:SetScript("OnDragStop", function(self)
        if not moving then return end
        if grab then
            Follow()
            local x,y = self:GetCenter()
            local cx,cy = UIParent:GetCenter()
            local s = self:GetScale()
            app.db.x, app.db.y = x*s-cx, y*s-cy
            grab, moving = nil,nil
            Drive(nil)
            return
        end
        moving, stuck, pulledFree = nil, nil, nil
        self:StopMovingOrSizing()
        if updateHangers then Drive(nil) end
        local x,y = self:GetCenter()
        -- The compact radio sticks to the top of the screen: let go near
        -- it and the radio snaps up to hang from it.
        local top,screen = self:GetTop(),UIParent:GetTop()
        screen = screen and screen/self:GetScale()
        if updateHangers and top and screen and screen-top<=STICK then
            y = y + screen - top
            self:ClearAllPoints()
            self:SetPoint("CENTER",UIParent,"BOTTOMLEFT",x,y)
        end
        -- Saved in screen units, so a new scale keeps the radio where it was.
        local s = self:GetScale()
        app.db.x, app.db.y = x*s - UIParent:GetWidth()/2, y*s - UIParent:GetHeight()/2
        if updateHangers then updateHangers() end
    end)
    local face=f
    if file=="Panel" then
        face=CreateFrame("Frame","WoWFMClassic",f)
        face:SetSize(w,h)
        face:SetPoint("CENTER")
    end
    local bg = face:CreateTexture(nil,"BACKGROUND")
    local parts, border = app.copper(face,file=="Mini")
    outset = border or 0
    -- The compact radio has two frames: with hangers while it hangs from
    -- the top of the screen, and without them anywhere else.
    local plain = file=="Mini" and parts and app.copper(face,true,true)
    -- The bar wears a dark band of the drawer's painted scene, so the two
    -- match.
    local scene = plain and app.copperScene(face,.08,.21)
    local function Pieces()
        local copper = parts
        local hung = not plain or hanging==true
        for _,piece in ipairs(parts or {}) do piece:SetShown(copper and hung) end
        for _,piece in ipairs(plain or {}) do piece:SetShown(copper and not hung) end
        if scene then scene.Fit(hung and app.SCENE_TOP_HANGING or app.SCENE_TOP) end
    end
    if plain then
        -- Hanging means at the top of the screen, or near enough while
        -- dragging that letting go would snap it there.
        updateHangers = function()
            local top,screen = f:GetTop(),Edge(f:GetCenter())
            local tolerance = bounds and (bounds.pixel or 2) or (moving and STICK or 2)
            local now = top and screen and math.abs(screen-top)<=tolerance or false
            if now~=hanging then
                hanging=now
                Pieces()
            end
        end
    end
    function f.UpdateEdge()
        if not f:IsShown() then return end
        bounds = notchBounds(f)
        if (bounds or adjusted) and not moving then
            local x,y = f:GetCenter()
            if x and y then
                -- A temporary clamp during login or a screen change must
                -- not replace the saved center once the corner fits again.
                local wanted = y
                if adjusted then
                    local _,cy = UIParent:GetCenter()
                    wanted = (cy+(app.db.y or 0))/f:GetScale()
                end
                local target = bounds and math.min(wanted,Edge(x)-h/2) or wanted
                adjusted = target<wanted
                if target~=y then Place(x,target) end
            end
        end
        if updateHangers then updateHangers() end
    end
    -- At login and display changes the parent may finish layout later.
    f:HookScript("OnShow",function()
        f.UpdateEdge()
        C_Timer.After(0,f.UpdateEdge)
        C_Timer.After(.5,f.UpdateEdge)
    end)
    f:HookScript("OnHide",function()
        if grab then
            grab,moving = nil,nil
            Drive(nil)
        end
    end)
    f:RegisterEvent("DISPLAY_SIZE_CHANGED")
    f:RegisterEvent("UI_SCALE_CHANGED")
    if C_UI and C_UI.ShouldUIParentAvoidNotch then f:RegisterEvent("NOTCHED_DISPLAY_MODE_CHANGED") end
    f:HookScript("OnEvent",function()
        f.UpdateEdge()
        C_Timer.After(0,f.UpdateEdge)
    end)
    function f.ApplySkin()
        Pieces()
        local copper = parts
        bg:ClearAllPoints()
        bg:SetShown(not (copper and file=="Mini"))
        if copper and file=="Mini" then
            -- The frame fills itself with the bar's own wood.
        else
            bg:SetAllPoints()
            bg:SetTexture(art..(copper and "Forever" or file)..".tga")
        end
    end
    f:ApplySkin("auto")
    f:Hide()
    -- Escape closes the full radio, but not the compact one: that stays
    -- on screen while you play and is closed with its own X.
    if file ~= "Mini" then table.insert(UISpecialFrames,name) end
    return f,face
end
local full,cabinet = panel("WoWFMPanel",512,256,"Panel","DIALOG")
local mini = panel("WoWFMCompact",453,96,"Mini","LOW")
-- Keep the bar above the sliding drawer's lip, but below normal windows.
mini:SetFrameLevel(6)
local toast
local studio
-- In the studio look the bar always shows, and the rest of the radio is a
-- drawer that slides down from under it; compact means the drawer is shut.
-- The classic looks swap between their full and compact radios.
local function studioLook() return not app.db.skin or app.db.skin=="auto" end
local stack
-- The guide opens beside whichever radio is on screen: in the studio look,
-- the bar and drawer together.
local function attachGuide(host)
    -- In the studio look the guide lives in the drawer, as its Stations tab.
    if studio then studio.EmbedGuide(host==stack) end
    if host==stack then return end
    if guide and guide:GetParent()~=host then
        guide:SetParent(host)
        guide:SetFrameLevel(host:GetFrameLevel()+10)
    end
end
local function show(compact)
    full:Hide()
    app.db.compact = compact
    if studioLook() then
        attachGuide(stack)
        if not mini:IsShown() then
            mini:ClearAllPoints()
            mini:SetPoint("CENTER",UIParent,"CENTER",(app.db.x or 0)/mini:GetScale(),(app.db.y or 0)/mini:GetScale())
            mini:Show()
        end
        studio.SetOpen(not compact)
        return
    end
    mini:Hide()
    attachGuide(full)
    local f = compact and mini or full
    f:ClearAllPoints()
    f:SetPoint("CENTER",UIParent,"CENTER",(app.db.x or 0)/f:GetScale(),(app.db.y or 0)/f:GetScale())
    f:Show()
end
local function toggle()
    if full:IsShown() or mini:IsShown() then
        full:Hide()
        mini:Hide()
    else show(app.db.compact) end
end
local function label(parent,x,y,w,size)
    local t = parent:CreateFontString(nil,"OVERLAY","GameFontNormal")
    app.registerFont(t,size,size>=16)
    app.fontSize(t,size)
    t:SetPoint("CENTER",parent,"TOPLEFT",x,-y)
    t:SetWidth(w)
    t:SetWordWrap(false)
    t:SetShadowOffset(1,-1)
    return t
end
local freq = label(cabinet,166,110,94,16)
local name = label(cabinet,302,110,182,17)
local status = label(cabinet,166,148,88,11)
local title = label(cabinet,302,148,174,12)
-- Cover the engraved PRESETS strip without touching the key lights or knobs.
local function volumeControl(studio)
    local bar=CreateFrame("Frame",nil,studio or cabinet)
    -- In the drawer: a speaker, the stat bars' track across the content
    -- width, and the percent at the right.
    local width=studio and studio:GetWidth()-68 or 286
    bar:SetSize(width,studio and 20 or 16)
    bar:SetPoint("CENTER",studio or cabinet,"TOPLEFT",studio and studio:GetWidth()/2 or 256,studio and -studio.volumeY or -229)
    local function stripe(parent,w,h,x,y,r,g,b)
        local strip=parent:CreateTexture(nil,"BACKGROUND")
        strip:SetSize(w,h)
        strip:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y)
        strip:SetColorTexture(r,g,b,1)
        return strip
    end
    if not studio then
        stripe(bar,286,16,0,0,.055,.031,.018)
        stripe(bar,284,14,1,1,.49,.33,.16)
        stripe(bar,282,12,2,2,.115,.072,.044)
    end
    local channel=label(bar,35,8,62,10)
    local value=label(bar,studio and width-20 or 262,studio and 10 or 8,44,studio and 14 or 10)
    if studio then value:SetJustifyH("RIGHT") end
    local knob=CreateFrame("Slider",studio and "WoWFMStudioVolume" or "WoWFMVolume",bar)
    knob:SetSize(studio and width-80 or 174,16)
    knob:SetPoint("LEFT",bar,"LEFT",studio and 30 or 64,0)
    if studio then
        local speaker=bar:CreateTexture(nil,"ARTWORK")
        speaker:SetPoint("LEFT",bar,"LEFT",0,0)
        speaker:SetSize(20,20)
        if app.hasAtlas("voicechat-icon-speaker") then speaker:SetAtlas("voicechat-icon-speaker") else speaker:Hide() end
        local track=app.copperStrip and app.copperStrip(knob,"track",18,"BACKGROUND")
        if track then
            track:SetPoint("LEFT",knob,"LEFT",-4,0)
            track:SetPoint("RIGHT",knob,"RIGHT",4,0)
        end
    end
    knob:SetOrientation("HORIZONTAL")
    knob:SetMinMaxValues(0,100)
    knob:SetValueStep(1)
    knob:SetObeyStepOnDrag(true)
    knob:EnableMouseWheel(true)
    if not studio then
        stripe(knob,162,6,6,5,.025,.014,.008)
        stripe(knob,160,2,7,7,.32,.22,.12)
    end
    local fill=stripe(knob,1,studio and 6 or 2,studio and 8 or 7,studio and 5 or 7,1,.67,.12)
    if studio then fill:SetTexture("Interface\\TargetingFrame\\UI-StatusBar") fill:SetVertexColor(1,.65,.08) end
    local thumb=knob:CreateTexture(nil,"OVERLAY")
    thumb:SetTexture(art.."Forever.tga")
    -- The same gilt diamond used at the corners of the speaker grilles.
    thumb:SetTexCoord(24/512,38/512,41/256,55/256)
    thumb:SetSize(14,14)
    if studio then
        if app.hasAtlas("minimal_sliderbar_button-c60") then
            thumb:SetAtlas("minimal_sliderbar_button-c60")
        else
            thumb:SetTexture(art.."Thumb.tga")
            thumb:SetTexCoord(0,1,0,1)
        end
        thumb:SetSize(18,18)
        channel:Hide()
    end
    knob:SetThumbTexture(thumb)
    local updating,percent
    channel:SetText("Volume")
    channel:SetTextColor(1,.82,.34)
    value:SetTextColor(1,.9,.65)
    local function tooltip()
        app.BazShared.TooltipOwner(GameTooltip,knob)
        GameTooltip:SetText("WoW FM  •  "..(percent and percent.."%" or "Unavailable"))
        GameTooltip:AddLine("Drag to adjust  •  Wheel for 5% steps",1,.82,.35)
        local c=app.channel()
        if c=="Music" then
            GameTooltip:AddLine("Power off to restore game music.",1,.96,.88)
        else
            GameTooltip:AddLine("Sets the game's "..app.CHANNELS[c].label:lower().." volume.",1,.96,.88)
        end
        GameTooltip:Show()
    end
    local function sync()
        if updating then return end
        local level=app.radioLevel()
        percent=level and math.floor(level*100+.5) or nil
        value:SetText(percent and percent.."%" or "—")
        fill:SetShown((percent or 0)>0)
        fill:SetWidth(math.max(1,(studio and (knob:GetWidth()-16)/100 or 1.6)*(percent or 0)))
        updating=true
        knob:SetEnabled(percent~=nil)
        knob:SetValue(percent or 0)
        updating=false
        if GameTooltip:IsOwned(knob) then tooltip() end
    end
    local function adjust(n)
        if updating or not percent then return end
        n=math.min(100,math.max(0,math.floor(n+.5)))
        if n~=percent then
            app.setRadioLevel(n/100)
            sync()
        end
    end
    knob:SetScript("OnValueChanged",function(_,n) adjust(n) end)
    knob:SetScript("OnMouseWheel",function(_,delta) adjust((percent or 0)+delta*5) end)
    knob:SetScript("OnEnter",function() sync() tooltip() end)
    local function leave() if GameTooltip:IsOwned(knob) then GameTooltip:Hide() end end
    knob:SetScript("OnLeave",leave)
    knob:SetScript("OnHide",leave)
    bar:SetScript("OnShow",sync)
    bar:RegisterEvent("PLAYER_LOGOUT")
    bar:SetScript("OnEvent",function() app.restoreMusic() end)
    return sync
end
local refreshVolume=volumeControl()
local function fit(t,value,size)
    t:SetText(value)
    app.fontSize(t,size)
    while size>10 and t:IsTruncated() do
        size=size-1
        app.fontSize(t,size)
    end
end
-- All the text sits in the middle cell, between the dividers, on one
-- left and one right margin (107 and 347 across) and three rows centered
-- in the bar's dark inside (22 to 74 down):
--   101.3 FM    LIVE         Booty Bay Beats
--   What Happens Upstairs
--   ON AIR   ===========-----------    1:23
local TEXT_LEFT, TEXT_RIGHT = 107, 347
local TEXT_WIDTH = TEXT_RIGHT - TEXT_LEFT
local miniDial=label(mini,TEXT_LEFT+35,31,70,12)
local miniName=label(mini,TEXT_RIGHT-60,31,120,13)
local miniTitle=label(mini,TEXT_LEFT+TEXT_WIDTH/2,48,TEXT_WIDTH,12)
-- Measure only when the title or display changes. The clock just selects a page.
local pages={}
-- Lua 5.1 string indices are bytes. Keep each UTF-8 character and its
-- combining accents together when a single name is wider than the display.
function app.titleGlyphs(word)
    local glyphs={}
    for glyph in word:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
        local byte=glyph:byte()
        local accent=byte==204 or (byte==205 and glyph:byte(2) and glyph:byte(2)<176)
        if accent and #glyphs>0 then glyphs[#glyphs]=glyphs[#glyphs]..glyph
        else glyphs[#glyphs+1]=glyph end
    end
    return glyphs
end
local function splitName(region,parts,prefix,word,more)
    local glyphs=app.titleGlyphs(word)
    local start=1
    local suffix=more and " …" or ""
    while start<=#glyphs do
        local last=start
        while last<#glyphs do
            region:SetText(prefix..table.concat(glyphs,"",start,last+1)..(last+1==#glyphs and suffix or "…"))
            if region:IsTruncated() then break end
            last=last+1
        end
        if last==#glyphs then break end
        -- Avoid leaving a single letter or two on an otherwise empty last page.
        if #glyphs-last<3 and #glyphs-start+1>=6 then
            region:SetText("…"..table.concat(glyphs,"",#glyphs-2)..suffix)
            if not region:IsTruncated() then last=#glyphs-3 end
        end
        parts[#parts+1]=prefix..table.concat(glyphs,"",start,last).."…"
        prefix,start="…",last+1
    end
    return prefix..table.concat(glyphs,"",start)
end
local function setTitle(labelText,value)
    local old=pages[labelText]
    fit(labelText,value,12)
    pages[labelText]=nil
    if not labelText:IsTruncated() then return end
    app.fontSize(labelText,12)
    local parts={value=value,since=old and old.value==value and old.since or GetTime()}
    local line=""
    for word,after in value:gmatch("(%S+)()") do
        local candidate=line=="" and word or line.." "..word
        local suffix=after>#value and "" or " …"
        labelText:SetText(candidate..suffix)
        if labelText:IsTruncated() then
            if line~="" then parts[#parts+1]=line.." …" end
            local prefix=#parts>0 and "… " or ""
            line=prefix..word
            labelText:SetText(line..suffix)
            if labelText:IsTruncated() then
                line=splitName(labelText,parts,prefix,word,suffix~="")
            end
        else
            line=candidate
        end
    end
    parts[#parts+1]=line
    pages[labelText]=parts
end
local function pageTitle(region)
    local parts=pages[region]
    if not parts then return end
    local index=math.floor((GetTime()-parts.since)/4)%#parts+1
    if index~=parts.index then
        parts.index=index
        region:SetText(parts[index])
    end
end
local miniMode=label(mini,TEXT_LEFT+32,65,64,10)
local miniTime=label(mini,TEXT_RIGHT-19,65,38,10)
-- The progress rail runs between the mode word and the time.
local RAIL_LEFT, RAIL_WIDTH = TEXT_LEFT+70, TEXT_WIDTH-70-46
miniDial:SetJustifyH("LEFT")
miniName:SetJustifyH("RIGHT")
miniTitle:SetJustifyH("LEFT")
miniMode:SetJustifyH("LEFT")
miniTime:SetJustifyH("RIGHT")
miniDial:SetTextColor(1,.82,0)
miniMode:SetTextColor(1,.82,0)
miniTime:SetTextColor(.93,.78,.54)
local miniRail=mini:CreateTexture(nil,"ARTWORK")
miniRail:SetPoint("TOPLEFT",mini,"TOPLEFT",RAIL_LEFT,-63)
miniRail:SetSize(RAIL_WIDTH,4)
miniRail:SetColorTexture(.33,.21,.11,.95)
local miniFill=mini:CreateTexture(nil,"OVERLAY")
miniFill:SetPoint("LEFT",miniRail,"LEFT",0,0)
miniFill:SetSize(1,2)
miniFill:SetTexture("Interface\\TargetingFrame\\UI-StatusBar")
miniFill:SetVertexColor(1,.81,.15)
local function light(w,h,r,g,b)
    local t = cabinet:CreateTexture(nil,"ARTWORK")
    t:SetSize(w,h)
    t:SetColorTexture(r,g,b,1)
    return t
end
-- Reuse the cabinet ticks. Cover the printed FM numerals only on AM.
local amStrip=light(278,13,.067,.045,.028)
amStrip:SetPoint("CENTER",cabinet,"TOPLEFT",256,-80.5)
local amNumbers={}
for n=0,5 do
    local number=label(cabinet,128+51.2*n,80.5,30,9)
    number:SetText(tostring(app.bands.AM.low+n*app.bands.AM.step))
    number:SetTextColor(.91,.78,.55)
    amNumbers[n+1]=number
end
local markers={}
for i,s in ipairs(stations) do
    local mark=light(3,2,.88,.65,.32)
    mark:SetPoint("CENTER",cabinet,"TOPLEFT",s.dialX,-60)
    markers[i]=mark
end
local needle = light(2,14,1,.58,.22)
local cap = light(5,2,1,.82,0)
cap:SetPoint("TOP",needle,"TOP")
local led = light(15,2,1,.81,.15)
local progress = light(1,2,1,.81,.15)
progress:SetTexture("Interface\\TargetingFrame\\UI-StatusBar")
progress:SetVertexColor(1,.81,.15)
progress:SetPoint("TOPLEFT",cabinet,"TOPLEFT",126,-131)

local function button(parent,x,y,w,h,hint,action,template)
    local b = CreateFrame("Button",nil,parent,template)
    b:SetSize(w,h)
    b:SetPoint("CENTER",parent,"TOPLEFT",x,-y)
    if not template then
        local glow = b:CreateTexture(nil,"HIGHLIGHT")
        glow:SetAllPoints()
        glow:SetColorTexture(1,.81,.46,.14)
        b.glow=glow
    end
    b:SetScript("OnEnter",function(self)
        app.BazShared.TooltipOwner(GameTooltip,self)
        GameTooltip:SetText(hint)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave",function() GameTooltip:Hide() end)
    b:SetScript("OnClick",function() GameTooltip:Hide() action() end)
    return b
end
local function power() app.tune(app.story and app.story.home or app.db.station,not app.on) end
local function powerButton(parent,x,y,size)
    local b=button(parent,x,y,size,size,"Power",power)
    b:RegisterForClicks("LeftButtonUp","RightButtonUp")
    -- A round button that presses like one: the art sinks a pixel and
    -- dims while held, and lights up in its own round shape on hover
    -- rather than the square glow the other controls use.
    if b.glow then b.glow:Hide() end
    b:SetNormalTexture(art.."Power.tga")
    b:SetPushedTexture(art.."Power.tga")
    local pushed=b:GetPushedTexture()
    if pushed then
        pushed:ClearAllPoints()
        pushed:SetPoint("TOPLEFT",1,-1)
        pushed:SetPoint("BOTTOMRIGHT",1,-1)
        pushed:SetVertexColor(.7,.7,.7)
    end
    b:SetHighlightTexture(art.."Power.tga","ADD")
    local lit=b:GetHighlightTexture()
    if lit then lit:SetAlpha(.3) end
    local function describe()
        app.BazShared.TooltipOwner(GameTooltip,b)
        GameTooltip:SetText("Power")
        GameTooltip:AddLine(app.sleepLabel(),1,.82,0)
        GameTooltip:AddLine("Right-click • Cycle sleep timer",1,.96,.88)
        if b.wheelHint then GameTooltip:AddLine(b.wheelHint,1,.96,.88) end
        GameTooltip:Show()
    end
    b:SetScript("OnEnter",describe)
    b:SetScript("OnClick",function(_,which)
        PlaySound(SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION or 852,"SFX")
        if which~="RightButton" then GameTooltip:Hide() power() return end
        local choice=not app.sleep and (app.track and "end" or "15")
            or app.sleep=="end" and "15" or app.sleepMinutes==15 and "30"
            or app.sleepMinutes==30 and "60" or "off"
        print("WoW FM • "..app.setSleep(choice))
        describe()
    end)
    return b
end
powerButton(cabinet,67,201,46)
button(cabinet,432,201,25,38,"Previous station",function() app.step(-1) end)
button(cabinet,458,201,25,38,"Next station",function() app.step(1) end)
local controlSize = 26
local close = CreateFrame("Button",nil,full,"UIPanelCloseButton")
close:ClearAllPoints()
close:SetPoint("TOPRIGHT",full,"TOPRIGHT",-6,-5)
close:SetSize(controlSize,controlSize)
close:SetScript("OnClick",function() full:Hide() end)

-- The compact radio's X, inside the frame at the top-right corner of the
-- power button's cell: the radio often hangs from the top of the screen,
-- where an X on its outer corner would be cut off. Shown only while the
-- pointer is over the radio, so it stays out of the way while you play.
local miniClose = CreateFrame("Button",nil,mini,"UIPanelCloseButton")
miniClose:ClearAllPoints()
miniClose:SetPoint("CENTER",mini,"TOPRIGHT",-31,-30)
miniClose:SetSize(18,18)
miniClose:SetFrameLevel(mini:GetFrameLevel()+10)
miniClose:SetScript("OnClick",function() GameTooltip:Hide() mini:Hide() end)
miniClose:SetAlpha(0)
local closeWatch = CreateFrame("Frame",nil,mini)
local closeVisible = false
closeWatch:SetScript("OnUpdate",function()
    local over = (mini:IsMouseOver(4,-4,-4,4) or miniClose:IsMouseOver()) and true or false
    if over ~= closeVisible then
        closeVisible = over
        miniClose:SetAlpha(over and 1 or 0)
    end
end)
local compact = CreateFrame("Frame",nil,full,"MaximizeMinimizeButtonFrameTemplate")
compact:SetSize(controlSize,controlSize)
compact:ClearAllPoints()
compact:SetPoint("TOPRIGHT",close,"TOPLEFT",0,0)
compact.MaximizeButton:Hide()
local shrink = compact.MinimizeButton
shrink:ClearAllPoints()
shrink:SetAllPoints(compact)
shrink:Show()
shrink:SetScript("OnClick",function() GameTooltip:Hide() show(true) end)
shrink:SetScript("OnEnter",function(self)
    app.BazShared.TooltipOwner(GameTooltip,self)
    GameTooltip:SetText("Compact mode")
    GameTooltip:Show()
end)
shrink:SetScript("OnLeave",function() GameTooltip:Hide() end)
-- Clicking the readout opens the full radio: in the studio look it slides
-- the drawer open or shut.
local function expandHint()
    if not studioLook() then return "Open full radio" end
    return studio.IsOpen() and "Close the drawer" or "Open the drawer"
end
local function expandAction()
    if studioLook() then show(studio.IsOpen()) else show(false) end
end
local expand = button(mini,TEXT_LEFT+TEXT_WIDTH/2,48,TEXT_WIDTH,52,"Open full radio",expandAction)
-- The readout is the whole middle cell, so a glow over it just looks
-- like a box; its tooltip says what clicking does.
if expand.glow then expand.glow:Hide() end
expand:RegisterForDrag("LeftButton")
expand:SetScript("OnDragStart",function() mini:GetScript("OnDragStart")(mini) end)
expand:SetScript("OnDragStop",function() mini:GetScript("OnDragStop")(mini) end)

-- Give the lamp its own hit area above the readout, without stealing
-- clicks from the title, progress bar or station controls.
local liveKey=CreateFrame("Button","WoWFMCompactLive",mini)
liveKey:SetSize(44,17)
liveKey:SetPoint("CENTER",mini,"TOPLEFT",TEXT_LEFT+95,-31)
liveKey:SetFrameLevel(expand:GetFrameLevel()+2)
liveKey:RegisterForDrag("LeftButton")
liveKey:SetScript("OnDragStart",expand:GetScript("OnDragStart"))
liveKey:SetScript("OnDragStop",expand:GetScript("OnDragStop"))
local liveText=label(liveKey,28,8.5,31,10)
liveText:SetText("LIVE")
local lamp=liveKey:CreateTexture(nil,"ARTWORK")
lamp:SetSize(16,16)
lamp:SetPoint("CENTER",liveKey,"LEFT",7,0)
lamp:SetAtlas("common-radiobutton-dot")
lamp:SetDesaturated(true)
local function showLiveHint()
    app.BazShared.TooltipOwner(GameTooltip,liveKey)
    if app.isLive() then
        GameTooltip:SetText("Live on "..stations[app.db.station].name)
        GameTooltip:AddLine("Following the shared station schedule.",1,.96,.88,true)
    else
        GameTooltip:SetText("Go live on "..stations[app.db.station].name)
        GameTooltip:AddLine("Click to join the current broadcast from the start of the recording.",1,.96,.88,true)
        if app.db.localOnly then GameTooltip:AddLine("Turns on the shared schedule in Playback.",1,.82,0,true) end
    end
    GameTooltip:Show()
end
local function updateLamp()
    local lit=app.isLive()
    lamp:SetVertexColor(lit and 1 or .46,lit and .12 or .43,lit and .06 or .39)
    if liveKey:IsMouseOver() then liveText:SetTextColor(1,.88,.55)
    elseif lit then liveText:SetTextColor(1,.32,.20)
    else liveText:SetTextColor(.66,.60,.52) end
    if GameTooltip:IsOwned(liveKey) then showLiveHint() end
end
liveKey:SetScript("OnEnter",function() updateLamp() showLiveHint() end)
liveKey:SetScript("OnLeave",function() GameTooltip:Hide() updateLamp() end)
liveKey:SetScript("OnClick",function() app.goLive() end)

-- The power button sits in the middle of the last cell, the icon's size.
local miniPower = powerButton(mini,mini:GetWidth()*7/8,48,40)
-- Dividers like the character select bar's, one beside the station icon
-- and one beside the power button, each as far from it as the frame's
-- inner edge is on its other side, so both look evenly padded.
if app.copperDivider then
    local width,half,size = mini:GetWidth(),app.COPPER_DIVIDER_HALF,40
    local iconLeft = width/8 - size/2
    local gap = iconLeft - app.COPPER_INNER_LEFT
    app.copperDivider(mini, iconLeft + size + gap + half)
    local powerRight = width*7/8 + size/2
    gap = width - app.COPPER_INNER_RIGHT - powerRight
    app.copperDivider(mini, powerRight - size - gap - half)
end
miniPower:SetNormalTexture(art.."Power.tga")
-- The station icon wears the action button frame BazBars' buttons do.
local function badge(parent)
    return app.BazShared.ActionIcon(parent,40)
end
local stationKey=CreateFrame("Button","WoWFMCompactStation",mini)
-- The station icon sits in the middle of the first cell.
stationKey:SetPoint("CENTER",mini,"TOPLEFT",mini:GetWidth()/8,-48)
stationKey:SetSize(40,40)
stationKey:RegisterForClicks("LeftButtonUp","RightButtonUp")
stationKey:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square","ADD")
local stationIcon=badge(stationKey)
local function stationHint()
    local s=stations[app.db.station]
    app.BazShared.TooltipOwner(GameTooltip,stationKey)
    GameTooltip:SetText(s.name.."   "..s.dial)
    GameTooltip:AddLine("Left-click for next station",1,.96,.88)
    GameTooltip:AddLine("Right-click for previous station",1,.96,.88)
    GameTooltip:Show()
end
stationKey:SetScript("OnEnter",stationHint)
stationKey:SetScript("OnLeave",function() GameTooltip:Hide() end)
stationKey:SetScript("OnClick",function(_,which)
    app.step(which=="RightButton" and -1 or 1)
end)

-- A single mouse-transparent notice. Its clock runs only while on screen.
local function createNotice()
    local f=CreateFrame("Frame","WoWFMNowPlaying",UIParent)
    f:Hide()
    f:SetScale(app.scale())
    f:SetSize(342,78)
    f:SetPoint("TOP",UIParent,"TOP",0,-96)
    f:SetFrameStrata("MEDIUM")
    f:EnableMouse(false)
    local bg=f:CreateTexture(nil,"BACKGROUND")
    if app.copper(f,true) then
        bg:SetPoint("TOPLEFT",4,-4)
        bg:SetPoint("BOTTOMRIGHT",-4,4)
        bg:SetColorTexture(.085,.049,.028,.96)
    else
        bg:SetAllPoints()
        bg:SetTexture(art.."Mini.tga")
    end
    local slot=CreateFrame("Frame",nil,f)
    slot:SetSize(40,40)
    slot:SetPoint("CENTER",f,"TOPLEFT",37,-39)
    f.icon=badge(slot)
    f.station=label(f,194,21,258,11)
    f.title=label(f,194,39,258,16)
    f.artist=label(f,194,57,258,12)
    for _,line in ipairs({f.station,f.title,f.artist}) do line:SetJustifyH("LEFT") end
    f.station:SetTextColor(1,.82,0)
    f.title:SetTextColor(1,.96,.82)
    f.artist:SetTextColor(.87,.76,.58)
    app.applyFonts()
    f:SetScript("OnUpdate",function(self,dt)
        self.age=self.age+dt
        if self.age>=5 then self:Hide() return end
        self:SetAlpha(math.min(1,self.age/.18,(5-self.age)/.55))
    end)
    return f
end
local lastTitle,lastPreset
local function notify(i,text)
    local track=app.on and not app.problem and app.track
    local current=track and track.title or nil
    local changed=current~=lastTitle or i~=lastPreset
    lastTitle,lastPreset=current,i
    if not track or track.isBreak or app.db.hideNowPlaying or full:IsShown() or mini:IsShown() then
        if toast then toast:Hide() end
        return
    end
    -- DJ handoffs and preference refreshes keep the same title.
    if not changed then return end
    toast=toast or createNotice()
    toast.age=0
    toast:SetAlpha(0)
    toast:Show()
    local s=stations[i]
    toast.icon:SetTexture(app.stationIcons[i] or "Interface\\Icons\\INV_Misc_QuestionMark")
    fit(toast.station,s.name.."   "..s.dial,11)
    fit(toast.title,text,16)
    fit(toast.artist,track.artist or track.title:match("^(.-) %- ") or s.genre or "",12)
end
local keys = {}
local function keyX(i) return 256+37*(i-(math.min(8,#stations)+1)/2) end
for i,s in ipairs(stations) do
    if i>8 then break end
    local key = button(cabinet,keyX(i),201,35,26,s.dial.."  "..s.name.."\n"..s.genre,
        function() app.tune(i,true) end,"UIPanelButtonTemplate")
    keys[i] = key
    key:SetText(tostring(i))
end
guide = app.createGuide(full)
local function toggleGuide()
    if guide:IsShown() then guide:Hide() return end
    guide:Show()
end
local function recent()
    show(false)
    guide.ShowRecent()
end
local function favorites()
    show(false)
    guide.ShowFavorites()
end
full:HookScript("OnHide",function() guide:Hide() end)
local screen = button(cabinet,256,110,276,100,"Station guide",toggleGuide)
local function nextLines()
    if app.sleep then
        GameTooltip:AddLine(app.sleepLabel(),1,.82,0)
        if app.sleep=="end" then return end
    end
    if app.problem or not app.on or not app.track then return end
    if app.followUp then
        GameTooltip:AddLine("Following • "..app.stories[app.followUp.number].title,1,.82,0)
        GameTooltip:AddLine("Next • "..app.followUp.chapter.item.title,1,.96,.88,true)
        return
    end
    local id=app.db.station
    local hint=app.soloHint(id)
    local spot=app.upcomingBreak(id)
    if spot then GameTooltip:AddLine("Next • "..spot.title,1,.96,.88,true) end
    if hint then GameTooltip:AddLine(hint,1,.82,0) return end
    local item,target
    if app.story then
        local chapter=app.story.reel.chapters[app.story.index+1]
        if not chapter then
            GameTooltip:AddLine(app.story.catalog==app.series and "Final episode • Standby follows" or "Final chapter • Standby follows",1,.82,0)
            return
        end
        item,target=chapter.item,chapter.id
    elseif app.mix then
        local song,_,station=app.mixNext()
        item,target=song,station
    else
        item=app.preview(id)
    end
    if not item then return end
    local prefix=spot and "Then" or "Next"
    local source=target and target~=id and stations[target].name.." • " or ""
    GameTooltip:AddLine(prefix.." • "..source..item.title,1,.96,.88,true)
end
local function followStory()
    local links=guide.FollowOptions()
    if not app.followUp and #links>1 then
        show(false)
        guide.ChooseFollow(links)
        return
    end
    local _,reason=app.followStory(app.followUp and 0 or links[1] and links[1].number)
    print("WoW FM • "..reason)
end
local function displayControls(display, hint, action)
    display:RegisterForClicks("LeftButtonUp","RightButtonUp")
    display:SetScript("OnClick",function(_,which)
        GameTooltip:Hide()
        if which=="RightButton" and IsControlKeyDown() then
            local entry=app.track and app.recentPrograms()[1]
            if entry then guide.ToggleFavorite(entry.id,entry.item,entry.version) end
        elseif which=="RightButton" and IsShiftKeyDown() then followStory()
        elseif which == "RightButton" then app.nextTrack()
        elseif IsControlKeyDown() then favorites()
        elseif IsShiftKeyDown() then recent()
        elseif action then action() end
    end)
    display:SetScript("OnEnter",function(self)
        app.BazShared.TooltipOwner(GameTooltip,self)
        GameTooltip:SetText(app.track and app.track.title or stations[app.db.station].name)
        nextLines()
        if hint then GameTooltip:AddLine("Left-click • "..(type(hint)=="function" and hint() or hint),1,.82,0) end
        if app.followUp then
            GameTooltip:AddLine("Right-click • Next chapter",1,.82,0)
            GameTooltip:AddLine("Shift-right-click • Cancel follow",1,.82,0)
        elseif app.story then
            local reel=app.story.reel
            GameTooltip:AddLine(reel.title.." • "..app.story.index.."/"..#reel.chapters,1,.96,.88)
            local last=app.story.index==#reel.chapters
            if app.story.catalog==app.series then
                GameTooltip:AddLine(last and "Right-click • Finish series" or "Right-click • Next episode",1,.82,0)
            else
                GameTooltip:AddLine(last and "Right-click • Finish story" or "Right-click • Next chapter",1,.82,0)
            end
        elseif app.mix then
            GameTooltip:AddLine("Right-click • Next song in FM Mix",1,.82,0)
        elseif app.on and (#stations[app.db.station].tracks > 1 or (app.track and app.track.isBreak)) then
            GameTooltip:AddLine("Right-click • Next track",1,.82,0)
        end
        if not app.followUp then
            local links=guide.FollowOptions()
            if #links>0 then
                GameTooltip:AddLine("Shift-right-click • Follow "..(#links==1 and app.stories[links[1].number].title or "a story"),1,.82,0,true)
            end
        end
        GameTooltip:AddLine("Shift-click • Recently played",.82,.76,.62)
        GameTooltip:AddLine("Ctrl-click • Favorites",.82,.76,.62)
        if app.track then GameTooltip:AddLine("Ctrl-right-click • Toggle current favorite",.82,.76,.62) end
        GameTooltip:Show()
    end)
end
displayControls(screen,"Station guide",toggleGuide)
displayControls(expand,expandHint,expandAction)
studio=app.createStudio(mini,label,fit,button,powerButton,volumeControl,displayControls,toggleGuide)
studio.AttachGuide(guide)
-- One size for every WoW FM window. The guide sits inside the radio and
-- scales with it; the drawer and the now playing notice follow the setting.
function app.scale()
    local value=app.db and tonumber(app.db.scale)
    return value and math.min(1.5,math.max(.5,value)) or 1
end
function app.setScale(value)
    app.db.scale=value
    local s=app.scale()
    for _,f in ipairs({full,mini,WoWFMDrawer,toast}) do
        if f then f:SetScale(s) end
    end
    for _,f in ipairs({full,mini}) do
        if f:IsShown() then
            f:ClearAllPoints()
            f:SetPoint("CENTER",UIParent,"CENTER",(app.db.x or 0)/s,(app.db.y or 0)/s)
            f.UpdateEdge()
        end
    end
    if guide and guide:IsShown() and guide.Place then guide.Place() end
end
-- The drawer goes with the bar.
mini:HookScript("OnHide",function() studio.SetOpen(false,true) end)
-- The bar and drawer as one frame, for the station guide to sit beside.
-- A child of the bar, so it shows with it, but outside the drawer, so the
-- drawer's edges don't cut the guide off.
stack=CreateFrame("Frame","WoWFMStack",mini)
stack:SetPoint("TOPLEFT",mini,"TOPLEFT")
stack:SetPoint("BOTTOMRIGHT",studio.drawer,"BOTTOMRIGHT")
-- The bar's tooltips open beside the bar and drawer, so an open drawer
-- isn't covered by them.
for _,control in ipairs({expand,stationKey,miniPower,liveKey}) do control.tooltipBeside=stack end
screen:RegisterForDrag("LeftButton")
screen:SetScript("OnDragStart",function() full:GetScript("OnDragStart")(full) end)
screen:SetScript("OnDragStop",function() full:GetScript("OnDragStop")(full) end)
-- Measure only on refresh. The clock tick never rebuilds a chapter list.
local marks={}
local storyStart,storyLength
local function chapterMark(parent)
    local mark=parent:CreateTexture(nil,"OVERLAY",nil,2)
    mark:SetSize(1,6)
    mark:SetColorTexture(1,.90,.64,1)
    return mark
end
local function measureStory()
    storyStart,storyLength=nil,nil
    for _,pair in ipairs(marks) do pair.full:Hide() pair.mini:Hide() end
    local session=app.story
    if not session or not app.db.storyClock then return end
    local starts,total={},0
    for i,chapter in ipairs(session.reel.chapters) do
        starts[i]=total
        total=total+(session.lengths[i] or app.storyVersion(chapter.item).seconds)
    end
    storyStart,storyLength=starts[session.index],total
    if app.db.hideProgress then return end
    for n=2,#starts do
        local pair=marks[n-1]
        if not pair then
            pair={full=chapterMark(cabinet),mini=chapterMark(mini)}
            marks[n-1]=pair
        end
        local fraction=starts[n]/total
        pair.full:ClearAllPoints()
        pair.full:SetPoint("CENTER",cabinet,"TOPLEFT",126+260*fraction,-132)
        pair.full:Show()
        pair.mini:ClearAllPoints()
        pair.mini:SetPoint("CENTER",miniRail,"LEFT",RAIL_WIDTH*fraction,0)
        pair.mini:Show()
    end
end
local function meter(visible,fraction)
    visible=visible and not app.db.hideProgress
    progress:SetShown(visible)
    miniRail:SetShown(visible)
    miniFill:SetShown(visible)
    if visible then
        progress:SetWidth(math.max(1,260*fraction))
        miniFill:SetWidth(math.max(1,RAIL_WIDTH*fraction))
    end
end
local function mmss(seconds)
    seconds=math.max(0,math.ceil(seconds))
    return string.format("%d:%02d",math.floor(seconds/60),seconds%60)
end
-- The wheel over the compact power button sets the volume. While it
-- turns, and for a moment after, the bottom row shows the level.
local volumeShown=0
local function tick()
    if GetTime()<volumeShown then
        local level=app.radioLevel() or 0
        miniMode:SetText("VOLUME")
        miniTime:SetText(math.floor(level*100+.5).."%")
        miniRail:Show()
        miniFill:Show()
        miniFill:SetWidth(math.max(1,RAIL_WIDTH*level))
        return
    end
    if studio.IsOpen() then
        studio.UpdateClock()
    end
    pageTitle(title)
    pageTitle(miniTitle)
    if not app.track then
        miniTime:SetText("")
        meter(false)
        return
    end
    local offset = app.track.intro or 0
    local played=app.elapsed()
    local elapsed=played-offset
    local position=storyLength and storyStart+math.min(played,app.track.seconds) or elapsed
    local duration=storyLength or app.track.seconds-offset
    if elapsed < 0 then
        local left=mmss(-elapsed)
        status:SetText("DJ  "..left)
        miniMode:SetText("SONG IN")
        miniTime:SetText(left)
        meter(storyLength~=nil,storyLength and position/duration)
        return
    end
    local mode=app.mix and "MIX"
    if app.story then mode=app.story.index.."/"..#app.story.reel.chapters end
    miniMode:SetText(mode or (app.track.isBreak and "BREAK" or "ON AIR"))
    local clock=app.db.timeLeft and "-"..mmss(duration-position) or mmss(math.floor(position))
    miniTime:SetText(clock)
    if app.story then
        status:SetFormattedText("%d/%d  %s",app.story.index,#app.story.reel.chapters,clock)
    else
        status:SetText(mode and mode.." "..clock or clock)
    end
    meter(true,math.min(1,position/duration))
end
local function updateClock(self,dt)
    if not app.track then return end
    self.clock = (self.clock or 0)+dt
    if self.clock > .25 then self.clock = 0 tick() end
end
miniPower.wheelHint="Wheel • Volume"
miniPower:EnableMouseWheel(true)
miniPower:SetScript("OnMouseWheel",function(self,delta)
    local level=app.radioLevel()
    if not level then return end
    app.setRadioLevel(level+delta*.05)
    refreshVolume()
    volumeShown=GetTime()+1.5
    tick()
    C_Timer.After(1.6,function() if GetTime()>=volumeShown then app.refresh() end end)
    if GameTooltip:IsOwned(self) then self:GetScript("OnEnter")(self) end
end)
for _,receiver in ipairs({full,mini}) do
    receiver:SetScript("OnUpdate",updateClock)
    -- Hooked, not set: the bar has its own OnShow for its hangers.
    receiver:HookScript("OnShow",function()
        if toast then toast:Hide() end
        tick()
    end)
end
local map,refreshMap
local audioWatch
local function checkPlayback()
    app.checkAudio(false)
end
function app.refresh()
    if not app.track then app.restoreMusic() end
    refreshVolume()
    local i = app.db.station
    local s = stations[i]
    local on = app.on
    -- Independent of visibility, minimap settings and the display update loop.
    if on and not audioWatch and C_Timer.NewTicker and C_Sound and C_Sound.IsPlaying then
        audioWatch=C_Timer.NewTicker(.5,checkPlayback)
    elseif not on and audioWatch then
        audioWatch:Cancel()
        audioWatch=nil
    end
    local text = not on and "Standby" or app.problem or (app.track and (app.track.episode or app.track.title)) or s.genre
    local state = not on and "OFF" or app.problem and "NO SIGNAL" or app.track and "ON AIR" or "OFF AIR"
    if app.mix then state="MIX" end
    if app.story then state=app.story.index.."/"..#app.story.reel.chapters end
    if app.track and app.track.isBreak then text=text:match(" • (.+)$") or text end
    -- DJ talk plays with an empty title line, the way a radio shows nothing
    -- new while the hosts are talking. The guide and Find still name it.
    if app.track and app.track.talk and on and not app.problem then text="" end
    freq:SetText(s.dial)
    name:SetText(s.name)
    status:SetText(state)
    setTitle(title,text)
    stationIcon:SetTexture(app.stationIcons[i] or "Interface\\Icons\\INV_Misc_QuestionMark")
    stationIcon:SetDesaturated(not on)
    if GameTooltip:IsOwned(stationKey) then stationHint() end
    notify(i,text)
    updateLamp()
    fit(miniDial,s.dial,12)
    fit(miniName,s.name,13)
    setTitle(miniTitle,text)
    miniMode:SetText(state)
    for _,t in ipairs({name,title,miniName,miniTitle}) do
        t:SetTextColor(on and 1 or .66,on and .96 or .58,on and .84 or .49)
    end
    freq:SetTextColor(1,.82,0)
    status:SetTextColor(1,.82,0)
    for n,key in ipairs(keys) do
        if on and n == i then key:LockHighlight() else key:UnlockHighlight() end
    end
    amStrip:SetShown(s.band=="AM")
    for _,number in ipairs(amNumbers) do number:SetShown(s.band=="AM") end
    for n,mark in ipairs(markers) do
        mark:SetShown(stations[n].band==s.band and (not on or n~=i))
    end
    needle:ClearAllPoints()
    needle:SetPoint("CENTER",cabinet,"TOPLEFT",s.dialX,-66)
    needle:SetShown(on)
    cap:SetShown(on)
    led:ClearAllPoints()
    led:SetPoint("CENTER",cabinet,"TOPLEFT",keyX(i),-219)
    led:SetShown(on and i<=8)
    measureStory()
    studio.Refresh(i,state,text)
    guide.Refresh()
    tick()
    if app.launcher then app.launcher:RefreshTooltip() end
    for _,display in ipairs({screen,expand}) do
        if GameTooltip:IsOwned(display) then display:GetScript("OnEnter")(display) end
    end
end
full:HookScript("OnEvent",function()
    if app.db then app.refresh() end
end)
for _,f in ipairs({full,mini}) do
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel",function(_,delta) app.step(delta>0 and 1 or -1) end)
end
-- The minimap button comes from BazLib's launcher: its look, dragging
-- around the minimap, its live tooltip and the minimap / compartment / off
-- choice. What the tooltip says and what each click does are WoW FM's.
local mapClick
app.launcher = app.BazLauncher:Create({
    name = "WoW FM", icon = "Interface\\Icons\\INV_Misc_EngGizmos_20",
    store = function() return app.db or WoWFMDB end,
    settings = function() mapClick("LeftButton") end,
    rightClick = { "toggle the radio", function() mapClick("RightButton") end },
    middleClick = { "open the station guide", function() mapClick("MiddleButton") end },
    defaultAngle = 225,
    description = "Where to open WoW FM from: a minimap button, the addon compartment menu, or neither. If the compartment menu is unavailable, its option uses the minimap button. /wowfm always works.",
})
map = app.launcher:GetButton()
local lastStamp
local function mapStatus()
    local item=app.track
    if app.problem then return "No signal" end
    if not item then return app.on and "Off air" or "Standby" end
    local elapsed=app.elapsed()
    if item.intro and elapsed<item.intro then return "DJ • Song in "..mmss(item.intro-elapsed) end
    local mode=app.story and (app.story.reel.title.." • "..app.story.index.."/"..#app.story.reel.chapters)
        or app.mix and "FM Mix" or "On air"
    if storyLength then
        local unit=app.story.catalog==app.series and "series" or "story"
        return mode.." • "..mmss(storyLength-storyStart-elapsed).." left in "..unit
    end
    return mode.." • "..mmss(item.seconds-elapsed).." left"
end
refreshMap=function(stamp)
    lastStamp=stamp or mapStatus()
    local s=stations[app.db.station]
    GameTooltip:SetText("WoW FM • "..s.dial.." • "..s.name)
    GameTooltip:AddLine(lastStamp,1,.82,0,true)
    if app.problem then
        GameTooltip:AddLine(app.problem,1,.5,.25,true)
    elseif app.track then
        GameTooltip:AddLine(app.track.title,1,1,1,true)
        nextLines()
    end
    for _,hint in ipairs(app.launcher:Hints()) do GameTooltip:AddLine(hint,.82,.76,.62) end
    GameTooltip:AddLine("Shift-click for recently played",.82,.76,.62)
    GameTooltip:AddLine("Ctrl-click for favorites",.82,.76,.62)
end
-- Live: rebuilt whenever the status line changes while you hover.
app.launcher.options.tooltip = function() if app.db then refreshMap() end end
app.launcher.options.tooltipKey = function() return app.db and mapStatus() end
function mapClick(which)
    if which=="RightButton" then toggle()
    elseif which=="MiddleButton" then show(false) guide:Show()
    elseif IsControlKeyDown() then favorites()
    elseif IsShiftKeyDown() then recent()
    else app.openSettings() end
end
function app.centerRadio()
    app.db.x,app.db.y = 0,0
    show(app.db.compact)
end
local lastLook
function app.applyPreferences()
    app.applyFonts()
    -- Changing between the studio and classic looks moves whatever radio
    -- is on screen to its counterpart.
    local look=studioLook()
    if look~=lastLook then
        local open=full:IsShown() or mini:IsShown()
        if lastLook~=nil and open then
            if look then full:Hide() else studio.SetOpen(false,true) mini:Hide() end
            show(app.db.compact)
        end
        lastLook=look
    end
    full:ApplySkin(app.db.skin)
    mini:ApplySkin(app.db.skin)
    full:EnableMouseWheel(not app.db.noWheel)
    mini:EnableMouseWheel(not app.db.noWheel)
    app.refresh()
end
app.loginButton=map
-- Remember whether the radio was open, and which one, so it is still on
-- screen after a reload or the next time you log in.
map:RegisterEvent("PLAYER_LOGOUT")
map:SetScript("OnEvent",function(_,event)
    if event=="PLAYER_LOGOUT" then
        if app.db then app.db.open = full:IsShown() or mini:IsShown() end
        return
    end
    WoWFMDB = WoWFMDB or {}
    app.db = WoWFMDB
    app.restorePresets(app.db)
    -- The brass, cherry and smoke finishes are gone: their radio is the
    -- Forever one now.
    if app.db.skin and app.db.skin~="auto" then app.db.skin="forever" end
    if stations[app.db.storyHome] then app.db.station=app.db.storyHome end
    app.db.storyHome=nil
    if not stations[app.db.station] then app.db.station = 1 end
    if app.db.click == nil then app.db.click = true end
    -- The old "Show minimap button" toggle becomes the launcher choice.
    if app.db.hideMap ~= nil then
        if app.db.launcherMode == nil then app.db.launcherMode = app.db.hideMap and "off" or "minimap" end
        app.db.hideMap = nil
    end
    app.setScale(app.db.scale)
    app.tune(app.db.station,false)
    app.installSettings()
    app.applyPreferences()
    app.launcher:Initialize()
    if not app.db.seen then app.db.seen = true show(false)
    elseif app.db.open then show(app.db.compact) end
end)
SLASH_WOWFM1 = "/wowfm"
if not SlashCmdList.RADIO and not _G.SLASH_RADIO1 then SLASH_WOWFM2 = "/radio" end
SlashCmdList.WOWFM = function(msg)
    local cmd = msg:lower():match("^%s*(.-)%s*$")
    local id = tonumber(cmd)
    if cmd=="studio" or cmd=="classic" then
        app.db.skin=cmd=="studio" and "auto" or "forever"
        app.applyPreferences()
        show(false)
    elseif stations[id] then app.tune(id,true) show(false)
    elseif cmd == "settings" or cmd == "options" then app.openSettings()
    elseif cmd == "next" then app.nextTrack()
    elseif cmd=="resume" then app.checkAudio(true)
    elseif cmd=="back" then guide.PlayPreviousSong()
    elseif cmd=="recent" or cmd=="history" then recent()
    elseif cmd=="favorites" or cmd=="favourites" then favorites()
    elseif cmd == "mix" then app.toggleMix() show(false)
    elseif cmd == "mix edit" then show(false) guide.EditMix()
    elseif cmd == "queue" then
        if app.mix then show(false) guide.ShowQueue()
        else print("WoW FM • Start FM Mix with /wowfm mix to see its queue.") end
    elseif cmd == "dj" or cmd:match("^dj ") then
        local mode = cmd:match("^dj +(%a+)$")
        if mode == "always" or mode == "auto" or mode == "off" then app.db.dj = mode guide.Refresh() end
        print("WoW FM DJ intros "..(app.db.dj or "auto").."  •  /wowfm dj auto, always, off")
    elseif cmd == "guide" then show(false) toggleGuide()
    elseif cmd=="heard" or cmd:match("^heard ") then
        show(false)
        guide.Find(cmd:match("^heard +(.+)$"),5)
    elseif cmd=="find" or cmd:match("^find ") or cmd=="songs" or cmd:match("^songs ") then
        show(false)
        guide.Find(cmd:match("^%a+ +(.+)$"),cmd:match("^songs") and 2 or 1)
    elseif cmd=="breaks" or cmd:match("^breaks ") then
        local preset,index=cmd:match("^breaks +(%d+) +(%d+)$")
        preset=cmd=="breaks" and app.db.station or tonumber(preset or cmd:match("^breaks +(%d+)$") or "")
        if not stations[preset] or #stations[preset].breaks==0 then
            print("WoW FM • Type /wowfm breaks followed by a preset with station breaks.")
        elseif index then
            local ok,reason=app.playBreak(preset,tonumber(index))
            if ok then guide:Hide() show(false) else print("WoW FM • "..reason) end
        else
            show(false)
            guide.Browse(preset,true)
        end
    elseif (cmd=="shows" or cmd:match("^shows ")) and app.showsID==0 then
        print("WoW FM • Install or enable Trade Chat AM for shows.")
    elseif cmd == "shows" then show(false) guide.Browse(app.showsID)
    elseif cmd=="follow" then followStory()
    elseif cmd=="stories" then show(false) guide.ShowStories()
    elseif cmd=="series" then show(false) guide.ShowStories(nil,nil,app.series)
    elseif cmd:match("^series ") then
        local number,episode=cmd:match("^series +(%d+) +(%d+)$")
        number=tonumber(number or cmd:match("^series +(%d+)$") or "")
        local ok,reason=app.playStory(number,tonumber(episode) or app.storyBookmark(number,app.series) or 1,app.series)
        if ok then guide:Hide() show(false) else print("WoW FM • "..reason) end
    elseif cmd=="resume" or cmd:match("^resume ") then
        local number=tonumber(cmd:match("^resume +(%d+)$") or "")
        local chapter=app.storyBookmark(number)
        if not chapter then
            print("WoW FM • Choose an unfinished story from /wowfm stories. Use /wowfm resume followed by its number.")
            return
        end
        local ok,reason=app.playStory(number,chapter)
        if ok then guide:Hide() show(false) else print("WoW FM • "..reason) end
    elseif cmd:match("^stories ") then
        local number,chapter=cmd:match("^stories +(%d+) +(%d+)$")
        local ok,reason=app.playStory(tonumber(number or cmd:match("^stories +(%d+)$") or ""),tonumber(chapter))
        if ok then guide:Hide() show(false) else print("WoW FM • "..reason) end
    elseif cmd:match("^shows ") then
        local episode=tonumber(cmd:match("^shows +(%d+)$") or "")
        if stations[app.showsID].tracks[episode] then
            app.tune(app.showsID,true,episode)
            show(false)
        else
            print("WoW FM • Choose an episode from 1 to "..#stations[app.showsID].tracks.." or type /wowfm shows.")
        end
    elseif cmd=="sleep" or cmd:match("^sleep ") then
        print("WoW FM • "..app.setSleep(cmd:match("^sleep%s*(.*)$")))
    elseif cmd == "power" then power()
    elseif cmd == "mini" then show(true)
    elseif cmd == "reset" then app.db.x,app.db.y = 0,0 show(false)
    elseif cmd == "map" then app.launcher:SetMode(app.launcher:GetMode() == "minimap" and "off" or "minimap")
    elseif cmd == "click" then
        app.db.click = not app.db.click
        print("WoW FM tuning sound "..(app.db.click and "on" or "off"))
    else toggle() end
    if cmd=="map" or cmd=="click" or cmd:match("^dj ") then app.settings:RefreshVisibleOptions() end
end

end
