-- Packs depend on WoWFM and register during file loading, before PLAYER_LOGIN.
local _,app=...
local pending,seen={},{}
app.stations,app.talk,app.lines,app.artists,app.stationIcons={},{},{},{},{}
app.voices,app.legacy,app.showsID={},{},0
app.bands={FM={low=88,step=4},AM={low=500,step=250}}
local function text(s) return type(s)=="string" and s:find("%S") end
local function register(id,s)
    assert(pending,"registration closed")
    assert(text(id) and not seen[id] and type(s)=="table" and s.api==1,"invalid or duplicate station")
    assert(text(s.name) and text(s.dial) and type(s.tracks)=="table" and #s.tracks>0,"missing station data")
    local value,band=s.dial:match("^(%d+%.?%d*) ([AF]M)$")
    local scale=app.bands[band]
    value=tonumber(value)
    assert(scale and value and value>=scale.low and value<=scale.low+5*scale.step,"invalid dial")
    local prefix="Interface\\AddOns\\"..id.."\\"
    if not s.legacy then
        -- Only accept the public fields. Keep private production extensions
        -- separate from arbitrary metadata supplied by community packs.
        local function tracks(list)
            assert(type(list)=="table","invalid tracks")
            local result={}
            for i=1,#list do
                local t=list[i]
                result[i]={path=t.path,title=t.title,seconds=t.seconds,artist=text(t.artist) and t.artist or s.name}
            end
            return result
        end
        s={name=s.name,dial=s.dial,icon=s.icon,genre=s.genre,tracks=tracks(s.tracks),breaks=tracks(s.breaks or {})}
    end
    s.band,s.frequency,s.id=band,value,id
    s.dialX=128+256*(value-scale.low)/(5*scale.step)
    s.genre=text(s.genre) and s.genre or "Community"
    if text(s.icon) and s.icon:sub(1,#prefix)==prefix and not s.icon:find("..",1,true) then
        s.logo=s.icon
    else
        s.icon="Interface\\Icons\\"..(text(s.icon) and s.icon or "INV_Misc_QuestionMark")
    end
    s.breaks=s.breaks or {}
    local function audio(t)
        assert(type(t)=="table" and text(t.path) and t.path:sub(1,#prefix)==prefix and not t.path:find("..",1,true)
            and type(t.seconds)=="number" and t.seconds>=.001 and t.seconds<86400,"invalid audio path or duration")
    end
    for _,list in ipairs({s.tracks,s.breaks}) do
        assert(type(list)=="table","invalid list")
        for i=1,#list do
            local t=list[i]
            audio(t)
            if s.legacy then t.sharedPath=t.path:sub(#prefix+1) end
            assert(text(t.title),"missing title")
            if list==s.breaks then t.isBreak=true end
            if t.clean then audio(t.clean) end
            if t.lead then audio(t.lead) assert(t.clean,"missing clean recording") end
        end
    end
    if s.legacy then
        assert(type(s.legacy)=="number" and s.legacy>=1 and s.legacy<=8 and not seen[s.legacy],"invalid legacy preset")
        seen[s.legacy]=true
    end
    local seed=0
    for i=1,#id do seed=(seed*31+id:byte(i))%100000 end
    s.seed=s.legacy or seed
    seen[id]=true
    pending[#pending+1]=s
end
function WoWFM_RegisterStation(id,data)
    local ok,why=pcall(register,id,data)
    if not ok then print("WoW FM â€¢ "..tostring(id).." â€¢ "..tostring(why)) end
    return ok,why
end

function app.collectStations()
    if not pending then return end
    local function dial(a,b)
        if a.band~=b.band then return a.band<b.band end
        if a.frequency~=b.frequency then return a.frequency<b.frequency end
        return a.id<b.id
    end
    table.sort(pending,function(a,b)
        if a.legacy or b.legacy then return (a.legacy or 9)<(b.legacy or 9) end
        return dial(a,b)
    end)
    local order={}
    for i,s in ipairs(pending) do
        app.stations[i]=s
        app.stationIcons[i]=s.icon
        if s.legacy then app.legacy[s.legacy]=i end
        if s.legacy==4 then app.showsID=i end
        app.talk[i]=s.talk
        for _,v in ipairs(s.voices or {}) do table.insert(app.voices,v) end
        for title,line in pairs(s.lines or {}) do app.lines[i.." "..title]=line end
        order[i]=i
    end
    table.sort(order,function(a,b) return dial(pending[a],pending[b]) end)
    for i,id in ipairs(order) do
        pending[id].higher=order[i%#order+1]
        pending[id].lower=order[(i-2)%#order+1]
    end
    pending=nil
end

-- Numeric presets are a view of the installed packs. Remap v015 and subsequent
-- saved positions when the user adds, disables or removes a station.
function app.restorePresets(db)
    local before,after,byID=db.presetIDs or {},{},{}
    for i,s in ipairs(app.stations) do after[i]=s.id byID[s.id]=i end
    local function resolve(n)
        if not n then return end
        if #before==0 then return app.legacy[n] end
        return byID[before[n]]
    end
    db.station=resolve(db.station)
    db.storyHome=resolve(db.storyHome)
    for _,key in ipairs({"lastPlayed","lastBreak","mixStations"}) do
        if type(db[key])=="table" then
            local nextList={}
            for old,v in pairs(db[key]) do
                local n=resolve(old)
                if n then nextList[n]=v end
            end
            db[key]=nextList
        end
    end
    for _,key in ipairs(type(db.favorites)=="table" and db.favorites or {}) do
        if type(key)=="table" then
            key.pack=key.pack or before[key.id]
            if key.pack then key.id=byID[key.pack]
            elseif #before==0 then key.legacy=key.id key.id=app.legacy[key.id]
            elseif key.legacy then key.id=app.legacy[key.legacy]
            else key.id=resolve(key.id) end
            key.pack=key.pack or after[key.id]
        end
    end
    if table.concat(before,";")~=table.concat(after,";") then db.decks=nil end
    db.presetIDs=after
end
