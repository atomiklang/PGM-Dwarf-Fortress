// Moteur de traduction commun � Linux et Windows : texte anglais -> texte fran�ais. Fichier en cp850.
// Aucune adresse du jeu, aucun crochet ici : seulement du texte. Inclus par linux/tradfr.c et windows/pgm-win.c, qui fournissent avant
// g_log, g_fr, DICT_PATH, MODELES_PATH, memmem et les allocations contr�l�es.
// ---------------------------------------------------------------- dictionnaire
typedef struct { char *key; char *val; size_t klen; size_t vlen; } entry_t;
static entry_t *g_tab = NULL;
static size_t g_cap = 0, g_count = 0, g_count_phrases = 0;

static uint64_t fnv1a(const char *s, size_t n) {
    uint64_t h = 1469598103934665603ULL;
    for (size_t i = 0; i < n; i++) { h ^= (unsigned char)s[i]; h *= 1099511628211ULL; }
    return h;
}
static void tab_put(char *k, size_t kl, char *v, size_t vl) {
    size_t i = fnv1a(k, kl) & (g_cap - 1);
    while (g_tab[i].key) {
        if (g_tab[i].klen == kl && memcmp(g_tab[i].key, k, kl) == 0) { free(k); free(v); return; }
        i = (i + 1) & (g_cap - 1);
    }
    g_tab[i].key = k; g_tab[i].klen = kl; g_tab[i].val = v; g_tab[i].vlen = vl; g_count++;
}
static const entry_t *tab_get(const char *k, size_t kl) {
    if (!g_tab || kl == 0) return NULL;
    size_t i = fnv1a(k, kl) & (g_cap - 1);
    while (g_tab[i].key) {
        if (g_tab[i].klen == kl && memcmp(g_tab[i].key, k, kl) == 0) return &g_tab[i];
        i = (i + 1) & (g_cap - 1);
    }
    return NULL;
}
/* PGM : comme tab_get, mais accepte une majuscule en debut (debut de ligne : "Muskmelon vines") */
static const entry_t *tab_get_ci(const char *k, size_t kl) {
    const entry_t *e = tab_get(k, kl); if (e || !kl || kl > 300 || !(k[0] >= 'A' && k[0] <= 'Z')) return e;
    char low[304]; memcpy(low, k, kl); low[0] = (char)(low[0] + 32); return tab_get(low, kl);
}
static int is_phrase(const char *k, size_t kl) { return kl >= 12 && memchr(k, ' ', kl) != NULL; }

static char *read_field(const char **pp, const char *end, size_t *outlen) {
    const char *p = *pp;
    if (p >= end || *p != '"') return NULL;
    p++;
    size_t cap = 256, n = 0; int closed = 0;
    char *buf = malloc(cap);
    while (p < end) {
        char c = *p;
        if (c == '"') {
            if (p + 1 < end && p[1] == '"') { c = '"'; p += 2; }
            else { p++; closed = 1; break; }
        } else p++;
        if (n + 2 > cap) { if (cap >= (1u << 20)) { free(buf); return NULL; } cap *= 2; buf = realloc(buf, cap); }
        buf[n++] = c;
    }
    if (!closed) { free(buf); return NULL; }
    buf[n] = 0; *outlen = n; *pp = p;
    return buf;
}

// toutes = 1 : on garde toutes les entrées (mode autonome) ; 0 : seulement les phrases
static void load_dict(int toutes) {
    FILE *f = fopen(DICT_PATH, "rb");
    if (!f) { if (g_log) fprintf(g_log, "ERREUR : dictionnaire introuvable (%s)\n", DICT_PATH); return; }
    if (fseek(f, 0, SEEK_END) != 0) { fclose(f); return; }
    long sz = ftell(f);
    if (sz < 0 || sz > (32L << 20) || fseek(f, 0, SEEK_SET) != 0) { fclose(f); return; }
    char *data = malloc((size_t)sz + 1);
    if (fread(data, 1, (size_t)sz, f) != (size_t)sz) { fclose(f); free(data); return; }
    fclose(f); data[sz] = 0;
    g_cap = 262144;                                  // 63 000 entr�es le 25/12 : avec 131072, la limite (la moiti�) �tait presque atteinte
    g_tab = calloc(g_cap, sizeof(entry_t));
    const char *p = data, *end = data + sz;
    while (p < end) {
        while (p < end && (*p == '\r' || *p == '\n')) p++;
        if (p >= end) break;
        size_t kl = 0, vl = 0;
        char *k = read_field(&p, end, &kl);
        if (!k) { while (p < end && *p != '\n') p++; continue; }
        if (p < end && *p == ',') p++;
        char *v = read_field(&p, end, &vl);
        while (p < end && *p != '\n') p++;
        if (!v) { free(k); continue; }
        int ph = is_phrase(k, kl);
        if (vl > 0 && kl > 0 && (toutes || ph) && g_count < g_cap / 2) { tab_put(k, kl, v, vl); if (ph) g_count_phrases++; }
        else { free(k); free(v); }
    }
    free(data);
}

// index des phrases par préfixe de 8 octets (pour la mise en page)
typedef struct { uint64_t h; const entry_t *e; } pidx_t;
static pidx_t *g_pidx = NULL; static size_t g_pcap = 0;
static void build_prefix_index(void) {
    g_pcap = g_cap * 2;
    g_pidx = calloc(g_pcap, sizeof(pidx_t));
    for (size_t i = 0; i < g_cap; i++) {
        const entry_t *e = &g_tab[i];
        if (!e->key || e->klen < 16 || !is_phrase(e->key, e->klen)) continue;
        uint64_t h = fnv1a(e->key, 8);
        size_t j = h & (g_pcap - 1);
        while (g_pidx[j].e) j = (j + 1) & (g_pcap - 1);
        g_pidx[j].h = h; g_pidx[j].e = e;
    }
}
static const entry_t *longest_at(const char *p, size_t rem) {
    if (rem < 16) return NULL;
    uint64_t h = fnv1a(p, 8);
    size_t j = h & (g_pcap - 1);
    const entry_t *best = NULL;
    while (g_pidx[j].e) {
        const entry_t *e = g_pidx[j].e;
        if (g_pidx[j].h == h && e->klen <= rem && (!best || e->klen > best->klen) && memcmp(p, e->key, e->klen) == 0) best = e;
        j = (j + 1) & (g_pcap - 1);
    }
    return best;
}

