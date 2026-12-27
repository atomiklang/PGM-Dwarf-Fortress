// SPDX-License-Identifier: Zlib
// pgm-polices : convertit une police TTF/OTF du joueur en grille PNG pour Dwarf Fortress, et vérifie un PNG.
//   pgm-polices convertir <police.ttf> <sortie.png> [taille]
//   pgm-polices verifier <police.png>
#include "conversion.h"
#include <exception>

#include "Core.h"
#include "PluginManager.h"
#include <Console.h>

using namespace DFHack;

DFHACK_PLUGIN("pgm-polices");

static command_result commande(color_ostream &out, std::vector<std::string> &p) {
    std::string err;
    if ((p.size() == 3 || p.size() == 4) && p[0] == "convertir") {
        const int taille = p.size() == 4 ? std::atoi(p[3].c_str()) : 16;
        int n = -1;
        try { n = pgm_polices::convertir(p[1], p[2], taille, err); }
        catch (const std::exception &e) { err = std::string("police illisible (") + e.what() + ")"; }
        if (n < 0) { out.printerr("pgm-polices: refus {}\n", err); return CR_FAILURE; }
        out.print("pgm-polices: ok {} caracteres\n", n);
        return CR_OK;
    }
    if (p.size() == 2 && p[0] == "verifier") {
        int l = 0, h = 0;
        if (!pgm_polices::verifier(p[1], l, h, err)) { out.printerr("pgm-polices: refus {}\n", err); return CR_FAILURE; }
        out.print("pgm-polices: ok {} {}\n", l, h);
        return CR_OK;
    }
    return CR_WRONG_USAGE;
}

DFhackCExport command_result plugin_init(color_ostream &, std::vector<PluginCommand> &c) {
    c.emplace_back("pgm-polices", "PGM : convertit une police TTF/OTF en grille PNG, ou verifie un PNG.", commande);
    return CR_OK;
}
DFhackCExport command_result plugin_shutdown(color_ostream &) { return CR_OK; }
