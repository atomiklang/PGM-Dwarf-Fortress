"""PGM installer services. No network code runs at import time."""
import hashlib
import importlib.util
import json
import os
import re
from pathlib import Path
import tempfile
import urllib.parse
import urllib.request

VERSION = '0.1.0-beta.8'
PAYLOAD_VERSION = '0.1.0-beta.22'
REPO = 'atomiklang/PGM-Dwarf-Fortress'
API = f'https://api.github.com/repos/{REPO}/releases'
MAX_DOWNLOAD = 64 * 1024 * 1024


def edition(root=None):
    """'fr' (French translation available) or 'en' (English only), fixed at build time."""
    import sys
    root = Path(root or getattr(sys, '_MEIPASS', Path(__file__).resolve().parent))
    path = root / 'edition.txt'
    value = path.read_text(encoding='utf-8').strip() if path.is_file() else 'fr'
    if value not in ('fr', 'en'):
        raise ValueError('Unknown installer edition: ' + value)
    return value


EDITION = edition()


def asset_prefix(system, edition=None):
    tag = 'EN-' if (edition or EDITION) == 'en' else ''
    return f'PGM-Installer-{tag}' + ('Windows-' if system == 'Windows' else 'Linux-')


def fetch(url, limit):
    parsed = urllib.parse.urlparse(url)
    if parsed.scheme != 'https' or parsed.hostname not in {'api.github.com', 'github.com'}:
        raise ValueError('Download address is not allowed.')
    request = urllib.request.Request(url, headers={'User-Agent': 'PGM-Installer', 'Accept': 'application/vnd.github+json'})
    with urllib.request.urlopen(request, timeout=30) as response:
        if urllib.parse.urlparse(response.url).scheme != 'https':
            raise ValueError('Unsafe download redirect.')
        data = response.read(limit + 1)
    if len(data) > limit:
        raise ValueError('Download exceeds the size limit.')
    return data


def version_key(version):
    match = re.fullmatch(r'(\d+)(?:\.(\d+))?(?:\.(\d+))?(?:-beta\.(\d+))?', version)
    if not match:
        raise ValueError('Unrecognized release version: ' + version)
    major, minor, patch, beta = match.groups()
    return (int(major), int(minor or 0), int(patch or 0), beta is None, int(beta or 0))


def newer_than(candidate, current):
    return version_key(candidate) > version_key(current)


def release_for(system):
    # Beta releases are prereleases, so /latest would incorrectly omit them.
    releases = json.loads(fetch(API + '?per_page=30', 2 * 1024 * 1024))
    prefix = asset_prefix(system)
    suffix = '.exe' if system == 'Windows' else '.bin'
    candidates = []
    for release in releases:
        if release.get('draft'):
            continue
        for asset in release.get('assets', []):
            name = asset.get('name', '')
            if name.startswith(prefix) and name.endswith(suffix) and Path(name).name == name:
                url = asset.get('browser_download_url', '')
                if not url.startswith(f'https://github.com/{REPO}/releases/download/'):
                    raise ValueError('This file does not come from the PGM repository.')
                checksum = asset.get('digest', '')
                if not checksum or not checksum.startswith('sha256:') or len(checksum) != 71:
                    raise ValueError('Cette publication ne fournit pas de empreinte SHA-256 exploitable.')
                candidate = {'version': release['tag_name'].removeprefix('installer-v').removeprefix('v'), 'name': name,
                        'url': url, 'digest': checksum[7:], 'page': release['html_url']}
                version_key(candidate['version'])
                candidates.append(candidate)
    if candidates:
        return max(candidates, key=lambda a: version_key(a['version']))
    raise ValueError('No installer has been released for this system. Check the PGM releases page.')


