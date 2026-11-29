"""English edition: keep PGM quests and tools in English, without any translation file.

Without the French hook, the PGM scripts read the global PGM_WINDOWS_FR to choose their
language. This DFHack init file sets it to false at startup, on Linux and Windows alike.
"""
from pathlib import Path
import pack

INIT = 'dfhack-config/init/dfhack.pgm-english.init'
CONTENT = (b'# PGM English edition: PGM quests and tools stay in English.\n'
           b'# Remove this file (or use "Restore previous presets") to undo.\n'
           b':lua _G.PGM_WINDOWS_FR=false\n')
# Files that only the French edition installs. Their presence means the game is still translated.
FRENCH_MARKERS = ('libdfhooks_tradfr.so', 'dfhooks_pgm.dll', 'tradfr/dictionnaire.csv',
                  'dfhack-config/scripts/tradfr-dfhack.lua', '.pgm-linux-install')


def french_leftovers(game):
    game = Path(game)
    return [name for name in FRENCH_MARKERS if (game / name).exists()]


def install(game):
    game = Path(game)
    path = pack.target(game, INIT)
    if path.exists():
        if path.read_bytes() == CONTENT:
            return 'English mode already enabled.'
        raise ValueError('A different file already exists: ' + str(path) + '. It was preserved.')
    pack.write(path, CONTENT)
    message = 'English mode enabled: PGM quests and tools will be in English.'
    leftovers = french_leftovers(game)
    if leftovers:
        message += ('\nWarning: the French translation from the French installer is still installed ('
                    + ', '.join(leftovers) + '). Open the French installer and choose "Remove translation" '
                    '(Linux) or "Restore Windows files" (Windows) to get the game fully back in English.')
    return message


def restore(game):
    path = pack.target(Path(game), INIT)
    if not path.exists():
        return 'English mode was not enabled.'
    if path.read_bytes() != CONTENT:
        raise ValueError('The English mode file was changed. It was preserved: ' + str(path))
    path.unlink()
    return 'English mode file removed.'