// ---------------------------------------------------------------- journal des textes non traduits (débogage)
// Chaque texte affiché sans traduction est noté UNE fois dans tradfr/manquants.txt,
// pour que Claude puisse le traduire ensuite.
static FILE *g_miss = NULL;
// textes déjà en français (valeurs du dictionnaire) : jamais notés comme manquants
static uint64_t *g_vals = NULL; static size_t g_vals_cap = 1u << 18;
static void build_value_set(void) {
    g_vals = calloc(g_vals_cap, sizeof(uint64_t));
    for (size_t i = 0; i < g_cap; i++) if (g_tab[i].key) {
        uint64_t h = fnv1a(g_tab[i].val, g_tab[i].vlen) | 1;
        size_t j = h & (g_vals_cap - 1);
        while (g_vals[j] && g_vals[j] != h) j = (j + 1) & (g_vals_cap - 1);
        g_vals[j] = h;
    }
}
static int is_value(const char *s, size_t n) {
    if (!g_vals) return 0;
    uint64_t h = fnv1a(s, n) | 1; size_t j = h & (g_vals_cap - 1);
    while (g_vals[j]) { if (g_vals[j] == h) return 1; j = (j + 1) & (g_vals_cap - 1); }
    return 0;
}
static uint64_t *g_seen = NULL; static size_t g_seen_cap = 1u << 17, g_seen_n = 0;
static volatile int g_miss_lock = 0;
// PGM : un morceau de phrase deja en francais (fin de ligne coupee) n'est pas un manquant
static int ressemble_francais(const char *s, size_t n) {
    for (size_t i = 0; i < n; i++) { unsigned char c = (unsigned char)s[i]; if (c >= 0x80 && c <= 0xA5) return 1; }
    static const char *FR[] = {"le","la","les","des","du","de","et","un","une","est","pour","que","qui","dans","avec","sur","au","aux",
                               "ce","cette","ces","vous","votre","vos","nous","il","elle","ne","pas","ou","en","sont","peut","leur",0};
    static const char *EN[] = {"the","of","to","is","are","and","for","with","your","you","this","he","she","his","her","in","on","a","an",0};
    /* PGM : compteur FPS et noms propres (tous les mots en Majuscule : mondes, mods, personnages) */
    if (n > 4 && !memcmp(s, "FPS:", 4)) return 1;
    { int mots = 0, maj = 0; size_t k = 0;
      while (k < n) { while (k < n && s[k] == ' ') k++; if (k >= n) break; mots++;
                      if ((s[k] >= 'A' && s[k] <= 'Z') || (s[k] >= '0' && s[k] <= '9') || s[k] == '(' || s[k] == '"') maj++;
                      while (k < n && s[k] != ' ') k++; }
      if (mots >= 2 && mots <= 6 && maj == mots && !memchr(s, '.', n)) return 1; }
    int fr = 0, en = 0; size_t i = 0;
    while (i < n) {
        while (i < n && !((s[i]|32) >= 'a' && (s[i]|32) <= 'z')) i++;
        size_t j = i; while (j < n && (((s[j]|32) >= 'a' && (s[j]|32) <= 'z') || s[j] == '\'')) j++;
        size_t l = j - i;
        if (l) {
            char w[16]; if (l < sizeof w) { for (size_t k = 0; k < l; k++) w[k] = s[i+k] | 32; w[l] = 0;
                for (int k = 0; FR[k]; k++) if (!strcmp(w, FR[k])) fr++;
                for (int k = 0; EN[k]; k++) if (!strcmp(w, EN[k])) en++; }
        }
        i = j;
    }
    return fr > 0 && en == 0;
}
static void note_miss(const char *tag, const char *s, size_t n) {
    if (!g_miss || !g_fr || n < 2 || n > 600) return;
    int lettres = 0;
    for (size_t i = 0; i < n && lettres < 2; i++) { char c = s[i]; if ((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z')) lettres++; }
    if (lettres < 2 || ressemble_francais(s, n)) return;
    uint64_t h = fnv1a(s, n) | 1;
    {   // pré-vérification sans verrou : un texte déjà noté (cas de chaque image) ressort tout de suite
        size_t i = h & (g_seen_cap - 1);
        while (g_seen[i]) { if (g_seen[i] == h) return; i = (i + 1) & (g_seen_cap - 1); }
    }
    int deja_fr = is_value(s, n);
    while (__sync_lock_test_and_set(&g_miss_lock, 1)) ;
    if (g_seen_n < g_seen_cap / 2) {
        size_t i = h & (g_seen_cap - 1);
        while (g_seen[i] && g_seen[i] != h) i = (i + 1) & (g_seen_cap - 1);
        if (!g_seen[i]) {
            g_seen[i] = h; g_seen_n++;
            if (deja_fr) { __sync_lock_release(&g_miss_lock); return; }   // déjà en français : mémorisé, jamais écrit
            fprintf(g_miss, "[%s] ", tag);
            for (size_t k = 0; k < n; k++) { char c = s[k]; fputc((c == '\n' || c == '\r') ? ' ' : c, g_miss); }
            fputc('\n', g_miss);
        }
    }
    __sync_lock_release(&g_miss_lock);
}


// ---------------------------------------------------------------- modèles (ordre des mots à la française)
// Fichier tradfr/modeles.txt, une règle par ligne :  anglais => français
// {a} {b} … = morceaux variables, traduits avec le dictionnaire ; {a!} = recopié tel quel.
// Ex. : Make {m} {o} => Fabriquer {o} en {m}
#define MAXTOK 12
typedef struct { int cap; int raw; int gen; const char *lit; size_t len; } tok_t;   // gen : 1 = féminin {x*}, 2 = masculin {x+}   // cap>=0 : variable n°cap
typedef struct { tok_t in[MAXTOK]; int nin; tok_t out[MAXTOK]; int nout; int ncap; int raw[8]; int connu[8]; int trad[8]; } modele_t;
static modele_t *g_mod = NULL; static int g_nmod = 0;
static int *g_dialogue_idx=NULL;static int g_ndialogue=0;
static int modele_dialogue(const modele_t *m);

static int parse_side(const char *p, const char *end, tok_t *t, int *nt, char names[8], int *ncap, int define, int *rawflags, int *connu, int *trad) {
    *nt = 0;
    while (p < end && *nt < MAXTOK) {
        if (*p == '{') {
            const char *q = memchr(p, '}', (size_t)(end - p)); if (!q || q - p < 2) return 0;
            if (*nt && t[*nt - 1].cap >= 0) return 0;
            char nm = p[1]; int raw = (q - p >= 3 && q[-1] == '!'); int low = (q - p >= 3 && q[-1] == '~') ? 1 : (q - p >= 3 && q[-1] == '^') ? 2 : 0;
            int gen = (q - p >= 3 && q[-1] == '*') ? 1 : (q - p >= 3 && q[-1] == '+') ? 2 : 0;
            int idx = -1;
            for (int i = 0; i < *ncap; i++) if (names[i] == nm) idx = i;
            if (idx < 0) { if (!define || *ncap >= 8) return 0; idx = (*ncap)++; names[idx] = nm; rawflags[idx] = raw; connu[idx] = (q[-1] == '?') ? 1 : (q[-1] == '#') ? 2 : (q[-1] == '@') ? 3 : 0; trad[idx] = (q[-1] == '%'); }
            t[*nt].cap = idx; t[*nt].raw = low; t[*nt].gen = gen; t[*nt].lit = NULL; t[*nt].len = 0; (*nt)++;
            p = q + 1;
        } else {
            const char *q = p; while (q < end && *q != '{') q++;
            t[*nt].cap = -1; t[*nt].gen = 0; t[*nt].lit = p; t[*nt].len = (size_t)(q - p); (*nt)++;
            p = q;
        }
    }
    return p == end;
}
static void load_modeles(void) {
    FILE *f = fopen(MODELES_PATH, "rb"); if (!f) return;
    static char line[1024]; int cap = 64; g_mod = calloc((size_t)cap, sizeof(modele_t));
    while (fgets(line, sizeof line, f)) {
        size_t n = strlen(line);
        if (n == sizeof line - 1 && line[n - 1] != '\n') {
            int next; while ((next = fgetc(f)) != EOF && next != '\n') {}
            continue;
        }
        while (n && (line[n-1] == '\n' || line[n-1] == '\r')) line[--n] = 0;
        if (!n || line[0] == '#') continue;
        char *sep = strstr(line, " => "); if (!sep) continue;
        char *copy = malloc(n + 1); memcpy(copy, line, n + 1);
        char *a = copy, *aend = copy + (sep - line), *b = aend + 4, *bend = copy + n;
        if (g_nmod >= cap) { cap *= 2; g_mod = realloc(g_mod, (size_t)cap * sizeof(modele_t)); }
        modele_t *m = &g_mod[g_nmod]; memset(m, 0, sizeof *m);
        char names[8]; int ncap = 0;
        if (!parse_side(a, aend, m->in, &m->nin, names, &ncap, 1, m->raw, m->connu, m->trad)) { free(copy); continue; }
        if (!parse_side(b, bend, m->out, &m->nout, names, &ncap, 0, m->raw, m->connu, m->trad)) { free(copy); continue; }
        m->ncap = ncap; g_nmod++;
    }
    fclose(f);
    g_dialogue_idx=calloc((size_t)g_nmod,sizeof(int));
    for(int i=0;i<g_nmod;i++)if(modele_dialogue(&g_mod[i]))g_dialogue_idx[g_ndialogue++]=i;
}
static size_t lpage_span(const char *s,size_t n);
static int match_tok_budget(const modele_t *m, int ti, const char *s, size_t n, size_t pos, size_t cs[8], size_t ce[8], unsigned *budget) {
    if (!*budget) return 0;
    --*budget;
    if (ti == m->nin) return pos == n;
    const tok_t *t = &m->in[ti];
    if (t->cap < 0) {
        if (pos + t->len > n || memcmp(s + pos, t->lit, t->len) != 0) return 0;
        return match_tok_budget(m, ti + 1, s, n, pos + t->len, cs, ce, budget);
    }
    if (ti + 1 == m->nin) { if (pos >= n) return 0; cs[t->cap] = pos; ce[t->cap] = n; return 1; }
    const tok_t *nx = &m->in[ti + 1];               // la variable s'arrête avant le prochain texte fixe
    size_t first=pos+1, initial_link=lpage_span(s+pos,n-pos);
    if(initial_link)first=pos+initial_link;
    for (size_t e = first; e + nx->len <= n; e++) {
        size_t span=lpage_span(s+e,n-e);
        if(span) {e+=span;if(e+nx->len>n)break;}
        if (e >= pos + 2 && s[e - 1] == ' ' && (s[e - 2] == '.' || s[e - 2] == ':' || s[e - 2] == '!' || s[e - 2] == '?')) break;   // une variable ne traverse pas une fin de phrase
        if (memcmp(s + e, nx->lit, nx->len) != 0) continue;
        cs[t->cap] = pos; ce[t->cap] = e;
        if (match_tok_budget(m, ti + 1, s, n, e, cs, ce, budget)) return 1;
    }
    return 0;
}
static int match_tok(const modele_t *m, int ti, const char *s, size_t n, size_t pos, size_t cs[8], size_t ce[8]) {
    unsigned budget = 2048;
    return match_tok_budget(m, ti, s, n, pos, cs, ce, &budget);
}
static void buf_add(char **b, size_t *bn, size_t *bc, const char *src, size_t l) {
    if (*bn > (SIZE_MAX - 33) / 2 || l > (SIZE_MAX - 33) / 2 - *bn) allocation_failure();
    if (*bn + l + 1 > *bc) { *bc = (*bn + l + 1) * 2 + 32; *b = realloc(*b, *bc); }
    memcpy(*b + *bn, src, l); *bn += l;
}
static char *apply_modeles(const char *s, size_t n, size_t *outn);
static char *traduire_liste(const char *s, size_t n, size_t *outn, int strict);
static int g_depth = 0;

// ---------------------------------------------------------------- accords (v3.7)
// Formes inclusives « heureux(se) », « satisfait(e) » → féminin ou masculin.
// Ne touche pas aux pluriels « (s) », « (x) », « (es) ».
static int lettre(unsigned char c) { return (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || c >= 0x80; }
static int fin_par(const char *b, size_t bl, const char *suf) { size_t k = strlen(suf); return bl >= k && memcmp(b + bl - k, suf, k) == 0; }
static void genre_resoudre(const char *s, size_t n, int fem, char **b, size_t *bn, size_t *bc) {
    size_t i = 0;
    while (i < n) {
        if (s[i] == '(' && i > 0 && lettre((unsigned char)s[i - 1])) {
            size_t j = i + 1; while (j < n && j - i <= 6 && lettre((unsigned char)s[j])) j++;
            size_t sl = j - i - 1;
            if (j < n && s[j] == ')' && sl >= 1 && sl <= 5) {
                const char *suf = s + i + 1;
                int pluriel = (sl == 1 && (suf[0] == 's' || suf[0] == 'x')) || (sl == 2 && suf[0] == 'e' && suf[1] == 's');
                if (!pluriel) {
                    // début du mot déjà recopié dans *b : on le retrouve à la fin du tampon
                    size_t ws = *bn; while (ws > 0 && lettre((unsigned char)(*b)[ws - 1])) ws--;
                    size_t bl = *bn - ws; const char *base = *b + ws;
                    int article = (bl == 2 && (memcmp(base, "un", 2) == 0 || memcmp(base, "Un", 2) == 0));
                    if (!article || fem != 1) {
                        if (fem == 1 || fem == 3) {
                            if ((sl == 2 && memcmp(suf, "se", 2) == 0) || (sl == 4 && memcmp(suf, "euse", 4) == 0)) {
                                if (fin_par(base, bl, "x")) { (*bn)--; buf_add(b, bn, bc, "se", 2); }
                                else if (fin_par(base, bl, "eur")) { (*bn)--; buf_add(b, bn, bc, "se", 2); }
                                else buf_add(b, bn, bc, "se", 2);
                            } else if (sl == 2 && memcmp(suf, "ve", 2) == 0 && fin_par(base, bl, "f")) { (*bn)--; buf_add(b, bn, bc, "ve", 2); }
                            else if (sl == 5 && memcmp(suf, "trice", 5) == 0 && fin_par(base, bl, "teur")) { *bn -= 4; buf_add(b, bn, bc, "trice", 5); }
                            else if (sl == 3 && (unsigned char)suf[0] == 0x8a && fin_par(base, bl, "er")) { *bn -= 2; buf_add(b, bn, bc, suf, 3); }   // premier(ère)
                            else buf_add(b, bn, bc, suf, sl);
                        }
                        i = j + 1; continue;                 // masculin : on retire simplement « (…) »
                    }
                }
            }
        }
        buf_add(b, bn, bc, s + i, 1); i++;
    }
}
// « [C:7:0:0] » et autres balises de couleur / mise en page
static size_t balise_len(const char *s, size_t n) {
    if (n < 3 || s[0] != '[') return 0;
    for (size_t k = 1; k < n && k < 20; k++) { if (s[k] == ']') return k >= 2 ? k + 1 : 0; if (s[k] == ' ' || s[k] == '[') return 0; }
    return 0;
}

// Names in LPAGE links are opaque. Translate only a known HF descriptor,
// then remember the remaining proper name so later colored word rendering
// cannot translate it a second time (e.g. a book named "The Bottle").
typedef struct { char *text; size_t length; } name_word_t;
static name_word_t g_name_words[16384];
static size_t g_name_count = 0;
static int protected_name_word(const char *text, size_t length) {
    size_t i = fnv1a(text, length) & 16383;
    while (g_name_words[i].text) {
        if (g_name_words[i].length == length && !memcmp(g_name_words[i].text,text,length)) return 1;
        i = (i + 1) & 16383;
    }
    return 0;
}
static void remember_name_word(const char *text, size_t length) {
    if (!length || length > 512 || g_name_count >= 8192) return;
    size_t i = fnv1a(text,length) & 16383;
    while (g_name_words[i].text) {
        if (g_name_words[i].length == length && !memcmp(g_name_words[i].text,text,length)) return;
        i = (i + 1) & 16383;
    }
    char *copy = malloc(length + 1); memcpy(copy,text,length); copy[length]=0;
    g_name_words[i].text=copy; g_name_words[i].length=length; g_name_count++;
}
static int name_character(unsigned char c) {
    return lettre(c) || (c >= '0' && c <= '9') || c == '-' || c == '\'';
}
static void remember_name(const char *text,size_t length) {
    remember_name_word(text,length);
    size_t i=0;
    while (i<length) {
        if (!name_character((unsigned char)text[i])) {i++; continue;}
        size_t start=i;
        while (i<length && name_character((unsigned char)text[i])) i++;
        remember_name_word(text+start,i-start);
    }
}
static size_t lpage_span(const char *s,size_t n) {
    if (n<8 || memcmp(s,"[LPAGE:",7)) return 0;
    for (size_t i=7;i+8<=n;i++) if (!memcmp(s+i,"[/LPAGE]",8)) return i+8;
    return 0;
}
static const char *hf_prefixes[] = {
    "the human noble ","the high elf ","the wood elf ","the wild elf ",
    "the moon elf ","the sun elf ","the swamp titan ","the forest titan ",
    "the forest dragon ","the forgotten beast ","the lizardfolk ",
    "the human ","the dwarf ","the goblin ","the halfling ","the hydra ",
    "the roc ","the ogress ","the ogre ","the orc ","the kobold ",
    "le human noble ","le high elf ","le wood elf ","le wild elf ",
    "le moon elf ","le sun elf ","le swamp titan ","le forest titan ",
    "le forest dragon ","le forgotten beast ","le lizardfolk ",
    "le human ","le dwarf ","le goblin ","le halfling ","le hydra ",
    "le roc ","le ogress ","le ogre ","le orc ","le kobold ",NULL
};
static char *normalize_links(const char *s,size_t n,size_t *outn) {
    int found=0;
    for(size_t k=0;k+7<=n;k++) if(s[k]=='[' && !memcmp(s+k,"[LPAGE:",7)) {found=1;break;}
    if(!found)return NULL;
    char *out=NULL; size_t used=0,cap=0; int changed=0;
    for (size_t i=0;i<n;) {
        size_t span=lpage_span(s+i,n-i);
        if (!span) {buf_add(&out,&used,&cap,s+i,1);i++;continue;}
        size_t tag=0;
        while (tag<span && s[i+tag]!=']') tag++;
        if (tag>=span || tag+1>span-8) {buf_add(&out,&used,&cap,s+i,span);i+=span;continue;}
        tag++;
        size_t inner=span-tag-8, prefix=0;
        const entry_t *e=NULL;
        if (span>=10 && !memcmp(s+i,"[LPAGE:HF:",10)) {
            for (int k=0;hf_prefixes[k];k++) {
                size_t length=strlen(hf_prefixes[k]);
                if (inner>=length && !memcmp(s+i+tag,hf_prefixes[k],length)) {
                    e=tab_get(hf_prefixes[k],length);if(e) prefix=length;
                    break;
                }
            }
        }
        remember_name(s+i+tag+prefix,inner-prefix);
        buf_add(&out,&used,&cap,s+i,tag);
        if(e) {buf_add(&out,&used,&cap,e->val,e->vlen);changed=1;}
        buf_add(&out,&used,&cap,s+i+tag+prefix,inner-prefix);
        buf_add(&out,&used,&cap,"[/LPAGE]",8);
        i+=span;
    }
    if (!changed) {free(out);return NULL;}
    if(!out)out=malloc(1);
    out[used]=0;*outn=used;return out;
}

// Phrases connues à l'intérieur d'un texte, et mots isolés entre deux balises (« [C:6:0:1]bored[C:7:0:0] »)
static int interne(const char *s, size_t n, char **b, size_t *bn, size_t *bc) {
    int changed = 0; size_t i = 0;
    while (i < n) {
        size_t protected_span=lpage_span(s+i,n-i);
        if(protected_span) {buf_add(b,bn,bc,s+i,protected_span);i+=protected_span;continue;}
        if (s[i] == ']' ) {                                  // segment entre deux balises : mot entier
            size_t j = i + 1; while (j < n && s[j] != '[' && j - i < 60) j++;
            if (j < n && s[j] == '[' && j > i + 1 && balise_len(s + j, n - j)) {
                size_t a=i+1,z=j; while(a<z && s[a]==' ')a++; while(z>a && s[z-1]==' ')z--;
                if (protected_name_word(s+a,z-a)) {buf_add(b,bn,bc,s+i,j-i);i=j;continue;}
                const entry_t *e = tab_get(s + i + 1, j - i - 1);
                if (e) { buf_add(b, bn, bc, "]", 1); buf_add(b, bn, bc, e->val, e->vlen); i = j; changed = 1; continue; }
            }
        }
        const entry_t *f = g_pidx ? longest_at(s + i, n - i) : NULL;
        if (f) { buf_add(b, bn, bc, f->val, f->vlen); i += f->klen; changed = 1; }
        else { buf_add(b, bn, bc, s + i, 1); i++; }
    }
    return changed;
}
static void add_capture1(char **b, size_t *bn, size_t *bc, const char *p, size_t l, int raw, int gen) {
    if (!raw) {
        const entry_t *e = NULL;
        if (gen && l < 200) { char k[208]; memcpy(k, gen == 1 ? "fem:" : "mas:", 4); memcpy(k + 4, p, l); e = tab_get(k, l + 4);   // forme accordée écrite à la main
            if (e) { buf_add(b, bn, bc, e->val, e->vlen); return; } }
        e = tab_get(p, l);
        if (e) { buf_add(b, bn, bc, e->val, e->vlen); return; }
        char tmp[256];
        if (l && l < sizeof tmp && p[0] >= 'A' && p[0] <= 'Z') {            // « Fish » → essai « fish »
            memcpy(tmp, p, l); tmp[0] = (char)(tmp[0] + 32); e = tab_get(tmp, l);
            if (e) { size_t a = *bn; buf_add(b, bn, bc, e->val, e->vlen); if ((*b)[a] >= 'a' && (*b)[a] <= 'z') (*b)[a] = (char)((*b)[a] - 32); return; }
        }
        if (l && l < sizeof tmp && p[0] >= 'a' && p[0] <= 'z') {            // « unrotten … » → essai « Unrotten … »
            memcpy(tmp, p, l); tmp[0] = (char)(tmp[0] - 32); e = tab_get(tmp, l);
            if (e) { size_t a = *bn; buf_add(b, bn, bc, e->val, e->vlen); if ((*b)[a] >= 'A' && (*b)[a] <= 'Z') (*b)[a] = (char)((*b)[a] + 32); return; }
        }
        if (g_depth < 4) {                                                   // la variable peut elle-même suivre un modèle
            size_t on = 0; g_depth++; char *o = apply_modeles(p, l, &on); g_depth--;
            if (o) { buf_add(b, bn, bc, o, on); free(o); return; }
        }
        if (l <= 200 && memmem(p, l, ", ", 2)) { size_t on = 0; char *o = traduire_liste(p, l, &on, 2); if (o) { buf_add(b, bn, bc, o, on); free(o); return; } }
        if (l >= 16 && g_pidx) {                                             // longue variable : phrases connues à l'intérieur
            char *o = NULL; size_t on = 0, oc = 0;
            if (interne(p, l, &o, &on, &oc)) { buf_add(b, bn, bc, o, on); free(o); return; }
            free(o);
        }
    }
    buf_add(b, bn, bc, p, l);
}
static void add_capture(char **b, size_t *bn, size_t *bc, const char *p, size_t l, int raw, int gen) {
    if (!gen) { add_capture1(b, bn, bc, p, l, raw, 0); return; }
    char *t = NULL; size_t tn = 0, tc = 0;
    add_capture1(&t, &tn, &tc, p, l, raw, gen);
    genre_resoudre(t, tn, gen == 1 ? 1 : 2, b, bn, bc);
    free(t);
}
static int is_value(const char *s, size_t n);
// {x?} : la variable doit être un seul mot connu (clé ou traduction du dictionnaire)
static int mot_connu(const char *p, size_t l) {
    if (!l || l > 60 || memchr(p, ' ', l)) return 0;
    if (tab_get(p, l) || is_value(p, l)) return 1;
    char tmp[64]; memcpy(tmp, p, l);
    if (tmp[0] >= 'A' && tmp[0] <= 'Z') tmp[0] = (char)(tmp[0] + 32); else if (tmp[0] >= 'a' && tmp[0] <= 'z') tmp[0] = (char)(tmp[0] - 32); else return 0;
    return tab_get(tmp, l) || is_value(tmp, l);
}
// Texte déjà (au moins en partie) en français : accents ou petits mots typiques
static int semble_francais(const char *s, size_t n) {
    for (size_t z = 0; z < n; z++) if ((unsigned char)s[z] >= 0x80) return 1;
    static const char *mots[] = { " des ", " du ", " une ", " les ", " la ", " le ", " et ", " est ", " pas ", " aux ", " avec ", " pour ", " dans ", "d'", "l'", "n'", "qu'", "s'", NULL };
    static const char *debuts[] = { "un ", "une ", "de ", "des ", "le ", "la ", "les ", "est ", "se ", "ne ", "aime ", "prend ", NULL };
    for (int k = 0; mots[k]; k++) { size_t l = strlen(mots[k]); for (size_t i = 0; i + l <= n; i++) { size_t span=lpage_span(s+i,n-i); if(span) {i+=span-1;continue;} if (memcmp(s + i, mots[k], l) == 0) return 1; } }
    for (int k = 0; debuts[k]; k++) { size_t l = strlen(debuts[k]); if (n >= l && memcmp(s, debuts[k], l) == 0) return 1; }
    return 0;
}
// retourne une chaîne allouée (à libérer) ou NULL
// A reviewed complete utterance with an opaque speaker/name is not a material noun.
// Keep generic material models subject to the original length/word guards.
static int modele_dialogue(const modele_t *m) {
    if (m->nin < 2 || m->in[0].cap < 0 || !m->raw[m->in[0].cap] || m->in[1].cap >= 0) return 0;
    const char *p=m->in[1].lit;size_t n=m->in[1].len;
    if (n>=14 && p[0]==':' && p[1]==' ') return 1;
    if(m->nin!=2)return 0;
    static const char *relics[]={" is a great treasure."," is unparalleled."," is an heirloom of our people."," is the property of our people."," is a sacred relic of our people.",NULL};
    for(int i=0;relics[i];i++){size_t z=strlen(relics[i]);if(n>=z && !memcmp(p,relics[i],z))return 1;}
    return 0;
}
// v3.18 : � de escargot � -> � d'escargot � dans les r�sultats des mod�les (cp850 : ���������)
static int voyelle(unsigned char c) { return c=='a'||c=='e'||c=='i'||c=='o'||c=='u'||c=='A'||c=='E'||c=='I'||c=='O'||c=='U'||c==0x82||c==0x8a||c==0x88||c==0x90||c==0x83||c==0x85||c==0x8c||c==0x93||c==0x96; }
static size_t elider(char *b, size_t n) {
    size_t o = 0;
    for (size_t i = 0; i < n; i++) {
        if (i + 4 < n && b[i] == ' ' && b[i+1] == 'd' && b[i+2] == 'e' && b[i+3] == ' ' && voyelle((unsigned char)b[i+4])) { b[o++] = ' '; b[o++] = 'd'; b[o++] = '\''; i += 3; continue; }
        b[o++] = b[i];
    }
    return o;
}
static char *apply_modeles_filter(const char *s, size_t n, size_t *outn, int dialogue_only) {
    size_t cs[8], ce[8];
    for (int ix = 0; ix < (dialogue_only ? g_ndialogue : g_nmod); ix++) {
        int i=dialogue_only ? g_dialogue_idx[ix] : ix;
        const modele_t *m = &g_mod[i];
        int dialogue=modele_dialogue(m);
        if(dialogue_only && !dialogue)continue;
        if (m->in[0].cap < 0 && (m->in[0].len > n || memcmp(s, m->in[0].lit, m->in[0].len) != 0)) continue;
        if (m->in[0].cap >= 0 && m->nin <= 2 && !dialogue && n > 70 && !m->trad[m->in[0].cap]) continue;   // « {m} porte » etc. : jamais sur une longue phrase
        if (!match_tok(m, 0, s, n, 0, cs, ce)) continue;
        int ok = 1;
        for (int c = 0; c < m->ncap; c++) {
            if (m->connu[c] == 1 && !mot_connu(s + cs[c], ce[c] - cs[c])) { ok = 0; break; }
            if (m->connu[c] == 2) { size_t k = cs[c]; if (k >= ce[c]) { ok = 0; break; } for (; k < ce[c]; k++) if (s[k] < '0' || s[k] > '9') { ok = 0; break; } if (!ok) break; }   // {x#} : chiffres seulement (v3.17)
            if (m->connu[c] == 3 && !(ce[c] - cs[c] <= 200 && tab_get(s + cs[c], ce[c] - cs[c]))) { ok = 0; break; }   // {x@} : expression du dictionnaire (v3.17)
        }
        if (ok && m->in[0].cap >= 0 && m->nin <= 2 && !dialogue && !m->trad[m->in[0].cap]) {           // « {m} porte » : matériau de 3 mots maximum
            int sp = 0; for (size_t k = cs[m->in[0].cap]; k < ce[m->in[0].cap]; k++) if (s[k] == ' ') sp++;
            if (sp > 2) ok = 0;
            if (m->nin == 2 && memmem(s + cs[m->in[0].cap], ce[m->in[0].cap] - cs[m->in[0].cap], ", ", 2)) ok = 0;   // une liste n'est pas une mati�re
        }
        if (!ok) continue;
        char *b = NULL; size_t bn = 0, bc = 0; int refus = 0;
        for (int k = 0; k < m->nout && !refus; k++) {
            const tok_t *t = &m->out[k];
            if (t->cap < 0) buf_add(&b, &bn, &bc, t->lit, t->len);
            else {
                size_t avant = bn;
                add_capture(&b, &bn, &bc, s + cs[t->cap], ce[t->cap] - cs[t->cap], m->raw[t->cap], t->gen);
                if (m->trad[t->cap] && !semble_francais(s + cs[t->cap], ce[t->cap] - cs[t->cap])) refus = 1;   // {x%} : déjà en partie en français
                if (t->raw == 1 && bn > avant && b[avant] >= 'A' && b[avant] <= 'Z') b[avant] = (char)(b[avant] + 32);   // {x~} : minuscule
                if (t->raw == 2 && bn > avant && b[avant] >= 'a' && b[avant] <= 'z') b[avant] = (char)(b[avant] - 32);   // {x^} : majuscule
            }
        }
        if (refus) { free(b); continue; }               // règle refusée ({x%} non traduite) : on essaie la suivante
        if (!b) b = malloc(1);
        bn = elider(b, bn);
        b[bn] = 0; *outn = bn; return b;
    }
    return NULL;
}
static char *apply_modeles(const char *s, size_t n, size_t *outn) { return apply_modeles_filter(s,n,outn,0); }
// Exact avec la casse inversée sur la 1re lettre : « Alabaster » → « alabaster » → « Albâtre »
static char *casse_inverse(const char *s, size_t n, size_t *outn) {
    if (!n || n > 40) return NULL;
    char tmp[48]; memcpy(tmp, s, n); int maj = 0;
    if (tmp[0] >= 'A' && tmp[0] <= 'Z') { tmp[0] = (char)(tmp[0] + 32); maj = 1; } else if (tmp[0] >= 'a' && tmp[0] <= 'z') tmp[0] = (char)(tmp[0] - 32); else return NULL;
    const entry_t *e = tab_get(tmp, n); if (!e) return NULL;
    char *o = malloc(e->vlen + 1); memcpy(o, e->val, e->vlen); o[e->vlen] = 0;
    if (maj && o[0] >= 'a' && o[0] <= 'z') o[0] = (char)(o[0] - 32);
    if (!maj && o[0] >= 'A' && o[0] <= 'Z') o[0] = (char)(o[0] + 32);
    *outn = e->vlen; return o;
}
// Un morceau court : dictionnaire exact, casse inversée, puis modèles
static char *traduire_morceau(const char *s, size_t n, size_t *outn) {
    const entry_t *e = tab_get(s, n);
    if (e) { char *o = malloc(e->vlen + 1); memcpy(o, e->val, e->vlen); o[e->vlen] = 0; *outn = e->vlen; return o; }
    char *o = apply_modeles(s, n, outn); if (o) return o;
    o = casse_inverse(s, n, outn); if (o) return o;
    if (n > 1 && n < 300 && s[0] >= 'A' && s[0] <= 'Z') {   /* PGM : "Muskmelon vines" -> "muskmelon vines" -> Majuscule */
        char low[304]; memcpy(low, s, n); low[0] = (char)(low[0] + 32);
        const entry_t *e2 = tab_get(low, n);
        if (e2) { o = malloc(e2->vlen + 1); if (!o) return NULL; memcpy(o, e2->val, e2->vlen); o[e2->vlen] = 0; *outn = e2->vlen;
                  if (o[0] >= 'a' && o[0] <= 'z') o[0] = (char)(o[0] - 32); return o; }
    }
    return NULL;
}
// Liste « A, B, C » (hors parenthèses) : chaque élément traduit séparément
static char *traduire_liste(const char *s, size_t n, size_t *outn, int strict) {
    int prof = 0, morceaux = 1;
    for (size_t i = 0; i < n; i++) { if (s[i] == '(') prof++; else if (s[i] == ')') prof--; else if (s[i] == '.' && i + 1 < n && s[i + 1] == ' ') return NULL;
        else if (!prof && s[i] == ',' && i + 1 < n && s[i + 1] == ' ') morceaux++; }
    if (morceaux < 2) return NULL;
    char *b = NULL; size_t bn = 0, bc = 0; int changed = 0, refus = 0, dernier = 0; size_t deb = 0; prof = 0;
    for (size_t i = 0; i <= n; i++) {
        if (i < n) { if (s[i] == '(') prof++; else if (s[i] == ')') prof--; }
        if (i == n || (!prof && s[i] == ',' && i + 1 < n && s[i + 1] == ' ')) {
            if (strict == 1 && (i == deb || !(s[deb] >= 'A' && s[deb] <= 'Z'))) refus = 1;   // strict : vraie liste « Objet, Objet, … »
            size_t on = 0; char *o = (i > deb && !refus) ? traduire_morceau(s + deb, i - deb, &on) : NULL;
            if (o) { buf_add(&b, &bn, &bc, o, on); free(o); changed++; dernier = (i == n); } else buf_add(&b, &bn, &bc, s + deb, i - deb);
            if (i < n) { buf_add(&b, &bn, &bc, ", ", 2); deb = i + 2; i++; }
        }
    }
    int nom_metier = (morceaux == 2 && changed == 1 && dernier);    // « Erib Freyrduke, Tailleur De Pierre »
    if (!changed || refus || (strict == 1 && changed < 2 && !nom_metier) || (strict == 2 && changed < morceaux)) { free(b); return NULL; }
    b[bn] = 0; *outn = bn; return b;
}
static char *traduire_court(const char *s, size_t n, size_t *outn) {
    char *o = traduire_liste(s, n, outn, 1); if (o) return o;     // « Ore of silver (50%), Ore of lead » : élément par élément
    o = apply_modeles(s, n, outn);
    if (o) { if (n > 1 && s[0] >= 'A' && s[0] <= 'Z' && s[1] >= 'a' && s[1] <= 'z' && o[0] >= 'a' && o[0] <= 'z') o[0] = (char)(o[0] - 32); return o; }
    if (n <= 200) { o = traduire_liste(s, n, outn, 2); if (o) return o; }   // � pine twigs, pine needles � : seulement si chaque morceau est connu
    return casse_inverse(s, n, outn);
}

// cache des résultats (les mêmes textes sont redessinés à chaque image)
typedef struct { uint64_t h; char *key; size_t klen; char *val; size_t vlen; } pcache_t;
static pcache_t *g_pc = NULL; static size_t g_pc_cap = 1u << 16, g_pc_n = 0;
static volatile int g_pc_lock = 0;
static unsigned long g_n_modeles = 0;
// Renvoie 1 et une COPIE du résultat (*v, à libérer avec free) si un modèle s'applique.
// Le cache est vidé quand il est plein (les textes changent : dates, quantités…).
static void pc_clear(void) {
    for (size_t i = 0; i < g_pc_cap; i++) if (g_pc[i].h) { free(g_pc[i].key); free(g_pc[i].val); }
    memset(g_pc, 0, g_pc_cap * sizeof(pcache_t)); g_pc_n = 0;
}
static int modele_lookup(const char *s, size_t n, char **v, size_t *vl) {
    if (!g_nmod || n < 3 || n > 300 || (s[n - 1] == ' ' && n > 24)) return 0;   // ligne d'infobulle découpée : pas de modèle
    uint64_t h = fnv1a(s, n) | 1;
    int ok = 0;
    while (__sync_lock_test_and_set(&g_pc_lock, 1)) ;
    size_t i = h & (g_pc_cap - 1);
    while (g_pc[i].h) {
        if (g_pc[i].h == h && g_pc[i].klen == n && memcmp(g_pc[i].key, s, n) == 0) break;
        i = (i + 1) & (g_pc_cap - 1);
    }
    if (!g_pc[i].h) {                                   // pas encore en cache : on calcule
        if (g_pc_n >= g_pc_cap / 2) { pc_clear(); i = h & (g_pc_cap - 1); }
        size_t on = 0; char *out = traduire_court(s, n, &on);
        char *k = malloc(n); memcpy(k, s, n);
        g_pc[i].h = h; g_pc[i].key = k; g_pc[i].klen = n; g_pc[i].val = out; g_pc[i].vlen = on; g_pc_n++;
    }
    if (g_pc[i].val) {
        *v = malloc(g_pc[i].vlen + 1); memcpy(*v, g_pc[i].val, g_pc[i].vlen); (*v)[g_pc[i].vlen] = 0; *vl = g_pc[i].vlen;
        ok = 1; g_n_modeles++;
    }
    __sync_lock_release(&g_pc_lock);
    return ok;
}

// journal « brut » : texte d'origine + résultat, quand il reste de l'anglais (pour corriger ensuite)
static FILE *g_brut = NULL; static int g_brut_n = 0;
static uint64_t *g_brut_seen = NULL; static size_t g_brut_cap = 1u << 13;
static int reste_anglais(const char *s, size_t n) {
    static const char *mots[] = { "She ", "He ", " she ", " he ", " the ", " and ", " is ", " was ", " has ", " her ", " his ", " of ", " to ", " by ", " feel", " doesn't", " didn't", NULL };
    for (int k = 0; mots[k]; k++) { size_t l = strlen(mots[k]); for (size_t i = 0; i + l <= n; i++) { size_t span=lpage_span(s+i,n-i); if(span) {i+=span-1;continue;} if (memcmp(s + i, mots[k], l) == 0) return 1; } }
    return 0;
}
static void note_brut(const char *tag, const char *in, size_t inn, const char *out, size_t outn) {
    if (!g_brut || !g_fr || g_brut_n >= 3000 || !reste_anglais(out, outn)) return;
    uint64_t h = fnv1a(in, inn) | 1;
    while (__sync_lock_test_and_set(&g_miss_lock, 1)) ;
    size_t i = h & (g_brut_cap - 1); int neuf = 1;
    while (g_brut_seen[i]) { if (g_brut_seen[i] == h) { neuf = 0; break; } i = (i + 1) & (g_brut_cap - 1); }
    if (neuf && g_brut_n < (int)(g_brut_cap / 2)) {
        g_brut_seen[i] = h; g_brut_n++;
        fprintf(g_brut, "[%s] ", tag);
        for (size_t k = 0; k < inn; k++) { char c = in[k]; fputc((c == '\n' || c == '\r') ? ' ' : c, g_brut); }
        fputs("\n   => ", g_brut);
        for (size_t k = 0; k < outn; k++) { char c = out[k]; fputc((c == '\n' || c == '\r') ? ' ' : c, g_brut); }
        fputc('\n', g_brut);
    }
    __sync_lock_release(&g_miss_lock);
}

static int balise_coupure(const char *s, size_t n) {          // [B] [P] [R] : saut de ligne / paragraphe
    return n >= 3 && s[0] == '[' && s[2] == ']' && (s[1] == 'B' || s[1] == 'P' || s[1] == 'R');
}
static int fin_phrase(const char *s, size_t n, size_t j) {
    return (s[j] == '.' || s[j] == '!' || s[j] == '?') && (j + 1 == n || s[j + 1] == ' ' || s[j + 1] == '[' || s[j + 1] == '"');
}
static void history_date_prefix(char **value,size_t *length) {
    static const char *before[]={"En d" "\x82" "but ","En fin ","En mi-",NULL};
    static const char *after[]={"Au d" "\x82" "but ","\xb7" " la fin ","\xb7" " la mi-"};
    for(int k=0;before[k];k++) {
        size_t a=strlen(before[k]),z=strlen(after[k]);
        if(*length>=a && !memcmp(*value,before[k],a)) {
            *value=realloc(*value,*length+z-a+1);
            memmove(*value+z,*value+a,*length-a+1);memcpy(*value,after[k],z);*length=*length+z-a;break;
        }
    }
}

// Une phrase : balises de tête recopiées, puis dictionnaire exact, modèle, phrases connues à l'intérieur
// v3.19 : « He has A, B and C, but he has D. » / « She is X and Y. » (fiches) : chaque élément de la liste est traduit seul.
static int liste_fr(const char *p, size_t n, char **b, size_t *bn, size_t *bc) {
    size_t i = 0; int nb = 0;
    while (i < n) {
        size_t j = i, sep = 0, sl = 0;
        for (; j < n; j++) {
            if (j + 2 <= n && p[j] == ',' && p[j+1] == ' ') { sep = 1; sl = 2; break; }
            if (j + 5 <= n && !memcmp(p + j, " and ", 5)) { sep = 2; sl = 5; break; }
        }
        size_t l = j - i; if (!l) return 0;
        const entry_t *e = tab_get(p + i, l);
        if (!e && l > 4 && !memcmp(p + i, "and ", 4)) { i += 4; l -= 4; e = tab_get(p + i, l); }
        if (!e) return 0;
        buf_add(b, bn, bc, e->val, e->vlen); nb++;
        if (sep == 1) buf_add(b, bn, bc, ", ", 2); else if (sep == 2) buf_add(b, bn, bc, " et ", 4);
        i = j + sl;
    }
    return nb > 0;
}
static int attr_phrase0(const char *s, size_t n, char **out, size_t *outn, const char *tag, size_t tagl);
// Retire une balise couleur plac�e juste apr�s ", " (", [C:4:0:0]but he") et la remet devant "mais".
static int attr_phrase(const char *s, size_t n, char **out, size_t *outn) {
    if (n > 1500) return 0;
    char c[1600]; size_t cn = 0; char tag[24] = ""; size_t tagl = 0;
    for (size_t i = 0; i < n; ) {
        size_t bl = balise_len(s + i, n - i);
        if (bl) { if (bl < sizeof tag && cn >= 2 && c[cn-2] == ',' && c[cn-1] == ' ') { memcpy(tag, s + i, bl); tagl = bl; } else if (s[i+1] != 'C') return 0; i += bl; continue; }
        c[cn++] = s[i++];
    }
    return attr_phrase0(c, cn, out, outn, tag, tagl);
}
static int attr_phrase0(const char *s, size_t n, char **out, size_t *outn, const char *tag, size_t tagl) {
    static const char *suj[][2] = {{"He ","Il "},{"She ","Elle "},{"It ","Il "},{NULL,NULL}};
    static const char *verbe[][2] = {{"has ","a "},{"is ","est "},{NULL,NULL}};
    if (n < 8 || s[n-1] != '.') return 0;
    int k = 0; for (; suj[k][0]; k++) if (!memcmp(s, suj[k][0], strlen(suj[k][0]))) break;
    if (!suj[k][0]) return 0;
    char *b = NULL; size_t bn = 0, bc = 0;
    size_t i = strlen(suj[k][0]); n--;                        // sans le point
    buf_add(&b, &bn, &bc, suj[k][1], strlen(suj[k][1]));
    for (int part = 0; part < 2; part++) {
        int v = 0; for (; verbe[v][0]; v++) if (n - i > strlen(verbe[v][0]) && !memcmp(s + i, verbe[v][0], strlen(verbe[v][0]))) break;
        if (!verbe[v][0]) { free(b); return 0; }
        i += strlen(verbe[v][0]); buf_add(&b, &bn, &bc, verbe[v][1], strlen(verbe[v][1]));
        const char *mais = NULL; size_t ml = 0;
        static const char *buts[] = {", but he ",", but she ",", but it ",NULL};
        size_t fin = n;
        for (int z = 0; buts[z]; z++) { const char *f = memmem(s + i, n - i, buts[z], strlen(buts[z])); if (f) { mais = f; ml = strlen(buts[z]); fin = (size_t)(f - s); break; } }
        if (!liste_fr(s + i, fin - i, &b, &bn, &bc)) { free(b); return 0; }
        if (!mais) break;
        buf_add(&b, &bn, &bc, ", ", 2); if (tagl) buf_add(&b, &bn, &bc, tag, tagl); buf_add(&b, &bn, &bc, k == 1 ? "mais elle " : "mais il ", k == 1 ? 10 : 8);
        i = fin + ml;
        if (part == 1) { free(b); return 0; }
    }
    buf_add(&b, &bn, &bc, ".", 1);
    *out = b; *outn = bn; return 1;
}
// v3.19 : « He is sloppy with his living space. » : A + pronom + B, A et B traduits séparément.
static const entry_t *get_bord(const char *p, size_t l) {
    const entry_t *e = tab_get(p, l);
    if (!e && l > 1 && p[l-1] == ' ') e = tab_get(p, l - 1);
    if (!e && l > 1 && p[0] == ' ') e = tab_get(p + 1, l - 1);
    return e;
}
static int pronom_phrase(const char *s, size_t n, char **out, size_t *outn) {
    int fem; size_t i;
    if (n > 6 && !memcmp(s, "He ", 3)) { fem = 0; i = 3; } else if (n > 7 && !memcmp(s, "She ", 4)) { fem = 1; i = 4; } else return 0;
    if (s[n-1] != '.') return 0;
    static const char *pm[] = {"himself","herself","his","her","him",NULL};
    size_t pos = 0, pl = 0; int pk = -1;
    for (size_t j = i; j + 3 <= n && pk < 0; j++) {
        if (s[j-1] != ' ') continue;
        for (int k = 0; pm[k]; k++) { size_t z = strlen(pm[k]); if (j + z <= n && !memcmp(s + j, pm[k], z) && (j + z == n || s[j+z] == ' ' || s[j+z] == '.' || s[j+z] == ',')) { pos = j; pl = z; pk = k; break; } }
    }
    if (pk < 0) return 0;
    const entry_t *a = get_bord(s + i, pos - i);
    if (!a) return 0;
    const char *bp = s + pos + pl; size_t bl = (size_t)(s + n - 1 - bp);          // sans le point final
    const entry_t *b = NULL;
    if (bl) { b = get_bord(bp, bl); if (!b) return 0; }
    char *o = NULL; size_t on = 0, oc = 0;
    buf_add(&o, &on, &oc, fem ? "Elle " : "Il ", fem ? 5 : 3);
    buf_add(&o, &on, &oc, a->val, a->vlen);
    if (on && o[on-1] != ' ') buf_add(&o, &on, &oc, " ", 1);
    const char *pr;
    if (pk <= 1) pr = fem ? "elle-m\x88me" : "lui-m\x88me";
    else if (pk == 4 || (pk == 3 && !b)) pr = fem ? "elle" : "lui";
    else {                                                                    // possessif d'après le nom qui suit
        const char *v = b->val; size_t vl = b->vlen; while (vl && *v == ' ') { v++; vl--; }
        size_t w = 0; while (w < vl && v[w] != ' ' && v[w] != ',') w++;
        if (vl >= 6 && !memcmp(v, "propre", 6)) pr = "son";
        else if (w && v[w-1] == 's') pr = "ses";
        else if (w && voyelle((unsigned char)v[0])) pr = "son";
        else if (w && v[w-1] == 'e') pr = "sa";
        else pr = "son";
    }
    buf_add(&o, &on, &oc, pr, strlen(pr));
    if (b) { if (b->vlen && b->val[0] != ' ' && b->val[0] != ',') buf_add(&o, &on, &oc, " ", 1); buf_add(&o, &on, &oc, b->val, b->vlen); }
    buf_add(&o, &on, &oc, ".", 1);
    on = elider(o, on);
    *out = o; *outn = on; return 1;
}
// v3.19 : apparence � His very long beard is braided. � -> � Sa barbe tr�s longue est tress�e. �
typedef struct { const char *en, *fr; char g; } partie_t;   // g : m f M(masc. plur.) F(f�m. plur.)
static const partie_t PARTIES[] = {
 {"hair","cheveux",'M'},{"beard","barbe",'f'},{"moustache","moustache",'f'},{"sideburns","rouflaquettes",'F'},{"eyes","yeux",'M'},
 {"eye","oeil",'m'},{"nose bridge","ar�te du nez",'f'},{"nose","nez",'m'},{"skin","peau",'f'},{"feathers","plumes",'F'},{"scales","�cailles",'F'},
 {"fur","fourrure",'f'},{"wool","laine",'f'},{"ears","oreilles",'F'},{"ear","oreille",'f'},{"lips","l�vres",'F'},{"teeth","dents",'F'},
 {"chin","menton",'m'},{"cheekbones","pommettes",'F'},{"cheeks","joues",'F'},{"head","t�te",'f'},{"jaw","m�choire",'f'},{"forehead","front",'m'},
 {"neck","cou",'m'},{"voice","voix",'f'},{"chitin","chitine",'f'},{"shell","carapace",'f'},{"horns","cornes",'F'},{"horn","corne",'f'},
 {"tail","queue",'f'},{"mane","crini�re",'f'},{"tusks","d�fenses",'F'},{"hooves","sabots",'M'},{"claws","griffes",'F'},{"nails","ongles",'M'},
 {"eyebrows","sourcils",'M'},{"eyelashes","cils",'M'},{"hide","cuir",'m'},{"body","corps",'m'},{"legs","jambes",'F'},{"arms","bras",'M'},
 {NULL,NULL,0}};
static int fem_g(char g) { return g == 'f' || g == 'F'; }
static int plur_g(char g) { return g == 'M' || g == 'F'; }
// Accorde le dernier mot d'un groupe adjectival (forme masculine singuli�re du dictionnaire).
static void accorder(char **b, size_t *bn, size_t *bc, const char *v, size_t vl, char g);
static void accorder(char **b, size_t *bn, size_t *bc, const char *v, size_t vl, char g) {
    static const char *fixes[] = {"pr�s","peu","marron","taupe","p�le","concave","beige","orange","rose","sauvage","propre",NULL};
    size_t w = vl; while (w && v[w-1] != ' ') w--;
    const char *mot = v + w; size_t ml = vl - w;
    buf_add(b, bn, bc, v, vl);
    if (!ml || (unsigned char)mot[ml-1] < 'a' ) { if (!(ml && (unsigned char)mot[ml-1] == 0x82)) return; }  // � accept�
    for (int k = 0; fixes[k]; k++) { /* cp850 : comparaison sur la forme UTF-8 impossible ici, on teste les finales s�res */ (void)k; }
    char last = mot[ml-1];
    if (ml >= 6 && !memcmp(mot + ml - 6, "marron", 6)) return;
    if (ml >= 4 && !memcmp(mot + ml - 4, "pr\x8as", 4)) {
        if (vl > 8 && !memcmp(v + vl - 8, " de pr\x8as", 8)) { *bn -= vl; accorder(b, bn, bc, v, vl - 8, g); buf_add(b, bn, bc, " de pr\x8as", 8); }
        return; }
    if (ml >= 5 && !memcmp(mot + ml - 5, "raude", 5)) return;   /* couleur-nom : invariable */
    if (ml == 3 && !memcmp(mot, "peu", 3)) return;
    if (fem_g(g)) {
        if (ml >= 3 && !memcmp(mot + ml - 3, "eux", 3)) { (*bn) -= 1; buf_add(b, bn, bc, "se", 2); }
        else if (last == 'f') { (*bn) -= 1; buf_add(b, bn, bc, "ve", 2); }
        else if (ml >= 2 && !memcmp(mot + ml - 2, "el", 2)) buf_add(b, bn, bc, "le", 2);
        else if (last == 'g') buf_add(b, bn, bc, "ue", 2);
        else if (ml >= 5 && !memcmp(mot + ml - 5, "blanc", 5)) buf_add(b, bn, bc, "he", 2);
        else if (last != 'e') buf_add(b, bn, bc, "e", 1);
    }
    if (plur_g(g) && last != 's' && last != 'x') buf_add(b, bn, bc, "s", 1);
}
// v3.20 : poils (animaux) / cheveux (cr�atures coiff�es) ; -1 = inconnu
static int g_coiffe = -1;
static int texte_coiffe(const char *t, size_t n) {
    static const char *m[] = {"beard","sideburns","moustache","braid","comb","ponytail","shaved","shaven","tied","unkempt","neatly",NULL};
    for (int k = 0; m[k]; k++) if (memmem(t, n, m[k], strlen(m[k]))) return 1;
    return 0;
}
static const partie_t POILS = {"hair","poils",'M'};
static int apparence_phrase(const char *s, size_t n, char **out, size_t *outn) {
    size_t i;
    if (n > 8 && !memcmp(s, "His ", 4)) i = 4; else if (n > 8 && !memcmp(s, "Her ", 4)) i = 4; else if (n > 8 && !memcmp(s, "Its ", 4)) i = 4; else return 0;
    if (s[n-1] != '.') return 0;
    const char *v = memmem(s + i, n - i, " is ", 4); size_t vl = 4;
    const char *v2 = memmem(s + i, n - i, " are ", 5); if (v2 && (!v || v2 < v)) { v = v2; vl = 5; }
    if (!v) return 0;
    size_t xe = (size_t)(v - s);
    const partie_t *pt = NULL; size_t nd = 0;                  // nom = fin de X
    for (int k = 0; PARTIES[k].en; k++) { size_t z = strlen(PARTIES[k].en); if (xe - i >= z && !memcmp(s + xe - z, PARTIES[k].en, z) && (xe - z == i || s[xe-z-1] == ' ')) { pt = &PARTIES[k]; nd = xe - z; break; } }
    if (!pt) return 0;
    if (!strcmp(pt->en, "hair") && (!memcmp(s, "Its ", 4) || g_coiffe == 0)) pt = &POILS;
    char *o = NULL; size_t on = 0, oc = 0;
    const char *poss = plur_g(pt->g) ? "Ses " : fem_g(pt->g) && !voyelle((unsigned char)pt->fr[0]) ? "Sa " : "Son ";
    buf_add(&o, &on, &oc, poss, strlen(poss));
    buf_add(&o, &on, &oc, pt->fr, strlen(pt->fr));
    if (nd > i) {                                             // modificateur avant le nom
        const entry_t *m = tab_get(s + i, nd - i - 1);
        if (!m) { free(o); return 0; }
        buf_add(&o, &on, &oc, " ", 1); accorder(&o, &on, &oc, m->val, m->vlen, pt->g);
    }
    buf_add(&o, &on, &oc, plur_g(pt->g) ? " sont " : " est ", plur_g(pt->g) ? 6 : 5);
    const char *y = v + vl; size_t yl = (size_t)(s + n - 1 - y);
    const entry_t *d = tab_get(y, yl);
    if (!d) { char k2[300]; if (yl + 3 < sizeof k2) { memcpy(k2, "is ", 3); memcpy(k2 + 3, y, yl); d = tab_get(k2, yl + 3); } if (d) { const char *dv = d->val; size_t dl = d->vlen; if (dl > 4 && !memcmp(dv, "est ", 4)) { dv += 4; dl -= 4; } accorder(&o, &on, &oc, dv, dl, pt->g); goto fin; } }
    if (!d) { free(o); return 0; }
    accorder(&o, &on, &oc, d->val, d->vlen, pt->g);
fin:
    buf_add(&o, &on, &oc, ".", 1);
    *out = o; *outn = on; return 1;
}
#include "objets.h"
#include "caractere.h"
static int traduire_phrase(const char *s, size_t n, char **b, size_t *bn, size_t *bc) {
    size_t i = 0, t;
    {   // v3.22 : phrase enti�re, balises de couleur comprises (les aides commencent souvent par un mot color�)
        size_t d = 0; while (d < n && s[d] == ' ') d++;
        size_t f = n; while (f > d && s[f - 1] == ' ') f--;
        if (d < f && s[d] == '[') {
            const entry_t *e = tab_get(s + d, n - d);
            if (!e) e = tab_get(s + d, f - d);
            if (e) { buf_add(b, bn, bc, s, d); buf_add(b, bn, bc, e->val, e->vlen); if (e->klen == f - d && f < n) buf_add(b, bn, bc, s + f, n - f); return 1; }
        }
    }
    while (i < n && ((t = balise_len(s + i, n - i)) || s[i] == ' ' || s[i] == '"')) { if (!t) t = 1; buf_add(b, bn, bc, s + i, t); i += t; }
    if (i >= n) return 0;
    const char *p = s + i; size_t l = n - i;
    size_t le = l; while (le && p[le - 1] == ' ') le--;          // espaces de fin gardées telles quelles
    const entry_t *e = tab_get(p, l); if (!e && le < l) e = tab_get(p, le);
    if (e) { buf_add(b, bn, bc, e->val, e->vlen); if (e->klen == le && le < l) buf_add(b, bn, bc, p + le, l - le); return 1; }
    char *mv; size_t ml;
    if (le >= 10 && objet_phrase(p, le, &mv, &ml)) { buf_add(b, bn, bc, mv, ml); free(mv); buf_add(b, bn, bc, p + le, l - le); return 1; }
    if (le >= 8 && caractere_phrase(p, le, &mv, &ml)) { buf_add(b, bn, bc, mv, ml); free(mv); buf_add(b, bn, bc, p + le, l - le); return 1; }
    if (le >= 8 && apparence_phrase(p, le, &mv, &ml)) { buf_add(b, bn, bc, mv, ml); free(mv); buf_add(b, bn, bc, p + le, l - le); return 1; }
    if (le >= 8 && pronom_phrase(p, le, &mv, &ml)) { buf_add(b, bn, bc, mv, ml); free(mv); buf_add(b, bn, bc, p + le, l - le); return 1; }
    if (le >= 8 && attr_phrase(p, le, &mv, &ml)) { buf_add(b, bn, bc, mv, ml); free(mv); buf_add(b, bn, bc, p + le, l - le); return 1; }
    if (le >= 3 && modele_lookup(p, le, &mv, &ml)) { history_date_prefix(&mv,&ml); buf_add(b, bn, bc, mv, ml); free(mv); buf_add(b, bn, bc, p + le, l - le); return 1; }
    return interne(p, l, b, bn, bc);
}
// Texte complet : découpé en phrases (et aux balises [B] [P] [R])
static int traduire_bloc(const char *s, size_t n, char **b, size_t *bn, size_t *bc) {
    int changed = 0; size_t i = 0;
    while (i < n) {
        if (balise_coupure(s + i, n - i)) { buf_add(b, bn, bc, s + i, 3); i += 3; continue; }
        {   /* v3.19 : bloc entier jusqu'au prochain [B]/[P] (descriptions de cr�atures de plusieurs phrases) */
            size_t k = i, d = i, t2;
            while (d < n && ((t2 = balise_len(s + d, n - d)) && !balise_coupure(s + d, n - d))) d += t2;
            k = d; while (k < n && !balise_coupure(s + k, n - k)) k++;
            size_t f = k; while (f > d && s[f-1] == ' ') f--;
            const entry_t *e = (f > d + 20) ? tab_get(s + d, f - d) : NULL;
            if (e && memchr(s + d, '[', f - d) == NULL) { buf_add(b, bn, bc, s + i, d - i); buf_add(b, bn, bc, e->val, e->vlen); buf_add(b, bn, bc, s + f, k - f); changed = 1; i = k; continue; }
        }
        size_t j = i;
        while (j < n && !fin_phrase(s, n, j) && !balise_coupure(s + j, n - j)) {
            size_t span=lpage_span(s+j,n-j);
            if(span) j+=span; else j++;
        }
        if (j < n && fin_phrase(s, n, j)) { j++; if (j < n && s[j] == '"') j++; }
        while (j < n && s[j] == ' ') j++;
        if (traduire_phrase(s + i, j - i, b, bn, bc)) changed = 1;
        i = j;
    }
    return changed;
}
// Accords : dans une phrase qui commence par « Elle » / « Il », les formes « heureux(se) » sont accordées,
// jusqu'à un mot qui introduit autre chose (« après », « sur », « avec »…).
static const char *g_stops[] = { " apr" "\x8a" "s", " \x85 cause", " avec ", " sur ", " pour ", " en voyant", " quand ", " lorsqu", " parce", " car ", " depuis ", " envers ", " pendant ", " contre ", NULL };
static void genre_phrases(const char *s, size_t n, char **b, size_t *bn, size_t *bc) {
    size_t i = 0, deb = 0; int gen = 0, debut = 1;
#define VIDER(fin) do { if ((fin) > deb) { if (gen) genre_resoudre(s + deb, (fin) - deb, gen, b, bn, bc); else buf_add(b, bn, bc, s + deb, (fin) - deb); } deb = (fin); } while (0)
    while (i < n) {
        if (debut) {
            size_t k = i, t;
            while (k < n && ((t = balise_len(s + k, n - k)) || s[k] == ' ' || s[k] == '"')) k += t ? t : 1;
            int g = 0;
            if (k + 5 <= n && (memcmp(s + k, "Elle ", 5) == 0 || memcmp(s + k, "She ", 4) == 0)) g = 1;
            else if (k + 3 <= n && (memcmp(s + k, "Il ", 3) == 0 || memcmp(s + k, "He ", 3) == 0)) g = 2;
            VIDER(i); gen = g; debut = 0;
        }
        if (s[i] == ' ') {
            if (i + 6 <= n && memcmp(s + i, " elle ", 6) == 0) { VIDER(i); gen = 1; }
            else if (i + 4 <= n && memcmp(s + i, " il ", 4) == 0) { VIDER(i); gen = 2; }
            else for (int k = 0; g_stops[k]; k++) { size_t l = strlen(g_stops[k]); if (i + l <= n && memcmp(s + i, g_stops[k], l) == 0) { VIDER(i); gen = 0; break; } }
        }
        if (fin_phrase(s, n, i)) { i++; VIDER(i); gen = 0; debut = 1; continue; }
        if (balise_coupure(s + i, n - i)) { i += 3; VIDER(i); gen = 0; debut = 1; continue; }
        i++;
    }
    VIDER(n);
#undef VIDER
}
// Traduit un texte complet ; renvoie une chaîne allouée (ou NULL si rien n'a changé)
static char *traduire_texte(const char *s, size_t n, size_t *outn) {
    /* Complete known help paragraphs must win before splitting at colors or periods. */
    const entry_t *whole = tab_get(s,n);
    if (whole) { char *copy=malloc(whole->vlen+1);memcpy(copy,whole->val,whole->vlen);copy[whole->vlen]=0;*outn=whole->vlen;return copy; }
    if(n<=4096 && (memchr(s,':',n) || memmem(s,n," is ",4))) {
        char *dialogue=apply_modeles_filter(s,n,outn,1);
        if(dialogue)return dialogue;
    }
    size_t normalized_n=0;
    char *normalized=normalize_links(s,n,&normalized_n);
    if(normalized) {s=normalized;n=normalized_n;}
    char *t = NULL; size_t tn = 0, tc = 0;
    if (!traduire_bloc(s, n, &t, &tn, &tc)) {
        free(t); if(normalized) {*outn=normalized_n;return normalized;} return NULL;
    }
    free(normalized);
    char *o = NULL; size_t on = 0, oc = 0;
    genre_phrases(t, tn, &o, &on, &oc); free(t);
    if (!o) o = malloc(1);
    o[on] = 0;
    static const char *before[]={"En d" "\x82" "but ","En fin ","En mi-",NULL};
    static const char *after[]={"Au d" "\x82" "but ","\xb7" " la fin ","\xb7" " la mi-"};
    for(int k=0;before[k];k++) {
        size_t a=strlen(before[k]),z=strlen(after[k]);
        if(on>=a && !memcmp(o,before[k],a)) {
            o=realloc(o,on+z-a+1); memmove(o+z,o+a,on-a+1); memcpy(o,after[k],z);on=on+z-a;break;
        }
    }
    *outn = on; return o;
}

// ---------------------------------------------------------------- v3.8 : cache des textes complets (infobulles et lignes colorées redessinées à chaque image)
typedef struct { uint64_t h; char *key; size_t klen; char *val; size_t vlen; int ok; } tcache_t;
static tcache_t *g_tc = NULL; static size_t g_tc_cap = 1u << 14, g_tc_n = 0;
static volatile int g_tc_lock = 0;
// Renvoie une copie (à libérer) de la traduction du texte complet, ou NULL ; fn = méthode de traduction
static char *texte_cache(const char *s, size_t n, size_t *outn, char *(*fn)(const char *, size_t, size_t *)) {
    if (!g_tc || n > 4000) return fn(s, n, outn);
    uint64_t h = fnv1a(s, n) | 1;
    while (__sync_lock_test_and_set(&g_tc_lock, 1)) ;
    size_t i = h & (g_tc_cap - 1);
    while (g_tc[i].h) { if (g_tc[i].h == h && g_tc[i].klen == n && memcmp(g_tc[i].key, s, n) == 0) break; i = (i + 1) & (g_tc_cap - 1); }
    if (!g_tc[i].h) {
        if (g_tc_n >= g_tc_cap / 2) {
            for (size_t k = 0; k < g_tc_cap; k++) if (g_tc[k].h) { free(g_tc[k].key); free(g_tc[k].val); }
            memset(g_tc, 0, g_tc_cap * sizeof(tcache_t)); g_tc_n = 0; i = h & (g_tc_cap - 1);
        }
        size_t on = 0; char *o = fn(s, n, &on);
        char *k = malloc(n); memcpy(k, s, n);
        g_tc[i].h = h; g_tc[i].key = k; g_tc[i].klen = n; g_tc[i].val = o; g_tc[i].vlen = on; g_tc[i].ok = o != NULL; g_tc_n++;
        g_tc[i].ok |= 2;                                   // 2 = vient d'être calculé (pour le journal)
    }
    char *r = NULL;
    if (g_tc[i].val) { r = malloc(g_tc[i].vlen + 1); memcpy(r, g_tc[i].val, g_tc[i].vlen); r[g_tc[i].vlen] = 0; *outn = g_tc[i].vlen; }
    __sync_lock_release(&g_tc_lock);
    return r;
}
// Texte complet : exact, puis phrase par phrase (avec accords), puis modèle
// v3.14 (lot 22) : un texte qui commence par une majuscule garde une majuscule en t�te
// quand la traduction vient d'un mod�le commen�ant par une variable ({m} tunic => tunique en {m~}).
static void majuscule_comme(const char *s, char *o, size_t on) {
    if (!s || !o || !on || !(s[0] >= 'A' && s[0] <= 'Z')) return;
    unsigned char *c = (unsigned char *)o;
    if (*c >= 'a' && *c <= 'z') { *c -= 32; return; }
    static const unsigned char lo[] = {0x82,0x8a,0x88,0x85,0x83,0x87,0x93,0x8c,0};
    static const unsigned char up[] = {0x90,0xd4,0xd2,0xb7,0xb6,0x80,0xe2,0xd7,0};
    for (int i = 0; lo[i]; i++) if (*c == lo[i]) { *c = up[i]; return; }
}
static char *traduire_complet_base(const char *s, size_t n, size_t *outn);
// v3.15 (lot 24) : �tiquettes du mod Materials Labels (� ^ granite �, � _& iron �) :
// on retire les jetons faits uniquement de symboles, on traduit, puis on remet les symboles en fin.
static int jeton_etiquette(const char *t, size_t l) {
    if (l == 0 || l > 6) return 0;
    for (size_t i = 0; i < l; i++) if (!strchr("!#%&*+=.^_;)(", t[i])) return 0;
    return 1;
}
// v3.16 (lot 29) : �tiquettes du mod Item Tagger (� limestone [msafe] [flux] �) -> traduites, remises en fin
static const char *ETIQ_EN[] = {"[brewable]","[cookable]","[edible]","[millable]","[magma-safe]","[flux]","[fuel]","[brew]","[cook]","[edi]","[mill]","[color]","[eco]","[msafe]",0};
static const char *ETIQ_FR[] = {"[brassable]","[� cuire]","[comestible]","[� moudre]","[magma]","[pour l'acier]","[combustible]","[brassable]","[� cuire]","[comestible]","[� moudre]","[teinture]","[industrie]","[magma]",0};
// PGM : � [\x1Airon] � (minerai -> m�tal) : le nom du m�tal est traduit, la fl�che (CP437 26) est gard�e
static size_t etiq_fleche(const char *t, size_t l, char *out, size_t cap) {
    if (l < 4 || t[0] != '[' || (unsigned char)t[1] != 0x1A || t[l-1] != ']') return 0;
    const entry_t *e = tab_get(t + 2, l - 3);
    const char *v = e ? e->val : t + 2; size_t vl = e ? e->vlen : l - 3;
    if (vl + 4 > cap) return 0;
    out[0] = '['; out[1] = 0x1A; memcpy(out + 2, v, vl); out[2 + vl] = ']'; return vl + 3;
}
static int etiquette_tagger(const char *t, size_t l) {
    for (int i = 0; ETIQ_EN[i]; i++) if (strlen(ETIQ_EN[i]) == l && !memcmp(ETIQ_EN[i], t, l)) return i;
    return -1;
}
static int strpbrk_n(const char *s, size_t n) {
    if (memchr(s, '[', n)) return 1;
    for (size_t i = 0; i < n; i++) if (strchr("!#%&*+=.^_;)(", s[i]) && s[i]) return 1;
    return 0;
}
static char *traduire_suite(const char *s, size_t n, size_t *outn);
static char *traduire_etiquettes(const char *s, size_t n, size_t *outn) {
    if (n > 300) return NULL;
    char clean[320], labels[256]; size_t cn = 0, ln = 0; int found = 0;
    size_t i = 0;
    while (i < n) {
        size_t j = i; while (j < n && s[j] != ' ') j++;
        // jeton d'�tiquette : suivi d'une espace puis d'une lettre minuscule
        { char fb[96]; size_t fl = etiq_fleche(s + i, j - i, fb, sizeof fb);
          if (fl) { if (ln + fl + 2 >= sizeof labels) return NULL; labels[ln++] = ' '; memcpy(labels + ln, fb, fl); ln += fl; found = 1;
                    if (cn && clean[cn-1] == ' ' && j >= n) cn--; i = j + 1; continue; } }
        size_t tl = j - i; int virg = (tl > 2 && s[i + tl - 1] == ',');   /* PGM : etiquette suivie d'une virgule */
        int et = etiquette_tagger(s + i, virg ? tl - 1 : tl);
        if (et >= 0) {
            const char *fr = ETIQ_FR[et]; size_t fl = strlen(fr);
            if (ln + fl + 2 >= sizeof labels) return NULL;
            labels[ln++] = ' '; memcpy(labels + ln, fr, fl); ln += fl; found = 1;
            if (virg && cn && clean[cn-1] == ' ' && cn + 1 < sizeof clean) { clean[cn-1] = ','; clean[cn++] = ' '; }
            if (cn && clean[cn-1] == ' ' && j >= n) cn--;
            i = j + 1; continue;
        }
        if (jeton_etiquette(s + i, j - i) && j + 1 < n && s[j] == ' ' && s[j+1] >= 'a' && s[j+1] <= 'z') {
            if (ln + (j - i) + 2 >= sizeof labels) return NULL;
            labels[ln++] = ' '; memcpy(labels + ln, s + i, j - i); ln += j - i; found = 1;
            i = j + 1; continue;
        }
        if (cn + (j - i) + 1 >= sizeof clean) return NULL;
        memcpy(clean + cn, s + i, j - i); cn += j - i;
        if (j < n) clean[cn++] = ' ';
        i = j + 1;
    }
    if (!found || cn == 0) return NULL;
    size_t tn = 0; char *t = traduire_suite(clean, cn, &tn);   /* PGM : avec reessai en minuscule et listes */
    if (!t) return NULL;
    char *o = malloc(tn + ln + 1); if (!o) { free(t); return NULL; }
    memcpy(o, t, tn); memcpy(o + tn, labels, ln); o[tn + ln] = 0; free(t);
    *outn = tn + ln; return o;
}
static char *traduire_suite(const char *s, size_t n, size_t *outn);
static char *traduire_complet(const char *s, size_t n, size_t *outn) {
    char *o = NULL;
    if (n > 2 && n <= 300 && memchr(s, ' ', n) && strpbrk_n(s, n)) o = traduire_etiquettes(s, n, outn);
    if (o) return o;
    return traduire_suite(s, n, outn);
}
/* PGM : traduction sans les etiquettes : texte entier, puis 1re lettre en minuscule, puis liste element par element */
static char *traduire_suite(const char *s, size_t n, size_t *outn) {
    char *o = traduire_complet_base(s, n, outn);
    if (o) { majuscule_comme(s, o, *outn); return o; }
    /* PGM : premier mot en Majuscule (debut de ligne) : on reessaie en minuscule, puis on remet la majuscule */
    if (n > 1 && n <= 300 && s[0] >= 'A' && s[0] <= 'Z') {
        char low[304]; memcpy(low, s, n); low[0] = (char)(low[0] + 32);
        o = traduire_complet_base(low, n, outn);
        if (o) { majuscule_comme(s, o, *outn); return o; }
    }
    /* PGM : liste "a, b, c" (parties de plantes, objets) : chaque element traduit a part, les inconnus restent en anglais */
    if (n > 4 && n <= 300 && memmem(s, n, ", ", 2)) {
        char *res = NULL; size_t rn = 0, rc = 0; int ok = 0; size_t i = 0;
        while (i <= n) {
            const char *v = memmem(s + i, n - i, ", ", 2); size_t j = v ? (size_t)(v - s) : n;
            if (j > i) {
                size_t tn = 0; char *t = traduire_complet_base(s + i, j - i, &tn);
                if (!t && j - i < 300 && s[i] >= 'A' && s[i] <= 'Z') { char low[304]; memcpy(low, s + i, j - i); low[0] = (char)(low[0] + 32); t = traduire_complet_base(low, j - i, &tn); }
                if (rn) buf_add(&res, &rn, &rc, ", ", 2);
                if (t) { majuscule_comme(s + i, t, tn); buf_add(&res, &rn, &rc, t, tn); free(t); ok++; }
                else buf_add(&res, &rn, &rc, s + i, j - i);
            }
            if (!v) break; i = j + 2;
        }
        if (ok) { *outn = rn; return res; }
        free(res);
    }
    return NULL;
}
static char *traduire_complet_base(const char *s, size_t n, size_t *outn) {
    const entry_t *e = tab_get(s, n);
    if (e) { char *o = malloc(e->vlen + 1); memcpy(o, e->val, e->vlen); o[e->vlen] = 0; *outn = e->vlen; return o; }
    if(n<=300 && !memchr(s,'[',n)) {
        char *whole=NULL;size_t length=0;
        if(modele_lookup(s,n,&whole,&length)) {history_date_prefix(&whole,&length);*outn=length;return whole;}
    }
    char *o = traduire_texte(s, n, outn); if (o) return o;
    if (n <= 300) { size_t on = 0; o = traduire_court(s, n, &on); if (o) { *outn = on; return o; } }
    return NULL;
}

