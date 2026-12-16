"""Run every installed recording through both volume routes using packaged Lua."""
from pathlib import Path
from zipfile import ZipFile
from lupa.lua51 import LuaRuntime
import sys

def check(path):
    lua=LuaRuntime()
    lua.execute("""
    app={db={station=1,dj="always"},refresh=function() end}
    now,played=1000,0
    function GetTime() return now end
    level,bg=.29,"0"
    function GetCVar(name)
        if name=="Sound_EnableSoundWhenGameIsInBG" then return bg end
        if name=="Sound_MusicVolume" then return tostring(level) end
        assert(name=="Sound_EnableMusic")
        return enabled
    end
    function SetCVar(name,value)
        if name=="Sound_EnableSoundWhenGameIsInBG" then bg=tostring(value) return end
        if name=="Sound_MusicVolume" then level=value return end
        assert(name=="Sound_EnableMusic")
        enabled=tostring(value)
    end
    function PlayMusic(file) assert(not loop and file:find("Silence.ogg",1,true)) loop=true return true end
    function StopMusic() assert(loop) loop=nil end
    function app.refresh() if not app.track then app.restoreMusic() end end
    function PlaySoundFile(file,channel)
        assert(packaged[file], "Recording missing from package: "..file)
        assert(bg=="1" and channel==expected,file.." on "..channel.." instead of "..expected)
        played=played+1
        last=file
        return true,played
    end
    function StopSound() end
    timers={}
    C_Timer={NewTimer=function(delay,callback)
        local t={delay=delay,callback=callback,Cancel=function(self) self.canceled=true end}
        table.insert(timers,t)
        return t
    end}
    """)
    with ZipFile(path) as package:
        assert package.read("WoWFM/Skin/Assets/Silence.ogg").startswith(b"OggS")
        paths = {}
        for name in package.namelist():
            if name.startswith('WoWFM/Audio/') and name.endswith('.ogg'):
                with package.open(name) as stream:
                    assert stream.read(4)==b'OggS', name
                paths['Interface\\AddOns\\'+name.replace('/','\\')] = True
        lua.globals().packaged = lua.table_from(paths)
        for file in ('Stations','Playlist','Stories','Radio'):
            lua.execute(package.read(f'WoWFM/{file}.lua').decode('utf8'),'WoWFM',lua.globals().app)
        # Talk segments are checked for missing or unused files only; loaded
        # into their own table so the music checks below play songs alone.
        lua.execute('talking={}')
        lua.execute(package.read('WoWFM/Talk.lua').decode('utf8'),'WoWFM',lua.globals().talking)
    lua.execute("""
    local referenced={}
    local function validate(item)
        if item.path then
            assert(packaged[item.path], "Missing recording: "..item.path)
            referenced[item.path]=true
        end
        for _,value in pairs(item) do
            if type(value)=="table" then validate(value) end
        end
    end
    validate(app.stations)
    validate(talking.talk or {})
    for path in pairs(packaged) do assert(referenced[path], "Unused recording: "..path) end
    """)
    count=lua.execute("""
    for _,setting in ipairs({"1","0"}) do
        enabled=setting
        expected="Music"
        app.setRadioLevel(.56)
        assert(not loop and level==.29)
        for id,s in ipairs(app.stations) do
            for i,t in ipairs(s.tracks) do
                app.db.altNext={}
                app.tune(id,true,i)
                assert(last==t.path and loop and level==.56)
                if t.split then
                    local cue=timers[#timers-1]
                    now=now+cue.delay
                    cue.callback()
                    assert(last==t.clean.path and loop and level==.56)
                end
                now=now+1
                local before=played
                app.checkAudio(true)
                assert(played==before+1 and loop and level==.56)
                assert(app.replay(app.recentPrograms()[1]))
                if t.alternate then
                    app.db.altNext[t.path]=true
                    app.tune(id,true,i)
                    assert(last==t.alternate.path)
                    timers[#timers].callback()
                    assert(last==t.clean.path)
                end
            end
            for i,spot in ipairs(s.breaks) do
                assert(app.playBreak(id,i) and last==spot.path)
            end
        end
        assert(app.playStory(1,1))
        assert(app.track and loop and level==.56)
        app.tune(1,false)
        assert(not loop and level==.29 and enabled==setting and bg=="0")
    end
    return played
    """)
    print(path.name,count,'volume routes verified')

if __name__=='__main__':
    root=Path(__file__).resolve().parents[1]
    for name in sys.argv[1:] or ['WoWFM.zip','WoWFM-Compact.zip','WoWFM-Compact-Q3.zip']:
        check(root/name)

