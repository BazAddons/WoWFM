from pathlib import Path
from zipfile import ZipFile
import os

stock = ('WoWFM_BootyBayBeats','WoWFM_BlackrockRadio','WoWFM_TheLionsRest')
folder = Path(os.environ.get('WOWFM_PACKS', '.'))
packs = sorted(p.stem for p in folder.glob('WoWFM_*.zip'))

MIB = 1024 ** 2
STATION_LIMIT = 400 * MIB

def check_station_size(path):
    size = path.stat().st_size
    if size > STATION_LIMIT:
        raise ValueError(f"{path.name} exceeds the {STATION_LIMIT // MIB} MiB station limit by "
                         f"{size - STATION_LIMIT:,} bytes ({size:,} bytes total)")
    return size

def register(lua, names=None):
    for name in packs if names is None else names:
        path = folder/(name+'.zip')
        check_station_size(path)
        with ZipFile(path) as archive:
            logo=archive.read(name+"/Logo.tga")
            assert logo[2]==2 and logo[12:16]==bytes([0,1,0,1]) and logo[16] in (24,32)
            assert ("## IconTexture: Interface\\AddOns\\"+name+"\\Logo.tga") in archive.read(name+"/"+name+".toc").decode()
            lua.execute(archive.read(name+"/Station.lua"),name,lua.table())

def recordings():
    for name in packs:
        with ZipFile(folder/(name+'.zip')) as archive:
            for path in archive.namelist():
                if path.endswith('.ogg'):
                    with archive.open(path) as stream:
                        assert stream.read(4)==b'OggS',path
                    yield 'Interface\\AddOns\\'+path.replace('/','\\')
