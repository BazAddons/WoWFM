from packs import register, recordings
"""Check independent listeners against the same server clock and packaged audio."""
from pathlib import Path
from lupa.lua51 import LuaRuntime

def listener(local_preferences):
    lua = LuaRuntime()
    lua.execute("""
        app={db={station=1},refresh=function() end}
        function GetServerTime() return math.floor(now) end
        function GetTime() return now end
        function PlaySoundFile(path)
            if missing==path then return false end
            last=path
            return true,1
        end
        function StopSound() end
        C_Timer={NewTimer=function(seconds,callback)
            timer={seconds=seconds,callback=callback,Cancel=function(self) self.canceled=true end}
            return timer
        end}
        function finish()
            assert(timer and not timer.canceled)
            now=now+timer.seconds
            timer.callback()
        end
    """)
    for name in ("Registry","Reels","Radio"):
        lua.execute((Path("WoWFM")/(name+".lua")).read_text("utf8"),"WoWFM",lua.globals().app)
    register(lua)
    lua.execute("app.collectStations(); app.buildReels(); app.startRadio()")
    lua.execute(local_preferences)
    return lua.globals()

a = listener('app.db.noShuffle=true app.db.noBreaks=true app.db.dj="off"')
b = listener('app.db.breakRate="one" app.db.dj="always" app.db.lastPlayed={[1]=5}')
files = set(recordings())
seen = set()
for station in range(1,9):
    a.now = 21000*86400-30
    a.app.tune(station,True)
    # Independent joins before and after midnight, across multiple blocks.
    for _ in range(720):
        entry = a.app.broadcast
        assert entry and a.last == a.app.track.path
        assert a.last in files, a.last
        assert a.app.elapsed() == 0
        if a.app.track.isBreak:
            seen.add("break")
        if a.app.track.follow:
            seen.add("intro")
        if a.app.track.episode:
            seen.add("episode")
        b.app.tune(station,False)
        b.now = a.now
        _,preview = b.app.preview(station)
        b.app.tune(station,True)
        assert preview.path == b.last and b.app.broadcast.start <= int(b.now)*1000 < b.app.broadcast.finish
        # A fresh listener joining just inside the current file must hear it
        # immediately regardless of preferences or the first listener's lag.
        b.app.tune(station,False)
        b.now = (entry.start/1000 if a.app.track.follow else entry.finish/1000-a.timer.seconds)+1.01
        b.app.tune(station,True)
        assert b.last == a.last and b.app.elapsed()==0, (station,a.last,b.last)
        assert b.app.broadcast.finish == entry.finish
        expected = a.app.upcomingBreak(station) or a.app.preview(station)[0]
        handoff = a.app.track.follow
        a.finish()
        if handoff:
            assert a.last == handoff.path and a.app.broadcast.finish==entry.finish
        else:
            assert a.app.broadcast.start==entry.finish and a.app.broadcast.item.title==expected.title
assert seen=={"intro","break","episode"}
a.app.tune(1,True)
original=a.app.broadcast.start
a.app.nextTrack()
assert a.app.broadcast.start>original and not a.app.isLive()
a.app.goLive()
assert a.app.broadcast.start==original and a.app.isLive()
a.missing=a.last
a.app.tune(1,False)
a.app.tune(1,True)
assert a.last!=a.missing and a.app.broadcast.start>=original
a.missing=None
a.app.tune(1,True,1)
assert not a.app.broadcast
a.app.tune(1,True)
assert a.app.broadcast
a.app.setShared(False)
assert not a.app.broadcast and a.app.track
a.app.goLive()
assert a.app.isLive() and not a.app.db.localOnly
assert a.app.startMix(a.app.savedMix()[0])
assert a.app.mix and not a.app.isLive()
a.app.goLive()
assert not a.app.mix and a.app.broadcast
assert a.app.playStory(1,1)
assert a.app.story and not a.app.isLive()
a.app.goLive()
assert a.app.broadcast and not a.app.story
if a.app.track.follow:
    a.finish()
a.now+=7200
a.finish()
assert a.app.broadcast.start <= int(a.now)*1000 < a.app.broadcast.finish
a.app.setSleep("end")
if a.app.track.follow:
    a.finish()
a.finish()
assert not a.app.on and not a.app.broadcast
print("Shared playback passed on eight stations across 5,760 recording transitions")
