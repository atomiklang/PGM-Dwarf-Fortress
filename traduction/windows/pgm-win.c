/* dfhooks_pgm.dll : traduction française de Dwarf Fortress 53.18 pour Windows (Steam, Classique et itch).
 * Le moteur de texte et la couche d'affichage sont communs avec Linux (../commun). Ici : chaînes MSVC, vérifications, crochets.
 * Rien n'est posé si l'exécutable, le chargeur DFHack ou les premiers octets d'une fonction ne sont pas ceux attendus. */
#define WIN32_LEAN_AND_MEAN
#define __USE_MINGW_ANSI_STDIO 1
#include "../commun/langue.h"
#include <windows.h>
#include <bcrypt.h>
#include <limits.h>
#include <stdlib.h>
#include <stdint.h>
#include <time.h>
#include "../vendor/minhook/include/MinHook.h"
#include "profils.h"
#define API __declspec(dllexport)
#define MAX_TEXT 32768
#define DICT_PATH "./tradfr/dictionnaire.csv"
#define MODELES_PATH "./tradfr/modeles.txt"
#define MISS_PATH "./tradfr/manquants.txt"

typedef struct { char *ptr; size_t len; union { size_t cap; char local[16]; } u; } cxxstr;      /* vue interne, comme sous Linux */
typedef struct { union { char local[16]; char *ptr; } d; size_t len, cap; } win_string;          /* std::string de MSVC */
_Static_assert(sizeof(win_string) == 32, "std::string MSVC x64");

static FILE *g_log = NULL;
static unsigned long g_n_fiches;
static volatile int g_fr = 1;
static int g_autonome = 1, g_supported_build = 0;
static CRITICAL_SECTION verrou;
static INIT_ONCE une_fois = INIT_ONCE_STATIC_INIT;
static int initialise = 0, crochets_actifs = 0;

static void *pgm_memmem(const void *h, size_t hn, const void *n, size_t nn) {
    if (!nn) return (void *)h;
    const char *p = h, *fin;
    if (hn < nn) return NULL;
    fin = p + (hn - nn);
    while (p <= fin && (p = memchr(p, *(const char *)n, (size_t)(fin - p) + 1))) { if (!memcmp(p, n, nn)) return (void *)p; p++; }
    return NULL;
}
#define memmem pgm_memmem
/* Fichiers journaux : jamais à travers un lien. */
static FILE *journal(const char *c, const char *mode, long max) {
    HANDLE h = CreateFileA(c, GENERIC_READ, FILE_SHARE_READ | FILE_SHARE_WRITE, NULL, OPEN_EXISTING, FILE_FLAG_OPEN_REPARSE_POINT, NULL);
    if (h != INVALID_HANDLE_VALUE) {
        BY_HANDLE_FILE_INFORMATION i; int ok = GetFileInformationByHandle(h, &i) && !(i.dwFileAttributes & FILE_ATTRIBUTE_REPARSE_POINT) && i.nNumberOfLinks == 1;
        CloseHandle(h); if (!ok) return NULL;
        if (max && i.nFileSizeLow > (DWORD)max) mode = "wb";
    }
    return fopen(c, mode);
}
static FILE *open_log(const char *c) { return journal(c, "wb", 0); }
static void allocation_failure(void) { abort(); }
static void *checked_malloc(size_t t) { void *r = malloc(t ? t : 1); if (!r) allocation_failure(); return r; }
static void *checked_calloc(size_t n, size_t t) { void *r = calloc(n ? n : 1, t ? t : 1); if (!r) allocation_failure(); return r; }
static void *checked_realloc(void *v, size_t t) { void *r = realloc(v, t ? t : 1); if (!r) abort(); return r; }

/* Mémoire du jeu (ucrtbase) : les fiches retraduites sont libérées par le jeu. À partir de 4096 octets,
 * MSVC aligne les tableaux et range l'adresse réelle juste avant. */
static void *(*jeu_malloc)(size_t); static void (*jeu_free)(void *);
static void *_Znwm(size_t n) {
    if (n >= 4096) {
        char *r = jeu_malloc(n + 39); if (!r) abort();
        void **a = (void **)(((uintptr_t)r + 39) & ~(uintptr_t)31); a[-1] = r; return a;
    }
    void *r = jeu_malloc(n ? n : 1); if (!r) abort(); return r;
}
static void _ZdlPvm(void *p, size_t n) { if (p) jeu_free(n >= 4096 ? ((void **)p)[-1] : p); }

