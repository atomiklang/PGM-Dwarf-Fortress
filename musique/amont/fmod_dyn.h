// SPDX-License-Identifier: Zlib
// pgm-musique : lecteur FMOD minimal. La bibliothèque FMOD fournie avec Dwarf Fortress est chargée à
// l'exécution (dlopen / LoadLibrary) : aucun en-tête ni binaire FMOD n'est distribué par PGM.
// Seules quelques fonctions de l'API C de FMOD Core 2.x sont déclarées ici, à la main.
#pragma once
#include <chrono>
#include <string>
#ifdef _WIN32
#ifndef NOMINMAX
#define NOMINMAX   // sinon les macros min/max cassent les en-têtes DFHack
#endif
#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#include <windows.h>
#else
#include <dlfcn.h>
#endif

namespace pgm_musique {

using RES = int;   // FMOD_RESULT, 0 = FMOD_OK
struct SYS; struct SON; struct CANAL;

constexpr unsigned MODE_2D = 0x00000008, MODE_STREAM = 0x00000080, MODE_UNICODE = 0x01000000;
constexpr int SORTIE_MUETTE = 2;   // FMOD_OUTPUTTYPE_NOSOUND

class Lecteur {
    using fCreate = RES (*)(SYS **, unsigned);
    using fSetOutput = RES (*)(SYS *, int);
    using fInit = RES (*)(SYS *, int, unsigned, void *);
    using fSys = RES (*)(SYS *);
    using fCreateSound = RES (*)(SYS *, const char *, unsigned, void *, SON **);
    using fPlay = RES (*)(SYS *, SON *, void *, int, CANAL **);
    using fVol = RES (*)(CANAL *, float);
    using fIsPlaying = RES (*)(CANAL *, int *);
    using fCanal = RES (*)(CANAL *);
    using fSon = RES (*)(SON *);
    using fPause = RES (*)(CANAL *, int);

    void *lib = nullptr;
    fCreate Create = nullptr; fSetOutput SetOutput = nullptr; fInit Init = nullptr;
    fSys Update = nullptr, Close = nullptr, Release = nullptr;
    fCreateSound CreateSound = nullptr; fPlay Play = nullptr; fVol SetVolume = nullptr;
    fIsPlaying IsPlaying = nullptr; fCanal Stop = nullptr; fSon SoundRelease = nullptr; fPause SetPaused = nullptr;

    SYS *sys = nullptr; SON *son = nullptr; CANAL *canal = nullptr;
    float volume = 1.0f;
    bool en_fondu = false; double fondu_duree = 0;
    std::chrono::steady_clock::time_point fondu_debut;

    void *sym(const char *n) {
#ifdef _WIN32
        return reinterpret_cast<void *>(GetProcAddress(static_cast<HMODULE>(lib), n));
#else
        return dlsym(lib, n);
#endif
    }
    static std::wstring large(const std::string &s) {
#ifdef _WIN32
        std::wstring w(size_t(MultiByteToWideChar(CP_UTF8, 0, s.c_str(), -1, nullptr, 0)), L'\0');
        if (!w.empty()) MultiByteToWideChar(CP_UTF8, 0, s.c_str(), -1, w.data(), int(w.size()));
        return w;   // terminée par un zéro, comme FMOD_UNICODE l'attend
#else
        return std::wstring(s.begin(), s.end());
#endif
    }

public:
    // Charge FMOD et crée notre propre système (le jeu garde le sien). muet = sortie nulle (tests).
    bool ouvrir(const std::string &chemin_lib, bool muet, std::string &err) {
#ifdef _WIN32
        lib = LoadLibraryW(large(chemin_lib).c_str());
#else
        lib = dlopen(chemin_lib.c_str(), RTLD_NOW | RTLD_GLOBAL);
#endif
        if (!lib) { err = "bibliotheque FMOD introuvable : " + chemin_lib; return false; }
        Create = (fCreate)sym("FMOD_System_Create"); SetOutput = (fSetOutput)sym("FMOD_System_SetOutput");
        Init = (fInit)sym("FMOD_System_Init"); Update = (fSys)sym("FMOD_System_Update");
        Close = (fSys)sym("FMOD_System_Close"); Release = (fSys)sym("FMOD_System_Release");
        CreateSound = (fCreateSound)sym("FMOD_System_CreateSound"); Play = (fPlay)sym("FMOD_System_PlaySound");
        SetVolume = (fVol)sym("FMOD_Channel_SetVolume"); IsPlaying = (fIsPlaying)sym("FMOD_Channel_IsPlaying");
        Stop = (fCanal)sym("FMOD_Channel_Stop"); SoundRelease = (fSon)sym("FMOD_Sound_Release");
        SetPaused = (fPause)sym("FMOD_Channel_SetPaused");
        if (!Create || !SetOutput || !Init || !Update || !Close || !Release || !CreateSound || !Play ||
            !SetVolume || !IsPlaying || !Stop || !SoundRelease || !SetPaused) { err = "fonctions FMOD manquantes"; return false; }
        // La version d'en-tête doit avoir le même majeur.mineur que la bibliothèque : on essaie les 2.x connues.
        const unsigned versions[] = { 0x00020300, 0x00020200, 0x00020100, 0x00020000 };
        for (unsigned v : versions) if (Create(&sys, v) == 0 && sys) break; else sys = nullptr;
        if (!sys) { err = "FMOD_System_Create refuse (version inconnue)"; return false; }
        if (muet) SetOutput(sys, SORTIE_MUETTE);
        if (Init(sys, 4, 0, nullptr) != 0) { Release(sys); sys = nullptr; err = "FMOD_System_Init a echoue"; return false; }
        return true;
    }
    bool pret() const { return sys != nullptr; }

