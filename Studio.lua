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
    drawer:SetFrameStrata(bar:GetFrameStrata())
    drawer:SetFrameLevel(2)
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
    local frameParts={}
    for _,r in ipairs({face:GetRegions()}) do frameParts[r]=true end
    for _,c in ipairs({face:GetChildren()}) do frameParts[c]=true end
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
    -- The bar above already shows the station's icon, so the header text
    -- runs to the drawer's right margin.
    local textWidth=R-(L+ringSize+16)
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
        b:SetColorTexture(1,.68,.18)      -- amber, with the frame's gold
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
    local count=math.min(8,#app.stations)
    for i,s in ipairs(app.stations) do
        if i>count then break end
        local key=button(face,(L+R)/2+(i-(count+1)/2)*40,412,34,24,s.dial.."  "..s.name.."\n"..s.genre,
            function() app.tune(i,true) end,"UIPanelButtonTemplate")
        key:SetText(tostring(i))
        keys[i]=key
    end
    -- The Stations tab is the way to the guide, so a plain click on the
    -- screen does nothing; the modifier clicks and right-click still work.
    local screen=button(face,(L+R)/2,116,CW,180,nil,function() end)
    if screen.glow then screen.glow:Hide() end
    controls(screen,nil,nil)
    screen:RegisterForDrag("LeftButton")
    for _,event in ipairs({"OnDragStart","OnDragStop"}) do
        screen:SetScript(event,function() bar:GetScript(event)(bar) end)
    end
    local more=button(face,(L+R)/2,236,CW,40,nil,function() end)
    if more.glow then more.glow:Hide() end
    more:SetScript("OnEnter",function()
        app.BazShared.TooltipOwner(GameTooltip,more)
        GameTooltip:SetText(coming(app.db.station))
        GameTooltip:Show()
    end)
    -- Tooltips open beside the drawer, not over it.
    for _,control in ipairs({screen,more,unpack(keys)}) do control.tooltipBeside=drawer end
    local lastId,lastFrame,lastSource,barsShown
    -- A visualizer from the song's loudness track (A to Z, 12 a second).
    -- The game gives no spectrum, so the low bars follow the loudness and
    -- the high bars follow its changes (the hits and beats), blended across
    -- the meter so every part of it moves. Each bar reads the track a few
    -- samples apart and has its own flutter. Bars jump up and fall back
    -- under gravity.
    local TALL=25                     -- tallest bar
    local heights,targets,shape,lag={},{},{},{}
    for i=1,#bars do
        heights[i],targets[i]=0,0
        local f=(i-1)/(#bars-1)
        shape[i]=.88+.12*math.sin(math.pi*(f*.8+.1))-.08*f
        lag[i]=(i*7)%5-2              -- -2..2 samples, spread unevenly
    end
    local function sample(source,at)
        local value=at>0 and source:byte(at)
        return value and (value-65)/25 or 0
    end
    local function pulse(dt)
        local item=app.track
        local t=app.elapsed()
        local levels=app.stations[app.db.station].levels
        local data=item and levels and levels[item.title]
        local offset=item and item.intro or 0
        local intro=t<offset
        local source=data and (intro and data[item.follow and 3 or 1] or data[2] or data[1])
        local frame=source and math.floor((intro and t or t-offset)*12) or -1
        local shown=not app.db.hideProgress and source~=nil
        if frame~=lastFrame or source~=lastSource then
            lastFrame,lastSource=frame,source
            for i=1,#bars do
                if source then
                    local at=frame+lag[i]
                    local level=sample(source,at)
                    local hit=math.min(1,math.abs(level-sample(source,at-1))*3.5+level*.45)
                    local f=(i-1)/(#bars-1)
                    local mix=level*(1-f*.6)+hit*f*.6
                    -- A little flutter per bar, so neighbors don't move as one;
                    -- more toward the highs, which jump about more.
                    local flutter=(.78-.12*f)+(.22+.12*f)*math.abs(math.sin(frame*1.7+i*2.3))
                    targets[i]=math.min(1,mix*shape[i]*flutter*1.3)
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
            if h~=heights[i] then
                heights[i]=h
                b:SetHeight(1+h*(TALL-1))
            end
            if shown~=barsShown then b:SetShown(shown) end
        end
        barsShown=shown
    end
    face:SetScript("OnUpdate",function(self,dt)
        if not app.track or app.db.hideProgress then return end
        pulse(dt)
    end)
    function face.UpdateClock()
        local item=app.track
        local offset=item and item.intro or 0
        local intro=item and app.elapsed()<offset
        now:SetText(not item and "STATION" or
            intro and "DJ INTRODUCTION" or item.isBreak and "STATION BREAK" or "NOW PLAYING")
    end
    function face.Refresh(id,state,text)
        if not drawer:IsShown() then return end
        local s,item=app.stations[id],app.track
        local h=hosts[s.legacy] or {s.name,s.genre}
        if lastId~=id then
            lastId=id
            portrait:SetTexture(s.icon)
            if h[3] and SetPortraitTextureFromCreatureDisplayID then
                SetPortraitTextureFromCreatureDisplayID(portrait,h[3])
            end
        end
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
        fit(host,(hosts[s.legacy] and "With " or "")..h[1],15)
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
    local moved -- set below: shows the tabs once the drawer is fully open
    local function apply(h)
        height=h
        drawer:SetHeight(math.max(1,h))
        drawer:SetShown(h>1)
        if moved then moved() end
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

    -- Two tabs under the drawer, the way the game's own windows have them:
    -- Now Playing (everything above) and Stations (the station guide,
    -- moved inside the drawer). The tabs hang below the drawer, so they
    -- belong to the bar: the drawer clips whatever pokes out of it.
    local nowPage=CreateFrame("Frame",nil,face)
    nowPage:SetAllPoints()
    for _,r in ipairs({face:GetRegions()}) do
        if not frameParts[r] then r:SetParent(nowPage) end
    end
    for _,c in ipairs({face:GetChildren()}) do
        if not frameParts[c] and c~=nowPage then c:SetParent(nowPage) end
    end
    -- The frame's art ends 11 sheet rows (8 points here) above the drawer's
    -- bottom; the game's tabs then reach 2 more up under the edge.
    local TAB_TUCK=10
    local tabHolder=CreateFrame("Frame",nil,bar)
    tabHolder:SetSize(1,1)
    tabHolder:SetPoint("TOPLEFT",drawer,"BOTTOMLEFT")
    tabHolder:Hide()
    local guideFrame,embedded
    local tabs={}
    local function select(stations)
        nowPage:SetShown(not stations)
        if guideFrame then
            if stations and not guideFrame:IsShown() then guideFrame:Show()
            elseif not stations and guideFrame:IsShown() then guideFrame:Hide() end
        end
        for n,tab in ipairs(tabs) do
            if (n==2)==(stations==true) then PanelTemplates_SelectTab(tab) else PanelTemplates_DeselectTab(tab) end
        end
    end
    for n,name in ipairs({"Now Playing","Stations"}) do
        local tab=CreateFrame("Button","WoWFMDrawerTab"..n,tabHolder,"PanelTabButtonTemplate")
        tab:SetText(name)
        PanelTemplates_TabResize(tab,0)
        if n==1 then tab:SetPoint("TOPLEFT",tabHolder,"TOPLEFT",24,TAB_TUCK)
        else tab:SetPoint("LEFT",tabs[n-1],"RIGHT",3,0) end
        tab:SetScript("OnClick",function()
            if SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_TAB then PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB) end
            select(n==2)
        end)
        tabs[n]=tab
    end
    -- The tabs show once the drawer is all the way open.
    local function showTabs()
        local shown=embedded and drawer:IsShown() and height>=H-.5
        if shown then
            -- Below the drawer, so its bottom edge is drawn over their tops.
            local level=math.max(0,drawer:GetFrameLevel()-1)
            tabHolder:SetFrameStrata(drawer:GetFrameStrata())
            tabHolder:SetFrameLevel(level)
            for _,tab in ipairs(tabs) do tab:SetFrameLevel(level) end
        end
        tabHolder:SetShown(shown)
    end
    -- After every step of the slide, once the drawer's shown state is
    -- settled too, and whenever the bar (and so the drawer) shows or hides.
    moved=showTabs
    drawer:HookScript("OnShow",showTabs)
    drawer:HookScript("OnHide",showTabs)
    function face.AttachGuide(g)
        guideFrame=g
        g:HookScript("OnShow",function() if embedded then select(true) end end)
        g:HookScript("OnHide",function() if embedded then select(false) end end)
    end
    -- In the studio look the guide is the Stations tab; in the classic
    -- looks it is its own window again.
    function face.EmbedGuide(on)
        if embedded==on or not guideFrame then return end
        embedded=on
        if on then
            guideFrame.Embed(face,{x=L-14,y=24,w=CW+28,h=H-24-22,step=44})
        else
            guideFrame.Embed(nil)
            nowPage:Show()
        end
        select(on and guideFrame:IsShown())
        showTabs()
    end
    select(false)
    return face
end
