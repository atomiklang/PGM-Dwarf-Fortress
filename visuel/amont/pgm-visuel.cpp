// SPDX-License-Identifier: Zlib
// pgm-visuel : tous les effets visuels PGM en natif (remplace pgm-lumiere et la partie dessin de Detailed Weather).
//  * météo : neige au sol à bords doux, pluie et neige qui tombent, ciel couvert, éclairs
//  * lumière : jour/nuit en dégradé, halos chauds (forges, fours, magma), pénombre souterraine
//  * repères : pentes (flèches), aquifères et magma sous les pieds, glace, lave animée, miasme
//  * combat : éclats d'impact ; chantier : alerte d'éboulement (cases en rouge + annonce)
// Principe : tous les dessins sont fabriqués une seule fois à l'activation ; à chaque image, on
// écrit dans les calques du jeu juste après qu'il les a remplis (le jeu les dessine dans le bon
// ordre). Tout l'écran est traité à chaque image, quel que soit le zoom : pas de chargement par morceaux.
#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <map>
#include <random>
#include <string>
#include <unordered_map>
#include <unordered_set>
#include <vector>

#include "raccord-teinte.h"
#include "Core.h"
#include "MemAccess.h"
#include "PluginManager.h"
#include "TileTypes.h"
#include "VTableInterpose.h"
#include "modules/Gui.h"
#include "modules/Maps.h"
#include "modules/MapCache.h"
#include "modules/Items.h"
#include "df/item_toolst.h"
#include "df/itemdef_toolst.h"
#include "df/items_other_id.h"
#include "modules/Materials.h"
#include "df/descriptor_color.h"
#include "df/d_init.h"
#include "df/d_init_flags1.h"
#include "df/material.h"
#include "df/region_map_entry.h"
#include "modules/Textures.h"

#include "df/block_square_event_material_spatterst.h"
#include "df/building.h"
#include "df/building_furnacest.h"
#include "df/building_def.h"
#include "df/building_workshopst.h"
#include "df/flow_info.h"
#include "df/global_objects.h"
#include "df/graphic.h"
#include "df/graphic_viewportst.h"
#include "df/map_block.h"
#include "df/unit.h"
#include "df/unit_action.h"
#include "df/viewport_spatter_flag.h"
#include "df/viewscreen_dwarfmodest.h"
#include "df/weather_type.h"
#include "df/world.h"

using namespace DFHack;

DFHACK_PLUGIN("pgm-visuel");
DFHACK_PLUGIN_IS_ENABLED(is_enabled);
REQUIRE_GLOBAL(gps);
REQUIRE_GLOBAL(window_x);
REQUIRE_GLOBAL(window_y);
REQUIRE_GLOBAL(window_z);
REQUIRE_GLOBAL(world);
REQUIRE_GLOBAL(current_weather);
REQUIRE_GLOBAL(cur_year_tick);
REQUIRE_GLOBAL(pause_state);
REQUIRE_GLOBAL(flows);
REQUIRE_GLOBAL(d_init);