    void arreter() {
        if (canal) { Stop(canal); canal = nullptr; }
        if (son) { SoundRelease(son); son = nullptr; }
        en_fondu = false;
    }
    void fermer() {
        if (sys) { arreter(); Close(sys); Release(sys); sys = nullptr; }
        if (lib) {
#ifdef _WIN32
            FreeLibrary(static_cast<HMODULE>(lib));
#else
            dlclose(lib);
#endif
            lib = nullptr;
        }
    }
    ~Lecteur() { fermer(); }

    // Lit un fichier en streaming (jamais chargé en entier). Le chemin est en UTF-8.
    bool jouer(const std::string &fichier, float vol, std::string &err) {
        if (!sys) { err = "FMOD non pret"; return false; }
        arreter();
#ifdef _WIN32
        const std::wstring w = large(fichier);
        const RES r = CreateSound(sys, reinterpret_cast<const char *>(w.c_str()), MODE_2D | MODE_STREAM | MODE_UNICODE, nullptr, &son);
#else
        const RES r = CreateSound(sys, fichier.c_str(), MODE_2D | MODE_STREAM, nullptr, &son);
#endif
        if (r != 0 || !son) { son = nullptr; err = "fichier illisible (FMOD " + std::to_string(r) + ")"; return false; }
        if (Play(sys, son, nullptr, 1, &canal) != 0 || !canal) { arreter(); err = "lecture impossible"; return false; }
        volume = vol < 0 ? 0 : vol > 1 ? 1 : vol;
        SetVolume(canal, volume);
        SetPaused(canal, 0);   // démarré en pause pour régler le volume avant le premier échantillon
        return true;
    }
    void regler_volume(float v) {
        volume = v < 0 ? 0 : v > 1 ? 1 : v;
        if (canal && !en_fondu) SetVolume(canal, volume);
    }
    void fondu(double secondes) {
        if (!canal) return;
        if (secondes <= 0) { arreter(); return; }
        en_fondu = true; fondu_duree = secondes; fondu_debut = std::chrono::steady_clock::now();
    }
    bool joue() {
        if (!canal) return false;
        int j = 0;
        if (IsPlaying(canal, &j) != 0 || !j) { arreter(); return false; }
        return true;
    }
    // À appeler souvent (onupdate) : fait avancer FMOD et le fondu.
    void mettre_a_jour() {
        if (!sys) return;
        if (en_fondu && canal) {
            const double t = std::chrono::duration<double>(std::chrono::steady_clock::now() - fondu_debut).count();
            if (t >= fondu_duree) arreter();
            else SetVolume(canal, float(volume * (1.0 - t / fondu_duree)));
        }
        Update(sys);
    }
};

} // namespace pgm_musique