def download(asset, folder):
    folder = Path(folder)
    name = asset['name']
    if Path(name).name != name or '/' in name or '\\' in name or name in ('.', '..'):
        raise ValueError('Nom de fichier invalide.')
    target = folder / name
    if target.exists() or target.is_symlink():
        raise ValueError('This file already exists. Select another folder or move the existing file first.')
    data = fetch(asset['url'], MAX_DOWNLOAD)
    if hashlib.sha256(data).hexdigest() != asset['digest']:
        raise ValueError('Download damaged: SHA-256 checksum mismatch.')
    fd, temporary = tempfile.mkstemp(prefix='.pgm-', dir=folder)
    try:
        with os.fdopen(fd, 'wb') as handle:
            handle.write(data)
        # Exclusive creation avoids replacing an existing download.
        try:
            with target.open('xb') as handle:
                handle.write(data)
        except FileExistsError:
            raise
        except Exception:
            target.unlink(missing_ok=True)
            raise
        if name.endswith('.bin'):
            target.chmod(0o700)
    finally:
        Path(temporary).unlink(missing_ok=True)
    return target


def linux_engine(root):
    path = Path(root) / 'traduction-linux' / 'installer.py'
    spec = importlib.util.spec_from_file_location('pgm_linux_engine', path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def game_candidates():
    roots = [Path.home() / '.local/share/Steam', Path.home() / '.steam/steam',
             Path.home() / '.var/app/com.valvesoftware.Steam/data/Steam']
    for name in ('PROGRAMFILES(X86)', 'PROGRAMFILES'):
        if os.environ.get(name):
            roots.append(Path(os.environ[name]) / 'Steam')
    return [r / 'steamapps/common/Dwarf Fortress' for r in roots
            if (r / 'steamapps/common/Dwarf Fortress').is_dir()]


def game_closed(game):
    """Refuse to change files while the chosen game is running."""
    game = Path(game).resolve()
    if os.name != 'nt':
        for proc in Path('/proc').iterdir():
            if not proc.name.isdigit():
                continue
            try:
                exe = (proc / 'exe').resolve(strict=True)
            except (OSError, RuntimeError):
                continue
            if exe.parent == game and exe.name in ('dwarfort', 'Dwarf Fortress.exe'):
                raise ValueError('Close Dwarf Fortress before changing its files.')
    else:
        import ctypes
        from ctypes import wintypes
        kernel = ctypes.WinDLL('kernel32', use_last_error=True)
        psapi = ctypes.WinDLL('psapi', use_last_error=True)
        kernel.OpenProcess.argtypes = [wintypes.DWORD, wintypes.BOOL, wintypes.DWORD]
        kernel.OpenProcess.restype = wintypes.HANDLE
        kernel.CloseHandle.argtypes = [wintypes.HANDLE]
        kernel.QueryFullProcessImageNameW.argtypes = [wintypes.HANDLE, wintypes.DWORD, wintypes.LPWSTR, ctypes.POINTER(wintypes.DWORD)]
        pids = (wintypes.DWORD * 16384)()
        used = wintypes.DWORD()
        if not psapi.EnumProcesses(pids, ctypes.sizeof(pids), ctypes.byref(used)) or used.value >= ctypes.sizeof(pids):
            raise ValueError('Unable to verify whether the game is closed.')
        for pid in pids[:used.value // ctypes.sizeof(wintypes.DWORD)]:
            handle = kernel.OpenProcess(0x1000, False, pid)
            if not handle:
                continue
            try:
                name = ctypes.create_unicode_buffer(32768)
                size = wintypes.DWORD(len(name))
                if kernel.QueryFullProcessImageNameW(handle, 0, name, ctypes.byref(size)):
                    if Path(name.value).resolve() == game / 'Dwarf Fortress.exe':
                        raise ValueError('Close Dwarf Fortress before changing its files.')
            finally:
                kernel.CloseHandle(handle)


def windows_engine(root):
    path = Path(root) / 'traduction-windows' / 'installer.py'
    if not path.is_file():
        raise ValueError('This build does not include the experimental Windows module.')
    spec = importlib.util.spec_from_file_location('pgm_windows_engine', path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module