#define malloc checked_malloc
#define calloc checked_calloc
#define realloc checked_realloc
#include "../commun/moteur.h"

/* Chaînes temporaires : à nous, jamais rendues au jeu. */
static void tmp_make(cxxstr *t, const char *s, size_t n) {
    t->ptr = t->u.local;
    if (n > 15) { t->ptr = malloc(n + 1); t->u.cap = n; }
    memcpy(t->ptr, s, n); t->ptr[n] = 0; t->len = n;
}
static void tmp_free(cxxstr *t) { if (t->ptr != t->u.local) free(t->ptr); }

/* ---- positions dans la structure `game` (interface principale), 53.18 Windows, mesurées avec les en-têtes DFHack */
static unsigned char *g_jeu = NULL;
#define TAILLE_JEU 0xcc20
static const uint32_t FICHES[][2] = { {0x4558,0x4570},{0x47b0,0x47c8},{0x47f0,0x4808},{0x4920,0x4938},{0x49a8,0x49c0},{0x49e8,0x4a00} };
#define FICHES_N (sizeof FICHES / sizeof FICHES[0])
#define FICHE(k, i) ((uintptr_t)(g_jeu + FICHES[k][i]))
#define VS_OPEN ((volatile unsigned char *)(g_jeu + 0x2d60))
#define GPS_DIMX_POS 0x710
#define BOITES_N 622                       /* infobulles des boutons : tableaux de lignes qui se suivent, 24 octets chacun */
static unsigned char *g_boites = NULL;
#define BOITE(k) ((uintptr_t)(g_boites + 24 * (k)))
#include "../commun/affichage.h"

static int lire_sur(const void *a, void *o, size_t n) { SIZE_T lu = 0; return ReadProcessMemory(GetCurrentProcess(), a, o, n, &lu) && lu == n; }

/* Les infobulles contiennent des pointeurs vers des chaînes MSVC : boites_valides (Linux) ne sait pas les lire. */
static int ligne_msvc(const void *adr, char *o, size_t cap, size_t *l) {
    win_string w;
    if (!lire_sur(adr, &w, sizeof w) || !w.len || w.len >= cap || w.cap < w.len) return 0;
    if (w.cap < 16) memcpy(o, w.d.local, w.len); else if (!lire_sur(w.d.ptr, o, w.len)) return 0;
    o[w.len] = 0; *l = w.len; return 1;
}
static void chercher_boites(void) {
    for (size_t p = 0; p + 24 * BOITES_N <= TAILLE_JEU + 0u; p += 8) {
        vecstr v; void *l0; char t[256]; size_t n;
        memcpy(&v, g_jeu + p, sizeof v);
        if (!v.b || v.e <= v.b || !lire_sur(v.b, &l0, sizeof l0) || !l0 || !ligne_msvc(l0, t, sizeof t, &n)) continue;
        if (n >= 19 && !memcmp(t, "Set digging orders.", 19)) { g_boites = g_jeu + p; return; }
    }
}
static void traduire_boites(void) {
    chercher_boites();
    if (!g_boites || !g_para_orig) { if (g_log) fprintf(g_log, "infobulles : non reconnues, ignorees\n"); return; }
    for (size_t k = 0; k < BOITES_N; k++) {
        vecstr *v = (vecstr *)BOITE(k); size_t nl = v->b ? (size_t)(v->e - v->b) : 0;
        if (!v->b || v->e < v->b || v->c < v->e || !nl || nl > 20) continue;
        char *txt = NULL; size_t tn = 0, tc = 0, large = 0; int ok = 1;
        for (size_t i = 0; i < nl && ok; i++) {
            void *l; char t[208]; size_t n;
            if (!lire_sur(v->b + i, &l, sizeof l) || !l || !ligne_msvc(l, t, 201, &n)) { ok = 0; break; }
            if (n > large) large = n;
            if (tn) buf_add(&txt, &tn, &tc, " ", 1);
            while (n && t[n-1] == ' ') n--;
            buf_add(&txt, &tn, &tc, t, n);
        }
        size_t on = 0; char *o = ok && tn ? traduire_complet(txt, tn, &on) : NULL;
        free(txt); if (!o) continue;
        vecstr fr = { 0 }; cxxstr t; tmp_make(&t, o, on); free(o);
        g_para_orig(&fr, &t, (int)large); tmp_free(&t);
        if (memoriser_boite(v, fr)) g_n_boites++;
    }
    if (g_log) fprintf(g_log, "infobulles des boutons retraduites : %lu\n", g_n_boites);
}

