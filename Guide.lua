local _, app = ...

local function text(parent,font,x,y,value)
    local t = parent:CreateFontString(nil,"OVERLAY",font)
    app.registerFont(t,nil,font=="GameFontNormalLarge")
    t:SetPoint("LEFT",parent,"LEFT",x,y)
    t:SetText(value)
    t:SetWordWrap(false)
    t:SetJustifyH("LEFT")
    return t
end

-- The mix name is often the only difference between two recordings.
-- Keep both ends in view, measuring with the client's current font.
local function compactTitle(region,value)
    local suffix=value:match(" (%b())$") or value:match(" (%S+)$")
    if suffix then
        local best
        for first in value:gmatch("()%s+") do
            local candidate=value:sub(1,first-1).." … "..suffix
            region:SetText(candidate)
            if region:IsTruncated() then break end
            best=candidate
        end
        if best then region:SetText(best) return end
    end
    -- Unbroken names and long subtitles still need a visible ending.
    local chars=app.titleGlyphs(value)
    local low,high=0,#chars-1
    local best="…"
    while low<=high do
        local keep=math.floor((low+high)/2)
        local tail=math.floor(keep*.4)
        local candidate=table.concat(chars,"",1,keep-tail).."…"..table.concat(chars,"",#chars-tail+1)
        region:SetText(candidate)
        if region:IsTruncated() then high=keep-1
        else best=candidate low=keep+1 end
    end
    region:SetText(best)
end

local function libraryTitle(row,value)
    local label=row.title
    local tall=row:GetHeight()>=56
    if row.caption==value and row.tall==tall then return end
    row.caption,row.tall=value,tall
    label:SetText(value)
    local wrapped=false
    if label:IsTruncated() then
        if tall then
            local best,score
            for first,after in value:gmatch("()%s+()") do
                local left,right=value:sub(1,first-1),value:sub(after)
                label:SetText(left)
                if label:IsTruncated() then break end
                label:SetText(right)
                if not label:IsTruncated() then
                    local gap=math.abs(#left-#right)
                    if not score or gap<score then
                        best,score=left.."\n"..right,gap
                    end
                end
            end
            if best then
                label:SetText(best)
                wrapped=not label:IsTruncated()
            end
        end
        if not wrapped then compactTitle(label,value) end
    end
    if row.wrapped~=wrapped then
        row.wrapped=wrapped
        row.detail:ClearAllPoints()
        row.detail:SetPoint("LEFT",row,"LEFT",29,wrapped and -15 or -8)
        row.time:ClearAllPoints()
        row.time:SetPoint("LEFT",row,"LEFT",190,wrapped and -15 or -8)
    end
end

-- The guide owns this tooltip so other game tooltips retain their usual layout.
local tip=CreateFrame("Frame",nil,UIParent,"BackdropTemplate")
tip:SetFrameStrata("TOOLTIP")
tip:SetClampedToScreen(true)
tip:EnableMouse(false)
tip:SetBackdrop({
    bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",
    edgeSize=14,insets={left=3,right=3,top=3,bottom=3},
})
tip:SetBackdropColor(.045,.038,.029,.98)
tip:SetBackdropBorderColor(.85,.68,.38)
tip:Hide()
tip.logo=tip:CreateTexture(nil,"ARTWORK")
tip.labels={}
local function rule(alpha)
    local texture=tip:CreateTexture(nil,"ARTWORK")
    texture:SetColorTexture(.86,.65,.31,alpha)
    return texture
end
tip.spine=rule(.42)
tip.headerRule=rule(.52)
tip.footerRule=rule(.32)
app.stationTip=tip

local function addLine(value,r,g,b)
    local n=tip.count+1
    local line=tip.labels[n]
    if not line then
        line=tip:CreateFontString(nil,"OVERLAY",n==1 and "GameTooltipHeaderText" or "GameTooltipText")
        line:SetJustifyH("LEFT")
        line:SetWordWrap(true)
        tip.labels[n]=line
    end
    line:SetTextColor(r,g,b)
    line:SetWidth(tip.column)
    line:SetText(value)
    line:Show()
    tip.count=n
end

local function showTip(hasFooter)
    local pad,gap=12,20
    local height,width=0,0
    local function spacing(n)
        if n==1 then return 0 end
        if n==3 or (hasFooter and n==tip.count) then return 12 end
        return 2
    end
    for n,line in ipairs(tip.labels) do
        if n<=tip.count then
            height=height+spacing(n)+line:GetStringHeight()
            width=math.max(width,line.GetUnboundedStringWidth and line:GetUnboundedStringWidth() or line:GetStringWidth())
        else line:Hide() end
    end
    local size=math.min(124,math.max(92,math.ceil(height)))
    local left=pad+size+gap
    local body=math.max(size,height)
    width=math.min(tip.column,math.ceil(width)+3)
    tip:SetSize(left+width+pad,body+2*pad)
    tip.logo:SetSize(size,size)
    tip.logo:SetPoint("LEFT",tip,"LEFT",pad,0)
    tip.spine:SetSize(1,body)
    tip.spine:SetPoint("LEFT",tip,"LEFT",left-gap/2,0)
    tip.headerRule:Hide()
    tip.footerRule:Hide()
    local top=pad+(body-height)/2
    for n=1,tip.count do
        local line=tip.labels[n]
        local divider=n==3 and tip.headerRule or (hasFooter and n==tip.count and tip.footerRule)
        if divider then
            divider:SetSize(width,1)
            divider:SetPoint("TOPLEFT",tip,"TOPLEFT",left,-math.floor(top+spacing(n)/2))
            divider:Show()
        end
        top=top+spacing(n)
        line:ClearAllPoints()
        line:SetPoint("TOPLEFT",tip,"TOPLEFT",left,-top)
        top=top+line:GetStringHeight()
    end
    tip:Show()
end

local function programLine(label,track,version)
    local seconds=math.floor(version.seconds+.5)
    addLine(label.."   "..string.format("%d:%02d",math.floor(seconds/60),seconds%60)
        ..(version.intro and "   •   DJ intro" or ""),1,.82,0)
    addLine(track.title,1,.96,.88)
end

-- Keep the frequency on the left, with a short show or segment name beside it.
local shortGroups={
    ["The Auction House Report"]="Auction Report",
    ["The Barrens Report"]="Barrens Report",
    ["Looking for Group Therapy"]="Group Therapy",
    ["Goldshire After Dark"]="After Dark",
    ["Trade District Gossip"]="Trade Gossip",
    ["Across the Bluff"]="The Bluff",
}
local function guideTitle(row,track)
    local group,short
    if track.isBreak then
        group,short=track.title:match("^(.-) • (.+)$")
    elseif track.episode then
        group=track.title:match("^(.-) %- ")
    end
    if group then
        row.genre:SetText(group)
        if shortGroups[group] and row.genre:IsTruncated() then row.genre:SetText(shortGroups[group]) end
        if row.genre:IsTruncated() then
            row.genre:SetText(track.isBreak and "Station break" or "Talk radio")
        end
    end
    return short or track.episode or track.title
end

-- Count each recording once. DJ versions and breaks vary from round to round.
local function libraryTime(s)
    local seconds=0
    for _,item in ipairs(s.tracks) do seconds=seconds+(item.clean or item).seconds end
    return seconds
end

local function durationText(seconds)
    local n=math.floor(seconds+.5)
    if n>=3600 then return string.format("%d:%02d:%02d",math.floor(n/3600),math.floor(n/60)%60,n%60) end
    return string.format("%d:%02d",math.floor(n/60),n%60)
end

local function songCount(n)
    return n..(n==1 and " song" or " songs")
end

local function mixTime(ids)
    local songs,seconds=0,0
    for i,s in ipairs(app.stations) do
        if ids[i] and s.band=="FM" then
            songs=songs+#s.tracks
            seconds=seconds+libraryTime(s)
        end
    end
    local clock=durationText(seconds)
    return songCount(songs).." • "..clock,clock
end

local function describe(row,i,draft)
    local s=app.stations[i]
    local x=row:GetCenter()
    local left=x and x*row:GetEffectiveScale()>UIParent:GetWidth()*UIParent:GetEffectiveScale()/2
    tip:ClearAllPoints()
    tip:SetPoint(left and "BOTTOMRIGHT" or "BOTTOMLEFT",row,left and "TOPLEFT" or "TOPRIGHT",left and -4 or 4,0)
    tip.count=0
    tip.column=math.min(300,math.max(140,UIParent:GetWidth()/2-168))
    tip.logo:SetTexture(s.logo or s.icon)
    addLine(s.dial.."   "..s.name,1,.82,0)
    local count=s.band=="FM" and songCount(#s.tracks) or #s.tracks..(#s.tracks==1 and " episode" or " episodes")
    addLine(s.genre.."   •   "..count.."   •   "..durationText(libraryTime(s)),.82,.76,.62)
    if draft then
        if s.band~="FM" then addLine("Talk radio is outside FM Mix.",1,.82,0)
        elseif #s.tracks==0 then addLine("Off air",1,.82,0)
        else
            addLine(draft[i] and "Click to remove from mix." or "Click to add to mix.",1,.82,0)
            addLine("One round of music • "..mixTime(draft),1,.96,.88)
            addLine("DJ introductions and breaks add time.",.82,.76,.62)
        end
        showTip()
        return
    end
    local current=app.db.station==i and app.track
    local track,version=app.preview(i)
    local solo=app.soloHint(i)
    if current then programLine(app.isLive() and "Live" or "On air",current,current) end
    if app.db.station==i and app.problem then
        addLine(app.problem,1,.50,.25)
    elseif current and app.sleep=="end" then
        addLine(app.sleepLabel(),1,.82,0)
    elseif current and app.story then
        local nextChapter=app.story.reel.chapters[app.story.index+1]
        local unitName=app.story.catalog==app.series and "episode" or "chapter"
        if nextChapter then programLine("Next "..unitName,nextChapter.item,nextChapter.item)
        else addLine("Final "..unitName,1,.82,0) end
        addLine(app.sharedTime() and "Click to rejoin the broadcast." or "Click to return to local rotation.",1,.82,0)
    elseif current and app.mix then
        local spot=app.upcomingBreak(i)
        if spot then programLine("Station break",spot,spot) end
        local song,mixVersion,id=app.mixNext()
        if song then programLine("Mix • "..app.stations[id].name,song,mixVersion) end
        addLine(app.sharedTime() and "Click to rejoin the broadcast." or "Click to stay on this station",1,.82,0)
    elseif solo then
        local spot=app.upcomingBreak(i)
        if spot then programLine("Station break",spot,spot) end
        addLine(solo,1,.82,0)
    elseif track then
        local spot=app.upcomingBreak(i)
        if spot then programLine("Station break",spot,spot) end
        programLine(current and "Up next" or "Tune in for",track,version)
    else
        addLine("Off air",.82,.76,.62)
    end
    if #s.tracks>0 then
        local hint=i==app.showsID and "episodes" or "songs"
        addLine("|cffffd260Right-click|r to browse "..hint..(#s.breaks>0 and " and breaks" or ""),.83,.77,.65)
    end
    showTip(#s.tracks>0)
end

function app.createGuide(parent)
    local guide = CreateFrame("Frame",nil,parent,"BackdropTemplate")
    guide:SetSize(492,288)
    guide:SetFrameLevel(parent:GetFrameLevel()+10)
    guide:SetClampedToScreen(true)
    guide:EnableMouse(true)
    local backdrop={
        bgFile="Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
        tile=true,tileSize=32,edgeSize=24,
        insets={left=6,right=6,top=6,bottom=6},
    }
    local copperParts=app.copper(guide,false)
    if not copperParts then
        backdrop.edgeFile="Interface\\DialogFrame\\UI-DialogBox-Border"
    end
    guide:SetBackdrop(backdrop)
    if backdrop.edgeFile then guide:SetBackdropBorderColor(1,.81,.52) end
    -- Inside the drawer (the studio look) the guide is the Stations tab:
    -- no frame, no close button, one column. Set by guide.Embed.
    local embedded,embedBox
    local header=guide:CreateFontString(nil,"OVERLAY","GameFontNormalLarge")
    app.registerFont(header,nil,true)
    header:SetPoint("TOP",0,-15)
    header:SetWidth(202)
    header:SetWordWrap(false)
    header:SetText("Station Guide")
    local settings=CreateFrame("Button",nil,guide,"UIPanelButtonTemplate")
    settings:SetSize(78,21)
    settings:SetPoint("TOPLEFT",14,-12)
    settings:SetText("Settings")
    local queueButton=CreateFrame("Button",nil,guide,"UIPanelButtonTemplate")
    queueButton:SetSize(108,21)
    queueButton:SetPoint("TOP",0,-12)
    queueButton:SetText("Mix queue")
    queueButton:Hide()
    local find=CreateFrame("Button",nil,guide,"UIPanelButtonTemplate")
    find:SetSize(48,21)
    find:SetPoint("TOPLEFT",95,-12)
    find:SetText("Find")
    local mixButton=CreateFrame("Button",nil,guide,"UIPanelButtonTemplate")
    mixButton:SetSize(45,21)
    mixButton:SetPoint("TOPRIGHT",-37,-12)
    mixButton:SetText("Mix")
    local draft
    mixButton:RegisterForClicks("LeftButtonUp","RightButtonUp")
    mixButton:SetScript("OnClick",function(_,button)
        GameTooltip:Hide()
        if button=="RightButton" then guide.EditMix() return end
        guide:Hide()
        app.toggleMix()
    end)
    mixButton:SetScript("OnEnter",function(self)
        app.BazShared.TooltipOwner(GameTooltip,self)
        GameTooltip:SetText("FM Mix")
        local ids,count=app.savedMix()
        GameTooltip:AddLine(app.mix and "Click to stay on this station." or "Shuffle "..count.." music stations. Each song plays once per round.",1,.82,0,true)
        GameTooltip:AddLine("Music per round • "..mixTime(ids),1,.96,.88)
        GameTooltip:AddLine("Right-click to choose stations.",1,.96,.88)
        GameTooltip:Show()
    end)
    mixButton:SetScript("OnLeave",function() GameTooltip:Hide() end)
    mixButton:SetScript("OnHide",function(self) if GameTooltip:IsOwned(self) then GameTooltip:Hide() end end)
    local close=CreateFrame("Button",nil,guide,"UIPanelCloseButton")
    close:SetPoint("TOPRIGHT",-6,-6)
    close:SetScript("OnClick",function() guide:Hide() end)
    local rows,hovered={}
    local library=CreateFrame("Frame",nil,guide)
    library:SetAllPoints()
    local entries,station,page={},nil,1
    local clips,returnPage=false,1
    local queueView,storiesView={},{}
    local recentView,history,savedView={},{},false
    local filter
    local modes={"All","Songs","Shows","Breaks","Lines"}
    local search=CreateFrame("EditBox",nil,guide,"InputBoxTemplate")
    search:SetSize(129,20)
    search:SetPoint("TOPLEFT",168,-13)
    search:SetAutoFocus(false)
    search:SetMaxLetters(80)
    search:Hide()
    local hint=search:CreateFontString(nil,"OVERLAY","GameFontDisableSmall")
    search:SetTextInsets(4,5,0,0)
    hint:SetPoint("LEFT",4,0)
    hint:SetJustifyH("LEFT")
    hint:SetWordWrap(false)
    local function fitHint()
        hint:SetWidth(math.max(1,search:GetWidth()-9))
        hint:SetText(filter==5 and "Lyric or dialogue" or "Title, artist, station")
        if hint:IsTruncated() then hint:SetText(filter==5 and "Find a line" or "Search") end
    end
    local function normalize(value)
        return value:lower():gsub("’",""):gsub("'",""):gsub("•"," "):gsub("[%p%s]+"," ")
    end
    -- Index each station's own copy of a shared break so a request always
    -- returns to the station shown in its result.
    local indexByTitle={}
    for id,s in ipairs(app.stations) do
        for _,list in ipairs({s.tracks,s.breaks}) do
            for _,item in ipairs(list) do
                local kind=item.isBreak and 4 or item.episode and 3 or 2
                local title=item.episode or item.title:match(" • (.+)$") or item.title
                indexByTitle[#indexByTitle+1]={item=item,id=id,kind=kind,sort=title:lower(),
                    words=normalize(item.title.." "..(item.artist or "").." "..s.name.." "..s.dial.." "..s.genre)}
            end
        end
    end
    table.sort(indexByTitle,function(a,b)
        if a.sort~=b.sort then return a.sort<b.sort end
        return a.id<b.id
    end)
    local function matches(words,terms)
        for _,word in ipairs(terms) do
            if not words:find(word,1,true) then return false end
        end
        return true
    end
    -- Build normalized lines only when the listener first searches for speech.
    local function heard(entry,phrase)
        local source=app.lines[entry.id.." "..entry.item.title]
        if not source then return end
        if phrase=="" then return "" end
        if not entry.lines then
            entry.lines={}
            for line in source:gmatch("[^\n]+") do
                entry.lines[#entry.lines+1]={line,normalize(line)}
            end
        end
        for _,line in ipairs(entry.lines) do
            if line[2]:find(phrase,1,true) then return line[1] end
        end
    end
    local function results()
        local query=search:GetText()
        fitHint()
        hint:SetShown(query=="")
        local terms={}
        for word in normalize(query):gmatch("%S+") do terms[#terms+1]=word end
        history={}
        local phrase=table.concat(terms," ")
        for _,entry in ipairs(indexByTitle) do
            local line=filter==5 and heard(entry,phrase)
            if line or ((filter==1 or entry.kind==filter) and matches(entry.words,terms)) then
                history[#history+1]={id=entry.id,item=entry.item,version=app.storyVersion(entry.item),
                    quote=line and line~="" and line or nil}
            end
        end
    end
    local reel,catalog,fromShows,related
    -- Shared broadcasts have a separate row on each station but the same audio.
    -- Keep original story numbers so bookmarks and slash commands agree.
    local byPath={}
    for number,story in ipairs(app.stories) do
        for n,chapter in ipairs(story.chapters) do
            local path=chapter.item.sharedPath or chapter.item.path
            local links=byPath[path] or {}
            byPath[path]=links
            if not links[#links] or links[#links].number~=number then
                links[#links+1]={number=number,chapter=n}
            end
        end
    end
    local pressed
    local playMix=CreateFrame("Button",nil,guide,"UIPanelButtonTemplate")
    playMix:SetSize(98,21)
    playMix:SetPoint("TOPRIGHT",-37,-12)
    playMix:SetText("Play mix")
    playMix:Hide()
    local all=CreateFrame("Button",nil,guide,"UIPanelButtonTemplate")
    all:SetSize(58,21)
    all:SetPoint("TOPLEFT",95,-12)
    all:Hide()
    local function changeView(id,number,showClips,selection)
        draft=selection
        tip:Hide()
        GameTooltip:Hide()
        pressed=nil
        hovered=nil
        station,page=id,number or 1
        clips=showClips or false
        library:SetShown(id~=nil)
        find:SetShown(not id and not draft)
        if id~=recentView or not filter then search:ClearFocus() search:Hide() end
        mixButton:SetShown(not id and not draft)
        playMix:SetShown(draft~=nil)
        all:SetShown(draft~=nil)
        header:ClearAllPoints()
        header:SetPoint("TOP",draft and 8 or id and 10 or 0,-15)
        header:SetWidth(id and 190 or draft and 162 or 108)
        settings:SetText((id or draft) and "Back" or "Settings")
        for _,row in ipairs(rows) do
            row.check:Hide()
            row:SetShown(not id)
        end
        guide.Refresh()
    end
    function guide.EditMix()
        guide:Show()
        changeView(nil,nil,nil,app.savedMix())
    end
    all:SetScript("OnClick",function()
        local _,n,_,total=app.mixSelection(draft)
        draft=n==total and {} or app.mixSelection()
        guide.Refresh()
    end)
    playMix:SetScript("OnClick",function()
        if draft and app.startMix(draft) then guide:Hide() end
    end)
    function guide.ShowQueue()
        if not app.mix then return end
        guide:Show()
        changeView(queueView,1)
    end
    queueButton:SetScript("OnClick",guide.ShowQueue)
    function guide.Find(query,mode)
        guide:Show()
        savedView,filter=false,mode or 1
        search:SetText(query or "")
        results()
        changeView(recentView)
        if not query or query=="" then search:SetFocus() else search:ClearFocus() end
    end
    find:SetScript("OnClick",function() guide.Find() end)
    search:SetScript("OnTextChanged",function(_,user)
        if not user or station~=recentView or not filter then return end
        GameTooltip:Hide()
        results()
        page=1
        guide.Refresh()
    end)
    search:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)
    search:SetScript("OnEscapePressed",function(self)
        if self:GetText()=="" then changeView(nil) else guide.Find("",filter) end
    end)
    function guide.ShowRecent()
        filter=nil
        savedView=false
        history=app.recentPrograms()
        guide:Show()
        changeView(recentView)
    end
    function guide.ShowFavorites()
        filter=nil
        savedView=true
        history=app.favoritePrograms()
        guide:Show()
        changeView(recentView)
    end
    function guide.ToggleFavorite(id,item,version)
        local added=app.toggleFavorite(id,item,version)
        print("WoW FM • "..(added and "Saved to Favorites • " or "Removed from Favorites • ")..item.title)
        if savedView then history=app.favoritePrograms() end
        GameTooltip:Hide()
        guide.Refresh()
    end
    function guide.ShowStories(selected,returnTo,collection,origin)
        related=nil
        reel,catalog,fromShows=selected,collection or app.stories,origin
        guide:Show()
        changeView(storiesView,returnTo and math.ceil(returnTo/8) or 1)
    end
    function guide.FollowOptions()
        local links={}
        for number in ipairs(app.stories) do
            local chapter=app.followChapter(number)
            if chapter then links[#links+1]={number=number,chapter=chapter} end
        end
        return links
    end
    function guide.ChooseFollow(links)
        guide:Show()
        related={links=links,selected={},follow=true}
        for _,link in ipairs(links) do related.selected[link.number]=link.chapter end
        reel,catalog,fromShows=nil,app.stories,nil
        changeView(storiesView)
    end
    function guide.Browse(id,showClips)
        local s=app.stations[id]
        local list=showClips and s.breaks or s.tracks
        if #list==0 then return end
        local current=app.db.station==id and app.track
        local target
        if showClips then
            target=current and current.isBreak and current or app.upcomingBreak(id)
            returnPage=nil
        else
            target=current and not current.isBreak and current or app.preview(id)
        end
        local start=1
        for n,track in ipairs(list) do
            if target and target.title==track.title then start=math.ceil(n/8) break end
        end
        guide:Show()
        changeView(id,start,showClips)
    end
    settings:SetScript("OnClick",function()
        if station==storiesView and related then
            if reel then
                reel=nil
                changeView(storiesView,related.page)
            else
                local source=related
                related=nil
                changeView(source.station,source.origin,source.clips)
            end
        elseif station==storiesView and fromShows then changeView(fromShows.station,fromShows.page)
        elseif station==storiesView and reel then guide.ShowStories(nil,reel,catalog)
        elseif station or draft then changeView(nil)
        elseif embedded then app.openSettings()
        else guide:Hide() app.openSettings() end
    end)
    local function pager(delta,x)
        local button=CreateFrame("Button",nil,library,"UIPanelButtonTemplate")
        button:SetSize(48,21)
        button:SetPoint("TOPRIGHT",x,-12)
        button:SetText(delta<0 and "Prev" or "Next")
        button:SetScript("OnClick",function() changeView(station,page+delta,clips) end)
        return button
    end
    local prev,nextPage=pager(-1,-88),pager(1,-37)
    local stories=CreateFrame("Button",nil,guide,"UIPanelButtonTemplate")
    stories:SetSize(64,21)
    stories:SetPoint("TOPLEFT",160,-12)
    stories:SetText("Stories")
    stories:SetScript("OnClick",function() guide.ShowStories() end)
    stories:Hide()
    local emptyQueue=library:CreateFontString(nil,"OVERLAY","GameFontHighlight")
    emptyQueue:SetPoint("CENTER")
    emptyQueue:SetText("No playable songs left in this round.")
    emptyQueue:Hide()
    function guide.PlayPreviousSong()
        local entry=app.previousSong()
        if not entry then
            print("WoW FM - No previous song in Recently played.")
            return
        end
        local ok,reason=app.replay(entry)
        if ok then guide:Hide() else print("WoW FM - "..reason) end
    end
    local swap=CreateFrame("Button",nil,library,"UIPanelButtonTemplate")
    swap:SetSize(62,21)
    swap:SetPoint("TOPLEFT",95,-12)
    swap:SetScript("OnClick",function()
        if station==recentView and filter then
            filter=filter%#modes+1
            results()
            changeView(recentView)
        elseif station==recentView and not savedView and IsShiftKeyDown() then guide.PlayPreviousSong()
        elseif station==recentView then guide.ShowRecent()
        elseif station==storiesView then
            guide.ShowStories(nil,nil,catalog==app.series and app.stories or app.series)
        elseif clips then
            if returnPage then changeView(station,returnPage) else guide.Browse(station) end
        else
            local saved=page
            guide.Browse(station,true)
            returnPage=saved
        end
    end)
    swap:SetScript("OnEnter",function(self)
        if station~=recentView or savedView then return end
        if not filter then
            local entry=app.previousSong()
            app.BazShared.TooltipOwner(GameTooltip,self)
            GameTooltip:SetText("Refresh recently played")
            if entry then
                GameTooltip:AddLine("Shift-click to replay locally",1,.82,0)
                GameTooltip:AddLine(entry.item.title,1,.96,.88,true)
                GameTooltip:AddLine(app.stations[entry.id].name,.82,.76,.62)
            else
                GameTooltip:AddLine("No previous song yet.",.82,.76,.62)
            end
            GameTooltip:Show()
            return
        end
        app.BazShared.TooltipOwner(GameTooltip,self)
        GameTooltip:SetText(#history.." results • "..modes[filter])
        GameTooltip:AddLine("Click to switch to "..modes[filter%#modes+1],1,.82,0)
        GameTooltip:Show()
    end)
    swap:SetScript("OnLeave",function() GameTooltip:Hide() end)
    for i=1,8 do
        local row=CreateFrame("Button",nil,library)
        entries[i]=row
        row:SetWidth(230)
        local bg=row:CreateTexture(nil,"BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(.34,.22,.12,i%2==1 and .35 or .15)
        row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight","ADD")
        local lit=row:GetHighlightTexture()
        if lit then lit:SetAlpha(.45) end
        row.number=text(row,"GameFontNormalSmall",6,0,"")
        row.saved=row:CreateTexture(nil,"OVERLAY")
        row.saved:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
        row.saved:SetSize(16,16)
        row.saved:SetPoint("LEFT",5,-10)
        row.saved:Hide()
        row.title=text(row,"GameFontHighlight",29,8,"")
        row.title:SetWidth(194)
        row.detail=text(row,"GameFontHighlightSmall",29,-8,"")
        row.detail:SetWidth(156)
        row.time=text(row,"GameFontNormalSmall",190,-8,"")
        local function describeItem()
            local x=row:GetCenter()
            GameTooltip:SetOwner(row,x and x*row:GetEffectiveScale()>UIParent:GetWidth()*UIParent:GetEffectiveScale()/2 and "ANCHOR_LEFT" or "ANCHOR_RIGHT")
            GameTooltip:SetText(row.item.title)
            local performer=row.item.artist
            if performer then GameTooltip:AddLine(performer,.95,.82,.56,true) end
            local function favoriteHint()
                GameTooltip:AddLine(row.saved:IsShown() and "Ctrl-click to remove from Favorites" or "Ctrl-click to save to Favorites",1,.82,0)
            end
            if station==storiesView then
                local series=catalog==app.series
                if not reel then
                    local saved=app.storyBookmark(row.index,catalog)
                    for n,chapter in ipairs(row.item.chapters) do
                        local label=n..". "..(series and chapter.item.episode or chapter.item.title)
                        if chapter.item.clean then label=label.." • Song" end
                        if saved==n then GameTooltip:AddLine(label,1,.82,0)
                        else GameTooltip:AddLine(label,1,.96,.88) end
                    end
                    if related and related.follow then
                        local nextItem=row.item.chapters[related.selected[row.index]+1].item
                        GameTooltip:AddLine("Click to follow after this program • "..nextItem.title,1,.82,0,true)
                        GameTooltip:AddLine("Right-click to browse chapters.",.82,.76,.62)
                        GameTooltip:Show()
                        return
                    end
                    if saved then GameTooltip:AddLine("Click to restart "..(series and "episode " or "chapter ")..saved.." and play to the end.",1,.82,0,true) end
                    GameTooltip:AddLine(series and "Right-click to choose an episode." or "Right-click to choose a chapter.",1,.82,0)
                    if not saved then GameTooltip:AddLine(series and "Click to play the entire series." or "Click to play the whole story.",1,.82,0) end
                else
                    favoriteHint()
                    if row.item.clean then
                        GameTooltip:AddLine(app.storyVersion(row.item).intro and "Song with station introduction" or "Music only",.82,.76,.62)
                    end
                    GameTooltip:AddLine(series and "Click to play the rest of this series." or "Click to play from here and stop at the end of the story.",1,.82,0,true)
                end
                if app.mix then GameTooltip:AddLine("Leaves Mix.",1,.75,.48) end
                GameTooltip:Show()
                return
            end
            if station==queueView then
                local slot=row.slot
                local source=app.stations[slot.id]
                GameTooltip:AddLine(source.dial.."   "..source.name,1,.96,.88)
                if slot.version.intro then GameTooltip:AddLine("Length includes the DJ intro.",.82,.76,.62) end
                GameTooltip:AddLine(slot.entry and "Click to make this the next song. The current audio keeps playing." or "Scheduled station break. Change the interval in Playback.",1,.82,0,true)
                favoriteHint()
                GameTooltip:Show()
                return
            end
            if station==recentView then
                local source=app.stations[row.slot.id]
                GameTooltip:AddLine(source.dial.."   "..source.name,1,.96,.88)
                if row.slot.quote then GameTooltip:AddLine(row.slot.quote,1,.82,0,true) end
                local version=row.slot.version
                local kind=version.follow and "Alternate DJ intro" or version.intro and "Original DJ intro"
                    or row.item.isBreak and "Station break" or row.item.episode and "Talk episode" or "Music only"
                GameTooltip:AddLine(kind..(filter and " • Play, then continue locally" or " • Replay, then continue locally"),.82,.76,.62,true)
            elseif row.item.clean then GameTooltip:AddLine("Song length excludes the DJ intro.",.82,.76,.62) end
            if row.item.series then GameTooltip:AddLine("Right-click to browse this series.",1,.82,0) end
            if clips then
                GameTooltip:AddLine("Play once, then continue this station's local rotation.",1,.96,.88,true)
            end
            local links=byPath[row.item.sharedPath or row.item.path]
            if links then
                local action=row.item.series and "Shift-right-click" or "Right-click"
                GameTooltip:AddLine(action.." for related stories",1,.82,0)
                for _,link in ipairs(links) do
                    GameTooltip:AddLine(app.stories[link.number].title.." • Chapter "..link.chapter,.82,.76,.62,true)
                end
            end
            GameTooltip:AddLine(app.mix and "Play from the start and leave FM Mix" or app.story and "Play locally and leave this chapter list" or "Play from the start",1,.82,0,true)
            favoriteHint()
            GameTooltip:Show()
        end
        row:SetScript("OnEnter",describeItem)
        row:SetScript("OnLeave",function() GameTooltip:Hide() end)
        row:SetScript("OnMouseDown",function()
            if station==queueView and row.slot then pressed=row.slot.entry end
        end)
        row:RegisterForClicks("LeftButtonUp","RightButtonUp")
        row:SetScript("OnClick",function(_,button)
            local id,index=station,row.index
            if button=="LeftButton" and IsControlKeyDown() and (id~=storiesView or reel) then
                local slot=row.slot
                if id==queueView and pressed~=slot.entry then return end
                pressed=nil
                local version=slot and slot.version or app.storyVersion(row.item)
                guide.ToggleFavorite(slot and slot.id or id,row.item,version)
                return
            end
            if button=="RightButton" then
                if id==storiesView then
                    if not reel then
                        if related then
                            related.page=page
                            reel=index
                            changeView(storiesView,math.ceil(related.selected[index]/8))
                        else guide.ShowStories(index,nil,catalog) end
                    end
                elseif (id==app.showsID or id==recentView) and row.item.series and not IsShiftKeyDown() then
                    guide.ShowStories(row.item.series,nil,app.series,{station=id,page=page})
                elseif id~=queueView and byPath[row.item.sharedPath or row.item.path] then
                    local links=byPath[row.item.sharedPath or row.item.path]
                    related={links=links,station=id,origin=page,clips=clips,selected={}}
                    for _,link in ipairs(links) do related.selected[link.number]=link.chapter end
                    reel,catalog,fromShows=nil,app.stories,nil
                    changeView(storiesView)
                end
                return
            end
            if id==recentView then
                local ok,reason=app.replay(row.slot)
                if ok then guide:Hide() else print("WoW FM • "..reason) end
                return
            end
            if id==storiesView then
                if related and related.follow and not reel then
                    local ok,reason=app.followStory(index)
                    if ok then guide:Hide() end
                    print("WoW FM • "..reason)
                    return
                end
                local ok,reason=app.playStory(reel or index,reel and index or app.storyBookmark(index,catalog) or 1,catalog)
                if ok then guide:Hide() else print("WoW FM • "..reason) end
                return
            end
            if id==queueView then
                local entry=pressed
                pressed=nil
                if row.slot and row.slot.entry==entry and app.moveNext(entry) then
                    changeView(queueView,1)
                end
                return
            end
            if clips then
                local ok,reason=app.playBreak(id,index)
                if ok then guide:Hide() else print("WoW FM • "..reason) end
                return
            end
            guide:Hide()
            app.tune(id,true,index)
        end)
    end
    local function showPage()
        local queue=station==queueView
        local recent=station==recentView
        local story=station==storiesView
        local s=app.stations[station]
        local list,name
        if story then
            list=reel and catalog[reel].chapters or related and related.links or catalog
            name=reel and catalog[reel].title or related and (related.follow and "Follow a story" or "Related stories") or catalog==app.series and "Series" or "Stories"
        elseif recent then
            if filter then
                for _,entry in ipairs(history) do entry.version=app.storyVersion(entry.item) end
            end
            list,name=history,savedView and "Favorites" or "Recently played"
        elseif queue then
            list,name=app.mixLineup(),"Mix queue"
        else
            list=clips and s.breaks or s.tracks
            name=station==app.showsID and s.dial or s.name
        end
        local pages=math.max(1,math.ceil(#list/8))
        if #list==0 then emptyQueue:SetText(recent and (savedView and "Ctrl-click a program to save it here." or "Tune in, then click Refresh.") or "No playable songs left in this round.") end
        emptyQueue:SetShown((queue or recent) and #list==0)
        page=math.min(page,pages)
        swap:SetShown(recent or (story and not reel and not related) or (not queue and not story and #s.breaks>0 and #s.tracks>0))
        swap:SetText(recent and (savedView and "Recent" or "Refresh") or story and (catalog==app.series and "Stories" or "Series") or clips and (station==app.showsID and "Shows" or "Songs") or "Breaks")
        header:ClearAllPoints()
        header:SetPoint("TOP",station==app.showsID and 44 or 10,-15)
        header:SetWidth(station==app.showsID and 124 or story and reel and pages==1 and 274 or 190)
        header:SetText(name..(pages>1 and ("  "..page.."/"..pages) or ""))
        if recent and filter then
            search:Show()
            swap:SetText(modes[filter]=="All" and "All types" or modes[filter])
            header:SetPoint("TOP",80,-15)
            header:SetWidth(53)
            header:SetText(#list==0 and "0" or page.."/"..pages)
            if #list==0 then emptyQueue:SetText(filter==5 and "Try a shorter phrase from one line." or "No matches. Try a shorter title or change the filter.") end
        end
        prev:SetShown(page>1)
        nextPage:SetShown(page<pages)
        local current=app.db.station==station and app.track
        for i,row in ipairs(entries) do
            local index=(page-1)*8+i
            local slot=(recent or queue or (story and reel)) and list[index]
            local item=slot and slot.item or list[index]
            if story and related and not reel and item then
                index=item.number
                item=catalog[index]
            end
            row.index,row.item,row.slot=index,item,slot
            row:SetShown(item~=nil)
            if item then
                local active=(queue and index==1) or current and (current==item or (not clips and not current.isBreak and current.title==item.title))
                if recent then
                    active=app.isPlayingEntry(slot)
                elseif story then
                    active=app.story and app.story.catalog==catalog and app.story.number==(reel or index) and (not reel or app.story.index==index)
                end
                local duration=math.floor((slot and slot.version or item.clean or item).seconds+.5)
                row.number:SetText(tostring(index))
                local marked=(not story or slot) and app.favoriteIndex(slot and slot.id or station,item)
                if row.saved:IsShown()~=(not not marked) then
                    row.saved:SetShown(not not marked)
                    row.number:ClearAllPoints()
                    row.number:SetPoint("LEFT",row,"LEFT",6,marked and 7 or 0)
                end
                local category,short=item.title:match("^(.-) • (.+)$")
                libraryTitle(row,item.isBreak and short or item.episode or item.title)
                if story then
                    local saved=not slot and app.storyBookmark(index,catalog)
                    if slot then
                        duration=math.floor(app.storyVersion(item).seconds+.5)
                    else
                        local seconds=0
                        for n=saved or 1,#item.chapters do
                            seconds=seconds+app.storyVersion(item.chapters[n].item).seconds
                        end
                        duration=math.floor(seconds+.5)
                    end
                    if saved then
                        row.detail:SetText((active and "Playing " or "Resume ")..saved.."/"..#item.chapters)
                    elseif related and not reel then
                        row.detail:SetText("Chapter "..related.selected[index].." of "..#item.chapters)
                    elseif related and related.selected[reel]==index then
                        row.detail:SetText("Match • "..app.stations[slot.id].dial)
                    elseif catalog==app.series then
                        row.detail:SetText(slot and ("Trade Chat AM #"..slot.airNumber) or #item.chapters..(#item.chapters==1 and " episode" or " episodes"))
                    else
                        row.detail:SetText(slot and app.stations[slot.id].name or #item.chapters.." chapters")
                    end
                elseif slot and slot.quote then
                    row.detail:SetText(slot.quote)
                    if row.detail:IsTruncated() then compactTitle(row.detail,slot.quote) end
                elseif slot and filter and item.artist then
                    row.detail:SetText(item.artist.." • "..app.stations[slot.id].dial)
                    if row.detail:IsTruncated() then row.detail:SetText(item.artist) end
                    if row.detail:IsTruncated() then compactTitle(row.detail,item.artist) end
                elseif slot then
                    local label=item.isBreak and "Break • " or slot.version.intro and "DJ • " or ""
                    if recent and slot.version.follow then label="Alt DJ • " end
                    row.detail:SetText(label..app.stations[slot.id].name)
                    if row.detail:IsTruncated() then row.detail:SetText(label..app.stations[slot.id].dial) end
                else
                    row.detail:SetText(clips and (category or "Station break") or item.episode and item.title:match("^(.-) %- ") or item.artist or s.genre)
                    if item.artist and row.detail:IsTruncated() then compactTitle(row.detail,item.artist) end
                end
                row.time:SetText(string.format("%d:%02d",math.floor(duration/60),duration%60))
                if active then row:LockHighlight() row.title:SetTextColor(1,.82,0)
                else row:UnlockHighlight() row.title:SetTextColor(1,.96,.88) end
                if (queue or story) and GameTooltip:IsOwned(row) then row:GetScript("OnEnter")() end
            elseif (queue or story) and GameTooltip:IsOwned(row) then
                GameTooltip:Hide()
            end
        end
    end
    -- Library pages always have eight slots, even with a single pack.
    local layoutRows={}
    for i=1,math.max(8,#app.stations) do
        local s=app.stations[i] or app.stations[1]
        local row=CreateFrame("Button",nil,guide)
        layoutRows[i]=row
        if app.stations[i] then rows[i]=row else row:Hide() end
        row:SetSize(230,56)
        row:SetPoint("TOPLEFT",14+math.floor((i-1)/4)*234,-40-((i-1)%4)*58)
        local bg=row:CreateTexture(nil,"BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(.34,.22,.12,i%2==1 and .35 or .15)
        row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight","ADD")
        local lit=row:GetHighlightTexture()
        if lit then lit:SetAlpha(.45) end
        text(row,"GameFontNormalSmall",4,0,tostring(i))
        local holder=CreateFrame("Frame",nil,row)
        holder:SetPoint("LEFT",19,0)
        holder:SetSize(32,32)
        local icon=app.BazShared.ActionIcon(holder,32)
        icon:SetTexture(s.icon)
        row.check=row:CreateTexture(nil,"OVERLAY",nil,1)
        row.check:SetSize(23,23)
        row.check:SetPoint("BOTTOMRIGHT",icon,"BOTTOMRIGHT",5,-4)
        row.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
        row.check:Hide()
        row.station=text(row,"GameFontHighlight",57,16,s.name)
        row.station:SetWidth(169)
        row.dial=text(row,"GameFontNormalSmall",57,0,s.dial)
        row.dial:SetWidth(60)
        row.genre=text(row,"GameFontHighlightSmall",119,0,s.genre)
        row.genre:SetWidth(107)
        row.program=text(row,"GameFontHighlightSmall",57,-16,"")
        row.program:SetWidth(169)
        row:SetScript("OnEnter",function()
            hovered=i
            describe(row,i,draft)
        end)
        row:SetScript("OnLeave",function() hovered=nil tip:Hide() end)
        row:SetScript("OnHide",function() if hovered==i then hovered=nil tip:Hide() end end)
        row:RegisterForClicks("LeftButtonUp","RightButtonUp")
        row:SetScript("OnClick",function(_,button)
            if draft then
                if s.band=="FM" and #s.tracks>0 then
                    draft[i]=not draft[i]
                    guide.Refresh()
                end
                return
            end
            if button=="RightButton" then guide.Browse(i) return end
            app.tune(i,true)
            guide:Hide()
        end)
    end
    -- Each row's text, placed for one wide column or for two narrow ones.
    local function arrange(row,entry,wide,width,offset)
        local function at(t,x,y,w,right)
            t:ClearAllPoints()
            if right then t:SetPoint("RIGHT",row,"RIGHT",x,y) else t:SetPoint("LEFT",row,"LEFT",x,y) end
            t:SetJustifyH(right and "RIGHT" or "LEFT")
            if w then t:SetWidth(w) end
        end
        row:SetWidth(width)
        entry:SetWidth(width)
        if wide then
            -- Name and frequency on top; genre and what's playing below.
            at(row.station,57,9,width-57-74)
            at(row.dial,-8,9,64,true)
            at(row.genre,57,-9,108)
            at(row.program,171,-9,width-171-8)
            entry.title:SetWidth(width-37)
            entry.detail:SetWidth(width-37-56)
            at(entry.time,-10,-8,nil,true)
        else
            at(row.station,57,offset,169)
            at(row.dial,57,0,60)
            at(row.genre,119,0,107)
            at(row.program,57,-offset,169)
            entry.title:SetWidth(194)
            entry.detail:SetWidth(156)
            entry.time:ClearAllPoints()
            entry.time:SetPoint("LEFT",entry,"LEFT",190,-8)
            entry.time:SetJustifyH("LEFT")
        end
    end
    local function place()
        if embedded then
            local box=embedBox
            guide:ClearAllPoints()
            guide:SetPoint("TOPLEFT",embedded,"TOPLEFT",box.x,-box.y)
            guide:SetSize(box.w,box.h)
            local step=box.step
            for n,row in ipairs(layoutRows) do
                local i=(n-1)%8+1
                local entry=entries[i]
                for _,r in ipairs({row,entry}) do
                    r:SetHeight(step-2)
                    r:ClearAllPoints()
                    r:SetPoint("TOPLEFT",14,-40-(i-1)*step)
                end
                arrange(row,entry,true,box.w-28)
            end
            return
        end
        -- Placed against whichever radio it is attached to now.
        local parent=guide:GetParent() or parent
        local x,y=parent:GetCenter()
        -- The screen measured in the radio's own (scaled) units.
        local k=UIParent:GetEffectiveScale()/parent:GetEffectiveScale()
        local w,h=UIParent:GetWidth()*k,UIParent:GetHeight()*k
        local dx,dy=parent:GetWidth()/2,parent:GetHeight()/2
        x,y=x or w/2,y or h/2
        local below,above=y-dy,h-y-dy
        local left,right=x-dx,w-x-dx
        local gap=6
        local side=math.max(left,right)>=guide:GetWidth()+gap
        local short=math.max(below,above)<288+gap and not side and math.max(below,above)>=220+gap
        local height,step,offset=short and 220 or 288,short and 42 or 58,short and 13 or 16
        guide:SetHeight(height)
        for n,row in ipairs(layoutRows) do
            local i=(n-1)%8+1
            local entry=entries[i]
            entry:SetHeight(step-2)
            entry:ClearAllPoints()
            entry:SetPoint("TOPLEFT",14+math.floor((i-1)/4)*234,-40-((i-1)%4)*step)
            row:SetHeight(step-2)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT",14+math.floor((i-1)/4)*234,-40-((i-1)%4)*step)
            arrange(row,entry,false,230,offset)
        end
        guide:ClearAllPoints()
        if below>=height+gap then guide:SetPoint("TOP",parent,"BOTTOM",0,-gap)
        elseif above>=height+gap then guide:SetPoint("BOTTOM",parent,"TOP",0,gap)
        elseif side and left>right then guide:SetPoint("RIGHT",parent,"LEFT",-gap,0)
        elseif side then guide:SetPoint("LEFT",parent,"RIGHT",gap,0)
        else guide:SetPoint("CENTER",parent,"CENTER") end
    end
    guide.Place=place
    -- host: the drawer's face, to become its Stations tab, with box
    -- {x, y, w, h, step} giving where it sits and the row pitch; nil to be
    -- a window of its own again.
    function guide.Embed(host,box)
        embedded,embedBox=host,box
        if host then
            guide:SetParent(host)
            guide:SetFrameLevel(host:GetFrameLevel()+20)
            if guide.ClearBackdrop then guide:ClearBackdrop() else guide:SetBackdrop(nil) end
        else
            guide:SetBackdrop(backdrop)
            if backdrop.edgeFile then guide:SetBackdropBorderColor(1,.81,.52) end
        end
        for _,part in ipairs(copperParts or {}) do part:SetShown(not host) end
        close:SetShown(not host)
        guide:SetClampedToScreen(not host)
        -- Without the close button the right-hand buttons move to the edge.
        local right=host and -14 or -37
        for _,b in ipairs({mixButton,playMix,nextPage}) do
            b:ClearAllPoints()
            b:SetPoint("TOPRIGHT",right,-12)
        end
        prev:ClearAllPoints()
        prev:SetPoint("TOPRIGHT",right-51,-12)
        if guide:IsShown() then place() guide.Refresh() end
    end
    guide:RegisterEvent("UI_SCALE_CHANGED")
    guide:RegisterEvent("DISPLAY_SIZE_CHANGED")
    guide:SetScript("OnEvent",function()
        for _,row in ipairs(entries) do row.caption=nil end
        if guide:IsShown() then place() guide.Refresh() end
    end)
    function guide.Refresh()
        if not guide:IsShown() then return end
        if station==queueView and not app.mix then changeView(nil) return end
        stories:SetShown(station==app.showsID)
        local offerQueue=app.mix~=nil and not station and not draft
        queueButton:SetShown(offerQueue)
        header:SetShown(not offerQueue)
        if station then showPage() return end
        if draft then
            local ids,count,_,total=app.mixSelection(draft)
            local label,clock=mixTime(ids)
            header:SetText(count<2 and "Pick at least 2" or label)
            if count>=2 and header:IsTruncated() then header:SetText(clock.." music") end
            playMix:SetEnabled(count>=2)
            all:SetText(count==total and "None" or "All")
            for i,row in ipairs(rows) do
                local s=app.stations[i]
                row.genre:SetText(s.genre)
                row.check:SetShown(ids[i]==true)
                if ids[i] then row:LockHighlight() else row:UnlockHighlight() end
                if s.band~="FM" or #s.tracks==0 then
                    row.program:SetText(s.band~="FM" and "Talk • FM only" or "Off air")
                    row.program:SetTextColor(.68,.6,.51)
                else
                    row.program:SetText(songCount(#s.tracks).." • "..durationText(libraryTime(s)))
                    if draft[i] then row.program:SetTextColor(1,.82,0)
                    else row.program:SetTextColor(.90,.80,.64) end
                end
                if hovered==i then describe(row,i,draft) end
            end
            return
        end
        local shared=app.sharedTime()
        header:SetText(shared and "Live stations" or "Stations")
        if app.mix then mixButton:LockHighlight() else mixButton:UnlockHighlight() end
        for i,row in ipairs(rows) do
            row.genre:SetText(app.stations[i].genre)
            local selected=app.db.station==i
            local current=selected and app.track
            local track=current or app.preview(i)
            if selected then row:LockHighlight() else row:UnlockHighlight() end
            if selected and app.problem then
                row.program:SetText("No signal")
                row.program:SetTextColor(1,.5,.25)
            else
                local caption=track and guideTitle(row,track)
                local prefix=shared and (not current or app.isLive()) and "Live • " or current and "Now • " or "Next • "
                row.program:SetText(caption and (prefix..caption) or "Off air")
                if current then row.program:SetTextColor(1,.82,0)
                else row.program:SetTextColor(.90,.80,.64) end
                if caption and row.program:IsTruncated() then
                    row.program:SetText(caption)
                    if row.program:IsTruncated() then compactTitle(row.program,caption) end
                end
            end
            if hovered==i then describe(row,i) end
        end
    end
    -- The strip of buttons along the top: the left-hand ones flow from the
    -- left edge and the right-hand ones from the right, each sized to its
    -- label, and the title (or the page count) takes the space between, so
    -- nothing overlaps at any width.
    local GAP,TOP=6,-12
    local leftSide={settings,find,all,swap,stories,search}
    local rightSide={mixButton,playMix,nextPage,prev}
    local function visible(b) return b:IsShown() and b:GetParent():IsShown() end
    local function fitLabel(b)
        local label=b.GetFontString and b:GetFontString()
        if label and b~=search then b:SetWidth(math.max(54,math.ceil(label:GetStringWidth())+26)) end
    end
    local function strip()
        local r=embedded and 14 or 37
        for _,b in ipairs(rightSide) do
            if visible(b) then
                fitLabel(b)
                b:ClearAllPoints()
                b:SetPoint("TOPRIGHT",guide,"TOPRIGHT",-r,TOP)
                r=r+b:GetWidth()+GAP
            end
        end
        local x=14
        for _,b in ipairs(leftSide) do
            if visible(b) then
                fitLabel(b)
                -- The search box's frame art reaches a few points past its
                -- edges; it takes the room left, keeping some for the count.
                local pad=b==search and 6 or 0
                if b==search then
                    b:SetWidth(math.max(90,math.min(190,guide:GetWidth()-r-x-pad*2-56)))
                    fitHint()
                end
                b:ClearAllPoints()
                b:SetPoint("TOPLEFT",guide,"TOPLEFT",x+pad,TOP-(b==search and 1 or 0))
                x=x+b:GetWidth()+GAP+pad*2
            end
        end
        -- The middle: the title, or the Mix queue button in its place.
        header:ClearAllPoints()
        header:SetPoint("TOPLEFT",guide,"TOPLEFT",x,TOP-3)
        header:SetPoint("TOPRIGHT",guide,"TOPRIGHT",-r,TOP-3)
        header:SetJustifyH("CENTER")
        if visible(queueButton) then
            fitLabel(queueButton)
            queueButton:ClearAllPoints()
            queueButton:SetPoint("TOP",guide,"TOPLEFT",(x+guide:GetWidth()-r)/2,TOP)
        end
    end
    local stationPage,pages=1,math.ceil(#rows/8)
    local function turn(delta)
        if station then return end
        stationPage=(stationPage-1+delta)%pages+1
        guide.Refresh()
    end
    local pagerButton
    if pages>1 then
        pagerButton=CreateFrame("Button",nil,guide)
        pagerButton:SetAllPoints(header)
        pagerButton:SetScript("OnClick",function() turn(1) end)
        guide:EnableMouseWheel(true)
        guide:SetScript("OnMouseWheel",function(_,d) turn(-d) end)
    end
    local refreshContent=guide.Refresh
    function guide.Refresh()
        refreshContent()
        if pagerButton then
            pagerButton:SetShown(not station and not draft and not app.mix)
            if not station then
                if not draft and not app.mix then header:SetText("Stations "..stationPage.."/"..pages.." >") end
                for i,row in ipairs(rows) do row:SetShown(math.ceil(i/8)==stationPage) end
            end
        end
        if guide:IsShown() then strip() end
    end
    guide:SetScript("OnShow",function()
        place()
        changeView(nil)
        local last
        guide:SetScript("OnUpdate",function()
            if station or draft then return end
            local now=app.sharedTime()
            if now and now~=last then last=now guide.Refresh() end
        end)
    end)
    guide:SetScript("OnHide",function()
        search:ClearFocus()
        guide:SetScript("OnUpdate",nil)
        if hovered then tip:Hide() hovered=nil end
        if station then GameTooltip:Hide() end
    end)
    guide:Hide()
    return guide
end
