"""Export each original WoW FM station from the music production inputs."""
import json,re,sys,zipfile
from pathlib import Path
from lupa.lua51 import LuaRuntime, lua_type
root=Path(__file__).resolve().parents[2]
from tempfile import TemporaryDirectory
from contextlib import contextmanager
from packs import stock, check_station_size, MIB, STATION_LIMIT

@contextmanager
def station_zip(destination):
    # Check the finished archive, including the central directory, before replacing a good build.
    with TemporaryDirectory(dir=destination.parent) as staging:
        candidate = Path(staging) / destination.name
        with zipfile.ZipFile(candidate, 'w', zipfile.ZIP_DEFLATED, compresslevel=1) as archive:
            yield archive
        size = check_station_size(candidate)
        candidate.replace(destination)
        print(f"{destination.name} {size/MIB:.2f} MiB, {(STATION_LIMIT-size)/MIB:.2f} MiB free", flush=True)

def literal(value):
    if lua_type(value)=='table':value=dict(value.items())
    if isinstance(value,dict):
        return '{'+','.join('['+literal(k)+']='+literal(value[k]) for k in sorted(value))+'}'
    if isinstance(value,list):return '{'+','.join(map(literal,value))+'}'
    return json.dumps(value,ensure_ascii=False) if value is not None else 'nil'

def export(out):
    out.mkdir(exist_ok=True,parents=True)
    lua=LuaRuntime()
    app=lua.table()
    for name in ['Stations','Playlist','Talk','Voices','Lines','Levels','Stories']:
        lua.compile((root/(name+'.lua')).read_bytes())('WoWFM',app)
    toc=(root/'WoWFM.toc').read_text()
    version=re.search('## Version: (.*)',toc)[1]
    interface=re.search('## Interface: (.*)',toc)[1]
    used=set()
    for i in range(1,len(app.stations)+1):
        s=app.stations[i]
        folder='WoWFM_'+re.sub('[^a-zA-Z0-9]','',s.name)
        meta={'api':1,'name':s.name,'dial':s.dial,'genre':s.genre,'icon':'Interface\\AddOns\\'+folder+'\\Logo.tga',
              'tracks':s.tracks,'breaks':s.breaks,'talk':app.talk[i],'legacy':i,
              'voices':[v for v in app.voices.values() if v.station==s.name]}
        titles=set()
        def collect(t):
            if lua_type(t)=='table':
                if t.title:titles.add(t.title)
                for v in t.values():collect(v)
        for t in (s.tracks,s.breaks,app.talk[i]):collect(t)
        meta['levels']={t:app.levels[t] for t in titles if app.levels[t]}
        meta['lines']={k.split(' ',1)[1]:v for k,v in app.lines.items() if k.startswith(str(i)+' ')}
        for t in s.tracks.values():
            if not t.episode:t.artist=t.artist or app.artists[t.title]
        code='local id = ...\nif type(WoWFM_RegisterStation) ~= "function" then return end\nWoWFM_RegisterStation(id, '+literal(meta)+')\n'
        code=code.replace('AddOns\\\\WoWFM\\\\Audio','AddOns\\\\'+folder+'\\\\Audio')
        files=set(re.findall(r'Audio\\\\([^\\"]+\.ogg)',code))
        manifest=f"""## Interface: {interface}
## Title: WoW FM - {s.name}
## Notes: {s.dial} - {s.genre}
## Author: Baz4k
## Dependencies: WoWFM
## Version: {version}
## IconTexture: Interface\\AddOns\\{folder}\\Logo.tga
Station.lua
"""
        with station_zip(out/(folder+'.zip')) as z:
            z.writestr(folder+'/'+folder+'.toc',manifest)
            z.writestr(folder+'/Station.lua',code)
            z.write(root/'StationArt'/(folder+'.tga'),folder+'/Logo.tga')
            z.write(root/'LICENSE',folder+'/LICENSE')
            for f in sorted(files):
                p=root/'Audio'/f
                with p.open('rb') as stream:assert stream.read(4)==b'OggS',f
                z.write(p,folder+'/Audio/'+f)
        used.update(files)
        print(folder,len(files),'stock' if folder in stock else 'optional',flush=True)
    assert used=={p.name for p in (root/'Audio').glob('*.ogg')}
if __name__=='__main__':export(Path(sys.argv[1]))