/* ---- journal d'état et langue, lus par la couche DFHack */
static HANDLE ouvrir_etat(const wchar_t *nom, DWORD acces) {
    HANDLE f = CreateFileW(nom, acces, FILE_SHARE_READ, NULL, OPEN_ALWAYS, FILE_FLAG_OPEN_REPARSE_POINT, NULL);
    BY_HANDLE_FILE_INFORMATION i;
    if (f == INVALID_HANDLE_VALUE) return NULL;
    if (GetFileType(f) == FILE_TYPE_DISK && GetFileInformationByHandle(f, &i) && !(i.dwFileAttributes & FILE_ATTRIBUTE_REPARSE_POINT) && i.nNumberOfLinks == 1) return f;
    CloseHandle(f); return NULL;
}
static void etat(const char *m) {
    HANDLE f = ouvrir_etat(L"./pgm-hook/windows.log", FILE_APPEND_DATA); LARGE_INTEGER t; DWORD n;
    if (!f) return;
    if (GetFileSizeEx(f, &t) && t.QuadPart < 1048576) WriteFile(f, m, (DWORD)strlen(m), &n, NULL);
    CloseHandle(f);
}
static void ecrire_mode(const char *m) {
    HANDLE f = ouvrir_etat(L"./pgm-hook/language.txt", GENERIC_WRITE); DWORD n;
    if (!f) return;
    WriteFile(f, m, 3, &n, NULL); SetEndOfFile(f); CloseHandle(f);
}
/* DFHack lit la variable dans ucrtbase, qui garde sa propre copie de l'environnement : on l'écrit là. */
static int (*jeu_putenv)(const char *, const char *);
static void env_langue(void) { const char *v = g_fr ? "0" : "1"; SetEnvironmentVariableA("TRADFR_EN", v); if (jeu_putenv) jeu_putenv("TRADFR_EN", v); ecrire_mode(g_fr ? "fr\n" : "en\n"); }
static void changer_langue(int fr, const char *origine) {
    g_fr = fr; env_langue(); tradfr_langue_ecrire("./tradfr/langue", g_fr);
    if (g_log) fprintf(g_log, "%s : %s\n", origine, g_fr ? "fran\x87" "ais" : "anglais");
}

/* ---- données */
static BOOL CALLBACK preparer_moteur(PINIT_ONCE o, PVOID p, PVOID *c) {
    (void)o; (void)p; (void)c;
    InitializeCriticalSection(&verrou);
    HMODULE crt = GetModuleHandleW(L"ucrtbase.dll"); if (!crt) crt = LoadLibraryW(L"ucrtbase.dll");
    if (!crt) return TRUE;
    jeu_malloc = (void *(*)(size_t))(void *)GetProcAddress(crt, "malloc"); jeu_free = (void (*)(void *))(void *)GetProcAddress(crt, "free");
    jeu_putenv = (int (*)(const char *, const char *))(void *)GetProcAddress(crt, "_putenv_s");
    if (!jeu_malloc || !jeu_free) return TRUE;
    load_dict(1); if (!g_count) return TRUE;
    build_prefix_index(); build_value_set();
    g_seen = calloc(g_seen_cap, sizeof(uint64_t)); g_brut_seen = calloc(g_brut_cap, sizeof(uint64_t));
    g_pc = calloc(g_pc_cap, sizeof(pcache_t)); g_tc = calloc(g_tc_cap, sizeof(tcache_t));
    load_modeles(); initialise = 1; return TRUE;
}
API int pgm_initialize(void) { InitOnceExecuteOnce(&une_fois, preparer_moteur, NULL, NULL); return initialise; }
/* Renvoie la longueur du texte (sans le zéro final), SIZE_MAX si l'entrée est invalide. La mémoire de sortie appartient à l'appelant. */
API size_t pgm_translate(const char *s, size_t n, char *o, size_t cap) {
    if (!s || n > MAX_TEXT || memchr(s, 0, n) || (!o && cap) || !pgm_initialize()) return SIZE_MAX;
    EnterCriticalSection(&verrou);
    size_t l = 0; char *t = traduire_complet(s, n, &l); const char *r = t ? t : s; if (!t) l = n;
    if (o && cap) { if (cap > l) { memcpy(o, r, l); o[l] = 0; } else o[0] = 0; }
    free(t); LeaveCriticalSection(&verrou); return l;
}

