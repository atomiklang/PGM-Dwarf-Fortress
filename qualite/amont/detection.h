// pgm-qualite — repère sur une ligne d'écran (octets CP437) les paires de symboles de qualité du jeu
// (-nom-, +nom+, *nom*, ≡nom≡, ☼nom☼) et la couleur PGM qui les remplace. Fonction pure, testée hors jeu.
#pragma once
#include <cctype>
#include <cstdint>
#include <vector>

namespace pgm_qualite {

struct Paire { int debut; int fin; uint8_t couleur; };   // positions des deux symboles

inline uint8_t couleur(uint8_t c) {
    switch (c) {
    case '-': return 10;   // bien fait : vert
    case '+': return 9;    // finement fait : bleu
    case '*': return 11;   // supérieur : cyan
    case 0xF0: return 13;  // exceptionnel (≡) : magenta
    case 0x0F: return 14;  // chef-d'œuvre (☼) : jaune
    default: return 0;
    }
}

// Lettres CP437 : ASCII et accentuées 0x80-0xA5 (pas «», cadres, symboles).
inline bool lettre(uint8_t c) { return std::isalpha(c) || (c >= 0x80 && c <= 0xA5) || c == 0xE1; }
inline bool usure(uint8_t c) { return c == 'x' || c == 'X'; }

// Vrai si la position i (hors ligne comprise) se lit comme une frontière : non-lettre, bord, ou suite
// de marques d'usure x/X qui touche elle-même une frontière.
inline bool frontiere(const uint8_t *s, int n, int i, int pas) {
    while (i >= 0 && i < n && usure(s[i])) i += pas;
    return i < 0 || i >= n || !lettre(s[i]);
}

inline std::vector<Paire> detecter(const uint8_t *s, int n) {
    std::vector<Paire> r;
    for (int i = 0; i + 2 < n; ++i) {
        uint8_t col = couleur(s[i]);
        if (!col || !frontiere(s, n, i - 1, -1) || !lettre(s[i + 1])) continue;
        for (int j = i + 2; j < n; ++j) {
            if (s[j] == s[i] && lettre(s[j - 1]) && frontiere(s, n, j + 1, +1)) {
                r.push_back({i, j, col});
                i = j;
                break;
            }
        }
    }
    return r;
}

}  // namespace pgm_qualite
