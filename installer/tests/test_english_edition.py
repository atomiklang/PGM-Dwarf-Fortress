"""The English edition must never install a translation file."""
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
import app
import build
import core
import english

ROOT = Path(__file__).resolve().parent.parent
TRANSLATION = ('libdfhooks_tradfr.so', 'dfhooks_pgm.dll', 'tradfr', 'tradfr-dfhack.lua', 'pgm-hook',
               'traduction-linux', 'traduction-windows', 'dfhooks_dfhack.ini', 'libdfhooks.so')


class EnglishEdition(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.game = Path(self.temp.name) / 'game'
        (self.game / 'dfhack-config').mkdir(parents=True)
        (self.game / 'dwarfort').write_bytes(b'')
        (self.game / 'Dwarf Fortress.exe').write_bytes(b'')
        self.ui = app.App.__new__(app.App)
        self.ui.english = True
        self.ui.selected_game = str(self.game)

    def installed(self):
        return {p.relative_to(self.game).as_posix() for p in self.game.rglob('*') if p.is_file()}

    def test_no_translation_file_installed(self):
        for system in ('Linux', 'Windows'):
            with self.subTest(system=system), patch('core.game_closed'):
                self.ui.system = system
                before = self.installed()
                self.ui.presets()
                added = self.installed() - before
                self.assertEqual(added, {'dfhack-config/mod-manager.json', english.INIT,
                                         '.pgm-presets-state.json'})
                for path in self.game.rglob('*'):
                    for name in TRANSLATION:
                        self.assertNotIn(name, path.relative_to(self.game).parts)
                self.assertIn(b'PGM_WINDOWS_FR=false', (self.game / english.INIT).read_bytes())
                self.ui.restore_presets()
                self.assertEqual(self.installed(), before)

    def test_translation_actions_refused(self):
        self.ui.system = 'Linux'
        self.ui.windows_available = False
        with patch('core.linux_engine') as engine:
            with self.assertRaises(ValueError):
                self.ui.install()
            engine.assert_not_called()
        self.ui.system = 'Windows'
        self.ui.selected_experimental = True
        with self.assertRaises(ValueError):
            self.ui.windows_install()

    def test_build_excludes_translation(self):
        for platform in ('linux', 'win32'):
            args = ' '.join(build.pyinstaller_args(True, platform))
            for name in ('traduction-linux', 'traduction-windows', 'linux_upgrade', 'tradfr'):
                self.assertNotIn(name, args)
            self.assertIn('PGM-Installer-EN', args)
            self.assertIn('edition.txt', args)
            french = ' '.join(build.pyinstaller_args(False, platform))
            self.assertNotIn('edition.txt', french)

    def test_edited_english_file_preserved(self):
        path = self.game / english.INIT
        path.parent.mkdir(parents=True)
        path.write_bytes(b'mine')
        with self.assertRaises(ValueError):
            english.install(self.game)
        with self.assertRaises(ValueError):
            english.restore(self.game)
        self.assertEqual(path.read_bytes(), b'mine')

    def test_french_leftovers_reported(self):
        (self.game / 'libdfhooks_tradfr.so').write_bytes(b'')
        self.assertIn('French installer', english.install(self.game))

    def test_edition_and_update_names(self):
        with tempfile.TemporaryDirectory() as d:
            self.assertEqual(core.edition(d), 'fr')
            (Path(d) / 'edition.txt').write_text('en\n')
            self.assertEqual(core.edition(d), 'en')
        self.assertEqual(core.asset_prefix('Linux', 'en'), 'PGM-Installer-EN-Linux-')
        self.assertEqual(core.asset_prefix('Windows', 'fr'), 'PGM-Installer-Windows-')

    def test_bundled_presets_shared(self):
        presets = json.loads((ROOT / 'presets/mod-manager.json').read_text())
        self.assertEqual(sorted(p['name'] for p in presets), ['Normal', 'PGM Full'])


if __name__ == '__main__':
    unittest.main()