/* ---- passage entre chaînes du jeu et vue interne */
static int vue(cxxstr *v, const win_string *w) {
    if (!w || w->len > MAX_TEXT || w->cap < w->len) return 0;
    v->ptr = w->cap < 16 ? (char *)w->d.local : w->d.ptr; v->len = w->len; v->u.cap = w->cap;
    return v->ptr != NULL;
}
static int chaine_jeu(const void *p, cxxstr *v) { return p && vue(v, p); }
static win_string *vers_jeu(win_string *w, const cxxstr *s) {
    w->len = s->len;
    if (s->len < 16) { memset(w->d.local, 0, 16); memcpy(w->d.local, s->ptr, s->len); w->cap = 15; }
    else { w->d.ptr = s->ptr; w->cap = s->len; }
    return w;
}
enum { C_ADDST, C_TOP, C_FLAG, C_COULEUR, C_PARA, C_BALISES, C_DECOUPE };
static void *origine[N_CROCHETS];
typedef void (*j_addst)(void *, const win_string *, int, int);
typedef void (*j_flag)(void *, const win_string *, int, int, unsigned);
typedef void (*j_couleur)(void *, const char *, const char *);
typedef void (*j_para)(void *, const win_string *, int);
typedef void (*j_balises)(void *, const win_string *);
typedef void (*j_decoupe)(const win_string *, void *, int);
static void o_addst(void *g, const cxxstr *s, int j, int sp) { win_string w; ((j_addst)origine[C_ADDST])(g, vers_jeu(&w, s), j, sp); }
static void o_top(void *g, const cxxstr *s, int j, int sp) { win_string w; ((j_addst)origine[C_TOP])(g, vers_jeu(&w, s), j, sp); }
static void o_flag(void *g, const cxxstr *s, int j, int sp, unsigned f) { win_string w; ((j_flag)origine[C_FLAG])(g, vers_jeu(&w, s), j, sp, f); }
static void o_para(void *b, const cxxstr *s, int l) { win_string w; ((j_para)origine[C_PARA])(b, vers_jeu(&w, s), l); }
static void o_balises(void *b, const cxxstr *s) { win_string w; ((j_balises)origine[C_BALISES])(b, vers_jeu(&w, s)); }
static void o_decoupe(const cxxstr *s, void *v, int l) { win_string w; ((j_decoupe)origine[C_DECOUPE])(vers_jeu(&w, s), v, l); }
/* Le verrou est réentrant : une fonction du jeu peut en appeler une autre, elle aussi accrochée. */
#define ENTRER cxxstr v; if (!g_fr || !vue(&v, s))
static void w_addst(void *g, const win_string *s, int j, int sp) { ENTRER { ((j_addst)origine[C_ADDST])(g, s, j, sp); return; }
    EnterCriticalSection(&verrou); addst_fr(g, &v, j & 255, sp); LeaveCriticalSection(&verrou); }
static void w_top(void *g, const win_string *s, int j, int sp) { ENTRER { ((j_addst)origine[C_TOP])(g, s, j, sp); return; }
    EnterCriticalSection(&verrou); topaddst_fr(g, &v, j & 255, sp); LeaveCriticalSection(&verrou); }
static void w_flag(void *g, const win_string *s, int j, int sp, unsigned f) { ENTRER { ((j_flag)origine[C_FLAG])(g, s, j, sp, f); return; }
    EnterCriticalSection(&verrou); addstflag_fr(g, &v, j & 255, sp, f); LeaveCriticalSection(&verrou); }
static void w_couleur(void *g, const char *t, const char *c) { if (!g_fr) { ((j_couleur)origine[C_COULEUR])(g, t, c); return; }
    EnterCriticalSection(&verrou); colst_fr(g, t, c); LeaveCriticalSection(&verrou); }
