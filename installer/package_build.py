"""Smoke-test the frozen application and create end-user downloads."""
import hashlib
import os
from pathlib import Path
import platform
import shutil
import subprocess
import sys
import tarfile
from core import VERSION
from smoke_gui import run as smoke_test
root = Path(__file__).resolve().parent
release = root / 'release'
release.mkdir(exist_ok=True)
windows = platform.system() == 'Windows'
english = '--english' in sys.argv
base = 'PGM-Installer-EN' if english else 'PGM-Installer'
exe = root / 'dist' / (base + ('.exe' if windows else ''))
command = [str(exe), '--smoke-test']
smoke_test(command)
name = f'{base}-Windows-{VERSION}.exe' if windows else f'{base}-Linux-{VERSION}.bin'
target = release / name
shutil.copy2(exe, target)
if not windows:
    target.chmod(0o755)
    with tarfile.open(release / f'{base}-Linux-{VERSION}.tar.gz', 'w:gz') as archive:
        archive.add(target, arcname=base)
        archive.add(root / ('README-EN.txt' if english else 'LISEZMOI.txt'), arcname='README.txt')
filename = ('SHA256SUMS-EN-' if english else 'SHA256SUMS-') + ('Windows.txt' if windows else 'Linux.txt')
(release / filename).write_text(''.join(hashlib.sha256(p.read_bytes()).hexdigest() + '  ' + p.name + '\n'
                                       for p in sorted(release.iterdir()) if p.is_file() and p.name.startswith(base + '-') and (english or not p.name.startswith('PGM-Installer-EN-'))), encoding='utf-8')
