"""Verify actual bundled data, not just the source folder used for a build.

python verify_frozen.py            -> French edition
python verify_frozen.py --english  -> English edition: translation files must be absent
"""
from pathlib import Path
import hashlib,json,sys
from PyInstaller.archive.readers import CArchiveReader
root=Path(__file__).resolve().parent
english='--english' in sys.argv
args=[a for a in sys.argv[1:] if a!='--english']
base='PGM-Installer-EN' if english else 'PGM-Installer'
exe=Path(args[0]) if args else root/'dist'/(base+('.exe' if sys.platform == 'win32' else ''))
receipt=json.loads((root/'BUNDLE.json').read_text())
reader=CArchiveReader(str(exe))
def skipped(name):
    if english:
        return name.startswith('traduction-')
    return sys.platform == 'win32' and name.startswith('traduction-linux/')
for name,expected in receipt['files'].items():
    if skipped(name):
        continue
    data=reader.extract(str(Path(name)))
    if hashlib.sha256(data).hexdigest()!=expected:raise ValueError('Bundled data mismatch: '+name)
if english:
    forbidden=[n for n in reader.toc if any(k in n for k in ('traduction-','tradfr','dfhooks'))]
    if forbidden:raise ValueError('Translation files in English edition: '+', '.join(forbidden))
    if reader.extract('edition.txt').strip()!=b'en':raise ValueError('English edition marker missing')
print('Frozen executable matches all',sum(not skipped(n) for n in receipt['files']),'bundled data files.')