namespace {

constexpr int PX = 32;
constexpr int16_t EAU = 6;              // matériau intégré WATER
constexpr int NEIGE_PLEINE = 60;

// ---------- réglages (commande pgm-visuel <effet> on|off) ----------
std::map<std::string, bool> R = {
    {"neige", true}, {"chute", true}, {"lumiere", true}, {"halos", true}, {"pentes", true},
    {"lave", true}, {"sous-sol", true}, {"glace", true}, {"miasme", true}, {"vagues", false}, {"impacts", true},
    {"eboulement", true}, {"meteo", true}, {"loupiotes", true}, {"brume", true}, {"givre", true}, {"mouille", true}, {"teinte", true}, {"herbe", true}};
bool on(const char *k) { return R[k]; }
int force_meteo = 0;      // 0 = jeu, 1 = pluie, 2 = neige, 3 = orage
int heure_forcee = -1;    // -1 = heure du jeu
bool sol_test = false;
int givre_test = 0;   // banc : force du givre partout dehors (0 = vrai froid)
float mouille = 0; int32_t mouille_tick = -1; int mouille_force = -1;
struct SourceTest { int x, y, z; float R, S; };
std::vector<SourceTest> sources_test;   // banc : sources ajoutées à la main    // motif de neige (banc : la neige injectée fond tout de suite)
uint64_t images = 0;

// ---------- outils de dessin ----------
uint32_t rgba(int r, int g, int b, int a) {
    auto c = [](int v) { return uint32_t(std::clamp(v, 0, 255)); };
    return c(r) | c(g) << 8 | c(b) << 16 | c(a) << 24;
}
float hash2(int x, int y, int s) {
    uint32_t h = uint32_t(x) * 374761393u + uint32_t(y) * 668265263u + uint32_t(s) * 2246822519u;
    h = (h ^ (h >> 13)) * 1274126177u;
    return float((h ^ (h >> 16)) & 0xffff) / 65535.f;
}
float bruit(float x, float y, int s) {
    auto lisse = [](float t) { return t * t * (3 - 2 * t); };
    float acc = 0, amp = 0.6f;
    for (int o = 0; o < 3; ++o) {
        const int per = 4 << o;
        float fx = x * per / PX, fy = y * per / PX;
        int ix = int(std::floor(fx)), iy = int(std::floor(fy));
        float tx = lisse(fx - ix), ty = lisse(fy - iy);
        auto v = [&](int a, int b) { return hash2((a % per + per) % per, (b % per + per) % per, s * 7 + o); };
        float h = (v(ix, iy) * (1 - tx) + v(ix + 1, iy) * tx) * (1 - ty) + (v(ix, iy + 1) * (1 - tx) + v(ix + 1, iy + 1) * tx) * ty;
        acc += (h - 0.5f) * amp; amp *= 0.5f;
    }
    return acc;
}

std::unordered_set<long> nos;            // tous nos texpos (pour savoir ce qu'on peut effacer)
std::vector<TexposHandle> handles;
using Px = std::vector<uint32_t>;
long enr(Px &p) {
    TexposHandle h = Textures::createTile(p, PX, PX, true);
    handles.push_back(h);
    long t = Textures::getTexposByHandle(h);
    nos.insert(t);
    return t;
}
template <class F> long dessin(F f) {
    Px p(PX * PX);
    for (int y = 0; y < PX; ++y) for (int x = 0; x < PX; ++x) p[y * PX + x] = f(x, y);
    return enr(p);
}

// ---------- tous les dessins ----------
constexpr int NV = 5, VAR = 4, IMG = 8;     // neige : niveaux par coin, variantes, images d'animation
constexpr int Q = 6;                         // ombre : niveaux par coin (0..Q)
std::vector<long> t_neige, t_ombre_n, t_ombre_o;
std::array<std::array<long, IMG>, VAR> t_pluie{}, t_flocon{};
std::array<long, 13> t_halo{};
std::array<std::array<long, IMG>, 4> t_ecume{};   // vagues : 4 forces x images d'animation
std::unordered_map<uint32_t, long> t_teinte;   // aplats de couleur (sol selon la pierre, herbe selon le climat)
int force_teinte = 20, force_herbe = 16;      // en %
std::unordered_map<uint64_t, long> t_chaud;   // dégradés (ombre + chaleur + brume), faits à la première demande
// Une tuile = ombre (4 coins 0..6) + chaleur du feu (4 coins 0..3) + brume (4 coins 0..3), tout en dégradé.
long tex_chaude(bool dehors, int a, int b, int c, int d, int wa, int wb, int wc, int wd, int ton = 0,
                int fa = 0, int fb = 0, int fc = 0, int fd = 0) {
    const uint64_t cle = uint64_t(((fa * 8 + fb) * 8 + fc) * 8 + fd) << 32 | uint64_t(ton) << 26 | (dehors ? 1ull << 24 : 0) |
                         uint64_t(((a * 7 + b) * 7 + c) * 7 + d) << 8 | uint64_t(((wa * 4 + wb) * 4 + wc) * 4 + wd);
    auto it = t_chaud.find(cle);
    if (it != t_chaud.end()) return it->second;
    if (t_chaud.size() > 40000) return 0;   // garde-fou mémoire
    const float tt = ton / 3.f;   // 0 nuit .. 1 crépuscule
    const float br = dehors ? 10 + 80 * tt : 8, bg = dehors ? 16 + 24 * tt : 6, bb = dehors ? 44 + 16 * tt : 12, amax = dehors ? 185 : 190;
    const long t = dessin([&](int x, int y) {
        const float fx = (x + .5f) / PX, fy = (y + .5f) / PX;
        auto bil = [&](int p, int q, int r, int u) { return (p * (1 - fx) + q * fx) * (1 - fy) + (r * (1 - fx) + u * fx) * fy; };
        const float ad = amax * bil(a, b, c, d) / 6.f, aw = 80 * bil(wa, wb, wc, wd) / 3.f;
        // brume : grain léger pour qu'elle ne soit pas un aplat
        const float af = 95 * bil(fa, fb, fc, fd) / 6.f * (0.85f + 0.3f * hash2(x, y, 77));
        const float tot = ad + aw + af + 1;
        const float r = (br * ad + 255 * aw + 196 * af) / tot, g = (bg * ad + 140 * aw + 202 * af) / tot, bl = (bb * ad + 40 * aw + 214 * af) / tot;
        return rgba(int(r), int(g), int(bl), int(std::min(235.f, std::max({ad, aw, af}) + .25f * std::min({ad + aw, af}))));
    });
    t_chaud[cle] = t;
    return t;
}
std::array<long, 6> t_soir{};
std::array<long, 24> t_fleche{};   // 0..7 montée, 16..23 descente
std::array<long, 12> t_lave{};
long t_aquifere = 0, t_magma = 0;
std::array<std::array<long, 4>, 4> t_glace{};
std::array<std::array<long, 8>, 4> t_miasme{};
std::array<std::array<long, 8>, 2> t_impact{};
std::array<long, 3> t_danger{};
std::array<std::array<long, 4>, 4> t_givre{};   // [force 1..3][variante]

void dessiner_tout() {
    // neige au sol
    t_neige.assign(NV * NV * NV * NV * VAR, 0);
    for (int k = 0; k < NV * NV * NV * NV * VAR; ++k) {
        const int v = k % VAR, c3 = (k / VAR) % NV, c2 = (k / VAR / NV) % NV, c1 = (k / VAR / NV / NV) % NV, c0 = k / VAR / NV / NV / NV;
        if (c0 + c1 + c2 + c3 == 0) continue;
        t_neige[k] = dessin([&](int x, int y) {
            const float u = (x + .5f) / PX, w = (y + .5f) / PX;
            const float c = ((c0 * (1 - u) + c1 * u) * (1 - w) + (c2 * (1 - u) + c3 * u) * w) / (NV - 1);
            const float n = bruit(x, y, v);
            float a = std::clamp((c + n * 0.55f - 0.42f) / 0.12f, 0.f, 1.f);
            if (c >= 0.999f) a = 1;
            const float l = std::clamp(0.88f + (bruit(x + 1, y + 1, v) - n) * 6.f + n * 0.15f, 0.72f, 1.f);
            return rgba(int(196 + 59 * l * l), int(207 + 48 * l * l), int(224 + 31 * l), int(a * 235));
        });
    }
    // écume des vagues (notre version de Flowing Waves) : nappes blanches qui frémissent, plus denses quand la vague est forte
    for (int lv = 0; lv < 4; ++lv) for (int f = 0; f < IMG; ++f)
        t_ecume[lv][f] = dessin([&](int x, int y) {
            const float n = bruit(x + f * 1.7f, y + f * 0.9f, 11 + lv);
            const float m = bruit(x * 2.f + f * 3.1f, y * 2.f, 23);
            const float seuil = 0.62f - lv * 0.1f;
            const float a = std::clamp((n * 0.75f + m * 0.35f - seuil) / 0.16f, 0.f, 1.f);
            const float l = std::clamp(0.9f + (m - 0.5f) * 0.3f, 0.75f, 1.f);
            return rgba(int(225 * l + 30), int(235 * l + 20), 255, int(a * (110 + lv * 35)));
        });
    // pluie et flocons (raccord vertical : même dessin sur toute une colonne)
    for (int v = 0; v < VAR; ++v) for (int f = 0; f < IMG; ++f) {
        Px p(PX * PX, 0);
        for (int d = 0; d < 3; ++d) {
            const int x0 = int(hash2(v, d, 11) * (PX - 2)) + 1, y0 = int(hash2(v, d, 12) * PX) + f * (PX / IMG);
            for (int t = 0; t < 7; ++t) { const int y = (y0 + t) % PX, x = (x0 + (y0 + t) / 12) % PX; p[y * PX + x] = rgba(170, 195, 230, 40 + t * 22); }
        }
        t_pluie[v][f] = enr(p);
        std::fill(p.begin(), p.end(), 0);
        for (int d = 0; d < 4; ++d) {
            const float ph = hash2(v, d, 21) * 6.283f;
            const int y = (int(hash2(v, d, 22) * PX) + f * 4) % PX;
            const int x = (int(hash2(v, d, 23) * (PX - 4)) + 2 + int(std::lround(1.5 * std::sin(ph + f * 0.785)))) % PX;
            const int ta = d % 2 ? 2 : 1;
            for (int dy = 0; dy <= ta; ++dy) for (int dx = 0; dx <= ta; ++dx)
                p[((y + dy) % PX) * PX + (x + dx) % PX] = rgba(250, 252, 255, ta == 2 && dx != 1 && dy != 1 ? 90 : 220);
        }
        t_flocon[v][f] = enr(p);
    }
    // ombre en dégradé (nuit dehors 'n', pénombre dessous 'o'), coins 0..Q
    auto grad = [&](int r, int g, int b, int amax, std::vector<long> &out) {
        out.assign((Q + 1) * (Q + 1) * (Q + 1) * (Q + 1), 0);
        for (int k = 1; k < int(out.size()); ++k) {
            const int d = k % (Q + 1), c = k / (Q + 1) % (Q + 1), bb = k / (Q + 1) / (Q + 1) % (Q + 1), a = k / (Q + 1) / (Q + 1) / (Q + 1);
            out[k] = dessin([&](int x, int y) {
                const float fx = (x + .5f) / PX, fy = (y + .5f) / PX;
                const float v = ((a * (1 - fx) + bb * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy) / Q;
                return rgba(r, g, b, int(amax * v + 0.5f));
            });
        }
    };
    grad(10, 16, 44, 185, t_ombre_n);
    grad(8, 6, 12, 190, t_ombre_o);
    for (int n = 1; n <= 12; ++n) { const int a = 70 * n / 12; t_halo[n] = dessin([&](int, int) { return rgba(255, 150, 50, a); }); }
    for (int n = 1; n <= 5; ++n) { const int a = 90 * n / 12; t_soir[n] = dessin([&](int, int) { return rgba(120, 60, 20, a); }); }
    // pentes en fondu : la case s'éclaire doucement côté haut et s'assombrit côté bas (relief), avec une
    // petite flèche aux bords flous ; descente (haut de pente) : voile bleuté qui file vers le bas
    for (int dir : {0, 1, 2, 3, 4, 5, 6, 7, 16, 17, 18, 19, 20, 21, 22, 23}) {
        const bool desc = dir >= 16;
        const float ang = (dir % 8) * 3.14159265f / 4, ca = std::cos(ang), sa = std::sin(ang);
        t_fleche[dir] = dessin([&](int px, int py) {
            const float x = (px - PX / 2 + .5f) / (PX / 2), y = (py - PX / 2 + .5f) / (PX / 2);   // -1..1
            const float u = x * ca + y * sa, v = -x * sa + y * ca;                                 // u : vers le haut de la pente
            const float bord = std::clamp((1.f - std::max(std::fabs(x), std::fabs(y))) * 3.f, 0.f, 1.f);   // fondu sur les bords
            // flèche douce : triangle pointant vers +u, alpha selon la distance au bord du triangle
            const float tu = (u + .15f) / .55f, larg = (1 - tu) * .42f;
            const float dedans = std::min({tu, 1 - tu, larg - std::fabs(v)});
            const float fl = std::clamp(dedans * 6.f + .3f, 0.f, 1.f) * (tu > 0 && tu < 1 ? 1.f : 0.f);
            float r, g, b, a;
            if (!desc) {
                const float h = std::max(0.f, u), o = std::max(0.f, -u);
                r = 255; g = 240; b = 200; a = 46 * h * h * bord;                         // lumière côté haut
                if (o > h) { r = 20; g = 16; b = 12; a = 40 * o * o * bord; }           // ombre côté bas
                if (fl > 0) { const float k = fl * 120; r = (r * a + 255 * k) / (a + k + 1); g = (g * a + 236 * k) / (a + k + 1); b = (b * a + 170 * k) / (a + k + 1); a = std::max(a, k); }
            } else {
                const float d = std::max(0.f, -u);
                r = 150; g = 200; b = 255; a = 50 * d * bord;
                if (fl > 0) { const float k = fl * 110; r = (r * a + 175 * k) / (a + k + 1); g = (g * a + 215 * k) / (a + k + 1); b = (b * a + 255 * k) / (a + k + 1); a = std::max(a, k); }
            }
            return rgba(int(r), int(g), int(b), int(a));
        });
    }
    // lave (12 images)
    for (int i = 0; i < 12; ++i) {
        const float t = i / 12.f * 6.2832f;
        t_lave[i] = dessin([&](int px, int py) {
            const float u = px / float(PX) * 6.2832f, v = py / float(PX) * 6.2832f;
            const float n = std::sin(u * 2 + t) * std::cos(v * 2 - t) + .6f * std::sin((u + v) * 3 - t * 2) + .4f * std::cos(u * 5 - v * 3 + t);
            if (n > 1.0f) return rgba(255, 240, 150, 215);
            if (n > .45f) return rgba(255, 170, 40, 140);
            if (n < -1.0f) return rgba(60, 14, 6, 150);
            return rgba(230, 80, 20, 50);
        });
    }
    // aquifère (gouttes bleues) / magma dessous (braises)
    const int pts[4][2] = {{6, 7}, {24, 10}, {14, 22}, {27, 26}};
    t_aquifere = dessin([&](int px, int py) {
        for (auto &p : pts) { const float dx = px - p[0], dy = py - p[1];
            if (dx * dx + (dy - 1) * (dy - 1) * .8f < 7 || (dy < 0 && dy > -5 && std::fabs(dx) <= (dy + 5) / 2.5f)) return rgba(90, 170, 255, 200); }
        return 0u;
    });
    t_magma = dessin([&](int px, int py) {
        for (auto &p : pts) { const int dx = px - p[0], dy = py - p[1]; if (dx * dx + dy * dy < 5) return rgba(255, 120, 30, 210); }
        return 0u;
    });
    // glace : reflet en biais, fissures, éclat qui change de place (4 variantes x 4 images)
    const float fis[4][4] = {{3, 5, 18, 14}, {18, 14, 29, 9}, {18, 14, 22, 28}, {8, 24, 22, 28}};
    const int ex[4] = {7, 25, 13, 27}, ey[4] = {9, 20, 26, 4};
    for (int var = 0; var < 4; ++var) for (int img = 0; img < 4; ++img)
        t_glace[var][img] = dessin([&](int qx, int qy) {
            const int px = var % 2 ? PX - 1 - qx : qx, py = var >= 2 ? PX - 1 - qy : qy;
            uint32_t c = 0;
            const int re = (px - py + 40) % 32;
            if (re > 6 && re < 11) c = rgba(230, 245, 255, 110);
            for (auto &f : fis) {
                const float L2 = (f[2] - f[0]) * (f[2] - f[0]) + (f[3] - f[1]) * (f[3] - f[1]);
                const float t = ((px - f[0]) * (f[2] - f[0]) + (py - f[1]) * (f[3] - f[1])) / L2;
                if (t >= 0 && t <= 1) { const float dx = f[0] + t * (f[2] - f[0]) - px, dy = f[1] + t * (f[3] - f[1]) - py;
                    if (dx * dx + dy * dy < .8f) c = rgba(245, 252, 255, 200); }
            }
            if ((px == ex[img] || py == ey[img]) && std::abs(px - ex[img]) + std::abs(py - ey[img]) < 4) c = rgba(255, 255, 255, 240);
            return c;
        });
    // miasme : nappes violacées (4 densités x 8 images), bords fondus
    for (int niv = 0; niv < 4; ++niv) for (int img = 0; img < 8; ++img) {
        const int amax = 45 + 30 * niv; const float t = img / 8.f * 6.2832f;
        t_miasme[niv][img] = dessin([&](int px, int py) {
            const float u = px / float(PX) * 6.2832f, v = py / float(PX) * 6.2832f;
            const float n = .5f + .25f * std::sin(u + t) + .25f * std::sin(v * 2 + std::sin(u + t) * 1.5f - t);
            const float bord = std::pow(std::sin(3.14159f * (px + .5f) / PX) * std::sin(3.14159f * (py + .5f) / PX), .6f);
            return rgba(150, 92, 175, int(amax * n * bord + .5f));
        });
    }
    // impacts : éclat (anneau rouge, cœur clair) et giclée (8 images)
    for (int g = 0; g < 2; ++g) for (int img = 0; img < 8; ++img) {
        const float t = img / 7.f, ray = (g ? 5 : 6) + t * (g ? 6 : 10);
        t_impact[g][img] = dessin([&](int px, int py) {
            const float x = px - PX / 2 + .5f, y = py - PX / 2 + .5f, r = std::sqrt(x * x + y * y);
            if (g) { const float rr = .5f + .5f * std::sin(std::atan2(y, x) * 5 + img);
                return (r < ray && rr > .75f && r > ray - 5) ? rgba(160, 20, 20, int(190 * (1 - t))) : 0u; }
            const float a = std::max(0.f, 1 - std::fabs(r - ray) / 3.5f) * (1 - t), coeur = std::max(0.f, 1 - r / (7 * (1 - t) + 1)) * (1 - t);
            if (coeur > .05f) return rgba(255, 245, 200, int(230 * coeur));
            if (a > .05f) return rgba(235, 60, 40, int(220 * a));
            return 0u;
        });
    }
    // givre : voile bleu-blanc granuleux + petits cristaux qui accrochent la lumière (3 forces x 4 variantes)
    for (int niv = 1; niv <= 3; ++niv) for (int v = 0; v < 4; ++v)
        t_givre[niv][v] = dessin([&](int x, int y) {
            const float n = bruit(x, y, 40 + v);
            if (hash2(x, y, 50 + v) > 1.f - .025f * niv) return rgba(250, 253, 255, 200);          // cristal
            const float a = std::clamp((18 + 22 * niv) * (0.7f + n * 1.4f), 0.f, 120.f);
            return rgba(214, 230, 248, int(a));
        });
    // danger d'éboulement : rayures rouges clignotantes
    for (int img = 0; img < 3; ++img) {
        const int a = 90 + img * 30;
        t_danger[img] = dessin([&](int px, int py) {
            if (px < 2 || py < 2 || px >= PX - 2 || py >= PX - 2) return rgba(255, 40, 30, 230);
            return ((px + py) / 4) % 2 == 0 ? rgba(220, 30, 20, a) : rgba(120, 10, 10, a / 3);
        });
    }
}

void liberer() {
    for (auto h : handles) Textures::deleteHandle(h);
    handles.clear(); nos.clear(); t_chaud.clear(); t_teinte.clear(); t_neige.clear(); t_ombre_n.clear(); t_ombre_o.clear();
}

long tex_teinte(uint16_t c, int force, unsigned bords) {
    const uint32_t cle = (uint32_t(c) << 12) | (uint32_t(force) << 4) | bords;
    auto it = t_teinte.find(cle);
    if (it != t_teinte.end()) return it->second;
    const int r = ((c - 1) >> 8 & 15) * 17, g = ((c - 1) >> 4 & 15) * 17, b = ((c - 1) & 15) * 17;
    const int a = force * 255 / 100;
    if (t_teinte.size() >= 4096) return 0;
    const long t = dessin([&](int x, int y) {
        const float alpha = a * (0.9f + 0.2f * hash2(x, y, 61));
        return rgba(r, g, b, int(alpha * pgm_visuel::opacite_raccord(bords, x, y, PX)));
    });
    t_teinte[cle] = t;
    return t;
}
uint16_t code_couleur(float r, float g, float b) {   // 0..1 -> 4-4-4 (+1)
    auto q = [](float v) { return std::clamp(int(v * 15 + .5f), 0, 15); };
    return uint16_t((q(r) << 8 | q(g) << 4 | q(b)) + 1);
}
// herbe selon le climat de la région : sec et chaud = jaune paille ; chaud et humide = vert profond ; froid = vert bleuté
uint16_t couleur_herbe(const df::region_map_entry *re) {
    if (!re) return 0;
    const float c = (re->temperature - 10000) * 5.f / 9.f, pluie = re->rainfall / 100.f;
    float r = .45f, g = .55f, b = .30f;                                   // tempéré : neutre (presque rien)
    if (c > 18) { const float t = std::clamp((c - 18) / 12, 0.f, 1.f);
        r += t * ((1 - pluie) * .45f - pluie * .25f); g += t * ((1 - pluie) * .2f - pluie * .05f); b += t * (pluie * .05f - .1f); }
    else if (c < 6) { const float t = std::clamp((6 - c) / 12, 0.f, 1.f); r += t * .02f; g -= t * .02f; b += t * .07f; }   // froid : à peine plus terne
    if (std::fabs(r - .45f) + std::fabs(g - .55f) + std::fabs(b - .30f) < .08f) return 0;
    return code_couleur(std::clamp(r, 0.f, 1.f), std::clamp(g, 0.f, 1.f), std::clamp(b, 0.f, 1.f));
}

// ---------- lecture de la carte ----------
bool liquide_magma(const df::tile_designation &d) { return d.bits.flow_size > 0 && d.bits.liquid_type == df::tile_liquid::Magma; }
df::tiletype_shape forme(int x, int y, int z) {
    df::tiletype *tt = Maps::getTileType(x, y, z);
    return tt ? tileShape(*tt) : df::tiletype_shape::NONE;
}

struct Vue {
    int x0 = 0, y0 = 0, z = -1, w = 0, h = 0;
    uint32_t quand = 0;
    std::vector<uint8_t> neige, dehors, cache, lave, glace, sous, givre, eau, ecume;   // ecume : vagues et écume de mer (densité 0..100)
    std::vector<uint16_t> teinte;   // couleur RGB 4-4-4 + 1 (0 = aucune) : pierre/terre du sol ou herbe selon le climat   // sous : 1 aquifère, 2 magma
    std::vector<int8_t> pente;                                      // -1 aucune
    std::vector<float> halo, chaud;   // lumière (0..1) ; part chaude (feu, magma)
    int meteo = 0; float couvert = 0; bool orage = false;
} V;

const std::unordered_set<int> CHAUD_F = {int(df::furnace_type::WoodFurnace), int(df::furnace_type::Smelter), int(df::furnace_type::GlassFurnace),
    int(df::furnace_type::Kiln), int(df::furnace_type::MagmaSmelter), int(df::furnace_type::MagmaGlassFurnace), int(df::furnace_type::MagmaKiln)};
const std::unordered_set<int> CHAUD_W = {int(df::workshop_type::MetalsmithsForge), int(df::workshop_type::MagmaForge)};

void lire_vue(df::graphic_viewportst *vp, uint32_t now) {
    const int x0 = *window_x, y0 = *window_y, z = *window_z, w = vp->dim_x, h = vp->dim_y;
    if (V.z == z && V.x0 == x0 && V.y0 == y0 && V.w == w && V.h == h && now - V.quand < 500) return;
    V.x0 = x0; V.y0 = y0; V.z = z; V.w = w; V.h = h; V.quand = now;
    const size_t n = size_t(w) * h;
    V.neige.assign(n, 0); V.dehors.assign(n, 0); V.cache.assign(n, 0); V.lave.assign(n, 0);
    V.glace.assign(n, 0); V.sous.assign(n, 0); V.givre.assign(n, 0); V.eau.assign(n, 0); V.ecume.assign(n, 0); V.teinte.assign(n, 0); V.pente.assign(n, -1); V.halo.assign(n, 0); V.chaud.assign(n, 0);
    // météo : pluie/neige sur les 25 cellules autour de la carte
    int cellules = 0; const df::weather_type wt = (*current_weather)[2][2];
    for (int i = 0; i < 5; ++i) for (int j = 0; j < 5; ++j) { auto t = (*current_weather)[i][j]; cellules += t == df::weather_type::Rain || t == df::weather_type::Snow; }
    V.meteo = force_meteo == 3 ? 1 : force_meteo ? force_meteo : wt == df::weather_type::Rain ? 1 : wt == df::weather_type::Snow ? 2 : 0;
    V.couvert = force_meteo == 3 ? 1.f : force_meteo ? .7f : std::min(1.f, cellules / 25.f * .7f + (cellules >= 10 ? .2f : 0));
    {
        const int32_t t = *cur_year_tick;
        if (mouille_tick >= 0 && t > mouille_tick) {
            const float dt = std::min(1200, t - mouille_tick) / 1200.f;   // en jours
            if (V.meteo == 1) mouille = std::min(1.f, mouille + dt * (V.couvert > .6f ? 1.5f : .8f));
            else mouille = std::max(0.f, mouille - dt * .5f);
        }
        mouille_tick = t;
    }
    V.orage = force_meteo == 3 || (!force_meteo && cellules >= 15 && wt == df::weather_type::Rain);
    // cases
    MapExtras::MapCache mc;
    std::unordered_map<int32_t, uint16_t> couleur_mat;   // matériau -> couleur
    for (int by = y0 >> 4; by <= (y0 + h - 1) >> 4; ++by)
    for (int bx = x0 >> 4; bx <= (x0 + w - 1) >> 4; ++bx) {
        df::map_block *b = Maps::getBlock(bx, by, z);
        if (!b) continue;
        std::array<std::array<int, 16>, 16> q{};
        for (auto *e : b->block_events) {
            auto *s = virtual_cast<df::block_square_event_material_spatterst>(e);
            if (s && s->mat_type == EAU && s->mat_state == df::matter_state::Powder)
                for (int i = 0; i < 16; ++i) for (int j = 0; j < 16; ++j) q[i][j] += s->amount[i][j];
        }
        df::map_block *dessous = Maps::getBlock(bx, by, z - 1);
        for (int i = 0; i < 16; ++i) for (int j = 0; j < 16; ++j) {
            const int mx = bx * 16 + i, my = by * 16 + j, x = mx - x0, y = my - y0;
            if (x < 0 || y < 0 || x >= w || y >= h) continue;
            const size_t k = size_t(x) * h + y;
            const auto d = b->designation[i][j];
            V.cache[k] = d.bits.hidden;
            V.dehors[k] = !d.bits.subterranean;
            if (d.bits.hidden) continue;
            int a = q[i][j];
            if (sol_test && d.bits.outside) a = int(std::max(0.0, std::sin(mx * .13) + std::cos(my * .17) + std::sin((mx + my) * .05)) * 45);
            const df::tiletype tt = b->tiletype[i][j];
            const auto mat = tileMaterial(tt);
            const auto sh = tileShape(tt);
            // Le rendu natif de la canopée gère sa propre neige. Le tapis
            // opaque de neige au sol recouvrirait les cases des branches.
            V.neige[k] = mat == df::tiletype_material::TREE ? 0 : uint8_t(std::min(a, 255));
            if (liquide_magma(d)) {
                const auto o = b->occupancy[i][j];
                V.lave[k] = !(o.bits.building != df::tile_building_occ::None || o.bits.item || o.bits.unit);
            }
            if (tileMaterial(tt) == df::tiletype_material::FROZEN_LIQUID) V.glace[k] = 1;
            V.eau[k] = d.bits.flow_size > 0;
            // teinte : sol, escalier ou rampe en pierre/terre naturelle -> couleur de sa matière ; herbe -> climat
            {
                const auto sb = tileShapeBasic(sh);
                const bool forme_ok = sb == df::tiletype_shape_basic::Floor || sb == df::tiletype_shape_basic::Stair || sb == df::tiletype_shape_basic::Ramp;
                if (forme_ok && !d.bits.flow_size && on("teinte") && (mat == df::tiletype_material::STONE || mat == df::tiletype_material::MINERAL ||
                                 mat == df::tiletype_material::SOIL || mat == df::tiletype_material::LAVA_STONE)) {
                    const t_matpair mp = mc.staticMaterialAt(df::coord(mx, my, z));
                    const int32_t cm = int32_t(mp.mat_type) << 20 ^ mp.mat_index;
                    auto it = couleur_mat.find(cm);
                    if (it == couleur_mat.end()) {
                        uint16_t code = 0;
                        MaterialInfo mi(mp);
                        if (mi.material) {
                            const int ci = mi.material->state_color[int(df::matter_state::Solid)];
                            auto &cols = world->raws.descriptors.colors;
                            if (ci >= 0 && ci < int(cols.size()) && cols[ci]) code = code_couleur(cols[ci]->red, cols[ci]->green, cols[ci]->blue);
                        }
                        it = couleur_mat.emplace(cm, code).first;
                    }
                    V.teinte[k] = it->second;
                } else if (forme_ok && on("herbe") && d.bits.outside && (mat == df::tiletype_material::GRASS_LIGHT || mat == df::tiletype_material::GRASS_DARK ||
                                                       mat == df::tiletype_material::GRASS_DRY)) {
                    V.teinte[k] = 0x8000 | couleur_herbe(Maps::getRegionBiome(Maps::getBlockTileBiomeRgn(b, df::coord2d(mx, my))));
                    if (V.teinte[k] == 0x8000) V.teinte[k] = 0;
                }
            }
            // givre : sol nu dehors, sous le point de gel (10000 = 0 °C, 9 unités = 5 °C)
            if (d.bits.outside && !d.bits.flow_size && (tileShapeBasic(sh) == df::tiletype_shape_basic::Floor || sh == df::tiletype_shape::RAMP)) {
                const float c = (int(b->temperature_1[i][j]) - 10000) * 5.f / 9.f;
                if (c <= 0) V.givre[k] = uint8_t(std::clamp(int(1 - c / 4), 1, 3));
                if (givre_test) V.givre[k] = uint8_t(std::clamp(givre_test, 1, 3));
            }
            if (!V.lave[k]) {
                if (d.bits.water_table && sh == df::tiletype_shape::WALL) V.sous[k] = 1;
                else if (dessous && liquide_magma(dessous->designation[i][j])) V.sous[k] = 2;
            }
            // pentes : flèche vers la montée (murs voisins), descente sur le haut de pente
            auto mouille = [&](int ax, int ay, int az) { auto *dd = Maps::getTileDesignation(ax, ay, az); return dd && dd->bits.flow_size > 0; };
            bool berge = false;
            if (sh == df::tiletype_shape::RAMP || sh == df::tiletype_shape::RAMP_TOP) {
                const int zz = sh == df::tiletype_shape::RAMP ? z : z - 1;
                for (int ox = -1; ox <= 1 && !berge; ++ox) for (int oy = -1; oy <= 1 && !berge; ++oy) berge = mouille(mx + ox, my + oy, zz);
            }
            if (!berge && (sh == df::tiletype_shape::RAMP || sh == df::tiletype_shape::RAMP_TOP)) {
                const int zz = sh == df::tiletype_shape::RAMP ? z : z - 1;
                int sx = 0, sy = 0;
                for (int ox = -1; ox <= 1; ++ox) for (int oy = -1; oy <= 1; ++oy)
                    if ((ox || oy) && forme(mx + ox, my + oy, zz) == df::tiletype_shape::WALL) { sx += ox; sy += oy; }
                if (sx || sy) {
                    const int dir = int(std::lround(std::atan2(float(sy), float(sx)) / (3.14159265f / 4)));
                    V.pente[k] = int8_t(sh == df::tiletype_shape::RAMP ? ((dir % 8) + 8) % 8 : 16 + (((dir + 4) % 8) + 8) % 8);
                }
            }
        }
    }
    // sources de lumière : même dessin que les loupiotes (cercle doux, sans bord), rayon et force selon la source
    auto lumiere = [&](int cx, int cy, float RA, float S, bool feu = true) {
        const int r = int(std::ceil(RA));
        for (int dx = -r; dx <= r; ++dx) for (int dy = -r; dy <= r; ++dy) {
            const int x = cx - x0 + dx, y = cy - y0 + dy;
            if (x < 0 || y < 0 || x >= w || y >= h) continue;
            const float q = float(dx * dx + dy * dy) / (RA * RA);
            if (q >= 1) continue;
            float &v = V.halo[size_t(x) * h + y];
            const float l = S * (1 - q) * (1 - q);
            v = 1 - (1 - v) * (1 - l);          // plusieurs sources s'additionnent en douceur
            if (feu) { float &c = V.chaud[size_t(x) * h + y]; c = 1 - (1 - c) * (1 - l); }
        }
    };
    for (auto *b : world->buildings.all) {
        if (!b || b->z != z || b->x2 < x0 - 9 || b->x1 > x0 + w + 9 || b->y2 < y0 - 9 || b->y1 > y0 + h + 9) continue;
        if (b->getBuildStage() < b->getMaxBuildStage()) continue;   // chantier pas fini : pas encore de feu
        float RA = 0, S = 0;
        std::string code;
        if (auto *f = virtual_cast<df::building_furnacest>(b)) {
            switch (f->type) {
                case df::furnace_type::WoodFurnace: RA = 4.5f; S = .55f; break;
                case df::furnace_type::Smelter: case df::furnace_type::Kiln: case df::furnace_type::GlassFurnace: RA = 5.5f; S = .7f; break;
                case df::furnace_type::MagmaSmelter: case df::furnace_type::MagmaKiln: case df::furnace_type::MagmaGlassFurnace: RA = 7.5f; S = .85f; break;
                case df::furnace_type::Custom: if (auto *d = df::building_def::find(f->custom_type)) code = d->code; break;
                default: break;
            }
        } else if (auto *ws = virtual_cast<df::building_workshopst>(b)) {
            if (ws->type == df::workshop_type::MetalsmithsForge) { RA = 5.5f; S = .7f; }
            else if (ws->type == df::workshop_type::MagmaForge) { RA = 7.5f; S = .85f; }
            else if (ws->type == df::workshop_type::Custom) if (auto *d = df::building_def::find(ws->custom_type)) code = d->code;
        }
        if (code == "BLAST_FURNACE_FFF") { RA = 7.5f; S = .85f; }
        else if (code.find("CAMPFIRE") != std::string::npos) { RA = 6.f; S = .75f; }
        else if (code.find("FORGE") != std::string::npos || code.find("FURNACE") != std::string::npos) { RA = 5.5f; S = .7f; }
        if (S > 0) lumiere((b->x1 + b->x2) / 2, (b->y1 + b->y2) / 2, RA, S);
    }
    for (auto &t : sources_test) if (t.z == z) lumiere(t.x, t.y, t.R, t.S);
    // torches sur pied (Decoration Emporium : 1 bois + 1 pierre) posées au sol ou installées
    for (auto *it : world->items.other[df::items_other_id::TOOL]) {
        auto *tool = virtual_cast<df::item_toolst>(it);
        if (!tool || !tool->subtype) continue;
        const bool lanterne = tool->subtype->id == "ITEM_TOOL_LANTERNE_PGM";
        if (!lanterne && tool->subtype->id.find("TORCH") == std::string::npos) continue;
        if (!(it->flags.bits.on_ground || it->flags.bits.in_building)) continue;
        const df::coord pos = Items::getPosition(it);
        if (pos.z == z && pos.x >= x0 - 7 && pos.x <= x0 + w + 7 && pos.y >= y0 - 7 && pos.y <= y0 + h + 7) lumiere(pos.x, pos.y, lanterne ? 5.f : 6.f, lanterne ? .7f : .75f);
    }
    // magma et feu : le magma éclaire fort (échantillon une case sur deux), le feu un peu moins
    for (int x = 0; x < w; x += 2) for (int y = 0; y < h; y += 2) {
        auto *d = Maps::getTileDesignation(x0 + x, y0 + y, z);
        if (d && !d->bits.hidden && d->bits.flow_size > 2 && d->bits.liquid_type == df::tile_liquid::Magma) lumiere(x0 + x, y0 + y, 6.f, .7f);
    }
    for (auto *fl : *flows)   // vagues et écume de mer : on note la densité, dessinée plus tard
        if (fl && fl->density > 0 && fl->pos.z == z && (fl->type == df::flow_type::OceanWave || fl->type == df::flow_type::SeaFoam)) {
            const int x = fl->pos.x - x0, y = fl->pos.y - y0;
            if (x >= 0 && y >= 0 && x < w && y < h) { auto &e = V.ecume[size_t(x) * h + y]; e = uint8_t(std::max<int>(e, std::min<int>(100, fl->density))); }
        }
    for (auto *fl : *flows)
        if (fl && fl->density > 0 && fl->pos.z == z && (fl->type == df::flow_type::Fire || fl->type == df::flow_type::Dragonfire))
            lumiere(fl->pos.x, fl->pos.y, 5.f, std::min(.85f, .4f + fl->density / 200.f));
}

// ---------- éclairs ----------
uint32_t eclair_debut = 0, eclair_prochain = 0;
std::mt19937 alea{12345};
bool eclair(uint32_t now) {
    if (!V.orage) { eclair_prochain = 0; return false; }
    if (!eclair_prochain) eclair_prochain = now + 4000 + alea() % 16000;
    if (now >= eclair_prochain) { eclair_debut = now; eclair_prochain = now + 12000 + alea() % 28000; }
    if (!eclair_debut) return false;
    const uint32_t age = now - eclair_debut;
    return age < 90 || (age > 170 && age < 260);
}

// ---------- moment de la journée ----------
// Heure et saison : le jour dure 1200 ticks ; lever et coucher du soleil changent avec la saison.
// nuit : force du voile (0 jour .. 1 nuit noire) ; soir : lumière dorée/violette de l'aube et du crépuscule.
void moment(float &nuit, float &soir) {
    const float h = heure_forcee >= 0 ? float(heure_forcee) : (*cur_year_tick % 1200) / 1200.f * 24;
    const int saison = std::clamp(int(*cur_year_tick / 100800), 0, 3);           // printemps, été, automne, hiver
    const float lever[4] = {6.f, 4.5f, 6.5f, 8.f}, coucher[4] = {18.5f, 20.5f, 18.f, 16.5f};
    const float L = lever[saison], C = coucher[saison];
    auto lisse = [](float a, float b, float x) { const float t = std::clamp((x - a) / (b - a), 0.f, 1.f); return t * t * (3 - 2 * t); };
    if (h < L - 1.5f || h > C + 2.5f) nuit = 1;
    else if (h < L + .5f) nuit = 1 - lisse(L - 1.5f, L + .5f, h);           // aube : le voile se lève
    else if (h < C - .5f) nuit = 0;
    else nuit = lisse(C - .5f, C + 2.5f, h);                                  // crépuscule : il tombe doucement
    soir = std::max(std::max(0.f, 1 - std::fabs(h - L) / 1.5f), std::max(0.f, 1 - std::fabs(h - C) / 1.8f));
}

// ---------- impacts de combat ----------
struct Impact { int x, y, z, gx, gy; uint32_t debut; };
std::vector<Impact> impacts;
std::unordered_map<int32_t, int32_t> timers;   // id d'action -> timer1 précédent
void suivre_attaques(uint32_t now) {
    std::unordered_map<int32_t, int32_t> vus;
    for (auto *u : world->units.active) {
        if (!u || u->pos.z != *window_z) continue;
        for (auto *a : u->actions) {
            if (!a || a->type != df::unit_action_type::Attack) continue;
            const int32_t t1 = a->data.attack.timer1;
            auto it = timers.find(a->id);
            if (it != timers.end() && it->second > 0 && t1 <= 0)
                if (auto *c = df::unit::find(a->data.attack.target_unit_id))
                    impacts.push_back({c->pos.x, c->pos.y, c->pos.z, (c->pos.x > u->pos.x) - (c->pos.x < u->pos.x),
                                       (c->pos.y > u->pos.y) - (c->pos.y < u->pos.y), now});
            vus[a->id] = t1;
        }
    }
    timers.swap(vus);
}

// ---------- alerte d'éboulement ----------
// On simule les creusements désignés, puis on cherche les blocs pleins qui ne seraient plus reliés
// au bord de la carte ni au fond. Liens : côte à côte entre cases pleines ; vers le haut seulement
// depuis un mur, une rampe, un escalier montant ou une fortification.
std::unordered_set<int64_t> danger;
uint64_t eb_signature = 0, eb_annonce = 0;
uint32_t eb_quand = 0;
int64_t cle(int x, int y, int z) { return (int64_t(z) * 4096 + y) * 4096 + x; }
bool vide_eb(df::tiletype_shape s) {
    using S = df::tiletype_shape;
    return s == S::EMPTY || s == S::RAMP_TOP || s == S::NONE || s == S::ENDLESS_PIT || s == S::BROOK_TOP || s == S::BRANCH || s == S::TWIG || s == S::TRUNK_BRANCH;
}
bool monte_eb(df::tiletype_shape s) {
    using S = df::tiletype_shape;
    return s == S::WALL || s == S::FORTIFICATION || s == S::RAMP || s == S::STAIR_UP || s == S::STAIR_UPDOWN;
}
void suivre_eboulement(uint32_t now) {
    if (now - eb_quand < 1500) return;
    eb_quand = now;
    std::unordered_map<int64_t, df::tiletype_shape> ch;
    uint64_t sig = 1469598103934665603ull;
    using S = df::tiletype_shape; using D = df::tile_dig_designation;
    for (auto *b : world->map.map_blocks) {
        if (!b || !b->flags.bits.designated) continue;
        for (int i = 0; i < 16; ++i) for (int j = 0; j < 16; ++j) {
            const auto d = b->designation[i][j].bits.dig;
            if (d == D::No) continue;
            const int x = b->map_pos.x + i, y = b->map_pos.y + j, z = b->map_pos.z;
            if (d == D::Channel) ch[cle(x, y, z)] = S::EMPTY;
            else if (d == D::Ramp) { ch[cle(x, y, z)] = S::RAMP; ch[cle(x, y, z + 1)] = S::EMPTY; }
            else if (d == D::Default || d == D::DownStair) ch[cle(x, y, z)] = S::FLOOR;
            else if (d == D::UpStair) ch[cle(x, y, z)] = S::STAIR_UP;
            else if (d == D::UpDownStair) ch[cle(x, y, z)] = S::STAIR_UPDOWN;
            sig = (sig ^ uint64_t(cle(x, y, z) * 8 + int(d))) * 1099511628211ull;
        }
    }
    if (sig == eb_signature) return;
    eb_signature = sig;
    danger.clear();
    if (ch.empty()) return;
    const int W = world->map.x_count, H = world->map.y_count;
    auto f = [&](int x, int y, int z) {
        auto it = ch.find(cle(x, y, z));
        if (it != ch.end()) return it->second;
        df::tiletype *tt = Maps::getTileType(x, y, z);
        if (!tt) return S::EMPTY;
        const auto m = tileMaterial(*tt);
        if (m == df::tiletype_material::TREE || m == df::tiletype_material::ROOT) return S::EMPTY;
        return tileShape(*tt);
    };
    std::unordered_set<int64_t> tenu;
    auto explorer = [&](int x0, int y0, int z0) {
        const int64_t k0 = cle(x0, y0, z0);
        if (tenu.count(k0) || danger.count(k0) || vide_eb(f(x0, y0, z0))) return;
        std::unordered_set<int64_t> vu{k0};
        std::vector<std::array<int, 3>> file{{x0, y0, z0}};
        bool ok = false;
        for (size_t i = 0; i < file.size(); ++i) {
            const auto [x, y, z] = file[i];
            if (x <= 0 || y <= 0 || z <= 0 || x >= W - 1 || y >= H - 1 || tenu.count(cle(x, y, z)) || vu.size() > 3000) { ok = true; break; }
            auto aller = [&](int a, int b, int c) { if (vu.insert(cle(a, b, c)).second) file.push_back({a, b, c}); };
            const auto s = f(x, y, z);
            const int v4[4][2] = {{1, 0}, {-1, 0}, {0, 1}, {0, -1}};
            for (auto &v : v4) if (!vide_eb(f(x + v[0], y + v[1], z))) aller(x + v[0], y + v[1], z);
            if (monte_eb(s) && !vide_eb(f(x, y, z + 1))) aller(x, y, z + 1);
            if (monte_eb(f(x, y, z - 1))) aller(x, y, z - 1);
        }
        if (ok) tenu.insert(vu.begin(), vu.end()); else danger.insert(vu.begin(), vu.end());
    };
    for (auto &[k, s] : ch) {
        const int x = int(k % 4096), y = int(k / 4096 % 4096), z = int(k / 4096 / 4096);
        explorer(x, y, z);
        const int v6[6][3] = {{1, 0, 0}, {-1, 0, 0}, {0, 1, 0}, {0, -1, 0}, {0, 0, 1}, {0, 0, -1}};
        for (auto &v : v6) explorer(x + v[0], y + v[1], z + v[2]);
    }
    if (!danger.empty() && eb_annonce != sig) {
        eb_annonce = sig;
        Gui::showAnnouncement("Attention : ces travaux vont faire s'effondrer " + std::to_string(danger.size()) +
                              (danger.size() > 1 ? " cases" : " case") + " (en rouge).", 12, true);
    }
}

// ---------- pose dans les calques ----------
void poser(df::graphic_viewportst *vp, uint32_t now) {
    int32_t *const A = vp->screentexpos_signpost, *const B = vp->screentexpos_designation, *const SP = vp->screentexpos_spatter;
    int32_t *const C = vp->screentexpos_interface;
    int32_t *const T = vp->screentexpos_top_shadow;
    int32_t *const HF = vp->screentexpos_high_flow;   // vagues du jeu (carrés turquoise)   // au-dessus des bâtiments, sous A : repli de l'ombre
    auto *const SF = vp->screentexpos_spatter_flag;
    const int DX = vp->dim_x, DY = vp->dim_y;
    if (!A || !B || !C || !T || !HF || !SP || !SF || DX != V.w || DY != V.h) return;
    const int x0 = V.x0, y0 = V.y0, z = V.z;
    // créatures (et leurs voisines) : pas de dessin opaque par-dessus (pgm-motion les fait glisser entre deux cases)
    std::vector<uint8_t> occupe(size_t(DX) * DY, 0);
    for (auto *u : world->units.active) {
        if (!u || u->pos.z != z) continue;
        for (int ox = -1; ox <= 1; ++ox) for (int oy = -1; oy <= 1; ++oy) {
            const int x = u->pos.x - x0 + ox, y = u->pos.y - y0 + oy;
            if (x >= 0 && y >= 0 && x < DX && y < DY) occupe[size_t(x) * DY + y] = 1;
        }
    }
    // chantiers (bâtiments pas finis) : Build Planner (DFHack) y peint son horloge sur C après nous ; l'ombre va dessous (B ou A)
    std::vector<uint8_t> chantier(size_t(DX) * DY, 0);
    for (auto *b : world->buildings.all) {
        if (!b || b->z != z || b->getBuildStage() >= b->getMaxBuildStage()) continue;
        for (int bx = b->x1; bx <= b->x2; ++bx) for (int by = b->y1; by <= b->y2; ++by) {
            const int x = bx - x0, y = by - y0;
            if (x >= 0 && y >= 0 && x < DX && y < DY) chantier[size_t(x) * DY + y] = 1;
        }
    }
    // loupiotes : chaque créature porte une petite lumière douce (cercle), qui suit ses déplacements
    std::vector<float> loupiote(size_t(DX) * DY, 0.f);
    if (on("loupiotes"))
        for (auto *u : world->units.active) {
            if (!u || u->pos.z != z || u->flags1.bits.inactive) continue;
            const int ux = u->pos.x - x0, uy = u->pos.y - y0;
            for (int ox = -4; ox <= 4; ++ox) for (int oy = -4; oy <= 4; ++oy) {
                const int x = ux + ox, y = uy + oy;
                if (x < 0 || y < 0 || x >= DX || y >= DY) continue;
                const float r = std::sqrt(float(ox * ox + oy * oy)) / 3.4f;
                if (r >= 1) continue;
                const float l = .42f * (1 - r * r) * (1 - r * r);   // décroissance douce, sans bord
                float &v = loupiote[size_t(x) * DY + y]; v = 1 - (1 - v) * (1 - l);
            }
        }
    // ombre aux coins (moyenne des 4 cases autour)
    float nuit, soir; moment(nuit, soir);
    float nuitf = nuit * 10.f / 12;
    if (on("meteo")) nuitf += V.couvert * (V.orage ? .6f : .4f) * (1 - nuitf);
    const float st = 7.f / 12;
    const float mouille_v = mouille_force >= 0 ? mouille_force / 100.f : mouille;
    const bool flash = on("meteo") && eclair(now);
    auto D = [&](int x, int y) -> float {
        x = std::clamp(x, 0, DX - 1); y = std::clamp(y, 0, DY - 1);
        const size_t k = size_t(x) * DY + y;
        const float hk = (V.cache[k] || !on("halos")) ? 0 : V.halo[k];
        const float base = V.dehors[k] ? std::min(1.f, nuitf + (on("mouille") && !V.eau[k] ? mouille_v * .16f * (1 - nuitf) : 0.f)) : st;
        return base * (1 - hk) * (1 - loupiote[k]);
    };
    const int ns = int(soir * 5 + .5f);
    // brume : forte pluie, orage, neige ; brume du matin à l'aube ; nappes qui dérivent lentement
    float brume = 0;
    if (on("brume")) {
        if (V.meteo == 1) brume = V.orage ? .6f : (V.couvert > .6f ? .45f : .25f);
        else if (V.meteo == 2) brume = .35f;
        const float hh = heure_forcee >= 0 ? float(heure_forcee) : (*cur_year_tick % 1200) / 1200.f * 24;
        if (hh < 12) brume = std::max(brume, .4f * soir);
    }
        const int f_pluie = (now / 70) % IMG, f_neige = (now / 140) % IMG, f_lave = (now / 120) % 12;
    // miasme : densité par case visible
    std::unordered_map<size_t, int> miasme;
    if (on("miasme"))
        for (auto *fl : *flows)
            if (fl && fl->type == df::flow_type::Miasma && fl->density > 0 && fl->pos.z == z) {
                const int x = fl->pos.x - x0, y = fl->pos.y - y0;
                if (x >= 0 && y >= 0 && x < DX && y < DY) miasme[size_t(x) * DY + y] = std::min(3, fl->density / 25);
            }
    // impacts encore visibles
    std::unordered_map<size_t, long> eclats;
    if (on("impacts")) {
        std::vector<Impact> gardes;
        for (auto &e : impacts) {
            const uint32_t age = now - e.debut;
            if (age >= 420) continue;
            gardes.push_back(e);
            if (e.z != z) continue;
            const int img = std::min(7, int(age * 8 / 420));
            auto mettre = [&](int mx, int my, int g) { const int x = mx - x0, y = my - y0;
                if (x >= 0 && y >= 0 && x < DX && y < DY) eclats[size_t(x) * DY + y] = t_impact[g][img]; };
            mettre(e.x, e.y, 0);
            if (e.gx || e.gy) mettre(e.x + e.gx, e.y + e.gy, 1);
        }
        impacts.swap(gardes);
    }
    const long t_dang = t_danger[std::min(2, int(now / 250 % 4))];
    // pentes : suivent le bouton du jeu (Alt+R, flèches de rampe) ; les triangles du jeu sont remplacés par une image vide
    const bool pentes_jeu = on("pentes") && d_init->display.flags.is_set(df::d_init_flags1::SHOW_RAMP_ARROWS);

    for (int x = 0; x < DX; ++x) for (int y = 0; y < DY; ++y) {
        const size_t k = size_t(x) * DY + y;
        const int i = x * DY + y;
        const int mx = x0 + x, my = y0 + y;
        // 1) neige au sol : calque des éclaboussures (sous objets et créatures)
        long ts = 0;
        if (on("neige") && V.neige[k]) {
            auto n = [&](int ax, int ay) { ax = std::clamp(ax, 0, DX - 1); ay = std::clamp(ay, 0, DY - 1); return int(V.neige[size_t(ax) * DY + ay]); };
            auto niv = [](int a) { return std::min(NV - 1, (a * (NV - 1) * 2 + NEIGE_PLEINE) / (2 * NEIGE_PLEINE)); };
            auto coin = [&](int ox, int oy) { return niv((n(x + ox - 1, y + oy - 1) + n(x + ox, y + oy - 1) + n(x + ox - 1, y + oy) + n(x + ox, y + oy)) / 4); };
            ts = t_neige[(((coin(0, 0) * NV + coin(1, 0)) * NV + coin(0, 1)) * NV + coin(1, 1)) * VAR + int(hash2(mx, my, 3) * VAR) % VAR];
        }
        long givre_A = 0;   // le jeu occupe les éclaboussures : le givre passe sous les créatures (A)
        if (!ts && on("givre") && V.givre[k]) {
            if (SP[i] == 0 || nos.count(SP[i])) ts = t_givre[V.givre[k]][(x * 7 + y * 13) % 4];
            else givre_A = t_givre[V.givre[k]][(x * 7 + y * 13) % 4];
        }
        if (!ts && V.teinte[k] && (SP[i] == 0 || nos.count(SP[i]))) {
            const bool herbe = V.teinte[k] & 0x8000;
            const auto differe = [&](int nx, int ny) {
                if (nx < 0 || nx >= DX || ny < 0 || ny >= DY) return false;
                const auto nk = size_t(nx) * DY + ny;
                return V.teinte[nk] != V.teinte[k] ||
                       (on("neige") && V.neige[nk]) || (on("givre") && V.givre[nk]);
            };
            unsigned bords = 0;
            if (differe(x - 1, y)) bords |= pgm_visuel::gauche;
            if (differe(x + 1, y)) bords |= pgm_visuel::droite;
            if (differe(x, y - 1)) bords |= pgm_visuel::haut;
            if (differe(x, y + 1)) bords |= pgm_visuel::bas;
            ts = tex_teinte(V.teinte[k] & 0x7fff, herbe ? force_herbe : force_teinte, bords);
        }
        if (ts) { if (SP[i] == 0 || nos.count(SP[i]) || V.neige[k]) { SP[i] = int32_t(ts); if (V.neige[k]) SF[i].whole = 0; } }
        else if (nos.count(SP[i])) SP[i] = 0;
        // 2) lumière : sur le calque du haut (B) pour tout assombrir (eau, chariot, hauts de pente),
        //    sauf près des créatures (pgm-motion les fait glisser) : là, sous elles (A), créature lisible.
        long lum = 0;
        if (on("lumiere") && !(flash && V.dehors[k])) {
            const float h = (V.cache[k] || !on("halos")) ? 0 : V.halo[k];
            (void)h;
            {
                auto q = [&](float v) { return std::clamp(int(v * Q + .5f), 0, Q); };
                const int a = q((D(x - 1, y - 1) + D(x, y - 1) + D(x - 1, y) + D(x, y)) / 4);
                const int b = q((D(x, y - 1) + D(x + 1, y - 1) + D(x, y) + D(x + 1, y)) / 4);
                const int c = q((D(x - 1, y) + D(x, y) + D(x - 1, y + 1) + D(x, y + 1)) / 4);
                const int d = q((D(x, y) + D(x + 1, y) + D(x, y + 1) + D(x + 1, y + 1)) / 4);
                const int idx = ((a * (Q + 1) + b) * (Q + 1) + c) * (Q + 1) + d;
                // chaleur (feu, magma) : seulement là où il fait sombre (la nuit dehors, sous terre)
                auto W = [&](int ax, int ay) { ax = std::clamp(ax, 0, DX - 1); ay = std::clamp(ay, 0, DY - 1); const size_t kk = size_t(ax) * DY + ay;
                    return V.cache[kk] || !on("halos") ? 0.f : V.chaud[kk] * (V.dehors[kk] ? nuitf : st) * 1.6f; };
                auto qw = [](float v) { return std::clamp(int(v * 3 + .5f), 0, 3); };
                const int wa = qw((W(x - 1, y - 1) + W(x, y - 1) + W(x - 1, y) + W(x, y)) / 4), wb = qw((W(x, y - 1) + W(x + 1, y - 1) + W(x, y) + W(x + 1, y)) / 4);
                const int wc = qw((W(x - 1, y) + W(x, y) + W(x - 1, y + 1) + W(x, y + 1)) / 4), wd = qw((W(x, y) + W(x + 1, y) + W(x, y + 1) + W(x + 1, y + 1)) / 4);
                const int ton = V.dehors[k] ? std::clamp(int(soir * 3 + .5f), 0, 3) : 0;
                int fa = 0, fb = 0, fc = 0, fd = 0;
                if (brume > 0 && V.dehors[k] && !V.cache[k] && !V.eau[k]) {   // pas sur l'eau (Flowing Water reste visible)
                    auto F = [&](int cx, int cy) {   // coin de case, coordonnées carte ; dérive continue et lente
                        // brume fixe : motif lié à la carte, sans dérive (la dérive quantifiée avançait par crans)
                        const float n = bruit(float(cx * 3 % (PX * 64)), float(cy * 3 % (PX * 64)), 9);
                        return std::clamp(int((brume * (0.65f + n * 1.6f)) * 6 + .5f), 0, 6); };
                    fa = F(mx, my); fb = F(mx + 1, my); fc = F(mx, my + 1); fd = F(mx + 1, my + 1);
                }
                if ((wa + wb + wc + wd > 0 || (ton && idx) || fa + fb + fc + fd > 0) && Q == 6)
                    lum = tex_chaude(V.dehors[k], a, b, c, d, wa, wb, wc, wd, ton, fa, fb, fc, fd);
                else if (idx) lum = (V.dehors[k] ? t_ombre_n : t_ombre_o)[idx];
                else if (V.dehors[k] && ns > 0) lum = t_soir[ns];
            }
        }
        // 3) repères et météo : sous les créatures (A), par priorité
        long rep = 0; bool rep_meteo = false;
        if (on("lave") && V.lave[k]) rep = t_lave[(f_lave + (x * 7 + y * 3)) % 12];
        else if (on("vagues") && V.ecume[k]) { rep = t_ecume[std::min(3, V.ecume[k] / 26)][(f_neige + x * 3 + y * 5) % IMG]; HF[i] = 0; }   // on efface le carré de vague du jeu
        else if (on("eboulement") && !danger.empty() && danger.count(cle(mx, my, z))) rep = t_dang;
        else if (auto it = eclats.find(k); it != eclats.end()) rep = it->second;
        else if (on("glace") && V.glace[k]) rep = t_glace[(x * 7 + y * 13) % 4][((now / 700) + x * 3 + y * 5) % 4];
        else if (pentes_jeu && V.pente[k] >= 0) rep = t_fleche[V.pente[k]];
        else if (on("sous-sol") && V.sous[k]) rep = V.sous[k] == 1 ? t_aquifere : t_magma;
        else if (auto im = miasme.find(k); im != miasme.end()) rep = t_miasme[im->second][(f_neige + x * 3 + y * 5) % 8];
        else if (on("chute") && V.meteo && V.dehors[k] && !V.cache[k]) {
            const int v = int(hash2(mx, 0, 5) * VAR) % VAR;
            rep = V.meteo == 1 ? t_pluie[v][f_pluie] : t_flocon[v][f_neige];
            rep_meteo = true;
        }
        if (!rep) rep = givre_A;
        if (nos.count(B[i])) B[i] = 0;
        if (nos.count(T[i])) T[i] = 0;
        bool lum_posee = false;
        if (lum && chantier[k] && B[i] == 0) { B[i] = int32_t(lum); lum_posee = true; if (nos.count(C[i])) C[i] = 0; }
        else if (C[i] == 0 || nos.count(C[i])) { C[i] = int32_t(lum); lum_posee = true; }
        // Près des unités, A laisse passer les sprites mobiles. Si un décor natif
        // y dépasse déjà (haut du wagon), poser le voile au-dessus, sous la grille.
        else if (lum && B[i] == 0 && (!occupe[k] || (A[i] && !nos.count(A[i])))) { B[i] = int32_t(lum); lum_posee = true; }   // le jeu y dessine la profondeur (trou) : la nuit passe au calque du dessous
        if (lum && !lum_posee) {
            // With the designation grid active, keep lighting below moving units in A.
            // Use one fallback only, since sampling the same veil twice darkens the tile.
            if (A[i] == 0 || nos.count(A[i])) rep = lum;
            else if (T[i] == 0) T[i] = int32_t(lum);
        }
        if (A[i] == 0 || nos.count(A[i])) A[i] = int32_t(rep);
    }
}

struct rendu_hook : df::viewscreen_dwarfmodest {
    typedef df::viewscreen_dwarfmodest interpose_base;
    DEFINE_VMETHOD_INTERPOSE(void, render, (uint32_t));
};
IMPLEMENT_VMETHOD_INTERPOSE(rendu_hook, render);
void rendu_hook::interpose_fn_render(uint32_t a) {
    INTERPOSE_NEXT(render)(a);
    df::graphic_viewportst *vp = gps ? gps->main_viewport : nullptr;
    if (!is_enabled || !vp || !vp->flag.bits.active || t_neige.empty() || !Maps::IsValid()) return;
    const uint32_t now = Core::getInstance().p->getTickCount();
    lire_vue(vp, now);
    if (on("impacts") && !*pause_state) suivre_attaques(now);
    if (on("eboulement")) suivre_eboulement(now); else danger.clear();
    poser(vp, now);
    ++images;
}

command_result commande(color_ostream &out, std::vector<std::string> &p) {
    if (p.empty()) {
        float nuit, soir; moment(nuit, soir);
        int cases = 0; for (auto v : V.neige) cases += v > 0;
        out.print("pgm-visuel: humidite {:.2f} ; ", mouille);
        out.print("pgm-visuel: {} ; images {} ; meteo {} (couvert {:.2f}{}) ; nuit {:.2f} soir {:.2f} ; cases enneigees {} ; cases en danger {}\n",
                  is_enabled ? "on" : "off", images, V.meteo, V.couvert, V.orage ? ", orage" : "", nuit, soir, cases, danger.size());
        for (auto &[k, v] : R) out.print("  {} : {}\n", k, v ? "on" : "off");
        return CR_OK;
    }
    if (p.size() == 2 && R.count(p[0]) && (p[1] == "on" || p[1] == "off")) R[p[0]] = p[1] == "on";
    else if (p.size() == 2 && p[0] == "force") force_meteo = p[1] == "pluie" ? 1 : p[1] == "neige" ? 2 : p[1] == "orage" ? 3 : 0;
    else if (p.size() == 2 && p[0] == "heure") heure_forcee = p[1] == "auto" ? -1 : std::clamp(std::atoi(p[1].c_str()), 0, 23);
    else if (p.size() == 2 && p[0] == "sol-test") sol_test = p[1] == "on";
    else if (p.size() == 2 && p[0] == "force-teinte") { force_teinte = std::clamp(std::atoi(p[1].c_str()), 10, 100); }
    else if (p.size() == 2 && p[0] == "force-herbe") { force_herbe = std::clamp(std::atoi(p[1].c_str()), 10, 100); }
    else if (p.size() == 2 && p[0] == "humidite") mouille_force = p[1] == "auto" ? -1 : std::clamp(std::atoi(p[1].c_str()), 0, 100);
    else if (p.size() == 2 && p[0] == "givre-test") givre_test = std::atoi(p[1].c_str());
    else if (p.size() == 5 && p[0] == "source") sources_test.push_back({*window_x + std::atoi(p[1].c_str()), *window_y + std::atoi(p[2].c_str()), *window_z,
                                                                       std::atoi(p[3].c_str()) / 10.f, std::atoi(p[4].c_str()) / 100.f});   // rayon en dixièmes, force en %
    else if (p.size() == 1 && p[0] == "sources-off") sources_test.clear();
    else return CR_WRONG_USAGE;
    V.quand = 0;   // relire la carte tout de suite
    if (gps) ++gps->force_full_display_count;
    return CR_OK;
}

} // namespace

DFhackCExport command_result plugin_init(color_ostream &, std::vector<PluginCommand> &c) {
    c.emplace_back("pgm-visuel", "Effets visuels PGM natifs (meteo, lumiere, pentes, lave, glace, eboulement...).", commande);
    return CR_OK;
}

DFhackCExport command_result plugin_enable(color_ostream &out, bool enable) {
    if (enable == is_enabled) return CR_OK;
    if (enable) {
        dessiner_tout();
        if (!INTERPOSE_HOOK(rendu_hook, render).apply()) {
            out.printerr("pgm-visuel: impossible d'accrocher le rendu\n");
            liberer();
            return CR_FAILURE;
        }
    } else {
        INTERPOSE_HOOK(rendu_hook, render).remove();
        liberer();
        V = Vue(); danger.clear(); impacts.clear(); timers.clear(); eb_signature = 0;
    }
    is_enabled = enable;
    if (gps) ++gps->force_full_display_count;
    out.print("pgm-visuel: {}\n", enable ? "on" : "off");
    return CR_OK;
}

DFhackCExport command_result plugin_onstatechange(color_ostream &, state_change_event e) {
    if (e == SC_MAP_UNLOADED) { V = Vue(); danger.clear(); impacts.clear(); timers.clear(); eb_signature = 0; }
    return CR_OK;
}

DFhackCExport command_result plugin_shutdown(color_ostream &out) { return plugin_enable(out, false); }
