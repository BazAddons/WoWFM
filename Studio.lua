local _,app=...
local art="Interface\\AddOns\\WoWFM\\Art\\"
-- Station hosts remain fictional. These are Classic creature display IDs only.
local hosts={
    {"Copper Jack","Booty Bay",7167},
    {"Gravelbeard","Ironforge",3047},
    {"Lacey Lightfoot","Stormwind",5444},
    {"Grizzle Copperpinch","Ratchet",7053},
    {"Finn Oakheart","Goldshire",1291},
    {"Deepwater","Thunder Bluff",5487},
    {"Unit 107.9","Gnomeregan",7028},
    {"Mortimer Graves","Undercity",7632},
}
local function short(t)
    return t.episode or t.title:match(" • (.+)$") or t.title:gsub(" %(Studio%)$","")
end
local function coming(id)
    if app.problem then return "Check audio settings" end
    if not app.on then return "Press power to listen" end
    if app.sleep=="end" then return "Standby" end
    if app.followUp then return short(app.followUp.chapter.item) end
    if app.story then
        local chapter=app.story.reel.chapters[app.story.index+1]
        return chapter and short(chapter.item) or "Standby"
    end
    local spot=app.track and app.upcomingBreak(id)
    if spot then return short(spot) end
    local hint=app.track and app.soloHint(id)
    if hint then return hint:gsub("^.- • ","") end
    local nextItem
    if app.mix then nextItem=app.mixNext() else nextItem=app.preview(id) end
    return nextItem and short(nextItem) or "Standby"
end
local function clock(sec)
    sec=math.max(0,math.floor(sec))
    return string.format("%d:%02d",math.floor(sec/60),sec%60)
