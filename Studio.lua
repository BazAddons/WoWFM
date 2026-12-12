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
function app.createStudio(parent,label,fit,button,power,volume,controls,guide)
    local face=CreateFrame("Frame","WoWFMStudio",parent)
    face:SetSize(360,448)
    face:SetPoint("CENTER")
    local bg=face:CreateTexture(nil,"BACKGROUND")
    bg:SetAllPoints()
    bg:SetTexture(art.."Studio.tga")
    if not app.copper(face,false) then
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
    local lamp=face:CreateTexture(nil,"ARTWORK")
    lamp:SetTexture(art.."Lamp.tga")
    lamp:SetPoint("CENTER",face,"TOPLEFT",43,-29)
    lamp:SetSize(24,24)
    local status=caption(57,29,90,13)
    local dial=caption(149,29,97,13,true,true)
    local name=caption(32,58,296,29,true)
    local portrait=face:CreateTexture(nil,"ARTWORK")
    portrait:SetSize(88,88)
    portrait:SetPoint("CENTER",face,"TOPLEFT",89,-132)
    local host=caption(156,120,177,21)
    local town=caption(156,147,176,16)
    local now=caption(32,204,295,11,true)
    local song=caption(32,229,298,22)
    local artist=caption(32,253,298,15)
    local elapsed=caption(23,306,41,12)
    local duration=caption(297,306,40,12,false,true)
    local up=caption(32,374,296,11,true)
    local nextSong=caption(32,393,295,16)
    up:SetText("UP NEXT")
    local fill=face:CreateTexture(nil,"ARTWORK")
    fill:SetTexture("Interface\\TargetingFrame\\UI-StatusBar")
    fill:SetVertexColor(.5,1,.02)
    fill:SetPoint("LEFT",face,"TOPLEFT",68,-306)
    fill:SetHeight(6)
    local dot=face:CreateTexture(nil,"OVERLAY")
    dot:SetTexture(art.."Thumb.tga")
    dot:SetSize(12,12)
    dot:SetPoint("CENTER",fill,"RIGHT")
    local bars={}
    for i=1,50 do
        local bar=face:CreateTexture(nil,"ARTWORK")
        bar:SetPoint("BOTTOMLEFT",face,"TOPLEFT",31+(i-1)*6,-289)
        bar:SetSize(4,1)
        bar:SetColorTexture(.56,.96,.05)
        bars[i]=bar
    end
    local keys={}
    for i,s in ipairs(app.stations) do
        local key=button(face,68+(i-1)*32,420,31,24,s.dial.."  "..s.name.."\n"..s.genre,
            function() app.tune(i,true) end,"UIPanelButtonTemplate")
        key:SetText(tostring(i))
        keys[i]=key
    end
    local powerKey=power(face,268,29,24)
    powerKey:SetNormalTexture(art.."Power.tga")
    local refreshVolume=volume(face)
    local screen=button(face,180,198,310,242,"Station guide",guide)
    controls(screen,"Station guide",guide)
    screen:RegisterForDrag("LeftButton")
    for _,event in ipairs({"OnDragStart","OnDragStop"}) do
        screen:SetScript(event,function() parent:GetScript(event)(parent) end)
    end
    local more=button(face,180,381,310,40,"Station guide",guide)
    more:SetScript("OnEnter",function()
        GameTooltip:SetOwner(more,"ANCHOR_TOP")
        GameTooltip:SetText(coming(app.db.station))
        GameTooltip:AddLine("Click for the station guide",1,.82,0)
        GameTooltip:Show()
    end)
    local lastId,lastFrame,lastSource
    local function pulse()
        local item=app.track
        local t=app.elapsed()
        local data=item and app.levels[item.title]
        local offset=item and item.intro or 0
        local intro=t<offset
        local source=data and (intro and data[item.follow and 3 or 1] or data[2] or data[1])
        local frame=source and math.floor((intro and t or t-offset)*12) or -1
        if lastFrame==frame and source==lastSource then return end
        lastFrame,lastSource=frame,source
        for i,bar in ipairs(bars) do
            local at=frame+i-25
            local value=source and at>0 and source:byte(at)
            bar:SetHeight(value and 1+(value-65)*.94 or 1)
            bar:SetShown(not app.db.hideProgress and source~=nil)
        end
    end
    face:SetScript("OnUpdate",function(self,dt)
        if not app.track or app.db.hideProgress then return end
        self.clock=(self.clock or 0)+dt
        if self.clock>=.06 then self.clock=0 pulse() end
    end)
    function face.UpdateClock(wait,start,total)
        local item=app.track
        local played=app.elapsed()
        local offset=item and item.intro or 0
        local intro=played<offset
        local length=total or (item and item.seconds-offset or 0)
        local pos=total and start+math.min(played,item.seconds) or math.max(0,played-offset)
        local visible=item and not app.db.hideProgress
        elapsed:SetShown(not not visible)
        duration:SetShown(not not visible)
        fill:SetShown(visible and (not intro or total~=nil) or false)
        dot:SetShown(visible and (not intro or total~=nil) or false)
        if visible then
            fill:SetWidth(math.max(1,224*math.min(1,pos/math.max(length,.01))))
            elapsed:SetText(intro and not total and "DJ" or app.db.timeLeft and "-"..clock(math.ceil(length-pos)) or clock(pos))
            duration:SetText(clock(math.ceil(intro and not total and offset-played or length)))
        end
        now:SetText(wait and "STARTS IN  "..clock(wait) or not item and "STATION" or
            intro and "DJ INTRODUCTION" or item.isBreak and "STATION BREAK" or "NOW PLAYING")
    end
    function face.Refresh(id,state,text)
        if not face:IsShown() then return end
        local s,h,item=app.stations[id],hosts[id],app.track
        if lastId~=id then
            lastId=id
            portrait:SetTexture("Interface\\Icons\\INV_Misc_EngGizmos_20")
            if SetPortraitTextureFromCreatureDisplayID then
                SetPortraitTextureFromCreatureDisplayID(portrait,h[3])
            end
        end
        lamp:SetVertexColor(item and 1 or .42,item and 1 or .35,item and 1 or .34)
        fit(status,state,13)
        fit(dial,s.dial,13)
        fit(name,s.name,29)
        fit(host,h[1],21)
        fit(town,h[2],16)
        fit(song,item and short(item) or text,22)
        local by=item and (item.artist or item.title:match("^(.-) %- ") or item.title:match("^(.-) • "))
        fit(artist,by or s.genre,15)
        up:SetText(app.followUp and "UP NEXT  •  STORY" or "UP NEXT")
        fit(nextSong,coming(id),16)
        for n,key in ipairs(keys) do
            if n==id then key:LockHighlight() else key:UnlockHighlight() end
        end
        refreshVolume()
        lastFrame=nil
        pulse()
    end
    face:Hide()
    return face
end
