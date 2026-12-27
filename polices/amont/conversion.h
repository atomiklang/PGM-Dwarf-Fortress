// Conversion d'une police TTF/OTF en grille PNG 16x16 (ordre CP437) lisible par Dwarf Fortress,
// et vérification d'un PNG de police. Sans dépendance à DFHack (testable seul).
#pragma once
#include "cp437.h"
#include <algorithm>
#include <cmath>
#include <cstdio>
#include <string>
#include <vector>
#ifdef _WIN32
#include <windows.h>
#endif

#ifndef PGM_STB_DEJA
#define STB_TRUETYPE_IMPLEMENTATION
#define STB_IMAGE_WRITE_IMPLEMENTATION
#endif
#include "stb_truetype.h"
#include "stb_image_write.h"

namespace pgm_polices {

// Ouvre un fichier dont le chemin est en UTF-8 (Windows : conversion en chemin large, pour « Hélène »).
inline FILE *ouvrir(const std::string &p, const char *mode) {
#ifdef _WIN32
    auto large = [](const std::string &s) {
        std::wstring w(size_t(MultiByteToWideChar(CP_UTF8, 0, s.c_str(), -1, nullptr, 0)), L'\0');
        if (!w.empty()) MultiByteToWideChar(CP_UTF8, 0, s.c_str(), -1, w.data(), int(w.size()));
        if (!w.empty()) w.pop_back();
        return w;
    };
    return _wfopen(large(p).c_str(), large(mode).c_str());
#else
    return std::fopen(p.c_str(), mode);
#endif
}

inline bool lire_fichier(const std::string &p, std::vector<unsigned char> &d) {
    FILE *f = ouvrir(p, "rb");
    if (!f) return false;
    std::fseek(f, 0, SEEK_END); long n = std::ftell(f); std::fseek(f, 0, SEEK_SET);
    if (n <= 0 || n > 64L * 1024 * 1024) { std::fclose(f); return false; }
    d.resize(size_t(n));
    const bool ok = std::fread(d.data(), 1, d.size(), f) == d.size();
    std::fclose(f);
    return ok;
}

// TTF/OTF -> PNG 16x16 cases de (taille*2/3) x taille pixels (8x12 par défaut, le format des polices de texte du jeu),
// glyphes blancs sur fond transparent. Renvoie le nombre de cases dessinées
// (>0) ou -1 avec err rempli.
inline int convertir(const std::string &ttf, const std::string &png, int taille, std::string &err) {
    taille = std::clamp(taille, 12, 48);
    const int larg = (taille * 2 + 1) / 3;
    std::vector<unsigned char> data;
    if (!lire_fichier(ttf, data)) { err = "fichier illisible"; return -1; }
    stbtt_fontinfo fi;
    const int off = stbtt_GetFontOffsetForIndex(data.data(), 0);
    if (off < 0 || !stbtt_InitFont(&fi, data.data(), off)) { err = "pas une police TTF/OTF"; return -1; }
    float sc = stbtt_ScaleForPixelHeight(&fi, taille * 0.95f);
    {   // une police large ne doit pas déborder de la case : on réduit si le « M » est trop large
        int adv = 0, lsb = 0; stbtt_GetCodepointHMetrics(&fi, 'M', &adv, &lsb);
        if (adv > 0 && adv * sc > larg) sc = float(larg) / adv;
    }
    int asc = 0, desc = 0, gap = 0;
    stbtt_GetFontVMetrics(&fi, &asc, &desc, &gap);
    if (asc - desc <= 0 || !(sc > 0) || sc > 10) { err = "police abîmée (mesures invalides)"; return -1; }
    const int base = int(std::lround(taille * 0.05f + asc * sc));   // ligne de base : la hauteur de capitale tient dans la case
    const int W = larg * 16, H = taille * 16;
    std::vector<unsigned char> rgba(size_t(W) * H * 4, 0);
    int cases = 0;
    for (int i = 0; i < 256; ++i) {
        const int cp = CP437[i];
        if (!cp) continue;
        const int g = stbtt_FindGlyphIndex(&fi, cp);
        if (!g) continue;
        // Traits de cadre et blocs (U+2500..U+259F) : étirés sur toute la case pour que les cadres se raccordent.
        const bool cadre = cp >= 0x2500 && cp <= 0x259F;
        int adv = 0, lsb = 0;
        stbtt_GetGlyphHMetrics(&fi, g, &adv, &lsb);
        const float sx = cadre && adv > 0 ? float(larg) / adv : sc, sy = cadre ? float(taille) / float(asc - desc) : sc;
        int x0, y0, x1, y1;
        stbtt_GetGlyphBitmapBox(&fi, g, sx, sy, &x0, &y0, &x1, &y1);
        const int gw = x1 - x0, gh = y1 - y0;
        if (gw <= 0 || gh <= 0 || gw > larg * 4 || gh > taille * 4) continue;   // glyphe vide ou démesuré (police abîmée)
        std::vector<unsigned char> bm(size_t(gw) * gh);
        stbtt_MakeGlyphBitmap(&fi, bm.data(), gw, gh, gw, sx, sy, g);
        const int cx = (i % 16) * larg, cy = (i / 16) * taille;
        const int ox = cadre ? x0 : (larg - gw) / 2, oy = cadre ? int(std::lround(asc * sy)) + y0 : base + y0;
        for (int y = 0; y < gh; ++y) for (int x = 0; x < gw; ++x) {
            const int px = ox + x, py = oy + y;
            if (px < 0 || py < 0 || px >= larg || py >= taille) continue;
            unsigned char *p = &rgba[(size_t(cy + py) * W + cx + px) * 4];
            p[0] = p[1] = p[2] = 255; p[3] = (std::max)(p[3], bm[size_t(y) * gw + x]);
        }
        ++cases;
    }
    if (cases < 64) { err = "trop peu de caractères dans cette police"; return -1; }
    FILE *out = ouvrir(png, "wb");
    if (!out) { err = "écriture du PNG impossible"; return -1; }
    const int ecrit = stbi_write_png_to_func([](void *ctx, void *d, int n) { std::fwrite(d, 1, size_t(n), static_cast<FILE *>(ctx)); },
                                             out, W, H, 4, rgba.data(), W * 4);
    std::fclose(out);
    if (!ecrit) { err = "écriture du PNG impossible"; return -1; }
    return cases;
}

// Vérifie un PNG de police : renvoie true et ses dimensions, ou false et la raison.
inline bool verifier(const std::string &png, int &l, int &h, std::string &err) {
    std::vector<unsigned char> d;
    if (!lire_fichier(png, d) || d.size() < 24) { err = "fichier illisible"; return false; }
    static const unsigned char SIG[8] = {137, 80, 78, 71, 13, 10, 26, 10};
    if (!std::equal(SIG, SIG + 8, d.begin()) || std::string(d.begin() + 12, d.begin() + 16) != "IHDR") { err = "pas une image PNG"; return false; }
    auto u32 = [&](int o) { return int(d[o] << 24 | d[o + 1] << 16 | d[o + 2] << 8 | d[o + 3]); };
    l = u32(16); h = u32(20);
    if (l % 16 || h % 16) { err = "la grille doit faire 16 x 16 cases"; return false; }
    if (l / 16 < 6 || h / 16 < 6 || l / 16 > 64 || h / 16 > 64) { err = "taille de case hors limites (6 à 64 pixels)"; return false; }
    return true;
}

} // namespace pgm_polices
