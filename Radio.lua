local _, app = ...
local handle, timer, start
local handoff,voiceHandle,localFinish
-- Reserve WoW's music bus for the duration of a radio session. The silent
-- loop replaces zone music while PlaySoundFile handles the actual programs.
local read=C_CVar and C_CVar.GetCVar or GetCVar
local write=C_CVar and C_CVar.SetCVar or SetCVar
local volume,enabled="Sound_MusicVolume","Sound_EnableMusic"
local background="Sound_EnableSoundWhenGameIsInBG"
local radioBus
-- Keep playing when the game is in the background, on every channel, while
-- the radio is on. Whatever the player had is put back when it stops.
local changedBackground,playing
local function releaseBackground()
    if changedBackground then
        changedBackground=nil
        if read and write and tonumber(read(background))==1 then write(background,0) end
    end
end
function app.applyBackground()
    if not playing or not (read and write) then return end
    if app.db.noBackground then
        releaseBackground()
    elseif not changedBackground and tonumber(read(background))==0 then
        changedBackground=true
        write(background,1)
    end
end
local function supported()
    return read and write and PlayMusic and StopMusic
end
-- Which of the game's sound channels the radio plays on. Music is the
-- usual one: WoW FM borrows it while the radio plays, with its own volume,
-- and hands it back afterwards. The others play alongside the game's own
-- sound, and the volume knob is then that channel's game volume.
app.CHANNELS={
    Music={volume="Sound_MusicVolume",enabled="Sound_EnableMusic",label="Music"},
    Master={volume="Sound_MasterVolume",enabled="Sound_EnableAllSound",label="Master"},
    SFX={volume="Sound_SFXVolume",enabled="Sound_EnableSFX",label="Sound effects"},
    Ambience={volume="Sound_AmbienceVolume",enabled="Sound_EnableAmbience",label="Ambience"},
    Dialog={volume="Sound_DialogVolume",enabled="Sound_EnableDialog",label="Dialog"},
}
function app.channel()
    local c=app.db and app.db.channel
    return app.CHANNELS[c] and c or "Music"
end
function app.radioLevel()
    local c=app.channel()
    if c~="Music" then
        local v=read and write and tonumber(read(app.CHANNELS[c].volume))
        return v and math.min(1,math.max(0,v))
    end
    if not supported() then return end
    local v=app.db and tonumber(app.db.radioVolume)
    if not v then
        local game=tonumber(read(volume))
        if not game then return end
        v=game>0 and game or .4
    end
    return math.min(1,math.max(0,v))
end
function app.setRadioLevel(n)
    if not app.db then return end
    local c=app.channel()
    if c~="Music" then
        if read and write then write(app.CHANNELS[c].volume,math.min(1,math.max(0,n))) end
        return
    end
    if not supported() then return end
    app.db.radioVolume=math.min(1,math.max(0,n))
    if radioBus then write(volume,app.db.radioVolume) end
end
function app.restoreMusic()
    playing=nil
    releaseBackground()
    if not radioBus then return end
    local old=radioBus
    radioBus=nil
    -- Restore while the silent loop still owns the soundtrack.
    if old.enabled==0 then write(enabled,0) end
    write(volume,old.volume)
    if old.loop then StopMusic() end
end
local function playFile(path)
    local c=app.channel()
    if c~="Music" then
        -- Hand the music channel back if the radio was using it.
        if radioBus then app.restoreMusic() end
        playing=true
        app.applyBackground()
        return PlaySoundFile(path,c)
    end
    local opened=false
    if not radioBus then
        local level=app.radioLevel()
        local previous=read and tonumber(read(volume))
        local on=read and tonumber(read(enabled))
        if level and previous and on then
            radioBus={volume=previous,enabled=on}
            write(volume,level)
            if on==0 then write(enabled,1) end
            local ok,started=pcall(PlayMusic,"Interface\\AddOns\\WoWFM\\Skin\\Assets\\Silence.ogg")
            if not ok or started==false then
                app.restoreMusic()
                return false
            end
            radioBus.loop=true
            playing=true
            app.applyBackground()
            opened=true
        end
    end
    local channel=radioBus and "Music" or (read and tonumber(read(enabled))==1 and "Music" or "Master")
    local ok,sound=PlaySoundFile(path,channel)
    if opened and not (ok and sound) then app.restoreMusic() end
    return ok,sound
end
-- A clock timer belongs to the receiver. An end request belongs to one
-- program, including the handoff from a separate DJ lead to its song.
local alarm
local function clearSleep()
    local old=alarm
    alarm,app.sleep,app.sleepMinutes=nil,nil,nil
    if old then old:Cancel() end
end

function app.sleepLabel()
    if not app.sleep then return "Sleep timer off" end
    if app.sleep=="end" then return "Standby after this program" end
    local left=math.max(1,math.ceil((app.sleep-GetTime()-.001)/60))
    return "Standby in "..math.min(app.sleepMinutes,left).." min"
end

