"""Build a receiver ZIP and optionally a manual installation with three packs."""
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED
import sys
from packs import stock, check_station_size

root=Path(__file__).resolve().parents[2]
out=Path(sys.argv[1])
out.mkdir(parents=True,exist_ok=True)
receiver=out/'WoWFM.zip'
with ZipFile(receiver,'w',ZIP_DEFLATED) as archive:
    files={'LICENSE','WoWFM.toc'}
    files.update(p.replace('\\','/') for p in (root/'WoWFM.toc').read_text().splitlines() if p.endswith('.lua'))
    for folder in ('Art','Skin','Libs'):
        files.update(p.relative_to(root).as_posix() for p in (root/folder).rglob('*') if p.is_file())
    for file in sorted(files):
        archive.write(root/file,'WoWFM/'+file)
if '--starter' in sys.argv:
    for name in stock:
        check_station_size(out/(name+'.zip'))
    with ZipFile(out/'WoWFM-Starter.zip','w',ZIP_DEFLATED,compresslevel=1) as bundle:
        for name in ('WoWFM',*stock):
            with ZipFile(out/(name+'.zip')) as part:
                for file in part.namelist():
                    bundle.writestr(file,part.read(file))
    with ZipFile(out/'WoWFM-Starter.zip') as bundle:
        assert bundle.testzip() is None
        assert {p.split('/')[0] for p in bundle.namelist()}=={'WoWFM',*stock}
