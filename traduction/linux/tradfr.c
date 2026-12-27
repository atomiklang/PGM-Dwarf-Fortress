// libdfhooks_tradfr.so (v3.18-preparez-vous) — traduction française de Dwarf Fortress 53.18 (Steam, Linux 64 bits)
// Projet d'Atomiklang avec Claude.
//
// Fonctionne seul, sans dfint (données dans le dossier ./tradfr/).
// Sécurité : si un ancien libdfhooks_dfint.so traîne encore, on se met en retrait
// (mode COMPLÉMENT) pour ne pas modifier deux fois les mêmes fonctions.
//  - AUTONOME (normal) : on fait TOUTE la
//    traduction nous-mêmes : append/assign de std::string, affichage (addst, top_addst,
//    addst_flag), constructeur et mise en page. Règle : phrase connue → français,
//    inconnue → anglais intact (pas de mot-à-mot). Touche F12 : bascule FR/EN.
//
// Sécurité : avant de modifier une fonction, on vérifie ses premiers octets. Si le jeu
// a changé de version, cette fonction n'est pas touchée. Pour tout désactiver :
// supprimer ce fichier.

#define _GNU_SOURCE
#define _DEFAULT_SOURCE
#define _POSIX_C_SOURCE 200809L
#include "../commun/langue.h"
#include <stdio.h>
#include <time.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include <sys/mman.h>
#include <unistd.h>
#include <dlfcn.h>
#include <elf.h>
#include <sys/stat.h>
#include <fcntl.h>
#include <errno.h>

#define DICT_PATH "./tradfr/dictionnaire.csv"
#define LOG_PATH  "./tradfr/tradfr.log"
#define MISS_PATH "./tradfr/manquants.txt"
#define MODELES_PATH "./tradfr/modeles.txt"
#define DFINT_LIB "./libdfhooks_dfint.so"

// --- libstdc++ (déjà chargée par le jeu) ---
extern void *_Znwm(unsigned long);
extern void _ZdlPvm(void *, unsigned long);
extern void _ZSt19__throw_logic_errorPKc(const char *) __attribute__((noreturn));

typedef struct { char *ptr; size_t len; union { size_t cap; char local[16]; } u; } cxxstr;

static FILE *g_log = NULL;
static unsigned long g_n_fiches;
static volatile int g_fr = 1;          // 1 = français, 0 = anglais (F12)
static int g_autonome = 0;


// Native addresses and structure layouts belong to this exact game build.
static int g_supported_build = 0;
static int supported_executable(void) {
    static const unsigned char supported_id[20] = {
        0x3c,0xf2,0x10,0x33,0x04,0x30,0x18,0x5c,0x95,0x74,
        0x26,0xde,0x15,0x6a,0x06,0xf2,0xb7,0x1a,0xa1,0x26
    };
    int fd = open("/proc/self/exe", O_RDONLY | O_CLOEXEC);
    if (fd < 0) return 0;
    Elf64_Ehdr header;
    int valid = pread(fd, &header, sizeof header, 0) == sizeof header
        && memcmp(header.e_ident, ELFMAG, SELFMAG) == 0
        && header.e_ident[EI_CLASS] == ELFCLASS64
        && header.e_ident[EI_DATA] == ELFDATA2LSB
        && header.e_machine == EM_X86_64 && header.e_type == ET_EXEC
        && header.e_phentsize == sizeof(Elf64_Phdr) && header.e_phnum < 256;
    int found = 0;
    for (unsigned i = 0; valid && !found && i < header.e_phnum; i++) {
        Elf64_Phdr program;
        if (pread(fd, &program, sizeof program, header.e_phoff + i * sizeof program) != sizeof program) break;
        if (program.p_type != PT_NOTE || program.p_filesz > 65536) continue;
        unsigned char notes[65536];
        if (pread(fd, notes, program.p_filesz, program.p_offset) != (ssize_t)program.p_filesz) continue;
        size_t offset = 0;
        while (offset + sizeof(Elf64_Nhdr) <= program.p_filesz) {
            Elf64_Nhdr note;
            memcpy(&note, notes + offset, sizeof note);
            offset += sizeof note;
            size_t names = ((size_t)note.n_namesz + 3) & ~(size_t)3;
            size_t descs = ((size_t)note.n_descsz + 3) & ~(size_t)3;
            if (names > program.p_filesz - offset || descs > program.p_filesz - offset - names) break;
            if (note.n_type == NT_GNU_BUILD_ID && note.n_namesz == 4
                    && note.n_descsz == sizeof supported_id
                    && memcmp(notes + offset, "GNU", 4) == 0
                    && memcmp(notes + offset + names, supported_id, sizeof supported_id) == 0) {
                found = 1;
                break;
            }
            offset += names + descs;
        }
    }
    close(fd);
    return found;
}