function app.setSleep(value)
    if value=="" then return app.sleepLabel() end
    local minutes=tonumber(value:match("^%d+$") or "")
    if value~="off" then
        if value~="end" and not (minutes and minutes>=1 and minutes<=180) then
            return "Use /wowfm sleep end, 1-180 or off."
        end
        if not app.track and (value=="end" or not app.sync) then return "Start a program first." end
    end
    clearSleep()
    if minutes then
        app.sleepMinutes=minutes
        app.sleep=GetTime()+minutes*60
        local pending
        pending=C_Timer.NewTimer(minutes*60,function()
            if alarm~=pending then return end
            alarm=nil
            app.tune(app.db.station,false)
        end)
        alarm=pending
    elseif value=="end" then
        app.followUp=nil
        app.sleep="end"
    end
    app.refresh()
    return app.sleepLabel()
end

local function stop(continuing)
    if not continuing then app.followUp=nil end
    if not continuing and app.sleep=="end" then clearSleep() end
    if app.story then app.db.storyHome=nil end
    app.story=nil
    local pending = timer
    timer,localFinish = nil,nil
    if pending then pending:Cancel() end
    if handoff then handoff:Cancel() handoff=nil end
    if voiceHandle then StopSound(voiceHandle,100) voiceHandle=nil end
    if handle then StopSound(handle, 100) end
    handle, start, app.track, app.problem = nil, nil, nil, nil
end

local function endAfter(seconds,callback)
    local pending
    pending=C_Timer.NewTimer(seconds,function()
        if timer~=pending then return end
        callback()
    end)
    timer,localFinish=pending,callback
end

-- A slow frame can delay the song. Local playback gets the entire recording.
-- Shared broadcasts keep their original server deadline.
local function beginAudio(sound,version)
    handle,start,app.track=sound,GetTime(),version
    if not version.split then return end
    local pending
    pending=C_Timer.NewTimer(version.intro,function()
        if pending~=handoff then return end
        handoff=nil
        local ok,nextSound=playFile(version.clean.path)
        if ok and nextSound then
            voiceHandle,handle=handle,nextSound
            if not app.sync then
                start=GetTime()-version.intro
                timer:Cancel()
                endAfter(version.clean.seconds,localFinish)
            end
        else
            app.tune(app.db.station,false)
            app.problem="Check audio files or sound settings"
            app.refresh()
        end
    end)
    handoff=pending
end

for _,station in ipairs(app.stations) do
    for _,track in ipairs(station.tracks) do
        if not track.episode then
            track.artist=track.artist or app.artists[track.title]
            if track.clean then track.clean.artist=track.artist end
        end
        if track.lead then
            track.alternate = {title=track.title, artist=track.artist, path=track.lead.path, intro=track.lead.seconds,
                seconds=track.lead.seconds+track.clean.seconds, follow=track.clean}
        end
    end
end

-- Local failures last only until the next tune. Never alter the shared schedule.
local failed = {}
local function available(version)
    return version and version.path and not failed[version.path] and not (version.follow and failed[version.follow.path])
end

-- Session only. Replace entries rather than mutating a guide snapshot.
local recent={}
local function remember(item,version)
    for n,entry in ipairs(recent) do
        if entry.item.path==item.path then table.remove(recent,n) break end
    end
    table.insert(recent,1,{id=app.db.station,item=item,version=version})
    recent[17]=nil
end

function app.recentPrograms()
    local snapshot={}
    for n,entry in ipairs(recent) do snapshot[n]=entry end
    return snapshot
end

-- SavedVariables hold catalog identities only. Audio paths change between editions.
local function favorites()
    return type(app.db.favorites)=="table" and app.db.favorites or {}
end

function app.favoriteIndex(id,item)
    for n,key in ipairs(favorites()) do
        if type(key)=="table" and key.id==id and key.title==item.title and key.spot==(item.isBreak or false) then
            return n
        end
    end
end

function app.toggleFavorite(id,item,version)
    local list=favorites()
    local n=app.favoriteIndex(id,item)
    if n then
        table.remove(list,n)
    else
        local mix="main"
        if version and version==item.alternate then mix="alternate"
        elseif version and version==item.clean then mix="clean" end
        table.insert(list,1,{id=id,title=item.title,spot=item.isBreak or false,mix=mix})
    end
    app.db.favorites=list
    return not n
end