static void w_para(void *b, const win_string *s, int l) { ENTRER { ((j_para)origine[C_PARA])(b, s, l); return; }
    EnterCriticalSection(&verrou); para_fr(b, &v, l); LeaveCriticalSection(&verrou); }
static void w_balises(void *b, const win_string *s) { ENTRER { ((j_balises)origine[C_BALISES])(b, s); return; }
    EnterCriticalSection(&verrou); sink_fr(b, &v); LeaveCriticalSection(&verrou); }
static void w_decoupe(const win_string *s, void *d, int l) { ENTRER { ((j_decoupe)origine[C_DECOUPE])(s, d, l); return; }
    EnterCriticalSection(&verrou); sep_fr(&v, d, l); LeaveCriticalSection(&verrou); }
static void *const REMPLACE[N_CROCHETS] = { w_addst, w_top, w_flag, w_couleur, w_para, w_balises, w_decoupe };
static void relier_origines(void) {
    g_addst_orig = o_addst; g_topaddst_orig = o_top; g_addstflag_orig = o_flag; g_topaddstflag_orig = NULL;
    g_colst_orig = (colst_fn)origine[C_COULEUR]; g_para_orig = o_para; g_sink_orig = o_balises; g_sep_orig = o_decoupe;
}

/* ---- vérifications */
static int empreinte(const wchar_t *chemin, unsigned char o[32]) {
    HANDLE f = CreateFileW(chemin, GENERIC_READ, FILE_SHARE_READ, NULL, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, NULL);
    if (f == INVALID_HANDLE_VALUE) return 0;
    BCRYPT_ALG_HANDLE a = NULL; BCRYPT_HASH_HANDLE h = NULL; int ok = 0; static unsigned char d[65536]; DWORD n;
    if (BCryptOpenAlgorithmProvider(&a, BCRYPT_SHA256_ALGORITHM, NULL, 0) < 0 || BCryptCreateHash(a, &h, NULL, 0, NULL, 0, 0) < 0) goto fin;
    for (;;) { if (!ReadFile(f, d, sizeof d, &n, NULL)) goto fin; if (!n) break; if (BCryptHashData(h, d, n, 0) < 0) goto fin; }
    ok = BCryptFinishHash(h, o, 32, 0) >= 0;
fin: if (h) BCryptDestroyHash(h); if (a) BCryptCloseAlgorithmProvider(a, 0); CloseHandle(f); return ok;
}
static const unsigned char CHARGEUR[32] = {   /* dfhooks.dll de DFHack 53.18-r1 */
    0x82,0x74,0x02,0x87,0xf7,0x2c,0x77,0x2d,0x0d,0x5a,0x90,0x7b,0xb2,0xbc,0x6c,0x46,0xba,0xee,0x50,0x68,0x9a,0x78,0xec,0xc1,0xdf,0xf2,0x1c,0x23,0x1c,0x16,0x9d,0x19 };