end
-- The studio drawer: hangs under the compact bar and slides down from
-- behind it. The bar shows the station, frequency, title, progress and
-- power; the drawer adds the host, the artist, the level meter, the dial,
-- what's up next and the presets. Built from Camelot's own parts: the
-- bar's frame without its hangers, the talent trees' bronze ring, the
-- bank's riveted divider and the stat bars' track.
local W,H=453,454
local OVERLAP=22                 -- how far the drawer tucks up under the bar
local L,R=34,419                 -- content margins
local CW=R-L
local SLIDE=.2                   -- seconds to open or close
function app.createStudio(bar,label,fit,button,power,volume,controls,guide)
    local drawer=CreateFrame("Frame","WoWFMDrawer",UIParent)
    drawer:SetFrameStrata("MEDIUM")
    drawer:SetClipsChildren(true)
    drawer:SetSize(W,1)
    drawer:SetPoint("TOP",bar,"BOTTOM",0,OVERLAP)
    drawer:Hide()
    local face=CreateFrame("Frame","WoWFMStudio",drawer)
    face:SetSize(W,H)
    face:SetPoint("BOTTOM",drawer,"BOTTOM")
    face:EnableMouse(true)
    face:RegisterForDrag("LeftButton")
    for _,event in ipairs({"OnDragStart","OnDragStop"}) do
        face:SetScript(event,function() bar:GetScript(event)(bar) end)
    end
    -- The group finder's painted scene fills the drawer; it is nearly the
    -- drawer's own size, so it hardly stretches.
    if app.copper(face,true,true) then
        app.copperScene(face)
    else
        local bg=face:CreateTexture(nil,"BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(.085,.049,.028,.97)
        local frame=CreateFrame("Frame",nil,face,"BackdropTemplate")
        frame:SetAllPoints()
        frame:SetBackdrop({edgeFile="Interface\\DialogFrame\\UI-DialogBox-Border",edgeSize=22})
        frame:SetBackdropBorderColor(1,.78,.51)
    end
    local function caption(x,y,w,size,gold,right)
        local t=label(face,x+w/2,y,w,size)
        t:SetJustifyH(right and "RIGHT" or "LEFT")
        t:SetTextColor(1,gold and .80 or .92,gold and .45 or .76)
        return t
    end
    local function divider(y)
        local d=app.copperStrip and app.copperStrip(face,"divider",14)
        if not d then return end
        d:SetPoint("LEFT",face,"TOPLEFT",L,-y)
        d:SetPoint("RIGHT",face,"TOPRIGHT",R-W,-y)
    end
    -- The host, in the talent trees' bronze ring.
    local ring=app.copperArt and app.copperArt(face,"ring","OVERLAY")
    local ringSize=86
    local portrait=face:CreateTexture(nil,"ARTWORK")
    portrait:SetSize(ringSize*.8,ringSize*.8)
    portrait:SetPoint("CENTER",face,"TOPLEFT",L+ringSize/2,-(32+ringSize/2))
    if ring then
        ring:SetSize(ringSize,ringSize)
        ring:SetPoint("CENTER",portrait)
    end
    -- The station's icon in the top right, level with the portrait.
    local iconSize=48
    local iconHolder=CreateFrame("Frame",nil,face)
    iconHolder:SetSize(iconSize,iconSize)
    iconHolder:SetPoint("CENTER",face,"TOPLEFT",R-iconSize/2-6,-(32+ringSize/2))
    local stationIcon=app.BazShared.ActionIcon(iconHolder,iconSize)
    -- The text keeps 20 clear of the station icon.
    local textWidth=(R-iconSize-6-20)-(L+ringSize+16)
    local function stationLine(s) return s.dial.."  |cff8a7350|||r  "..s.name end
    -- The station, then who's on and where from, level with the portrait.
    local station=caption(L+ringSize+16,52,textWidth,18,true)
    local host=caption(L+ringSize+16,77,textWidth,15)
    local town=caption(L+ringSize+16,98,textWidth,13)
    town:SetTextColor(.78,.7,.58)
    divider(132)
    local now=caption(L,154,CW,11,true)
    local song=caption(L,176,CW,20)
    local artist=caption(L,198,CW,14)
    -- The level meter.
    local bars={}
    local pitch=CW/50
    for i=1,50 do
        local b=face:CreateTexture(nil,"ARTWORK")
        b:SetPoint("BOTTOMLEFT",face,"TOPLEFT",L+(i-1)*pitch,-300)
        b:SetSize(pitch-2,1)
        b:SetColorTexture(.56,.96,.05)
        bars[i]=b
    end
    divider(316)
    -- The tuning dial: the band's scale, gold marks for its stations and a
    -- needle on the one playing. The needle glides when you retune.
    local DL,DR=L+18,R-18            -- where the scale runs
    local BASE=350                   -- the scale's baseline
    local function bronze(w,h,x,y,a)
        local t=face:CreateTexture(nil,"ARTWORK")
        t:SetSize(w,h)
        t:SetColorTexture(.91,.78,.55,a or .8)
        t:SetPoint("BOTTOM",face,"TOPLEFT",x,-y)
        return t
    end
    local line=bronze(DR-DL,1,(DL+DR)/2,BASE,.45)
    local numbers={}
    for n=0,20 do
        local x=DL+(DR-DL)*n/20
        local major=n%4==0
        bronze(major and 2 or 1,major and 10 or 5,x,BASE,major and .85 or .5)
        if major then
            local number=label(face,x,BASE+9,34,9)
            number:SetJustifyH("CENTER")
            number:SetTextColor(.91,.78,.55)
            numbers[#numbers+1]=number
        end
    end
    local bandLabel=label(face,DL-12,BASE-4,20,9)
    bandLabel:SetJustifyH("CENTER")
    bandLabel:SetTextColor(1,.82,0)
    local function dialX(station)
        local scale=app.bands[station.band]
        return DL+(DR-DL)*(station.frequency-scale.low)/(5*scale.step)
    end
    local marks={}
    for i,station in ipairs(app.stations) do
        local mark=face:CreateTexture(nil,"ARTWORK")
        mark:SetSize(4,2)
        mark:SetColorTexture(1,.82,.3,1)
        mark:SetPoint("BOTTOM",face,"TOPLEFT",dialX(station),-(BASE-14))
        marks[i]=mark
    end
    local needle=face:CreateTexture(nil,"OVERLAY")
    needle:SetSize(2,24)
    needle:SetColorTexture(1,.42,.16,1)
    local needleX,needleTo,needleBand
    local function placeNeedle(x)
        needleX=x
        needle:ClearAllPoints()
        needle:SetPoint("BOTTOM",face,"TOPLEFT",x,-(BASE+2))
    end
    local glide=CreateFrame("Frame",nil,face)
    glide:Hide()
    glide:SetScript("OnUpdate",function(self,dt)
        local gap=needleTo-needleX
        if math.abs(gap)<.5 then placeNeedle(needleTo) self:Hide() return end
        placeNeedle(needleX+gap*math.min(1,dt*10))
    end)
    local function updateDial(id)
        local station=app.stations[id]
        local scale=app.bands[station.band]
        bandLabel:SetText(station.band)
        for n,number in ipairs(numbers) do number:SetText(tostring(scale.low+(n-1)*scale.step)) end
        for i,mark in ipairs(marks) do mark:SetShown(app.stations[i].band==station.band) end
        local x=dialX(station)
        -- Glide along one band; jump when the band changes.
        if needleX and needleBand==station.band and drawer:IsVisible() then
            needleTo=x
            glide:Show()
        else
            glide:Hide()
            placeNeedle(x)
        end
        needleBand=station.band
        needle:SetAlpha(app.on and 1 or .35)
    end
    face.dialX=function() return needleX end
    divider(380)
    -- What's up next sits under the song playing now.
    local up=caption(L,226,CW,11,true)
    local nextSong=caption(L,246,CW,16)
    up:SetText("UP NEXT")
    local keys={}
    local count=#app.stations
    for i,s in ipairs(app.stations) do
        local key=button(face,(L+R)/2+(i-(count+1)/2)*40,412,34,24,s.dial.."  "..s.name.."\n"..s.genre,
            function() app.tune(i,true) end,"UIPanelButtonTemplate")
        key:SetText(tostring(i))
        keys[i]=key
    end
    local screen=button(face,(L+R)/2,116,CW,180,"Station guide",guide)
    if screen.glow then screen.glow:Hide() end
    controls(screen,"Station guide",guide)
    screen:RegisterForDrag("LeftButton")
    for _,event in ipairs({"OnDragStart","OnDragStop"}) do
        screen:SetScript(event,function() bar:GetScript(event)(bar) end)
    end
    local more=button(face,(L+R)/2,236,CW,40,"Station guide",guide)
    if more.glow then more.glow:Hide() end
    more:SetScript("OnEnter",function()
        app.BazShared.TooltipOwner(GameTooltip,more)
        GameTooltip:SetText(coming(app.db.station))
        GameTooltip:AddLine("Click for the station guide",1,.82,0)
        GameTooltip:Show()
    end)
    -- Tooltips open beside the drawer, not over it.
    for _,control in ipairs({screen,more,unpack(keys)}) do control.tooltipBeside=drawer end
    local lastId,lastFrame,lastSource
    -- A visualizer from the song's loudness track (A to Z, 12 a second).
    -- The game gives no spectrum, so each bar reads the track a few
    -- samples apart and has its own shape, fuller in the lows and falling
    -- off toward the highs. Bars jump up and fall back under gravity.
    local TALL=25                     -- tallest bar
    local heights,targets,shape,lag={},{},{},{}
    for i=1,#bars do
        heights[i],targets[i]=0,0
        local f=(i-1)/(#bars-1)
        shape[i]=.55+.45*math.sin(math.pi*math.min(1,f*1.4+.15))-.25*f
        lag[i]=(i*7)%5-2              -- -2..2 samples, spread unevenly
    end
    local function sample(source,at)
        local value=at>0 and source:byte(at)
        return value and (value-65)/25 or 0
    end
    local function pulse(dt)
        local item=app.track
        local t=app.elapsed()
        local data=item and app.levels[item.title]
        local offset=item and item.intro or 0
        local intro=t<offset
        local source=data and (intro and data[item.follow and 3 or 1] or data[2] or data[1])
        local frame=source and math.floor((intro and t or t-offset)*12) or -1
        local shown=not app.db.hideProgress and source~=nil
        if frame~=lastFrame or source~=lastSource then
            lastFrame,lastSource=frame,source
            for i=1,#bars do
                if source then
                    local level=sample(source,frame+lag[i])
                    -- A little flutter per bar, so neighbors don't move as one.
                    local flutter=.75+.25*math.abs(math.sin(frame*1.7+i*2.3))
                    targets[i]=math.min(1,level*shape[i]*flutter*1.25)
                else
                    targets[i]=0
                end
            end
        end
        for i,b in ipairs(bars) do
            local h,target=heights[i],targets[i]
            if target>h then
                h=h+(target-h)*math.min(1,(dt or 1)*30)
            else
                h=math.max(target,h-(dt or 1)*1.6)
            end
            heights[i]=h
            b:SetHeight(1+h*(TALL-1))
            b:SetShown(shown)
        end
    end
    face:SetScript("OnUpdate",function(self,dt)
        if not app.track or app.db.hideProgress then return end
        pulse(dt)
    end)
    function face.UpdateClock(wait)
        local item=app.track
        local offset=item and item.intro or 0
        local intro=item and app.elapsed()<offset
        now:SetText(wait and "STARTS IN  "..clock(wait) or not item and "STATION" or
            intro and "DJ INTRODUCTION" or item.isBreak and "STATION BREAK" or "NOW PLAYING")
    end
    function face.Refresh(id,state,text)
        if not drawer:IsShown() then return end
        local s,item=app.stations[id],app.track
        local h=hosts[id] or {s.name,s.genre}
        if lastId~=id then
            lastId=id
            portrait:SetTexture("Interface\\Icons\\INV_Misc_EngGizmos_20")
            if h[3] and SetPortraitTextureFromCreatureDisplayID then
                SetPortraitTextureFromCreatureDisplayID(portrait,h[3])
            end
        end
        stationIcon:SetTexture("Interface\\Icons\\"..(app.stationIcons[id] or "INV_Misc_QuestionMark"))
        stationIcon:SetDesaturated(not app.on)
        -- One size for every station's line: the largest at which even the
        -- longest name fits, so it doesn't change size as you tune.
        local size=18
        for _,other in ipairs(app.stations) do
            station:SetText(stationLine(other))
            app.fontSize(station,size)
            while size>10 and station:IsTruncated() do
                size=size-1
                app.fontSize(station,size)
            end
        end
        station:SetText(stationLine(s))
        app.fontSize(station,size)
        fit(host,(hosts[id] and "With " or "")..h[1],15)
        fit(town,h[2],13)
        fit(song,item and short(item) or text,20)
        local by=item and (item.artist or item.title:match("^(.-) %- ") or item.title:match("^(.-) • "))
        fit(artist,by or s.genre,14)
        up:SetText(app.followUp and "UP NEXT  •  STORY" or "UP NEXT")
        fit(nextSong,coming(id),16)
        for n,key in ipairs(keys) do
            if n==id then key:LockHighlight() else key:UnlockHighlight() end
        end
        updateDial(id)
        lastFrame=nil
        pulse()
    end
    -- Sliding: the drawer's height runs between closed and open, and the
    -- face hangs from its bottom, so the content slides out from under
    -- the bar. A separate driver runs the animation, since a hidden
    -- drawer gets no updates of its own.
    local height,from,target,started=1,1,1,nil
    local driver=CreateFrame("Frame")
    local function apply(h)
        height=h
        drawer:SetHeight(math.max(1,h))
        drawer:SetShown(h>1)
    end
    driver:Hide()
    driver:SetScript("OnUpdate",function(self)
        local f=math.min(1,(GetTime()-started)/SLIDE)
        apply(from+(target-from)*(1-(1-f)^3))
        if f>=1 then self:Hide() end
    end)
    function face.SetOpen(open,instant)
        target=open and H or 1
        if instant or not bar:IsVisible() then
            driver:Hide()
            apply(target)
            if open then app.refresh() end
            return
        end
        if target==height then return end
        if open then
            drawer:Show()
            app.refresh()
        end
        from,started=height,GetTime()
        driver:Show()
    end
    function face.IsOpen() return target>1 end
    face.drawer=drawer
    return face
end
