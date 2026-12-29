"""Run WoW FM from the packaged ZIP with no development assets or saved state."""
from pathlib import Path
from tempfile import TemporaryDirectory
from zipfile import ZipFile
import re
import subprocess
import sys

checks = Path(__file__).resolve().parent


def check(package, checkout, tag=None):
    package = package.resolve()
    tracked = subprocess.check_output(['git','ls-files','-z'], cwd=checkout).decode().split('\0')
    station_inputs={'Audio','StationArt','Stations.lua','Voices.lua','Playlist.lua',
                    'Talk.lua','Stories.lua','Lines.lua','Levels.lua'}
    if any(p.split('/')[0] in station_inputs for p in tracked):
        raise ValueError('Keep station production files in WoWFM-Stations')
    expected = {'WoWFM/'+p for p in tracked if p=='LICENSE' or p.endswith(
        ('.ogg','.toc','.lua','.tga','.TTF','/LICENSE'))}
    ignored = {line.strip()[2:] for line in (checkout/'.pkgmeta').read_text().splitlines() if line.strip().startswith('- ')}
    expected = {p for p in expected if p.split('/')[1] not in ignored}
    expected.update('WoWFM/'+n for n in ('Registry.lua','Reels.lua','Startup.lua'))
    import os
    real_packs = os.environ.get('WOWFM_PACKS')
    with TemporaryDirectory() as folder:
        addons = Path(folder)/'Interface'/'AddOns'
        root = addons/'WoWFM'
        with ZipFile(package) as archive:
            names = [p for p in archive.namelist() if not p.endswith('/')]
            # The only font shipped is BazLib's DorisPP; everything else comes
            # from the client or SharedMedia.
            if any(p.lower().endswith(('.ttf','.otf')) and p!='WoWFM/Skin/Assets/DORISBR.TTF' for p in names):
                raise ValueError('Only BazLib\'s DorisPP font may be packaged')
            if len(set(names)) != len(names) or set(names) != expected:
                raise ValueError(('Duplicate or unexpected package contents',set(names)^expected))
            for name in names:
                archive.extract(name, addons)  # Reads every byte and checks CRC.
        toc = (root/'WoWFM.toc').read_text('utf-8-sig')
        versions = re.findall('^## Version: (.*)$',toc,re.M)
        if len(versions)!=1 or not re.fullmatch(r'v(?:[0-9]{3}|[1-9][0-9]{3,})',versions[0]):
            raise ValueError(versions)
        if tag and versions[0]!=tag:
            raise ValueError((tag,versions))
        if '## SavedVariables: WoWFMDB' not in toc.splitlines():
            raise ValueError('Missing WoWFMDB')
        if not re.search(r'^## Interface: [^\n]*\b16001\b',toc,re.M):
            raise ValueError('Missing Forever interface')
        modules = [line.strip().replace('\\','/') for line in toc.splitlines()
                   if line.strip() and not line.lstrip().startswith('#')]
        if sorted(modules)!=sorted(p[6:] for p in names if p=='LICENSE' or p.endswith('.lua')):
            raise ValueError('TOC must load each packaged Lua file once')
        print(versions[0],len(names),'files checked in a clean install',flush=True)
        # The UI smoke test verifies exact song counts and durations in a fixed catalog.
        # Also verify discovery, timing and audio routes against real builds when supplied.
        fixtures = Path(folder)/'fixtures'
        subprocess.run([sys.executable,checks/'receiver_fixtures.py',fixtures],cwd=checkout,check=True)
        suites = [('discovery.py',[]),('test_broadcast.py',[]),('test_volume.py',[package])]
        for directory in [fixtures] + ([Path(real_packs).resolve()] if real_packs else []):
            print('Checking',directory,flush=True)
            tests = suites + ([('smoke.py',[])] if directory==fixtures else [])
            for script, args in tests:
                subprocess.run([sys.executable,checks/script,*args],cwd=addons,check=True,
                               env=dict(os.environ,WOWFM_PACKS=str(directory)))

if __name__=='__main__':
    check(Path(sys.argv[1]),Path.cwd(),*sys.argv[2:])