static FILE *open_log(const char *path) {
    int fd = open(path, O_WRONLY | O_CREAT | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK, 0600);
    if (fd < 0) return NULL;
    struct stat info;
    if (fstat(fd, &info) != 0 || !S_ISREG(info.st_mode) || info.st_nlink != 1
            || ftruncate(fd, 0) != 0) { close(fd); return NULL; }
    FILE *file = fdopen(fd, "w");
    if (!file) close(fd);
    return file;
}

// v3.21 : journal cumulatif (manquants.txt) : on ajoute a la fin, on ne vide qu'au-dela de 4 Mo
static FILE *open_log_cumul(const char *path) {
    int fd = open(path, O_WRONLY | O_CREAT | O_APPEND | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK, 0600);
    if (fd < 0) return NULL;
    struct stat info;
    if (fstat(fd, &info) != 0 || !S_ISREG(info.st_mode) || info.st_nlink != 1) { close(fd); return NULL; }
    if (info.st_size > (4 << 20) && ftruncate(fd, 0) != 0) { close(fd); return NULL; }
    FILE *file = fdopen(fd, "a");
    if (!file) { close(fd); return NULL; }
    setvbuf(file, NULL, _IOLBF, 0);
    time_t t = time(NULL); struct tm tm; localtime_r(&t, &tm);
    fprintf(file, "# --- partie du %04d-%02d-%02d %02d:%02d\n", tm.tm_year + 1900, tm.tm_mon + 1, tm.tm_mday, tm.tm_hour, tm.tm_min);
    return file;
}

static void allocation_failure(void) {
    static const char message[] = "PGM: allocation failure; translation stopped.\n";
    (void)!write(STDERR_FILENO, message, sizeof message - 1);
    abort();
}
static void *checked_malloc(size_t size) {
    void *result = malloc(size ? size : 1);
    if (!result) allocation_failure();
    return result;
}
static void *checked_calloc(size_t count, size_t size) {
    if (size && count > SIZE_MAX / size) allocation_failure();
    void *result = calloc(count ? count : 1, size ? size : 1);
    if (!result) allocation_failure();
    return result;
}
static void *checked_realloc(void *old, size_t size) {
    void *result = realloc(old, size ? size : 1);
    if (!result) allocation_failure();
    return result;
}
#define malloc checked_malloc
#define calloc checked_calloc
#define realloc checked_realloc

#include "../commun/moteur.h"
// ---------------------------------------------------------------- chaînes temporaires
static void tmp_make(cxxstr *t, const char *s, size_t n) {
    t->ptr = t->u.local;
    if (n > 15) { t->ptr = _Znwm(n + 1); t->u.cap = n; }
    memcpy(t->ptr, s, n); t->ptr[n] = 0; t->len = n;
}
static void tmp_free(cxxstr *t) { if (t->ptr != t->u.local) _ZdlPvm(t->ptr, t->u.cap + 1); }