function app.favoritePrograms()
    local list={}
    for _,key in ipairs(favorites()) do
        local station=type(key)=="table" and app.stations[key.id]
        if station then
            for _,item in ipairs(key.spot and station.breaks or station.tracks) do
                if item.title==key.title then
                    local version=key.mix=="alternate" and item.alternate or key.mix=="clean" and item.clean or item
                    list[#list+1]={id=key.id,item=item,version=version}
                    break
                end
            end
        end
    end
    return list
end

function app.isPlayingEntry(entry)
    local last=recent[1]
    return app.track and last and last.id==entry.id and last.version==entry.version
end

local function startVersion(track, version)
    version = version or track
    if not app.sync and not available(version) then return false end
    local ok, sound = playFile(version.path)
    if not (ok and sound) then
        if not app.sync then failed[version.path]=true end
        return false
    end
    version.title = track.title
    beginAudio(sound,version)
    if not track.follow then remember(track,version) end
    return true
end

-- A saved deck uses stable playlist positions only while the titles still match.
-- Previews can plan future rounds, but only a successful start spends a slot.
local function deckFor(id,spots,needed)
    local db,s=app.db,app.stations[id]
    local items=spots and s.breaks or s.tracks
    local size=#items
    if db.noShuffle or size<2 then return end
    if type(db.decks)~="table" then db.decks={} end
    local key=(spots and "b" or "p")..id
    local names={}
    for i,item in ipairs(items) do names[i]=item.title end
    local signature=table.concat(names,"\n")
    local deck=db.decks[key]
    if type(deck)~="table" or deck.signature~=signature or type(deck.order)~="table" then
        deck={signature=signature,order={}}
        db.decks[key]=deck
    end
    local order=deck.order
    local last
    if spots then last=db.lastBreak and db.lastBreak[id]
    elseif db.lastPlayed then
        for i,name in ipairs(names) do if name==db.lastPlayed[id] then last=i end end
    end
    while #order<needed do
        local round={}
        for i=1,size do
            local j=math.random(i)
            round[i]=round[j]
            round[j]=i
        end
        local previous=order[#order] or last
        if round[1]==previous then
            local j=math.random(2,size)
            round[1],round[j]=round[j],round[1]
        end
        if size>2 and table.concat(round,",")==deck.prior then
            round[2],round[3]=round[3],round[2]
        end
        deck.prior=table.concat(round,",")
        for _,index in ipairs(round) do order[#order+1]=index end
    end
    return order
end

local function played(id,index,spots)
    local order=deckFor(id,spots,1)
    if not order then return end
    local size=#(spots and app.stations[id].breaks or app.stations[id].tracks)
    local remaining=(#order-1)%size+1
    for i=1,remaining do
        if order[i]==index then table.remove(order,i) break end
    end
    if order[1]==index and #order>1 then order[1],order[2]=order[2],order[1] end
end

-- A local pass can start halfway through a saved shuffle. Defer titles
-- already heard on this tune when the next deck arrives.
local stayLocal,pass
local function markSong(id,title)
    local s=app.stations[id]
    if not app.mix and not stayLocal and s.band=="FM" and #s.tracks>1 and
        (app.db.afterPass=="mix" or app.db.afterPass=="standby") then
        pass=pass or {id=id,heard={}}
        pass.heard[title]=true
    end
end

-- Reading a station in the guide must never advance its rotation.
local function nextIndex(id)
    local list = app.stations[id].tracks
    local order=deckFor(id,false,1)
    if pass and pass.id==id and not (app.mix or app.story or app.sync) and order then
        for _,index in ipairs(order) do
            if not pass.heard[list[index].title] then return index end
        end
    end
    if order then return order[1] end
    local first=1
    local last = app.db.lastPlayed and app.db.lastPlayed[id]
    if last then
        for i, entry in ipairs(list) do
            if entry.title == last then first=i % #list + 1 break end
        end
    end
    if pass and pass.id==id then
        for offset=0,#list-1 do
            local index=(first+offset-1)%#list+1
            if not pass.heard[list[index].title] then return index end
        end
    end
    return first
end

local function preferred(track)
    local db = app.db
    if available(track.clean) and (db.dj == "off" or (db.dj ~= "always" and db.cleanNext and db.cleanNext[track.path])) then
        return track.clean
    end
    if available(track.alternate) and db.altNext and db.altNext[track.path] then return track.alternate end
    if available(track) then return track end
    if available(track.clean) then return track.clean end
end

function app.preview(id)
    if app.sync and app.db.station==id then
        local track=app.sync.joinItem or app.stations[id].tracks[app.sync.index]
        return track,track
    end
    local list = app.stations[id].tracks
    local index = nextIndex(id)
    for _=1,#list do
        local track=list[index]
        local version=preferred(track)
        if version then return track,version end
        index=index%#list+1
    end
end

local finished = {}
local intervals={one=1,two=2,three=3,five=5}
function app.breakRate()
    if app.db.noBreaks then return "off" end
    return intervals[app.db.breakRate] and app.db.breakRate or "three"
end

function app.setBreakRate(value)
    if value==app.breakRate() or (value~="off" and not intervals[value]) then return end
    app.db.noBreaks=value=="off"
    app.db.breakRate=intervals[value] and value or nil
    finished={}
    if app.mix then app.mix.finished=0 end
    app.refresh()
end

-- A skip or a DJ handoff never reaches this counter. Shared clocks have
-- their own fixed sequence, independent of local listening preferences.
local function countProgram(count)
    local interval=intervals[app.breakRate()]
    if not interval then return 0,false end
    local nextCount=((count or 0)+1)%interval
    return nextCount,nextCount==0
end
-- An explicit exit from Mix pins this preset until the next tune.
function app.setAfterPass(value)
    app.db.afterPass=value
    pass=nil
    if not app.story and not app.sync and not app.mix and app.track and not app.track.isBreak then
        stayLocal=nil
        markSong(app.db.station,app.track.title)
    end
    app.refresh()
end
function app.setSolo(value)
    stayLocal=nil
    app.db.solo=value
    app.refresh()
end

function app.afterSolo(id)
    if app.mix or app.story or app.sync or stayLocal or app.db.station~=id
        or not app.track or app.track.isBreak then return end
    local s=app.stations[id]
    if s.band~="FM" then return end
    local action=app.db.solo
    if #s.tracks~=1 then
        if not pass or pass.id~=id then return end
        for _,track in ipairs(s.tracks) do
            if not pass.heard[track.title] and preferred(track) then return end
        end
        action=app.db.afterPass
    end
    if action=="standby" then return "standby" end
    if action=="mix" then
        local _,count=app.savedMix()
        if count>=2 then return "mix" end
    end
end

function app.soloHint(id)
    local action=app.afterSolo(id)
    if action=="standby" then return "Next • Standby" end
    if action=="mix" then return app.upcomingBreak(id) and "Then • FM Mix" or "Next • FM Mix" end
end
local function nextSpot(id,after)
    local spots=app.stations[id].breaks
    if not spots then return end
    if not app.db.noShuffle and #spots>1 then
        local offset=after or 0
        local order=deckFor(id,true,offset+#spots)
        for pos=offset+1,offset+#spots do
            local index=order[pos]
            if available(spots[index]) then return spots[index],index,pos end
        end
        return
    end
    local last=after or (app.db.lastBreak and app.db.lastBreak[id]) or 0
    for offset=0,#spots-1 do
        local index=(last+offset)%#spots+1
        if available(spots[index]) then return spots[index],index end
    end
end

function app.upcomingBreak(id)
    if app.story then return end
    if app.sync then
        if app.db.station==id and app.sync.count==3 then
            return app.stations[id].breaks[app.sync.spot]
        end
        return
    end
    if app.db.noBreaks or app.db.station~=id or not app.track or app.track.isBreak then return end
    local action=app.afterSolo(id)
    if action then
        local _,due=countProgram(pass and finished[id] or 0)
        if action=="mix" and due and app.savedMix()[id] then return nextSpot(id) end
        return
    end
    local _,due=countProgram(app.mix and app.mix.finished or finished[id])
    if due then return nextSpot(id) end
end

-- Both shared modes use the same sequence. The cursor describes the NEXT item.
local function takeItem(station,cursor)
    if cursor.count==3 and #station.breaks>0 then
        local item=station.breaks[cursor.spot]
        cursor.spot=cursor.spot % #station.breaks + 1
        cursor.count=0
        return item
    end
    local item=station.tracks[cursor.index]
    cursor.index=cursor.index % #station.tracks + 1
    cursor.count=#station.breaks>0 and cursor.count+1 or 0
    return item
end

-- All clients use the server epoch as the origin of a repeating timetable.
-- Keep the cycle in integer milliseconds so rounding never moves a boundary.
local cycles={}
local function liveCycle(station)
    local pack=_G and _G.WoWFMLiveData
    if type(pack)~="table" or pack.step~=8 then pack=nil end
    if cycles[station] and cycles[station].pack==pack then return cycles[station] end
    local cycle={duration=0,pack=pack}
    local cursor={index=1,count=0,spot=1}
    repeat
        local index,count,spot=cursor.index,cursor.count,cursor.spot
        local item=takeItem(station,cursor)
        local name=pack and item.path:match("([^\\]+%.ogg)$")
        local parts=name and pack[name] or 0
        if count~=3 or pack then
            cycle[#cycle+1]={at=cycle.duration,index=index,count=count,spot=spot,item=item,parts=parts,name=name}
        end
        cycle.duration=cycle.duration+math.floor(item.seconds*1000+.5)
    until cursor.index==1 and cursor.count==0 and cursor.spot==1
    cycles[station]=cycle
    return cycle
end

function app.livePreview(id,now)
    local station=app.stations[id]
    now=now or (GetServerTime and GetServerTime())
    if not station or #station.tracks==0 or type(now)~="number" then return end
    local cycle=liveCycle(station)
    local phase=((now+1)*1000)%cycle.duration
    local entry,delay=cycle[1],cycle.duration-phase
    -- Wait for a whole server second that we can observe crossing.
    for _,candidate in ipairs(cycle) do
        if candidate.at>=phase then
            entry,delay=candidate,candidate.at-phase
            break
        end
        if candidate.parts>0 then
            local part=math.ceil((phase-candidate.at)/8000)
            if part<=candidate.parts then
                local offset=part*8
                return candidate.item,1+(candidate.at+offset*1000-phase)/1000,
                    {index=candidate.index,count=candidate.count,spot=candidate.spot,
                     part=part,parts=candidate.parts,name=candidate.name,offset=offset}
            end
        end
    end
    return entry.item,1+delay/1000,entry
end

-- Shared starts use a fixed program independent of saved local preferences.
-- Anchor every deadline to the start so late frames do not add up over time.
function app.syncStart(id,live,expectedStartMs)
    local station=app.stations[id]
    if not station or #station.tracks==0 then return false,"Choose a preset with audio." end
    local now=GetServerTime and GetServerTime()
    if type(now)~="number" or now<=0 then return false,"Server clock unavailable." end
    local session={index=1,count=0,spot=1,target=now-now%60+60}
    if live then
        local item,delay,entry=app.livePreview(id,now)
        if expectedStartMs and now*1000+math.floor(delay*1000+.5)~=expectedStartMs then
            return false,"The schedule changed. Choose a new start."
        end
        session.index,session.count,session.spot=entry.index,entry.count,entry.spot
        session.target=now+math.floor(delay)
        session.fraction=delay-math.floor(delay)
        session.live=true
        session.joinItem=item
        if entry.part then session.section=entry end
    end
    stop()
    app.mix,pass=nil,nil
    failed={}
    local timeout=GetTime()+session.target-now+2
    app.sync,app.on,app.db.station=session,true,id
    local function fail(message)
        stop()
        app.sync=nil
        app.problem=message
        app.refresh()
    end
    local function queue(delay,callback)
        local pending
        pending=C_Timer.NewTimer(delay,function()
            if app.sync~=session or timer~=pending then return end
            timer=nil
            callback()
        end)
        timer=pending
    end
    local advance
    local function playSection()
        local section=session.section
        local part=section.part
        local file=section.name:sub(1,-5).."-"..part..".ogg"
        local ok,sound=playFile("Interface\\AddOns\\WoWFMLive\\Audio\\"..file)
        if not (ok and sound) then return fail("Check WoW FM Live audio pack") end
        if handle then StopSound(handle,15) end
        handle=sound
        if part<section.parts then
            section.part=part+1
            local delay=start+section.part*8-GetTime()
            if delay<=0 then return fail("Sync lost • restart sync") end
            queue(delay,playSection)
        else
            queue(math.max(.01,session.deadline-GetTime()),advance)
        end
    end
    advance=function()
        if app.sleep=="end" then return app.tune(id,false) end
        local stamp=GetTime()
        if stamp-session.deadline>2 then return fail("Sync lost • restart sync") end
        local item=takeItem(station,session)
        stop()
        if session.joinItem and session.section then
            session.joinItem=nil
            start=session.deadline-session.section.offset
            session.deadline=start+item.seconds
            app.track=item
            playSection()
            if app.sync==session then remember(item,item) app.refresh() end
            return
        end
        session.joinItem,session.section=nil,nil
        if not startVersion(item) then return fail("Check shared audio files") end
        session.deadline=session.deadline+item.seconds
        queue(session.deadline-stamp,advance)
        app.refresh()
    end
    local function waitForStart()
        local clock=GetServerTime()
        if type(clock)~="number" or clock>session.target or clock<now or GetTime()>timeout then
            return fail("Sync lost • restart sync")
        end
        local left=session.target-clock
        if left>0 then
            queue(left>1 and left-1 or .05,waitForStart)
            return
        end
        session.deadline=GetTime()+(session.fraction or 0)
        if (session.fraction or 0)>0 then queue(session.fraction,advance) else advance() end
    end
    waitForStart()
    app.refresh()
    return true
end

-- Shuffle each FM library. Favor a station only when deferring it would
-- force back-to-back selections later in the round.
-- An already playing song counts as the first selection of a new mix.
local function fillMix(mix,previous,current,omitStation)
    local pools={}
    for id,s in ipairs(app.stations) do
        if mix.stations[id] and id~=omitStation then
            local pool={}
            pools[id]=pool
            for index,item in ipairs(s.tracks) do
                if id~=previous or item.title~=current then
                    local n=math.random(#pool+1)
                    pool[#pool+1]=pool[n]
                    pool[n]=index
                end
            end
        end
    end
    mix.queue={}
    mix.cursor=1
    while true do
        local choices,total,largest={},0,nil
        for id,pool in pairs(pools) do
            total=total+#pool
            if id~=previous and #pool>0 then
                if not largest or #pool>#pools[largest] then largest=id end
                choices[#choices+1]=id
            end
        end
        local id=previous
        if largest then
            id=#pools[largest]*2>total and largest or choices[math.random(#choices)]
        end
        local pool=pools[id]
        if not pool or #pool==0 then break end
        mix.queue[#mix.queue+1]={id=id,index=table.remove(pool)}
        previous=id
    end
end

function app.mixNext()
    local mix=app.mix
    if not mix then return end
    for n=mix.cursor,#mix.queue do
        local entry=mix.queue[n]
        local track=app.stations[entry.id].tracks[entry.index]
        local version=preferred(track)
        if version then return track,version,entry.id end
    end
end

-- Walk the remaining round without advancing the shuffle or saved break order.
function app.mixLineup()
    local mix=app.mix
    local list,last={},{}
    if not mix then return list end
    local count=mix.finished
    local function afterSong(id)
        local due
        count,due=countProgram(count)
        if not due then return end
        local spot,index,pos=nextSpot(id,last[id])
        if spot then
            last[id]=pos or index
            list[#list+1]={id=id,item=spot,version=spot}
        end
    end
    if app.track and not app.track.isBreak then afterSong(app.db.station) end
    for n=mix.cursor,#mix.queue do
        local entry=mix.queue[n]
        local item=app.stations[entry.id].tracks[entry.index]
        local version=preferred(item)
        if version then
            list[#list+1]={id=entry.id,item=item,version=version,entry=entry}
            afterSong(entry.id)
        end
    end
    return list
end

function app.moveNext(entry)
    local mix=app.mix
    if not mix or not entry then return false end
    for n=mix.cursor,#mix.queue do
        if mix.queue[n]==entry then
            table.remove(mix.queue,n)
            table.insert(mix.queue,mix.cursor,entry)
            return true
        end
    end
    return false
end

local play,advance
local function finishPass(id,action,skipped)
    local count=pass and finished[id] or 0
    finished[id]=0
    if action=="standby" then return app.tune(id,false) end
    local ids=app.savedMix()
    if not skipped then count=countProgram(count) end
    app.mix={finished=ids[id] and count or 0,stations=ids,home=id}
    fillMix(app.mix,id,app.track and app.track.title,pass and id)
    pass=nil
end
-- Attach a continuation to the local program, never to a clock or DJ handle.
-- The same option survives a split intro or a separate alternate lead-in.
function app.followChapter(number)
    local t=app.track
    local reel=app.stories and app.stories[number]
    if not t or not reel or app.story or app.sync or app.sleep=="end" then return end
    for index,chapter in ipairs(reel.chapters) do
        local item=chapter.item
        if reel.chapters[index+1] and (t.path==item.path or t==item.clean or t==item.alternate) then
            return index
        end
    end
end
function app.followStory(number)
    if number==0 or (app.followUp and app.followUp.number==number) then
        app.followUp=nil
        app.refresh()
        return true,"Story follow canceled."
    end
    local index=app.followChapter(number)
    if not index then return false,"No following chapter available for this program." end
    local reel=app.stories[number]
    app.followUp={number=number,index=index+1,chapter=reel.chapters[index+1],
        length=app.track.seconds}
    app.refresh()
    return true,"After this program • "..reel.title.." • "..app.followUp.chapter.item.title
end
local function followNext()
    local pending=app.followUp
    app.followUp=nil
    local lengths={[pending.index-1]=pending.length}
    local ok,reason=app.playStory(pending.number,pending.index,nil,lengths)
    if not ok then print("WoW FM • "..reason) end
    return ok
end
local function schedule(id)
    endAfter(app.track.follow and app.track.intro or app.track.seconds,function()
        if app.track.follow then
            local link=app.track
            stop(true)
            if startVersion(link,link.follow) then schedule(id)
            elseif app.sleep=="end" then return app.tune(id,false)
            else app.followUp=nil advance() end
            app.refresh()
            return
        end
        if app.sleep=="end" then return app.tune(id,false) end
        if app.followUp and followNext() then return end
        local action=app.afterSolo(id)
        local spot,index=app.upcomingBreak(id)
        if action then
            finishPass(id,action)
            if action=="standby" then return end
        elseif not app.track.isBreak then
            if app.mix then
                app.mix.finished=countProgram(app.mix.finished)
            else
                finished[id]=countProgram(finished[id])
            end
        end
        stop()
        -- Each failed attempt rules out one more path in this rotation.
        while spot and not startVersion(spot) do
            played(id,index,true)
            spot,index=nextSpot(id)
        end
        if spot then
            played(id,index,true)
            app.db.lastBreak=app.db.lastBreak or {}
            app.db.lastBreak[id]=index
            schedule(id)
        else
            advance()
        end
        app.refresh()
    end)
end

play=function(request)
    local id = app.db.station
    local list = app.stations[id].tracks
    if #list == 0 then return end
    local db = app.db
    db.lastPlayed = db.lastPlayed or {}
    db.cleanNext = db.cleanNext or {}
    local index = request or nextIndex(id)
    for _ = 1, request and 1 or #list do
        local selected=index
        local track = list[index]
        index = index % #list + 1
        local choice
        if not pass or not pass.heard[track.title] then choice=preferred(track) end
        while choice and not startVersion(track,choice) do
            choice=preferred(track)
        end
        if choice then
            markSong(id,track.title)
            played(id,selected,false)
            db.lastPlayed[id] = track.title
            if track.clean then db.cleanNext[track.path] = app.track ~= track.clean end
            if track.alternate and app.track~=track.clean then
                db.altNext=db.altNext or {}
                db.altNext[track.path]=app.track==track
            end
            schedule(id)
            return true
        end
        if not request and not db.noShuffle then
            played(id,selected,false)
            index=nextIndex(id)
        end
    end
    -- The last unseen title may have failed to start. Never repeat the
    -- other titles to compensate for a missing file.
    if pass and not request then
        finishPass(id,db.afterPass,true)
        if app.mix then advance() end
        return
    end
    app.problem = "Check audio files or sound settings"
end

advance=function()
    local mix=app.mix
    if not mix then return play() end
    -- Try the remaining titles and at most one fresh cycle on file failure.
    for attempt=1,2 do
        while mix.cursor<=#mix.queue do
            local entry=mix.queue[mix.cursor]
            mix.cursor=mix.cursor+1
            app.db.station,app.problem=entry.id,nil
            if play(entry.index) then
                if mix.cursor>#mix.queue then fillMix(mix,entry.id) end
                return
            end
        end
        if attempt==1 then fillMix(mix,app.db.station) end
    end
    app.mix=nil
    app.problem="Check audio files or sound settings"
end

-- Editor drafts never mutate the current round. Ignore retired presets on login.
function app.mixSelection(selection)
    local ids,count,tracks,total={},0,0,0
    for id,s in ipairs(app.stations) do
        if s.band=="FM" and #s.tracks>0 then
            total=total+1
            if type(selection)~="table" or selection[id]==true then
                ids[id]=true
                count=count+1
                tracks=tracks+#s.tracks
            end
        end
    end
    return ids,count,tracks,total
end

function app.savedMix()
    local ids,count=app.mixSelection(app.db.mixStations)
    if count<2 then return app.mixSelection() end
    return ids,count
end

function app.startMix(selection)
    local ids,count,_,total=app.mixSelection(selection)
    if count<2 then return false end
    app.followUp=nil
    pass=nil
    app.db.mixStations=count<total and ids or nil
    local id=app.db.station
    local keep=not app.sync and not app.story and ids[id] and app.track and not app.track.isBreak
    local home=app.mix and app.mix.home or app.story and app.story.home or id
    if not keep then
        stop()
        app.sync=nil
    end
    failed={}
    app.on=true
    app.mix={finished=0,stations=ids,home=home}
    fillMix(app.mix,keep and id or nil,keep and app.track.title or nil)
    if not keep then advance() end
    app.refresh()
    return true
end

function app.toggleMix()
    if app.mix then
        app.followUp=nil
        app.mix=nil
        stayLocal=true
        app.refresh()
    else
        app.startMix(app.savedMix())
    end
end

function app.elapsed()
    return start and math.max(0, GetTime() - start) or 0
end

-- A muted background client may report a stopped handle for the entire
-- focus loss. Replaying cannot seek, so keep the clock and handle by default.
-- An explicit restart or opt-in device recovery can still replace the handle.
local observed,misses,retryAt,backoff
function app.checkAudio(force)
    if not app.on then return end
    -- A partial live join already refreshes the sound handle on each boundary.
    if app.sync and app.sync.section then return end
    local now=GetTime()
    if observed~=handle then
        observed,misses,retryAt,backoff=handle,0,0,1
    end
    if not handle or not app.track then
        if not app.problem or app.sync then return end
        if not force and now<(retryAt or 0) then return end
        retryAt=now+5
        app.tune(app.db.station,true)
        return
    end
    local track=app.track
    local elapsed=app.elapsed()
    local length=track.follow and track.intro or track.seconds
    if not force then
        if not app.db.restartLostAudio then misses=0 return end
        if not (C_Sound and C_Sound.IsPlaying) or now<retryAt then return end
        -- Voice pickups can end just before their scheduled handoff.
        if elapsed<.6 or elapsed>=length-.6 or handoff then return end
        local ok,playing=pcall(C_Sound.IsPlaying,handle)
        if not ok or playing~=false then
            misses=0
            if ok and playing then backoff=1 end
            return
        end
        misses=misses+1
        if misses<2 then return end
    end
    if app.sync and app.sync.deadline-now<1 then return end
    local music=track.clean and elapsed>=track.intro
    local source=music and track.clean or track
    local ok,sound=playFile(source.path)
    retryAt=now+backoff
    backoff=math.min(5,backoff*2)
    if not (ok and sound) then return end
    if handoff then handoff:Cancel() handoff=nil end
    if voiceHandle then StopSound(voiceHandle,100) voiceHandle=nil end
    if handle~=sound then StopSound(handle,100) end
    if music then
        -- Preserve the program identity, including the story clock and history.
        handle,start=sound,now-track.intro
    else
        beginAudio(sound,track)
    end
    observed,misses=sound,0
    if not app.sync then
        timer:Cancel()
        endAfter(music and source.seconds or length,localFinish)
    end
    app.refresh()
end

function app.tune(id, power, request)
    if request and not (app.stations[id] and app.stations[id].tracks[request]) then return end
    if not power then clearSleep() end
    if app.story and not power then id=app.story.home end
    if app.mix and not power then id=app.mix.home end
    if not request and not app.sync and not app.story and app.on and power and app.db.station == id and app.track then
        if app.mix then app.mix=nil stayLocal=true app.refresh() end
        return
    end
    stayLocal,pass=nil,nil
    app.mix=nil
    app.sync=nil
    stop()
    failed={}
    app.db.station, app.on = id, power
    if power then
        if app.db.click then PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856, "SFX") end
        play(request)
    end
    app.refresh()
end

local function requestLocal(id,item,version)
    -- Keep the old sound and timer intact if the selected file is missing.
    local ok,sound=playFile(version.path)
    if not (ok and sound) then return false,"Can't play "..item.title..". Check audio files and sound settings." end
    stop()
    stayLocal,pass=nil,nil
    app.mix,app.sync=nil,nil
    failed={}
    if item.isBreak then
        finished[id]=0
    else
        markSong(id,item.title)
        app.db.lastPlayed=app.db.lastPlayed or {}
        for i,candidate in ipairs(app.stations[id].tracks) do
            if candidate==item then played(id,i,false) break end
        end
        app.db.lastPlayed[id]=item.title
    end
    app.db.station,app.on=id,true
    version.title=item.title
    beginAudio(sound,version)
    remember(item,version)
    schedule(id)
    app.refresh()
    return true
end

-- On-demand clips do not consume the station's automatic break rotation.
function app.playBreak(id,index)
    local station=app.stations[id]
    local spot=station and station.breaks and station.breaks[index]
    if not spot then return false,"Choose a station break from /wowfm breaks." end
    return requestLocal(id,spot,spot)
end

-- The DJ handoff can change app.track without adding a history entry.
function app.previousSong()
    for n,entry in ipairs(recent) do
        if (n>1 or not app.track) and entry.id~=4 and not entry.item.isBreak then
            return entry
        end
    end
end

function app.replay(entry)
    if not entry then return false,"No recent program to replay." end
    return requestLocal(entry.id,entry.item,entry.version)
end

-- The first appearance of a show establishes its number in the series guide.
app.series={}
do
    local byTitle={}
    for n,item in ipairs(app.stations[4].tracks) do
        local title=item.episode and item.title:match("^(.-) %- ")
        if title then
            local show=byTitle[title]
            if not show then
                show={title=title,key="series:"..title,chapters={},number=#app.series+1,seconds=0}
                byTitle[title]=show
                app.series[show.number]=show
            end
            show.chapters[#show.chapters+1]={id=4,item=item,airNumber=n}
            show.seconds=show.seconds+item.seconds
            item.series=show.number
        end
    end
end

-- A story is a one-shot sequence. Its chapters bypass both rotation histories.
-- Store titles so a playlist reorder or a new audio encode keeps the right place.
function app.storyBookmark(number,catalog)
    local reel=(catalog or app.stories)[number]
    local marks=app.db.storyBookmarks
    if not reel or type(marks)~="table" then return end
    local title=marks[reel.key or reel.title]
    if not title then return end
    for i,chapter in ipairs(reel.chapters) do
        if chapter.item.title==title then return i end
    end
end

local function bookmark(reel,index)
    if type(app.db.storyBookmarks)~="table" then app.db.storyBookmarks={} end
    local chapter=reel.chapters[index]
    app.db.storyBookmarks[reel.key or reel.title]=chapter and chapter.item.title or nil
end

local function advanceStory(manual)
    local session=app.story
    if session.index==#session.reel.chapters or (not manual and app.sleep=="end") then
        bookmark(session.reel,session.index+1)
        app.tune(session.home,false)
        return
    end
    local ok,reason=app.playStory(session.number,session.index+1,session.catalog,session.lengths)
    if not ok then
        bookmark(session.reel,session.index+1)
        app.tune(session.home,false)
        print("WoW FM • "..reason)
    end
end

-- The station introduction is part of the story. Honor music-only without
-- consuming either of the station's alternating introduction counters.
function app.storyVersion(item)
    return app.db.dj=="off" and item.clean or item
end

function app.playStory(number,index,catalog,lengths)
    catalog=catalog or app.stories
    local reel=catalog[number]
    index=index or 1
    local chapter=reel and reel.chapters[index]
    if not chapter then
        if catalog==app.series then return false,"Choose a show and episode from /wowfm series." end
        return false,"Choose a story and chapter from /wowfm stories."
    end
    local version=app.storyVersion(chapter.item)
    local ok,sound=playFile(version.path)
    if not (ok and sound) and chapter.item.clean then
        version=version==chapter.item and chapter.item.clean or chapter.item
        ok,sound=playFile(version.path)
    end
    if not (ok and sound) then return false,"Can't play "..chapter.item.title..". Check audio files and sound settings." end
    local home=app.story and app.story.home or app.db.station
    stop()
    failed={}
    app.sync,app.mix,pass=nil,nil,nil
    -- Keep the actual versions already heard, even if DJ preferences change.
    lengths=lengths or {}
    for n=1,index-1 do
        lengths[n]=lengths[n] or app.storyVersion(reel.chapters[n].item).seconds
    end
    lengths[index]=version.seconds
    app.story={reel=reel,number=number,index=index,home=home,catalog=catalog,lengths=lengths}
    app.db.storyHome=home
    bookmark(reel,index)
    app.db.station,app.on=chapter.id,true
    version.title=chapter.item.title
    beginAudio(sound,version)
    remember(chapter.item,version)
    endAfter(app.track.seconds,advanceStory)
    app.refresh()
    return true
end

function app.nextTrack()
    if app.story then return advanceStory(true) end
    if app.sync then return end
    if app.followUp and followNext() then return end
    if not app.on or (not app.mix and app.track and not app.track.isBreak and #app.stations[app.db.station].tracks < 2) then return end
    local action=app.afterSolo(app.db.station)
    if action then
        finishPass(app.db.station,action,true)
        if action=="standby" then return end
    end
    stop()
    advance()
    app.refresh()
end

function app.step(delta)
    local station=app.stations[app.db.station]
    if app.db.frequencyOrder and station.higher then
        return app.tune(delta>0 and station.higher or station.lower,true)
    end
    app.tune((app.db.station - 1 + delta) % #app.stations + 1, true)
end

-- The game lets a sound play on through a reload or logout unless it is
-- stopped, so cut the program and any DJ voice the moment you leave.
if CreateFrame then
    local leaving=CreateFrame("Frame")
    leaving:RegisterEvent("PLAYER_LOGOUT")
    leaving:SetScript("OnEvent",function()
        if voiceHandle then StopSound(voiceHandle) voiceHandle=nil end
        if handle then StopSound(handle) end
    end)
end
