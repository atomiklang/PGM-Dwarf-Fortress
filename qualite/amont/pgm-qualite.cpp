// pgm-qualite — PGM : remplace à l'écran les symboles de qualité du jeu (-nom-, +nom+, *nom*, ≡nom≡, ☼nom☼)
// par une couleur du nom, et colore en rouge les noms d'artefacts. Passe d'affichage après le rendu du jeu.
#include "detection.h"

#include "Core.h"
#include "PluginManager.h"
#include "VTableInterpose.h"
#include <Console.h>
#include "modules/Screen.h"
#include "modules/Translation.h"

#include "df/artifact_record.h"
#include "df/graphic.h"
#include "df/viewscreen_dwarfmodest.h"
#include "df/world.h"

#include <string>
#include <vector>

using namespace DFHack;

DFHACK_PLUGIN("pgm-qualite");
DFHACK_PLUGIN_IS_ENABLED(is_enabled);
REQUIRE_GLOBAL(gps);
REQUIRE_GLOBAL(world);

namespace {

int paires_image = 0;
uint32_t images = 0;
std::vector<std::string> artefacts;   // noms (natif et anglais), CP437

void lire_artefacts() {
    artefacts.clear();
    if (!world) return;
    for (auto *a : world->artifacts.all) {
        if (!a || !a->name.has_name) continue;
        for (bool en : {false, true}) {
            std::string n = Translation::translateName(&a->name, en);
            if (n.size() >= 3) artefacts.push_back(n);
        }
    }
}

// Écriture directe dans le tampon (couche du haut si l'interface l'utilise) : seuls la couleur
// du texte ou le caractère changent ; les textures (fond hachuré, icônes) ne sont pas touchées.
uint8_t *cellule(int x, int y) {
    if (x < 0 || y < 0 || x >= gps->dimx || y >= gps->dimy) return nullptr;
    size_t i = size_t(x) * gps->dimy + y;
    if (gps->top_in_use && gps->screen_top[i * 8]) return &gps->screen_top[i * 8];
    return &gps->screen[i * 8];
}

void colorer(int x, int y, uint8_t couleur) {
    uint8_t *c = cellule(x, y);
    if (!c) return;
    for (int k = 0; k < 3; ++k) c[1 + k] = gps->uccolor[couleur & 15][k];
}

void effacer(int x, int y) {
    uint8_t *c = cellule(x, y);
    if (c) c[0] = ' ';
}

void passe() {
    auto taille = Screen::getWindowSize();
    std::vector<uint8_t> ligne(taille.x);
    paires_image = 0;
    for (int y = 0; y < taille.y; ++y) {
        for (int x = 0; x < taille.x; ++x) ligne[x] = uint8_t(Screen::readTile(x, y).ch);
        for (auto &p : pgm_qualite::detecter(ligne.data(), taille.x)) {
            for (int x = p.debut + 1; x < p.fin; ++x) colorer(x, y, p.couleur);
            effacer(p.debut, y);
            effacer(p.fin, y);
            ++paires_image;
        }
        if (artefacts.empty()) continue;
        std::string s(ligne.begin(), ligne.end());
        for (auto &nom : artefacts)
            for (size_t i = s.find(nom); i != std::string::npos; i = s.find(nom, i + nom.size()))
                for (size_t x = i; x < i + nom.size(); ++x) colorer(int(x), y, 12);   // rouge
    }
}

struct rendu_hook : df::viewscreen_dwarfmodest {
    typedef df::viewscreen_dwarfmodest interpose_base;
    DEFINE_VMETHOD_INTERPOSE(void, render, (uint32_t));
};
IMPLEMENT_VMETHOD_INTERPOSE(rendu_hook, render);
void rendu_hook::interpose_fn_render(uint32_t a) {
    INTERPOSE_NEXT(render)(a);
    if (!is_enabled) return;
    if (++images % 1200 == 1) lire_artefacts();
    passe();
}

command_result commande(color_ostream &out, std::vector<std::string> &p) {
    if (p.size() == 1 && p[0] == "etat") {
        out.print("actif={} paires={} artefacts={}\n", is_enabled ? 1 : 0, paires_image, artefacts.size());
        return CR_OK;
    }
    if (p.empty()) { out.print("pgm-qualite: {}\n", is_enabled ? "on" : "off"); return CR_OK; }
    return CR_WRONG_USAGE;
}

}  // namespace

DFhackCExport command_result plugin_init(color_ostream &, std::vector<PluginCommand> &c) {
    c.emplace_back("pgm-qualite", "Couleur des objets selon leur qualite (PGM).", commande);
    return CR_OK;
}

DFhackCExport command_result plugin_enable(color_ostream &out, bool enable) {
    if (enable == is_enabled) return CR_OK;
    if (enable) {
        if (!INTERPOSE_HOOK(rendu_hook, render).apply()) { out.printerr("pgm-qualite: impossible d'accrocher le rendu\n"); return CR_FAILURE; }
        lire_artefacts();
    } else {
        INTERPOSE_HOOK(rendu_hook, render).remove();
    }
    is_enabled = enable;
    if (gps) ++gps->force_full_display_count;
    return CR_OK;
}

DFhackCExport command_result plugin_onstatechange(color_ostream &, state_change_event e) {
    if (e == SC_WORLD_LOADED) lire_artefacts();
    if (e == SC_WORLD_UNLOADED) artefacts.clear();
    return CR_OK;
}

DFhackCExport command_result plugin_shutdown(color_ostream &out) { return plugin_enable(out, false); }