// ---------------------------------------------------------------- pose des crochets
static int unprotect(void *at, size_t n) {
    long pg = sysconf(_SC_PAGESIZE);
    uintptr_t start = (uintptr_t)at & ~(uintptr_t)(pg - 1);
    size_t len = ((uintptr_t)at + n - start + (size_t)pg - 1) & ~(size_t)(pg - 1);
    return mprotect((void *)start, len, PROT_READ | PROT_WRITE | PROT_EXEC);
}
static void reprotect(void *at, size_t n) {
    long pg = sysconf(_SC_PAGESIZE);
    uintptr_t start = (uintptr_t)at & ~(uintptr_t)(pg - 1);
    size_t len = ((uintptr_t)at + n - start + (size_t)pg - 1) & ~(size_t)(pg - 1);
    if (mprotect((void *)start, len, PROT_READ | PROT_EXEC) != 0) {
        perror("PGM: unable to restore executable page protections");
        abort();
    }
}
static void emit_absjmp(unsigned char *dst, uint64_t to) {
    dst[0] = 0x48; dst[1] = 0xB8; memcpy(dst + 2, &to, 8); dst[10] = 0xFF; dst[11] = 0xE0; // movabs rax ; jmp rax
}
// Remplace la fonction à `at` par `repl`. `copylen` (>= 12) = octets d'origine recopiés dans
// le trampoline (instructions entières, sans adressage relatif). Retourne le trampoline
// (pour appeler l'original) ou NULL si les octets ne correspondent pas.
static void *hook(const char *nom, void *at, const unsigned char *expected, size_t copylen, void *repl) {
    if (!at) { if (g_log) fprintf(g_log, "  %-22s introuvable\n", nom); return NULL; }
    if (memcmp(at, expected, copylen) != 0) { if (g_log) fprintf(g_log, "  %-22s octets différents → ignoré\n", nom); return NULL; }
    unsigned char *tr = mmap(NULL, 64, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
    if (tr == MAP_FAILED) return NULL;
    if (copylen > 52) { munmap(tr, 64); return NULL; }
    memcpy(tr, at, copylen);
    emit_absjmp(tr + copylen, (uint64_t)(uintptr_t)at + copylen);
    __builtin___clear_cache((char *)tr, (char *)tr + copylen + 12);
    if (mprotect(tr, 64, PROT_READ | PROT_EXEC) != 0) { munmap(tr, 64); return NULL; }
    if (unprotect(at, 12) != 0) { munmap(tr, 64); if (g_log) fprintf(g_log, "  %-22s mprotect a échoué\n", nom); return NULL; }
    unsigned char code[12]; emit_absjmp(code, (uint64_t)(uintptr_t)repl);
    memcpy(at, code, 12);
    reprotect(at, 12);
    __builtin___clear_cache((char *)at, (char *)at + 12);
    if (g_log) fprintf(g_log, "  %-22s OK\n", nom);
    return tr;
}

// ---------------------------------------------------------------- 1. constructeur std::string(const char*)
#define CTOR_ADDR 0x14138e0UL
static const unsigned char CTOR_EXPECTED[] = { 0x41,0x55, 0x4c,0x8d,0x6f,0x10, 0x41,0x54, 0x55, 0x53, 0x48,0x83,0xec,0x08, 0x4c,0x89,0x2f, 0x48,0x85,0xf6 };
static unsigned long g_n_ctor = 0;
static void ctor_fr(cxxstr *self, const char *s) {   // remplacement complet (jamais d'appel à l'original)
    self->ptr = self->u.local;
    if (!s) _ZSt19__throw_logic_errorPKc("basic_string: construction from null is not valid");
    size_t n = strlen(s);
    if (g_fr && n >= 12) {
        const entry_t *e = tab_get(s, n);
        if (e && is_phrase(e->key, e->klen)) { s = e->val; n = e->vlen; g_n_ctor++; }
    }
    if (n > 15) { self->ptr = _Znwm(n + 1); self->u.cap = n; }
    memcpy(self->ptr, s, n); self->ptr[n] = 0; self->len = n;
}
static int patch_ctor(void) {
    unsigned char *t = (unsigned char *)CTOR_ADDR;
    if (memcmp(t, CTOR_EXPECTED, sizeof(CTOR_EXPECTED)) != 0) { if (g_log) fprintf(g_log, "  %-22s octets différents → ignoré\n", "constructeur"); return 0; }
    if (unprotect(t, 12) != 0) return -1;
    unsigned char code[12]; emit_absjmp(code, (uint64_t)(uintptr_t)&ctor_fr);
    memcpy(t, code, 12); reprotect(t, 12); __builtin___clear_cache((char *)t, (char *)t + 12);
    if (g_log) fprintf(g_log, "  %-22s OK\n", "constructeur");
    return 1;
}

#define SINK_ADDR 0x1d35dd0UL   /* 53.18 : analyseur de balises (LPAGE, CHAR, VAR, HF...) ; 53.17 : 0x1d2aa10 */
static const unsigned char SINK_EXPECTED[] = { 0xf3,0x0f,0x1e,0xfa, 0x41,0x57, 0x41,0x56, 0x41,0x55, 0x41,0x54 };
// ---------------------------------------------------------------- 3. mode autonome : append / assign / affichage
typedef cxxstr *(*strop_fn)(cxxstr *, const char *);
static strop_fn g_append_orig = NULL, g_assign_orig = NULL;
static unsigned long g_n_append = 0, g_n_assign = 0;

static const char *lookup_c(const char *s) {
    if (!g_fr || !s || !*s) return NULL;
    const entry_t *e = tab_get(s, strlen(s));
    return e ? e->val : NULL;
}
static cxxstr *append_fr(cxxstr *self, const char *s) {
    const char *t = lookup_c(s);
    if (t) { g_n_append++; s = t; }
    return g_append_orig(self, s);
}
static cxxstr *assign_fr(cxxstr *self, const char *s) {
    const char *t = lookup_c(s);
    if (t) { g_n_assign++; s = t; }
    return g_assign_orig(self, s);
}

// ---------------------------------------------------------------- adresses de cette version du jeu
static const unsigned long BOITES[] = {
    0x2741198, 0x27411b0, 0x27411c8, 0x27411e0, 0x27411f8, 0x2741210, 0x2741228, 0x2741240,
    0x2741258, 0x2741270, 0x2741288, 0x27412a0, 0x27412b8, 0x27412d0, 0x27412e8, 0x2741300,
    0x2741318, 0x2741330, 0x2741348, 0x2741360, 0x2741378, 0x2741390, 0x27413a8, 0x27413c0,
    0x27413d8, 0x27413f0, 0x2741408, 0x2741420, 0x2741438, 0x2741450, 0x2741468, 0x2741480,
    0x2741498, 0x27414b0, 0x27414c8, 0x27414e0, 0x27414f8, 0x2741510, 0x2741528, 0x2741540,
    0x2741558, 0x2741570, 0x2741588, 0x27415a0, 0x27415b8, 0x27415d0, 0x27415e8, 0x2741600,
    0x2741618, 0x2741630, 0x2741648, 0x2741660, 0x2741678, 0x2741690, 0x27416a8, 0x27416c0,
    0x27416d8, 0x27416f0, 0x2741708, 0x2741720, 0x2741738, 0x2741750, 0x2741768, 0x2741780,
    0x2741798, 0x27417b0, 0x27417c8, 0x27417e0, 0x27417f8, 0x2741810, 0x2741828, 0x2741840,
    0x2741858, 0x2741870, 0x2741888, 0x27418a0, 0x27418b8, 0x27418d0, 0x27418e8, 0x2741900,
    0x2741918, 0x2741930, 0x2741948, 0x2741960, 0x2741978, 0x2741990, 0x27419a8, 0x27419c0,
    0x27419d8, 0x27419f0, 0x2741a08, 0x2741a20, 0x2741a38, 0x2741a50, 0x2741a68, 0x2741a80,
    0x2741a98, 0x2741ab0, 0x2741ac8, 0x2741ae0, 0x2741af8, 0x2741b10, 0x2741b28, 0x2741b40,
    0x2741b58, 0x2741b70, 0x2741b88, 0x2741ba0, 0x2741bb8, 0x2741bd0, 0x2741be8, 0x2741c00,
    0x2741c18, 0x2741c30, 0x2741c48, 0x2741c60, 0x2741c78, 0x2741c90, 0x2741ca8, 0x2741cc0,
    0x2741cd8, 0x2741cf0, 0x2741d08, 0x2741d20, 0x2741d38, 0x2741d50, 0x2741d68, 0x2741d80,
    0x2741d98, 0x2741db0, 0x2741dc8, 0x2741de0, 0x2741df8, 0x2741e10, 0x2741e28, 0x2741e40,
    0x2741e58, 0x2741e70, 0x2741e88, 0x2741ea0, 0x2741eb8, 0x2741ed0, 0x2741ee8, 0x2741f00,
    0x2741f18, 0x2741f30, 0x2741f48, 0x2741f60, 0x2741f78, 0x2741f90, 0x2741fa8, 0x2741fc0,
    0x2741fd8, 0x2741ff0, 0x2742008, 0x2742020, 0x2742038, 0x2742050, 0x2742068, 0x2742080,
    0x2742098, 0x27420b0, 0x27420c8, 0x27420e0, 0x27420f8, 0x2742110, 0x2742128, 0x2742140,
    0x2742158, 0x2742170, 0x2742188, 0x27421a0, 0x27421b8, 0x27421d0, 0x27421e8, 0x2742200,
    0x2742218, 0x2742230, 0x2742248, 0x2742260, 0x2742278, 0x2742290, 0x27422a8, 0x27422c0,
    0x27422d8, 0x27422f0, 0x2742308, 0x2742320, 0x2742338, 0x2742350, 0x2742368, 0x2742380,
    0x2742398, 0x27423b0, 0x27423c8, 0x27423e0, 0x27423f8, 0x2742410, 0x2742428, 0x2742440,
    0x2742458, 0x2742470, 0x2742488, 0x27424a0, 0x27424b8, 0x27424d0, 0x27424e8, 0x2742500,
    0x2742518, 0x2742530, 0x2742548, 0x2742560, 0x2742578, 0x2742590, 0x27425a8, 0x27425c0,
    0x27425d8, 0x27425f0, 0x2742608, 0x2742620, 0x2742638, 0x2742650, 0x2742668, 0x2742680,
    0x2742698, 0x27426b0, 0x27426c8, 0x27426e0, 0x27426f8, 0x2742710, 0x2742728, 0x2742740,
    0x2742758, 0x2742770, 0x2742788, 0x27427a0, 0x27427b8, 0x27427d0, 0x27427e8, 0x2742800,
    0x2742818, 0x2742830, 0x2742848, 0x2742860, 0x2742878, 0x2742890, 0x27428a8, 0x27428c0,
    0x27428d8, 0x27428f0, 0x2742908, 0x2742920, 0x2742938, 0x2742950, 0x2742968, 0x2742980,
    0x2742998, 0x27429b0, 0x27429c8, 0x27429e0, 0x27429f8, 0x2742a10, 0x2742a28, 0x2742a40,
    0x2742a58, 0x2742a70, 0x2742a88, 0x2742aa0, 0x2742ab8, 0x2742ad0, 0x2742ae8, 0x2742b00,
    0x2742b18, 0x2742b30, 0x2742b48, 0x2742b60, 0x2742b78, 0x2742b90, 0x2742ba8, 0x2742bc0,
    0x2742bd8, 0x2742bf0, 0x2742c08, 0x2742c20, 0x2742c38, 0x2742c50, 0x2742c68, 0x2742c80,
    0x2742c98, 0x2742cb0, 0x2742cc8, 0x2742ce0, 0x2742cf8, 0x2742d10, 0x2742d28, 0x2742d40,
    0x2742d58, 0x2742d70, 0x2742d88, 0x2742da0, 0x2742db8, 0x2742dd0, 0x2742de8, 0x2742e00,
    0x2742e18, 0x2742e30, 0x2742e48, 0x2742e60, 0x2742e78, 0x2742e90, 0x2742ea8, 0x2742ec0,
    0x2742ed8, 0x2742ef0, 0x2742f08, 0x2742f20, 0x2742f38, 0x2742f50, 0x2742f68, 0x2742f80,
    0x2742f98, 0x2742fb0, 0x2742fc8, 0x2742fe0, 0x2742ff8, 0x2743010, 0x2743028, 0x2743040,
    0x2743058, 0x2743070, 0x2743088, 0x27430a0, 0x27430b8, 0x27430d0, 0x27430e8, 0x2743100,
    0x2743118, 0x2743130, 0x2743148, 0x2743160, 0x2743178, 0x2743190, 0x27431a8, 0x27431c0,
    0x27431d8, 0x27431f0, 0x2743208, 0x2743220, 0x2743238, 0x2743250, 0x2743268, 0x2743280,
    0x2743298, 0x27432b0, 0x27432c8, 0x27432e0, 0x27432f8, 0x2743310, 0x2743328, 0x2743340,
    0x2743358, 0x2743370, 0x2743388, 0x27433a0, 0x27433b8, 0x27433d0, 0x27433e8, 0x2743400,
    0x2743418, 0x2743430, 0x2743448, 0x2743460, 0x2743478, 0x2743490, 0x27434a8, 0x27434c0,
    0x27434d8, 0x27434f0, 0x2743508, 0x2743520, 0x2743538, 0x2743550, 0x2743568, 0x2743580,
    0x2743598, 0x27435b0, 0x27435c8, 0x27435e0, 0x27435f8, 0x2743610, 0x2743628, 0x2743640,
    0x2743658, 0x2743670, 0x2743688, 0x27436a0, 0x27436b8, 0x27436d0, 0x27436e8, 0x2743700,
    0x2743718, 0x2743730, 0x2743748, 0x2743760, 0x2743778, 0x2743790, 0x27437a8, 0x27437c0,
    0x27437d8, 0x27437f0, 0x2743808, 0x2743820, 0x2743838, 0x2743850, 0x2743868, 0x2743880,
    0x2743898, 0x27438b0, 0x27438c8, 0x27438e0, 0x27438f8, 0x2743910, 0x2743928, 0x2743940,
    0x2743958, 0x2743970, 0x2743988, 0x27439a0, 0x27439b8, 0x27439d0, 0x27439e8, 0x2743a00,
    0x2743a18, 0x2743a30, 0x2743a48, 0x2743a60, 0x2743a78, 0x2743a90, 0x2743aa8, 0x2743ac0,
    0x2743ad8, 0x2743af0, 0x2743b08, 0x2743b20, 0x2743b38, 0x2743b50, 0x2743b68, 0x2743b80,
    0x2743b98, 0x2743bb0, 0x2743bc8, 0x2743be0, 0x2743bf8, 0x2743c10, 0x2743c28, 0x2743c40,
    0x2743c58, 0x2743c70, 0x2743c88, 0x2743ca0, 0x2743cb8, 0x2743cd0, 0x2743ce8, 0x2743d00,
    0x2743d18, 0x2743d30, 0x2743d48, 0x2743d60, 0x2743d78, 0x2743d90, 0x2743da8, 0x2743dc0,
    0x2743dd8, 0x2743df0, 0x2743e08, 0x2743e20, 0x2743e38, 0x2743e50, 0x2743e68, 0x2743e80,
    0x2743e98, 0x2743eb0, 0x2743ec8, 0x2743ee0, 0x2743ef8, 0x2743f10, 0x2743f28, 0x2743f40,
    0x2743f58, 0x2743f70, 0x2743f88, 0x2743fa0, 0x2743fb8, 0x2743fd0, 0x2743fe8, 0x2744000,
    0x2744018, 0x2744030, 0x2744048, 0x2744060, 0x2744078, 0x2744090, 0x27440a8, 0x27440c0,
    0x27440d8, 0x27440f0, 0x2744108, 0x2744120, 0x2744138, 0x2744150, 0x2744168, 0x2744180,
    0x2744198, 0x27441b0, 0x27441c8, 0x27441e0, 0x27441f8, 0x2744210, 0x2744228, 0x2744240,
    0x2744258, 0x2744270, 0x2744288, 0x27442a0, 0x27442b8, 0x27442d0, 0x27442e8, 0x2744300,
    0x2744318, 0x2744330, 0x2744348, 0x2744360, 0x2744378, 0x2744390, 0x27443a8, 0x27443c0,
    0x27443d8, 0x27443f0, 0x2744408, 0x2744420, 0x2744438, 0x2744450, 0x2744468, 0x2744480,
    0x2744498, 0x27444b0, 0x27444c8, 0x27444e0, 0x27444f8, 0x2744510, 0x2744528, 0x2744540,
    0x2744558, 0x2744570, 0x2744588, 0x27445a0, 0x27445b8, 0x27445d0, 0x27445e8, 0x2744600,
    0x2744618, 0x2744630, 0x2744648, 0x2744660, 0x2744678, 0x2744690, 0x27446a8, 0x27446c0,
    0x27446d8, 0x27446f0, 0x2744708, 0x2744720, 0x2744738, 0x2744750, 0x2744768, 0x2744780,
    0x2744798, 0x27447b0, 0x27447c8, 0x27447e0, 0x27447f8, 0x2744810, 0x2744828, 0x2744840,
    0x2744858, 0x2744870, 0x2744888, 0x27448a0, 0x27448b8, 0x27448d0, 0x27448e8, 0x2744900,
    0x2744918, 0x2744930, 0x2744948, 0x2744960, 0x2744978, 0x2744990, 0x27449a8, 0x27449c0,
    0x27449d8, 0x27449f0, 0x2744a08, 0x2744a20, 0x2744a38, 0x2744a50, 0x2744a68, 0x2744a80,
    0x2744a98, 0x2744ab0, 0x2744ac8, 0x2744ae0, 0x2744af8, 0x2744b10, 0x2744b28, 0x2744b40,
    0x2744b58, 0x2744b70, 0x2744b88, 0x2744ba0, 0x2744bb8, 0x2744bd0, 0x2744c00, 0x2744c50,
    0x2744ca8, 0x2862210,
};
static const unsigned long FICHES[][2] = {
    {0x273d6f8,0x273d710},{0x273d958,0x273d970},{0x273d998,0x273d9b0},
    {0x273dac8,0x273dae0},{0x273db50,0x273db68},{0x273db90,0x273dba8} };
#define VS_OPEN ((volatile unsigned char *)0x273bef8)
#define BOITES_N (sizeof BOITES / sizeof BOITES[0])
#define BOITE(k) ((uintptr_t)BOITES[k])
#define FICHES_N (sizeof FICHES / sizeof FICHES[0])
#define FICHE(k, i) ((uintptr_t)FICHES[k][i])
#define GPS_DIMX_POS 0xA44
#include "../commun/affichage.h"
// octets d'origine (53.17 Linux) — instructions entières, sans adressage relatif
static const unsigned char APPEND_EXP[14] = { 0xf3,0x0f,0x1e,0xfa, 0x41,0x55, 0x49,0x89,0xf5, 0x41,0x54, 0x49,0x89,0xfc };
static const unsigned char ASSIGN_EXP[13] = { 0xf3,0x0f,0x1e,0xfa, 0x41,0x56, 0x41,0x55, 0x49,0x89,0xf5, 0x41,0x54 };
static const unsigned char ADDST_EXP[14]  = { 0xf3,0x0f,0x1e,0xfa, 0x41,0x55, 0x41,0x54, 0x55, 0x53, 0x48,0x83,0xec,0x38 };
static const unsigned char PARA_EXP[12]   = { 0xf3,0x0f,0x1e,0xfa, 0x41,0x57, 0x41,0x56, 0x41,0x55, 0x41,0x54 };
static const unsigned char ADDSTF_EXP[12] = { 0xf3,0x0f,0x1e,0xfa, 0x41,0x56, 0x41,0x55, 0x41,0x54, 0x55, 0x53 };

#define SYM_APPEND "_ZNSt7__cxx1112basic_stringIcSt11char_traitsIcESaIcEE6appendEPKc"
#define SYM_ASSIGN "_ZNSt7__cxx1112basic_stringIcSt11char_traitsIcESaIcEE6assignEPKc"
#define SYM_ADDST  "_ZN9graphicst5addstERKNSt7__cxx1112basic_stringIcSt11char_traitsIcESaIcEEE13justificationi"
#define SYM_TOPADD "_ZN9graphicst9top_addstERKNSt7__cxx1112basic_stringIcSt11char_traitsIcESaIcEEE13justificationi"
#define SYM_PARA   "_ZN17curses_text_boxst13add_paragraphERKNSt7__cxx1112basic_stringIcSt11char_traitsIcESaIcEEEi"
#define SYM_TOPADDF "_ZN9graphicst14top_addst_flagERKNSt7__cxx1112basic_stringIcSt11char_traitsIcESaIcEEE13justificationij"
#define SYM_ADDSTF "_ZN9graphicst10addst_flagERKNSt7__cxx1112basic_stringIcSt11char_traitsIcESaIcEEE13justificationij"
#define APPEND_ADDR 0x83bed0UL
#define ASSIGN_ADDR 0xb0a1e0UL

#define SYM_SEP "_Z15separate_stringRKNSt7__cxx1112basic_stringIcSt11char_traitsIcESaIcEEERSt6vectorIS4_SaIS4_EEi"
#define SYM_COLST "_ZN9graphicst12addcoloredstEPKcS1_"
static const unsigned char COLST_EXP[12] = { 0xf3,0x0f,0x1e,0xfa, 0x41,0x56, 0x41,0x54, 0x49,0x89,0xf4, 0x55 };
#include <sys/uio.h>
static int lire_sur(const void *a, void *out, size_t n) {
    struct iovec l = { out, n }, r = { (void *)a, n };
    return process_vm_readv(getpid(), &l, 1, &r, 1, 0) == (ssize_t)n;
}
static int chaine_jeu(const void *p, cxxstr *v) { if (!p) return 0; const cxxstr *s = p; v->ptr = s->ptr; v->len = s->len; return v->ptr != NULL; }
static void changer_langue(int fr, const char *origine) {
    g_fr = fr; setenv("TRADFR_EN", g_fr ? "0" : "1", 1);                 // pour la couche DFHack
    tradfr_langue_ecrire("./tradfr/langue", g_fr);                       // gard� pour le prochain lancement
    if (g_log) fprintf(g_log, "%s : %s\n", origine, g_fr ? "fran\x87" "ais" : "anglais");
}
static void sonder_boites(void) {
    if (!g_log) return;
    for (unsigned long a = 0x2700000; a < 0x2800000; a += 8)
        if (boites_valides(a)) fprintf(g_log, "SONDE bo�tes : 1re bo�te � 0x%lx (table : 0x%lx, �cart 0x%lx)\n", a, BOITES[0], a - BOITES[0]);
    fprintf(g_log, "SONDE bo�tes : fin\n");
}
static void patch_autonome(void) {
    void *g = dlopen("libg_src_lib.so", RTLD_NOW | RTLD_NOLOAD);
    if (!g) g = dlopen("./libg_src_lib.so", RTLD_NOW | RTLD_NOLOAD);
    void *a_addst = g ? dlsym(g, SYM_ADDST) : NULL;
    void *a_top   = g ? dlsym(g, SYM_TOPADD) : NULL;
    void *a_flag  = g ? dlsym(g, SYM_ADDSTF) : NULL;
    void *a_para  = g ? dlsym(g, SYM_PARA) : NULL;
    void *a_topflag = g ? dlsym(g, SYM_TOPADDF) : NULL;
    /* No append hook: partial strings must remain untouched. */
    /* No assign hook: preserve names and semantic data. */
    g_addst_orig    = (addst_fn)hook("addst", a_addst, ADDST_EXP, sizeof ADDST_EXP, (void *)&addst_fr);
    g_topaddst_orig = (addst_fn)hook("top_addst", a_top, ADDST_EXP, sizeof ADDST_EXP, (void *)&topaddst_fr);
    g_addstflag_orig = (addst_flag_fn)hook("addst_flag", a_flag, ADDSTF_EXP, sizeof ADDSTF_EXP, (void *)&addstflag_fr);
    g_topaddstflag_orig = (addst_flag_fn)hook("top_addst_flag",a_topflag,ADDSTF_EXP,sizeof ADDSTF_EXP,(void *)&topaddstflag_fr);
    g_para_orig     = (para_fn)hook("add_paragraph", a_para, PARA_EXP, sizeof PARA_EXP, (void *)&para_fr);
    g_tc = calloc(g_tc_cap, sizeof(tcache_t));
    void *a_sep = g ? dlsym(g, SYM_SEP) : NULL;
    void *a_col = g ? dlsym(g, SYM_COLST) : NULL;
    g_sep_orig      = (sep_fn)hook("separate_string", a_sep, PARA_EXP, sizeof PARA_EXP, (void *)&sep_fr);
    g_colst_orig    = (colst_fn)hook("addcoloredst", a_col, COLST_EXP, sizeof COLST_EXP, (void *)&colst_fr);
}

// ---------------------------------------------------------------- points d'entrée du chargeur
__attribute__((visibility("default"))) void dfhooks_init(void) {
    static int done = 0;
    if (done) return;
    done = 1;
    g_log = open_log(LOG_PATH);
    if (g_log) setvbuf(g_log, NULL, _IOLBF, 0);
    g_supported_build = supported_executable();
    if (!g_supported_build) {
        g_fr = 0;
        setenv("TRADFR_EN", "1", 1);
        if (g_log) fprintf(g_log, "ARRET : executable non pris en charge; aucun crochet installe.\n");
        return;
    }
    g_autonome = access(DFINT_LIB, F_OK) != 0;
    g_fr = tradfr_langue_depart("./tradfr/langue", "./tradfr/langue-defaut");
    setenv("TRADFR_EN", g_fr ? "0" : "1", 1);
    if (g_log) fprintf(g_log, "langue au d\x82marrage : %s\n", g_fr ? "fran\x87" "ais" : "anglais");
    if (g_log) fprintf(g_log, "tradfr v3.13-dialogues-1 (v3.22-aides) : démarrage — mode %s\n", g_autonome ? "AUTONOME (F12 = FR/EN)" : "COMPLÉMENT : libdfhooks_dfint.so est encore là, supprime-le pour le mode complet");
    load_dict(g_autonome);
    if (g_log) fprintf(g_log, "entrées chargées : %zu (dont %zu phrases)\n", g_count, g_count_phrases);
    if (!g_count) { if (g_log) fprintf(g_log, "ARRÊT : dictionnaire vide\n"); return; }
    build_prefix_index();
    g_seen = calloc(g_seen_cap, sizeof(uint64_t));
    g_pc = calloc(g_pc_cap, sizeof(pcache_t));
    build_value_set();
    load_modeles();
    if (g_log) fprintf(g_log, "modèles chargés : %d\n", g_nmod);
    g_miss = open_log_cumul(MISS_PATH);              // v3.21 : cumulatif, toutes les parties
    g_brut = open_log("./tradfr/brut.txt");
    if (g_brut) setvbuf(g_brut, NULL, _IOLBF, 0);
    g_brut_seen = calloc(g_brut_cap, sizeof(uint64_t));
    load_reglages();
    /* No constructor hook: translate completed display text only. */
    g_sink_orig = (sink_fn)hook("mise en page", (void *)SINK_ADDR, SINK_EXPECTED, sizeof SINK_EXPECTED, (void *)&sink_fr);
    if (g_autonome) patch_autonome();
}

__attribute__((visibility("default"))) void dfhooks_shutdown(void) {
    if (g_log) {
        fprintf(g_log, "traductions pendant la partie : constructeur %lu, fenêtres %lu, append %lu, assign %lu, affichage %lu, paragraphes %lu, modèles %lu, fiches %lu, infobulles %lu, lignes colorées %lu\n",
                g_n_ctor, g_n_sink, g_n_append, g_n_assign, g_n_addst, g_n_para, g_n_modeles, g_n_fiches, g_n_sep, g_n_colst);
        fclose(g_log); g_log = NULL;
    }
    if (g_miss) { fclose(g_miss); g_miss = NULL; }
    if (g_brut) { fclose(g_brut); g_brut = NULL; }
}

__attribute__((visibility("default"))) int dfhooks_sdl_event(void *ev) { return evenement_touche(ev); }
__attribute__((visibility("default"))) void dfhooks_update(void) {}
__attribute__((visibility("default"))) void dfhooks_prerender(void) {
    g_image++;
    if (g_supported_build && g_autonome) lire_demande_langue();
    if (!g_boites_faites && g_autonome) { g_boites_faites = 1; if (getenv("PGM_SONDE_BOITES")) sonder_boites(); retraduire_boites(); }
    appliquer_langue_boites();
    if (g_autonome) traduire_fiches();
}
__attribute__((visibility("default"))) void dfhooks_sdl_loop(void) {}
__attribute__((visibility("default"))) int dfhooks_ncurses_key(int k) { (void)k; return 0; }