static int module_connu(HMODULE m, const unsigned char attendu[32]) {
    static wchar_t c[32768]; unsigned char h[32]; DWORD n = GetModuleFileNameW(m, c, 32768);
    return n && n < 32768 && empreinte(c, h) && !memcmp(h, attendu, 32);
}
static const profil_t *profil_du_jeu(void) {
    BYTE *b = (BYTE *)GetModuleHandleW(NULL); IMAGE_DOS_HEADER *d = (void *)b;
    if (d->e_magic != IMAGE_DOS_SIGNATURE || d->e_lfanew < 0 || d->e_lfanew > 1048576) return NULL;
    IMAGE_NT_HEADERS64 *nt = (void *)(b + d->e_lfanew);
    if (nt->Signature != IMAGE_NT_SIGNATURE || nt->FileHeader.Machine != IMAGE_FILE_MACHINE_AMD64) return NULL;
    for (size_t k = 0; k < sizeof PROFILS / sizeof *PROFILS; k++) {
        const profil_t *p = &PROFILS[k];
        if (p->date != nt->FileHeader.TimeDateStamp || !module_connu(NULL, p->sha256)) continue;
        for (int i = 0; i < N_CROCHETS; i++) if (p->rva[i] > nt->OptionalHeader.SizeOfImage - 16 || memcmp(b + p->rva[i], p->octets[i], 16)) return NULL;
        return p->jeu + TAILLE_JEU <= nt->OptionalHeader.SizeOfImage ? p : NULL;
    }
    return NULL;
}
static void accrocher(void) {
    HMODULE ch = GetModuleHandleW(L"dfhooks.dll");
    if (!ch || !module_connu(ch, CHARGEUR)) { etat("Chargeur DFHack inconnu : aucun crochet.\n"); return; }
    if (GetFileAttributesW(L"./dffr") != INVALID_FILE_ATTRIBUTES || GetModuleHandleW(L"dfhooks_dfint.dll") || GetModuleHandleW(L"dfint_hook.dll")) { etat("DF-FR ou DFint present : aucun crochet.\n"); return; }
    const profil_t *p = profil_du_jeu();
    if (!p) { etat("Executable non pris en charge : aucun crochet.\n"); return; }
    g_log = journal("./tradfr/tradfr.log", "wb", 0);
    if (g_log) { setvbuf(g_log, NULL, _IONBF, 0); fprintf(g_log, "PGM Windows, jeu 53.18 %s\n", p->nom); }
    if (!pgm_initialize()) { etat("Dictionnaire absent : aucun crochet.\n"); return; }
    if (g_log) fprintf(g_log, "entr\x82" "es : %zu, mod\x8a" "les : %d\n", g_count, g_nmod);
    g_miss = journal(MISS_PATH, "ab", 4 << 20); if (g_miss) setvbuf(g_miss, NULL, _IOFBF, 4096);
    BYTE *b = (BYTE *)GetModuleHandleW(NULL); g_jeu = b + p->jeu;
    if (MH_Initialize() != MH_OK) return;
    for (int i = 0; i < N_CROCHETS; i++) if (MH_CreateHook(b + p->rva[i], REMPLACE[i], &origine[i]) != MH_OK || MH_QueueEnableHook(b + p->rva[i]) != MH_OK) goto rate;
    load_reglages(); g_fr = tradfr_langue_depart("./tradfr/langue", "./tradfr/langue-defaut"); relier_origines(); g_supported_build = 1;
    if (MH_ApplyQueued() != MH_OK) goto rate;
    crochets_actifs = 1; env_langue(); etat("PGM Windows : sept crochets actifs.\n"); return;
rate: MH_DisableHook(MH_ALL_HOOKS); MH_Uninitialize(); g_supported_build = 0; etat("Pose des crochets impossible : tout est retire.\n");
}

/* ---- points d'entrée du chargeur */
API int32_t dfhooks_priority = 150;
API void dfhooks_init(void) { static LONG fait = 0; if (InterlockedExchange(&fait, 1)) return; ecrire_mode("off"); etat("PGM Windows : demarrage.\n"); accrocher(); }
API void dfhooks_update(void) {}
API void dfhooks_prerender(void) {
    if (!crochets_actifs) return;
    EnterCriticalSection(&verrou);
    g_image++; lire_demande_langue();
    if (!g_boites_faites) { g_boites_faites = 1; traduire_boites(); }
    appliquer_langue_boites(); traduire_fiches();
    LeaveCriticalSection(&verrou);
}
API void dfhooks_sdl_loop(void) {}
API int dfhooks_ncurses_key(int k) { (void)k; return 0; }
API int dfhooks_sdl_event(void *ev) { return crochets_actifs ? evenement_touche(ev) : 0; }
API int pgm_hooks_active(void) { return crochets_actifs; }
API void dfhooks_shutdown(void) {
    if (!crochets_actifs) return;
    crochets_actifs = 0; MH_DisableHook(MH_ALL_HOOKS); MH_Uninitialize(); ecrire_mode("off");
    if (g_log) { fprintf(g_log, "traductions : fen\x88tres %lu, affichage %lu, paragraphes %lu, mod\x8a" "les %lu, fiches %lu, infobulles %lu, lignes color\x82" "es %lu\n", g_n_sink, g_n_addst, g_n_para, g_n_modeles, g_n_fiches, g_n_sep, g_n_colst); fclose(g_log); g_log = NULL; }
    if (g_miss) { fclose(g_miss); g_miss = NULL; }
}
BOOL WINAPI DllMain(HINSTANCE m, DWORD raison, LPVOID r) { (void)r; if (raison == DLL_PROCESS_ATTACH) DisableThreadLibraryCalls(m); return TRUE; }
