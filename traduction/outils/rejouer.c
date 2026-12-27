// Rejoue des textes anglais dans le vrai moteur, hors du jeu. Entrée : un texte par ligne (cp850), précédé de « [ecran] » ou autre.
// Sortie : « = texte » si rien n'est traduit, « > texte<TAB>français » sinon.
#ifdef _WIN32
#include "../windows/pgm-win.c"
#include <fcntl.h>
#include <io.h>
#else
#include "../linux/tradfr.c"
#endif
static char ligne[1 << 20];
static char *copie(const char *s, size_t n) { char *r = malloc(n + 1); memcpy(r, s, n); r[n] = 0; return r; }
static int ecran(const cxxstr *s, char **v, size_t *vl) {
    const entry_t *e = lookup_str(s);
    if (e) { *v = copie(e->val, e->vlen); *vl = e->vlen; return 1; }
    if (modele_lookup(s->ptr, s->len, v, vl)) return 1;
    char o[512], suf[128]; size_t on = 0, sn = 0;
    if (sans_etiquettes(s->ptr, s->len, o, &on, suf, &sn) && on) {
        const entry_t *e2 = tab_get(o, on);
        if (!e2 && o[0] >= 'A' && o[0] <= 'Z') { o[0] += 32; e2 = tab_get(o, on); if (!e2) o[0] -= 32; }
        if (e2) { *v = copie(e2->val, e2->vlen); *vl = e2->vlen; return 1; }
        if (modele_lookup(o, on, v, vl)) return 1;
    }
    return 0;
}
int main(void) {
    g_fr = 1; g_autonome = 1;
#ifdef _WIN32
    _setmode(0, _O_BINARY); _setmode(1, _O_BINARY);
#endif
    load_dict(1); build_prefix_index();
    g_seen = calloc(g_seen_cap, sizeof(uint64_t)); g_pc = calloc(g_pc_cap, sizeof(pcache_t)); g_brut_seen = calloc(g_brut_cap, sizeof(uint64_t));
    build_value_set(); load_modeles();
    char *l = ligne; size_t n;
    while (fgets(l, sizeof ligne, stdin) && (n = strlen(l))) {
        if (l[n-1] == '\n') l[--n] = 0;
        char *p = l; int ec = 1;
        if (*p == '[') { char *q = strstr(p, "] "); if (q) { ec = !strncmp(p, "[ecran]", 7); p = q + 2; } }
        size_t len = strlen(p), vl = 0; if (!len) continue;
        cxxstr s; tmp_make(&s, p, len); char *v = NULL;
        int ok = ec ? ecran(&s, &v, &vl) : (v = (p != l && l[1] == 'p' ? traduire_texte : traduire_complet)(p, len, &vl)) != NULL;
        if (!ok && ec && is_value(p, len)) { printf("> %s\t(deja francais)\n", p); continue; }
        if (ok) printf("> %s\t%.*s\n", p, (int)vl, v); else printf("= %s\n", p);
    }
    return 0;
}
