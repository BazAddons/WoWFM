"""Mock station installs for receiver CI using frozen public v019 registration data.
No source catalog, private repository, credentials or station recordings required.
"""
import re
import sys
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED

out=Path(sys.argv[1])
out.mkdir(parents=True,exist_ok=True)
fixtures=Path(__file__).with_name('fixtures')
silence=Path('Skin/Assets/Silence.ogg').read_bytes()
for fixture in sorted(fixtures.glob('WoWFM_*.lua')):
    name=fixture.stem
    code=fixture.read_text(encoding='utf8')
    files=set(re.findall(r'Audio\\\\([^\\"]+\.ogg)',code))
    assert files
    with ZipFile(out/(name+'.zip'),'w',ZIP_DEFLATED) as z:
        z.writestr(name+'/Station.lua',code)
        z.writestr(name+'/'+name+'.toc',f'## IconTexture: Interface\\AddOns\\{name}\\Logo.tga\nStation.lua\n')
        z.writestr(name+'/Logo.tga',bytes([0,0,2]+[0]*9+[0,1,0,1,24,0])+bytes(256*256*3))
        for file in files:
            z.writestr(name+'/Audio/'+file,silence)
