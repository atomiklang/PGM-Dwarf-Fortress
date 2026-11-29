"""Build on the target OS, after installing PyInstaller.

python build.py            -> French edition (PGM-Installer, with the French translation)
python build.py --english  -> English edition (PGM-Installer-EN, no translation files at all)
"""
from pathlib import Path
import subprocess
import sys

root = Path(__file__).resolve().parent


def pyinstaller_args(english, platform=sys.platform):
    sep = ';' if platform == 'win32' else ':'
    name = 'PGM-Installer-EN' if english else 'PGM-Installer'
    work = root / ('build-en' if english else 'build')
    args = [sys.executable, '-m', 'PyInstaller', '--clean', '--noconfirm', '--onefile',
            '--windowed', '--name', name, '--paths', str(root),
            '--distpath', str(root / 'dist'), '--workpath', str(work),
            '--specpath', str(work),
            '--add-data', str(root / 'preparer-variantes.py') + sep + '.',
            '--add-data', str(root / 'presets') + sep + 'presets',
            '--add-data', str(root/'navigation') + sep + 'navigation',
            '--add-data', str(root/'animations') + sep + 'animations',
            '--hidden-import', 'animations_installer', '--hidden-import', 'english',
            '--hidden-import', 'navigation_bridge', '--hidden-import', 'argparse', '--hidden-import', 'stat', '--hidden-import', 'shutil']
    if english:
        # The English edition never carries the hook, the dictionary or tradfr-dfhack.lua.
        args += ['--add-data', str(work / 'edition.txt') + sep + '.']
        return args
    if platform == 'linux':
        args += ['--hidden-import', 'fcntl', '--hidden-import', 'csv', '--hidden-import', 'uuid', '--hidden-import', 'struct', '--hidden-import', 'linux_upgrade', '--add-data', str(root / 'traduction-linux') + sep + 'traduction-linux']
    if (root / 'traduction-windows').exists():
        args += ['--add-data', str(root / 'traduction-windows') + sep + 'traduction-windows']
    return args


if __name__ == '__main__':
    english = '--english' in sys.argv
    if english:
        (root / 'build-en').mkdir(exist_ok=True)
        (root / 'build-en' / 'edition.txt').write_text('en\n', encoding='utf-8')
    else:
        subprocess.run([sys.executable, str(root/'prepare_build.py')], check=True)
    subprocess.run(pyinstaller_args(english) + [str(root / 'app.py')], check=True, cwd=root)
