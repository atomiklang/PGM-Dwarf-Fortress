// SPDX-License-Identifier: Zlib
// pgm-musique : joue les musiques du joueur (PGM - Ajouts/Musiques) dans les silences du jeu, via le FMOD
// fourni avec Dwarf Fortress. Le choix du morceau et du moment est fait en Lua (modules/musique).
//   pgm-musique jouer <fichier> <volume 0-255>
//   pgm-musique fondu <secondes>
//   pgm-musique volume <0-255>
//   pgm-musique etat
#include "fmod_dyn.h"

#include "Core.h"
#include "LuaTools.h"
#include "PluginManager.h"
#include <Console.h>

#include <cstdlib>
#include <filesystem>
#include <memory>

using namespace DFHack;

DFHACK_PLUGIN("pgm-musique");
DFHACK_PLUGIN_IS_ENABLED(is_enabled);

static std::unique_ptr<pgm_musique::Lecteur> lecteur;
static std::string fichier_actuel, erreur_fmod;

// FMOD est à côté du programme du jeu, pas de DFHack : celui de Steam est rangé dans son propre dossier.
static std::string chemin_fmod() {
#ifdef _WIN32
    wchar_t exe[4096];
    const DWORD n = GetModuleFileNameW(nullptr, exe, 4096);
    const auto c = (std::filesystem::path(exe, exe + n).parent_path() / "fmod.dll").u8string();   // UTF-8 : LoadLibraryW reçoit sa conversion
    return std::string(c.begin(), c.end());
#else
    std::error_code e;
    return (std::filesystem::read_symlink("/proc/self/exe", e).parent_path() / "libfmod.so.14").string();
#endif
}

static bool demarrer(color_ostream &out) {
    if (lecteur && lecteur->pret()) return true;
    lecteur = std::make_unique<pgm_musique::Lecteur>();
    if (!lecteur->ouvrir(chemin_fmod(), false, erreur_fmod)) {
        out.printerr("pgm-musique: {}\n", erreur_fmod);
        lecteur.reset();
        return false;
    }
    erreur_fmod.clear();
    return true;
}

static command_result commande(color_ostream &out, std::vector<std::string> &p) {
    if (p.size() == 1 && p[0] == "etat") {
        const bool j = lecteur && lecteur->joue();
        out.print("pgm-musique: joue={} fichier={} fmod={}\n", j ? 1 : 0, j ? fichier_actuel : "", lecteur ? 1 : 0);
        return CR_OK;
    }
    if (!is_enabled) { out.printerr("pgm-musique: plugin desactive\n"); return CR_FAILURE; }
    if (!lecteur && !demarrer(out)) return CR_FAILURE;
    if (p.size() == 3 && p[0] == "jouer") {
        std::string err;
        if (!lecteur->jouer(p[1], float(std::atoi(p[2].c_str())) / 255.0f, err)) {   // volume entier 0-255
            out.printerr("pgm-musique: {} : {}\n", err, p[1]);
            return CR_FAILURE;
        }
        fichier_actuel = p[1];
        out.print("pgm-musique: ok\n");
        return CR_OK;
    }
    if (p.size() == 2 && p[0] == "fondu") { lecteur->fondu(std::atoi(p[1].c_str())); return CR_OK; }
    if (p.size() == 2 && p[0] == "volume") { lecteur->regler_volume(float(std::atoi(p[1].c_str())) / 255.0f); return CR_OK; }
    return CR_WRONG_USAGE;
}

DFhackCExport command_result plugin_init(color_ostream &, std::vector<PluginCommand> &c) {
    c.emplace_back("pgm-musique", "PGM : joue les musiques du joueur via le FMOD du jeu.", commande);
    return CR_OK;
}
DFhackCExport command_result plugin_enable(color_ostream &out, bool enable) {
    if (enable && !is_enabled) { if (!demarrer(out)) return CR_FAILURE; }
    if (!enable && is_enabled) { lecteur.reset(); fichier_actuel.clear(); }
    is_enabled = enable;
    return CR_OK;
}
DFhackCExport command_result plugin_onupdate(color_ostream &) {
    if (lecteur) lecteur->mettre_a_jour();
    return CR_OK;
}
DFhackCExport command_result plugin_onstatechange(color_ostream &, state_change_event e) {
    if (e == SC_MAP_UNLOADED && lecteur) { lecteur->arreter(); fichier_actuel.clear(); }
    return CR_OK;
}
DFhackCExport command_result plugin_shutdown(color_ostream &) { lecteur.reset(); return CR_OK; }
